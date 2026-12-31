-- Opens the platform implementation for this computer: loads linux.lua or windows.lua and returns what it makes. Runs outside the sandbox
-- (lua/sandbox.lua): the file that starts a program installs the library's modules and loads this file with dofile.
--
--   open(options) -> a computer.platform_interface Computer, or what linux.lua describes for only_c and companion_of
--
-- The type checker doesn't check this file, linux.lua and windows.lua. linux.system and windows.system prove that the result is a Computer,
-- so these three files return it unchanged: anything they added would be unchecked. What a system needs from LuaJIT goes into the options,
-- such as the garbage collector.
local collector = {
	get_memory_kb = function() return collectgarbage("count") end,
	run_step = function() return collectgarbage("step", 0) end,
	collect_fully = function() collectgarbage() end,
	set_pause = function(percent) collectgarbage("setpause", percent) end,
	discard_compiled_code = function() jit.flush() end,
}

return function(options)
	local system_options = { collector = collector }
	for key, value in pairs(options) do system_options[key] = value end
	return dofile(options.root .. (jit.os == "Windows" and "/lua/windows.lua" or "/lua/linux.lua"))(system_options)
end
