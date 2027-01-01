-- What the kernel shows of this computer in /proc and /sys: processes, devices, sensors, disks. Only reads. Reading some sensors takes a few
-- milliseconds, and the program waits for that.
local libc = require("c.libc")
local linux_files = require("linux.files")
local memories = require("bind.memory")
local sysfs_documentation = require("kernel.sysfs_documentation")

-- documentation_facts: The content of data/kernel/facts.tsv. With "", no attribute has a unit.
--: KernelInfoDependencies = { c = libc.Library, memory = memories.Memory, documentation_facts = String }
-- text: The content without the end of the line. value: In the unit, or as it is in the file if the documentation doesn't name a unit, which is
--   then ""; nil if it isn't a number. can_write: Whether the attribute is meant to be written.
--: SysfsAttribute = { text = String, value = Optional(Number), unit = String, can_write = Boolean }
-- Temperature, fan speed, voltage, current or power. path: Of the attribute.
--: Sensor = { chip_name = String, sensor_label = String, path = String, value = Number, unit = String }
-- block_partitions: Those have no partitions themselves, and model_name is "".
--: BlockDevice = { device_name = String, size_bytes = Number, is_removable = Boolean, is_read_only = Boolean, model_name = String, block_partitions = List(BlockDevice) }
--: Mount = { mount_point = String, file_system_type = String, mount_source = String, is_read_only = Boolean }
-- arguments: Includes the program. Empty for kernel threads. fields: The numbers in /proc/PID/stat by their names in proc_pid_stat(5).
--   state: Its letter there.
--: Process = { command = String, arguments = List(String), fields = Map(String, Number), state = String }
-- available_bytes: What programs of this user can still write. free_bytes of statvfs(3) can be more.
--: FileSystemSpace = { total_bytes = Number, available_bytes = Number }
-- device_class: The name of a folder in /sys/class, such as "net", "power_supply" or "hwmon".
-- read_attribute(path), read_attributes(path): path: Begins with /sys/class/CLASS/DEVICE, because the documentation uses these paths.
--   read_attributes: Returns the readable attributes of a device by their names.
-- read_file_system_space(path): Waits for the server if the file system is on another computer.
-- read_process(process_id): Returns nil and an error message if there is no such process.
--: KernelInfo = {
--:   list_device_classes = Function({}, { List(String) }),
--:   list_devices = Function({ String }, { List(String) }),
--:   read_attribute = Function({ String }, { Optional(SysfsAttribute), Optional(String) }),
--:   read_attributes = Function({ String }, { Map(String, SysfsAttribute) }),
--:   list_sensors = Function({}, { List(Sensor) }),
--:   list_block_devices = Function({}, { List(BlockDevice) }),
--:   list_mounts = Function({}, { List(Mount) }),
--:   read_file_system_space = Function({ String }, { Optional(FileSystemSpace), Optional(String) }),
--:   list_process_ids = Function({}, { List(Number) }),
--:   read_process = Function({ Number }, { Optional(Process), Optional(String) }),
--: }

-- The unit of sizes in /sys/block, whatever the sector size of the disk is (linux/blk_types.h).
local SECTOR_BYTES = 512

local M = {}

-- Paths in /proc/PID/mountinfo and /etc/fstab contain spaces and some other characters as octal escapes (proc_pid_mountinfo(5), fstab(5)).
function M.decode_octal_escapes(text)
	--: is(text, String)
	--: returns(String)
	return (text:gsub("\\(%d%d%d)", function(digits) return string.char((tonumber(digits, 8) or 0) % 256) end))
end

