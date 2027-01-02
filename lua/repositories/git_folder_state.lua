-- What Git says of a folder (repositories.folder_state), by running `git status` for that folder alone and one question about its branch. Nothing is committed, staged,
-- fetched or written: the index isn't refreshed on disk either (GIT_OPTIONAL_LOCKS).
--
--   git_folder_state({ files, start, max_seconds }) -> a FolderStates
--     files: as linux.system has them. start() -> what a run needs, or nil if git can't be run now: program: git, as commands.process_runner opens it. place(path): a Place
--       to read at that path. reads: what git gets besides the repository, such as the person's own settings for it. environment: what it gets of this program's
--     max_seconds: a status that takes longer is stopped, and says so
--
-- A repository's own settings can name programs that `git status` starts (core.fsmonitor, the clean filter of an attribute), and a repository can come from anybody. So
-- `start` is to hand a program that is shut in; core.fsmonitor is switched off besides, as it would be asked for nothing here.
-- Cost: the folders above the folder are looked at for ".git", one after the other; then git reads the index, which is as long as the repository has files, and looks at
-- the files below the folder only. What it writes is as long as what isn't as in the last commit below the folder; what is kept of it is one entry for each thing
-- directly in the folder. The branch is read from HEAD, and how far it is ahead and behind is one walk between the two branches, in a run of its own.
-- A repository in a folder that's called otherwise ($GIT_DIR) isn't found. Submodules are told by their commit only; what isn't saved in them isn't looked at.
local commands = require("commands.process_runner")
local on_disk = require("files.file_system")
local places = require("commands.path_capabilities")
local states = require("repositories.folder_state")

--: GitRunConfiguration = {
--:   program = commands.Program,
--:   create_read_capability = Function({ String }, { places.PathCapability }),
--:   read_capabilities = List(places.PathCapability),
--:   environment = List(String),
--: }
--: is_data_type(GitRunConfiguration)
--: Options = {
--:   files = on_disk.FileSystem,
--:   start = Function({}, { Optional(GitRunConfiguration) }),
--:   max_seconds = Number,
--: }
--: is_data_type(Options)
-- root: the outermost folder of the working tree. own: git's folder for this working tree, which has HEAD. common: the one that all working trees of the repository share.
--: Found = { root = String, own = String, common = String }

local M = {}

-- For each process of git. The index of a repository with a million files has about 100 MB.
local MEMORY = 2 ^ 31
-- Without these, a run could wait for a person, or write.
local ENVIRONMENT = { "GIT_OPTIONAL_LOCKS=0", "GIT_TERMINAL_PROMPT=0", "GIT_LITERAL_PATHSPECS=1", "GIT_CONFIG_COUNT=1", "GIT_CONFIG_KEY_0=core.fsmonitor", "GIT_CONFIG_VALUE_0=false" }
--: is(ENVIRONMENT, List(String))

local function joined(folder, name)
	--: is(folder, String); is(name, String)
	--: returns(String)
	if name:find("^/") then return name end
	return (folder == "/" and "" or folder) .. "/" .. name
end

-- The repository that a folder is in, from the nearest folder at or above it that has something called ".git"; nil: none.
local function find(files, folder)
	--: is(files, on_disk.FileSystem); is(folder, String)
	--: returns(Optional(Found))
	local at = folder --: is(at, String)
	while true do
		local git = joined(at, ".git")
		local kind = files.find_file_type(git)
		if kind == "dir" then return { root = at, own = git, common = git } end
		if kind == "file" then
			-- A working tree beside the first, or a submodule: the file names git's folder for it.
			local named = (files.read_file(git) or ""):match("^gitdir: ([^\r\n]+)")
			if not named then return nil end
			local own = joined(at, named)
			local shared = (files.read_file(own .. "/commondir") or ""):match("^([^\r\n]+)")
			local found = { root = at, own = own, common = shared and joined(own, shared) or own } --: is(found, Found)
			return found
		end
		local parent = at:match("^(.+)/[^/]+$") or (at ~= "/" and at:find("^/") and "/" or nil)
		if not parent then return nil end
		at = parent
	end
end

