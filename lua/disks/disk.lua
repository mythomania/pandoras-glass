-- The interface for the disks of a computer and their volumes. disks.udisks implements it with UDisks2, disks.image_file for a disk image.
-- disks.disk_usage measures what takes up the space in a folder.
local folders = require("folders.folder")
local change_plans = require("change_plans.change_plan")
local results = require("results")

local M = {}

--: local Operation = results.Operation
--: local NoValue = results.NoValue
-- available_bytes: What the user can still write, without the space that is reserved for root.
--: VolumeSpace = { total_bytes = Number, available_bytes = Number }
-- mounted_at_path: The same as Volume.mount_point.
--: MountedVolume = { discriminator = "mounted", folder = folders.Folder, mounted_at_path = Optional(String) }
-- is_first_attempt: false if a passphrase was given and is wrong.
-- unlock_and_mount(credentials, callback): Tries the passphrase in credentials.password.
--: NeedsPassphrase = { discriminator = "needs passphrase", is_first_attempt = Boolean, unlock_and_mount = Function({ results.Credentials, results.ResultCallback(MountOutcome) }, { Operation }) }
--: MountOutcome = OneOf(MountedVolume, NeedsPassphrase)
-- The state of a volume when its disk was listed. A volume is a partition that can contain files, or a whole disk without a partition
-- table.
-- id: Unique among all volumes that exist at the same time, and the same as long as the volume exists.
-- volume_format: The file system or encryption format, such as "ext4". nil if there is none or it's unknown.
-- is_locked: The volume is encrypted, and mounting it requires the passphrase.
-- mount_point: The path of the folder, as users of the platform write it ("/run/media/me/STICK", "E:\").
-- folder, mount_point, read_space: nil while the volume isn't mounted.
-- mount(callback): nil if the volume is mounted or can't be mounted.
-- unmount_and_lock(callback): Succeeds when everything is written and the volume can be removed. Returns "not now" if it's in use, with the
--   programs that use it if they are known. nil if the volume is neither mounted nor unlocked, or if it can't be unmounted.
--: Volume = {
--:   id = String,
--:   label = Optional(String),
--:   volume_format = Optional(String),
--:   is_encrypted = Boolean,
--:   is_locked = Boolean,
--:   size_bytes = Number,
--:   mount_point = Optional(String),
--:   folder = Optional(folders.Folder),
--:   read_space = Optional(results.ReadOnly(Function({ results.ResultCallback(VolumeSpace) }, { Operation }))),
--:   mount = Optional(results.Idempotent(Function({ results.ResultCallback(MountOutcome) }, { Operation }))),
--:   unmount_and_lock = Optional(results.Idempotent(Function({ results.ResultCallback(NoValue) }, { Operation }))),
--: }
-- size_bytes: nil for all remaining space, which only one volume can request.
-- volume_format: nil for a volume without a file system.
-- kept_volume: An existing volume that stays where it is, with its files. The other fields are ignored then.
--: RequestedVolume = { size_bytes = Optional(Number), label = Optional(String), volume_format = Optional(String), kept_volume = Optional(Volume) }
-- "internal": built in. "removable": connected from outside, or a memory card. "optical": a CD, DVD or Blu-ray drive. "image": a file that
--   is attached as a disk.
--: DiskCategory = OneOf("internal", "removable", "optical", "image")
-- The state of a disk when it was listed.
-- id: Unique among all disks that exist at the same time, and the same as long as the disk exists.
-- is_removable: The disk itself can be removed, such as a USB stick, as opposed to a drive with removable media.
-- volumes: In the order on the disk.
-- plan_partitioning(requested_volumes, callback): Plans new partitions in the given order. Volumes that aren't kept are deleted, and the
--   plan lists them as losses. Fails if the disk is in use. nil if it can't be partitioned.
-- eject(callback): Unmounts all volumes. Succeeds when the disk can be removed. nil if it isn't removable.
--: Disk = {
--:   id = String,
--:   name = String,
--:   disk_category = DiskCategory,
--:   size_bytes = Number,
--:   is_removable = Boolean,
--:   volumes = List(Volume),
--:   plan_partitioning = Optional(Function({ List(RequestedVolume), results.ResultCallback(change_plans.ChangePlan) }, { Operation })),
--:   eject = Optional(results.Idempotent(Function({ results.ResultCallback(NoValue) }, { Operation }))),
--: }
-- subscribe_to_disks(listener): Reports all disks whenever one was added, removed or changed. nil if they can only be listed again.
-- attach_image_read_only(path, callback): Attaches a disk image (.iso, .img) as another disk and returns its Disk.id. Ejecting that disk
--   detaches the image and keeps the file. nil if that isn't supported.
--: Disks = {
--:   list_disks = results.ReadOnly(Function({ results.ResultCallback(List(Disk)) }, { Operation })),
--:   subscribe_to_disks = Optional(results.ReadOnly(Function({ results.EventListener(List(Disk)) }, { Operation }))),
--:   attach_image_read_only = Optional(Function({ String, results.ResultCallback(String) }, { Operation })),
--: }

-- fingerprint_from_disks(listed_disks): Returns a text that only changes if something changes that a user can see.
function M.fingerprint_from_disks(listed_disks)
	--: is(listed_disks, List(Disk))
	--: returns(String)
	local parts = {} --: is(parts, List(String))
	for _, disk in ipairs(listed_disks) do
		parts[#parts + 1] = ("%s %s %d %s"):format(disk.id, disk.name, disk.size_bytes, tostring(disk.eject ~= nil))
		for _, volume in ipairs(disk.volumes) do
			parts[#parts + 1] = (" %s %s %s %d %s %s %s"):format(volume.id, volume.label or "", volume.volume_format or "", volume.size_bytes, tostring(volume.mount ~= nil), tostring(volume.unmount_and_lock ~= nil), volume.mount_point or "")
		end
	end
	return table.concat(parts, "\n")
end

return M
