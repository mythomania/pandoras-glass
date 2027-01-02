-- The list of drives: creates the rows of disks.drive_rows from a disks.disk.Disks and keeps them current.
--
-- Checks the disks only while the list has a listener or someone subscribed to new volumes, and checks the free space repeatedly only while
-- the list has a listener.
local disks = require("disks.disk")
local property = require("search.property")
local results = require("results")
local drive_rows = require("disks.drive_rows")

--: local NoValue = results.NoValue
-- drive_check_interval_ms: How often the free space is checked while the list has a listener.
-- show_message(text): Shows the user a message after a successful operation, such as that a drive can be removed.
--: DriveListDependencies = {
--:   event_loop = results.EventLoop,
--:   disks = disks.Disks,
--:   drive_check_interval_ms = Number,
--:   show_message = Function({ String }, {}),
--: }
--: is_data_type(DriveListDependencies)
-- row_fingerprint: Changes if the properties or the available functions of the row change.
-- is_announced: Whether the user wants to know when this volume is connected.
--: ListedVolume = {
--:   row = drive_rows.Row,
--:   row_fingerprint = String,
--:   is_announced = Boolean,
--: }
-- mount_image_read_only(path, callback): Attaches a disk image, mounts its first volume that can be mounted, and returns the path of the
--   folder. Detaches the image if it has none. nil if images aren't supported.
-- subscribe_to_new_volumes(callback): Calls callback(key, name) for each removable or optical volume that is connected later. Returns a
--   function that unsubscribes. Does nothing if the disks can't be listed.
--: DriveListService = {
--:   listing = drive_rows.Listing,
--:   mount_image_read_only = Optional(Function({ String, results.ResultCallback(String) }, { results.Operation })),
--:   subscribe_to_new_volumes = Function({ Function({ String, String }, {}) }, { Function({}, {}) }),
--: }

local CATEGORY_LABELS = { internal = "internal", removable = "removable", optical = "optical", image = "disk image" } --: is(CATEGORY_LABELS, Map(disks.DiskCategory, String))
-- Disks that the user has just connected or inserted, as opposed to images that they attached themselves.
local ANNOUNCED_CATEGORIES = { removable = true, optical = true } --: is(ANNOUNCED_CATEGORIES, Set(String))

-- Keys are parts of addresses. Encodes each byte except letters, digits, "." and "-" as "_" and two hexadecimal digits.
local function key_from_id(id)
	--: is(id, String)
	--: returns(String)
	return (id:gsub("[^%w.-]", function(character) return ("_%02x"):format(character:byte() or 0) end))
end

local function text_property(name, value)
	--: is(name, String); is(value, String)
	--: returns(property.TextProperty)
	local new_property = { discriminator = "text", name = name, text = value } --: is(new_property, property.TextProperty)
	return new_property
end
local function number_property(name, value)
	--: is(name, String); is(value, Number)
	--: returns(property.NumberProperty)
	local new_property = { discriminator = "number", name = name, number = value } --: is(new_property, property.NumberProperty)
	return new_property
end

-- For volumes without a label, such as "8.4 MB volume", or "5.0 GB encrypted volume" while the label is encrypted.
local function format_size(bytes)
	--: is(bytes, Number)
	--: returns(String)
	local units, index = { "bytes", "kB", "MB", "GB", "TB", "PB" }, 1 --: is(units, List(String))
	while bytes >= 1000 and index < #units do bytes, index = bytes / 1000, index + 1 end
	local unit = units[index] or ""
	if index == 1 then return ("%d %s"):format(bytes, unit) end
	if bytes >= 100 then return ("%.0f %s"):format(bytes, unit) end
	return ("%.1f %s"):format(bytes, unit)
end

-- Removes the name of the D-Bus error at the start and the period at the end.
local function readable_error_message(error_result)
	--: is(error_result, results.ErrorResult)
	--: returns(String)
	local error_message = results.error_message_from_result(error_result):gsub("^GDBus%.Error:[%w_.]+: ", "")
	return (error_message:gsub("%.+$", ""))
end

local M = {}

