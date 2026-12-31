-- Opens a Vulkan driver, for the process that draws with the graphics card. Like lua/linux.lua, it takes the FFI from LuaJIT and is
-- unchecked. That process runs with the C library of the system, for which the driver is built, so nothing of native/ is available
-- (docs/screens.md, "Calling Vulkan").
--
--   open(root, driver) -> vulkan, memory
--     driver: path of the driver's library, from gpu.drivers
--     vulkan: a Library of c/vulkan.lua. memory: as in bind.memory
local ffi = require("ffi")

return function(root, driver)
	local binding_core = require("bind.core")({ ffi = ffi, uncompiled = jit.off, compile = loadstring, require = _G.require })
	local vulkan_description = dofile(root .. "/data/c/kept/vulkan.lua")
	-- The driver belongs to the system and is found by its path, as are the libraries that it needs, so it isn't copied to protected memory.
	-- Nothing here writes files.
	local library = binding_core.load(vulkan_description.description, { digest = "", load = function() return ffi.load(driver) end }, "vulkan")
	return binding_core.all("vulkan", library.calls, library.new, function(name) return vulkan_description.constants[name] end), binding_core.memory
end
