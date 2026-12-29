-- The names that the app's processes give themselves when they start (prctl(2), PR_SET_NAME): what `ps`, a task manager and the app's own list of running programs call them.
-- Without one, the kernel names each after the file that was executed, which for all of them is the loader that LuaJIT is started through ("ld-musl-x86_64."). Linux only:
-- Windows names a process after its program file.
--
--   process_names.name(role) -> the name. role: what the process is, as a path in lua/ without ".lua": the file that it starts with; for a locked process (locked/start.lua) the
--     module that it works with; for a process of apart.libraries "apart/" and how it uses its library
--
-- Who sets it: linux.lua for the option `process_name` (the main process and the companions), locked/start.lua, apart/start.lua and gpu/start.lua.
local M = {}

-- The kernel keeps 15 bytes of a name (TASK_COMM_LEN in include/linux/sched.h is 16, with the final zero byte) and drops the rest silently.
local MOST = 15
local APP = "everything"
-- What a helper's name has after "everything-": at most 4 bytes.
local HELPERS = {
	["everything/index_start"] = "idx",
	["annotated_lua/page_companion"] = "page",
	["files/disk_start"] = "disk",
	["files/saving_start"] = "save",
	["finding/filing_start"] = "find",
	["things/helping_start"] = "data",
	["writing/unpacking_start"] = "gram",
	["linux/terminal_keeper"] = "term",
	["linux/program_keeper"] = "prog",
	["film/work"] = "film",
	["font/work"] = "font",
	["model/work"] = "3d",
	["pdf/work"] = "pdf",
	["picture/work"] = "pic",
	["picture/write_work"] = "enc",
	["repositories/git_objects_work"] = "git",
	["svg/work"] = "svg",
	["writing/tree_colors_work"] = "code",
	["gpu/start"] = "gpu",
	["apart/alsa"] = "alsa",
	["apart/archives"] = "zip",
	["apart/database"] = "sql",
	["apart/gir"] = "lib",
	["apart/headers"] = "lib",
}
--: is(HELPERS, Map(String, String))

function M.name(role)
	--: is(role, String)
	if role == "everything/start" then return APP end
	-- A process that isn't listed above is still recognizably the app's: the beginning of its folder's name.
	local part = HELPERS[role] or role:match("^[^/]*") or ""
	return (APP .. "-" .. part):sub(1, MOST)
end
--: is_function(M.name, { String }, { String })

return M
