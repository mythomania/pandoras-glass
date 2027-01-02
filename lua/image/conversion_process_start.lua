-- The entry point of a process that converts images (image.batch_conversion), a new LuaJIT process. It runs outside of the sandbox
-- (sandbox.lua) and isn't type-checked, so it should only connect other modules.
--
--   conversion_process_start.lua ROOT PARENT ARGUMENT..., as described in worker_process.lua. For the arguments, see
--   image.conversion_worker.
local root, parent = ...

local modules = dofile(root .. "/lua/sandbox.lua").modules(root .. "/lua/")
modules.install()
local sys, _, open_pictures = dofile(root .. "/lua/platform.lua")({ root = root, libraries = { "harfbuzz" }, companion_of = parent, create_socket_event_loop = require("pdog.startup.socket_event_loop_implementation").create_socket_event_loop, create_image_encoder = require("pdog.startup.image_encoders").create_image_encoder, process_name = require("pdog.startup.process_names").name("image/conversion_process_start") })
if sys and open_pictures then require("image.conversion_worker").run(sys, open_pictures, { select(3, ...) }) end
