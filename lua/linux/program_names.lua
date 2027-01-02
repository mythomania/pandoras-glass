-- Names of programs for display, from their desktop entries (Desktop Entry Specification 1.5).
local M = {}

--: ProgramNameDependencies = { getenv = Function({ String }, { Optional(String) }), read_file = Function({ String }, { Optional(String), Optional(String) }) }
--: is_data_type(ProgramNameDependencies)

-- Returns find_program_name(app_id). app_id: On Wayland the app ID, on X11 the class, which is the file name of the desktop entry without
-- ".desktop". Returns app_id if there is no desktop entry.
function M.create_program_name_finder(dependencies)
	--: is(dependencies, ProgramNameDependencies)
	--: returns(Function({ String }, { String }))
	local names_by_app_id = {} --: is(names_by_app_id, Map(String, String))
	local function read_program_name(app_id)
		--: is(app_id, String)
		--: returns(String)
		-- app_id comes from another program, and must not lead out of the folders.
		if app_id:find("/", 1, true) or app_id:find("^%.") then return app_id end
		local home = dependencies.getenv("HOME")
		local data_folders = (dependencies.getenv("XDG_DATA_HOME") or home and home .. "/.local/share" or "") .. ":" .. (dependencies.getenv("XDG_DATA_DIRS") or "/usr/local/share:/usr/share")
		for folder in data_folders:gmatch("[^:]+") do
			for _, file_name in ipairs({ app_id, app_id:lower() }) do
				local text = dependencies.read_file(folder .. "/applications/" .. file_name .. ".desktop")
				local desktop_entry_group = text and ("\n" .. text .. "\n["):match("\n%[Desktop Entry%][^\n]*(\n.-)\n%[")
				local program_name = desktop_entry_group and desktop_entry_group:match("\nName[ \t]*=[ \t]*([^\r\n]+)")
				if program_name then return program_name end
			end
		end
		return app_id
	end
	return function(app_id)
		--: is(app_id, String)
		--: returns(String)
		local program_name = names_by_app_id[app_id] or read_program_name(app_id)
		names_by_app_id[app_id] = program_name
		return program_name
	end
end

return M
