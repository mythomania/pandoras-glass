-- Shows a file that contains files, such as a ZIP, as the folder that is in it (docs/archives.md). What shows it is the Way for folders.
--
--   archive({ folder }) -> a Way. folder: everything.ways.folder's Way
local disk = require("everything.disk")
local kinds = require("files.kinds")
local results = require("results")
local thing = require("everything.thing")
local way = require("everything.way")

--: Options = { folder = way.Way }

local KIND = "folders.folder.Folder"

return function(o)
	--: is(o, Options)
	local function open(around, told)
		--: is(around, way.Around); is(told, Function({ Optional(way.View) }, {}))
		local folder_at = disk.inside_at_of(around.reach, thing.place(around.thing.at))
		if not folder_at then return told(nil) end
		around.reach.find(folder_at, function(found)
			if found.is ~= "done" then
				-- Of what is an archive by its name, people want to know why it doesn't open as one.
				if kinds.of(around.thing.name) == "archive" then around.refuse(results.why(found)) end
				return told(nil)
			end
			local one = thing.read(around.types, found.value.type, found.value.value)
			local part = one and thing.part(around.types, one, KIND)
			if not part then return told(nil) end
			-- This table was made for this call alone, and the Way for folders always shows something once the folder was found.
			around.part = { at = folder_at, seen = found.value.at, type = part.type, name = around.thing.name, value = part.value, can = part.can }
			o.folder.open(around, told)
		end)
	end
	--: is_function(open, { way.Around, Function({ Optional(way.View) }, {}) }, {})
	local own = { id = "archive", shows = "files.file.File", open = open } --: is(own, way.Way)
	return own
end
