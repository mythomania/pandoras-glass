-- Removable disks that the user has declared permanent, such as a USB disk that is always connected. Data about their files may then be stored elsewhere, as for internal disks. Says nothing
-- about encryption.
--
--   staying.new({ read, replace }) -> a Staying. read() -> the last written text, or nil. replace(text) -> nil, or why it can't be written
--   Staying: has(disk). disk: as in finding.indexed's Place, independent of where it's connected. list() -> a list of { disk, name }, including disks that aren't connected
--     set(disk, name): declares it permanent; name: for the user. take_back(disk): stored data about its files must then be removed; `changes` reports it, with the disk as the key.
--     Both return nil, or why it can't be written; then nothing has changed
local changes = require("things.changes")

local M = {}

--: Known = { disk = String, name = String }
--: Options = { read = Function({}, { Optional(String) }), replace = Function({ String }, { Optional(String) }) }
--: Staying = { has = Function({ String }, { Boolean }), list = Function({}, { List(Known) }), set = Function({ String, String }, { Optional(String) }), take_back = Function({ String }, { Optional(String) }), changes = changes.Changes }

function M.new(o)
	--: is(o, Options)
	local known, noted = {}, changes.new()
	--: is(known, List(Known))
	for disk, name in (o.read() or ""):gmatch("([^\t\n]+)\t([^\n]*)\n") do known[#known + 1] = { disk = disk, name = name } end
	-- one: the new entry for this disk, or nil to remove it.
	local function write(disk, one)
		--: is(disk, String)
		--: is(one, Optional(Known))
		local new, lines = {}, {}
		--: is(new, List(Known)); is(lines, List(String))
		for _, each in ipairs(known) do if each.disk ~= disk then new[#new + 1] = each end end
		new[#new + 1] = one
		for i, each in ipairs(new) do lines[i] = each.disk .. "\t" .. each.name .. "\n" end
		local why = o.replace(table.concat(lines))
		if why then return why end
		known = new
		noted:wrote(disk)
		return nil
	end
	--: is_function(write, { String, Optional(Known) }, { Optional(String) })
	local function has(disk)
		--: is(disk, String)
		noted:read(disk)
		for _, each in ipairs(known) do if each.disk == disk then return true end end
		return false
	end
	local function set(disk, name)
		--: is(disk, String)
		--: is(name, String)
		if disk == "" or disk:find("[%c]") then return "nobody knows which disk it is" end
		local one = { disk = disk, name = (name:gsub("%c", " ")) } --: is(one, Known)
		return write(disk, one)
	end
	return { has = has, list = function()
		noted:read("*")
		return known
	end, set = set, take_back = function(disk)
		--: is(disk, String)
		return write(disk, nil)
	end, changes = noted }
end
--: is_function(M.new, { Options }, { Staying })

return M
