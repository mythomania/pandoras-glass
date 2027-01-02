-- Finds out which programs are installed. The platform implements InstalledPrograms, on Linux in linux.system.
--
-- get_program_state(path): path: absolute. "not_executable": it exists, but is a folder or lacks the permission to execute.
-- list_search_path_folders(): Returns the folders of the environment variable PATH, in their order.
-- find_program_path(installed_programs, name): Returns the path of the first executable with this name in those folders, or nil. A name
--   with "/" is never found.

local M = {}

--: ProgramState = OneOf("runs", "not_executable", "missing")
local InstalledPrograms = {} --: is_interface(InstalledPrograms)
function InstalledPrograms.get_program_state(program_name)
	--: is(program_name, String)
	--: returns(ProgramState)
end
function InstalledPrograms.list_search_path_folders()
	--: returns(List(String))
end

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

M.InstalledPrograms = InstalledPrograms
return M
