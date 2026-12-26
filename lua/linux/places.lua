-- What a file or a folder is on, as far as whoever keeps something that is known about it somewhere else has to know: an index (finding.indexed), small looks of pictures (linux.thumbnails).
--
--   places({ c, memory }) -> place_of(path, directory, staying) -> a finding.indexed Place: what is so of `path` that isn't of `directory`, where it would be kept. So a whole disk that is encrypted or can be
--     taken away, with both on it, is like one that isn't. What the kernel doesn't say, as of a server's folder or one that a program makes, isn't known. staying (optional): files.staying: a disk that
--     stays isn't removable
local indexed = require("finding.indexed")
local libc = require("c.libc")
local linux_files = require("linux.files")
local memories = require("bind.memory")
local staying = require("files.staying")

--: Options = { c = libc.Library, memory = memories.Memory }
--: Mount = { path = String, source = String }
--: PlaceOf = Function({ String, String, Optional(staying.Staying) }, { indexed.Place })

local BY_UUID = "/dev/disk/by-uuid"

return function(options)
	--: is(options, Options)
	local files = linux_files(options.c, options.memory)

	-- proc_pid_mountinfo(5) and fstab(5): what would break the line is written in octal.
	local function plain(text)
		--: is(text, String)
		return (text:gsub("\\(%d%d%d)", function(digits) return string.char((tonumber(digits, 8) or 0) % 256) end))
	end
	-- The last line whose place has it is what is seen there.
	local function mount_of(path)
		--: is(path, String)
		local whole, found = files.realpath(path), nil
		--: is(found, Optional(Mount))
		if not whole then return nil end
		for line in (files.read_file("/proc/self/mountinfo") or ""):gmatch("[^\n]+") do
			local written, source = line:match("^%d+ %d+ %S+ %S+ (%S+) .-%- %S+ (%S+)")
			local at = plain(written or "")
			if written and source and (not found or #at >= #found.path) and (at == "/" or whole == at or whole:sub(1, #at + 1) == at .. "/") then found = { path = at, source = plain(source) } end
		end
		return found
	end
	--: is_function(mount_of, { String }, { Optional(Mount) })
	-- nil if it's on none.
	local function device_of(mount)
		--: is(mount, Mount)
		local own = mount.source:sub(1, 5) == "/dev/" and files.realpath(mount.source) or nil
		return own and own:match("[^/]+$") or nil
	end
	--: is_function(device_of, { Mount }, { Optional(String) })

	local function said(path)
		--: is(path, String)
		return ((files.read_file(path) or ""):gsub("%s+$", ""))
	end
	-- Also what it's made of: a partition of a disk, or what is below an encryption or several disks as one.
	local function look(name, place)
		--: is(name, String); is(place, indexed.Place)
		local at = "/sys/class/block/" .. name
		local whole, below = files.realpath(at) or "", files.list(at .. "/slaves") or {}
		if said(at .. "/dm/uuid"):sub(1, 6) == "CRYPT-" then place.is_encrypted = true end
		-- A USB disk says that nothing in it can be taken out, which is true of it. What is virtual and made of no other is a file that is mounted, or memory.
		if said(at .. "/removable") == "1" or whole:find("/usb%d") or said(at .. "/device/type") == "SD" or whole:find("/devices/virtual/", 1, true) and #below == 0 then place.is_removable = true end
		for _, one in ipairs(below) do look(one.name, place) end
		if said(at .. "/partition") ~= "" then
			local disk = whole:match("([^/]+)/[^/]+$")
			if disk then look(disk, place) end
		end
	end
	--: is_function(look, { String, indexed.Place }, {})

	-- The file system's own identifier, which is the same wherever it's plugged in.
	local function disk_of(device)
		--: is(device, String)
		for _, one in ipairs(files.list(BY_UUID) or {}) do
			if (files.read_link(BY_UUID .. "/" .. one.name) or ""):match("[^/]+$") == device then return one.name end
		end
		return nil
	end
	--: is_function(disk_of, { String }, { Optional(String) })
	-- Whether the system mounts something there at each start.
	local function is_always_mounted(path)
		--: is(path, String)
		for line in (files.read_file("/etc/fstab") or ""):gmatch("[^\n]+") do
			local at, how = line:match("^%s*[^#%s]%S*%s+(%S+)%s+%S+%s+(%S+)")
			if at and how and plain(at) == path then
				for one in how:gmatch("[^,]+") do if one == "noauto" or one == "user" or one == "users" or one == "x-systemd.automount" then return false end end
				return true
			end
		end
		return false
	end

	local function place_of(path, directory, stays)
		--: is(path, String); is(directory, String); is(stays, Optional(staying.Staying))
		local mount, there = mount_of(path), mount_of(directory)
		local place = { is_encrypted = nil, is_removable = nil, needs_password = false, disk = nil } --: is(place, indexed.Place)
		if not mount or not there then return place end
		local own = device_of(mount)
		if mount.path == there.path or own and own == device_of(there) then
			place.is_encrypted, place.is_removable = false, false
		elseif own then
			place.is_encrypted, place.is_removable = false, false
			look(own, place)
		end
		-- Folders that the file system encrypts by themselves, which can be closed while the rest is open. With `directory` in one as well, it's as in one that has all of the home folder.
		if place.is_encrypted == false then
			local is_encrypted = files.is_encrypted(path)
			if is_encrypted == nil then place.is_encrypted = nil elseif is_encrypted and not files.is_encrypted(directory) then place.is_encrypted = true end
		end
		local disk = own and disk_of(own)
		place.disk = disk
		if place.is_removable and (is_always_mounted(mount.path) or disk and stays and stays.has(disk)) then place.is_removable = false end
		return place
	end
	--: is(place_of, PlaceOf)
	return place_of
end
