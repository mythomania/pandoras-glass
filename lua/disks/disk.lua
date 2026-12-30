-- Disks, and what is on them.
--
--   Disks:
--     list(told). follow(follower): all of them, whenever one came, went or changed. nil if they can only be looked at again
--     add_image(path, told): shows a file of this computer that has all of a disk in it (.iso, .img) as one more disk, which can only be read; done with the id of that
--       Disk. Taking the disk out ends it, and the file stays. nil where that can't be done
--   Disk: as it was when it was told
--     id: the same one as long as it's this disk, and never that of another one that is there at the same time
--     name: for people. is_removable: made to be taken out, such as a USB stick
--     kind: "internal": built in. "removable": plugged in from outside, or a card. "optical": a CD, DVD or Blu-ray drive. "image": a file shown as a disk
--     volumes: the parts that can have files on them, in their order; one if it isn't divided
--     plan_division(wanted, told): other partitions. The plan says what would be lost. nil where that can't be done. Fails for a disk that is in use
--     take_out(told): closes all volumes, and is done once it can be pulled out. nil if it can't be
--   Volume:
--     id: as a Disk's, among all volumes
--     label: its name, nil if it has none. format: such as "ext4", nil if there is none or if nobody knows it
--     is_encrypted: what is on it can only be read with a password. is_locked: that password wasn't given yet, so `open` will need it
--     folder: what is on it, while it's open. nil while it isn't. place: where that folder is on this computer, as its people write it ("/run/media/me/STICK", "E:\"); nil while it isn't open
--     find_space(told): nil while it isn't open. free_bytes: what whoever uses this can still write
--     open(told): done with the Folder, or with what it needs: an encrypted one has a password. nil if it's open, or if it can't be
--     close(told): done once all is written and it can be taken away. "not now" if something on it is in use, with the programs that use it where they are known. nil if it
--       isn't open, or if it can't be
--   Wanted: size_bytes: nil for all that is left, at most once. keeps: the volume that stays as it is, with its place and its files; label, format and size_bytes are its own then
--     All volumes that nothing keeps are lost. Their order is that on the disk. format: nil for an empty one
--
--   What takes up the space is asked of a Folder, whatever it's on: disks.disk_usage
--
--   disk.written(disks) -> a text that is the same if nothing changed that a person could see. For impls
local folders = require("folders.folder")
local plans = require("change_plans.change_plan")
local results = require("results")

local M = {}

--: local Running = results.Operation
--: local Nothing = results.NoValue
--: Space = { total_bytes = Number, free_bytes = Number }
--: IsOpen = { discriminator = "open", folder = folders.Folder, place = Optional(String) }
--: NeedsPassword = { discriminator = "needs password", is_first = Boolean, go_on = Function({ results.Credentials, results.ResultCallback(Opened) }, { Running }) }
--: Opened = OneOf(IsOpen, NeedsPassword)
--: Volume = {
--:   id = String,
--:   label = Optional(String),
--:   format = Optional(String),
--:   is_encrypted = Boolean,
--:   is_locked = Boolean,
--:   size_bytes = Number,
--:   place = Optional(String),
--:   folder = Optional(folders.Folder),
--:   find_space = Optional(results.ReadOnly(Function({ results.ResultCallback(Space) }, { Running }))),
--:   open = Optional(results.Idempotent(Function({ results.ResultCallback(Opened) }, { Running }))),
--:   close = Optional(results.Idempotent(Function({ results.ResultCallback(Nothing) }, { Running }))),
--: }
--: Wanted = { size_bytes = Optional(Number), label = Optional(String), format = Optional(String), keeps = Optional(Volume) }
--: Kind = OneOf("internal", "removable", "optical", "image")
--: Disk = {
--:   id = String,
--:   name = String,
--:   kind = Kind,
--:   size_bytes = Number,
--:   is_removable = Boolean,
--:   volumes = List(Volume),
--:   plan_division = Optional(Function({ List(Wanted), results.ResultCallback(plans.ChangePlan) }, { Running })),
--:   take_out = Optional(results.Idempotent(Function({ results.ResultCallback(Nothing) }, { Running }))),
--: }
--: Disks = {
--:   list = results.ReadOnly(Function({ results.ResultCallback(List(Disk)) }, { Running })),
--:   follow = Optional(results.ReadOnly(Function({ results.EventListener(List(Disk)) }, { Running }))),
--:   add_image = Optional(Function({ String, results.ResultCallback(String) }, { Running })),
--: }

function M.fingerprint_from_disks(all)
	--: is(all, List(Disk))
	--: returns(String)
	local parts = {} --: is(parts, List(String))
	for _, disk in ipairs(all) do
		parts[#parts + 1] = ("%s %s %d %s"):format(disk.id, disk.name, disk.size_bytes, tostring(disk.take_out ~= nil))
		for _, volume in ipairs(disk.volumes) do
			parts[#parts + 1] = (" %s %s %s %d %s %s %s"):format(volume.id, volume.label or "", volume.format or "", volume.size_bytes, tostring(volume.open ~= nil), tostring(volume.close ~= nil), volume.place or "")
		end
	end
	return table.concat(parts, "\n")
end

return M
