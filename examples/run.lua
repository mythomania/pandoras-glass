-- Starts window.lua and hands it what it uses of the system:
--
--   bin/luajit examples/run.lua
local root = (arg[0]:match("^(.*)/[^/]*$") or ".") .. "/.."
local library = dofile(root .. "/lua/sandbox.lua").modules(root .. "/lua/")
library.install()

local function log(message) io.stderr:write(message, "\n") end
local cache_home = os.getenv("XDG_CACHE_HOME") or os.getenv("HOME") .. "/.cache"
local sys = dofile(root .. "/lua/linux.lua")({
	root = root, app_id = "org.example.Window", shm_name = "example-window",
	font_cache = cache_home .. "/example-window/fonts", log = log,
})
library.load(root .. "/examples/window.lua")(sys, root .. "/data/fonts/MPLUS1p-Regular.ttf", log)
