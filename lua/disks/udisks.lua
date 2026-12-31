-- udisks({ tools, bus, user_id, folder_at, room_at, open_image, users_of }) -> the disks.disk.Disks that UDisks has. bus: the system's. folder_at(path): the Folder there, for what
-- was opened. room_at(path): the space of the file system there, or nil and why, as linux.proc_and_sys has it. user_id: of this process
--   open_image(path) -> a descriptor of the file there, opened for reading, which the bus closes, or nil and why. nil: no file can be shown as a disk
--   users_of(path) -> the names of the programs that use something below this folder, as far as this user can see them
--
-- Loop devices, which show a file as a disk, are among them if this user set them up; taking one out ends it, and the file stays. What a desktop shouldn't show, as UDisks
-- says (HintIgnore), isn't, and neither is a part of a disk with no file system and no encryption, such as swap. A volume that belongs to something bigger, such as LVM or a RAID,
-- can't be opened by itself. If the person has to allow something, polkit asks them, and that takes as long as it takes.
--
-- The file system that the computer runs from can't be closed here: UDisks would only refuse.
local block_made = require("dbus.made.org_freedesktop_UDisks2_Block")
local bus_objects = require("services.bus_objects")
local results_from_bus_calls = require("services.results_from_bus_calls")
local disks = require("disks.disk")
local division = require("disks.division")
local drive_made = require("dbus.made.org_freedesktop_UDisks2_Drive")
local encrypted_made = require("dbus.made.org_freedesktop_UDisks2_Encrypted")
local filesystem_made = require("dbus.made.org_freedesktop_UDisks2_Filesystem")
local folders = require("folders.folder")
local libc = require("c.libc")
local state_subscriptions = require("services.state_subscriptions")
local loop_made = require("dbus.made.org_freedesktop_UDisks2_Loop")
local manager_made = require("dbus.made.org_freedesktop_UDisks2_Manager")
local partition_made = require("dbus.made.org_freedesktop_UDisks2_Partition")
local plans = require("change_plans.change_plan")
local results = require("results")
local services = require("dbus.service")
local table_made = require("dbus.made.org_freedesktop_UDisks2_PartitionTable")
local values = require("dbus.variant_values")

--: local Nothing = results.NoValue
--: Variants = Map(String, values.Variant)
--: FileSystemSpace = { size = Number, free = Number, available = Number }
--: Options = {
--:   event_loop = results.EventLoop,
--:   bus = services.Bus,
--:   user_id = Number,
--:   get_folder = Function({ String }, { folders.Folder }),
--:   room_at = Function({ String }, { Optional(FileSystemSpace), Optional(String) }),
--:   open_image = Optional(Function({ String }, { Optional(libc.Descriptor), Optional(String) })),
--:   users_of = Function({ String }, { List(String) }),
--: }
-- What is closed for a volume. path: of the block device with the file system. at: where it's mounted
--: Mounted = { path = String, at = String }
-- A volume and where it is. path: of the partition, or of the disk that isn't divided. identity: what it's compared by, to see whether it's still the same
--: Place = { path = String, identity = String, part = division.Part }

