-- Moves items by path, for implementations of files.trash.
--
--   moving({ at, files }) -> move(from, to, seen, told). at(path) -> a folder.Folder; files: files.file_system's Files
--     from and to: paths on the same disk; `to` must be free. seen: the entry's entity_tag when the user saw it; nil: any item. told(nil), or told(why)
local folder = require("folders.folder")
local on_disk = require("files.file_system")
local paths = require("path")
local results = require("results")

--: Options = { get_folder = Function({ String }, { folder.Folder }), files = on_disk.FileSystem }

local function name_of(path)
	--: is(path, String)
	--: returns(String)
	return path:match("[^/]*$") or path
end

local function moving(o)
	--: is(o, Options)
	--: returns(Function({ String, String, Optional(String), Function({ Optional(String) }, {}) }, {}))
	local function move(from, to, seen, told)
		--: is(from, String); is(to, String); is(seen, Optional(String))
		--: is(told, Function({ Optional(String) }, {}))
		--: returns()
		folder.get_entry_if_unchanged(o.get_folder(paths.dirname(from)), name_of(from), seen, function(found)
			if found.discriminator ~= "done" then return told(results.error_message_from_result(found)) end
			local one, place = found.value, { folder = o.get_folder(paths.dirname(to)), name = name_of(to) } --: is(place, folder.EntryDestination)
			if one.discriminator == "file" and one.move_to then one.move_to(place, function(moved) told(moved.discriminator ~= "done" and results.error_message_from_result(moved) or nil) end)
			elseif one.discriminator == "folder" and one.move_to then one.move_to(place, function(moved) told(moved.discriminator ~= "done" and results.error_message_from_result(moved) or nil) end)
			else
				local ok, why = o.files.rename_without_replacing(from, to)
				told(not ok and (why or "it can't be moved") or nil)
			end
		end)
	end
	return move
end

return moving
