-- Implements disks.disk with UDisks2.
--
-- Lists loop devices, which attach a file as a disk, only if this user set them up. Ejecting one detaches the file. Omits what UDisks2
-- marks with HintIgnore, and volumes without a file system or encryption, such as swap space. A volume that is a part of an LVM volume
-- group or a RAID can't be mounted by itself.
-- polkit asks the user if an operation requires permission, so operations can take as long as the user does.
local block_interface = require("dbus.made.org_freedesktop_UDisks2_Block")
local bus_objects = require("services.bus_objects")
local results_from_bus_calls = require("services.results_from_bus_calls")
local disks = require("disks.disk")
local partitioning = require("disks.partitioning")
local drive_interface = require("dbus.made.org_freedesktop_UDisks2_Drive")
local encrypted_interface = require("dbus.made.org_freedesktop_UDisks2_Encrypted")
local filesystem_interface = require("dbus.made.org_freedesktop_UDisks2_Filesystem")
local folders = require("folders.folder")
local libc = require("c.libc")
local state_subscriptions = require("services.state_subscriptions")
local loop_interface = require("dbus.made.org_freedesktop_UDisks2_Loop")
local manager_interface = require("dbus.made.org_freedesktop_UDisks2_Manager")
local partition_interface = require("dbus.made.org_freedesktop_UDisks2_Partition")
local change_plans = require("change_plans.change_plan")
local results = require("results")
local dbus_service = require("dbus.service")
local partition_table_interface = require("dbus.made.org_freedesktop_UDisks2_PartitionTable")
local variant_values = require("dbus.variant_values")

--: local NoValue = results.NoValue
--: Variants = Map(String, variant_values.Variant)
-- user_id: The user that this process runs as.
-- get_folder(path): Creates the Folder for a mount point.
-- read_file_system_space(path): Returns the space of the file system that contains the path, or nil and an error message.
-- open_image_file(path): Opens a file for reading. Returns a descriptor, which the bus closes, or nil and an error message. nil if images
--   aren't supported.
-- list_using_programs(path): Returns the names of the programs that use something in this folder, as far as this user can see them.
--: UdisksDependencies = {
--:   event_loop = results.EventLoop,
--:   bus = dbus_service.Bus,
--:   user_id = Number,
--:   get_folder = Function({ String }, { folders.Folder }),
--:   read_file_system_space = Function({ String }, { Optional(disks.VolumeSpace), Optional(String) }),
--:   open_image_file = Optional(Function({ String }, { Optional(libc.Descriptor), Optional(String) })),
--:   list_using_programs = Function({ String }, { List(String) }),
--: }
--: is_data_type(UdisksDependencies)
-- block_object_path: The D-Bus object of the block device with the file system. Encrypted volumes have a second one for the decrypted data.
--: MountedFileSystem = { block_object_path = String, mount_point = String }
-- block_object_path: The D-Bus object of the partition, or of the whole disk without a partition table.
-- partition_fingerprint: Changes if the partition is replaced, moved, resized or formatted.
--: DevicePartition = { block_object_path = String, partition_fingerprint = String, existing_partition = partitioning.ExistingPartition }
-- partitions: In the order on the disk. is_mounted_or_unlocked: A file system is mounted or an encrypted volume is unlocked.
--: DiskContent = { partitions = List(DevicePartition), has_partition_table = Boolean, is_mounted_or_unlocked = Boolean, mounted_file_systems = List(MountedFileSystem), unlocked_object_paths = List(String) }

local ROOT_OBJECT_PATH = "/org/freedesktop/UDisks2"
-- The timeout is long because polkit can ask the user for a password, and because unmounting a slow device first writes all pending data.
local INTERACTIVE_CALL_OPTIONS = { timeout_ms = 600000, may_ask = true } --: is(INTERACTIVE_CALL_OPTIONS, dbus_service.CallOptions)
-- GUIDs of partition types: UEFI specification 2.10, 5.3.3; Microsoft's basic data partition; Discoverable Partitions Specification.
local MICROSOFT_BASIC_DATA_GUID, LINUX_FILESYSTEM_GUID = "ebd0a0a2-b9e5-4433-87c0-68b6b72699c7", "0fc63daf-8483-4772-8e79-3d69d8477de4"
local WINDOWS_FORMATS = { vfat = true, exfat = true, ntfs = true } --: is(WINDOWS_FORMATS, Set(String))
local NO_OPTIONS = {} --: is(NO_OPTIONS, Variants)
-- udisks(8), "Loop": the file is opened read-only, so nothing that is mounted from it can change it.
local READ_ONLY_OPTIONS = { ["read-only"] = variant_values.variant("b", variant_values.flag(true)) } --: is(READ_ONLY_OPTIONS, Variants)
-- Values of Block's IdUsage, which are those of libblkid.
local MOUNTABLE_USAGES = { filesystem = true, crypto = true } --: is(MOUNTABLE_USAGES, Set(String))

