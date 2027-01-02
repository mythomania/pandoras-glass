-- Removable drives that the user has declared permanent, such as a USB drive that is always connected. Data about their files may then be
-- stored elsewhere, as for internal drives. This doesn't say anything about encryption.
local change_tracking = require("object_store.change_tracking")
local save_queues = require("files.save_queue")

local M = {}

-- disk_id: As in search.indexed_source.StorageProperties, regardless of where the drive is connected.
-- name: For the user.
--: PermanentDrive = { disk_id = String, name = String }
-- Takes nil once the change is saved, or an error message. A change that couldn't be saved applies until the app exits, or is saved
-- together with a later one.
--: ChangeSavedCallback = Function({ Optional(String) }, {})
-- list(): Includes drives that aren't connected.
-- add(disk_id, name, callback), remove(disk_id, callback): Apply at once. After remove, stored data about the files of the drive has to be
--   deleted.
-- change_log: Records each change with the disk_id as its key.
--: PermanentDrives = { is_permanent = Function({ String }, { Boolean }), list = Function({}, { List(PermanentDrive) }), add = Function({ String, String, ChangeSavedCallback }, {}), remove = Function({ String, ChangeSavedCallback }, {}), change_log = change_tracking.ChangeLog }

-- path: The file that the list is stored in.
function M.open_permanent_drives(path, save_queue)
	--: is(path, String); is(save_queue, save_queues.SaveQueue)
	--: returns(PermanentDrives)
	local drives, change_log = {}, change_tracking.create_change_log()
	--: is(drives, List(PermanentDrive))
	for disk_id, name in (save_queue.read(path) or ""):gmatch("([^\t\n]+)\t([^\n]*)\n") do drives[#drives + 1] = { disk_id = disk_id, name = name } end
	-- new_drive: nil to remove the drive.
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