-- Takes one record of `git status --porcelain=v2 -z --no-renames` into `found`, for a folder whose path in the repository is `prefix` ("" or ending in "/").
-- -> what holds for everything in the folder, if the record says that of a folder around it.
function M.parse_status_record(record, prefix, found)
	--: is(record, String); is(prefix, String); is(found, Map(String, states.Status))
	--: returns(Optional(states.Status))
	local kind = record:sub(1, 1)
	local path, status = nil, nil --: is(path, Optional(String)); is(status, Optional(states.Status))
	if kind == "?" then path, status = record:sub(3), "new"
	elseif kind == "!" then path, status = record:sub(3), "ignored"
	elseif kind == "1" then
		path = record:match("^1 %S+ %S+ %S+ %S+ %S+ %S+ %S+ (.+)$")
		status = record:sub(3, 3) == "A" and "new" or "changed"
	elseif kind == "u" then path, status = record:match("^u %S+ %S+ %S+ %S+ %S+ %S+ %S+ %S+ %S+ (.+)$"), "conflicted" end
	if not path or not status then return nil end
	if path:sub(1, #prefix) ~= prefix or #path == #prefix then
		-- Only what is new or ignored is told as a whole folder.
		if path:sub(-1) == "/" and prefix:sub(1, #path) == path and kind ~= "1" and kind ~= "u" then return status end
		return nil
	end
	local name, below = path:sub(#prefix + 1):match("^([^/]+)/?(.*)$")
	if not name then return nil end
	if below ~= "" then
		-- Something ignored in a folder says nothing of the folder; anything else in it makes the folder differ from the last commit.
		if status == "ignored" then return nil end
		if status ~= "conflicted" then status = "changed" end
	end
	found[name] = states.worse(found[name], status)
	return nil
end

-- "ahead 1, behind 2" of `%(upstream:track,nobracket)` -> both counts; of a branch that is level, 0 and 0; nil: the other branch is gone.
function M.track(text)
	--: is(text, String)
	--: returns(Optional(Number), Optional(Number))
	if text:find("gone", 1, true) then return nil, nil end
	return tonumber(text:match("ahead (%d+)") or "0"), tonumber(text:match("behind (%d+)") or "0")
end

function M.new(o)
	--: is(o, Options)
	--: returns(states.FolderStates)
	local files = o.files
	local own = { label = "Git", read = function(folder, heard)
		local found = find(files, folder)
		if not found then return nil end
		local started = o.start()
		if not started then
			heard.on_ended("Git can't be run.")
			return function() end
		end
		local program, root = started.program, started.create_read_capability(found.root)
		local inside = folder ~= found.root and folder:sub(#found.root + (found.root == "/" and 1 or 2)) or ""
		local directory = inside ~= "" and root.create_child(inside) or root
		if not directory then
			heard.on_ended("Git can't be run in this folder.")
			return function() end
		end
		local given = {} --: is(given, List(places.PathCapability))
		for i, one in ipairs(started.read_capabilities) do given[i] = one end
		-- Git's own folder of another working tree is outside of this one.
		if found.own:sub(1, #found.root + 1) ~= found.root .. "/" then
			given[#given + 1] = started.create_read_capability(found.common)
			if found.own:sub(1, #found.common + 1) ~= found.common .. "/" then given[#given + 1] = started.create_read_capability(found.own) end
		end
		local environment = {} --: is(environment, List(String))
		for _, one in ipairs(started.environment) do environment[#environment + 1] = one end
		for _, one in ipairs(ENVIRONMENT) do environment[#environment + 1] = one end
		local how = { process_working_directory = directory, environment = environment, allows_network = false, resource_limits = { max_memory_bytes = MEMORY, max_duration_seconds = o.max_seconds } } --: is(how, commands.RunOptions)
		local runs, is_stopped = {}, false --: is(runs, List(commands.RunningProcess))

		-- Where it stands: the branch from HEAD at once, and how far it is from the other branch when git has counted.
		local head = files.read_file(found.own .. "/HEAD") or ""
		local branch = head:match("^ref: refs/heads/([^\r\n]+)")
		local place = { branch = branch, version = not branch and head:match("^(%x%x%x%x%x%x%x)%x+") or nil } --: is(place, states.BranchStatus)
		heard.on_branch_status(place)
		if branch then
			local said = {} --: is(said, List(String))
			local run = program:run({ program = program.name, arguments = { "for-each-ref", "--format=%(upstream:short)%00%(upstream:track,nobracket)", "refs/heads/" .. branch }, path_capabilities = given }, how, {
				on_output = function(bytes) said[#said + 1] = bytes end, on_exit = function(ending)
					if is_stopped or ending.process_exit_code ~= 0 then return end
					local upstream, track = table.concat(said):match("^([^%z\n]+)%z([^\n]*)")
					if not upstream then return end
					local ahead, behind = M.track(track or "")
					heard.on_branch_status({ branch = branch, upstream = upstream, ahead_count = ahead, behind_count = behind })
				end })
			if run then runs[#runs + 1] = run end
		end

		local prefix = inside ~= "" and inside .. "/" or ""
		local items, all, rest, complaint = {}, nil, "", {} --: is(items, Map(String, states.Status)); is(all, Optional(states.Status)); is(complaint, List(String))
		local run, why = program:run({ program = program.name, arguments = { "status", "--porcelain=v2", "-z", "--no-renames", "--untracked-files=normal", "--ignored=matching", "--ignore-submodules=dirty", "--", "." }, path_capabilities = given }, how, {
			on_output = function(bytes)
				if is_stopped then return end
				local text, from = rest .. bytes, 1
				while true do
					local to = text:find("\0", from, true)
					if not to then break end
					all = states.worse(all, M.parse_status_record(text:sub(from, to - 1), prefix, items))
					from = to + 1
				end
				rest = text:sub(from)
				heard.items(items, all)
			end, on_stderr = function(bytes) if #complaint < 16 then complaint[#complaint + 1] = bytes end end, on_exit = function(ending)
				if is_stopped then return end
				if ending.has_exceeded_time_limit then return heard.on_ended("Git took more than " .. o.max_seconds .. " seconds to look through this folder.") end
				if ending.process_exit_code ~= 0 then return heard.on_ended((table.concat(complaint):match("^[^\n]+") or "git status failed")) end
				heard.items(items, all)
				heard.on_ended(nil)
			end })
		if run then runs[#runs + 1] = run else heard.on_ended(why or "Git can't be run.") end
		return function()
			is_stopped = true
			for _, one in ipairs(runs) do one:stop() end
		end
	end } --: is(own, states.FolderStates)
	return own
end

return M
