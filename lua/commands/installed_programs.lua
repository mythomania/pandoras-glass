-- Which programs this computer has, as far as a path or the search path tells: linux.system has it for Linux.
--
--   Installed:
--     find_state(path) -> whether the file at this absolute path can be started: "runs", "not_executable" (it's there, but a folder or without the right to execute), "missing"
--     list_folders() -> the folders of the search path (PATH) that this program was started with, in their order
--   installed.find(installed, name) -> the path of the first program with this name in those folders, or nil. A name with "/" in it is no name

local M = {}

--: ProgramState = OneOf("runs", "not_executable", "missing")
--: InstalledPrograms = { get_program_state = Function({ String }, { ProgramState }), list_search_path_folders = Function({}, { List(String) }) }

function M.find_program_path(installed_programs, name)
	--: is(installed_programs, InstalledPrograms); is(name, String)
	--: returns(Optional(String))
	if name == "" or name:find("/", 1, true) then return nil end
	for _, folder in ipairs(installed_programs.list_search_path_folders()) do
		local path = folder .. "/" .. name
		if installed_programs.get_program_state(path) == "runs" then return path end
	end
	return nil
end

return M
