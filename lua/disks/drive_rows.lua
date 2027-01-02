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
local Row = {} --: is_interface(Row)
Row.key = {} --: is_interface_field(Row.key, results.Key(String))
Row.name = {} --: is_interface_field(Row.name, String)
Row.properties = {} --: is_interface_field(Row.properties, List(property.Property))
Row.open_place = {} --: is_interface_field(Row.open_place, Optional(Function({ results.ResultCallback(String) }, { Operation })))
Row.unlock_place = {} --: is_interface_field(Row.unlock_place, Optional(Function({ results.Confidential(String), results.ResultCallback(NoValue) }, { Operation })))
Row.mount_drive = {} --: is_interface_field(Row.mount_drive, Optional(Function({ results.ResultCallback(NoValue) }, { Operation })))
Row.unmount_drive = {} --: is_interface_field(Row.unmount_drive, Optional(Function({ results.ResultCallback(NoValue) }, { Operation })))
Row.eject_drive = {} --: is_interface_field(Row.eject_drive, Optional(Function({ results.ResultCallback(NoValue) }, { Operation })))
--: extends(Row, item_list.Row)
--: ListChanges = {
--:   changed_rows = List(Row),
--:   removed_keys = List(String),
--: }
local Listing = {} --: is_interface(Listing)
function Listing.list(on_drive_listing_list_result)
	--: is(on_drive_listing_list_result, results.ResultCallback(results.ListPage(Row)))
	--: returns(Operation)
end
function Listing.find_row_by_key(drive_row_key, on_drive_listing_find_row_by_key_result)
	--: is(drive_row_key, results.Key(String))
	--: is(on_drive_listing_find_row_by_key_result, results.ResultCallback(Optional(Row)))
	--: returns(Operation)
end
Listing.subscribe_to_changes = {} --: is_interface_field(Listing.subscribe_to_changes, Optional(Function({ results.EventListener(ListChanges) }, { Operation })))

local drive_rows_interface_function_effects = {
	[Row.mount_drive] = { is_safe_to_repeat = true },
	[Row.unmount_drive] = { is_safe_to_repeat = true },
	[Row.eject_drive] = { is_safe_to_repeat = true },
	[Listing.list] = { changes_nothing_observable = true },
	[Listing.find_row_by_key] = { changes_nothing_observable = true },
	[Listing.subscribe_to_changes] = { changes_nothing_observable = true },
}
--: is(drive_rows_interface_function_effects, Map(InterfaceMember, results.InterfaceFunctionEffects))

return { Row = Row, Listing = Listing, drive_rows_interface_function_effects = drive_rows_interface_function_effects }
