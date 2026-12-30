-- Takes the facts out of what the kernel's documentation says of the files in /sys and /proc, for lua/kernel/sysfs_documentation.lua:
--
--   bin/luajit lua/kernel/from_documentation.lua DOCUMENTATION/ABI MAN-PAGES/man > data/kernel/facts.tsv
--
-- Lines: `sys`, a path as the documentation has it, "r", "w", "rw" or "", a unit with its factor ("0.001 volt") or "". And `stat`, the place of a field in /proc/PID/stat, its name, its form.
-- Only what is written in one of the usual ways is taken: a file whose unit is told in a sentence of its own kind has none here.
local abi, man = ...

local FACTORS = { milli = 1e-3, micro = 1e-6, nano = 1e-9, kilo = 1e3, mega = 1e6, [""] = 1 }
local UNITS = { { "revolution", "revolution/min" }, { "rpm", "revolution/min" }, { "degrees? celsius", "degree Celsius" }, { "degree", "degree Celsius" }, { "celsius", "degree Celsius" }, { "volts?", "volt" }, { "ampere?s?", "ampere" }, { "amps?", "ampere" },
	{ "watts?", "watt" }, { "joules?", "joule" }, { "ohms?", "ohm" }, { "seconds?", "second" }, { "percent", "percent" }, { "bytes", "byte" }, { "hz", "hertz" }, { "pages", "page" }, { "sectors", "sector" } }
local SHORT = { ms = { 1e-3, "second" }, msecs = { 1e-3, "second" }, us = { 1e-6, "second" }, uw = { 1e-6, "watt" }, uv = { 1e-6, "volt" }, ua = { 1e-6, "ampere" }, ns = { 1e-9, "second" }, khz = { 1e3, "hertz" }, mhz = { 1e6, "hertz" }, kb = { 1024, "byte" } }

local function unit_of(text)
	text = text:lower():gsub("µ", "micro")
	local said = text:match("unit:%s*([^\n]+)") or text:match("represented in%s+([^\n]+)") or text:match("%f[%w]in%s+(1/10 degrees celsius)")
	local list = { said }
	if not said then
		for one in text:gmatch("%f[%w]in%s+([%w%-]+[^\n]*)") do list[#list + 1] = one end
	end
	-- What is only a sentence with "in ..." in it counts if nothing else in it says otherwise.
	local factor, unit
	local function found(own, name)
		if factor and (own ~= factor or name ~= unit) then return true end
		factor, unit = own, name
	end
	for _, one in ipairs(list) do
		local short = SHORT[one:match("^%a+") or ""]
		if short and found(short[1], short[2]) then return end
		local tenth = one:find("^1/10%s") and 0.1 or 1
		one = one:gsub("^1/10%s+", "")
		local prefix, rest = "", one
		for name in pairs(FACTORS) do
			if name ~= "" and one:sub(1, #name) == name then prefix, rest = name, one:sub(#name + 1):gsub("^[%-%s]", "") end
		end
		for _, known in ipairs(UNITS) do
			if rest:find("^" .. known[1] .. "%f[%A]") then
				if found(FACTORS[prefix] * tenth, known[2]) then return end
				break
			end
		end
	end
	return factor, unit
end

local function access_of(text)
	local first = text:match("^%s*(.-)%s*$") or ""
	local said = text:match("Access:%s*([^\n]+)")
	if said then return (said:find("[Rr]ead") and "r" or "") .. (said:find("[Ww]rite") and "w" or "") end
	for line in (first .. "\n"):gmatch("([^\n]*)\n") do
		local word = line:match("^%s*%(?(%u%u?)%)?%f[%W]")
		if word == "RO" or word == "R" then return "r" elseif word == "RW" then return "rw" elseif word == "WO" or word == "W" then return "w" end
		if line:find("^%s*[Rr]ead%-only") then return "r" end
	end
	return ""
end

local lines = {}
local files = io.popen("ls '" .. abi .. "'/*/sysfs*")
for path in files:lines() do
	local file = io.open(path)
	local text = "\n" .. file:read("*a") .. "\nWhat:"
	file:close()
	local paths = {}
	local at = 1
	while true do
		local from, to = text:find("\nWhat:[^\n]*", at)
		if not from then break end
		local next_ = text:find("\nWhat:", to, true) or #text
		local body = text:sub(to + 1, next_)
		paths[#paths + 1] = text:sub(from + 6, to):match("^%s*(.-)%s*$")
		-- More paths can stand below the first.
		for line in body:gmatch("\n%s+(/sys/[^\n]+)") do
			if not body:sub(1, body:find(line, 1, true)):find("Description:", 1, true) then paths[#paths + 1] = line:match("^(.-)%s*$") end
		end
		local description = body:match("\nDescription:(.*)$")
		if description then
			local factor, unit = unit_of(description)
			local access = access_of(description)
			for _, one in ipairs(paths) do
				if one:find("^/sys/") and (access ~= "" or unit) then lines[#lines + 1] = ("sys\t%s\t%s\t%s"):format(one:gsub("%s.*$", ""), access, unit and ("%.10g %s"):format(factor, unit) or "") end
			end
			paths = {}
		end
		at = to
	end
end
files:close()
table.sort(lines)
for index, line in ipairs(lines) do if line ~= lines[index - 1] then print(line) end end

for line in io.lines(man .. "/man5/proc_pid_stat.5") do
	local number, name, form = line:match('^%.RI %((%d+)%)\\~ (%S+) "?\\?~?\\?~?(%%%a+)')
	if number then print(("stat\t%s\t%s\t%s"):format(number, name, form)) end
end