-- mountinfo: The content of /proc/PID/mountinfo. If several file systems are mounted on the same folder, the last one is visible.
function M.parse_mountinfo(mountinfo)
	--: is(mountinfo, String)
	--: returns(List(Mount))
	local mounts = {}
	--: is(mounts, List(Mount))
	for line in mountinfo:gmatch("[^\n]+") do
		local mount_point, mount_options, file_system_type, mount_source = line:match("^%d+ %d+ %S+ %S+ (%S+) (%S+) .-%- (%S+) (%S+)")
		if mount_point and mount_options and file_system_type and mount_source then
			mounts[#mounts + 1] = { mount_point = M.decode_octal_escapes(mount_point), file_system_type = file_system_type, mount_source = M.decode_octal_escapes(mount_source), is_read_only = ("," .. mount_options .. ","):find(",ro,", 1, true) ~= nil }
		end
	end
	return mounts
end

function M.create_kernel_info(dependencies)
	--: is(dependencies, KernelInfoDependencies)
	--: returns(KernelInfo)
	local c = dependencies.c
	local files = linux_files(c, dependencies.memory)
	local documentation = sysfs_documentation(dependencies.documentation_facts)

	local function read_line(path)
		--: is(path, String)
		--: returns(Optional(String), Optional(String))
		local text, error_message = files.read_file(path)
		if not text then return nil, error_message end
		return (text:gsub("%s+$", ""))
	end

	local function list_names(path)
		--: is(path, String)
		--: returns(List(String))
		local names = {}
		--: is(names, List(String))
		for _, entry in ipairs(files.list_directory(path) or {}) do names[#names + 1] = entry.name end
		table.sort(names)
		return names
	end

	local function list_device_classes()
		--: returns(List(String))
		return list_names("/sys/class")
	end

	local function list_devices(device_class)
		--: is(device_class, String)
		--: returns(List(String))
		return list_names("/sys/class/" .. device_class)
	end

	local function read_attribute(path)
		--: is(path, String)
		--: returns(Optional(SysfsAttribute), Optional(String))
		local text, error_message = read_line(path)
		if not text then return nil, error_message end
		local fact = documentation.of(path)
		local number = text:find("^%-?%d+$") and tonumber(text) or nil
		return { text = text, value = number and number * (fact and fact.factor or 1), unit = fact and fact.unit or "", can_write = fact ~= nil and fact.can_write }
	end

	local function read_attributes(path)
		--: is(path, String)
		--: returns(Map(String, SysfsAttribute))
		local attributes = {}
		--: is(attributes, Map(String, SysfsAttribute))
		for _, entry in ipairs(files.list_directory(path) or {}) do
			if files.find_file_type(path .. "/" .. entry.name) == "file" then attributes[entry.name] = (read_attribute(path .. "/" .. entry.name)) end
		end
		return attributes
	end

	-- Documentation/hwmon/sysfs-interface.rst
	local function list_sensors()
		--: returns(List(Sensor))
		local sensors = {}
		--: is(sensors, List(Sensor))
		for _, device_name in ipairs(list_devices("hwmon")) do
			local device_path = "/sys/class/hwmon/" .. device_name
			local chip_name = read_line(device_path .. "/name") ?? device_name
			for _, attribute_name in ipairs(list_names(device_path)) do
				local sensor_name = attribute_name:match("^(%l+%d+)_input$") or attribute_name:match("^(power%d+)_average$")
				local attribute = sensor_name and read_attribute(device_path .. "/" .. attribute_name)
				local value = attribute and attribute.value
				if sensor_name and attribute and value then
					sensors[#sensors + 1] = { chip_name = chip_name, sensor_label = read_line(device_path .. "/" .. sensor_name .. "_label") ?? sensor_name, path = device_path .. "/" .. attribute_name, value = value, unit = attribute.unit }
				end
			end
		end
		return sensors
	end

	local function read_block_device(path, device_name)
		--: is(path, String); is(device_name, String)
		--: returns(BlockDevice)
		return { device_name = device_name, size_bytes = (tonumber(read_line(path .. "/size") ?? "") or 0) * SECTOR_BYTES, is_removable = read_line(path .. "/removable") == "1", is_read_only = read_line(path .. "/ro") == "1",
			model_name = read_line(path .. "/device/model") ?? "", block_partitions = {} }
	end

	local function list_block_devices()
		--: returns(List(BlockDevice))
		local block_devices = {}
		--: is(block_devices, List(BlockDevice))
		for _, device_name in ipairs(list_names("/sys/block")) do
			local path = "/sys/block/" .. device_name
			local block_device = read_block_device(path, device_name)
			for _, name in ipairs(list_names(path)) do
				if read_line(path .. "/" .. name .. "/partition") then block_device.block_partitions[#block_device.block_partitions + 1] = read_block_device(path .. "/" .. name, name) end
			end
			block_devices[#block_devices + 1] = block_device
		end
		return block_devices
	end

	local function list_mounts()
		--: returns(List(Mount))
		return M.parse_mountinfo(files.read_file("/proc/self/mountinfo") or "")
	end

	local function read_file_system_space(path)
		--: is(path, String)
		--: returns(Optional(FileSystemSpace), Optional(String))
		if path:find("\0", 1, true) then return nil, "no file has a zero in its name" end
		local file_system_stat = c.new.statvfs(1)
		local has_succeeded, errno = c.statvfs(path, file_system_stat)
		if not has_succeeded then return nil, path .. ": " .. (errno and c.strerror(errno) or "") end
		local block_bytes = file_system_stat:get_f_frsize(0)
		return { total_bytes = file_system_stat:get_f_blocks(0) * block_bytes, available_bytes = file_system_stat:get_f_bavail(0) * block_bytes }
	end

	local function list_process_ids()
		--: returns(List(Number))
		local process_ids = {}
		--: is(process_ids, List(Number))
		for _, name in ipairs(list_names("/proc")) do
			if name:find("^%d+$") then process_ids[#process_ids + 1] = tonumber(name) end
		end
		return process_ids
	end

	local function read_process(process_id)
		--: is(process_id, Number)
		--: returns(Optional(Process), Optional(String))
		local process_path = ("/proc/%d/"):format(process_id)
		local text, error_message = files.read_file(process_path .. "stat")
		if not text then return nil, error_message end
		-- The command can contain any characters, including parentheses and spaces.
		local command, remaining_text = text:match("^%d+ %((.*)%) (.-)%s*$")
		local fields, state, field_number = { pid = process_id }, "", 3
		--: is(fields, Map(String, Number))
		for field_text in (remaining_text or ""):gmatch("%S+") do
			local field_name, number = documentation.stat[field_number], tonumber(field_text)
			if field_name and number then fields[field_name] = number elseif field_name == "state" then state = field_text end
			field_number = field_number + 1
		end
		local arguments = {}
		--: is(arguments, List(String))
		for argument in (files.read_file(process_path .. "cmdline") or ""):gmatch("([^%z]*)%z") do arguments[#arguments + 1] = argument end
		return { command = command or "", arguments = arguments, fields = fields, state = state }
	end

	return {
		list_device_classes = list_device_classes,
		list_devices = list_devices,
		read_attribute = read_attribute,
		read_attributes = read_attributes,
		list_sensors = list_sensors,
		list_block_devices = list_block_devices,
		list_mounts = list_mounts,
		read_file_system_space = read_file_system_space,
		list_process_ids = list_process_ids,
		read_process = read_process,
	}
end

return M
