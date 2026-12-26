-- Starts the program, and hands it what it uses of the computer. This is the only file of it that has the computer, and that knows which impls there are.
--
--   bin/everything           finds, if it runs already: something for a key of the desktop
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
local free, why = sys.only_one("everything " .. state, function() if program then program.find() end end)
if not free then
	if why ~= "it runs already" then log(why) end
	os.exit(why == "it runs already" and 0 or 1)
end
os.execute("mkdir -p -m 700 '" .. state:gsub("'", "'\\''") .. "'")

local json, described = require("web.json"), require("web.described")
local around, days, looking, on_disk, seen, shipped, zones = require("everything.around"), require("times.days"), require("everything.looking"), require("everything.disk"), require("everything.seen"), require("everything.shipped"), require("times.zones")
-- How large pictures in lists are (device pixels: 8 lines of text on a screen of 200 %), and of how large files (bytes).
local SMALL, MOST_FOR_SMALL = 320, 64 * 2 ^ 20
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
-- What an address can lead to: with more here, other kinds of things are there.
local types = described.with({}, { require("folders.folder_types"), require("files.file_types"), require("everything.opener_types") })

-- Where things go that aren't put into a folder, and what is removed ------------------------------------

local function made(path)
	local ok, trouble = sys.files.make_private(path)
	if not ok then return nil, path .. " can't be made: " .. tostring(trouble) end
	return path
end
local data = os.getenv("XDG_DATA_HOME") or home .. "/.local/share"
local function own() return made(data .. "/everything/things") end

local clock = sys.files.read_file("/etc/localtime")
local zone = clock and zones.read("here", clock) or zones.utc
local function date_text()
	local day, hour, minute, second = days.parts(zones.clock(zone, sys.unix_time()))
	return ("%04d-%02d-%02dT%02d:%02d:%02d"):format(day.year, day.month, day.day, hour, minute, second)
end

-- What it's shown with ---------------------------------------------------------------------------------

local count, session = 0, tostring(sys.unix_time())
local reach = require("everything.reach").here(require("web.reaching").new({ begins = begins, log = log, change_key = function()
	count = count + 1
	return session .. "-" .. count
end }), types)
local function bin(told)
	local files, why = made(data .. "/Trash/files")
	local info, trouble = made(data .. "/Trash/info")
	if not files or not info then return told(nil, nil, why or trouble) end
	told(on_disk.folder_at(reach, files), on_disk.folder_at(reach, info), "")
end
local fonts = sys.fonts.list({ assert(sys.fonts.face(root .. "/data/fonts/MPLUS1p-Regular.ttf")) }, { system = true })
local person = require("ui.person").new(fonts, 1, false)
local bus = sys.accessibility_bus()
local windows = require("ui.window").new(sys, bus and require("ui.atspi").new(bus, "Everything"))
local pixels = sys.memory.UInt32s(1)
pixels[0] = 0
local blank = { px = pixels, w = 1, h = 1 }
local ways = {
	require("everything.ways.folder")({ look = seen.folder, blank = blank }),
	require("everything.ways.picture")({ look = seen.picture, open = sys.open_picture, read = sys.read_picture }),
	require("everything.ways.text")(seen.text),
	require("everything.ways.unknown")(seen.unknown),
}

program = require("everything.program").new({ reach = reach, types = types, ways = ways, windows = windows, person = person, saved = saved, now_ms = sys.now_ms, wake = sys.wake, log = log,
	small = require("everything.smalls")({ reach = reach, types = types, ways = ways, side = function() return SMALL end, most_bytes = MOST_FOR_SMALL }),
	shipped = { people = shipped.people, bindings = shipped.bindings, slots = shipped.slots, layout = around.all[shipped.around], colors = seen.colors, sheet = seen.palette, blank = blank },
	bin = bin, own = own, home = home, date_text = date_text, kind = sys.files.kind, read_file = sys.files.read_file, is_file = function(path) return sys.files.kind(path) == "file" end,
	folder = disk.at, find = function(roots) return looking.new({ tools = { now_ms = sys.now_ms, wake = sys.wake }, reach = reach, types = types, roots = roots }) end,
	keep = function(bytes)
		local ok, trouble = sys.replace_file(file, bytes)
		if not ok then log("What is open couldn't be kept: " .. trouble) end
	end })

local ok, was_shown = xpcall(function()
	program.start()
	-- A thing is looked at before it has a window, and while there is none, nobody else waits for what comes.
	repeat
		windows:run()
		if program.is_opening() then sys.wait(100) end
	until not windows:is_open() and not program.is_opening()
	return true
end, function(e)
	e = tostring(e)
	return e:sub(-#INTERRUPTED) == INTERRUPTED and INTERRUPTED or debug.traceback(e, 2)
end)
program.finish()
disk.close()
free()
if not ok and was_shown ~= INTERRUPTED then error(was_shown, 0) end