local PATH = "/org/freedesktop/UDisks2"
-- Somebody can have to type in a password first, or a slow stick has to take all that wasn't written yet.
local LONG = { timeout_ms = 600000, may_ask = true } --: is(LONG, services.CallOptions)
-- GUIDs of partition types (UEFI specification 2.10, 5.3.3, and what Windows and the Discoverable Partitions Specification define).
local FOR_WINDOWS, FOR_LINUX = "ebd0a0a2-b9e5-4433-87c0-68b6b72699c7", "0fc63daf-8483-4772-8e79-3d69d8477de4"
local WINDOWS_FORMATS = { vfat = true, exfat = true, ntfs = true } --: is(WINDOWS_FORMATS, Set(String))
local NONE = {} --: is(NONE, Variants)
-- udisks(8), "Loop": the file is opened for reading only, so nothing mounted from it can change it.
local READ_ONLY = { ["read-only"] = values.variant("b", values.flag(true)) } --: is(READ_ONLY, Variants)
-- The kinds of content (Block's IdUsage, as libblkid has them) that a person can open.
local OPENED = { filesystem = true, crypto = true } --: is(OPENED, Set(String))

-- A path as the kernel has it ends with a zero.
local function place_text(bytes)
	--: is(bytes, Optional(String))
	--: returns(Optional(String))
	return bytes and (bytes:gsub("%z.*$", "")) or nil
end

return function(options)
	--: is(options, Options)
	local tools = options.event_loop
	local service = options.bus.service("org.freedesktop.UDisks2")
	local root = service.object(PATH)

	local function mounted_at(all)
		--: is(all, Map(String, bus_objects.InterfaceProperties))
		--: returns(Optional(String))
		return place_text(bus_objects.get_text_list(all[filesystem_made.NAME], "MountPoints")[1])
	end

	local function mount(steps, path, tell)
		--: is(steps, results.OperationSequence)
		--: is(path, String)
		--: is(tell, results.ResultCallback(disks.Opened))
		--: returns()
		results_from_bus_calls.run_call(steps, true, function(done) return filesystem_made.call.Mount(service.object(path), NONE, LONG, done) end, tell, function(answer)
			local open = { discriminator = "open", folder = options.get_folder(answer.mount_path), place = answer.mount_path } --: is(open, disks.IsOpen)
			tell(results.success(open))
		end)
	end

	-- login: that was given for it, nil for the first time.
	local function unlock(path, login, told)
		--: is(path, String)
		--: is(login, Optional(results.Credentials))
		--: is(told, results.ResultCallback(disks.Opened))
		--: returns(results.Operation)
		local function need(is_first)
			--: is(is_first, Boolean)
			local needs = { discriminator = "needs password", is_first = is_first, go_on = function(own, tell) return unlock(path, own, tell) end } --: is(needs, disks.NeedsPassword)
			return results.success(needs)
		end
		if not login then return results.deliver_later(tools, told, need(true)) end
		local steps = results.create_operation_sequence()
		results_from_bus_calls.run_call(steps, true, function(done) return encrypted_made.call.Unlock(service.object(path), login.password, NONE, LONG, done) end, function(trouble)
			-- libcryptsetup's EPERM, which UDisks only passes on as a text.
			if trouble.discriminator == "failed" and (trouble.error_message:find("Operation not permitted", 1, true) or trouble.error_message:find("Incorrect passphrase", 1, true)) then return told(need(false)) end
			told(trouble)
		end, function(answer) mount(steps, answer.cleartext_device, told) end)
		return steps.operation
	end

	-- What is closed for a volume: the file system, and the encryption around it.
	local function close_all(steps, paths, crypts, fail, next_)
		--: is(steps, results.OperationSequence)
		--: is(paths, List(Mounted))
		--: is(crypts, List(String))
		--: is(fail, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({}, {}))
		--: returns()
		local at = 0
		local function next_one()
			--: returns()
			at = at + 1
			local mounted, crypt = paths[at], crypts[at - #paths]
			if mounted then
				return results_from_bus_calls.run_call(steps, true, function(done) return filesystem_made.call.Unmount(service.object(mounted.path), NONE, LONG, done) end, function(trouble)
					-- umount(2)'s EBUSY, which UDisks passes on as org.freedesktop.UDisks2.Error.DeviceBusy with mount's own words.
					if (trouble.discriminator == "failed" or trouble.discriminator == "not now") and trouble.error_message:find("busy", 1, true) then
						local users = options.users_of(mounted.at)
						return fail({ discriminator = "not now", error_message = #users > 0 and "in use by " .. table.concat(users, ", ") or "in use", retry_after_ms = nil })
					end
					fail(trouble)
				end, function() next_one() end)
			end
			if crypt then return results_from_bus_calls.run_call(steps, true, function(done) return encrypted_made.call.Lock(service.object(crypt), NONE, LONG, done) end, fail, function() next_one() end) end
			next_()
		end
		next_one()
	end

	local function volume_of(objects, path)
		--: is(objects, bus_objects.ManagedObjects)
		--: is(path, String)
		--: returns(disks.Volume, Boolean, Optional(Mounted), Optional(String))
		local all = objects[path] or {}
		local block, inner, inner_path = all[block_made.NAME], all, path
		local size, is_encrypted, is_unlocked = bus_objects.get_number(block, "Size") or 0, all[encrypted_made.NAME] ~= nil, false
		if is_encrypted then
			for _, one in ipairs(bus_objects.list_objects_with_interface(objects, block_made.NAME)) do
				if bus_objects.get_text(one.interface_properties, "CryptoBackingDevice") == path then inner, inner_path, is_unlocked = one.properties_by_interface, one.path, true end
			end
		end
		local at, can_mount = mounted_at(inner), inner[filesystem_made.NAME] ~= nil
		-- What the computer runs from: closing it would be refused.
		local can_close = at ~= "/"
		local device = place_text(bus_objects.get_text(block, "Device")) or path
		local uuid = bus_objects.get_text(block, "IdUUID")
		local id = uuid and uuid ~= "" and uuid .. "-" .. (device:match("[^/]*$") or "") or device:match("[^/]*$") or path
		local label, format = bus_objects.get_text(inner[block_made.NAME], "IdLabel") or bus_objects.get_text(all[partition_made.NAME], "Name"), bus_objects.get_text((is_unlocked and inner or all)[block_made.NAME], "IdType")
		local open = nil --: is(open, Optional(Function({ results.ResultCallback(disks.Opened) }, { results.Operation })))
		if is_encrypted and not is_unlocked then open = function(told) return unlock(path, nil, told) end
		elseif can_mount and not at then open = function(told)
			local steps = results.create_operation_sequence()
			mount(steps, inner_path, told)
			return steps.operation
		end end
		local volume = { id = id, label = label, format = format, is_encrypted = is_encrypted, is_locked = is_encrypted and not is_unlocked, size_bytes = size, place = at, folder = at and options.get_folder(at) or nil, find_space = at and function(told)
			local room, why = options.room_at(at)
			if not room then return results.deliver_later(tools, told, results.failed(why or "unknown error")) end
			local space = { total_bytes = room.size, free_bytes = room.available } --: is(space, disks.Space)
			return results.deliver_later(tools, told, results.success(space))
		end or nil, open = open, close = (at or is_unlocked) and can_close and function(told)
			local steps = results.create_operation_sequence()
			close_all(steps, at and { { path = inner_path, at = at } } or {}, is_unlocked and { path } or {}, told, function() told(results.success_without_value) end)
			return steps.operation
		end or nil }
		--: is(volume, disks.Volume)
		local mounted = at and { path = inner_path, at = at } or nil --: is(mounted, Optional(Mounted))
		return volume, (at or is_unlocked) and true or false, mounted, is_unlocked and path or nil
	end

	-- Whether a person can do something with what is on this block device.
	local function is_shown(objects, path)
		--: is(objects, bus_objects.ManagedObjects)
		--: is(path, String)
		--: returns(Boolean)
		local block = (objects[path] or {})[block_made.NAME]
		return not bus_objects.get_boolean(block, "HintIgnore") and OPENED[bus_objects.get_text(block, "IdUsage") or ""] == true
	end

	-- The volumes of a disk, in their order, and whether it has a partition table.
	local function places_of(objects, path)
		--: is(objects, bus_objects.ManagedObjects)
		--: is(path, String)
		--: returns({ places = List(Place), is_divided = Boolean, is_open = Boolean, mounted = List(Mounted), unlocked = List(String) })
		local own, all, is_open, mounted, unlocked = objects[path] or {}, {}, false, {}, {}
		--: is(all, List(Place)); is(mounted, List(Mounted)); is(unlocked, List(String))
		local function add(at, offset)
			--: is(at, String)
			--: is(offset, Number)
			--: returns()
			local volume, is_this_open, mount_path, crypt_path = volume_of(objects, at)
			local block = (objects[at] or {})[block_made.NAME]
			is_open = is_open or is_this_open
			if mount_path then mounted[#mounted + 1] = mount_path end
			if crypt_path then unlocked[#unlocked + 1] = crypt_path end
			all[#all + 1] = { path = at, identity = ("%s %d %d %s %s"):format(at, offset, volume.size_bytes, bus_objects.get_text(block, "IdUUID") or "", bus_objects.get_text(block, "IdType") or ""),
				part = { volume = volume, offset_bytes = offset, size_bytes = volume.size_bytes } }
		end
		local is_divided = own[table_made.NAME] ~= nil
		if is_divided then
			for _, one in ipairs(bus_objects.list_objects_with_interface(objects, partition_made.NAME)) do
				-- An extended partition only has others in it.
				if bus_objects.get_text(one.interface_properties, "Table") == path and not bus_objects.get_boolean(one.interface_properties, "IsContainer") then add(one.path, bus_objects.get_number(one.interface_properties, "Offset") or 0) end
			end
			table.sort(all, function(a, b) return a.part.offset_bytes < b.part.offset_bytes end)
		else add(path, 0) end
		return { places = all, is_divided = is_divided, is_open = is_open, mounted = mounted, unlocked = unlocked }
	end
	local function identity_of(places)
		--: is(places, List(Place))
		--: returns(String)
		local all = {} --: is(all, List(String))
		for i, one in ipairs(places) do all[i] = one.identity end
		return table.concat(all, "\n")
	end

	local function carry_out(path, places, is_divided, plan, told)
		--: is(path, String)
		--: is(places, List(Place))
		--: is(is_divided, Boolean)
		--: is(plan, division.Division)
		--: is(told, results.ResultCallback(Nothing))
		--: returns(results.Operation)
		local steps, disk = results.create_operation_sequence(), service.object(path)
		bus_objects.get_managed_objects(steps, root, told, function(objects)
			local now = places_of(objects, path)
			if identity_of(now.places) ~= identity_of(places) or now.is_divided ~= is_divided then return told(results.failed("the disk isn't as it was when this was planned")) end
			if now.is_open then return told({ discriminator = "not now", error_message = "something on the disk is open", retry_after_ms = nil }) end
			local how_far = "nothing was done"
			local function fail(trouble)
				--: is(trouble, results.ErrorResult)
				--: returns()
				if trouble.discriminator == "failed" then return told(results.failed(trouble.error_message .. "; " .. how_far)) end
				-- Something was done already, so it can't be tried again as it is.
				if trouble.discriminator == "not now" and how_far ~= "nothing was done" then return told(results.failed(trouble.error_message .. "; " .. how_far)) end
				if trouble.discriminator == "stopped" then return told({ discriminator = "unclear", error_message = "it was stopped on the way; " .. how_far }) end
				told(trouble)
			end
			local at = 0
			local function add_next()
				--: returns()
				at = at + 1
				local piece = plan.pieces[at]
				if not piece then return told(results.success_without_value) end
				if piece.kept then return add_next() end
				local format, label = piece.format, piece.label
				local type_ = format and WINDOWS_FORMATS[format] and FOR_WINDOWS or FOR_LINUX
				local function added()
					how_far = ("%d of %d volumes are there"):format(at, #plan.pieces)
					add_next()
				end
				if format then
					local how = {} --: is(how, Variants)
					if label then how.label = values.variant("s", values.text(label)) end
					return results_from_bus_calls.run_call(steps, true, function(done) return table_made.call.CreatePartitionAndFormat(disk, piece.offset_bytes, piece.size_bytes, type_, label or "", NONE, format, how, LONG, done) end, fail, function() added() end)
				end
				results_from_bus_calls.run_call(steps, true, function(done) return table_made.call.CreatePartition(disk, piece.offset_bytes, piece.size_bytes, type_, label or "", NONE, LONG, done) end, fail, function() added() end)
			end
			if plan.makes_table then
				return results_from_bus_calls.run_call(steps, true, function(done) return block_made.call.Format(disk, "gpt", NONE, LONG, done) end, fail, function()
					how_far = "what was on the disk is gone"
					add_next()
				end)
			end
			local gone = 0
			local function remove_next()
				--: returns()
				gone = gone + 1
				local part = plan.goes[gone]
				if not part then return add_next() end
				local own = nil --: is(own, Optional(String))
				for _, one in ipairs(places) do if one.part == part then own = one.path end end
				if not own then return remove_next() end
				local partition = service.object(own)
				results_from_bus_calls.run_call(steps, true, function(done) return partition_made.call.Delete(partition, NONE, LONG, done) end, fail, function()
					how_far = ("%d of %d volumes are gone"):format(gone, #plan.goes)
					remove_next()
				end)
			end
			remove_next()
		end)
		return steps.operation
	end

	local function disk_of(objects, path)
		--: is(objects, bus_objects.ManagedObjects)
		--: is(path, String)
		--: returns(disks.Disk)
		local all = objects[path] or {}
		local block = all[block_made.NAME]
		local drive_path, is_loop = bus_objects.get_text(block, "Drive"), all[loop_made.NAME] ~= nil
		local drive = drive_path and (objects[drive_path] or {})[drive_made.NAME]
		local now, size = places_of(objects, path), bus_objects.get_number(block, "Size") or 0
		local maker, model, device = bus_objects.get_text(drive, "Vendor"), bus_objects.get_text(drive, "Model"), place_text(bus_objects.get_text(block, "Device")) or ""
		local name = model and (maker and maker .. " " or "") .. model or is_loop and (place_text(bus_objects.get_text(all[loop_made.NAME], "BackingFile")) or ""):match("[^/]*$") or ""
		if name == "" then name = device end
		local is_removable = is_loop or bus_objects.get_boolean(drive, "Removable")
		local can_power_off, can_eject = bus_objects.get_boolean(drive, "CanPowerOff"), bus_objects.get_boolean(drive, "Ejectable")
		local kind = "internal" --: is(kind, disks.Kind)
		if is_loop then kind = "image" elseif bus_objects.get_boolean(drive, "Optical") or (bus_objects.get_text(drive, "Media") or ""):find("^optical") then kind = "optical" elseif is_removable or bus_objects.get_boolean(drive, "MediaRemovable") then kind = "removable" end
		-- Only what a person can open; dividing a disk still sees all of its parts (now.places).
		local volumes = {} --: is(volumes, List(disks.Volume))
		for _, one in ipairs(now.places) do if is_shown(objects, one.path) then volumes[#volumes + 1] = one.part.volume end end

		local function plan_division(wanted, told)
			--: is(wanted, List(disks.Wanted))
			--: is(told, results.ResultCallback(plans.ChangePlan))
			--: returns(results.Operation)
			if now.is_open then return results.deliver_later(tools, told, { discriminator = "not now", error_message = "something on the disk is open", retry_after_ms = nil }) end
			local parts = {} --: is(parts, List(division.Part))
			for i, one in ipairs(now.places) do parts[i] = one.part end
			local own, why = division.calculate_division(size, parts, now.is_divided, wanted)
			if not own then return results.deliver_later(tools, told, results.failed(why or "it can't be")) end
			local plan = own
			local changes, losses = division.plan_parts(plan, name)
			local steps, left = results.create_operation_sequence(), {}
			--: is(left, List(String))
			for _, piece in ipairs(plan.pieces) do if piece.format and not piece.kept then left[#left + 1] = piece.format end end
			local manager = service.object(PATH .. "/Manager")
			local function next_one()
				--: returns()
				local format = table.remove(left)
				if not format then
					local whole = { changes = changes, irreversible_losses = losses, unknown_effects = {}, download_size_bytes = nil, apply_changes = plans.create_single_use_apply(tools, function(tell) return carry_out(path, now.places, now.is_divided, plan, tell) end) }
					--: is(whole, plans.ChangePlan)
					return told(results.success(whole))
				end
				results_from_bus_calls.run_call(steps, false, function(done) return manager_made.call.CanFormat(manager, format, bus_objects.CALL_OPTIONS, done) end, told, function(answer)
					if not answer.available.item1 then return told(results.failed(("creating %s isn't supported%s"):format(format, answer.available.item2 ~= "" and ": there is no " .. answer.available.item2 or ""))) end
					next_one()
				end)
			end
			-- Never before this returns: without a format, nothing has to be asked.
			local begin = function() next_one() end
			tools.schedule(begin, tools.now_ms())
			return steps.operation
		end

		local function take_out(told)
			--: is(told, results.ResultCallback(Nothing))
			--: returns(results.Operation)
			local steps = results.create_operation_sequence()
			-- As it is by now, since volumes can have been opened after this was told.
			bus_objects.get_managed_objects(steps, root, told, function(objects_now)
				if not objects_now[path] then return told(results.failed("it no longer exists")) end
				local current = places_of(objects_now, path)
				close_all(steps, current.mounted, current.unlocked, told, function()
					if is_loop then return results_from_bus_calls.run_call(steps, true, function(done) return loop_made.call.Delete(service.object(path), NONE, LONG, done) end, told, function() told(results.success_without_value) end) end
					if not drive_path or not can_power_off and not can_eject then return told(results.success_without_value) end
					local own = service.object(drive_path)
					results_from_bus_calls.run_call(steps, true, function(done)
						if can_power_off then return drive_made.call.PowerOff(own, NONE, LONG, done) end
						return drive_made.call.Eject(own, NONE, LONG, done)
					end, told, function() told(results.success_without_value) end)
				end)
			end)
			return steps.operation
		end

		return { id = device:match("[^/]*$") or path, name = name, kind = kind, size_bytes = size, is_removable = is_removable, volumes = volumes, plan_division = not bus_objects.get_boolean(block, "ReadOnly") and plan_division or nil, take_out = is_removable and take_out or nil }
	end

	local function list(told)
		--: is(told, results.ResultCallback(List(disks.Disk)))
		--: returns(results.Operation)
		local steps = results.create_operation_sequence()
		bus_objects.get_managed_objects(steps, root, told, function(objects)
			local all = {} --: is(all, List(disks.Disk))
			for _, one in ipairs(bus_objects.list_objects_with_interface(objects, block_made.NAME)) do
				local is_whole = not one.properties_by_interface[partition_made.NAME] and not bus_objects.get_text(one.interface_properties, "CryptoBackingDevice")
				local loop = one.properties_by_interface[loop_made.NAME]
				-- A loop device of somebody else, such as a container's, isn't this person's to take out.
				local is_own = loop ~= nil and bus_objects.get_number(loop, "SetupByUID") == options.user_id
				if is_whole and (bus_objects.get_text(one.interface_properties, "Drive") or is_own) and (bus_objects.get_number(one.interface_properties, "Size") or 0) > 0 and not bus_objects.get_boolean(one.interface_properties, "HintIgnore") then all[#all + 1] = disk_of(objects, one.path) end
			end
			told(results.success(all))
		end)
		return steps.operation
	end

	local open_image = options.open_image
	local function add_image(path, told)
		--: is(path, String)
		--: is(told, results.ResultCallback(String))
		--: returns(results.Operation)
		local fd, why = nil, nil --: is(fd, Optional(libc.Descriptor)); is(why, Optional(String))
		if open_image then fd, why = open_image(path) end
		if not fd then return results.deliver_later(tools, told, results.failed(why or "it can't be opened")) end
		local own = fd
		return results_from_bus_calls.start_operation(true, function(done) return manager_made.call.LoopSetup(service.object(PATH .. "/Manager"), own, READ_ONLY, LONG, done) end, function(result)
			if result.discriminator ~= "done" then return told(result) end
			told(results.success(result.value.resulting_device:match("[^/]*$") or result.value.resulting_device))
		end)
	end

	local own = { list = list, follow = function(follower) return state_subscriptions.subscribe_to_state(tools, list, bus_objects.create_change_subscriber(root), disks.fingerprint_from_disks, follower) end, add_image = open_image and add_image or nil } --: is(own, disks.Disks)
	return own
end
