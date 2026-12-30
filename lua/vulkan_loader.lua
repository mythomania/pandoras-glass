-- What the process that draws on the card needs of LuaJIT's outside: like
-- linux.lua, one of the files that take the FFI and files from it, and nothing
-- checks it. That process runs with the machine's own C library, as the
-- driver is built for it, so none of native/ is there (docs/screens.md,
-- "Calling Vulkan").
--
--   card(root, driver) -> vulkan, memory
--     driver: the path of its library, from gpu.drivers
--     vulkan: a Library of c/vulkan.lua. memory: as bind.memory describes it
local ffi = require("ffi")

return function(root, driver)
	local binding_core = require("bind.core")({ ffi = ffi, uncompiled = jit.off, compile = loadstring, require = _G.require })
	local vulkan_description = dofile(root .. "/data/c/kept/vulkan.lua")
	-- A driver is the machine's, and is found by its path along with what it
	-- needs, so it isn't copied to protected memory. Nothing here writes files.
	local library = binding_core.load(vulkan_description.description, { digest = "", load = function() return ffi.load(driver) end }, "vulkan")
	return binding_core.all("vulkan", library.calls, library.new, function(name) return vulkan_description.constants[name] end), binding_core.memory
end
