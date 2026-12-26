-- Moving what has a path, for impls of files.trash.
--
--   moving({ at, files }) -> move(from, to, seen, told). at(path) -> a folder.Folder; files: files.on_disk's Files
--     from and to: paths on one disk; nothing may be at `to`. seen: the told_by that the entry had when a person saw it; nil: whatever is there. told(nil), or told(why)
local folder = require("folders.folder")
local on_disk = require("files.on_disk")
local paths = require("path")
local results = require("results")

--: Options = { at = Function({ String }, { folder.Folder }), files = on_disk.Files }

local function name_of(path)
	--: is(path, String)
	return path:match("[^/]*$") or path
end

local function moving(o)
	--: is(o, Options)
	local function move(from, to, seen, told)
		--: is(from, String); is(to, String); is(seen, Optional(String))
		--: is(told, Function({ Optional(String) }, {}))
		folder.find_seen(o.at(paths.dirname(from)), name_of(from), seen, function(found)
			if found.is ~= "done" then return told(results.why(found)) end
			local one, place = found.value, { folder = o.at(paths.dirname(to)), name = name_of(to) } --: is(place, folder.NewPlace)
			if one.is == "file" and one.move_to then one.move_to(place, function(moved) told(moved.is ~= "done" and results.why(moved) or nil) end)
			elseif one.is == "folder" and one.move_to then one.move_to(place, function(moved) told(moved.is ~= "done" and results.why(moved) or nil) end)
			else
				local ok, why = o.files.rename_to_free(from, to)
				told(not ok and (why or "it can't be moved") or nil)
			end
		end)
	end
	--: is_function(move, { String, String, Optional(String), Function({ Optional(String) }, {}) }, {})
	return move
end
--: is_function(moving, { Options }, { Function({ String, String, Optional(String), Function({ Optional(String) }, {}) }, {}) })

return moving
