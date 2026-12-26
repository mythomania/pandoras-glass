-- Starts the program, and hands it what it uses of the computer. This is the only file of it that has the computer, and that knows which impls there are.
--
--   bin/everything           opens finding, if it runs already: something for a key of the desktop
--   bin/everything PATH...   opens files and folders, in the instance that runs already if there is one. Also file:// addresses; what comes after "--" is always a path
--   bin/everything state=DIR where it keeps what is open, instead of where the system has such things
--   bin/everything web=PATH  also shares that file or folder with a browser on this computer, only to be read and until the program ends, and prints the link
--   bin/everything change=PATH  the same, and it can be changed there
local root = (arg[0]:match("^(.*)/[^/]*$") or ".") .. "/../.."
local library = dofile(root .. "/lua/sandbox.lua").modules(root .. "/lua/")
library.install()

-- LuaJIT's own error at Ctrl+C, which whoever catches errors in between hands to log.
local INTERRUPTED = "interrupted!"
local function log(message)
	if message:sub(-#INTERRUPTED) == INTERRUPTED then error(INTERRUPTED, 0) end
	io.stderr:write(message, "\n")
end
local sys = dofile(root .. "/lua/computer.lua")({ root = root, app_id = "everything", name = "everything", log = log, libraries = { "tls" } })
local home = sys.home
local state, on_web, on_web_changes
local named, is_path = {}, false
for _, one in ipairs(arg) do
	local where = not is_path and one:match("^state=(.+)$")
	local shares = not is_path and one:match("^web=(.+)$")
	local changes = not is_path and one:match("^change=(.+)$")
	if where then state = where
	elseif shares or changes then on_web, on_web_changes = shares or changes, changes ~= nil
	elseif one == "--" and not is_path then is_path = true
	elseif one:sub(1, 1) == "-" and not is_path then
		log("There is no option " .. one .. ". Usage: everything [state=DIR] [web=PATH] [change=PATH] [--] [PATH...]")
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

local program, sharing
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

local sharings = require("everything.sharing")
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
local trash = sys.trash(disk.at)
local opener = require("everything.opening")({ at = disk.at, kind = function(path) return sys.files.kind(path) end, home = home, tools = { now_ms = sys.now_ms, wake = sys.wake } })
local begins = { open = function(side) return require("everything.opener_carried").Opener(side).write(opener, "open") end }
-- What an address can lead to: with more here, other kinds of things are there.
local types = described.with({}, { require("folders.folder_types"), require("files.file_types"), require("everything.opener_types") })

-- Where things go that aren't put into a folder, and what is removed ------------------------------------

local function made(path)
	local ok, trouble = sys.files.make_private(path)
	if not ok then return nil, "Can't create " .. path .. ": " .. tostring(trouble) end
	return path
end
local function own() return made(assert(sys.own_path("data")) .. "/things") end

local clock = sys.zone()
local zone = clock and zones.read("here", clock) or zones.utc
local function clock_now()
	local now = sys.unix_time()
	local _, hour, minute, second = days.parts(zones.clock(zone, now))
	return { now = now, midnight = now - (hour * 3600 + minute * 60 + second) }
end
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
local windows = require("ui.window").new(sys, bus and require("ui.atspi").new(bus, "Everything"))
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
-- look.json can be a link, and other programs change the file that it leads to.
local target, stop_target
local function follow_target()
	local now = sys.files.realpath(look_path)
	if now == target then return end
	if stop_target then stop_target() end
	target, stop_target = now, nil
	if now and now ~= look_path then stop_target = follow(on_disk.at_of(reach, (now:match("^(.*)/"))), now:match("[^/]+$"), look.again) end
end
-- The folder may not be there yet.
local function follow_look()
	if sys.files.kind(settings) == "dir" then
		follow(on_disk.at_of(reach, settings), "sharing.json", function() if sharing then sharing.again() end end)
		follow_target()
		return follow(on_disk.at_of(reach, settings), "look.json", function()
			look.again()
			follow_target()
		end)
	end
	local stop
	stop = follow(on_disk.at_of(reach, (settings:match("^(.*)/"))), "everything", function()
		if not stop or sys.files.kind(settings) ~= "dir" then return end
		stop()
		stop = nil
		look.again()
		follow_look()
	end)
end
follow_look()
sys.hear_shade(look.by_desktop)
sys.hear_stillness(function(is_still)
	person.still = is_still
	look.redress()
end)
local coloring = { languages = sys.languages, colorer = sys.colorer(function() return sys.languages end), language = sys.locale }
-- Which schemas data files have. Those that were downloaded are kept in the cache.
local schema_files = require("data.schemas")
local schema_list, schemas_kept = nil, (sys.own_path("cache") or state) .. "/schemas"
local function kept_schema(address) return schemas_kept .. "/" .. hash.hex(hash.sha256(address)) .. ".json" end
local function read_local_schema(path)
	-- Never a device or a pipe, which a file from somebody else could name.
	local held, why = sys.files.hold(path, true)
	if not held then return nil, why end
	local about, text = held.status(), nil
	if not about or about.kind ~= "file" then why = "it isn't an ordinary file" elseif about.size > schema_files.MOST_BYTES then why = "it's too large" else text, why = sys.files.read_file(held.path) end
	held.close()
	return text, why
end
local fetch_schema = sys.network and require("data.schema_fetching")({ to = sys.network.to, secure = sys.network.secure, tools = sys.network.tools, most_bytes = schema_files.MOST_BYTES })
	or function(_, _, _, told) told(nil, "downloading isn't supported on this system") end
local known_schemas = schema_files.new({ settings = look.schemas, home = home, read_local = read_local_schema, fetch = fetch_schema, list = function()
	if not schema_list then
		local packed = sys.files.read_file(root .. "/data/schemas/schemastore.txt.gz")
		schema_list = packed and require("inflate")(sys.memory).decompress(packed)
	end
	return schema_list
end, kept = function(address) return (sys.files.read_file(kept_schema(address))) end, keep = function(address, text)
	local ok, why = sys.files.make_private(schemas_kept)
	if ok then ok, why = sys.replace_file(kept_schema(address), text) end
	return not ok and "Can't keep the schema: " .. tostring(why) or nil
end })
local data_schemas = { known = known_schemas, path_of = on_disk.path_of, follow = look.follow, allow = look.allow_site, choose = function(path, address) return look.set_schema(schema_files.pattern_of(path), address) end, is_chosen = function(path)
	for _, one in ipairs(look.schemas().files) do if one.pattern == schema_files.pattern_of(path) then return true end end
	return false
end }
local ways = {
	require("everything.ways.folder")({ blank = blank, search = require("everything.finding_in_files")({ search = require("everything.file_search").new({ tools = { now_ms = sys.now_ms, wake = sys.wake }, folder = disk.at }), coloring = coloring }), draw_table = function(first, small)
		local grid = require("ui.grid").new({ tools = { now_ms = sys.now_ms, wake = sys.wake }, table = first, is_small = true })
		return require("ui.grid_shown").new(grid, { person = small.person, kept = small.kept, name = small.key, small = { size = small.size, high = small.high, round = small.seen().round.control * 0.5 }, colors = function() return small.seen().cells end })
	end }),
	require("everything.ways.picture")({ checkers = checkers_of, opener = require("everything.opening_pictures")({ open = sys.open_picture, read = sys.read_picture, png = require("draw.png_file")(sys.memory) }) }),
	require("everything.ways.table")({ tools = { now_ms = sys.now_ms, wake = sys.wake, unix_time = sys.unix_time, memory = sys.memory }, open_database = sys.open_database, path_of = on_disk.path_of, coloring = coloring, view_of = look.view }),
	require("everything.ways.data")({ now_ms = sys.now_ms, wake = sys.wake }, coloring, look.view, data_schemas),
	require("everything.ways.text")(coloring),
	require("everything.ways.unknown")(),
}

-- Sharing with other devices ---------------------------------------------------------------------------
--
-- Off until the person turns it on.
local tiles
-- What each device has done, for as long as the program runs.
local histories = {}
local function begin_shared(now, gives, device, is_private)
	local shared_folder = require("everything.shared_folder")
	histories[device] = histories[device] or shared_folder.history()
	local change = nil
	if sharings.may_change(now, gives, is_private) then
		change = { only_saves = false, trash = trash, at = disk.at, keep = now.keeps_versions and trash.add or nil }
	end
	local function limited(folder, path, only_saves)
		if change then change.only_saves = only_saves end
		return shared_folder.new({ folder = folder, path = path, history = histories[device], tools = { now_ms = sys.now_ms, wake = sys.wake }, change = change })
	end
	local path = sharings.path_of(gives)
	local kind = path and sys.files.kind(path)
	local place, name = (path or ""):match("^(.*)/([^/]+)$")
	if kind == "dir" then
		local own = limited(disk.at(path), path, false)
		return { folder = own.folder, name = name or "/", can_change = change ~= nil, removing = own.removing, removed = own.removed }
	end
	if kind == "file" and name then
		place = place == "" and "/" or place
		local own = limited(require("folders.single")(disk.at(place), name), place, true)
		return { folder = own.folder, can_change = change ~= nil, name = "Shared", shows = require("everything.thing").in_folder(reach, "", name) }
	end
	return nil, (name or "What was shared") .. " isn't there anymore."
end
-- By where the sources are, as several versions can be installed.
local script_path = (sys.own_directory("cache") or state) .. "/page-" .. hash.hex(hash.sha256(sys.files.realpath(root) or root)):sub(1, 16) .. ".js"
local function prepare(told)
	sys.network.program("/bin/sh", { root .. "/page/app", script_path }, { "PATH=" .. (os.getenv("PATH") or "/usr/bin:/bin"), "LC_ALL=C" }).open(function(stream, trouble)
		if not stream then return told("The web page can't be built: " .. tostring(trouble)) end
		stream:watch(function()
			local text, why = stream:read(65536)
			if text then return end
			stream:close()
			-- After an error, an older page is still there, which might not fit.
			told(why ~= "closed" and "The web page can't be built: " .. tostring(why) or nil)
		end)
	end)
end
local function serve(now, bases, devices, keep)
	local script = sys.files.read_file(script_path)
	if not script then return nil, "The web page couldn't be built." end
	local tools = { now_ms = sys.now_ms, wake = sys.wake }
	tiles = tiles or require("picture.making_tiles").new({ tools = tools, open_picture = sys.open_picture, written = require("picture.written").new({ tools = tools, write_jpeg = require("picture.jpeg_file")(sys.memory), write_png = require("draw.png_file")(sys.memory) }) })
	return require("everything.web_page").serve({ web = sys.web, port = now.port, places = now.listen, bases = bases, devices = devices, keep = keep, begin = function(gives, device, is_private) return begin_shared(now, gives, device, is_private) end, search = function(one) return require("everything.searched")(tools, looking.new({ tools = tools, reach = reach, types = types, roots = function() return { one } end })) end, tiles = tiles, script = script,
		look = function() return (sys.files.read_file(look_path)) end })
end
local sharing_path, devices_path = settings .. "/sharing.json", state .. "/devices.json"
local function write_sharing(text)
	local there, why = sys.files.make_private(settings)
	if not there then return false, "Can't create " .. settings .. ": " .. tostring(why) end
	-- A link stays one.
	local ok, trouble = sys.replace_file(sys.files.realpath(sharing_path) or sharing_path, text)
	return ok == true, trouble and "Can't save sharing.json: " .. trouble or ""
end
sharing = sharings.new({ read = function() return shipped.shares and (sys.files.read_file(sharing_path)) or nil end, write = write_sharing, read_devices = function() return (sys.files.read_file(devices_path)) end, write_devices = function(text)
	local ok, trouble = sys.replace_file(devices_path, text)
	if not ok then log("Can't save which devices are connected: " .. tostring(trouble)) end
end, prepare = prepare, serve = function(now, bases, devices, keep) return serve(now, bases, devices, keep) end, addresses = sys.addresses, log = log })
-- The file is there, so that it can be opened.
local function keep_sharing()
	if sys.files.kind(sharing_path) then return true, "" end
	return write_sharing(sharings.written(sharing.settings()))
end

-- Another lens (lens.lens) is another line here.
local lenses = { require("lens.kinds.magnifier"), require("lens.kinds.fisheye"), require("lens.kinds.glass"), require("lens.kinds.gravity") }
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

local endings = shipped.opens
for _, one in ipairs(sys.languages) do if #one.endings > 0 then endings = endings .. " " .. table.concat(one.endings, " ") end end

program = require("everything.program").new({ open_with = sys.open_with and sys.open_with(endings), reach = reach, types = types, ways = ways, windows = windows, person = person, journal = journal, unix_time = sys.unix_time, follow = follow, now_ms = sys.now_ms, wake = sys.wake, log = log,
	present = function(bound)
		return require("everything.desktop_presentation")({ windows = windows, person = person, bindings = bound, hands = shipped.hands, beside = shipped.beside, tools = tools, blurs = look.blurs, now_ms = sys.now_ms, log = log, picture_of = function(list, w, h, scale)
			local surface = require("draw.raster").new(sys.memory, w, h)
			list:replay(surface, 0, 0, scale, sys.glyphs)
			return surface
		end })
	end,
	share = shipped.shares and function(path, bound)
		return require("everything.sharing_window").open({ sharing = sharing, shown = sys.files.shown, is_folder = function(which) return sys.files.kind(which) == "dir" end, has_home = function(which) return which == "/" or (home .. "/"):sub(1, #which + 1) == which .. "/" end, open_settings = function()
			local ok, why = keep_sharing()
			if ok then program.asked({ sys.files.realpath(sharing_path) or sharing_path }) else program.say(why) end
		end, memory = sys.memory, seen = function() return look.seen(nil, nil) end, bindings = bound, windows = windows, person = person, log = log }, path)
	end or nil,
	smalls = require("everything.smalls")({ reach = reach, types = types, ways = ways, side = function() return SMALL end, most_bytes = MOST_FOR_SMALL, follow = follow }),
	shipped = { people = people, bindings = keys, slots = shipped.slots, layout = around.all[shipped.around], blank = blank }, look = look, look_file = look_file, applied = function(path) return (path == look_path or path == sys.files.realpath(look_path)) and look.applied or nil end,
	trash = trash, shown = sys.files.shown, file_with = file_with, own = own, home = home, clock = clock_now, date_text = date_text, kind = sys.files.kind, read_file = sys.files.read_file, is_file = function(path) return sys.files.kind(path) == "file" end,
	folder = disk.at, find = function(roots) return looking.new({ tools = { now_ms = sys.now_ms, wake = sys.wake }, reach = reach, types = types, roots = roots }) end })

local page
if on_web then
	local path = assert(sys.files.written(on_web), "no folder can be called that")
	assert(sys.files.kind(path), path .. " doesn't exist")
	prepare(function(why)
		if not why then page, why = serve({ is_on = true, listen = { sharings.HERE }, port = 0, addresses = {}, changes_without_encryption = false, keeps_versions = true }, {}, {}, function() end) end
		if not page then return log(tostring(why)) end
		io.stdout:write(page:invite(sharings.gives(path, on_web_changes == true)), "\n")
		io.stdout:flush()
	end)
end

-- A mistake in one place isn't to close all windows: what is shown goes on from where it was. Only one that comes again and again ends the program, as it can't go on (so many in so many ms).
local MOST_FAULTS, WITHIN_MS = 5, 2000
local faults, is_started = {}, false
local ok, was_shown
repeat
	ok, was_shown = xpcall(function()
		if not is_started then
			is_started = true
			-- Before the start, so that the search window isn't opened beside it.
			hear_asked(true)
			program.start()
		end
		-- A thing is looked at before it has a window, and while there is none, nobody else waits for what comes.
		repeat
			windows:run()
			if program.is_opening() then sys.wait(100)
			-- Others can go on looking at what is shared.
			elseif (sharing.handing() or sharing.is_preparing()) and not program.is_ending() and not windows:is_open() then sys.wait(-1) end
		until not windows:is_open() and not program.is_opening() and (program.is_ending() or not (sharing.handing() or sharing.is_preparing()))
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
sharing.stop()
if page then page:stop() end
disk.close()
free()
if not ok and was_shown ~= INTERRUPTED then error(was_shown, 0) end
