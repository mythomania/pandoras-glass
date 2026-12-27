-- What takes up the space in a folder of this computer's disks, measured by the disk's process (docs/lists.md, "Disk usage").
--
--   space(disk) -> measure(folder_at) -> a finding.listing Listing (disks.space_use's), or nil: the folder there isn't on such a disk, so it's measured through its lists
--     disk: linux.system's disk_folders()
local disks = require("everything.disk")
local space_use = require("disks.space_use")

--: Disk = {
--:   measure = Optional(Function({ String, Number, Number, Function({ space_use.State }, {}) }, { Function({}, {}) })),
--: }

return function(disk)
	--: is(disk, Disk)
	local measure = disk.measure
	return function(folder_at)
		local path = disks.path_of(folder_at)
		if not path or not measure then return nil end
		return space_use.listing(function(hear) return measure(path, space_use.SHARE, space_use.MOST_DEPTH, hear) end)
	end
end
