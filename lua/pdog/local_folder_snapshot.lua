-- pdog.folder_snapshot for folders on the disks of this computer: from their outline (folders.disk_folder), so that things aren't written as JSON and read again before they're shown.
--
--   listed_here({ disk, reached, reach, types, path_of }) -> { list, glance }. disk: of sys.create_disk_folders. reached: what `reach` is made of. path_of(at): nil: it isn't on a disk of this computer
--     list: list(folder_at, before, told, with_hidden): as listed.list, for any folder. before: the Listed that was shown until now, or nil
--     glance(folder_at, most, told): how many things are in it, and the first names; or told(nil): it has to be listed
local described = require("web.type_descriptions")
local folder_codec = require("folders.folder_codec")
local folders = require("folders.folder")
local json = require("web.json")
local listed = require("pdog.folder_snapshot")
local on_disk = require("folders.disk_folder")
local reaching = require("web.resource_server")
local reaching_here = require("pdog.resource_client")
local thing = require("pdog.resource")

--: extends(on_disk.CompactListing, listed.Known)
--: extends(on_disk.FolderSummary, listed.Glance)
local Disk = {} --: is_interface(Disk)
function Disk.read_compact_listing(folder_address, on_listing_read)
	--: is(folder_address, String); is(on_listing_read, Function({ Optional(on_disk.CompactListing), String }, {}))
	--: returns()
end
function Disk.read_folder_summary(folder_address, max_entry_names, on_summary_read)
	--: is(folder_address, String); is(max_entry_names, Number); is(on_summary_read, Function({ Optional(on_disk.FolderSummary), String }, {}))
	--: returns()
end
--: Options = { disk = Disk, reached = reaching.ResourceServer, reach = reaching_here.ResourceClient, types = described.TypeDescriptions, path_of = Function({ String }, { Optional(String) }) }
--: is_data_type(Options)
--: Here = { list = Function({ String, Optional(listed.Listed), Function({ Optional(listed.Listed), String }, {}), Optional(Boolean) }, {}), glance = Function({ String, Number, Function({ Optional(listed.Glance) }, {}) }, {}) }

return function(o)
	--: is(o, Options)
	-- The same as what comes of a list at its address, also for the hash in it.
	local function thing_of(folder_at, name, entry)
		--: is(folder_at, String); is(name, String); is(entry, folders.Entry)
		--: returns(Optional(thing.Resource))
		local text = o.reached:publish_resource(thing.in_folder(o.reach, folder_at, name), function(side, way) return folder_codec.Entry(side).write(entry, way) end)
		local value = text and json.parse_surrogateescape(text)
		return value ~= nil and thing.read(o.types, "folders.folder.Entry", value) or nil
	end
	local here = { list = function(folder_at, before, told, with_hidden)
		local path = o.path_of(folder_at)
		if not path then return listed.list(o.reach, o.types, folder_at, told, with_hidden) end
		o.disk.read_compact_listing(path, function(own, why)
			if not own then return told(nil, why) end
			told(listed.new(own, function(i)
				local name, entry = own.names[i], own.find_entry_at_index(i)
				return name and entry and thing_of(thing.strip_version(folder_at), name, entry) or nil
			end, before, with_hidden), "")
		end)
	end, glance = function(folder_at, most, told)
		local path = o.path_of(folder_at)
		if not path then return told(nil) end
		o.disk.read_folder_summary(path, most, function(own) told(own) end)
	end } --: is(here, Here)
	return here
end
