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
--   State.discriminator: "waiting": for its turn, for the other side, or for the next try: why. "loading". "paused". "complete". "failed": why: it won't be tried again by itself
--     name: as far as it's known. done_bytes, total_bytes: nil: nobody knows yet. is_shared: others get it from here, as with torrents: pause ends that, too
--     files: paths in the folder, once they are known
local folders = require("folders.folder")
local results = require("results")

local M = {}

--: local Running = results.Operation
--: local Nothing = results.NoValue
--: LoadedFile = { path = String, size_bytes = Number, done_bytes = Number }
--: Stage = OneOf("waiting", "loading", "paused", "complete", "failed")
--: State = { stage = Stage, why = String, name = String, done_bytes = Number, total_bytes = Optional(Number), is_shared = Boolean, files = List(LoadedFile) }
local Download = {} --: is_interface(Download)
function Download.read_state(on_download_read_state_result)
	--: is(on_download_read_state_result, results.ResultCallback(State))
	--: returns(Running)
end
function Download.follow(download_follow_event_listener)
	--: is(download_follow_event_listener, results.EventListener(State))
	--: returns(Running)
end
function Download.pause(on_download_pause_result)
	--: is(on_download_pause_result, results.ResultCallback(Nothing))
	--: returns(Running)
end
function Download.go_on(on_download_go_on_result)
	--: is(on_download_go_on_result, results.ResultCallback(Nothing))
	--: returns(Running)
end
function Download.remove(on_download_remove_result)
	--: is(on_download_remove_result, results.ResultCallback(Nothing))
	--: returns(Running)
end
local Downloads = {} --: is_interface(Downloads)
function Downloads.start(download_address, on_downloads_start_result)
	--: is(download_address, String)
	--: is(on_downloads_start_result, results.ResultCallback(Download))
	--: returns(Running)
end
Downloads.start_torrent = {} --: is_interface_field(Downloads.start_torrent, Optional(Function({ results.Content(String), results.ResultCallback(Download) }, { Running })))
function Downloads.list(on_downloads_list_result)
	--: is(on_downloads_list_result, results.ResultCallback(List(Download)))
	--: returns(Running)
end
Downloads.limit_speed = {} --: is_interface_field(Downloads.limit_speed, Optional(Function({ Optional(Number), results.ResultCallback(Nothing) }, { Running })))

function M.is_same(a, b)
	--: is(a, State)
	--: is(b, State)
	--: returns(Boolean)
	if a.stage ~= b.stage or a.why ~= b.why or a.name ~= b.name or a.done_bytes ~= b.done_bytes or a.total_bytes ~= b.total_bytes or a.is_shared ~= b.is_shared or #a.files ~= #b.files then return false end
	for i, one in ipairs(a.files) do
		local other = b.files[i]
		if not other or one.path ~= other.path or one.done_bytes ~= other.done_bytes then return false end
	end
	return true
end

-- For impls whose other side can only be asked: follows by asking every poll_ms.
function M.following(tools, read_state, poll_ms, follower)
	--: is(tools, results.EventLoop)
	--: is(read_state, Function({ results.ResultCallback(State) }, { Running }))
	--: is(poll_ms, Number)
	--: is(follower, results.EventListener(State))
	--: returns(Running)
	local steps, own, last, is_first = results.create_operation_sequence(), results.create_order_enforcing_listener(follower), nil, true
	--: is(last, Optional(State))
	local function look()
		--: returns()
		if steps.is_canceled() then return end
		steps.set_current_operation(read_state(function(result)
			if steps.is_canceled() then return end
			if result.discriminator == "done" then
				own.on_started({ can_have_missed_events = not is_first })
				is_first = false
				local before = last
				if not before or not M.is_same(before, result.value) then own.on_event(result.value) end
				last = result.value
			else own.on_interrupted(results.error_message_from_result(result)) end
			tools.schedule(look, tools.now_ms() + poll_ms)
		end))
	end
	tools.schedule(look, tools.now_ms())
	return steps.operation
end

-- For impls: removes "a/b/c" from a folder, and what was around it if nothing else is in there. It's fine if there is none.
function M.remove_file(folder, path, told)
	--: is(folder, folders.Folder)
	--: is(path, String)
	--: is(told, results.ResultCallback(Nothing))
	--: returns(Running)
	local steps = results.create_operation_sequence()
	local above, below = path:match("^([^/]+)/(.*)$")
	steps.set_current_operation(results.list_all_ignoring_data_losses(folder.list, function(listed)
		--: is(listed, results.Result(List(folders.Entry)))
		if listed.discriminator ~= "done" then return told(listed) end
		for _, one in ipairs(listed.value) do
			if one.name ~= (above or path) then continue end
			if one.discriminator == "folder" and below then
				return steps.set_current_operation(M.remove_file(one, below, function(result)
					if result.discriminator ~= "done" then return told(result) end
					local remove_if_empty = one.remove_if_empty
					if remove_if_empty then steps.set_current_operation(remove_if_empty(function() told(results.success_without_value) end)) else told(results.success_without_value) end
				end))
			end
			if one.discriminator == "file" and not below then
				local remove = one.remove
				if remove then return steps.set_current_operation(remove(told)) end
				return told(results.failed("nothing can be removed there"))
			end
		end
		told(results.success_without_value)
	end))
	return steps.operation
end

M.Download, M.Downloads = Download, Downloads
M.download_interface_function_effects = {
	[Download.read_state] = { changes_nothing_observable = true },
	[Download.follow] = { changes_nothing_observable = true },
	[Download.pause] = { is_safe_to_repeat = true },
	[Download.go_on] = { is_safe_to_repeat = true },
	[Download.remove] = { is_safe_to_repeat = true, destroys_irrecoverably = true },
	[Downloads.list] = { changes_nothing_observable = true },
	[Downloads.limit_speed] = { is_safe_to_repeat = true },
}
--: is(M.download_interface_function_effects, Map(InterfaceMember, results.InterfaceFunctionEffects))

return M
