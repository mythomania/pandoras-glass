-- What disks and folders of this computer are, for what may stay behind of them somewhere else.
--
--   mounts(files) -> { may_keep }; files: files.on_disk's Files
--     may_keep(path, root) -> whether something of the file at path may be kept in the directory root, which needn't be there yet
local on_disk = require("files.on_disk")

--: Mount = { path = String, source = String }

return function(files)
	--: is(files, on_disk.Files)
	-- proc_pid_mountinfo(5): what would break the line is written in octal.
	local function plain(text)
		--: is(text, String)
		return (text:gsub("\\(%d%d%d)", function(digits) return string.char((tonumber(digits, 8) or 0) % 256) end))
	end
	local function mount_of(path)
		--: is(path, String)
		local best = nil --: is(best, Optional(Mount))
		for each in (files.read_file("/proc/self/mountinfo") or ""):gmatch("[^\n]+") do
			local at, source = each:match("^%d+ %d+ %S+ %S+ (%S+) .- %- %S+ (%S+)")
			local place = at and plain(at)
			-- The last one at a place is what is seen there.
			if place and source and (place == "/" or path == place or path:sub(1, #place + 1) == place .. "/") and (not best or #place >= #best.path) then best = { path = place, source = plain(source) } end
		end
		return best
	end
	--: is_function(mount_of, { String }, { Optional(Mount) })
	-- Whether a disk stays where it is, and isn't one that is only readable for now.
	local function is_fixed(device)
		--: is(device, String)
		local own = files.realpath("/sys/class/block/" .. device)
		if not own or (files.read_file(own .. "/dm/uuid") or ""):sub(1, 6) == "CRYPT-" then return false end
		-- LVM and the like: as what is below it.
		local below = files.list(own .. "/slaves") or {}
		for _, one in ipairs(below) do if not is_fixed(one.name) then return false end end
		if #below > 0 then return true end
		-- A partition's own disk is the folder around it. What is virtual here is a file that is mounted.
		local disk = files.kind(own .. "/partition") and own:match("^(.*)/") or own
		return files.read_file(disk .. "/removable") == "0\n" and not own:find("/usb%d") and not own:find("/devices/virtual/", 1, true) and files.read_file(disk .. "/device/type") ~= "SD\n"
	end
	--: is_function(is_fixed, { String }, { Boolean })
	-- Nothing is left behind of what is only open or plugged in for now: an encrypted folder or disk, an archive, a stick, another computer's; nor of what is in memory. If the looks are kept in
	-- the same place, it's as well protected as they are.
	local function may_keep_from(own, there)
		--: is(own, Mount)
		--: is(there, Mount)
		if own.path == there.path then return true end
		if own.source:sub(1, 5) ~= "/dev/" then return false end
		return own.source == there.source or is_fixed((files.realpath(own.source) or own.source):match("[^/]*$") or "")
	end
	--: is_function(may_keep_from, { Mount, Mount }, { Boolean })
	local function may_keep(path, root)
		--: is(path, String)
		--: is(root, String)
		local real, place = files.realpath(path), root
		while place ~= "" and not files.kind(place) do place = place:match("^(.*)/") or "" end
		local own, there = real and mount_of(real), mount_of(files.realpath(place == "" and "/" or place) or "/")
		return own ~= nil and there ~= nil and may_keep_from(own, there)
	end
	return { may_keep = may_keep }
end
