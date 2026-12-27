-- Which programs this computer has, as far as a path or the search path tells: linux.system has it for Linux.
--
--   Installed:
--     find_state(path) -> whether the file at this absolute path can be started: "runs", "not_executable" (it's there, but a folder or without the right to execute), "missing"
--     list_folders() -> the folders of the search path (PATH) that this program was started with, in their order
--   installed.find(installed, name) -> the path of the first program with this name in those folders, or nil. A name with "/" in it is no name

local M = {}

--: State = OneOf("runs", "not_executable", "missing")
--: Installed = { find_state = Function({ String }, { State }), list_folders = Function({}, { List(String) }) }

function M.find(installed, name)
	--: is(installed, Installed); is(name, String)
	if name == "" or name:find("/", 1, true) then return nil end
	for _, folder in ipairs(installed.list_folders()) do
		local path = folder .. "/" .. name
		if installed.find_state(path) == "runs" then return path end
	end
	return nil
end
--: is_function(M.find, { Installed, String }, { Optional(String) })

return M
