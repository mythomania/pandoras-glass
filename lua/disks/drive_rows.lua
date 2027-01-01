-- The rows of the list of drives, which disks.drive_list creates: one for each volume that can be mounted or unlocked, and one for each
--   removable disk without such a volume.
--
-- Properties of a row, as far as they are known:
-- - drive: The name of the disk. kind: "internal", "removable", "optical" or "disk image". file_system: Such as "ext4".
-- - state: "mounted", "not mounted", "locked" (encrypted, without the passphrase) or "no file system" (a disk without a volume that can be
-- mounted).
-- - mounted_at: The path of the folder. size_bytes, is_encrypted.
-- - free_bytes, used_share: Only of a mounted volume. used_share is from 0 to 1.
local item_list = require("search.item_list")
local property = require("search.property")
local results = require("results")

--: local Operation = results.Operation
--: local NoValue = results.NoValue
-- Each function is nil where it doesn't apply to the current state of the volume.
-- open_place(callback): Mounts the volume if necessary and returns the path of its folder. nil if it's locked or has no file system.
-- unlock_place(passphrase, callback): Unlocks and mounts an encrypted volume.
-- unmount_drive(callback): Succeeds when everything is written. Also locks an encrypted volume. Fails if the volume is in use, and names
--   the programs that use it if they are known.
-- eject_drive(callback): In each row of a removable disk. Unmounts all volumes and succeeds when the disk can be removed. Detaches a disk
--   image and keeps its file.
--: Row = {
--:   key = results.Key(String),
--:   name = String,
--:   properties = List(property.Property),
--:   open_place = Optional(Function({ results.ResultCallback(String) }, { Operation })),
--:   unlock_place = Optional(Function({ results.Confidential(String), results.ResultCallback(NoValue) }, { Operation })),
--:   mount_drive = Optional(results.Idempotent(Function({ results.ResultCallback(NoValue) }, { Operation }))),
--:   unmount_drive = Optional(results.Idempotent(Function({ results.ResultCallback(NoValue) }, { Operation }))),
--:   eject_drive = Optional(results.Idempotent(Function({ results.ResultCallback(NoValue) }, { Operation }))),
--: }
--: extends(Row, item_list.Row)
--: ListChanges = {
--:   changed_rows = List(Row),
--:   deleted_keys = List(String),
--: }
--: Listing = {
--:   list = results.ReadOnly(Function({ results.ResultCallback(results.ListPage(Row)) }, { Operation })),
--:   find_row_by_key = results.ReadOnly(Function({ results.Key(String), results.ResultCallback(Optional(Row)) }, { Operation })),
--:   subscribe_to_changes = Optional(results.ReadOnly(Function({ results.EventListener(ListChanges) }, { Operation }))),
--: }

return {}
