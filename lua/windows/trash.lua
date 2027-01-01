-- files.trash on Windows: the Recycle Bin.
--
--   trash({ at, c, memory, turns, files }) -> a Trash; at(path) -> a folder.Folder; c: c.win; turns: windows.event_loop'; files: files.file_system's Files
local folder = require("folders.folder")
local memories = require("bind.memory")
local moving = require("files.move_items")
local on_disk = require("files.file_system")
local paths = require("path")
local results = require("results")
local texts = require("windows.buffer_strings")
local trashes = require("files.trash")
local turns_of = require("windows.event_loop")
local win = require("c.win")

--: Options = { at = Function({ String }, { folder.Folder }), c = win.Library, memory = memories.Memory, turns = turns_of.M, files = on_disk.FileSystem }

local function trash(o)
	--: is(o, Options)
	--: returns(trashes.Trash)
	local c, files, text = o.c, o.files, texts(o.c, o.memory)

	local move = moving({ get_folder = o.at, files = files })
	local function name_of(path)
		--: is(path, String)
		--: returns(String)
		return path:match("[^/]*$") or path
	end

	local function put_there(path, told)
		--: is(path, String)
		--: is(told, trashes.TrashedPathCallback)
		--: returns()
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
			told(now, not now and name_of(path) .. " can't go to the Recycle Bin: " .. text.why(trouble) or "")
		end)
	end

	-- What Windows has noted of a "$R…" is in the "$I…" beside it. Microsoft doesn't say so, and what is left without the other isn't shown.
	local function forget(path)
		--: is(path, String)
		--: returns()
		local place, name = path:match("^(.*/)%$R([^/]+)$")
		if place and name then files.remove_file_or_link(place .. "$I" .. name) end
	end

	return { move_path_to_trash = function(path, seen, told)
		folder.get_entry_if_unchanged(o.at(paths.dirname(path)), name_of(path), seen, function(found)
			if found.discriminator ~= "done" then return told(nil, results.error_message_from_result(found)) end
			put_there(path, function(now, why)
				local there = now
				if not there or not seen then return told(there, why) end
				-- Windows takes what has the path by then, so what it took is looked at, too.
				folder.get_entry_if_unchanged(o.at(paths.dirname(there)), name_of(there), seen, function(after)
					if after.discriminator == "done" then return told(there, "") end
					move(there, path, nil, function(trouble)
						if not trouble then forget(there) end
						told(nil, name_of(path) .. " has changed since it was loaded" .. (trouble and ". The new version is now in the Recycle Bin" or ""))
					end)
				end)
			end)
		end)
	end, restore_from_trash = function(path, to, seen, told)
		move(path, to, seen, function(why)
			if not why then forget(path) end
			told(why)
		end)
	end, add_file_content = function(path, content, told)
		-- Windows only takes what lies somewhere, and notes that as its place: so it's a moment beside the other.
		local stem, ending = path:match("^(.+)(%.[^./]+)$")
		local number, free = 1, path
		while not files.is_path_free(free) do
			number = number + 1
			free = (stem or path) .. " " .. number .. (ending or "")
		end
		local ok, why = files.replace_file(free, content)
		if not ok then return told(nil, why or "it can't be written") end
		put_there(free, function(there, trouble)
			if not there then files.remove_file_or_link(free) end
			told(there, trouble)
		end)
	end, delete_permanently = function(path, seen, told)
		return folder.remove_entry_with_contents_if_unchanged(o.at(paths.dirname(path)), name_of(path), seen, function(gone)
			if gone.discriminator ~= "done" then return told(results.error_message_from_result(gone)) end
			forget(path)
			told(nil)
		end)
	end, is_in_trash = function(path) return path:upper():find("/$RECYCLE.BIN/", 1, true) ~= nil end }
end

return trash
