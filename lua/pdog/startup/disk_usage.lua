-- What takes up the space in a folder of this computer's disks, measured by the disk's process (docs/lists.md, "Disk usage").
--
--   space(disk) -> measure(folder_at) -> a search.item_list Listing (disks.disk_usage's), or nil: the folder there isn't on such a disk, so it's measured through its lists
--     disk: linux.system's create_disk_folders()
local disks = require("pdog.disk")
local on_disk = require("folders.disk_folder")
local space_use = require("disks.disk_usage")
local codec = require("web.codec")
local resource_opener_codec = require("pdog.resource_opener_codec")
local disk_addresses = disks.create_disk_addresses({ folder_to_open_json_codec = resource_opener_codec.Where(codec.DATA_ONLY_ENDPOINT), archive_to_open_json_codec = resource_opener_codec.Inside(codec.DATA_ONLY_ENDPOINT), remote_place_to_open_json_codec = resource_opener_codec.Place(codec.DATA_ONLY_ENDPOINT) })

return function(disk)
	--: is(disk, on_disk.DiskFolders)
	local measure = disk.measure_disk_usage
	return function(folder_at)
		local path = disk_addresses.path_from_address(folder_at)
		if not path then return nil end
		return space_use.create_disk_usage_listing(function(hear) return measure(path, space_use.DEFAULT_MIN_SHARE, space_use.DEFAULT_MAX_DEPTH, hear) end)
	end
end
