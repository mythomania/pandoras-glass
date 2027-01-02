-- Finds out which entries of a folder a search should skip: hidden ones, and those that .gitignore files exclude.
local folders = require("folders.folder")
local gitignore = require("files.gitignore")
local results = require("results")

local M = {}

-- The rules of one .gitignore file.
-- relative_folder_path: The folder that contains the file, relative to the root folder of the search: "" or "a/b/".
-- outer_path_prefix: If the file is in a parent of the root folder, the path from there to the root folder: "a/b/". Otherwise "".
--: IgnoreRuleLevel = { rules = gitignore.Rules, relative_folder_path = String, outer_path_prefix = String, text = String }
--: GetFolder = Function({ String }, { folders.Folder })
--: LevelsCallback = Function({ List(IgnoreRuleLevel) }, {})
--: GetIgnoreRulesText = Function({ String }, { Optional(String) })
-- get_rules_text(relative_folder_path): Returns the texts of the rule files in this folder, and for "" also of those in the parent folders.
--   Returns nil if the folder wasn't listed yet, or if a subfolder has none.
-- folder: The root folder, in which skipped folders are empty.
-- get_entry_skip_reasons(entry): Returns a concatenation of "hidden", "ignored" and "private", or "". The entry must be from `folder`.
-- invalidate_rules: Must be called when a .gitignore file may have changed.
--: FilteredFolder = { get_rules_text = GetIgnoreRulesText, folder = folders.Folder, get_entry_skip_reasons = Function({ folders.Entry }, { String }), invalidate_rules = Function({}, {}) }
-- private_file_rules: The names of files that usually contain passwords or keys.
--: FilteredFolderOptions = { event_loop = results.EventLoop, get_folder = GetFolder, root_folder_path = String, private_file_rules = gitignore.Rules }
--: is_data_type(FilteredFolderOptions)

-- Larger files are ignored.
local MAX_GITIGNORE_BYTES = 2 ^ 20

local function read_rules_file(operation_sequence, folder, name, callback)
	--: is(operation_sequence, results.OperationSequence); is(folder, folders.Folder); is(name, String); is(callback, Function({ Optional(gitignore.Rules), String }, {}))
	--: returns()
	operation_sequence.set_current_operation(folder.find_entry_by_name(name, function(entry_result)
		local entry = entry_result.discriminator == "done" and entry_result.value or nil
		if not entry or entry.discriminator ~= "file" or (entry.file.size_bytes or 0) > MAX_GITIGNORE_BYTES then return callback(nil, "") end
		operation_sequence.set_current_operation(entry.file.read(function(content_result)
			if content_result.discriminator ~= "done" then return callback(nil, "") end
			callback(gitignore.parse(content_result.value), content_result.value)
		end))
	end))
end

-- read_parent_rules(get_folder, folder_path, callback): Calls back with the rules that the parents of this folder have for it, up to the
--   root of the Git repository, with .git/info/exclude. Without a repository there are none.
function M.read_parent_rules(get_folder, folder_path, callback)
	--: is(get_folder, GetFolder); is(folder_path, String); is(callback, LevelsCallback)
	--: returns(results.Operation)
	local operation_sequence, levels = results.create_operation_sequence(), {} --: is(levels, List(IgnoreRuleLevel))
	local function read_rules_at(current_path, outer_path_prefix)
		--: is(current_path, String); is(outer_path_prefix, String)
		--: returns()
		local folder = get_folder(current_path == "" and "/" or current_path)
		operation_sequence.set_current_operation(folder.find_entry_by_name(".git", function(git_entry_result)
			local is_repository_root = git_entry_result.discriminator == "done" and git_entry_result.value ~= nil
			local function continue_with_parent()
				if is_repository_root then
					return read_rules_file(operation_sequence, get_folder(current_path .. "/.git/info"), "exclude", function(rules, text)
						if rules then table.insert(levels, 1, { rules = rules, relative_folder_path = "", outer_path_prefix = outer_path_prefix, text = text }) end
						callback(levels)
					end)
				end
				if current_path == "" then return callback({}) end
				read_rules_at(current_path:match("^(.*)/[^/]*$") or "", (current_path:match("[^/]*$") or "") .. "/" .. outer_path_prefix)
			end
			if outer_path_prefix == "" then return continue_with_parent() end
			read_rules_file(operation_sequence, folder, ".gitignore", function(rules, text)
				if rules then table.insert(levels, 1, { rules = rules, relative_folder_path = "", outer_path_prefix = outer_path_prefix, text = text }) end
				continue_with_parent()
			end)
		end))
	end
	read_rules_at(folder_path == "/" and "" or folder_path, "")
	return operation_sequence.operation
end

