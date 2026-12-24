-- Writes a Lua file with the types that are derived for all functions of a library, for the type checker to read.
--
--   luajit tests/bind/run.lua types <libc or harfbuzz> <file to write>
--
-- Prints how many functions can be called.
local outside = ...
local name, path = outside.arguments[1], outside.arguments[2]
local entry = require("bind.libraries")(outside.root .. "/")[name]
local library = assert(require("bind.library")(entry, outside.read, outside.architecture))

local names, lines, methods = {}, {}, {}
for own_name in pairs(library.header.functions) do
	names[#names + 1] = own_name
end
table.sort(names)
local derived = library:derive(names)
-- What the core has for all libraries.
for _, plain in ipairs({ "Bytes", "Int16s", "UInt16s", "Int32s", "UInt32s", "Int64s", "UInt64s", "Floats", "Doubles" }) do
	lines[#lines + 1] = ("%s = { size = Method({}, { Number }), get = Method({ Number }, { Number }), "
		.. "set = Method({ Number, Number }, {}) }"):format(plain)
end
lines[#lines + 1] = "View = { size = Method({}, { Number }), get = Method({ Number }, { Number }) }"
for _, text in pairs(derived.texts) do
	lines[#lines + 1] = text
end
local count = 0
for own_name, text in pairs(derived.signatures) do
	count = count + 1
	methods[count] = own_name:gsub("%.", "_") .. " = " .. text
end
lines[#lines + 1] = "Library = { " .. table.concat(methods, ", ") .. " }"
lines[#lines + 1] = "extends(Bytes, View)"
for index, line in ipairs(lines) do
	lines[index] = "--: " .. line:gsub("\n", "\n--: ")
end
outside.write(path, table.concat(lines, "\n") .. "\n" .. [[
return function(library)
	--: is(library, Library)
	return library
end
]])
outside.print(("%s: %d of %d functions can be called"):format(name, count, #names))
