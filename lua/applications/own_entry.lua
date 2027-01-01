-- This program's own entry in the desktop's menu of applications, for a copy that nobody installed: a .desktop file among those of the person (Desktop Entry Specification 1.5).
-- Desktops take the name and the icon of its windows from there, and the portal for global shortcuts refuses a program without one.
--
--   own_entry.new(files, folder, id, title, program, icon) -> OwnEntry
--     folder: the person's folder for them, $XDG_DATA_HOME/applications. id: the file's name without ".desktop", which is the app id of the windows
--     program, icon: absolute paths, where they are now. The icon is a PNG file
--   OwnEntry: entry_state(): "absent", "added": by this program, or "foreign": somebody else has put one there, which is never touched
--     set_added(is_added) -> why it couldn't be done, or nil
--     follow_program() -> the same: if the entry was added and what it starts or shows isn't there any more, as the program was moved, it names this program from then on. As long as nobody starts the program from
--       its new place, desktops leave the entry out, as TryExec names what is gone
local M = {}

--: OwnEntry = { entry_state = Function({}, { OneOf("absent", "added", "foreign") }), set_added = Function({ Boolean }, { Optional(String) }), follow_program = Function({}, { Optional(String) }) }
local on_disk = require("files.file_system")
local entries = require("programs.desktop_entry")

-- By this key an entry is known as one that this program added.
local MARK = "X-Pdog-Added"

-- "The escape sequences \s, \n, \t, \r, and \\ are supported for values of type string".
local function string_value(text)
	--: is(text, String)
	--: returns(String)
	return (text:gsub("\\", "\\\\"):gsub("^ ", "\\s"))
end
-- "The Exec key": quoted, then a string like any other, so that a backslash of the quoting is doubled again.
local function exec_value(program)
	--: is(program, String)
	--: returns(String)
	return string_value('"' .. program:gsub('["`$\\]', "\\%0") .. '"')
end

function M.new(files, folder, id, title, program, icon)
	--: is(files, on_disk.FileSystem); is(folder, String); is(id, String); is(title, String); is(program, String); is(icon, String)
	--: returns(OwnEntry)
	local path = folder .. "/" .. id .. ".desktop"
	-- The keys of the entry that this program added; nil: there is none.
	local function added()
		--: returns(Optional(Map(String, String)))
		if files.is_link(path) then return nil end
		local text = files.read_file(path)
		local keys = text and entries.read(text)
		return keys and keys[MARK] == "true" and keys or nil
	end
	local function write()
		--: returns(Optional(String))
		-- By the specification, "=" can't be in the path of an executable, and "%" is written twice. GLib looks for the file before it undoes that (g_desktop_app_info_load_from_keyfile), so GNOME would leave the entry out.
		if program:find("[=%%%c]") or icon:find("%c") then return "the path of the app contains “=”, “%” or a control character: " .. program end
		local ok, why = files.replace_file(path, table.concat({ "[Desktop Entry]", "Type=Application", "Name=" .. string_value(title), "Exec=" .. exec_value(program) .. " %F", "TryExec=" .. string_value(program), "Icon=" .. string_value(icon),
			MARK .. "=true", "" }, "\n"))
		return not ok and (why or "it can't be written") or nil
	end
	return { entry_state = function()
		if not files.is_link(path) and not files.find_file_type(path) then return "absent" end
		return added() and "added" or "foreign"
	end, set_added = function(is_added)
		if not is_added then
			if not added() then return nil end
			local ok, why = files.remove_file_or_link(path)
			return not ok and (why or "it can't be removed") or nil
		end
		if files.is_link(path) or files.find_file_type(path) and not added() then return path .. " is there already" end
		return write()
	end, follow_program = function()
		local keys = added()
		if not keys then return nil end
		local named_program, named_icon = keys.TryExec, keys.Icon
		if named_program and named_icon and files.find_file_type(named_program) and files.find_file_type(named_icon) then return nil end
		return write()
	end }
end

return M