-- add_folder_rules(folder, relative_folder_path, levels, callback): Calls back with these levels and the rules of the folder itself.
function M.add_folder_rules(folder, relative_folder_path, levels, callback)
	--: is(folder, folders.Folder); is(relative_folder_path, String); is(levels, List(IgnoreRuleLevel)); is(callback, LevelsCallback)
	--: returns(results.Operation)
	local operation_sequence = results.create_operation_sequence()
	read_rules_file(operation_sequence, folder, ".gitignore", function(rules, text)
		if not rules then return callback(levels) end
		local levels_with_folder = {} --: is(levels_with_folder, List(IgnoreRuleLevel))
		for i, level in ipairs(levels) do levels_with_folder[i] = level end
		levels_with_folder[#levels_with_folder + 1] = { rules = rules, relative_folder_path = relative_folder_path, outer_path_prefix = "", text = text }
		callback(levels_with_folder)
	end)
	return operation_sequence.operation
end

function M.is_hidden(entry)
	--: is(entry, folders.Entry)
	--: returns(Boolean)
	return entry.name:sub(1, 1) == "." or entry.is_hidden == true
end

-- is_ignored(levels, name, is_folder): Returns whether the rules exclude an entry. Doesn't check the folders that contain it.
-- name: The path relative to the root folder.
function M.is_ignored(levels, name, is_folder)
	--: is(levels, List(IgnoreRuleLevel)); is(name, String); is(is_folder, Boolean)
	--: returns(Boolean)
	for i = #levels, 1, -1 do
		local level = levels[i]
		local is_match = level and gitignore.match_path(level.rules, level.outer_path_prefix .. name:sub(#level.relative_folder_path + 1), is_folder)
		if is_match ~= nil then return is_match end
	end
	return false
end

--: local EntriesCallback = results.ResultCallback(results.ListPage(folders.Entry))

-- create_annotated_folder(options): Returns a folder that still contains the skipped entries, but not the content of skipped folders, for
--   an index that has to know what it skips.
function M.create_annotated_folder(options)
	--: is(options, FilteredFolderOptions)
	--: returns(FilteredFolder)
	local skip_reasons = weak_map() --: is(skip_reasons, Map(folders.Entry, String))
	-- By relative_folder_path. Cached, because looking up an entry by path checks all folders on the path.
	local levels_by_folder_path = {} --: is(levels_by_folder_path, Map(String, List(IgnoreRuleLevel)))
	local empty_folder = { list = function(callback) return results.deliver_later(options.event_loop, callback, results.success_with_list_page({}, nil, {})) end, find_entry_by_name = function(_, callback) return results.deliver_later(options.event_loop, callback, results.success(nil)) end } --: is(empty_folder, folders.Folder)
	local filter_folder = nil --: is(filter_folder, Optional(Function({ folders.Folder, String, List(IgnoreRuleLevel) }, { folders.Folder })))

	local function filter_entry(entry, relative_folder_path, levels)
		--: is(entry, folders.Entry); is(relative_folder_path, String); is(levels, List(IgnoreRuleLevel))
		--: returns(folders.Entry)
		local relative_path, is_folder, reason, filter_subfolder = relative_folder_path .. entry.name, entry.discriminator == "folder", "", filter_folder
		if M.is_hidden(entry) then reason = "hidden" end
		if M.is_ignored(levels, relative_path, is_folder) then reason = reason .. "ignored" end
		if reason == "" and not is_folder and gitignore.match_path(options.private_file_rules, relative_path, false) then reason = "private" end
		local filtered_entry = entry
		if entry.discriminator == "folder" and filter_subfolder then
			filtered_entry = folders.subfolder_from_folder(entry.name, reason ~= "" and empty_folder or filter_subfolder(entry, relative_path .. "/", levels), { is_hidden = entry.is_hidden, changed_at_unix_seconds = entry.changed_at_unix_seconds, entity_tag = entry.entity_tag, is_same_as = entry.is_same_as, has_same_path = entry.has_same_path })
		else filtered_entry = entry end
		if reason ~= "" then skip_reasons[filtered_entry] = reason end
		return filtered_entry
	end
	filter_folder = function(folder, relative_folder_path, levels)
		local function read_levels(operation_sequence, continuation)
			--: is(operation_sequence, results.OperationSequence); is(continuation, LevelsCallback)
			--: returns()
			local cached_levels = levels_by_folder_path[relative_folder_path]
			if cached_levels then return continuation(cached_levels) end
			local function add_own_rules(outer_levels)
				--: is(outer_levels, List(IgnoreRuleLevel))
				operation_sequence.set_current_operation(M.add_folder_rules(folder, relative_folder_path, outer_levels, function(all_levels)
					levels_by_folder_path[relative_folder_path] = all_levels
					continuation(all_levels)
				end))
			end
			--: is(add_own_rules, LevelsCallback)
			if relative_folder_path == "" then operation_sequence.set_current_operation(M.read_parent_rules(options.get_folder, options.root_folder_path, add_own_rules)) else add_own_rules(levels) end
		end
		local function filter_page(callback, page_levels)
			--: is(callback, EntriesCallback); is(page_levels, List(IgnoreRuleLevel))
			--: returns(EntriesCallback)
			return function(result)
				--: is(result, results.Result(results.ListPage(folders.Entry)))
				if result.discriminator ~= "done" then return callback(result) end
				local entries, list_more_unfiltered = {}, result.value.list_more --: is(entries, List(folders.Entry))
				for i, item in ipairs(result.value.items) do entries[i] = filter_entry(item, relative_folder_path, page_levels) end
				local list_more = nil --: is(list_more, Optional(Function({ EntriesCallback }, { results.Operation })))
				if list_more_unfiltered then list_more = function(more_callback) return list_more_unfiltered(filter_page(more_callback, page_levels)) end end
				callback(results.success_with_list_page(entries, list_more, result.value.data_losses))
			end
		end
		return { subscribe_to_changes = folder.subscribe_to_changes, list = function(callback)
			local operation_sequence = results.create_operation_sequence()
			read_levels(operation_sequence, function(folder_levels) operation_sequence.set_current_operation(folder.list(filter_page(callback, folder_levels))) end)
			return operation_sequence.operation
		end, find_entry_by_name = function(name, callback)
			local operation_sequence = results.create_operation_sequence()
			read_levels(operation_sequence, function(folder_levels)
				operation_sequence.set_current_operation(folder.find_entry_by_name(name, function(entry_result)
					if entry_result.discriminator ~= "done" then return callback(entry_result) end
					local entry = entry_result.value
					callback(results.success(entry and filter_entry(entry, relative_folder_path, folder_levels)))
				end))
			end)
			return operation_sequence.operation
		end }
	end
	return { folder = filter_folder(options.get_folder(options.root_folder_path), "", {}), get_entry_skip_reasons = function(entry) return skip_reasons[entry] or "" end, invalidate_rules = function() levels_by_folder_path = {} end, get_rules_text = function(relative_folder_path)
		--: is(relative_folder_path, String)
		local rule_texts = {} --: is(rule_texts, List(String))
		for _, level in ipairs(levels_by_folder_path[relative_folder_path] or {}) do if relative_folder_path == "" or level.relative_folder_path == relative_folder_path and level.outer_path_prefix == "" then rule_texts[#rule_texts + 1] = level.text end end
		if not levels_by_folder_path[relative_folder_path] or relative_folder_path ~= "" and #rule_texts == 0 then return nil end
		return table.concat(rule_texts, "\0")
	end }
end

-- create_filtered_folder(event_loop, get_folder, folder_path): Returns a folder whose `list` omits skipped entries at any depth, and its
--   get_rules_text. find_entry_by_name still finds skipped entries.
function M.create_filtered_folder(event_loop, get_folder, folder_path)
	--: is(event_loop, results.EventLoop); is(get_folder, GetFolder); is(folder_path, String)
	--: returns(folders.Folder, GetIgnoreRulesText)
	local annotated_folder = M.create_annotated_folder({ event_loop = event_loop, get_folder = get_folder, root_folder_path = folder_path, private_file_rules = {} })
	local filter_folder = nil --: is(filter_folder, Optional(Function({ folders.Folder }, { folders.Folder })))
	local function filter_page(callback)
		--: is(callback, EntriesCallback)
		--: returns(EntriesCallback)
		return function(result)
			--: is(result, results.Result(results.ListPage(folders.Entry)))
			if result.discriminator ~= "done" then return callback(result) end
			local entries, list_more, filter_subfolder = {}, result.value.list_more, filter_folder --: is(entries, List(folders.Entry))
			for _, item in ipairs(result.value.items) do
				if annotated_folder.get_entry_skip_reasons(item) ~= "" then continue end
				if item.discriminator == "folder" and filter_subfolder then entries[#entries + 1] = folders.subfolder_from_folder(item.name, filter_subfolder(item), { changed_at_unix_seconds = item.changed_at_unix_seconds, entity_tag = item.entity_tag, is_same_as = item.is_same_as, has_same_path = item.has_same_path }) else entries[#entries + 1] = item end
			end
			callback(results.success_with_list_page(entries, list_more and function(more_callback) return list_more(filter_page(more_callback)) end or nil, result.value.data_losses))
		end
	end
	filter_folder = function(folder) return { list = function(callback) return folder.list(filter_page(callback)) end, find_entry_by_name = folder.find_entry_by_name } end
	return filter_folder(annotated_folder.folder), annotated_folder.get_rules_text
end

return M
