-- Hears of files that change, without asking again and again.
--
--   watching({ c, memory, turns, log }) -> file; as windows.system has them
--   file(path, heard) -> stop, or nil and why. path: of a folder. heard: files.file_system's Heard, with "changed", "lost" or "gone". Folders in it aren't watched
local memories = require("bind.memory")
local on_disk = require("files.file_system")
local texts = require("windows.buffer_strings")
local turns_of = require("windows.event_loop")
local win = require("c.win")

local ROOM = 65536

--: Options = { c = win.Library, memory = memories.Memory, turns = turns_of.M }

return function(opts)
	--: is(opts, Options)
	local c = opts.c
	local why = texts(c, opts.memory).why
	local function file(path, heard)
		--: is(path, String); is(heard, on_disk.FileSystemEventCallback)
		--: returns(Optional(Function({}, {})), Optional(String))
		if path:find("\0", 1, true) then return nil, "no file has a zero in its name" end
		local own, code = c.win_watch_folder(path, 0)
		if not own then return nil, path .. ": " .. why(code) end
		local room, came, is_over = opts.memory.Bytes(ROOM), 0, false
		local about = opts.memory.Doubles(c.WIN_ABOUT)
		local stop = opts.turns.watch(function()
			if came == 0 then came = c.win_watch_next(own, room) end
			return came > 0
		end, function()
			local names = room:text(0, came)
			came = 0
			if names == "\0" then
				local is_there = c.win_look(path, 1, about) and about:get(0) == c.WIN_FOLDER
				return heard(is_there and "lost" or "gone", "")
			end
			for name in names:gmatch("[^%z]+") do
				if not is_over then heard("changed", name) end
			end
		end)
		return function()
			if is_over then return end
			is_over = true
			stop()
			c.win_watch_close(own)
		end, nil
	end
	return file
end
