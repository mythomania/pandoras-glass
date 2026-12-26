-- Disks, and what is on them.
--
--   Disks:
--     list(told). follow(follower): all of them, whenever one came, went or changed. nil if they can only be looked at again
--   Disk: as it was when it was told
--     name: for people. is_removable: made to be taken out, such as a USB stick
--     volumes: the parts that can have files on them, in their order; one if it isn't divided
--     plan_division(wanted, told): other partitions. The plan says what would be lost. nil where that can't be done. Fails for a disk that is in use
--     take_out(told): closes all volumes, and is done once it can be pulled out. nil if it can't be
--   Volume:
--     label: its name, nil if it has none. format: such as "ext4", nil if there is none or if nobody knows it
--     folder: what is on it, while it's open. nil while it isn't
--     find_space(told): nil while it isn't open. free_bytes: what whoever uses this can still write
--     open(told): done with the Folder, or with what it needs: an encrypted one has a password. nil if it's open, or if it can't be
--     close(told): done once all is written and it can be taken away. "not now" if something on it is in use. nil if it isn't open, or if it can't be
--   Wanted: size_bytes: nil for all that is left, at most once. keeps: the volume that stays as it is, with its place and its files; label, format and size_bytes are its own then
--     All volumes that nothing keeps are lost. Their order is that on the disk. format: nil for an empty one
--
--   What takes up the space is asked of a Folder, whatever it's on: disks.space_use
--
--   disk.written(disks) -> a text that is the same if nothing changed that a person could see. For impls
local folders = require("folders.folder")
local plans = require("plans.plan")
local results = require("results")

local M = {}

--: local Running = results.Running
--: local Nothing = results.Nothing
--: Space = { total_bytes = Number, free_bytes = Number }
--: IsOpen = { is = "open", folder = folders.Folder }
--: NeedsPassword = { is = "needs password", is_first = Boolean, go_on = Function({ results.Login, results.Told(Opened) }, { Running }) }
--: Opened = OneOf(IsOpen, NeedsPassword)
--: Volume = { label = Optional(String), format = Optional(String), size_bytes = Number, folder = Optional(folders.Folder), find_space = Optional(results.ReadOnly(Function({ results.Told(Space) }, { Running }))), open = Optional(results.Idempotent(Function({ results.Told(Opened) }, { Running }))), close = Optional(results.Idempotent(Function({ results.Told(Nothing) }, { Running }))) }
--: Wanted = { size_bytes = Optional(Number), label = Optional(String), format = Optional(String), keeps = Optional(Volume) }
--: Disk = { name = String, size_bytes = Number, is_removable = Boolean, volumes = List(Volume), plan_division = Optional(Function({ List(Wanted), results.Told(plans.Plan) }, { Running })), take_out = Optional(results.Idempotent(Function({ results.Told(Nothing) }, { Running }))) }
--: Disks = { list = results.ReadOnly(Function({ results.Told(List(Disk)) }, { Running })), follow = Optional(results.ReadOnly(Function({ results.Follower(List(Disk)) }, { Running }))) }

function M.written(all)
	--: is(all, List(Disk))
	local parts = {} --: is(parts, List(String))
	for _, disk in ipairs(all) do
		parts[#parts + 1] = ("%s %d"):format(disk.name, disk.size_bytes)
		for _, volume in ipairs(disk.volumes) do parts[#parts + 1] = (" %s %s %d %s"):format(volume.label or "", volume.format or "", volume.size_bytes, tostring(volume.close ~= nil)) end
	end
	return table.concat(parts, "\n")
end
--: is_function(M.written, { List(Disk) }, { String })

return M
