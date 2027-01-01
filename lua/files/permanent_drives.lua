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

--: PermanentDrive = { disk_id = String, name = String }
--: ChangeSavedCallback = Function({ Optional(String) }, {})
--: PermanentDrives = { is_permanent = Function({ String }, { Boolean }), list = Function({}, { List(PermanentDrive) }), add = Function({ String, String, ChangeSavedCallback }, {}), remove = Function({ String, ChangeSavedCallback }, {}), change_log = changes.ChangeLog }

function M.open_permanent_drives(path, save_queue)
	--: is(path, String); is(save_queue, savings.SaveQueue)
	--: returns(PermanentDrives)
	local drives, change_log = {}, changes.create_change_log()
	--: is(drives, List(PermanentDrive))
	for disk_id, name in (save_queue.read(path) or ""):gmatch("([^\t\n]+)\t([^\n]*)\n") do drives[#drives + 1] = { disk_id = disk_id, name = name } end
	-- one: the new entry for this disk, or nil to remove it.
	local function replace_drive(disk_id, new_drive, callback)
		--: is(disk_id, String); is(callback, ChangeSavedCallback)
		--: is(new_drive, Optional(PermanentDrive))
		--: returns()
		local new_drives, text_lines = {}, {}
		--: is(new_drives, List(PermanentDrive)); is(text_lines, List(String))
		for _, drive in ipairs(drives) do if drive.disk_id ~= disk_id then new_drives[#new_drives + 1] = drive end end
		new_drives[#new_drives + 1] = new_drive
		for i, drive in ipairs(new_drives) do text_lines[i] = drive.disk_id .. "\t" .. drive.name .. "\n" end
		drives = new_drives
		change_log:record_change(disk_id)
		save_queue.replace(path, table.concat(text_lines), function(is_saved, error_message) callback(not is_saved and (error_message or "it can't be written") or nil) end)
	end
	local function is_permanent(disk_id)
		--: is(disk_id, String)
		--: returns(Boolean)
		change_log:record_read(disk_id)
		for _, drive in ipairs(drives) do if drive.disk_id == disk_id then return true end end
		return false
	end
	local function add_drive(disk_id, name, callback)
		--: is(disk_id, String); is(name, String); is(callback, ChangeSavedCallback)
		--: returns()
		if disk_id == "" or disk_id:find("[%c]") then return callback("the disk can't be identified") end
		local new_drive = { disk_id = disk_id, name = (name:gsub("%c", " ")) } --: is(new_drive, PermanentDrive)
		replace_drive(disk_id, new_drive, callback)
	end
	return { is_permanent = is_permanent, list = function()
		change_log:record_read("*")
		return drives
	end, add = add_drive, remove = function(disk_id, callback)
		--: is(disk_id, String); is(callback, ChangeSavedCallback)
		replace_drive(disk_id, nil, callback)
	end, change_log = change_log }
end

return M
