-- Starts the program, and hands it what it uses of the computer. This is the only file of it that has the computer, and that knows which impls there are.
--
--   bin/everything           another window, if it runs already
--   bin/everything state=DIR where it keeps what is open, instead of $XDG_STATE_HOME/everything
local root = (arg[0]:match("^(.*)/[^/]*$") or ".") .. "/../.."
local library = dofile(root .. "/lua/sandbox.lua").modules(root .. "/lua/")
library.install()

-- LuaJIT's own error at Ctrl+C, which whoever catches errors in between hands to log.
local INTERRUPTED = "interrupted!"
local function log(message)
	if message:sub(-#INTERRUPTED) == INTERRUPTED then error(INTERRUPTED, 0) end
	io.stderr:write(message, "\n")
end
local home = os.getenv("HOME") or "/"
local cache = (os.getenv("XDG_CACHE_HOME") or home .. "/.cache") .. "/everything"
local state = (os.getenv("XDG_STATE_HOME") or home .. "/.local/state") .. "/everything"
for _, one in ipairs(arg) do state = one:match("^state=(.+)$") or state end
local sys = dofile(root .. "/lua/linux.lua")({ root = root, app_id = "everything", shm_name = "everything", font_cache = cache .. "/fonts", log = log })

local program
local free, why = sys.only_one("everything " .. state, function() if program then program.open() end end)
if not free then
	if why ~= "it runs already" then log(why) end
	os.exit(why == "it runs already" and 0 or 1)
end
os.execute("mkdir -p -m 700 '" .. state:gsub("'", "'\\''") .. "'")

local json, described = require("web.json"), require("web.described")
local file = state .. "/open.json"
local text = sys.files.read_file(file)
local saved = text and json.read_any(text, 256)
if text and saved == nil then
	-- It isn't written over, as somebody may want what is in it.
	file = state .. "/open.new.json"
	log("What was open can't be read. It stays in " .. state .. "/open.json, and from now on it's kept in " .. file .. ".")
end

-- What there is ---------------------------------------------------------------------------------------
--
-- Each thing that is there from the start is a line in `begins`: what it's called in addresses, and what writes it. Only `open` is: nothing is there that nobody has opened.
local disk = sys.disk_folders()
local opener = require("everything.opening")({ at = disk.at, kind = function(path) return sys.files.kind(path) end, home = home, tools = { now_ms = sys.now_ms, wake = sys.wake } })
local begins = { open = function(side) return require("everything.opener_carried").Opener(side).write(opener, "open") end }
local begin_types = { open = "everything.opener.Opener" }
local types = described.with(require("everything.window").TYPES, { require("everything.opener_types") })

-- What it's shown with ---------------------------------------------------------------------------------

local count, session = 0, tostring(sys.unix_time())
local reached = require("web.reaching").new({ begins = begins, log = log, change_key = function()
	count = count + 1
	return session .. "-" .. count
end })
local zones = require("times.zones")
local clock = sys.files.read_file("/etc/localtime")
local fonts = sys.fonts.list({ assert(sys.fonts.face(root .. "/data/fonts/MPLUS1p-Regular.ttf")) }, { system = true })
local person = require("ui.person").new(fonts, 1, false)
local bus = sys.accessibility_bus()
local windows = require("ui.window").new(sys, bus and require("ui.atspi").new(bus, "Everything"))

program = require("everything.program").new({ reach = require("everything.reach").here(reached, types), begins = begin_types, words = require("everything.words").new({ zone = clock and zones.read("here", clock) or zones.utc, unix_time = sys.unix_time }),
	windows = windows, person = person, frame = require("ui.title_bar")(person), saved = saved, now_ms = sys.now_ms, wake = sys.wake, log = log,
	keep = function(bytes)
		local ok, trouble = sys.replace_file(file, bytes)
		if not ok then log("What is open couldn't be kept: " .. trouble) end
	end })

local ok, was_shown = xpcall(function()
	if not program.start() then return false end
	windows:run()
	return true
end, function(e)
	e = tostring(e)
	return e:sub(-#INTERRUPTED) == INTERRUPTED and INTERRUPTED or debug.traceback(e, 2)
end)
program.finish()
disk.close()
free()
if not ok and was_shown ~= INTERRUPTED then error(was_shown, 0) end
if ok and not was_shown then os.exit(1) end
