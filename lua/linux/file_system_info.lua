-- Properties of the storage of a file or folder: whether it's encrypted or removable, for deciding where data about the files may be
-- stored, such as an index (search.indexed_source) or thumbnails (image.thumbnails).
local file_system = require("files.file_system")
local indexed_source = require("search.indexed_source")
local permanent_drives_type = require("files.permanent_drives")
local proc_and_sys = require("linux.proc_and_sys")

--: local Mount = proc_and_sys.Mount

local UUID_LINKS_PATH = "/dev/disk/by-uuid"

local M = {}

-- Returns get_storage_properties(path, index_folder, permanent_drives). It only reports what path has and index_folder, where the data
--   would be stored, doesn't have: if both are on the same encrypted or removable disk, they are only available together. Properties that
--   the kernel doesn't know are nil, for example of network file systems. Drives in permanent_drives don't count as removable.
function M.create_storage_properties_function(files)
	--: is(files, file_system.FileSystem)
	--: returns(indexed_source.GetStorageProperties)

	-- Returns nil if the path doesn't exist. If several file systems are mounted on the same folder, the last one is visible.
	local function find_mount(path)
		--: is(path, String)
		--: returns(Optional(Mount))
		local real_path, found_mount = files.realpath(path), nil
		--: is(found_mount, Optional(Mount))
		if not real_path then return nil end
		for _, mount in ipairs(proc_and_sys.parse_mountinfo(files.read_file("/proc/self/mountinfo") or "")) do
			local mount_point = mount.mount_point
			if (not found_mount or #mount_point >= #found_mount.mount_point) and (mount_point == "/" or real_path == mount_point or real_path:sub(1, #mount_point + 1) == mount_point .. "/") then found_mount = mount end
		end
		return found_mount
	end

	-- Returns nil if the file system isn't on a block device.
	local function find_device_name(mount)
		--: is(mount, Mount)
		--: returns(Optional(String))
		local device_path = mount.mount_source:sub(1, 5) == "/dev/" and files.realpath(mount.mount_source) or nil
		return device_path and device_path:match("[^/]+$") or nil
	end

	local function read_line(path)
		--: is(path, String)
		--: returns(String)
		return ((files.read_file(path) or ""):gsub("%s+$", ""))
	end

	-- Includes the devices that this one consists of: the disk of a partition, and what is below an encrypted device or a RAID.
	local function add_device_properties(device_name, storage_properties)
		--: is(device_name, String); is(storage_properties, indexed_source.StorageProperties)
		--: returns()
		local device_link = "/sys/class/block/" .. device_name
		local device_path, underlying_devices = files.realpath(device_link) or "", files.list_directory(device_link .. "/slaves") or {}
		if read_line(device_link .. "/dm/uuid"):sub(1, 6) == "CRYPT-" then storage_properties.is_encrypted = true end
		-- "removable" is 0 for USB disks, because it means that the medium can be taken out of the drive. Virtual devices that consist of
		-- no other device are mounted image files or memory.
		if read_line(device_link .. "/removable") == "1" or device_path:find("/usb%d") or read_line(device_link .. "/device/type") == "SD" or device_path:find("/devices/virtual/", 1, true) and #underlying_devices == 0 then storage_properties.is_removable = true end
		for _, underlying_device in ipairs(underlying_devices) do add_device_properties(underlying_device.name, storage_properties) end
		if read_line(device_link .. "/partition") ~= "" then
			local disk_name = device_path:match("([^/]+)/[^/]+$")
			if disk_name then add_device_properties(disk_name, storage_properties) end
		end
	end

	-- Returns the UUID of the file system, which stays the same wherever the disk is connected.
	local function find_file_system_uuid(device_name)
		--: is(device_name, String)
		--: returns(Optional(String))
		for _, uuid_link in ipairs(files.list_directory(UUID_LINKS_PATH) or {}) do
			if (files.read_link(UUID_LINKS_PATH .. "/" .. uuid_link.name) or ""):match("[^/]+$") == device_name then return uuid_link.name end
		end
		return nil
	end

	-- Returns whether the system mounts a file system there at each start.
	local function is_mounted_at_boot(mount_point)
		--: is(mount_point, String)
		--: returns(Boolean)
		for line in (files.read_file("/etc/fstab") or ""):gmatch("[^\n]+") do
			local escaped_mount_point, mount_options = line:match("^%s*[^#%s]%S*%s+(%S+)%s+%S+%s+(%S+)")
			if escaped_mount_point and mount_options and proc_and_sys.decode_octal_escapes(escaped_mount_point) == mount_point then
				for mount_option in mount_options:gmatch("[^,]+") do if mount_option == "noauto" or mount_option == "user" or mount_option == "users" or mount_option == "x-systemd.automount" then return false end end
				return true
			end
		end
		return false
	end

	local function get_storage_properties(path, index_folder, permanent_drives)
		--: is(path, String); is(index_folder, String); is(permanent_drives, Optional(permanent_drives_type.PermanentDrives))
		local mount, index_mount = find_mount(path), find_mount(index_folder)
		local storage_properties = { is_encrypted = nil, is_removable = nil, needs_password = false, disk_id = nil } --: is(storage_properties, indexed_source.StorageProperties)
		if not mount or not index_mount then return storage_properties end
		local device_name = find_device_name(mount)
		if mount.mount_point == index_mount.mount_point or device_name and device_name == find_device_name(index_mount) then
			storage_properties.is_encrypted, storage_properties.is_removable = false, false
		elseif device_name then
			storage_properties.is_encrypted, storage_properties.is_removable = false, false
			add_device_properties(device_name, storage_properties)
		end
		-- Folders that the file system itself encrypts can be locked while the rest is accessible. If index_folder is in one too, it's
		-- assumed to be the same, such as an encrypted home folder.
		if storage_properties.is_encrypted == false then
			local is_encrypted = files.is_encrypted_individually(path)
			if is_encrypted == nil then storage_properties.is_encrypted = nil elseif is_encrypted and not files.is_encrypted_individually(index_folder) then storage_properties.is_encrypted = true end
		end
		local file_system_uuid = device_name and find_file_system_uuid(device_name)
		storage_properties.disk_id = file_system_uuid
		if storage_properties.is_removable and (is_mounted_at_boot(mount.mount_point) or file_system_uuid and permanent_drives and permanent_drives.is_permanent(file_system_uuid)) then storage_properties.is_removable = false end
		return storage_properties
	end
	--: is(get_storage_properties, indexed_source.GetStorageProperties)
	return get_storage_properties
end

return M
