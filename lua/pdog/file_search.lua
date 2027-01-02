-- Searches the texts of the files in a folder for what is to be replaced, with the search that everything has (docs/finding.md). What isn't searched is counted, so that it can be shown.
--
--   file_search.new({ tools, folder, most_bytes }) -> search(path, wanted, changed, add, ended) -> a Running. folder(path): the folder there. most_bytes: larger files aren't searched. index(path) (optional): a Place, if there is an index of the folder there or of one that it's in
--     wanted: matching: text.find_and_replace's. include, exclude: which files, as ignoring.typed takes it; include: "" for all. has_hidden: also hidden files and folders. has_ignored: also what a .gitignore leaves out
--     changed: texts with unsaved changes, by path, which are searched instead of their files
--     add(found): more files with matches. ended(skipped, has_more): all have been searched, or there are more than MOST matches
--     Skipped: how many weren't searched, by why. A folder counts as one
local files = require("files.file")
local file_finding = require("files.file_search")
local folder_finding = require("folders.folder_search")
local folder_indexed = require("folders.folder_index")
local folders = require("folders.folder")
local ignoring = require("files.gitignore")
local json = require("web.json")
local left_out = require("folders.ignore_rules")
local matching = require("text.find_and_replace")
local pattern = require("text.regular_expression")
local read_ahead = require("files.read_ahead")
local results = require("results")
local text_files = require("pdog.text_files")

local M = {}

-- by_index: whether an index was used, so that not all files were read. is_checking: it may not know the newest changes. bytes: how much text was read
--: Skipped = { by_index = Boolean, is_checking = Boolean, bytes = Number, hidden = Number, ignored = Number, excluded = Number, binary = Number, encoded = Number, large = Number, unreadable = Number }
--: Wanted = { matching = matching.TextMatcher, include = String, exclude = String, has_hidden = Boolean, has_ignored = Boolean }
--: Found = { path = String, name = String, content = String, matches = List(pattern.Match) }
--: Options = { tools = results.EventLoop, folder = left_out.GetFolder, most_bytes = Number, index = Optional(Function({ String }, { Optional(Place) })) }
--: is_data_type(Options)
-- below: where the folder is in the one that the index is of: "" or "a/b/"
--: Place = { index = folder_indexed.FolderIndex, below = String }
--: Search = Function({ String, Wanted, Map(String, String), Function({ List(Found) }, {}), Function({ Skipped, Boolean }, {}) }, { results.Operation })

-- MOST: matches in all. MOST_HELD: how much text of files with matches is kept, in bytes.
-- BEGINS: how much of a file is read to see whether it's a text; one of up to SMALL is read at once. Of one over LARGE, PART after PART is looked at first, so that only one with a match is in memory as a whole.
local MOST, MOST_HELD, BEGINS, SMALL, LARGE, PART = 5000, 256 * 2 ^ 20, 4096, 2 ^ 17, 4 * 2 ^ 20, 2 ^ 20
M.MOST = MOST

--: local Told = results.ResultCallback(results.ListPage(folders.Entry))

