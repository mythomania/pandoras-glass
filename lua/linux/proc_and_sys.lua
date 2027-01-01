-- What the kernel shows of this computer in /proc and /sys: processes, devices of every kind, sensors, disks. Only reads. A driver answers when it likes, mostly at
-- once, but some sensors take a few milliseconds, and the program waits for that.
--
--   machine(opts) -> the functions below; opts: { c, memory, facts }: facts: the text of data/kernel/facts.tsv
--   kinds() -> the names of the kinds of devices, as "net", "power_supply", "hwmon"
--   devices(kind) -> their names, and below /sys
--   look(path) -> all that a directory of /sys says about itself: Readings by the file's name. path: "/sys/class/KIND/NAME", by which the documentation goes
--   reading(path) -> one of them, or nil and why
--   sensors() -> a list of { chip, name, path, value, unit }: temperatures, fans, voltages, currents, power
--   disks() -> a list of { name, size (bytes), is_removable, is_read_only, model, parts }; parts: the same for its partitions
--   mounts() -> a list of { path, type, source, is_read_only }
--   room(path) -> { size, free, available } in bytes of the file system that it's in. For one that other computers have, this waits until they answer
--   processes() -> their numbers
--   process(pid) -> { command, arguments, fields }, or nil and why; fields: as proc_pid_stat(5) names them; arguments: empty for the kernel's own
local libc = require("c.libc")
local linux_files = require("linux.files")
local make_facts = require("kernel.sysfs_documentation")
local memories = require("bind.memory")

--: Reading = { text = String, value = Optional(Number), unit = String, can_write = Boolean }
--   text: as the kernel has it, without the line's end. value: in that unit, if it's a number and the documentation says what it is, else as it is
--: Sensor = { chip = String, name = String, path = String, value = Number, unit = String }
--: Disk = { name = String, size = Number, is_removable = Boolean, is_read_only = Boolean, model = String, parts = List(Disk) }
--: Mount = { path = String, type = String, source = String, is_read_only = Boolean }
--: Process = { command = String, arguments = List(String), fields = Map(String, Number), state = String }
--: Options = { c = libc.Library, memory = memories.Memory, facts = String }

-- linux/blk_types.h: sizes in /sys/block are in these, whatever the disk's own are.
local SECTOR = 512

