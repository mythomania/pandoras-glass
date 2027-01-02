-- Implements declared_state.versioned_text_files with one branch of a git repository.
--
-- No working tree is used: new objects are written first, and then the branch is moved in one step that fails if somebody else has moved it. So a crash leaves the old version or the new one,
-- and at worst objects that nothing refers to, which git removes later. A branch that is checked out isn't changed, because the files of its working tree would then look as if somebody had
-- taken the change back. To edit the files by hand, clone the repository and push.
local argument_lists = require("commands.argument_list")
local coroutine_tasks = require("coroutine_tasks")
local failures = require("failures")
local git = require("commands.made.git")
local path_capabilities = require("commands.path_capabilities")
local process_runner = require("commands.process_runner")
local versioned_text_files = require("declared_state.versioned_text_files")

local M = {}

-- git_directory: of the repository itself, which is ".git" in one with a working tree. Has to be writable.
-- text_file_branch_name: such as "main".
-- git_process_environment: what git needs to log in to remote copies, such as GIT_SSH_COMMAND, as "NAME=value".
--: GitVersionedTextFilesDependencies = {
--:   git_program = process_runner.Program, git_directory = path_capabilities.PathCapability, text_file_branch_name = String,
--:   version_author_name = String, version_author_email_address = String, git_process_environment = List(String),
--: }
--: GitVersionedTextFiles = { local_versioned_text_files = versioned_text_files.VersionedTextFiles, text_file_version_exchange = versioned_text_files.TextFileVersionExchange }
-- git_input_text: nil if the command reads nothing. may_change_repository: whether it's unknown what happened if the process is killed.
--: GitCommandOptions = { git_input_text = Optional(String), may_change_repository = Boolean, needs_network = Boolean }
--: GitTreeEntry = { tree_entry_mode = String, tree_entry_type = String, tree_entry_object_id = String, tree_entry_path = String }
--: local StorageError = versioned_text_files.TextFileStorageError

local READ_ONLY_GIT_COMMAND = { git_input_text = nil, may_change_repository = false, needs_network = false } --: is(READ_ONLY_GIT_COMMAND, GitCommandOptions)

local function reject_request(rejection_message)
	--: is(rejection_message, String)
	--: returns(failures.RequestRejected)
	return { discriminator = "request rejected", rejection_message = rejection_message }
end

local function is_valid_text_file_path(text_file_path)
	--: is(text_file_path, String)
	--: returns(Boolean)
	if text_file_path:find("%z") or ("/" .. text_file_path .. "/"):find("//", 1, true) then return false end
	for name in text_file_path:gmatch("[^/]+") do if name == "." or name == ".." or name:lower() == ".git" then return false end end
	return true
end

