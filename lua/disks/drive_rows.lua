-- The volumes of this computer's disks, as a list that can be followed (search.item_list): a row for each volume that a person can open (disks.disk), and one for a disk
-- that was plugged in and has none.
--
--   Listing: as search.item_list's, of these rows (disks.drive_list makes it). It looks when the disks say that something is different, and at the free space every few
--     seconds, both only while it's followed
--   Row: key, name, properties: as search.item_list's. The functions are each nil where they don't apply to the volume as it is now:
--     open_place(told): done with the path of the volume's folder on this computer, after mounting it where it wasn't. nil for one that is locked, or has nothing to open
--     unlock_place(passphrase, told): of one that is encrypted and locked: unlocks and mounts it
--     mount_drive(told): of one that isn't mounted and isn't locked. unmount_drive(told): of one that is mounted or unlocked; done once everything is written.
--       Fails with the apps that use it, where it's in use
--     eject_drive(told): of a disk that can be taken out, on each of its rows: unmounts all its volumes, and is done once it can be removed. A disk image is detached, and its file stays
--   Properties, of which a row has those that are known:
--     drive: what the disk is called. kind: "internal", "removable", "optical" or "disk image". file_system: such as "ext4"
--     state: "mounted", "not mounted", "locked" (encrypted, and the passphrase wasn't given), "no file system" (a disk with nothing that can be opened)
--     mounted_at: the path of its folder. size_bytes. free_bytes and used_share (from 0 to 1) of one that is mounted. is_encrypted
local listing = require("search.item_list")
local property = require("search.property")
local results = require("results")

--: local Running = results.Operation
--: local Nothing = results.NoValue
--: Row = {
--:   key = results.Key(String),
--:   name = String,
--:   properties = List(property.Property),
--:   open_place = Optional(Function({ results.ResultCallback(String) }, { Running })),
--:   unlock_place = Optional(Function({ results.Confidential(String), results.ResultCallback(Nothing) }, { Running })),
--:   mount_drive = Optional(results.Idempotent(Function({ results.ResultCallback(Nothing) }, { Running }))),
--:   unmount_drive = Optional(results.Idempotent(Function({ results.ResultCallback(Nothing) }, { Running }))),
--:   eject_drive = Optional(results.Idempotent(Function({ results.ResultCallback(Nothing) }, { Running }))),
--: }
--: extends(Row, listing.Row)
--: Changes = {
--:   changed_rows = List(Row),
--:   removed_keys = List(String),
--: }
--: Listing = {
--:   list = results.ReadOnly(Function({ results.ResultCallback(results.ListPage(Row)) }, { Running })),
--:   find_row_by_key = results.ReadOnly(Function({ results.Key(String), results.ResultCallback(Optional(Row)) }, { Running })),
--:   subscribe_to_changes = Optional(results.ReadOnly(Function({ results.EventListener(Changes) }, { Running }))),
--: }

return {}
