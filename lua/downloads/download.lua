-- What is being loaded from somewhere, which can be paused and go on later, also after a restart. The files get into the folder that whoever made these named, and
-- only complete ones are called what they should be.
--
--   Downloads:
--     start(address, told): of a file ("https://..."), or of a torrent ("magnet:...") where start_torrent is
--     start_torrent(content, told): what is in a .torrent file; nil: these can't
--     list(told): all that weren't removed, also complete ones
--     limit_speed(bytes_per_second, told): of all together; nil: as fast as it goes. nil: these can't
--   Download:
--     read_state(told). follow(follower): its State, as it is at first and after each change
--     pause(told): what is there stays. go_on(told): from there on, if that's possible, or else from the start. It also tries one again that failed
--     remove(told): it's no longer in the list. Complete files stay, and what is there of others goes
--   State.is: "waiting": for its turn, for the other side, or for the next try: why. "loading". "paused". "complete". "failed": why: it won't be tried again by itself
--     name: as far as it's known. done_bytes, total_bytes: nil: nobody knows yet. is_shared: others get it from here, as with torrents: pause ends that, too
--     files: paths in the folder, once they are known
local folders = require("folders.folder")
local results = require("results")

local M = {}

--: local Running = results.Running
--: local Nothing = results.Nothing
--: LoadedFile = { path = String, size_bytes = Number, done_bytes = Number }
--: Stage = OneOf("waiting", "loading", "paused", "complete", "failed")
--: State = { is = Stage, why = String, name = String, done_bytes = Number, total_bytes = Optional(Number), is_shared = Boolean, files = List(LoadedFile) }
--: Download = { read_state = results.ReadOnly(Function({ results.Told(State) }, { Running })), follow = results.ReadOnly(Function({ results.Follower(State) }, { Running })), pause = results.Idempotent(Function({ results.Told(Nothing) }, { Running })), go_on = results.Idempotent(Function({ results.Told(Nothing) }, { Running })),
--:   remove = results.Idempotent(results.Destructive(Function({ results.Told(Nothing) }, { Running }))) }
--: Downloads = { start = Function({ String, results.Told(Download) }, { Running }), start_torrent = Optional(Function({ results.Content(String), results.Told(Download) }, { Running })), list = results.ReadOnly(Function({ results.Told(List(Download)) }, { Running })),
--:   limit_speed = Optional(results.Idempotent(Function({ Optional(Number), results.Told(Nothing) }, { Running }))) }

function M.is_same(a, b)
	--: is(a, State)
	--: is(b, State)
	if a.is ~= b.is or a.why ~= b.why or a.name ~= b.name or a.done_bytes ~= b.done_bytes or a.total_bytes ~= b.total_bytes or a.is_shared ~= b.is_shared or #a.files ~= #b.files then return false end
	for i, one in ipairs(a.files) do
		local other = b.files[i]
		if not other or one.path ~= other.path or one.done_bytes ~= other.done_bytes then return false end
	end
	return true
end
--: is_function(M.is_same, { State, State }, { Boolean })

-- For impls whose other side can only be asked: follows by asking every poll_ms.
function M.following(tools, read_state, poll_ms, follower)
	--: is(tools, results.Tools)
	--: is(read_state, Function({ results.Told(State) }, { Running }))
	--: is(poll_ms, Number)
	--: is(follower, results.Follower(State))
	local steps, own, last, is_first = results.steps(), results.steady(follower), nil, true
	--: is(last, Optional(State))
	local function look()
		if steps.is_stopped() then return end
		steps.now(read_state(function(result)
			if steps.is_stopped() then return end
			if result.is == "done" then
				own.started({ can_have_missed_some = not is_first })
				is_first = false
				local before = last
				if not before or not M.is_same(before, result.value) then own.heard(result.value) end
				last = result.value
			else own.interrupted(results.why(result)) end
			tools.wake(look, tools.now_ms() + poll_ms)
		end))
	end
	--: is_function(look, {}, {})
	tools.wake(look, tools.now_ms())
	return steps.running
end
--: is_function(M.following, { results.Tools, Function({ results.Told(State) }, { Running }), Number, results.Follower(State) }, { Running })

-- For impls: removes "a/b/c" from a folder, and what was around it if nothing else is in there. It's fine if there is none.
function M.remove_file(folder, path, told)
	--: is(folder, folders.Folder)
	--: is(path, String)
	--: is(told, results.Told(Nothing))
	local steps = results.steps()
	local above, below = path:match("^([^/]+)/(.*)$")
	steps.now(results.list_all(folder.list, function(listed)
		--: is(listed, results.Result(List(folders.Entry)))
		if listed.is ~= "done" then return told(listed) end
		for _, one in ipairs(listed.value) do
			if one.name ~= (above or path) then continue end
			if one.is == "folder" and below then
				return steps.now(M.remove_file(one, below, function(result)
					if result.is ~= "done" then return told(result) end
					local remove_if_empty = one.remove_if_empty
					if remove_if_empty then steps.now(remove_if_empty(function() told(results.nothing) end)) else told(results.nothing) end
				end))
			end
			if one.is == "file" and not below then
				local remove = one.remove
				if remove then return steps.now(remove(told)) end
				return told(results.failed("nothing can be removed there"))
			end
		end
		told(results.nothing)
	end))
	return steps.running
end
--: is_function(M.remove_file, { folders.Folder, String, results.Told(Nothing) }, { Running })

return M
