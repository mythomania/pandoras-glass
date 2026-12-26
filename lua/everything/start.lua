-- Starts the program, and hands it what it uses of the computer. This is the only file of it that has the computer, and that knows which impls there are.
--
--   bin/everything           opens finding, if it runs already: something for a key of the desktop
--   bin/everything PATH...   opens files and folders, in the instance that runs already if there is one. Also file:// addresses; what comes after "--" is always a path
--   bin/everything state=DIR where it keeps what is open, instead of where the system has such things
local root = (arg[0]:match("^(.*)/[^/]*$") or ".") .. "/../.."
local library = dofile(root .. "/lua/sandbox.lua").modules(root .. "/lua/")
library.install()

-- LuaJIT's own error at Ctrl+C, which whoever catches errors in between hands to log.
local INTERRUPTED = "interrupted!"
local function log(message)
	if message:sub(-#INTERRUPTED) == INTERRUPTED then error(INTERRUPTED, 0) end
	io.stderr:write(message, "\n")
end
local sys = dofile(root .. "/lua/computer.lua")({ root = root, app_id = "everything", name = "everything", log = log, libraries = { "rows" } })
local home = sys.home
local state
local named, is_path = {}, false
for _, one in ipairs(arg) do
	local where = not is_path and one:match("^state=(.+)$")
	if where then state = where
	elseif one == "--" and not is_path then is_path = true
	elseif one:sub(1, 1) == "-" and not is_path then
		log("There is no option " .. one .. ". Usage: everything [state=DIR] [--] [PATH...]")
		os.exit(1)
	else named[#named + 1] = one end
end
if state then
	state = assert(sys.files.written(state), "no folder can be called that")
	assert(sys.files.make_private(state))
else state = assert(sys.own_directory("state")) end

local asks = require("everything.asked")
local asked = asks.new({ files = sys.files, directory = state .. "/asked", unix_time = sys.unix_time, random = sys.random })
local wanted, not_there = asks.files_in(named, sys.files)
for _, one in ipairs(not_there) do log(one) end
if #named > 0 and #wanted == 0 then os.exit(1) end
-- Before it's known which instance opens them, so that none is lost when several are started at once.
local token = sys.launch_token()
if #wanted > 0 or token then
	local ok, trouble = asked.put(wanted, token)
	if not ok then log("Can't pass on what to open: " .. tostring(trouble)) end
end

local program
local function hear_asked(is_start)
	local paths, by = {}, nil
	for _, one in ipairs(asked.take()) do
		for _, path in ipairs(one.paths) do paths[#paths + 1] = path end
		by = one.token or by
	end
	if #paths > 0 or not is_start then program.asked(paths, by) end
end
-- Until the program is there, what is asked for waits in its folder.
local free, why = sys.only_one("everything " .. state, function() if program then hear_asked(false) end end)
if not free then
	if why ~= "it runs already" then log(why) end
	os.exit(why == "it runs already" and #not_there == 0 and 0 or 1)
end

local described, hash = require("web.described"), require("web.hash")
local around, days, looking, on_disk, shipped, zones = require("everything.around"), require("times.days"), require("everything.looking"), require("everything.disk"), require("everything.shipped"), require("times.zones")
-- How large pictures in lists are (device pixels: 8 lines of text on a screen of 200 %), and of how large files (bytes).
local SMALL, MOST_FOR_SMALL = 320, 64 * 2 ^ 20
local journal = require("everything.journal").new({
	read = function(name) return (sys.files.read_file(state .. "/" .. name)) end,
	replace = function(name, bytes)
		local ok, why = sys.replace_file(state .. "/" .. name, bytes)
		return ok == true, why
	end,
	begin = function(name)
		local path = state .. "/" .. name
		if sys.files.status(path) then sys.files.remove(path) end
		local file, why = sys.files.create(path)
		if not file then return nil, why end
		return { add = function(text)
			local ok, trouble = file:write(sys.memory.view(text))
			return ok == true, trouble
		end, close = function() file:close() end }
	end,
	remove = function(name) sys.files.remove(state .. "/" .. name) end,
	list = function()
		local names = {}
		for i, one in ipairs(sys.files.list(state) or {}) do names[i] = one.name end
		return names
	end,
}, log)

-- What there is ---------------------------------------------------------------------------------------
--
-- Each thing that is there from the start is a line in `begins`: what it's called in addresses, and what writes it. Only `open` is: nothing is there that nobody has opened.
local disk = sys.disk_folders()
local opener = require("everything.opening")({ at = disk.at, kind = function(path) return sys.files.kind(path) end, home = home, tools = { now_ms = sys.now_ms, wake = sys.wake } })
local copying = require("everything.copies")
local stores_at = state .. "/stores"
local keeper, why_no_store
if sys.files.make_private(stores_at) then keeper, why_no_store = sys.open_store(stores_at .. "/everything") else why_no_store = "can't create " .. stores_at end
if not keeper then log("The clipboard history is only kept until the program ends: " .. tostring(why_no_store)) end
local tools_ = { now_ms = sys.now_ms, wake = sys.wake }
local clipboard_rules = require("clipboard.rules")
local json = require("web.json")
local NONE = { rules = {}, other_programs = false, most_format_bytes = 0, most_bytes = 0 }
local first_rules = assert(clipboard_rules.read(json.read_any(shipped.clipboard), NONE))
local own_rules = first_rules
local clock = sys.zone()
local zone = clock and zones.read("here", clock) or zones.utc
local history = require("clipboard.history").new({ disk = keeper and require("clipboard.shelf_in_store")({ keeper = keeper, now_ms = sys.now_ms, wake = sys.wake }) or nil, memory = require("clipboard.shelf_in_memory")(),
	settings = function() return own_rules end, special = copying.special, unix_time = sys.unix_time, hour = function()
		local _, hour = days.parts(zones.clock(zone, sys.unix_time()))
		return hour
	end, now_ms = sys.now_ms, wake = sys.wake, log = log })
local begins = { open = function(side) return require("everything.opener_carried").Opener(side).write(opener, "open") end,
	[copying.PLACE] = function(side) return require("folders.folder_carried").Folder(side).write(require("clipboard.history_folder").folder(history, tools_), copying.PLACE) end }
-- What an address can lead to: with more here, other kinds of things are there.
local types = described.with({}, { require("folders.folder_types"), require("files.file_types"), require("everything.opener_types") })

-- Where things go that aren't put into a folder, and what is removed ------------------------------------

local function made(path)
	local ok, trouble = sys.files.make_private(path)
	if not ok then return nil, "Can't create " .. path .. ": " .. tostring(trouble) end
	return path
end
local function own() return made(assert(sys.own_path("data")) .. "/things") end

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
-- Pictures that are only seen in part have no file, and other programs want one. By their content, so that the same one is there once. After a week nobody needs one any more (seconds).
local given, KEPT_FOR = sys.own_directory("cache"), 7 * 86400
given = given and made(given .. "/given")
for _, one in ipairs(given and sys.files.list(given) or {}) do
	local own = given .. "/" .. one.name
	local there = sys.files.status(own)
	if there and there.kind == "dir" and there.mtime < sys.unix_time() - KEPT_FOR then
		for _, each in ipairs(sys.files.list(own) or {}) do sys.files.remove(own .. "/" .. each.name) end
		sys.files.remove_dir(own)
	end
end
local function file_with(name, content)
	local place = given and made(given .. "/" .. hash.hex(hash.sha256(content)):sub(1, 24))
	local path = place and place .. "/" .. name:gsub("/", " ")
	if not path or not (sys.files.kind(path) or sys.replace_file(path, content)) then return nil end
	return path
end
local follow = require("everything.following").new({ reach = reach, path_of = on_disk.path_of, now_ms = sys.now_ms, wake = sys.wake })
local fonts = sys.fonts.list({ assert(sys.fonts.face(root .. "/data/fonts/MPLUS1p-Regular.ttf")) }, { system = true })
local lettered = {}
local person = require("ui.person").new(fonts, 1, false, nil, function(letters)
	if lettered[letters] == nil then
		local face = sys.fonts.lettered_face(letters)
		lettered[letters] = face and sys.fonts.list({ face }, { system = true }) or false
	end
	return lettered[letters] or nil
end)
local bus = sys.accessibility_bus()
local copies
local windows = require("ui.window").new(sys, bus and require("ui.atspi").new(bus, "Everything"), function(offered) if copies then copies.heard(offered) end end)
local pixels = sys.memory.UInt32s(1)
pixels:set(0, 0)
local blank = { px = pixels, w = 1, h = 1 }
-- Two by two squares, and as large as they are at most seen, so that their edges stay sharp (pixels).
local CHECKER, checkers = 32, {}
local function checkers_of(one, other)
	local key = one .. " " .. other
	local known = checkers[key]
	if known then return known end
	local px = sys.memory.UInt32s(CHECKER * CHECKER * 4)
	for y = 0, CHECKER * 2 - 1 do for x = 0, CHECKER * 2 - 1 do px:set(y * CHECKER * 2 + x, (x < CHECKER) == (y < CHECKER) and one or other) end end
	checkers[key] = { px = px, w = CHECKER * 2, h = CHECKER * 2 }
	return checkers[key]
end

-- How it looks -----------------------------------------------------------------------------------------
--
-- What the person has otherwise is a file for them to read and change. It's made when they first change something, or open the settings.
local settings = assert(sys.own_path("settings"))
local look_path = settings .. "/look.json"
local look
-- Where it's written: what a link leads to, if that can be; not one that Home Manager has put there, where what is changed would be gone with the next switch.
local function look_target()
	if not sys.files.is_link(look_path) then return look_path, nil end
	local target = sys.files.realpath(look_path)
	if target and sys.files.can_write(target) and sys.files.can_write((target:match("^(.*)/"))) then return target, nil end
	return nil, "look.json is a link to " .. tostring(target or sys.files.read_link(look_path)) .. ", which is read-only. Changes apply here, but can't be saved."
end
local function write_look(bytes)
	local target = look_target()
	if not target then return false, "Can't save look.json: it's a link to a read-only file. Your changes still apply." end
	local there, why = sys.files.make_private(settings)
	if not there then return false, "Can't create " .. settings .. ": " .. tostring(why) end
	local ok, trouble = sys.replace_file(target, bytes)
	return ok == true, trouble and "Can't save look.json: " .. trouble or ""
end
look = require("everything.look").new({ first = shipped.look, ids = { "folder", "picture", "data", "text", "unknown" }, problem = function()
	local _, why = look_target()
	return why
end, now_ms = sys.now_ms, wake = sys.wake, read = function() return (sys.files.read_file(look_path)) end, write = write_look, told = function(why)
	log(why)
	if program then program.say(why) end
end })
local function look_file()
	look.flush()
	if not sys.files.kind(look_path) then
		local ok, why = write_look("{}\n")
		if not ok then return nil, why end
		look.again()
	end
	-- What is opened is never a link.
	return sys.files.realpath(look_path) or look_path, ""
end
-- The clipboard's settings, as they are in the file, or else as they are shipped.
local clipboard_path = settings .. "/clipboard.json"
local function read_rules()
	local text = sys.files.read_file(clipboard_path)
	if not text then own_rules = first_rules return end
	local new, why = clipboard_rules.read(json.read_any(text), first_rules)
	if new then own_rules = new return end
	log("clipboard.json: " .. tostring(why))
	if program then program.say("The clipboard settings have an error, so the previous ones still apply: " .. tostring(why)) end
end
read_rules()
local function open_clipboard_settings()
	if not sys.files.kind(clipboard_path) then
		local ok, why = sys.files.make_private(settings)
		if ok then ok, why = sys.replace_file(clipboard_path, shipped.clipboard) end
		if not ok then return program.say("Can't save the clipboard settings: " .. tostring(why)) end
	end
	program.open(on_disk.at_of(reach, sys.files.realpath(clipboard_path) or clipboard_path), "clipboard.json")
end
-- The folder may not be there yet.
local function follow_look()
	if sys.files.kind(settings) == "dir" then
		follow(on_disk.at_of(reach, settings), "clipboard.json", read_rules)
		return follow(on_disk.at_of(reach, settings), "look.json", look.again)
	end
	local stop
	stop = follow(on_disk.at_of(reach, (settings:match("^(.*)/"))), "everything", function()
		if not stop or sys.files.kind(settings) ~= "dir" then return end
		stop()
		stop = nil
		look.again()
		read_rules()
		follow_look()
	end)
end
follow_look()
sys.hear_shade(look.by_desktop)
local coloring = { languages = sys.languages, colorer = sys.colorer(function() return sys.languages end) }
local ways = {
	require("everything.ways.folder")({ blank = blank, tools = { now_ms = sys.now_ms, wake = sys.wake } }),
	require("everything.ways.picture")({ checkers = checkers_of, opener = require("everything.opening_pictures")({ open = sys.open_picture, read = sys.read_picture, png = require("draw.png_file")(sys.memory) }) }),
	require("everything.ways.table")({ tools = { now_ms = sys.now_ms, wake = sys.wake, unix_time = sys.unix_time, memory = sys.memory }, open_database = sys.open_database, path_of = on_disk.path_of, coloring = coloring, view_of = look.view }),
	require("everything.ways.data")(coloring, look.view),
	require("everything.ways.text")(coloring),
	require("everything.ways.unknown")(),
}

-- Another lens (lens.lens) is another line here.
local lenses = { require("lens.kinds.magnifier") }
local people, tools = {}, {}
for id, one in pairs(shipped.people) do people[id] = one end
for i, kind in ipairs(lenses) do
	people[kind.id] = { label = kind.label, words = kind.words, is_here = true }
	tools[i] = require("lens.over_windows")({ windows = windows, stands = sys.stands, person = person, now_ms = sys.now_ms, wake = sys.wake, log = log }, kind)
end
-- What a text can do by keys. The text runs these itself (ui.typing); here they get their labels, and show their keys.
local keys, commands = {}, require("ui.text_commands")
for _, one in ipairs(shipped.bindings) do keys[#keys + 1] = one end
for _, one in ipairs(commands.bindings) do keys[#keys + 1] = one end
for _, one in ipairs(commands.list) do if one.label then people[one.id] = { label = one.label, is_here = true } end end

local MONTHS = { "January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December" }
copies = copying.new({ history = history, reach = reach, path_of = on_disk.path_of, shown = sys.files.shown, read_file = sys.files.read_file, file_with = function(name, content)
		local path = file_with(name, content)
		return path and require("loose.handing").address_of(path)
	end, open_list = function(list) return program.open_list(list) end, open = function(at, name) program.open(at, name) end, confirm = function(asked) program.confirm(asked) end, settings = open_clipboard_settings,
	say = function(text) program.say(text) end, front = function() return program.front() end, place_of = function(path) return sys.place_of(path, state) end, clear_clipboard = function() windows:clear_clipboard() end, small = function(at) return program.small(at) end,
	time_text = function(time)
		local day, hour, minute = days.parts(zones.clock(zone, time))
		local today = days.parts(zones.clock(zone, sys.unix_time()))
		local text = ("%d:%02d"):format(hour, minute)
		if day.year == today.year and day.month == today.month and day.day == today.day then return text end
		return MONTHS[day.month] .. " " .. day.day .. (day.year ~= today.year and ", " .. day.year or "") .. ", " .. text
	end, now_ms = sys.now_ms, wake = sys.wake, unix_time = sys.unix_time })
for _, one in ipairs(copies.tools) do tools[#tools + 1] = one end
copies.restore(function(fn) windows:when_used(fn) end)

program = require("everything.program").new({ copies = copies, places = { [copying.PLACE] = "Clipboard history" }, tools = tools, reach = reach, types = types, ways = ways, windows = windows, person = person, journal = journal, unix_time = sys.unix_time, follow = follow, now_ms = sys.now_ms, wake = sys.wake, log = log,
	picture_of = function(list, w, h, scale)
		local surface = require("draw.raster").new(sys.memory, w, h)
		list:replay(surface, 0, 0, scale, sys.glyphs)
		return surface
	end,
	smalls = require("everything.smalls")({ reach = reach, types = types, ways = ways, side = function() return SMALL end, most_bytes = MOST_FOR_SMALL, follow = follow }),
	shipped = { people = people, bindings = keys, hands = shipped.hands, slots = shipped.slots, layout = around.all[shipped.around], blank = blank }, look = look, look_file = look_file, applied = function(path) return (path == look_path or path == sys.files.realpath(look_path)) and look.applied or nil end,
	trash = sys.trash(disk.at), shown = sys.files.shown, file_with = file_with, own = own, home = home, date_text = date_text, kind = sys.files.kind, read_file = sys.files.read_file, is_file = function(path) return sys.files.kind(path) == "file" end,
	folder = disk.at, find = function(roots) return looking.new({ tools = { now_ms = sys.now_ms, wake = sys.wake }, reach = reach, types = types, roots = roots }) end })

-- A mistake in one place isn't to close all windows: what is shown goes on from where it was. Only one that comes again and again ends the program, as it can't go on (so many in so many ms).
local MOST_FAULTS, WITHIN_MS = 5, 2000
local faults, is_started = {}, false
local ok, was_shown
repeat
	ok, was_shown = xpcall(function()
		if not is_started then
			is_started = true
			program.start()
			hear_asked(true)
		end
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
	local is_over = ok or was_shown == INTERRUPTED
	if not is_over then
		faults[#faults + 1] = sys.now_ms()
		is_over = #faults >= MOST_FAULTS and faults[#faults] - faults[#faults - MOST_FAULTS + 1] < WITHIN_MS
		if not is_over then log(was_shown) end
	end
until is_over
program.finish()
if keeper then keeper.close() end
disk.close()
free()
if not ok and was_shown ~= INTERRUPTED then error(was_shown, 0) end