-- UDisks2 returns paths with a terminating zero byte.
local function path_from_zero_terminated(bytes)
	--: is(bytes, Optional(String))
	--: returns(Optional(String))
	return bytes and (bytes:gsub("%z.*$", "")) or nil
end

local M = {}

function M.create_udisks_disks(dependencies)
	--: is(dependencies, UdisksDependencies)
	--: returns(disks.Disks)
	local event_loop = dependencies.event_loop
	local service = dependencies.bus.service("org.freedesktop.UDisks2")
	local root_object = service.object(ROOT_OBJECT_PATH)

	local function find_mount_point(properties_by_interface)
		--: is(properties_by_interface, Map(String, bus_objects.InterfaceProperties))
		--: returns(Optional(String))
		return path_from_zero_terminated(bus_objects.get_text_list(properties_by_interface[filesystem_interface.NAME], "MountPoints")[1])
	end

	local function mount_file_system(steps, object_path, callback)
		--: is(steps, results.OperationSequence)
		--: is(object_path, String)
		--: is(callback, results.ResultCallback(disks.MountOutcome))
		--: returns()
		results_from_bus_calls.run_call(steps, true, function(call_callback) return filesystem_interface.call.Mount(service.object(object_path), NO_OPTIONS, INTERACTIVE_CALL_OPTIONS, call_callback) end, callback, function(answer)
			local mounted_volume = { discriminator = "mounted", folder = dependencies.get_folder(answer.mount_path), mounted_at_path = answer.mount_path } --: is(mounted_volume, disks.MountedVolume)
			callback(results.success(mounted_volume))
		end)
	end

	-- credentials: nil to ask for a passphrase.
	local function unlock_and_mount(object_path, credentials, callback)
		--: is(object_path, String)
		--: is(credentials, Optional(results.Credentials))
		--: is(callback, results.ResultCallback(disks.MountOutcome))
		--: returns(results.Operation)
		local function needs_passphrase_result(is_first_attempt)
			--: is(is_first_attempt, Boolean)
			local needs_passphrase = { discriminator = "needs passphrase", is_first_attempt = is_first_attempt, unlock_and_mount = function(given_credentials, next_callback) return unlock_and_mount(object_path, given_credentials, next_callback) end } --: is(needs_passphrase, disks.NeedsPassphrase)
			return results.success(needs_passphrase)
		end
		if not credentials then return results.deliver_later(event_loop, callback, needs_passphrase_result(true)) end
		local steps = results.create_operation_sequence()
		results_from_bus_calls.run_call(steps, true, function(call_callback) return encrypted_interface.call.Unlock(service.object(object_path), credentials.password, NO_OPTIONS, INTERACTIVE_CALL_OPTIONS, call_callback) end, function(error_result)
			-- libcryptsetup fails with EPERM if the passphrase is wrong. UDisks2 passes that on only as text.
			if error_result.discriminator == "failed" and (error_result.error_message:find("Operation not permitted", 1, true) or error_result.error_message:find("Incorrect passphrase", 1, true)) then return callback(needs_passphrase_result(false)) end
			callback(error_result)
		end, function(answer) mount_file_system(steps, answer.cleartext_device, callback) end)
		return steps.operation
	end

	-- Unmounts the file systems, then locks the encrypted volumes.
	local function unmount_and_lock_all(steps, mounted_file_systems, unlocked_object_paths, on_error, continuation)
		--: is(steps, results.OperationSequence)
		--: is(mounted_file_systems, List(MountedFileSystem))
		--: is(unlocked_object_paths, List(String))
		--: is(on_error, Function({ results.ErrorResult }, {}))
		--: is(continuation, Function({}, {}))
		--: returns()
		local index = 0
		local function close_next()
			--: returns()
			index = index + 1
			local mounted_file_system, unlocked_object_path = mounted_file_systems[index], unlocked_object_paths[index - #mounted_file_systems]
			if mounted_file_system then
				return results_from_bus_calls.run_call(steps, true, function(call_callback) return filesystem_interface.call.Unmount(service.object(mounted_file_system.block_object_path), NO_OPTIONS, INTERACTIVE_CALL_OPTIONS, call_callback) end, function(error_result)
					-- EBUSY of umount(2). UDisks2 returns org.freedesktop.UDisks2.Error.DeviceBusy with the message of mount.
					if (error_result.discriminator == "failed" or error_result.discriminator == "not now") and error_result.error_message:find("busy", 1, true) then
						local using_programs = dependencies.list_using_programs(mounted_file_system.mount_point)
						return on_error({ discriminator = "not now", error_message = #using_programs > 0 and "in use by " .. table.concat(using_programs, ", ") or "in use", retry_after_ms = nil })
					end
					on_error(error_result)
				end, function() close_next() end)
			end
			if unlocked_object_path then return results_from_bus_calls.run_call(steps, true, function(call_callback) return encrypted_interface.call.Lock(service.object(unlocked_object_path), NO_OPTIONS, INTERACTIVE_CALL_OPTIONS, call_callback) end, on_error, function() close_next() end) end
			continuation()
		end
		close_next()
	end

	local function volume_from_objects(objects, object_path)
		--: is(objects, bus_objects.ManagedObjects)
		--: is(object_path, String)
		--: returns(disks.Volume, Boolean, Optional(MountedFileSystem), Optional(String))
		local properties_by_interface = objects[object_path] or {}
		local block, inner_properties, inner_object_path = properties_by_interface[block_interface.NAME], properties_by_interface, object_path
		local size_bytes, is_encrypted, is_unlocked = bus_objects.get_number(block, "Size") or 0, properties_by_interface[encrypted_interface.NAME] ~= nil, false
		if is_encrypted then
			for _, block_object in ipairs(bus_objects.list_objects_with_interface(objects, block_interface.NAME)) do
				if bus_objects.get_text(block_object.interface_properties, "CryptoBackingDevice") == object_path then inner_properties, inner_object_path, is_unlocked = block_object.properties_by_interface, block_object.path, true end
			end
		end
		local mount_point, can_mount = find_mount_point(inner_properties), inner_properties[filesystem_interface.NAME] ~= nil
		-- UDisks2 refuses to unmount the root file system.
		local can_unmount = mount_point ~= "/"
		local device = path_from_zero_terminated(bus_objects.get_text(block, "Device")) or object_path
		local uuid = bus_objects.get_text(block, "IdUUID")
		local id = uuid and uuid ~= "" and uuid .. "-" .. (device:match("[^/]*$") or "") or device:match("[^/]*$") or object_path
		local label, volume_format = bus_objects.get_text(inner_properties[block_interface.NAME], "IdLabel") or bus_objects.get_text(properties_by_interface[partition_interface.NAME], "Name"), bus_objects.get_text((is_unlocked and inner_properties or properties_by_interface)[block_interface.NAME], "IdType")
		local mount_volume = nil --: is(mount_volume, Optional(Function({ results.ResultCallback(disks.MountOutcome) }, { results.Operation })))
		if is_encrypted and not is_unlocked then mount_volume = function(callback) return unlock_and_mount(object_path, nil, callback) end
		elseif can_mount and not mount_point then mount_volume = function(callback)
			local steps = results.create_operation_sequence()
			mount_file_system(steps, inner_object_path, callback)
			return steps.operation
		end end
		local volume = { id = id, label = label, volume_format = volume_format, is_encrypted = is_encrypted, is_locked = is_encrypted and not is_unlocked, size_bytes = size_bytes, mount_point = mount_point, folder = mount_point and dependencies.get_folder(mount_point) or nil, read_space = mount_point and function(callback)
			local volume_space, error_message = dependencies.read_file_system_space(mount_point)
			if not volume_space then return results.deliver_later(event_loop, callback, results.failed(error_message or "unknown error")) end
			return results.deliver_later(event_loop, callback, results.success(volume_space))
		end or nil, mount = mount_volume, unmount_and_lock = (mount_point or is_unlocked) and can_unmount and function(callback)
			local steps = results.create_operation_sequence()
			unmount_and_lock_all(steps, mount_point and { { block_object_path = inner_object_path, mount_point = mount_point } } or {}, is_unlocked and { object_path } or {}, callback, function() callback(results.success_without_value) end)
			return steps.operation
		end or nil }
		--: is(volume, disks.Volume)
		local mounted_file_system = mount_point and { block_object_path = inner_object_path, mount_point = mount_point } or nil --: is(mounted_file_system, Optional(MountedFileSystem))
		return volume, (mount_point or is_unlocked) and true or false, mounted_file_system, is_unlocked and object_path or nil
	end

	local function is_mountable(objects, object_path)
		--: is(objects, bus_objects.ManagedObjects)
		--: is(object_path, String)
		--: returns(Boolean)
		local block = (objects[object_path] or {})[block_interface.NAME]
		return not bus_objects.get_boolean(block, "HintIgnore") and MOUNTABLE_USAGES[bus_objects.get_text(block, "IdUsage") or ""] == true
	end

	local function disk_content_from_objects(objects, object_path)
		--: is(objects, bus_objects.ManagedObjects)
		--: is(object_path, String)
		--: returns(DiskContent)
		local properties_by_interface, partitions, is_mounted_or_unlocked, mounted_file_systems, unlocked_object_paths = objects[object_path] or {}, {}, false, {}, {}
		--: is(partitions, List(DevicePartition)); is(mounted_file_systems, List(MountedFileSystem)); is(unlocked_object_paths, List(String))
		local function add_partition(partition_object_path, offset_bytes)
			--: is(partition_object_path, String)
			--: is(offset_bytes, Number)
			--: returns()
			local volume, is_volume_in_use, mounted_file_system, unlocked_object_path = volume_from_objects(objects, partition_object_path)
			local block = (objects[partition_object_path] or {})[block_interface.NAME]
			is_mounted_or_unlocked = is_mounted_or_unlocked or is_volume_in_use
			if mounted_file_system then mounted_file_systems[#mounted_file_systems + 1] = mounted_file_system end
			if unlocked_object_path then unlocked_object_paths[#unlocked_object_paths + 1] = unlocked_object_path end
			partitions[#partitions + 1] = { block_object_path = partition_object_path, partition_fingerprint = ("%s %d %d %s %s"):format(partition_object_path, offset_bytes, volume.size_bytes, bus_objects.get_text(block, "IdUUID") or "", bus_objects.get_text(block, "IdType") or ""),
				existing_partition = { volume = volume, offset_bytes = offset_bytes, size_bytes = volume.size_bytes } }
		end
		local has_partition_table = properties_by_interface[partition_table_interface.NAME] ~= nil
		if has_partition_table then
			for _, partition_object in ipairs(bus_objects.list_objects_with_interface(objects, partition_interface.NAME)) do
				-- An extended partition only contains other partitions.
				if bus_objects.get_text(partition_object.interface_properties, "Table") == object_path and not bus_objects.get_boolean(partition_object.interface_properties, "IsContainer") then add_partition(partition_object.path, bus_objects.get_number(partition_object.interface_properties, "Offset") or 0) end
			end
			table.sort(partitions, function(partition, other_partition) return partition.existing_partition.offset_bytes < other_partition.existing_partition.offset_bytes end)
		else add_partition(object_path, 0) end
		return { partitions = partitions, has_partition_table = has_partition_table, is_mounted_or_unlocked = is_mounted_or_unlocked, mounted_file_systems = mounted_file_systems, unlocked_object_paths = unlocked_object_paths }
	end
	local function fingerprint_from_partitions(partitions)
		--: is(partitions, List(DevicePartition))
		--: returns(String)
		local fingerprints = {} --: is(fingerprints, List(String))
		for index, partition in ipairs(partitions) do fingerprints[index] = partition.partition_fingerprint end
		return table.concat(fingerprints, "\n")
	end

	local function apply_partitioning(object_path, planned_from, had_partition_table, planned_partitioning, callback)
		--: is(object_path, String)
		--: is(planned_from, List(DevicePartition))
		--: is(had_partition_table, Boolean)
		--: is(planned_partitioning, partitioning.Partitioning)
		--: is(callback, results.ResultCallback(NoValue))
		--: returns(results.Operation)
		local steps, disk_object = results.create_operation_sequence(), service.object(object_path)
		bus_objects.get_managed_objects(steps, root_object, callback, function(objects)
			local current_content = disk_content_from_objects(objects, object_path)
			if fingerprint_from_partitions(current_content.partitions) ~= fingerprint_from_partitions(planned_from) or current_content.has_partition_table ~= had_partition_table then return callback(results.failed("the disk isn't as it was when this was planned")) end
			if current_content.is_mounted_or_unlocked then return callback({ discriminator = "not now", error_message = "something on the disk is open", retry_after_ms = nil }) end
			local progress_message = "nothing was done"
			local function report_error(error_result)
				--: is(error_result, results.ErrorResult)
				--: returns()
				if error_result.discriminator == "failed" then return callback(results.failed(error_result.error_message .. "; " .. progress_message)) end
				-- "not now" would mean that the same operation can be repeated, but the disk has already changed.
				if error_result.discriminator == "not now" and progress_message ~= "nothing was done" then return callback(results.failed(error_result.error_message .. "; " .. progress_message)) end
				if error_result.discriminator == "stopped" then return callback({ discriminator = "unclear", error_message = "it was stopped on the way; " .. progress_message }) end
				callback(error_result)
			end
			local index = 0
			local function create_next_partition()
				--: returns()
				index = index + 1
				local planned_partition = planned_partitioning.planned_partitions[index]
				if not planned_partition then return callback(results.success_without_value) end
				if planned_partition.kept_partition then return create_next_partition() end
				local volume_format, label = planned_partition.volume_format, planned_partition.label
				local partition_type = volume_format and WINDOWS_FORMATS[volume_format] and MICROSOFT_BASIC_DATA_GUID or LINUX_FILESYSTEM_GUID
				local function on_created()
					progress_message = ("%d of %d volumes are there"):format(index, #planned_partitioning.planned_partitions)
					create_next_partition()
				end
				if volume_format then
					local format_options = {} --: is(format_options, Variants)
					if label then format_options.label = variant_values.variant("s", variant_values.text(label)) end
					return results_from_bus_calls.run_call(steps, true, function(call_callback) return partition_table_interface.call.CreatePartitionAndFormat(disk_object, planned_partition.offset_bytes, planned_partition.size_bytes, partition_type, label or "", NO_OPTIONS, volume_format, format_options, INTERACTIVE_CALL_OPTIONS, call_callback) end, report_error, function() on_created() end)
				end
				results_from_bus_calls.run_call(steps, true, function(call_callback) return partition_table_interface.call.CreatePartition(disk_object, planned_partition.offset_bytes, planned_partition.size_bytes, partition_type, label or "", NO_OPTIONS, INTERACTIVE_CALL_OPTIONS, call_callback) end, report_error, function() on_created() end)
			end
			if planned_partitioning.creates_partition_table then
				return results_from_bus_calls.run_call(steps, true, function(call_callback) return block_interface.call.Format(disk_object, "gpt", NO_OPTIONS, INTERACTIVE_CALL_OPTIONS, call_callback) end, report_error, function()
					progress_message = "what was on the disk is gone"
					create_next_partition()
				end)
			end
			local removed_count = 0
			local function delete_next_partition()
				--: returns()
				removed_count = removed_count + 1
				local removed_partition = planned_partitioning.removed_partitions[removed_count]
				if not removed_partition then return create_next_partition() end
				local removed_object_path = nil --: is(removed_object_path, Optional(String))
				for _, partition in ipairs(planned_from) do if partition.existing_partition == removed_partition then removed_object_path = partition.block_object_path end end
				if not removed_object_path then return delete_next_partition() end
				local partition_object = service.object(removed_object_path)
				results_from_bus_calls.run_call(steps, true, function(call_callback) return partition_interface.call.Delete(partition_object, NO_OPTIONS, INTERACTIVE_CALL_OPTIONS, call_callback) end, report_error, function()
					progress_message = ("%d of %d volumes are gone"):format(removed_count, #planned_partitioning.removed_partitions)
					delete_next_partition()
				end)
			end
			delete_next_partition()
		end)
		return steps.operation
	end

	local function disk_from_objects(objects, object_path)
		--: is(objects, bus_objects.ManagedObjects)
		--: is(object_path, String)
		--: returns(disks.Disk)
		local properties_by_interface = objects[object_path] or {}
		local block = properties_by_interface[block_interface.NAME]
		local drive_path, is_loop = bus_objects.get_text(block, "Drive"), properties_by_interface[loop_interface.NAME] ~= nil
		local drive = drive_path and (objects[drive_path] or {})[drive_interface.NAME]
		local content, size_bytes = disk_content_from_objects(objects, object_path), bus_objects.get_number(block, "Size") or 0
		local vendor, model, device_path = bus_objects.get_text(drive, "Vendor"), bus_objects.get_text(drive, "Model"), path_from_zero_terminated(bus_objects.get_text(block, "Device")) or ""
		local name = model and (vendor and vendor .. " " or "") .. model or is_loop and (path_from_zero_terminated(bus_objects.get_text(properties_by_interface[loop_interface.NAME], "BackingFile")) or ""):match("[^/]*$") or ""
		if name == "" then name = device_path end
		local is_removable = is_loop or bus_objects.get_boolean(drive, "Removable")
		local can_power_off, can_eject = bus_objects.get_boolean(drive, "CanPowerOff"), bus_objects.get_boolean(drive, "Ejectable")
		local disk_category = "internal" --: is(disk_category, disks.DiskCategory)
		if is_loop then disk_category = "image" elseif bus_objects.get_boolean(drive, "Optical") or (bus_objects.get_text(drive, "Media") or ""):find("^optical") then disk_category = "optical" elseif is_removable or bus_objects.get_boolean(drive, "MediaRemovable") then disk_category = "removable" end
		-- Only what can be mounted or unlocked. Partitioning takes all partitions into account (content.partitions).
		local volumes = {} --: is(volumes, List(disks.Volume))
		for _, partition in ipairs(content.partitions) do if is_mountable(objects, partition.block_object_path) then volumes[#volumes + 1] = partition.existing_partition.volume end end

		local function plan_partitioning(requested_volumes, callback)
			--: is(requested_volumes, List(disks.RequestedVolume))
			--: is(callback, results.ResultCallback(change_plans.ChangePlan))
			--: returns(results.Operation)
			if content.is_mounted_or_unlocked then return results.deliver_later(event_loop, callback, { discriminator = "not now", error_message = "something on the disk is open", retry_after_ms = nil }) end
			local existing_partitions = {} --: is(existing_partitions, List(partitioning.ExistingPartition))
			for index, partition in ipairs(content.partitions) do existing_partitions[index] = partition.existing_partition end
			local calculated_partitioning, error_message = partitioning.calculate_partitioning(size_bytes, existing_partitions, content.has_partition_table, requested_volumes)
			if not calculated_partitioning then return results.deliver_later(event_loop, callback, results.failed(error_message or "it can't be")) end
			local planned_partitioning = calculated_partitioning
			local changes, losses = partitioning.describe_partitioning(planned_partitioning, name)
			local steps, unchecked_formats = results.create_operation_sequence(), {}
			--: is(unchecked_formats, List(String))
			for _, planned_partition in ipairs(planned_partitioning.planned_partitions) do if planned_partition.volume_format and not planned_partition.kept_partition then unchecked_formats[#unchecked_formats + 1] = planned_partition.volume_format end end
			local manager_object = service.object(ROOT_OBJECT_PATH .. "/Manager")
			local function check_next_format()
				--: returns()
				local volume_format = table.remove(unchecked_formats)
				if not volume_format then
					local change_plan = { changes = changes, irreversible_losses = losses, unknown_effects = {}, download_size_bytes = nil, apply_changes = change_plans.create_single_use_apply(event_loop, function(apply_callback) return apply_partitioning(object_path, content.partitions, content.has_partition_table, planned_partitioning, apply_callback) end) }
					--: is(change_plan, change_plans.ChangePlan)
					return callback(results.success(change_plan))
				end
				results_from_bus_calls.run_call(steps, false, function(call_callback) return manager_interface.call.CanFormat(manager_object, volume_format, bus_objects.CALL_OPTIONS, call_callback) end, callback, function(answer)
					if not answer.available.item1 then return callback(results.failed(("creating %s isn't supported%s"):format(volume_format, answer.available.item2 ~= "" and ": there is no " .. answer.available.item2 or ""))) end
					check_next_format()
				end)
			end
			-- The callback must not run before this function returns, which it would without a format to check.
			local start_checking = function() check_next_format() end
			event_loop.schedule(start_checking, event_loop.now_ms())
			return steps.operation
		end

		local function eject(callback)
			--: is(callback, results.ResultCallback(NoValue))
			--: returns(results.Operation)
			local steps = results.create_operation_sequence()
			-- Lists again, because volumes can have been mounted since the disk was listed.
			bus_objects.get_managed_objects(steps, root_object, callback, function(objects_now)
				if not objects_now[object_path] then return callback(results.failed("it no longer exists")) end
				local current_content = disk_content_from_objects(objects_now, object_path)
				unmount_and_lock_all(steps, current_content.mounted_file_systems, current_content.unlocked_object_paths, callback, function()
					if is_loop then return results_from_bus_calls.run_call(steps, true, function(call_callback) return loop_interface.call.Delete(service.object(object_path), NO_OPTIONS, INTERACTIVE_CALL_OPTIONS, call_callback) end, callback, function() callback(results.success_without_value) end) end
					if not drive_path or not can_power_off and not can_eject then return callback(results.success_without_value) end
					local drive_object = service.object(drive_path)
					results_from_bus_calls.run_call(steps, true, function(call_callback)
						if can_power_off then return drive_interface.call.PowerOff(drive_object, NO_OPTIONS, INTERACTIVE_CALL_OPTIONS, call_callback) end
						return drive_interface.call.Eject(drive_object, NO_OPTIONS, INTERACTIVE_CALL_OPTIONS, call_callback)
					end, callback, function() callback(results.success_without_value) end)
				end)
			end)
			return steps.operation
		end

		return { id = device_path:match("[^/]*$") or object_path, name = name, disk_category = disk_category, size_bytes = size_bytes, is_removable = is_removable, volumes = volumes, plan_partitioning = not bus_objects.get_boolean(block, "ReadOnly") and plan_partitioning or nil, eject = is_removable and eject or nil }
	end

	local function list_disks(callback)
		--: is(callback, results.ResultCallback(List(disks.Disk)))
		--: returns(results.Operation)
		local steps = results.create_operation_sequence()
		bus_objects.get_managed_objects(steps, root_object, callback, function(objects)
			local listed_disks = {} --: is(listed_disks, List(disks.Disk))
			for _, block_object in ipairs(bus_objects.list_objects_with_interface(objects, block_interface.NAME)) do
				local is_whole = not block_object.properties_by_interface[partition_interface.NAME] and not bus_objects.get_text(block_object.interface_properties, "CryptoBackingDevice")
				local loop_properties = block_object.properties_by_interface[loop_interface.NAME]
				-- Omits loop devices of other users, such as those of a container.
				local is_own = loop_properties ~= nil and bus_objects.get_number(loop_properties, "SetupByUID") == dependencies.user_id
				if is_whole and (bus_objects.get_text(block_object.interface_properties, "Drive") or is_own) and (bus_objects.get_number(block_object.interface_properties, "Size") or 0) > 0 and not bus_objects.get_boolean(block_object.interface_properties, "HintIgnore") then listed_disks[#listed_disks + 1] = disk_from_objects(objects, block_object.path) end
			end
			callback(results.success(listed_disks))
		end)
		return steps.operation
	end

	local open_image_file = dependencies.open_image_file
	local function attach_image_read_only(path, callback)
		--: is(path, String)
		--: is(callback, results.ResultCallback(String))
		--: returns(results.Operation)
		local opened_descriptor, error_message = nil, nil --: is(opened_descriptor, Optional(libc.Descriptor)); is(error_message, Optional(String))
		if open_image_file then opened_descriptor, error_message = open_image_file(path) end
		if not opened_descriptor then return results.deliver_later(event_loop, callback, results.failed(error_message or "it can't be opened")) end
		local descriptor = opened_descriptor
		return results_from_bus_calls.start_operation(true, function(call_callback) return manager_interface.call.LoopSetup(service.object(ROOT_OBJECT_PATH .. "/Manager"), descriptor, READ_ONLY_OPTIONS, INTERACTIVE_CALL_OPTIONS, call_callback) end, function(result)
			if result.discriminator ~= "done" then return callback(result) end
			callback(results.success(result.value.resulting_device:match("[^/]*$") or result.value.resulting_device))
		end)
	end

	local udisks_disks = { list_disks = list_disks, subscribe_to_disks = function(listener) return state_subscriptions.subscribe_to_state(event_loop, list_disks, bus_objects.create_change_subscriber(root_object), disks.fingerprint_from_disks, listener) end, attach_image_read_only = open_image_file and attach_image_read_only or nil } --: is(udisks_disks, disks.Disks)
	return udisks_disks
end

return M
