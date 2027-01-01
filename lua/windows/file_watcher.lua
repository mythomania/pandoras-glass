-- Reports changes in folders without polling them (ReadDirectoryChangesW).
local memories = require("bind.memory")
local on_disk = require("files.file_system")
local buffer_strings = require("windows.buffer_strings")
local event_loops = require("windows.event_loop")
local win = require("c.win")

local BUFFER_BYTES = 65536

--: FileWatcherDependencies = { c = win.Library, memory = memories.Memory, event_loop = event_loops.WindowsEventLoop }

-- The returned function watches a folder, but not its subfolders. It returns a function that stops watching, or nil and an error message.
-- The callback gets "changed" with the name of a file; or, with an empty name, "lost" if events were missed, or "gone" if the folder
-- doesn't exist anymore.
return function(dependencies)
	--: is(dependencies, FileWatcherDependencies)
	--: returns(Function({ String, on_disk.FileSystemEventCallback }, { Optional(Function({}, {})), Optional(String) }))
	local c = dependencies.c
	local error_message_from_code = buffer_strings(c, dependencies.memory).error_message_from_code
	local function watch_folder(path, callback)
		--: is(path, String); is(callback, on_disk.FileSystemEventCallback)
		--: returns(Optional(Function({}, {})), Optional(String))
		if path:find("\0", 1, true) then return nil, "no file has a zero in its name" end
		local win_watch, error_code = c.win_watch_folder(path, 0)
		if not win_watch then return nil, path .. ": " .. error_message_from_code(error_code) end
		local buffer, byte_count, is_stopped = dependencies.memory.Bytes(BUFFER_BYTES), 0, false
		local file_info = dependencies.memory.Doubles(c.WIN_ABOUT)
		local stop = dependencies.event_loop.watch(function()
			if byte_count == 0 then byte_count = c.win_watch_next(win_watch, buffer) end
			return byte_count > 0
		end, function()
			local names = buffer:text(0, byte_count)
			byte_count = 0
			if names == "\0" then
				local is_folder = c.win_look(path, 1, file_info) and file_info:get(0) == c.WIN_FOLDER
				return callback(is_folder and "lost" or "gone", "")
			end
			for name in names:gmatch("[^%z]+") do
				if not is_stopped then callback("changed", name) end
			end
		end)
		return function()
			if is_stopped then return end
			is_stopped = true
			stop()
			c.win_watch_close(win_watch)
		end, nil
	end
	return watch_folder
end
