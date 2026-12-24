-- Starts the comparisons with data and programs that aren't in the repository;
-- what they compare is described in their files:
--
--   bin/luajit tests/conformance.lua unicode <ucd-dir>
--   bin/luajit tests/conformance.lua keymap <keymap_reference> <work-dir>
local here = arg[0]:match("^(.*)/[^/]*$") or "."
local sandbox = dofile(here .. "/../lua/sandbox.lua")
local modules = sandbox.modules(here .. "/", sandbox.modules(here .. "/../lua/"))

local function read(path)
	local file = assert(io.open(path, "rb"))
	local text = file:read("*a")
	file:close()
	return text
end
local function quote(s) return "'" .. s:gsub("'", "'\\''") .. "'" end

local what, from, work = arg[1], arg[2], arg[3]
local ok
if what == "unicode" and from then
	ok = modules.load(here .. "/unicode_conformance.lua")(function(name) return read(from .. "/" .. name) end, print)
elseif what == "keymap" and work then
	ok = modules.load(here .. "/keymap_conformance.lua")(function(layout, variant, options)
		local file = work .. "/keymap"
		local pipe = io.popen(table.concat({ quote(from), quote(layout), quote(variant), quote(options), quote(file) }, " "))
		local expected = pipe:read("*a")
		pipe:close()
		if expected ~= "" then return expected, read(file) end
	end, print)
else
	io.stderr:write("usage: tests/conformance.lua unicode <ucd-dir> | keymap <keymap_reference> <work-dir>\n")
end
os.exit(ok == true)