return function(opts)
	--: is(opts, Options)
	local c = opts.c
	local files = linux_files(c, opts.memory)
	local facts = make_facts(opts.facts)
	local M = {}

	local function line(path)
		--: is(path, String)
		--: returns(Optional(String), Optional(String))
		local text, why = files.read_file(path)
		if not text then return nil, why end
		return (text:gsub("%s+$", ""))
	end

	local function names(path)
		--: is(path, String)
		--: returns(List(String))
		local list = files.list_directory(path)
		local out = {}
		--: is(out, List(String))
		for _, entry in ipairs(list or {}) do out[#out + 1] = entry.name end
		table.sort(out)
		return out
	end

	function M.kinds() return names("/sys/class") end
	function M.devices(kind)
		--: is(kind, String)
		--: returns(List(String))
		return names("/sys/class/" .. kind)
	end

	function M.reading(path)
		--: is(path, String)
		--: returns(Optional(Reading), Optional(String))
		local text, why = line(path)
		if not text then return nil, why end
		local fact = facts.of(path)
		local number = text:find("^%-?%d+$") and tonumber(text) or nil
		return { text = text, value = number and number * (fact and fact.factor or 1), unit = fact and fact.unit or "", can_write = fact ~= nil and fact.can_write }
	end

	function M.look(path)
		--: is(path, String)
		--: returns(Map(String, Reading))
		local out = {}
		--: is(out, Map(String, Reading))
		for _, entry in ipairs(files.list_directory(path) or {}) do
			-- "uevent" and links lead elsewhere; what isn't readable says so by itself.
			if files.find_file_type(path .. "/" .. entry.name) == "file" then
				local own = M.reading(path .. "/" .. entry.name)
				if own then out[entry.name] = own end
			end
		end
		return out
	end

	function M.sensors()
		local out = {}
		--: is(out, List(Sensor))
		for _, device in ipairs(M.devices("hwmon")) do
			local place = "/sys/class/hwmon/" .. device
			local chip = line(place .. "/name") ?? device
			for _, name in ipairs(names(place)) do
				local which = name:match("^(%l+%d+)_input$") or name:match("^(power%d+)_average$")
				local own = which and M.reading(place .. "/" .. name)
				local value = own and own.value
				if which and own and value then
					out[#out + 1] = { chip = chip, name = line(place .. "/" .. which .. "_label") ?? which, path = place .. "/" .. name, value = value, unit = own.unit }
				end
			end
		end
		return out
	end

	local function disk(path, name)
		--: is(path, String); is(name, String)
		--: returns(Disk)
		return { name = name, size = (tonumber(line(path .. "/size") ?? "") or 0) * SECTOR, is_removable = line(path .. "/removable") == "1", is_read_only = line(path .. "/ro") == "1",
			model = line(path .. "/device/model") ?? "", parts = {} }
	end

	function M.disks()
		local out = {}
		--: is(out, List(Disk))
		for _, name in ipairs(names("/sys/block")) do
			local path = "/sys/block/" .. name
			local own = disk(path, name)
			for _, part in ipairs(names(path)) do
				if line(path .. "/" .. part .. "/partition") then own.parts[#own.parts + 1] = disk(path .. "/" .. part, part) end
			end
			out[#out + 1] = own
		end
		return out
	end

	-- proc_pid_mountinfo(5): what would break the line is written in octal.
	local function whole(text)
		--: is(text, String)
		--: returns(String)
		return (text:gsub("\\(%d%d%d)", function(digits) return string.char((tonumber(digits, 8) or 0) % 256) end))
	end
	function M.mounts()
		local out = {}
		--: is(out, List(Mount))
		for one in (files.read_file("/proc/self/mountinfo") or ""):gmatch("[^\n]+") do
			local path, how, type_, source = one:match("^%d+ %d+ %S+ %S+ (%S+) (%S+) .-%- (%S+) (%S+)")
			if path and how and type_ and source then
				out[#out + 1] = { path = whole(path), type = type_, source = whole(source), is_read_only = ("," .. how .. ","):find(",ro,", 1, true) ~= nil }
			end
		end
		return out
	end

	function M.room(path)
		--: is(path, String)
		if path:find("\0", 1, true) then return nil, "no file has a zero in its name" end
		local own = c.new.statvfs(1)
		local ok, reason = c.statvfs(path, own)
		if not ok then return nil, path .. ": " .. (reason and c.strerror(reason) or "") end
		local unit = own:get_f_frsize(0)
		return { size = own:get_f_blocks(0) * unit, free = own:get_f_bfree(0) * unit, available = own:get_f_bavail(0) * unit }
	end

	function M.processes()
		local out = {}
		--: is(out, List(Number))
		for _, name in ipairs(names("/proc")) do
			if name:find("^%d+$") then out[#out + 1] = tonumber(name) end
		end
		return out
	end

	function M.process(pid)
		--: is(pid, Number)
		--: returns(Optional(Process), Optional(String))
		local place = ("/proc/%d/"):format(pid)
		local text, why = files.read_file(place .. "stat")
		if not text then return nil, why end
		-- The name can have anything in it, also brackets and spaces.
		local command, rest = text:match("^%d+ %((.*)%) (.-)%s*$")
		local fields, state, place_ = { pid = pid }, "", 3
		--: is(fields, Map(String, Number))
		for one in (rest or ""):gmatch("%S+") do
			local name, number = facts.stat[place_], tonumber(one)
			if name and number then fields[name] = number elseif name == "state" then state = one end
			place_ = place_ + 1
		end
		local arguments = {}
		--: is(arguments, List(String))
		for one in (files.read_file(place .. "cmdline") or ""):gmatch("([^%z]*)%z") do arguments[#arguments + 1] = one end
		return { command = command or "", arguments = arguments, fields = fields, state = state }
	end

	return M
end
