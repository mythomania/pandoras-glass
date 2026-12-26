-- files.trash on Windows: the Recycle Bin.
--
--   trash({ at, c, memory, turns, files }) -> a Trash; at(path) -> a folder.Folder; c: c.win; turns: windows.turns'; files: files.on_disk's Files
local folder = require("folders.folder")
local memories = require("bind.memory")
local on_disk = require("files.on_disk")
local paths = require("path")
local results = require("results")
local texts = require("windows.texts")
local trashes = require("files.trash")
local turns_of = require("windows.turns")
local win = require("c.win")

--: Options = { at = Function({ String }, { folder.Folder }), c = win.Library, memory = memories.Memory, turns = turns_of.M, files = on_disk.Files }

local function trash(o)
	--: is(o, Options)
	local c, files, text = o.c, o.files, texts(o.c, o.memory)

	local function put(path, told)
		--: is(path, String)
		--: is(told, trashes.Put)
		local own, code = c.win_trash(path)
		if not own then return told(nil, text.why(code)) end
		local trashing, now, trouble = own, nil, nil --: is(now, Optional(String)); is(trouble, Optional(Number))
		local stop = nil --: is(stop, Optional(Function({}, {})))
		stop = o.turns.watch(function()
			now, trouble = text.take(function(room) return c.win_trash_result(trashing, room) end)
			return now ~= nil or trouble ~= c.WIN_NOT_YET
		end, function()
			if stop then stop() end
			c.win_trash_close(trashing)
			told(now, not now and (path:match("[^/]*$") or path) .. " can't go to the Recycle Bin: " .. text.why(trouble) or "")
		end)
	end
	--: is(put, Function({ String, trashes.Put }, {}))

	-- What Windows has noted of a "$R…" is in the "$I…" beside it. Microsoft doesn't say so, and what is left without the other isn't shown.
	local function forget(path)
		--: is(path, String)
		local place, name = path:match("^(.*/)%$R([^/]+)$")
		if place and name then files.remove(place .. "$I" .. name) end
	end

	return { put = put, put_back = function(path, to, told)
		local ok, why = files.rename_to_free(path, to)
		if ok then forget(path) end
		told(not ok and (why or "it can't be moved") or nil)
	end, add = function(path, content, told)
		-- Windows only takes what lies somewhere, and notes that as its place: so it's a moment beside the other.
		local stem, ending = path:match("^(.+)(%.[^./]+)$")
		local number, free = 1, path
		while not files.is_free(free) do
			number = number + 1
			free = (stem or path) .. " " .. number .. (ending or "")
		end
		local ok, why = files.replace_file(free, content)
		if not ok then return told(why or "it can't be written") end
		put(free, function(there, trouble)
			if not there then files.remove(free) end
			told(not there and trouble or nil)
		end)
	end, delete = function(path, told)
		return folder.remove_at(o.at(paths.dirname(path)), path:match("[^/]*$") or "", function(gone)
			if gone.is ~= "done" then return told(results.why(gone)) end
			forget(path)
			told(nil)
		end)
	end, is_in = function(path) return path:upper():find("/$RECYCLE.BIN/", 1, true) ~= nil end }
end
--: is_function(trash, { Options }, { trashes.Trash })

return trash