local function parse_tree_entries(listing)
	--: is(listing, String)
	--: returns(List(GitTreeEntry))
	local entries = {} --: is(entries, List(GitTreeEntry))
	for mode, object_type, object_id, entry_path in listing:gmatch("(%d+) (%a+) (%x+)\t([^%z]+)%z") do
		entries[#entries + 1] = { tree_entry_mode = mode, tree_entry_type = object_type, tree_entry_object_id = object_id, tree_entry_path = entry_path }
	end
	return entries
end

-- The function that this returns has to be called from a task.
local function create_git_command_function(dependencies)
	--: is(dependencies, GitVersionedTextFilesDependencies)
	--: returns(Function({ argument_lists.Call, GitCommandOptions }, { String, Nil }, { Nil, StorageError }))
	local author_name, author_address = dependencies.version_author_name, dependencies.version_author_email_address
	-- Without GIT_DIR, git would use the repository of a parent directory if there is none here.
	local environment = {
		"GIT_DIR=.", "GIT_TERMINAL_PROMPT=0", "GIT_OPTIONAL_LOCKS=0", "GIT_LITERAL_PATHSPECS=1", "LC_ALL=C.UTF-8", "GIT_CONFIG_COUNT=1", "GIT_CONFIG_KEY_0=core.fsync", "GIT_CONFIG_VALUE_0=all",
		"GIT_AUTHOR_NAME=" .. author_name, "GIT_AUTHOR_EMAIL=" .. author_address, "GIT_COMMITTER_NAME=" .. author_name, "GIT_COMMITTER_EMAIL=" .. author_address,
	} --: is(environment, List(String))
	for _, variable in ipairs(dependencies.git_process_environment) do environment[#environment + 1] = variable end
	return function(call, options)
		--: is(call, argument_lists.Call); is(options, GitCommandOptions)
		--: returns(String, Nil)
		--: returns(Nil, StorageError)
		local output_parts, message_parts, start_error = {}, {}, nil --: is(output_parts, List(String)); is(message_parts, List(String)); is(start_error, Optional(StorageError))
		local process_result = coroutine_tasks.await(function(continue)
			--: is(continue, Function({ Optional(process_runner.ProcessResult) }, {}))
			local input = options.git_input_text
			local process, error_message, error_code = dependencies.git_program:run(call, { process_working_directory = dependencies.git_directory, environment = environment, accepts_input = input ~= nil, allows_network = options.needs_network }, {
				on_output = function(bytes) output_parts[#output_parts + 1] = bytes end, on_stderr = function(bytes) message_parts[#message_parts + 1] = bytes end, on_exit = function(result) continue(result) end })
			if not process then
				if error_code == "not_now" then start_error = failures.service_unavailable elseif error_code == "not_allowed" then start_error = failures.permission_denied else start_error = reject_request(error_message or "git can't be started") end
				return continue(nil)
			end
			if input then
				process:write(input)
				process:finish_input()
			end
		end) --: is(process_result, Optional(process_runner.ProcessResult))
		if not process_result then return nil, start_error or failures.service_unavailable end
		if process_result.process_exit_code == 0 then return table.concat(output_parts), nil end
		if not process_result.process_exit_code then return nil, options.may_change_repository and failures.outcome_unknown or failures.service_unavailable end
		local message = table.concat(message_parts):gsub("%s+$", "")
		if message:find("%.lock': File exists") then return nil, failures.service_unavailable end
		return nil, reject_request(message)
	end
end

-- Creates an empty repository without a working tree in git_directory, unless one is there.
function M.create_empty_git_repository(dependencies)
	--: is(dependencies, GitVersionedTextFilesDependencies)
	--: returns(True, Nil)
	--: returns(Nil, StorageError)
	local output, init_error = create_git_command_function(dependencies)(git.init.call({ git.init.quiet(), git.init.bare(), git.init.raw("--initial-branch=" .. dependencies.text_file_branch_name) }), { git_input_text = nil, may_change_repository = true, needs_network = false })
	if not output then return nil, init_error end
	return true, nil
end

function M.create_git_versioned_text_files(dependencies)
	--: is(dependencies, GitVersionedTextFilesDependencies)
	--: returns(GitVersionedTextFiles)
	local branch_ref = "refs/heads/" .. dependencies.text_file_branch_name
	local run_git = create_git_command_function(dependencies)

	-- The ID that a ref has, or "".
	local function find_ref_version_id(ref_name)
		--: is(ref_name, String)
		--: returns(String, Nil)
		--: returns(Nil, StorageError)
		local output, git_error = run_git(git.for_each_ref.call({ git.for_each_ref.format("%(refname) %(objectname)"), git.for_each_ref.text(ref_name) }), READ_ONLY_GIT_COMMAND)
		if not output then return nil, git_error end
		-- A pattern also matches refs below it.
		for name, version_id in output:gmatch("(%S+) (%x+)\n") do if name == ref_name then return version_id, nil end end
		return "", nil
	end

	local function write_object(content)
		--: is(content, String)
		--: returns(String, Nil)
		--: returns(Nil, StorageError)
		local output, git_error = run_git(git.hash_object.call({ git.hash_object.w(), git.hash_object.stdin(), git.hash_object.no_filters() }), { git_input_text = content, may_change_repository = false, needs_network = false })
		if not output then return nil, git_error end
		return (output:gsub("%s+$", "")), nil
	end

	-- Returns the ID of a tree like tree_id ("" for none) with these changes, reading and writing only the directories that they are in; "" if nothing is left in it.
	-- object_ids_by_path: relative to the tree; "" removes the file.
	local function write_changed_tree(tree_id, object_ids_by_path)
		--: is(tree_id, String); is(object_ids_by_path, Map(String, String))
		--: returns(String, Nil)
		--: returns(Nil, StorageError)
		local listing, list_error = "", nil --: is(listing, Optional(String)); is(list_error, Optional(StorageError))
		if tree_id ~= "" then listing, list_error = run_git(git.ls_tree.call({ git.ls_tree.z(), git.ls_tree.full_tree(), git.ls_tree.text(tree_id) }), READ_ONLY_GIT_COMMAND) end
		if not listing then return nil, list_error or failures.service_unavailable end
		local entries_by_name, changes_by_directory = {}, {} --: is(entries_by_name, Map(String, GitTreeEntry)); is(changes_by_directory, Map(String, Map(String, String)))
		for _, entry in ipairs(parse_tree_entries(listing)) do entries_by_name[entry.tree_entry_path] = entry end
		for changed_path, object_id in pairs(object_ids_by_path) do
			local directory_name, rest = changed_path:match("^([^/]+)/(.+)$")
			if directory_name and rest then
				local directory_changes = changes_by_directory[directory_name] or {} --: is(directory_changes, Map(String, String))
				directory_changes[rest] = object_id
				changes_by_directory[directory_name] = directory_changes
			elseif object_id == "" then entries_by_name[changed_path] = nil
			else entries_by_name[changed_path] = { tree_entry_mode = "100644", tree_entry_type = "blob", tree_entry_object_id = object_id, tree_entry_path = changed_path } end
		end
		for directory_name, directory_changes in pairs(changes_by_directory) do
			local directory = entries_by_name[directory_name]
			local directory_id, tree_error = write_changed_tree(directory and directory.tree_entry_type == "tree" and directory.tree_entry_object_id or "", directory_changes)
			if not directory_id then return nil, tree_error end
			entries_by_name[directory_name] = directory_id ~= "" and { tree_entry_mode = "040000", tree_entry_type = "tree", tree_entry_object_id = directory_id, tree_entry_path = directory_name } or nil
		end
		local lines = {} --: is(lines, List(String))
		for name, entry in pairs(entries_by_name) do lines[#lines + 1] = ("%s %s %s\t%s\0"):format(entry.tree_entry_mode, entry.tree_entry_type, entry.tree_entry_object_id, name) end
		if #lines == 0 then return "", nil end
		local output, git_error = run_git(git.mktree.call({ git.mktree.z() }), { git_input_text = table.concat(lines), may_change_repository = false, needs_network = false })
		if not output then return nil, git_error end
		return (output:gsub("%s+$", "")), nil
	end

	local function move_branch(old_version_id, new_version_id)
		--: is(old_version_id, String); is(new_version_id, String)
		--: returns(versioned_text_files.NewestVersionReplacementOutcome, Nil)
		--: returns(Nil, StorageError)
		local output, git_error = run_git(git.for_each_ref.call({ git.for_each_ref.format("%(refname) %(worktreepath)"), git.for_each_ref.text(branch_ref) }), READ_ONLY_GIT_COMMAND)
		if not output then return nil, git_error end
		for name, working_tree_path in output:gmatch("(%S+) ([^\n]*)\n") do
			if name == branch_ref and working_tree_path ~= "" then return nil, reject_request("the branch is checked out in " .. working_tree_path) end
		end
		if old_version_id == "" then
			local is_bare, bare_error = run_git(git.rev_parse.call({ git.rev_parse.is_bare_repository() }), READ_ONLY_GIT_COMMAND)
			if not is_bare then return nil, bare_error end
			if not is_bare:find("true") then return nil, reject_request("the repository has a working tree") end
		end
		-- An empty old ID means that the branch must not exist yet: git-update-ref(1).
		local moved, move_error = run_git(git.update_ref.call({ git.update_ref.text(branch_ref), git.update_ref.text(new_version_id), git.update_ref.text(old_version_id) }), { git_input_text = nil, may_change_repository = true, needs_network = false })
		if moved then return "newest version replaced", nil end
		local newest_version_id = find_ref_version_id(branch_ref)
		if newest_version_id == new_version_id then return "newest version replaced", nil end
		if newest_version_id and newest_version_id ~= old_version_id then return "newest version outdated", nil end
		return nil, move_error
	end

	local function find_newest_version_id()
		--: returns(String, Nil)
		--: returns(Nil, StorageError)
		return find_ref_version_id(branch_ref)
	end

	local local_files = {
		find_newest_text_file_version_id = find_newest_version_id,
		read_text_files_of_version = function(version_id, path_prefixes)
			--: is(version_id, String); is(path_prefixes, List(String))
			if version_id == "" or #path_prefixes == 0 then return {}, nil end
			local arguments, reads_all_files = { git.ls_tree.r(), git.ls_tree.z(), git.ls_tree.full_tree(), git.ls_tree.text(version_id), git.ls_tree.raw("--") }, false
			for _, path_prefix in ipairs(path_prefixes) do reads_all_files = reads_all_files or path_prefix == "" end
			for _, path_prefix in ipairs(reads_all_files and {} or path_prefixes) do arguments[#arguments + 1] = git.ls_tree.raw(path_prefix) end
			local listing, list_error = run_git(git.ls_tree.call(arguments), READ_ONLY_GIT_COMMAND)
			if not listing then return nil, list_error end
			local paths, requested_ids = {}, {} --: is(paths, List(String)); is(requested_ids, List(String))
			for _, entry in ipairs(parse_tree_entries(listing)) do
				if entry.tree_entry_type == "blob" then paths[#paths + 1], requested_ids[#requested_ids + 1] = entry.tree_entry_path, entry.tree_entry_object_id .. "\n" end
			end
			if #paths == 0 then return {}, nil end
			local output, git_error = run_git(git.cat_file.call({ git.cat_file.batch() }), { git_input_text = table.concat(requested_ids), may_change_repository = false, needs_network = false })
			if not output then return nil, git_error end
			local files, position = {}, 1 --: is(files, versioned_text_files.TextFileByPath)
			for _, file_path in ipairs(paths) do
				local size_text, content_start = output:match("^%x+ blob (%d+)\n()", position)
				local size = tonumber(size_text or "")
				if not size or not content_start then return nil, reject_request("git has no content for " .. file_path) end
				files[file_path] = output:sub(content_start, content_start + size - 1)
				position = content_start + size + 1
			end
			return files, nil
		end,
		list_text_file_versions = function(first_version_id, max_count)
			--: is(first_version_id, String); is(max_count, Number)
			if first_version_id == "" or max_count < 1 then return {}, nil end
			local output, git_error = run_git(git.log.call({ git.log.raw("--no-show-signature"), git.log.raw("--no-color"), git.log.raw("-z"), git.log.raw(("--max-count=%d"):format(max_count)), git.log.raw("--format=tformat:%H%x00%P%x00%an%x00%at%x00%B"), git.log.text(first_version_id), git.log.raw("--") }), READ_ONLY_GIT_COMMAND)
			if not output then return nil, git_error end
			local versions = {} --: is(versions, List(versioned_text_files.TextFileVersion))
			for version_id, parents, author, saved_at, description in output:gmatch("(%x+)%z([%x ]*)%z([^%z]*)%z(%d*)%z([^%z]*)%z") do
				local parent_ids = {} --: is(parent_ids, List(String))
				for parent_id in parents:gmatch("%x+") do parent_ids[#parent_ids + 1] = parent_id end
				versions[#versions + 1] = { text_file_version_id = version_id, parent_text_file_version_ids = parent_ids, text_file_version_description = (description:gsub("\n$", "")), text_file_version_author = author, text_file_version_saved_at_unix_seconds = tonumber(saved_at) or 0 }
			end
			return versions, nil
		end,
		save_text_file_version = function(request)
			--: is(request, versioned_text_files.TextFileVersionRequest)
			local old_version_id, object_ids_by_path = request.expected_newest_version_id, {} --: is(object_ids_by_path, Map(String, String))
			local newest_version_id, find_error = find_newest_version_id()
			if not newest_version_id then return nil, find_error end
			if newest_version_id ~= old_version_id then return { saved_text_file_version_id = nil }, nil end
			for _, removed_path in ipairs(request.removed_text_file_paths) do object_ids_by_path[removed_path] = "" end
			for file_path, content in pairs(request.replaced_text_files) do
				if not is_valid_text_file_path(file_path) then return nil, reject_request("not a path for a text file: " .. file_path) end
				local object_id, object_error = write_object(content)
				if not object_id then return nil, object_error end
				object_ids_by_path[file_path] = object_id
			end
			local old_tree_id = "" --: is(old_tree_id, String)
			if old_version_id ~= "" then
				local tree_output, tree_error = run_git(git.rev_parse.call({ git.rev_parse.verify(), git.rev_parse.text(old_version_id .. "^{tree}") }), READ_ONLY_GIT_COMMAND)
				if not tree_output then return nil, tree_error end
				old_tree_id = tree_output:gsub("%s+$", "")
			end
			local tree_id, tree_error = write_changed_tree(old_tree_id, object_ids_by_path)
			if not tree_id then return nil, tree_error end
			if tree_id == "" then
				local empty_tree, empty_error = run_git(git.mktree.call({}), { git_input_text = "", may_change_repository = false, needs_network = false })
				if not empty_tree then return nil, empty_error end
				tree_id = empty_tree:gsub("%s+$", "")
			end
			local arguments = { git.commit_tree.text(tree_id) }
			if old_version_id ~= "" then arguments[#arguments + 1] = git.commit_tree.p(old_version_id) end
			local joined_version_id = request.joined_version_id
			if joined_version_id then arguments[#arguments + 1] = git.commit_tree.p(joined_version_id) end
			local commit_output, commit_error = run_git(git.commit_tree.call(arguments), { git_input_text = request.requested_version_description, may_change_repository = false, needs_network = false })
			if not commit_output then return nil, commit_error end
			local new_version_id = commit_output:gsub("%s+$", "")
			local move_outcome, move_error = move_branch(old_version_id, new_version_id)
			if not move_outcome then return nil, move_error end
			return { saved_text_file_version_id = move_outcome == "newest version replaced" and new_version_id or nil }, nil
		end,
	} --: is(local_files, versioned_text_files.VersionedTextFiles)

	local function check_copy_name(copy_name)
		--: is(copy_name, String)
		--: returns(Optional(failures.RequestRejected))
		if copy_name:find("^%w[%w._-]*$") and not copy_name:find("..", 1, true) then return nil end
		return reject_request("not the name of a remote repository: " .. copy_name)
	end
	local exchange = {
		fetch_newest_version_of_copy = function(copy_name)
			--: is(copy_name, String)
			local name_error = check_copy_name(copy_name)
			if name_error then return nil, name_error end
			local listing, list_error = run_git(git.ls_remote.call({ git.ls_remote.raw("--quiet"), git.ls_remote.text(copy_name), git.ls_remote.text(branch_ref) }), { git_input_text = nil, may_change_repository = false, needs_network = true })
			if not listing then return nil, list_error end
			if listing == "" then return "", nil end
			local copy_ref = "refs/remotes/" .. copy_name .. "/" .. dependencies.text_file_branch_name
			local fetched, fetch_error = run_git(git.fetch.call({ git.fetch.raw("--quiet"), git.fetch.raw("--no-tags"), git.fetch.text(copy_name), git.fetch.raw("+" .. branch_ref .. ":" .. copy_ref) }), { git_input_text = nil, may_change_repository = true, needs_network = true })
			if not fetched then return nil, fetch_error end
			return find_ref_version_id(copy_ref)
		end,
		send_newest_version_to_copy = function(copy_name)
			--: is(copy_name, String)
			local name_error = check_copy_name(copy_name)
			if name_error then return nil, name_error end
			local newest_version_id, find_error = find_newest_version_id()
			if not newest_version_id then return nil, find_error end
			if newest_version_id == "" then return "newest version replaced", nil end
			local sent, send_error = run_git(git.push.call({ git.push.raw("--quiet"), git.push.raw("--no-follow-tags"), git.push.text(copy_name), git.push.raw(newest_version_id .. ":" .. branch_ref) }), { git_input_text = nil, may_change_repository = true, needs_network = true })
			if sent then return "newest version replaced", nil end
			if send_error.discriminator == "request rejected" and send_error.rejection_message:find("[rejected]", 1, true) then return "newest version outdated", nil end
			return nil, send_error
		end,
		list_newest_common_version_ids = function(first_version_id, second_version_id)
			--: is(first_version_id, String); is(second_version_id, String)
			local common_ids = {} --: is(common_ids, List(String))
			if first_version_id == "" or second_version_id == "" then return common_ids, nil end
			local output, git_error = run_git(git.merge_base.call({ git.merge_base.all(), git.merge_base.text(first_version_id), git.merge_base.text(second_version_id) }), READ_ONLY_GIT_COMMAND)
			if not output then
				-- It exits with 1 and says nothing if there is none.
				if git_error.discriminator == "request rejected" and git_error.rejection_message == "" then return common_ids, nil end
				return nil, git_error
			end
			for version_id in output:gmatch("%x+") do common_ids[#common_ids + 1] = version_id end
			return common_ids, nil
		end,
		advance_to_text_file_version = function(old_version_id, new_version_id)
			--: is(old_version_id, String); is(new_version_id, String)
			if old_version_id ~= "" then
				local _, ancestor_error = run_git(git.merge_base.call({ git.merge_base.is_ancestor(), git.merge_base.text(old_version_id), git.merge_base.text(new_version_id) }), READ_ONLY_GIT_COMMAND)
				if ancestor_error then return nil, reject_request("the version wasn't made from the newest one") end
			end
			return move_branch(old_version_id, new_version_id)
		end,
	} --: is(exchange, versioned_text_files.TextFileVersionExchange)
	return { local_versioned_text_files = local_files, text_file_version_exchange = exchange }
end

return M
