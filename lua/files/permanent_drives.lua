-- Removable disks that the user has declared permanent, such as a USB disk that is always connected. Data about their files may then be stored elsewhere, as for internal disks. Says nothing
-- about encryption.
--
--   staying.new(path, saving) -> a Staying, kept in the file `path`. saving: a files.save_queue
--   Staying: has(disk). disk: as in search.indexed_source's Place, independent of where it's connected. list() -> a list of { disk, name }, including disks that aren't connected
--     set(disk, name, done): declares it permanent; name: for the user. take_back(disk, done): stored data about its files must then be removed; `changes` reports it, with the disk as the key.
--     Both apply at once. done(why): why is nil once it is saved. Otherwise it applies until the program ends, or until a later change is saved, which includes it
local changes = require("object_store.change_tracking")
local savings = require("files.save_queue")

local M = {}

--: Known = { disk = String, name = String }
--: Done = Function({ Optional(String) }, {})
--: PermanentDrives = { is_permanent = Function({ String }, { Boolean }), list = Function({}, { List(Known) }), set = Function({ String, String, Done }, {}), take_back = Function({ String, Done }, {}), changes = changes.ChangeLog }

function M.new(path, saving)
	--: is(path, String); is(saving, savings.Saving)
	--: returns(PermanentDrives)
	local known, noted = {}, changes.create_change_log()
	--: is(known, List(Known))
	for disk, name in (saving.read(path) or ""):gmatch("([^\t\n]+)\t([^\n]*)\n") do known[#known + 1] = { disk = disk, name = name } end
	-- one: the new entry for this disk, or nil to remove it.
	local function write(disk, one, done)
		--: is(disk, String); is(done, Done)
		--: is(one, Optional(Known))
		--: returns()
		local new, lines = {}, {}
		--: is(new, List(Known)); is(lines, List(String))
		for _, each in ipairs(known) do if each.disk ~= disk then new[#new + 1] = each end end
		new[#new + 1] = one
		for i, each in ipairs(new) do lines[i] = each.disk .. "\t" .. each.name .. "\n" end
		known = new
		noted:record_change(disk)
		saving.replace(path, table.concat(lines), function(ok, why) done(not ok and (why or "it can't be written") or nil) end)
	end
	local function has(disk)
		--: is(disk, String)
		--: returns(Boolean)
		noted:record_read(disk)
		for _, each in ipairs(known) do if each.disk == disk then return true end end
		return false
	end
	local function set(disk, name, done)
		--: is(disk, String); is(name, String); is(done, Done)
		--: returns()
		if disk == "" or disk:find("[%c]") then return done("the disk can't be identified") end
		local one = { disk = disk, name = (name:gsub("%c", " ")) } --: is(one, Known)
		write(disk, one, done)
	end
	return { is_permanent = has, list = function()
		noted:record_read("*")
		return known
	end, set = set, take_back = function(disk, done)
		--: is(disk, String); is(done, Done)
		write(disk, nil, done)
	end, changes = noted }
end

return M
