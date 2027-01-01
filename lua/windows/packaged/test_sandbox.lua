-- Tests on a Windows computer whether the sandbox works that images and videos are decoded in: starts
-- lua/windows/packaged/test_sandbox_child.lua in the same sandbox. See docs/windows.md.
--
--   bin\luajit.exe lua/windows/packaged/test_sandbox.lua ROOT
--
-- ROOT: The folder of this program, written with "/", such as C:/Users/me/pdog. Run it in a terminal without administrator rights.
local root = arg[1] or error("which folder is it in? Such as C:/Users/me/pdog", 0)
local modules = dofile(root .. "/lua/sandbox.lua").modules(root .. "/lua/")
modules.install()
local binder = modules.require("bind.bind")({ ffi = require("ffi"), uncompiled = jit.off, compile = loadstring, require = _G.require, platform = "windows-x86_64",
	provided = setmetatable({}, { __index = function() return true end }), read = function(path)
		local file = io.open(path, "rb")
		local bytes = file and file:read("*a")
		if file then file:close() end
		return bytes
	end })
local c, problems = binder.all(modules.require("bind.libraries")(root .. "/").win, root .. "/native/windows-x86_64/win.dll")
if not c then error(problems[1].message, 0) end
local private_file_path = assert(os.getenv("TEMP")):gsub("\\", "/") .. "/pdog-tried-" .. c.win_process_id()
local file = assert(io.open(private_file_path, "wb"))
file:write("of the person")
file:close()

c.win_let_ours_read("/" .. root)
local container = assert(c.win_shut_tight("pdog.tried." .. c.win_process_id(), ""))
local program, code = c.win_start_locked("/" .. root .. "/bin/luajit.exe", ('"luajit.exe" "%s/lua/windows/packaged/test_sandbox_child.lua" "%s" %d "%s"'):format(root, root, c.win_process_id(), private_file_path), "/" .. root, container,
	assert(c.win_open("/" .. private_file_path, c.WIN_READ)), 2 ^ 28, 2 ^ 20)
c.win_unshut(container)
if program then
	local stream, buffer = assert(c.win_program_stream(program, 0)), binder.memory.Bytes(4096)
	while true do
		local count, error_code = c.win_stream_read(stream, buffer)
		if count == 0 or not count and error_code ~= c.WIN_NOT_YET then break end
		if count then io.write(buffer:text(0, count)) else c.win_wait(1000) end
	end
	local exit_code, timeout_at_ms = -1, c.win_now_ms() + 5000
	while exit_code < 0 and c.win_now_ms() < timeout_at_ms do
		c.win_wait(100)
		exit_code = c.win_program_result(program)
	end
	if exit_code ~= 0 then print("It didn't get to its end: " .. exit_code) end
else print("Windows can't shut it in, so no picture is opened: error " .. tostring(code)) end
os.remove(private_file_path)