function M.create_drive_list_service(dependencies)
	--: is(dependencies, DriveListDependencies)
	--: returns(DriveListService)
	local event_loop, disk_source = dependencies.event_loop, dependencies.disks
	local listed_volumes_by_key, is_listed = {}, false --: is(listed_volumes_by_key, Map(String, ListedVolume))
	local change_listeners = {} --: is(change_listeners, List(results.EventListener(drive_rows.ListChanges)))
	local new_volume_callbacks = {} --: is(new_volume_callbacks, List(Function({ String, String }, {})))
	local stop_checking = nil --: is(stop_checking, Optional(Function({}, {})))
	local refresh = function() end

	-- Wraps an action so that its errors say what couldn't be done with which drive.
	local function with_readable_errors(verb, name, action, on_success)
		--: is(verb, String); is(name, String); is(action, Function({ results.ResultCallback(NoValue) }, { results.Operation })); is(on_success, Optional(Function({}, {})))
		--: returns(Function({ results.ResultCallback(NoValue) }, { results.Operation }))
		return function(callback)
			--: is(callback, results.ResultCallback(NoValue))
			return action(function(result)
				if result.discriminator == "failed" or result.discriminator == "not now" then return callback(results.failed("Can't " .. verb .. " “" .. name .. "”: " .. readable_error_message(result) .. ".")) end
				if result.discriminator ~= "done" then return callback(result) end
				if on_success then on_success() end
				refresh()
				callback(result)
			end)
		end
	end

	-- Mounts a volume and returns the path of its folder. passphrase: nil if the volume isn't locked.
	local function mount_volume(volume, name, passphrase, callback)
		--: is(volume, disks.Volume); is(name, String); is(passphrase, Optional(String)); is(callback, results.ResultCallback(String))
		--: returns(results.Operation)
		local mount = volume.mount
		if not mount then return results.deliver_later(event_loop, callback, results.failed("Can't open “" .. name .. "”: it has no file system that can be mounted.")) end
		local steps = results.create_operation_sequence()
		local function on_mount_result(result)
			--: is(result, results.Result(disks.MountOutcome))
			if result.discriminator ~= "done" then
				if result.discriminator == "failed" or result.discriminator == "not now" then return callback(results.failed("Can't mount “" .. name .. "”: " .. readable_error_message(result) .. ".")) end
				return callback(result)
			end
			local mount_outcome = result.value
			if mount_outcome.discriminator == "mounted" then
				refresh()
				local mount_point = mount_outcome.mounted_at_path
				if not mount_point then return callback(results.failed("Can't open “" .. name .. "”: its folder isn't on this computer.")) end
				return callback(results.success(mount_point))
			end
			if not passphrase then return callback(results.failed("Can't mount “" .. name .. "”: it's locked. Unlock it first.")) end
			if not mount_outcome.is_first_attempt then return callback(results.failed("Can't unlock “" .. name .. "”: wrong passphrase.")) end
			steps.set_current_operation(mount_outcome.unlock_and_mount({ user_name = "", password = passphrase }, on_mount_result))
		end
		--: is(on_mount_result, results.ResultCallback(disks.MountOutcome))
		steps.set_current_operation(mount(on_mount_result))
		return steps.operation
	end

	-- space: nil if the volume isn't mounted or its space is unknown.
	local function listed_volume_from(disk, volume, space)
		--: is(disk, disks.Disk); is(volume, Optional(disks.Volume)); is(space, Optional(disks.VolumeSpace))
		--: returns(ListedVolume)
		local size_bytes = volume and volume.size_bytes or disk.size_bytes
		local name = volume and volume.label or volume and format_size(size_bytes) .. (volume.is_encrypted and " encrypted volume" or " volume") or disk.name
		local mount_point, is_locked = volume and volume.mount_point, volume ~= nil and volume.is_locked
		local state = not volume and "no file system" or mount_point and "mounted" or is_locked and "locked" or "not mounted"
		local properties = { text_property(property.names.title, name), text_property("drive", disk.name), text_property("kind", CATEGORY_LABELS[disk.disk_category] or disk.disk_category), text_property("state", state), number_property("size_bytes", size_bytes) } --: is(properties, List(property.Property))
		local volume_format = volume and volume.volume_format
		if volume_format then properties[#properties + 1] = text_property("file_system", volume_format) end
		if mount_point then properties[#properties + 1] = text_property("mounted_at", mount_point) end
		if volume then properties[#properties + 1] = { discriminator = "yes or no", name = "is_encrypted", is_true = volume.is_encrypted } end
		if space and space.total_bytes > 0 then
			properties[#properties + 1] = number_property("free_bytes", space.available_bytes)
			properties[#properties + 1] = number_property("used_share", math.max(0, math.min(1, 1 - space.available_bytes / space.total_bytes)))
		end
		local mount, unmount_and_lock, eject = volume and volume.mount, volume and volume.unmount_and_lock, disk.eject
		local can_open_folder = volume ~= nil and not is_locked and (mount_point ~= nil or mount ~= nil)
		local row = { key = key_from_id(volume and volume.id or "disk-" .. disk.id), name = name, properties = properties,
			open_place = volume and can_open_folder and function(callback)
				--: is(callback, results.ResultCallback(String))
				if mount_point then return results.deliver_later(event_loop, callback, results.success(mount_point)) end
				return mount_volume(volume, name, nil, callback)
			end or nil,
			unlock_place = volume and is_locked and mount and function(passphrase, callback)
				--: is(passphrase, String); is(callback, results.ResultCallback(NoValue))
				return mount_volume(volume, name, passphrase, function(result)
					if result.discriminator == "done" then return callback(results.success_without_value) end
					callback(result)
				end)
			end or nil,
			mount_drive = volume and not is_locked and not mount_point and mount and function(callback)
				--: is(callback, results.ResultCallback(NoValue))
				return mount_volume(volume, name, nil, function(result)
					if result.discriminator == "done" then return callback(results.success_without_value) end
					callback(result)
				end)
			end or nil,
			unmount_drive = unmount_and_lock and with_readable_errors("unmount", name, unmount_and_lock, nil) or nil,
			eject_drive = eject and with_readable_errors("eject", disk.name, eject, disk.disk_category == "removable" and function() dependencies.show_message("“" .. disk.name .. "” can be removed.") end or nil) or nil }
		--: is(row, drive_rows.Row)
		local parts = { row.key, tostring(row.open_place ~= nil), tostring(row.unlock_place ~= nil), tostring(row.mount_drive ~= nil), tostring(row.unmount_drive ~= nil), tostring(row.eject_drive ~= nil) } --: is(parts, List(String))
		for _, shown_property in ipairs(properties) do parts[#parts + 1] = shown_property.name .. "=" .. (shown_property.discriminator == "text" and shown_property.text or shown_property.discriminator == "number" and tostring(shown_property.number) or shown_property.discriminator == "yes or no" and tostring(shown_property.is_true) or "") end
		local listed_volume = { row = row, row_fingerprint = table.concat(parts, "\n"), is_announced = ANNOUNCED_CATEGORIES[disk.disk_category] == true and (row.open_place ~= nil or row.unlock_place ~= nil) } --: is(listed_volume, ListedVolume)
		return listed_volume
	end

	-- Calls back when the space of every mounted volume was read.
	local function read_listed_volumes(listed_disks, callback)
		--: is(listed_disks, List(disks.Disk)); is(callback, Function({ List(ListedVolume) }, {}))
		--: returns()
		local listed_volumes, pending_count = {}, 1 --: is(listed_volumes, List(ListedVolume))
		local function finish_one()
			--: returns()
			pending_count = pending_count - 1
			if pending_count == 0 then callback(listed_volumes) end
		end
		for _, disk in ipairs(listed_disks) do
			-- Omits built-in disks without a volume, because the user can't do anything with them here.
			if #disk.volumes == 0 and disk.disk_category ~= "internal" then listed_volumes[#listed_volumes + 1] = listed_volume_from(disk, nil, nil) end
			for _, volume in ipairs(disk.volumes) do
				local index = #listed_volumes + 1
				listed_volumes[index] = listed_volume_from(disk, volume, nil)
				local read_space = volume.read_space
				if read_space then
					pending_count = pending_count + 1
					read_space(function(space_result)
						if space_result.discriminator ~= "done" then return finish_one() end
						listed_volumes[index] = listed_volume_from(disk, volume, space_result.value)
						finish_one()
					end)
				end
			end
		end
		finish_one()
	end

	local function replace_listed_volumes(current_volumes)
		--: is(current_volumes, List(ListedVolume))
		--: returns()
		local changes, current_volumes_by_key, was_listed = { changed_rows = {}, removed_keys = {} }, {}, is_listed --: is(changes, drive_rows.ListChanges); is(current_volumes_by_key, Map(String, ListedVolume))
		local new_volumes = {} --: is(new_volumes, List(ListedVolume))
		for _, listed_volume in ipairs(current_volumes) do
			local key = listed_volume.row.key
			if not current_volumes_by_key[key] then
				current_volumes_by_key[key] = listed_volume
				local previous_volume = listed_volumes_by_key[key]
				if not previous_volume or previous_volume.row_fingerprint ~= listed_volume.row_fingerprint then changes.changed_rows[#changes.changed_rows + 1] = listed_volume.row end
				if not previous_volume and listed_volume.is_announced then new_volumes[#new_volumes + 1] = listed_volume end
			end
		end
		for key in pairs(listed_volumes_by_key) do if not current_volumes_by_key[key] then changes.removed_keys[#changes.removed_keys + 1] = key end end
		listed_volumes_by_key, is_listed = current_volumes_by_key, true
		if not was_listed then return end
		if #changes.changed_rows > 0 or #changes.removed_keys > 0 then for _, listener in ipairs({ unpack(change_listeners) }) do listener.on_event(changes) end end
		for _, new_volume in ipairs(new_volumes) do for _, new_volume_callback in ipairs({ unpack(new_volume_callbacks) }) do new_volume_callback(new_volume.row.key, new_volume.row.name) end end
	end

	local function read_disks(callback)
		--: is(callback, Function({ Optional(String) }, {}))
		--: returns(results.Operation)
		return disk_source.list_disks(function(disks_result)
			if disks_result.discriminator ~= "done" then return callback(results.error_message_from_result(disks_result)) end
			read_listed_volumes(disks_result.value, function(current_volumes)
				replace_listed_volumes(current_volumes)
				callback(nil)
			end)
		end)
	end

	local is_reading, needs_another_read = false, false
	refresh = function()
		if not stop_checking then return end
		if is_reading then
			needs_another_read = true
			return
		end
		is_reading, needs_another_read = true, false
		read_disks(function()
			is_reading = false
			if needs_another_read then refresh() end
		end)
	end
	local is_timer_running = false
	local function refresh_repeatedly()
		--: returns()
		if not stop_checking or #change_listeners == 0 then
			is_timer_running = false
			return
		end
		refresh()
		event_loop.schedule(refresh_repeatedly, event_loop.now_ms() + dependencies.drive_check_interval_ms)
	end
	local function start_checking_if_needed()
		--: returns()
		if stop_checking then return end
		local subscribe_to_disks, cancel_subscription = disk_source.subscribe_to_disks, function() end
		stop_checking = function()
			cancel_subscription()
			event_loop.schedule(refresh_repeatedly, nil)
			is_timer_running = false
		end
		if subscribe_to_disks then
			cancel_subscription = subscribe_to_disks({ on_started = function() end, on_interrupted = function() end, on_event = function(changed_disks)
				--: is(changed_disks, List(disks.Disk))
				read_listed_volumes(changed_disks, replace_listed_volumes)
			end }).cancel
		end
	end
	local function stop_checking_if_unused()
		--: returns()
		local stop_checking_now = stop_checking
		if #change_listeners > 0 or #new_volume_callbacks > 0 or not stop_checking_now then return end
		stop_checking = nil
		stop_checking_now()
	end

	local listing = { list = function(callback)
		--: is(callback, results.ResultCallback(results.ListPage(drive_rows.Row)))
		local is_finished = false
		local read_operation = read_disks(function(error_message)
			if is_finished then return end
			is_finished = true
			if error_message then return callback(results.failed("Can't list drives: " .. error_message:gsub("%.+$", "") .. ".")) end
			local listed_rows = {} --: is(listed_rows, List(drive_rows.Row))
			for _, listed_volume in pairs(listed_volumes_by_key) do listed_rows[#listed_rows + 1] = listed_volume.row end
			table.sort(listed_rows, function(row, other_row) return row.key < other_row.key end)
			callback(results.success_with_list_page(listed_rows, nil, {}))
		end)
		return { cancel = function()
			if is_finished then return end
			is_finished = true
			read_operation.cancel()
			callback({ discriminator = "stopped" })
		end }
	end, find_row_by_key = function(key, callback)
		--: is(key, String)
		--: is(callback, results.ResultCallback(Optional(drive_rows.Row)))
		local is_finished = false
		-- Lists the disks again, because every operation changes what can be done with a volume.
		local read_operation = read_disks(function()
			if is_finished then return end
			is_finished = true
			local listed_volume = listed_volumes_by_key[key]
			callback(results.success(listed_volume and listed_volume.row or nil))
		end)
		return { cancel = function()
			if is_finished then return end
			is_finished = true
			read_operation.cancel()
			callback({ discriminator = "stopped" })
		end }
	end, subscribe_to_changes = function(listener)
		--: is(listener, results.EventListener(drive_rows.ListChanges))
		change_listeners[#change_listeners + 1] = listener
		listener.on_started({ can_have_missed_events = false })
		start_checking_if_needed()
		if not is_timer_running then
			is_timer_running = true
			event_loop.schedule(refresh_repeatedly, event_loop.now_ms() + dependencies.drive_check_interval_ms)
		end
		return { cancel = function()
			for index, change_listener in ipairs(change_listeners) do
				if change_listener == listener then
					table.remove(change_listeners, index)
					break
				end
			end
			stop_checking_if_unused()
		end }
	end }
	--: is(listing, drive_rows.Listing)

	local attach_image_read_only = disk_source.attach_image_read_only
	local function mount_image_read_only(path, callback)
		--: is(path, String); is(callback, results.ResultCallback(String))
		--: returns(results.Operation)
		local file_name, steps = path:match("[^/]*$") or path, results.create_operation_sequence()
		if not attach_image_read_only then return results.deliver_later(event_loop, callback, results.failed("Can't mount “" .. file_name .. "”: not supported on this computer.")) end
		local function report_error(error_result)
			--: is(error_result, results.ErrorResult)
			--: returns()
			if error_result.discriminator == "failed" or error_result.discriminator == "not now" then return callback(results.failed("Can't mount “" .. file_name .. "”: " .. readable_error_message(error_result) .. ".")) end
			callback(error_result)
		end
		steps.set_current_operation(attach_image_read_only(path, function(attach_result)
			if attach_result.discriminator ~= "done" then return report_error(attach_result) end
			-- The disk is there immediately, but its volumes are only known when the system has read it.
			local attempt_count = 0
			local function find_and_mount_volume()
				--: returns()
				attempt_count = attempt_count + 1
				steps.set_current_operation(disk_source.list_disks(function(disks_result)
					if disks_result.discriminator ~= "done" then return report_error(disks_result) end
					local disk = nil --: is(disk, Optional(disks.Disk))
					for _, listed_disk in ipairs(disks_result.value) do if listed_disk.id == attach_result.value then disk = listed_disk end end
					local volume = nil --: is(volume, Optional(disks.Volume))
					for _, disk_volume in ipairs(disk and disk.volumes or {}) do if not volume and (disk_volume.mount_point or disk_volume.mount) then volume = disk_volume end end
					if disk and volume then
						local mount_point = volume.mount_point
						if mount_point then return callback(results.success(mount_point)) end
						return steps.set_current_operation(mount_volume(volume, file_name, nil, callback))
					end
					if attempt_count < 10 then
						local retry = function() find_and_mount_volume() end
						steps.set_current_operation({ cancel = function() event_loop.schedule(retry, nil) end })
						return event_loop.schedule(retry, event_loop.now_ms() + 200)
					end
					local eject = disk and disk.eject
					local function report_no_file_system()
						--: returns()
						callback(results.failed("Can't mount “" .. file_name .. "”: no file system found."))
					end
					if eject then return steps.set_current_operation(eject(function() report_no_file_system() end)) end
					report_no_file_system()
				end))
			end
			find_and_mount_volume()
		end))
		return steps.operation
	end

	local drive_list_service = { listing = listing, mount_image_read_only = attach_image_read_only and mount_image_read_only or nil, subscribe_to_new_volumes = function(callback)
		--: is(callback, Function({ String, String }, {}))
		new_volume_callbacks[#new_volume_callbacks + 1] = callback
		-- Waits for a first listing, so that existing volumes aren't reported as new.
		read_disks(function(error_message)
			local is_subscribed = false
			for _, new_volume_callback in ipairs(new_volume_callbacks) do is_subscribed = is_subscribed or new_volume_callback == callback end
			if not error_message and is_subscribed then start_checking_if_needed() end
		end)
		return function()
			for index, new_volume_callback in ipairs(new_volume_callbacks) do
				if new_volume_callback == callback then
					table.remove(new_volume_callbacks, index)
					break
				end
			end
			stop_checking_if_unused()
		end
	end }
	--: is(drive_list_service, DriveListService)
	return drive_list_service
end

return M
