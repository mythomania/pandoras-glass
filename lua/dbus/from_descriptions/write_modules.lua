-- Makes the modules in lua/dbus/made from the descriptions in data/dbus, one for each interface:
--
--   bin/luajit lua/dbus/from_descriptions/write_modules.lua
--   bin/luajit lua/dbus/from_descriptions/write_modules.lua take <where> <file.xml> ...
--
-- `take` first adds the interfaces of these files to data/dbus, or replaces them. where: what they are from, with its version, as
-- "networkmanager 1.58.1". A program that installs no such file says the same itself, as in
-- busctl --xml-interface introspect <name> <path>.
local ROOT = arg[0]:match("^(.*)/lua/dbus/from_descriptions/[^/]*$") or "."
local formatted = loadfile(ROOT .. "/lua/pdog/formatted_text.lua")(ROOT)
local modules = dofile(ROOT .. "/lua/sandbox.lua").modules(ROOT .. "/lua/")
local descriptions = modules.require("dbus.description")
local module = modules.load_file(ROOT .. "/lua/dbus/from_descriptions/generate_module.lua")()

local function read(path)
	local file = assert(io.open(path, "rb"))
	local text = file:read("*a")
	file:close()
	return text
end
local function write(path, text)
	local file = assert(io.open(path, "wb"))
	file:write(text)
	file:close()
end

if arg[1] == "take" then
	for place = 3, #arg do
		local found, why = descriptions.read(read(arg[place]))
		if not found then error(arg[place] .. ": " .. why, 0) end
		for _, problem in ipairs(found.problems) do print(arg[place] .. ": left out: " .. problem) end
		for _, interface in ipairs(found.interfaces) do
			-- Those of D-Bus itself are what dbus.service and dbus.mirrored_objects are made of.
			if not interface.name:find("^org%.freedesktop%.DBus%.") and #interface.methods + #interface.signals + #interface.properties > 0 then
				write(ROOT .. "/data/dbus/" .. interface.name .. ".xml", module.description(interface, arg[2]))
			end
		end
	end
end

local names = io.popen("cd '" .. ROOT .. "/data/dbus' && LC_ALL=C ls")
for name in names:lines() do
	local interface = assert(descriptions.read(read(ROOT .. "/data/dbus/" .. name))).interfaces[1]
	-- A "." in the name of a module is a directory.
	write(ROOT .. "/lua/dbus/made/" .. interface.name:gsub("[^%w_]", "_") .. ".lua", formatted(module.write(interface, "data/dbus/" .. name)))
end
