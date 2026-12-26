-- What a folder is on, as far as finding.indexed has to know before it files what is in it somewhere else.
--
--   places({ c, memory }) -> place_of(path, directory) -> a finding.indexed Place: what is so of `path` that isn't of `directory`, where the index is. So a whole disk that is encrypted, with both on it, is
--     like one that isn't. What the kernel doesn't say, as of a server's folder or one that a program makes, isn't known. That single folders are encrypted (fscrypt) isn't seen
local indexed = require("finding.indexed")
local libc = require("c.libc")
local linux_files = require("linux.files")
local memories = require("bind.memory")

--: Options = { c = libc.Library, memory = memories.Memory }

return function(options)
	--: is(options, Options)
	local files = linux_files(options.c, options.memory)

	-- The device that has it, or nil if it's on none. proc_pid_mountinfo(5): the last line whose place has it is what is seen there.
	local function device_of(path)
		--: is(path, String)
		local whole, found, length = files.realpath(path), nil, -1
		--: is(found, Optional(String))
		if not whole then return nil end
		for line in (files.read_file("/proc/self/mountinfo") or ""):gmatch("[^\n]+") do
			local written, source = tostring(line):match("^%d+ %d+ %S+ %S+ (%S+) .-%- %S+ (%S+)")
			local at = (written or ""):gsub("\\(%d%d%d)", function(digits) return string.char((tonumber(digits, 8) or 0) % 256) end)
			if written and source and #at >= length and (at == "/" or whole == at or whole:sub(1, #at + 1) == at .. "/") then found, length = source, #at end
		end
		local own = found and found:sub(1, 5) == "/dev/" and files.realpath(found) or nil
		return own and own:match("[^/]+$") or nil
	end
	--: is_function(device_of, { String }, { Optional(String) })

	local function said(path) return ((files.read_file(path) or ""):gsub("%s+$", "")) end
	-- Also what it's made of: a partition of a disk, or what is below an encryption or several disks as one.
	local function look(name, place)
		--: is(name, String); is(place, indexed.Place)
		local at = "/sys/class/block/" .. name
		if said(at .. "/dm/uuid"):sub(1, 6) == "CRYPT-" then place.is_encrypted = true end
		if said(at .. "/removable") == "1" then place.is_removable = true end
		for _, below in ipairs(files.list(at .. "/slaves") or {}) do look(below.name, place) end
		if said(at .. "/partition") ~= "" then
			local whole = (files.realpath(at) or ""):match("([^/]+)/[^/]+$")
			if whole then look(whole, place) end
		end
	end
	--: is_function(look, { String, indexed.Place }, {})

	return function(path, directory)
		--: is(path, String); is(directory, String)
		local own, beside = device_of(path), device_of(directory)
		local place = { is_encrypted = nil, is_removable = nil, needs_password = false } --: is(place, indexed.Place)
		if own then
			place.is_encrypted, place.is_removable = false, false
			if own ~= beside then look(own, place) end
		end
		return place
	end
end
