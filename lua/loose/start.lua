-- Starts what bin/loose is for, and hands it what it uses of the system. state=FILE: another store than the usual one.
local root = (arg[0]:match("^(.*)/[^/]*$") or ".") .. "/../.."
local library = dofile(root .. "/lua/sandbox.lua").modules(root .. "/lua/")
library.install()

-- LuaJIT's own error at Ctrl+C, which whoever catches errors in between hands to log.
local INTERRUPTED = "interrupted!"
local function log(message)
	if message:sub(-#INTERRUPTED) == INTERRUPTED then error(INTERRUPTED, 0) end
	io.stderr:write(message, "\n")
end
local home = os.getenv("HOME") or "."
local cache = (os.getenv("XDG_CACHE_HOME") or home .. "/.cache") .. "/everything"
local state = (os.getenv("XDG_STATE_HOME") or home .. "/.local/state") .. "/everything"
local sys = dofile(root .. "/lua/linux.lua")({ root = root, app_id = "everything.loose", shm_name = "everything", font_cache = cache .. "/fonts", log = log, libraries = { "rows" } })

local store = state .. "/things"
for _, one in ipairs(arg) do store = one:match("^state=(.+)$") or store end

local open_list
local free, why = sys.only_one("everything loose " .. store, function() if open_list then open_list() end end)
if not free then
	-- The one that runs shows its list.
	if why ~= "it runs already" then log(why) end
	os.exit(why == "it runs already" and 0 or 1)
end
os.execute("mkdir -p '" .. (store:match("^(.*)/[^/]*$") or "."):gsub("'", "'\\''") .. "'")
local keeper, trouble = sys.open_store(store)
if not keeper then
	log("The things can't be opened: " .. trouble)
	os.exit(1)
end

local fonts = sys.fonts.list({ assert(sys.fonts.face(root .. "/data/fonts/MPLUS1p-Regular.ttf")) }, { system = true })
local person = require("ui.person").new(fonts, 1, false)
local bus = sys.accessibility_bus()
local windows = require("ui.window").new(sys, bus and require("ui.atspi").new(bus, "Things"))
local files, passed = sys.files, sys.passing(cache .. "/handed")
passed.tidy()

local tell = require("loose.telling")({ open_picture = sys.open_picture, open_film = sys.open_film, read = function(from, count)
	local file = files.open(from.path)
	if not file then return nil end
	local first = file:read(count)
	file:close()
	return first
end })
local held = require("loose.holding").new({ keeper = keeper, tell = function(done, path) tell({ path = path }, done) end, unix_time = sys.unix_time, log = log })
held:tool("when_done", "delete", "Delete when done")

local loose = require("loose.loose")({ system = sys, windows = windows, person = person, held = held, passed = passed, log = log, frame = require("example.frame")(person, "Things"),
	is_file = function(path) return files.kind(path) == "file" end, read_file = files.read_file })
open_list = loose.open

local ok, problem = xpcall(function()
	loose.sync()
	loose.open()
	windows:run()
	-- What came last is still being read or stored when nobody looks at it any more.
	while held:is_coming() or keeper.waiting() > 0 do sys.wait(100) end
end, function(e)
	e = tostring(e)
	return e:sub(-#INTERRUPTED) == INTERRUPTED and INTERRUPTED or debug.traceback(e, 2)
end)
local lost = keeper.close()
if lost > 0 then log(("%d changes couldn't be stored, as something else was storing all the time"):format(lost)) end
sys.sound:close()
free()
if not ok and problem ~= INTERRUPTED then error(problem, 0) end