function M.new(o)
	--: is(o, Options)
	--: returns(Search)
	return function(path, wanted, changed, add, ended)
		--: is(path, String); is(wanted, Wanted); is(changed, Map(String, String)); is(add, Function({ List(Found) }, {})); is(ended, Function({ Skipped, Boolean }, {}))
		local steps, count = results.create_operation_sequence(), 0
		local skipped = { by_index = false, is_checking = false, bytes = 0, hidden = 0, ignored = 0, excluded = 0, binary = 0, encoded = 0, large = 0, unreadable = 0 } --: is(skipped, Skipped)
		local include, exclude, root = ignoring.parse_comma_separated(wanted.include), ignoring.parse_comma_separated(wanted.exclude), path == "/" and "" or path

		-- Which files ----------------------------------------------------------------------------------------------

		local function is_wanted(entry, name, levels)
			--: is(entry, folders.Entry); is(name, String); is(levels, List(left_out.IgnoreRuleLevel))
			--: returns(Boolean)
			local is_folder = entry.discriminator == "folder"
			if not is_folder and entry.discriminator ~= "file" then return false end
			if ignoring.match_path(exclude, name, is_folder) then
				skipped.excluded = skipped.excluded + 1
				return false
			end
			if not wanted.has_hidden and left_out.is_hidden(entry) then
				skipped.hidden = skipped.hidden + 1
				return false
			end
			if left_out.is_ignored(levels, name, is_folder) then
				skipped.ignored = skipped.ignored + 1
				return false
			end
			return is_folder or #include == 0 or ignoring.is_path_or_ancestor_matched(include, name, false)
		end

		-- The same files, each read before it's asked for (files.read_ahead).
		local function ahead(items)
			--: is(items, List(folders.Entry))
			--: returns(List(folders.Entry))
			local out, all, read = {}, {}, nil --: is(out, List(folders.Entry)); is(all, List(files.File)); is(read, Optional(Function({ Number, results.ResultCallback(results.Content(String)) }, { results.Operation })))
			for _, one in ipairs(items) do
				if one.discriminator == "file" then
					-- Without list_properties, as no condition here is about any, and asking for them takes as long as reading a small file.
					local file, i = one.file, #all + 1
					all[i] = file
					local only_read = { is_same_as = file.is_same_as, size_bytes = file.size_bytes, data_losses_on_change = file.data_losses_on_change, read = function(told_read) return read and read(i, told_read) or file.read(told_read) end, read_part = file.read_part } --: is(only_read, files.File)
					out[#out + 1] = { discriminator = "file", entity_tag = one.entity_tag, name = one.name, file = only_read, has_same_path = one.has_same_path }
				else out[#out + 1] = one end
			end
			read = read_ahead.create_read_ahead_reader(all)
			return out
		end

		-- The same folder with only what is wanted.
		local without = nil --: is(without, Optional(Function({ folders.Folder, String, List(left_out.IgnoreRuleLevel) }, { folders.Folder })))
		without = function(folder, from, levels)
			local function hear(told, now)
				--: is(told, Told); is(now, List(left_out.IgnoreRuleLevel))
				--: returns(Told)
				return function(listed)
					--: is(listed, results.Result(results.ListPage(folders.Entry)))
					if listed.discriminator ~= "done" then return told(listed) end
					local more, again, items = listed.value.list_more, without, {} --: is(items, List(folders.Entry))
					for _, one in ipairs(listed.value.items) do
						if is_wanted(one, from .. one.name, now) then
							if one.discriminator == "folder" and again then
								items[#items + 1] = folders.subfolder_from_folder(one.name, again(one, from .. one.name .. "/", now), { changed_at_unix_seconds = one.changed_at_unix_seconds, entity_tag = one.entity_tag, is_same_as = one.is_same_as, has_same_path = one.has_same_path })
							else items[#items + 1] = one end
						end
					end
					-- As folders.folder_search goes through them.
					table.sort(items, function(a, b) return a.name < b.name end)
					local out = ahead(items)
					local list_more = nil --: is(list_more, Optional(Function({ Told }, { results.Operation })))
					if more then list_more = function(told_more) return more(hear(told_more, now)) end end
					told(results.success_with_list_page(out, list_more, listed.value.data_losses))
				end
			end
			return { find_entry_by_name = folder.find_entry_by_name, list = function(told)
				if wanted.has_ignored then return folder.list(hear(told, levels)) end
				local own = results.create_operation_sequence()
				own.set_current_operation(left_out.add_folder_rules(folder, from, levels, function(now) own.set_current_operation(folder.list(hear(told, now))) end))
				return own.operation
			end }
		end

		-- What is in them ------------------------------------------------------------------------------------------

		-- What was read to look for the text is kept until its file is told.
		local known = weak_map() --: is(known, Map(files.File, Found))
		local function found_in(content, told)
			--: is(content, String); is(told, Function({ Found, Boolean }, {}))
			--: returns(results.Operation)
			local step, is_stopped = wanted.matching.start_search(content, math.max(0, MOST - count)), false
			local function go_on()
				if is_stopped then return end
				local all, is_cut = step()
				if all then return told({ path = "", name = "", content = content, matches = all }, is_cut) end
				o.tools.schedule(go_on, 0)
			end
			go_on()
			return { cancel = function() is_stopped = true end }
		end
		local has_more, held = false, 0
		-- Counts one that can't be searched, by its first bytes.
		local function not_text(begins)
			--: is(begins, String)
			--: returns()
			-- Guessing an encoding takes 20 ms, and two zero bytes in a row are hardly ever in a text in UTF-16.
			if not begins:find("%z%z") and text_files.recognized(begins, nil, BEGINS) then skipped.encoded = skipped.encoded + 1 else skipped.binary = skipped.binary + 1 end
		end
		local function read_text(file, _, told)
			--: is(file, files.File); is(told, results.ResultCallback(Optional(results.Content(String))))
			local size = file.size_bytes
			if not size or size > o.most_bytes or size > LARGE and held + size > MOST_HELD then
				skipped.large = skipped.large + 1
				return results.deliver_later(o.tools, told, results.success(nil))
			end
			local own = results.create_operation_sequence()
			local function not_read(why)
				--: is(why, results.ErrorResult)
				--: returns()
				if why.discriminator == "stopped" then return told(why) end
				skipped.unreadable = skipped.unreadable + 1
				told(results.success(nil))
			end
			local function read_all()
				own.set_current_operation(file.read(function(read)
					if read.discriminator ~= "done" then return not_read(read) end
					if not text_files.is_text(read.value) then
						not_text(read.value:sub(1, BEGINS))
						return told(results.success(nil))
					end
					local content = text_files.read(read.value)
					skipped.bytes = skipped.bytes + #content
					own.set_current_operation(found_in(content, function(one, is_cut)
						has_more = has_more or is_cut
						if #one.matches == 0 then return told(results.success(nil)) end
						count, known[file], held = count + #one.matches, one, held + #content
						told(results.success(content))
					end))
				end))
			end
			local function look(at, tail)
				--: is(at, Number); is(tail, String)
				--: returns()
				if at >= size then return told(results.success(nil)) end
				own.set_current_operation(file.read_part({ from_byte = at, byte_count = PART }, function(part)
					if part.discriminator ~= "done" then return not_read(part) end
					if part.value == "" then return told(results.success(nil)) end
					local text = tail .. part.value
					if wanted.matching.may_contain_match(text) then return read_all() end
					look(at + #part.value, wanted.matching.chunk_overlap_bytes > 0 and text:sub(-wanted.matching.chunk_overlap_bytes) or "")
				end))
			end
			if size <= SMALL then read_all() else
				own.set_current_operation(file.read_part({ from_byte = 0, byte_count = BEGINS }, function(begun)
					if begun.discriminator ~= "done" then return not_read(begun) end
					if text_files.is_text(text_files.whole_letters(begun.value, BEGINS)) then
						if size > LARGE then return look(0, "") end
						return read_all()
					end
					not_text(begun.value)
					told(results.success(nil))
				end))
			end
			return own.operation
		end
		--: is(read_text, file_finding.ReadText)

		-- Texts with unsaved changes come first, also those of files that aren't there any more.
		local is_changed = {} --: is(is_changed, Set(String))
		local function add_changed(levels, told)
			--: is(levels, List(left_out.IgnoreRuleLevel)); is(told, Function({}, {}))
			--: returns()
			local paths, names, out = {}, {}, {} --: is(paths, List(String)); is(names, List(String)); is(out, List(Found))
			for one in pairs(changed) do if one:sub(1, #root + 1) == root .. "/" then paths[#paths + 1] = one end end
			table.sort(paths)
			for _, one in ipairs(paths) do
				is_changed[one] = true
				local name, is_out = one:sub(#root + 2), false
				for at in (name .. "/"):gmatch("()/") do
					local part, is_last = name:sub(1, at - 1), at > #name
					local is_hidden = part:find("^%.[^/]*$") ~= nil or part:find("/%.[^/]*$") ~= nil
					for _, level in ipairs(levels) do is_out = is_out or ignoring.match_path(level.rules, level.outer_path_prefix .. part, not is_last) == true end
					is_out = is_out or ignoring.match_path(exclude, part, not is_last) == true or not wanted.has_hidden and is_hidden
				end
				if is_out or #include > 0 and not ignoring.is_path_or_ancestor_matched(include, name, false) then continue end
				names[#names + 1] = name
			end
			local function next_(i)
				--: is(i, Number)
				--: returns()
				local name = names[i]
				if not name then
					if #out > 0 then add(out) end
					return told()
				end
				steps.set_current_operation(found_in(changed[root .. "/" .. name] or "", function(own, is_cut)
					has_more = has_more or is_cut
					count = count + #own.matches
					own.path, own.name = root .. "/" .. name, name
					if #own.matches > 0 then out[#out + 1] = own end
					next_(i + 1)
				end))
			end
			next_(1)
		end

		local function begin(levels)
			--: is(levels, List(left_out.IgnoreRuleLevel))
			local again = without
			if not again then return end
			local conditions = wanted.matching.conditions
			local waiting, out, is_taken = {}, {}, {} --: is(waiting, List(folder_finding.FolderSearchResult)); is(out, List(Found)); is(is_taken, Set(String))
			-- What is still to be looked at: with an index, there are several places to ask, one after the other.
			local next_part, left = nil, {} --: is(next_part, Optional(Function({}, {}))); is(left, List(Function({}, {})))
			local function finish()
				if #out > 0 then add(out) end
				out = {}
				local go_on = next_part or table.remove(left, 1)
				if has_more or count >= MOST or not go_on then return ended(skipped, has_more or go_on ~= nil) end
				go_on()
			end
			local function take(i)
				--: is(i, Number)
				--: returns()
				local one = waiting[i]
				if not one then return finish() end
				local entry = one.entry
				local name = table.concat(one.folder_names, "/") .. (#one.folder_names > 0 and "/" or "") .. entry.name
				if entry.discriminator ~= "file" or is_changed[root .. "/" .. name] or is_taken[name] then return take(i + 1) end
				is_taken[name] = true
				local file = entry.file
				local function told(_)
					--: is(_, results.Result(Optional(results.Content(String))))
					local own = known[file]
					if own then
						known[file] = nil
						own.path, own.name = root .. "/" .. name, name
						out[#out + 1] = own
					end
					take(i + 1)
				end
				-- The index, or the name of the file, said that it's one.
				--: is(told, results.ResultCallback(Optional(results.Content(String))))
				if known[file] or count >= MOST then return told(results.success(nil)) end
				steps.set_current_operation(read_text(file, nil, told))
			end
			local function heard(listed)
				--: is(listed, results.Result(results.ListPage(folder_finding.FolderSearchResult)))
				if listed.discriminator == "stopped" then return end
				if listed.discriminator ~= "done" then
					skipped.unreadable = skipped.unreadable + 1
					return ended(skipped, false)
				end
				skipped.unreadable = skipped.unreadable + #listed.value.data_losses
				local more = listed.value.list_more
				waiting, next_part = listed.value.items, more and function() steps.set_current_operation(more(heard)) end or nil
				take(1)
			end
			--: is(heard, results.ResultCallback(results.ListPage(folder_finding.FolderSearchResult)))
			-- Everything below a folder, by reading it. from: its path relative to `path`: "" or "a/b/".
			local function go_through(from, own_levels)
				--: is(from, String); is(own_levels, List(left_out.IgnoreRuleLevel))
				--: returns()
				local own = {} --: is(own, List(String))
				for one in from:gmatch("[^/]+") do own[#own + 1] = tostring(one) end
				local findable = folder_finding.create_searchable_source(o.tools, again(o.folder(from == "" and path or root .. "/" .. from:sub(1, -2)), from, own_levels), read_text)
				local function placed(told)
					--: is(told, results.ResultCallback(results.ListPage(folder_finding.FolderSearchResult)))
					--: returns(results.ResultCallback(results.ListPage(folder_finding.FolderSearchResult)))
					return function(part)
						--: is(part, results.Result(results.ListPage(folder_finding.FolderSearchResult)))
						if part.discriminator ~= "done" or from == "" then return told(part) end
						local items, more = {}, part.value.list_more --: is(items, List(folder_finding.FolderSearchResult))
						for i, one in ipairs(part.value.items) do
							local names = {} --: is(names, List(String))
							for k, name in ipairs(own) do names[k] = name end
							for _, name in ipairs(one.folder_names) do names[#names + 1] = name end
							items[i] = { entry = one.entry, folder_names = names }
						end
						told(results.success_with_list_page(items, more and function(told_more) return more(placed(told_more)) end or nil, part.value.data_losses))
					end
				end
				steps.set_current_operation(findable.find_items(conditions, placed(heard)))
			end
			-- Of what the index knows, only that which is wanted.
			local function narrowed(list)
				--: is(list, List(folder_finding.FolderSearchResult))
				--: returns(List(folder_finding.FolderSearchResult))
				local kept, entries, names = {}, {}, {} --: is(kept, List(folder_finding.FolderSearchResult)); is(entries, List(folders.Entry)); is(names, List(List(String)))
				for _, one in ipairs(list) do
					local entry = one.entry
					local name = table.concat(one.folder_names, "/") .. (#one.folder_names > 0 and "/" or "") .. entry.name
					local is_file = entry.discriminator == "file"
					if is_file and not ignoring.is_path_or_ancestor_matched(exclude, name, false) and (#include == 0 or ignoring.is_path_or_ancestor_matched(include, name, false)) then names[#names + 1], entries[#entries + 1] = one.folder_names, entry end
				end
				for i, entry in ipairs(ahead(entries)) do kept[i] = { entry = entry, folder_names = names[i] or {} } end
				return kept
			end
			local function by_index(place, unread)
				--: is(place, Place); is(unread, List(folder_finding.FolderSearchResult))
				--: returns()
				local index = place.index
				local state = index.get_index_state()
				skipped.by_index, skipped.is_checking = true, not state.is_up_to_date or not state.is_notified_immediately
				local function hear(told)
					--: is(told, results.ResultCallback(results.ListPage(folder_finding.FolderSearchResult)))
					--: returns(results.ResultCallback(results.ListPage(folder_finding.FolderSearchResult)))
					return function(part)
						--: is(part, results.Result(results.ListPage(folder_finding.FolderSearchResult)))
						if part.discriminator ~= "done" then return told(part) end
						local more = part.value.list_more
						told(results.success_with_list_page(narrowed(part.value.items), more and function(told_more) return more(hear(told_more)) end or nil, {}))
					end
				end
				left[1] = function() steps.set_current_operation(index.find_indexed_entries(place.below, conditions, hear(heard))) end
				-- What is left out isn't in the index, but where it is.
				for _, what in ipairs({ "hidden", "ignored" }) do
					if what == "hidden" and not wanted.has_hidden or what == "ignored" and not wanted.has_ignored then continue end
					left[#left + 1] = function()
						steps.set_current_operation(index.list_skipped_entries(place.below, what, function(all)
							if all.discriminator == "stopped" then return end
							local found = {} --: is(found, List(folder_finding.FolderSearchResult))
							for _, one in ipairs(all.discriminator == "done" and all.value or found) do
								local about, entry = index.get_skip_reasons(one.entry), one.entry
								if about:find("hidden", 1, true) and (what ~= "hidden" or not wanted.has_hidden) or about:find("ignored", 1, true) and not wanted.has_ignored then continue end
								local name = table.concat(one.folder_names, "/") .. (#one.folder_names > 0 and "/" or "") .. entry.name
								if entry.discriminator ~= "folder" then found[#found + 1] = one
								elseif not ignoring.is_path_or_ancestor_matched(exclude, name, true) then
									left[#left + 1] = function()
										if wanted.has_ignored then return go_through(name .. "/", {}) end
										steps.set_current_operation(left_out.read_parent_rules(o.folder, root .. "/" .. name, function(own_levels)
											for _, level in ipairs(own_levels) do level.relative_folder_path = name .. "/" end
											go_through(name .. "/", own_levels)
										end))
									end
								else continue end
							end
							heard(results.success_with_list_page(narrowed(found), nil, {}))
						end))
					end
				end
				steps.set_current_operation(index.count_items(function(counted)
					if counted.discriminator == "stopped" then return end
					local now = counted.discriminator == "done" and place.below == "" and counted.value or nil
					if now then
						skipped.hidden, skipped.ignored = wanted.has_hidden and 0 or now.hidden_count, wanted.has_ignored and 0 or now.ignored_count
						skipped.binary, skipped.encoded, skipped.large, skipped.unreadable = now.binary_count, now.encoded_count, now.too_large_count, now.failed_text_count
					end
					heard(results.success_with_list_page(narrowed(unread), nil, {}))
				end))
			end
			add_changed(levels, function()
				local place = o.index and o.index(path)
				-- Without a text that is in every match, the index would only say that all files have to be read.
				if not place or #conditions == 0 then return go_through("", levels) end
				steps.set_current_operation(place.index.list_files_not_indexed(place.below, function(unread)
					if unread.discriminator == "stopped" then return end
					local list = unread.discriminator == "done" and unread.value
					if list then by_index(place, list) else go_through("", levels) end
				end))
			end)
		end
		--: is(begin, left_out.LevelsCallback)
		if wanted.has_ignored then begin({}) else steps.set_current_operation(left_out.read_parent_rules(o.folder, path, begin)) end
		return steps.operation
	end
end

return M
