-- everything.listed for folders on the disks of this computer: from their outline (folders.on_disk), so that things aren't written as JSON and read again before they're shown.
--
--   listed_here({ disk, reached, reach, types, path_of }) -> { list, glance }. disk: of sys.disk_folders. reached: what `reach` is made of. path_of(at): nil: it isn't on a disk of this computer
--     list: list(folder_at, before, told, with_hidden): as listed.list, for any folder. before: the Listed that was shown until now, or nil
--     glance(folder_at, most, told): how many things are in it, and the first names; or told(nil): it has to be listed
local described = require("web.described")
local folder_carried = require("folders.folder_carried")
local folders = require("folders.folder")
local json = require("web.json")
local listed = require("everything.listed")
local on_disk = require("folders.on_disk")
local reaching = require("web.reaching")
local reaching_here = require("everything.reach")
local thing = require("everything.thing")

--: extends(on_disk.Outline, listed.Known)
--: extends(on_disk.Glance, listed.Glance)
--: Disk = { outline = Function({ String, Function({ Optional(on_disk.Outline), String }, {}) }, {}), glance = Function({ String, Number, Function({ Optional(on_disk.Glance), String }, {}) }, {}) }
--: Options = { disk = Disk, reached = reaching.Reached, reach = reaching_here.Reach, types = described.Types, path_of = Function({ String }, { Optional(String) }) }
--: Here = { list = Function({ String, Optional(listed.Listed), Function({ Optional(listed.Listed), String }, {}), Optional(Boolean) }, {}), glance = Function({ String, Number, Function({ Optional(listed.Glance) }, {}) }, {}) }

return function(o)
	--: is(o, Options)
	-- The same as what comes of a list at its address, also for the hash in it.
	local function thing_of(folder_at, name, entry)
		--: is(folder_at, String); is(name, String); is(entry, folders.Entry)
		local text = o.reached:put(thing.in_folder(o.reach, folder_at, name), function(side, way) return folder_carried.Entry(side).write(entry, way) end)
		local value = text and json.read_any(text)
		return value ~= nil and thing.read(o.types, "folders.folder.Entry", value) or nil
	end
	--: is_function(thing_of, { String, String, folders.Entry }, { Optional(thing.Thing) })
	local here = { list = function(folder_at, before, told, with_hidden)
		local path = o.path_of(folder_at)
		if not path then return listed.list(o.reach, o.types, folder_at, told, with_hidden) end
		o.disk.outline(path, function(own, why)
			if not own then return told(nil, why) end
			told(listed.new(own, function(i)
				local name, entry = own.names[i], own.entry(i)
				return name and entry and thing_of(thing.place(folder_at), name, entry) or nil
			end, before, with_hidden), "")
		end)
	end, glance = function(folder_at, most, told)
		local path = o.path_of(folder_at)
		if not path then return told(nil) end
		o.disk.glance(path, most, function(own) told(own) end)
	end } --: is(here, Here)
	return here
end
