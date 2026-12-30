-- What the library uses of the computer that it runs on, whichever that is: takes the impls for its system and hands on what they make. It is outside
-- (sandbox.lua): the file that starts a program installs the library's modules and loads this file with dofile.
--
--   open(opts) -> a computer.platform_interface Computer, or for a process that needs less what linux.lua says of only_c and companion_of
--
-- Nothing checks this file, linux.lua and windows.lua. That the result is a Computer is proven where the table is made, in linux.system and windows.system, so these three hand it on as it is:
-- what they added or changed would be a claim that nobody checks. What a system needs of LuaJIT itself goes in with the options, as the collector does.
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
