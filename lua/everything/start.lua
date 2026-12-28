-- Starts the program, and hands it what it uses of the computer. This is the only file of it that has the computer, and that knows which impls there are.
--
--   bin/everything           opens finding, if it runs already: something for a key of the desktop
--   bin/everything PATH...   opens files and folders, in the instance that runs already if there is one. Also file:// addresses; what comes after "--" is always a path
--   bin/everything drop=FILE opens what was dropped on another program, such as the shell that draws the desktop, as everything.handed_over describes it; drop=- reads it from the input. If the program doesn't run yet, that
--                            starts it as a program of its own and ends at once, so that it doesn't end with whoever called it
--   bin/everything do ACTION [ARGUMENTS]  does an action that needs no window, such as shelf or capture_screen: something for a key of the desktop. ARGUMENTS: a JSON object
--                            It waits for the action and prints its result (docs/asking.md). It ends with 0: done, or the person accepted; 1: they gave up;
--                            2: they closed the window without answering; 3: the program ended first or couldn't be started; 4: the command was wrong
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
local state, on_web, on_web_changes
local dropped, is_handed = nil, false --: is(dropped, Optional(String))
local named, is_path = {}, false
-- `do ID [ARGUMENTS]` is an action for the running program, or for this one.
local action, action_args, arguments = require("everything.asked").action_in(arg)
for _, one in ipairs(arguments) do
	local where = not is_path and one:match("^state=(.+)$")
	local shares = not is_path and one:match("^web=(.+)$")
	local changes = not is_path and one:match("^change=(.+)$")
	local from = not is_path and one:match("^drop=(.+)$")
	if where then state = where
	elseif from then
		local file, trouble = io.stdin, nil
		is_handed = from == "-"
		if from ~= "-" then file, trouble = io.open(from, "rb") end
		if not file then
			log("Can't read what was dropped: " .. tostring(trouble))
			os.exit(1)
		end
		dropped = file:read("*a")
	elseif shares or changes then on_web, on_web_changes = shares or changes, changes ~= nil
	elseif one == "--" and not is_path then is_path = true
	elseif one:sub(1, 1) == "-" and not is_path then
		log("Unknown option " .. one .. "\nUsage: everything [drop=FILE] [state=DIR] [web=PATH] [change=PATH] [--] [PATH...]\n       everything do ACTION [JSON-OBJECT]")
		os.exit(1)
	else named[#named + 1] = one end
end
if action and not action:find("^[%w_.]+$") then
	log("Usage: everything do ACTION [JSON-OBJECT]\nTo open a file named “do”: everything -- do\nExit status: 0 done or accepted, 1 canceled, 2 window closed without an answer, 3 the app ended first or couldn't be started, 4 invalid command")
	os.exit(require("everything.asked").EXIT.wrong)
end
-- If the program runs already, a start only passes on what to open, or calls up finding. That is done with the C library alone: loading all that a program with windows needs
-- takes about six times as long. In the same order as below: what to open is written before the other is told. The folder is the one that the system has for the state.
local is_passed = false
-- An action is handed over with a ticket, and the start waits for its result at the program's socket (everything.starting.calling).
if jit.os == "Linux" and action and not on_web then
	local few = dofile(root .. "/lua/computer.lua")({ root = root, only_c = true, process_name = require("everything.starting.process_names").name("everything/start") })
	local file = io.open(root .. "/source", "rb")
	local from = file and file:read("*a") or root
	if file then file:close() end
	require("everything.starting.calling")({ c = few.c, memory = few.memory, source = from, log = log, exit = os.exit, environment = os.getenv, execute = os.execute, read_input = function() return io.stdin:read("*a") end, write = function(text) io.stdout:write(text) end })(action, action_args, state, arguments)
end
if jit.os == "Linux" and not state and not on_web then
	local few = dofile(root .. "/lua/computer.lua")({ root = root, only_c = true })
	local files = require("linux.files")(few.c, few.memory)
	local on_disk, join = files.on_disk(), require("path").join
	local state_home, token = os.getenv("XDG_STATE_HOME") or "", os.getenv("XDG_ACTIVATION_TOKEN")
	if state_home == "" then state_home = join(os.getenv("HOME") or "/", ".local/state") end
	if token == "" then token = nil end
	local directory = join(state_home, "everything")
	local asks = require("everything.asked")
	local wanted, not_there = asks.files_in(named, on_disk)
	if (#named == 0 or #wanted > 0) and on_disk.kind(directory) == "dir" then
		local asking = asks.new({ files = on_disk, directory = directory .. "/asked", unix_time = require("linux.processes")(few.c).unix_time, random = files.random })
		if #wanted > 0 or token and not dropped then is_passed = asking.put(wanted, token) == true end
		if dropped and asking.put_given(dropped, token) then dropped, is_passed = nil, true end
		if (is_passed or #wanted == 0 and not token and not dropped) and require("linux.calling")(few.c, few.memory, "everything " .. directory) then
			for _, one in ipairs(not_there) do log(one) end
			os.exit(#not_there == 0 and 0 or 1)
		end
	end
end
local own_state = state
-- Where this version was copied from (bin/everything), or where it is: the command that people know, and the one that is updated.
local source = root
do
	local file = io.open(root .. "/source", "rb")
	if file then
		source = file:read("*a")
		file:close()
	end
end
local sys = dofile(root .. "/lua/computer.lua")({ root = root, app_id = "everything", name = "everything", log = log, libraries = { "tls", "sqlite" }, index_keeping = "everything/index_start.lua", process_name = require("everything.starting.process_names").name("everything/start") })
local home = sys.home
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
if dropped then
	local ok, trouble = asked.put_given(dropped, token)
	if not ok then log("Can't pass on what was dropped: " .. tostring(trouble)) end
end
-- Here no instance runs: it would have been told above.
if is_handed and jit.os == "Linux" and #named == 0 and not own_state and not on_web and os.execute(("setsid -f '%s' </dev/null >/dev/null 2>&1"):format((sys.files.realpath(source .. "/bin/everything") or source .. "/bin/everything"):gsub("'", "'\\''"))) == 0 then os.exit(0) end
if action and not is_passed then
	local ok, trouble = asked.put_action(action, action_args, token, "")
	if not ok then log("Can't pass on what to do: " .. tostring(trouble)) end
elseif (#wanted > 0 or token) and not is_passed then
	local ok, trouble = asked.put(wanted, token)
	if not ok then log("Can't pass on what to open: " .. tostring(trouble)) end
end

local program, sharing, indexes, windows
-- Where a start with `do` waits for its action's result: there once this is the one instance. nil where no system gives such a place.
local answers
-- done: called when the actions that were asked for allow other windows to open.
local function hear_asked(is_start, done)
	-- The same can have been asked for twice, such as by a start that failed.
	local paths, by, is_given, is_in, acts = {}, nil, false, {}, {}
	for _, one in ipairs(asked.take()) do
		acts[#acts + 1] = one.action
		for _, path in ipairs(one.paths) do
			if not is_in[path] then paths[#paths + 1], is_in[path] = path, true end
		end
		by = one.token or by
		if one.given then
			is_given = true
			local it, trouble = require("everything.handed_over").read(one.given, function(fn) sys.wake(fn, sys.now_ms()) end)
			if it then program.dropped(it.given, it.spot) else program.say("Can't open the dropped item: " .. tostring(trouble)) end
		end
	end
	if #paths > 0 or not is_start and not is_given and #acts == 0 then program.asked(paths, by) end
	local function go(i)
		local one = acts[i]
		if not one then return done() end
		-- Where nobody waits, what went wrong is said beside a window.
		local waited = one.ticket and answers and answers.expect(one.ticket) or { input = function() return nil end, who = function() return nil end, known = function() end, gone = function() end, finish = function(status, text)
			if status == asks.EXIT.wrong then program.say(text) end
		end }
		program.act(one.id, one.args, by, waited, function() go(i + 1) end)
	end
	go(1)
end
-- Until the program is there, what is asked for waits in its folder.
local free, why = sys.only_one("everything " .. state, function() if program then hear_asked(false, function() end) end end)
if not free then
	if why ~= "it runs already" then log(why) end
	os.exit(why == "it runs already" and #not_there == 0 and 0 or 1)
end
if sys.answering then
	assert(sys.files.make_private(state .. "/asked"))
	answers = require("everything.starting.answers")({ serve = sys.answering, path = state .. "/asked/answer.socket", wake = sys.wake, now_ms = sys.now_ms, log = log, read_input = require("everything.starting.asking")({ sys = sys, directory = state .. "/asked" }).read_input, who_of = require("everything.starting.asking")({ sys = sys, directory = state .. "/asked" }).who_of })
end

local described = require("web.described")
local around, days, looking, on_disk, shipped, zones = require("everything.around"), require("times.days"), require("everything.looking"), require("everything.disk"), require("everything.shipped"), require("times.zones")
-- How large pictures in lists are (device pixels: 8 lines of text on a screen of 200 %), and of how large files (bytes).
local SMALL, MOST_FOR_SMALL = 320, 64 * 2 ^ 20
-- What the program saves for itself. So much may wait in memory before long texts wait instead (bytes).
require("everything.starting.kept").before(sys.files, state, log)
local saving, MOST_WAITING = sys.saving(), 8 * 2 ^ 20
local journal = require("everything.journal").new({
	read = function(name) return saving.read(state .. "/" .. name) end,
	replace = function(name, bytes, done) saving.replace(state .. "/" .. name, bytes, done) end,
	begin = function(name, failed) return saving.begin(state .. "/" .. name, failed) end,
	remove = function(name) saving.remove(state .. "/" .. name) end,
	part = function(name, from, count) return saving.part(state .. "/" .. name, from, count) end,
	is_behind = function() return saving.waiting() > MOST_WAITING end,
	freed = function() if windows then windows:freed() end end,
	list = function()
		local names = {}
		for i, one in ipairs(sys.files.list(state) or {}) do names[i] = one.name end
		return names
	end,
}, log)

-- What there is ---------------------------------------------------------------------------------------
--
-- Each thing that is there from the start is a line in `begins`: what it's called in addresses, and what writes it. Only `open` is: nothing is there that nobody has opened.
-- What a folder's listing shows, for finding again what another program moved (everything.keeping), once that is there.
local met = nil
local disk = sys.disk_folders(nil, function(path, status) if met then met(path, status.device, status.number, status.born) end end)
local trash = sys.trash(disk.at)
-- Folders on other machines: made once there are settings, which have the saved ones.
local remote_places
local opener = require("everything.opening")({ place = function(address, told) return remote_places.place(address, told) end, at = disk.at, kind = function(path) return sys.files.kind(path) end, home = home, tools = { now_ms = sys.now_ms, wake = sys.wake }, formats = require("everything.starting.archives")(sys) })
local notations = require("colors.notation")
local copying = require("everything.copies")
local tools_ = { now_ms = sys.now_ms, wake = sys.wake }
local json = require("web.json")
local clock = sys.zone()
local zone = clock and zones.read("here", clock) or zones.utc
-- Beside a window, once there is one.
local function say(text) if program then program.say(text) end end
local clipboard = require("everything.starting.clipboard")({ sys = sys, log = log, state = state, zone = zone, say = say, file_name = require("everything.settings").NAME })
local history = clipboard.history
local begins = { open = function(side) return require("everything.opener_carried").Opener(side).write(opener, "open") end,
	[copying.PLACE] = function(side) return require("folders.folder_carried").Folder(side).write(require("clipboard.history_folder").folder(history, tools_), copying.PLACE) end }
-- What is at an address (everything.things_at), for whatever keeps things by their addresses; made once the addresses can be reached.
local things
-- What keeps things by their keys (everything.starting.kept), once the addresses can be reached.
local kept
-- The shelf has a file as the address that it had when it was put there; where that file is by now is asked each time the shelf is read.
local shelf_folder = require("everything.shelf_folder").new({ history = history, folder_at = disk.at, path_of = on_disk.path_of, now = function(path) return kept and kept.on_disk.now_at(path) end, find = function(at, told) things.find(at, told) end, tools = tools_ })
begins[require("everything.shelf").PLACE] = function(side) return require("folders.folder_carried").Folder(side).write(shelf_folder.folder, require("everything.shelf").PLACE) end
-- What an address can lead to: with more here, other kinds of things are there.
local types = described.with({}, { require("folders.folder_types"), require("files.file_types"), require("everything.opener_types"), require("running.program_rows_types"), require("schedules.service_rows_types"), require("sounds.sound_graph_types"), require("sounds.connection_keeper_types"), require("everything.sound_rows_types"), require("everything.history_rows_types"), require("files.trashed_types"), require("everything.search_rows_types"), require("software.software_rows_types"), require("disks.drive_rows_types") })

-- Where things go that aren't put into a folder, and what is removed ------------------------------------

local function made(path)
	local ok, trouble = sys.files.make_private(path)
	if not ok then return nil, "Can't create " .. path .. ": " .. tostring(trouble) end
	return path
end
local function own() return made(assert(sys.own_path("data")) .. "/things") end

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
local reached = require("web.reaching").new({ begins = begins, log = log, change_key = function()
	count = count + 1
	return session .. "-" .. count
end })
local reach = require("everything.reach").here(reached, types)
-- The title that the store keeps for a thing (finding.settable_in_store), once there is a store.
local kept_title
things = require("everything.things_at").new({ reach = reach, types = types, title = function(at, told) if kept_title then kept_title(at, told) else told(nil) end end })
local lists = require("everything.listed_here")({ disk = disk, reached = reached, reach = reach, types = types, path_of = on_disk.path_of })
local given = require("everything.starting.given_files")({ sys = sys })
local follow = require("everything.following").new({ reach = reach, path_of = on_disk.path_of, at_path = function(path) return on_disk.folder_at(reach, path) end, now_ms = sys.now_ms, wake = sys.wake })
kept = require("everything.starting.kept").new({ sys = sys, state = state, saving = saving, reach = reach, follow = follow, log = log })
met = kept.on_disk.met
local fonts = require("everything.starting.fonts")({ sys = sys, root = root })
local person_of = fonts.person_of
local look
local person = person_of(function() return look.seen(nil, nil) end)
local bus = sys.accessibility_bus()
local copies
windows = require("ui.window").new(sys, bus and require("ui.atspi").new(bus, "Everything"), function(offered) return copies and copies.heard(offered) or offered end)

-- The settings ---------------------------------------------------------------------------------------
--
-- One file for the person to read and change (docs/settings.md). It's made when they first change something, or open it. Only this part opens it.
local own_settings, declared_settings = require("everything.settings"), require("everything.declared_settings")
local settings_at = assert(sys.own_path("settings"))
local settings_path = settings_at .. "/" .. own_settings.NAME
-- early: what was wrong with the file before there were windows to say it in.
local early
local function tell(why)
	log(why)
	if program then program.say(why) else early = why end
end
-- Where it's written: what a link leads to, if that can be; not one that Home Manager has put there, where what is changed would be gone with the next switch. Nor a file that somebody has made read-only, which could be replaced.
local function settings_target()
	local is_link = sys.files.is_link(settings_path)
	if not is_link and not sys.files.kind(settings_path) then return settings_path, nil end
	local target = sys.files.realpath(settings_path)
	if target and sys.files.can_write(target) and sys.files.can_write((target:match("^(.*)/"))) then return target, nil end
	return nil, own_settings.NAME .. (is_link and " is a link to " .. tostring(target or sys.files.read_link(settings_path)) .. ", which is read-only" or " is read-only") .. ". Changes apply and are kept, but not in this file."
end
-- The names that the settings window offers where a declaration can't have them.
local known_names = { commands = {}, types = {}, graphics_cards = {} }
for _, card in ipairs(sys.graphics and sys.graphics.list() or {}) do if card.id ~= "" then table.insert(known_names.graphics_cards, { name = card.id }) end end
for i, name in ipairs({ "folder", "picture", "film", "model", "data", "text", "unknown" }) do known_names.types[i] = { name = name } end
do
	local seen = {}
	for _, list in ipairs({ shipped.bindings, require("ui.text_commands").bindings }) do for _, one in ipairs(list) do
		if not seen[one.id] then table.insert(known_names.commands, { name = one.id }) end
		seen[one.id] = true
	end end
	-- Actions without a key can get one.
	for id in pairs(shipped.people) do if not seen[id] then table.insert(known_names.commands, { name = id }) end end
	table.sort(known_names.commands, function(a, b) return a.name < b.name end)
end
local settings = own_settings.new({ problem = function()
	local _, why = settings_target()
	return why
end, description = { type = require("data.declared").type(declared_settings.read, known_names), names = {}, opens = { "appearance", "appearance/default" }, has_all = true, holds = function(names)
	return look and look.holds(names)
end, note = function(names, said) return look and look.note(names, said) end },
	now_ms = sys.now_ms, wake = sys.wake, told = tell, read = function() return saving.read(sys.files.realpath(settings_path) or settings_path) end, write = function(bytes, done)
		local target, no = settings_target()
		if not target then return done(false, no) end
		local there, why = sys.files.make_private(settings_at)
		if not there then return done(false, "Can't create " .. settings_at .. ": " .. tostring(why)) end
		saving.replace(target, bytes, function(ok, trouble)
			done(ok, trouble and "Can't save " .. own_settings.NAME .. ": " .. trouble or "")
		end)
	end })
-- Its path without links; it's created if necessary. Or nil and why.
local function settings_file()
	settings.flush()
	if not sys.files.kind(settings_path) then
		local ok, why = sys.files.make_private(settings_at)
		if ok then ok, why = sys.replace_file(settings_path, "", true) end
		if not ok then return nil, "Can't save " .. own_settings.NAME .. ": " .. tostring(why) end
		settings.again()
	end
	return sys.files.realpath(settings_path) or settings_path, ""
end
local function open_settings()
	local path, why = settings_file()
	if path then program.asked({ path }) else program.say(why) end
end
look = require("everything.look").new({ first = shipped.look, settings = settings, usual_font = fonts.usual })
-- changed: told when a machine comes or goes, once the windows are there to say it.
remote_places = require("everything.starting.remote")({ sys = sys, root = root, state = state, log = log, confirm = function(asked) program.confirm(asked) end, changed = function(server) if program then program.remote_changed(server) end end,
	settings = function() return settings end, again = function(server) if program then program.look_again(server) end end })
-- For other editors, which know settings.toml from this file (docs/settings.md). After the start, as nobody waits for it.
sys.wake(function()
	local folder = sys.own_path("cache")
	if not folder or not sys.files.make_private(folder) then return end
	local path, type_ = folder .. "/settings.schema.json", require("data.declared").type(declared_settings.read, known_names)
	local text = require("web.json").write_any(require("data.schema_of")(type_, "Everything settings"))
	if saving.read(path) ~= text then saving.replace(path, text, function(_, trouble) if trouble then log("Can't save " .. path .. ": " .. trouble) end end) end
end, sys.now_ms() + 3000)
local backgrounds = require("everything.starting.checking_names")({ sys = sys, log = log, look = look, settings = settings, home = home, shipped_face = fonts.shipped_face, say = say })
if sys.graphics then
	local function card_changed()
		sys.graphics.choose(settings.now().graphics_card.value, function(why)
			log(why)
			if program then program.say(why) end
		end)
	end
	look.follow(card_changed)
	card_changed()
end
clipboard.follow(settings)
require("everything.starting.popups")({ sys = sys, settings = settings })
-- It can be a link, or be in a linked folder, and it doesn't have to be there yet.
require("everything.following_files").new({ files = sys.files, follow = follow, at_of = function(path) return on_disk.folder_at(reach, path) end })(settings_path, settings.again)
sys.hear_shade(look.by_desktop)
sys.hear_stillness(function(is_still)
	fonts.be_still(is_still)
	look.redress()
end)
local outlined_languages
local function outlined()
	outlined_languages = outlined_languages or require("writing.outlines").languages(sys.languages)
	return outlined_languages
end
local coloring = { languages = sys.languages, colorer = sys.colorer(function() return sys.languages end), language = sys.locale, outliner = sys.colorer(outlined), outlined = outlined }
if sys.last_commit then
	-- Those of other version control systems would come after it in this list.
	local since = require("files.earlier").first({ sys.last_commit(disk.at) })
	coloring.since = { of = function(at, told)
		local path = on_disk.path_of(at)
		return path and since.follow(path, told)
	end, later = function(f) sys.wake(f, 0) end }
end
local schemas = require("everything.starting.schemas")({ sys = sys, root = root, log = log, state = state, look = look, settings = settings, saving = saving, home = home, path_of = on_disk.path_of })
local function target_of(at)
	local path = on_disk.path_of(at)
	local real = path and sys.files.realpath(path)
	return real and real ~= path and on_disk.at_of(reach, real) or at
end
local function picture_of(list, w, h, scale)
	local surface = require("draw.raster").new(sys.memory, w, h)
	list:replay(surface, 0, 0, scale, sys.glyphs)
	return surface
end
local models = require("everything.starting.models")({ sys = sys, look = look, settings = settings, path_of = on_disk.path_of })
local character_names = require("everything.character_names")({ read_file = function(path) return (sys.files.read_file(path)) end, memory = sys.memory, root = root })
-- Properties that people set (docs/properties.md). Without the store there is nowhere for those that a thing can't keep itself, so nothing is offered.
-- Searches saved as places (everything.saved_searches), kept in the same store. They search as the search window does, which the program has once it's there.
local saved_searches
-- The places that aren't folders of a disk, by address (everything.program's `places`), once the program has them.
local places_known = {}
-- What a row says of where the thing at an address is, whatever place that is: a web address itself; of what is in the trash, the trash; of a file or folder, the
-- folder that it's in; of a row of a list, the list.
local function where_is(at)
	if require("everything.links").is_web(at) then return at end
	local path = on_disk.path_of(require("everything.thing").place(at))
	if path then
		if trash.is_in(path) then return require("everything.trash_place").TITLE end
		local folder = path:match("^(.+)/[^/]+/*$") or "/"
		return folder == home and "~" or folder:sub(1, #home + 1) == home .. "/" and "~" .. folder:sub(#home + 1) or folder
	end
	local place = require("everything.thing").place_of(at)
	local named = place and places_known[place]
	return named and named.name or place or ""
end
local set_properties
if clipboard.keeper then
	local kept = require("everything.kept_places").in_store(require("finding.settable_in_store")({ store = clipboard.keeper.person, tools = tools_ }), kept.keeping, function(keys)
		kept.on_disk.hold(keys)
		kept.on_disk.sweep()
	end)
	kept_title = function(at, told)
		kept.of(at).list(function(listed) told(listed.is == "done" and require("finding.property").texts(listed.value, require("finding.property").names.title)[1] or nil) end)
	end
	-- With the actions that import bookmarks into the same store (docs/bookmarks.md).
	set_properties = require("everything.starting.bookmarks")({ files = sys.files, random = sys.random, open_database = sys.open_database, cache = sys.own_path("cache"), home = home, config = os.getenv("XDG_CONFIG_HOME"), tools = tools_,
		kept = kept, store = clipboard.keeper.person, path_of = on_disk.path_of,
		properties = require("everything.set_properties").new({ kept = kept, path_of = on_disk.path_of, at_of = function(path) return on_disk.at_of(reach, path) end, folder = disk.at,
			kinds = require("finding.kinds_in_store")({ store = clipboard.keeper.person }), find = things.find, where = where_is, today = function() return (days.parts(zones.clock(zone, sys.unix_time()))) end }) })
	set_properties.follow(function(keys) if saved_searches then saved_searches.changed(keys) end end)
end
saved_searches = clipboard.keeper and require("everything.saved_searches").new({ store = clipboard.keeper.person, tools = tools_, look = function(words, add, ended, reads, only) return program.search(words, add, ended, reads, only) end,
	in_store = set_properties and set_properties.find_kept or nil, path_of = on_disk.path_of, folder = disk.at, roots = function() return program.searched_folders() end,
	begin = function(at, listing) begins[at] = function(side) return require("everything.search_rows_carried").Listing(side).write(listing, at) end end }) or nil
local kind_of = set_properties and set_properties.kind_of or nil
local ways = require("everything.starting.ways")({ things = things, where_is = where_is, sys = sys, properties = set_properties, character_names = character_names, saving = saving, settings = settings, person = person, coloring = coloring, schemas = schemas.data, loading = schemas.loading, families = fonts.families, model_way = models.way, unreadable = backgrounds.check, home = home, path_of = on_disk.path_of, folder = disk.at,
	open = function(at, title) program.open(at, title) end, at_of_path = function(path) return on_disk.at_of(reach, path) end,
	index_of = function(path) return indexes and indexes.folders.place(path) end, shipped = shipped, wave_color = function() return look.seen(nil, nil).colors.pale end, log = log,
	run_way = require("everything.starting.running")({ sys = sys, path_of = on_disk.path_of }),
	text_help = require("everything.starting.checkers")({ sys = sys, settings = settings, languages = sys.languages, path_of = on_disk.path_of, getenv = os.getenv }),
	repositories = require("everything.starting.repositories")({ sys = sys, path_of = on_disk.path_of, getenv = os.getenv, log = log }),
	above = function(at)
		local place = (on_disk.path_of(at) or "/"):match("^(.*)/[^/]+$")
		return place and on_disk.folder_at(reach, place == "" and "/" or place)
	end, picture_of = function(list, w, h) return picture_of(list, w, h, 1) end })

-- What is searched, and what is shared -----------------------------------------------------------------

local function index_of(path) return indexes.folders.place(path) end
local function has_index(path) return index_of(path) ~= nil end
local notebooks = require("everything.starting.notebooks")({ sys = sys, settings = settings, has_index = has_index })
indexes = require("everything.starting.indexes")({ sys = sys, log = log, state = state, settings = settings, properties = ways.metadata.properties, notebook_folders = notebooks.folders,
	-- LuaJIT's own pace is 200: the heap doubles before it's collected. A new pace counts from the end of a collection, so one is done first.
	listing = function(so)
		collectgarbage("setpause", so and 125 or 200)
		if so then collectgarbage() end
	end })
local sources = require("everything.starting.search_sources")({ sys = sys, shipped = shipped, zone = zone })
local shares = require("everything.starting.sharing")({ sys = sys, character_names = character_names, log = log, state = state, source = source, home = home, saving = saving, settings = settings, look = look, reach = reach, types = types, disk = disk, trash = trash, models = models, ways = ways, coloring = coloring, schemas = schemas, sources = sources,
	notebook_folders = notebooks.folders, index_of = index_of })
sharing = shares.sharing
local people = {}
for id, one in pairs(shipped.people) do people[id] = one end
local tools, lens_names = require("everything.starting.lenses")({ sys = sys, windows = windows, person = person, settings = settings, log = log })
for id, one in pairs(lens_names) do people[id] = one end
-- What a text can do by keys. The text runs these itself (ui.typing); here they get their labels, and show their keys.
local keys, commands = {}, require("ui.text_commands")
for _, one in ipairs(shipped.bindings) do keys[#keys + 1] = one end
for _, one in ipairs(commands.bindings) do keys[#keys + 1] = one end
for _, one in ipairs(commands.list) do if one.label then people[one.id] = { label = one.label, is_here = true } end end

copies = copying.new({ mark = "application/x-everything-copy-" .. sys.random(8):gsub(".", function(c) return ("%02x"):format(c:byte()) end), others = clipboard.others, switch = clipboard.switch, history = history, reach = reach, path_of = on_disk.path_of, shown = sys.files.shown, read_file = sys.files.read_file, file_with = given.address_with, open_list = function(list) return program.open_list(list) end, open = function(at, name) program.open(at, name) end, confirm = function(asked) program.confirm(asked) end, settings = open_settings,
	say = function(text) program.say(text) end, front = function() return program.front() end, place_of = function(path) return sys.place_of(path, state) end, clear_clipboard = function() windows:clear_clipboard() end, small = function(at) return program.small(at) end,
	time_text = function(time)
		local day, hour, minute = days.parts(zones.clock(zone, time))
		local today = days.parts(zones.clock(zone, sys.unix_time()))
		local text = ("%d:%02d"):format(hour, minute)
		if day.year == today.year and day.month == today.month and day.day == today.day then return text end
		local MONTHS = { "January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December" }
		return MONTHS[day.month] .. " " .. day.day .. (day.year ~= today.year and ", " .. day.year or "") .. ", " .. text
	end, now_ms = sys.now_ms, wake = sys.wake, unix_time = sys.unix_time })
local shelf
do
-- Where files are put for a short time: other programs, or a restart, can remove them.
local TEMPORARY = { "/tmp/", "/var/tmp/", (os.getenv("TMPDIR") or "/tmp"):gsub("/*$", "/") .. "" }
shelf = require("everything.shelf").new({ keep = function(paths)
	local keys = {} --: is(keys, List(String))
	-- What isn't there is either found again by the key that it has, or was never kept.
	for _, path in ipairs(paths) do if sys.files.kind(path) then keys[#keys + 1] = kept.on_disk.key_for(path) end end
	kept.on_disk.hold(keys)
end, history = history, folder = shelf_folder, reach = reach, things = things, place_of = function(path) return sys.place_of(path, state) end, kind = sys.files.kind, size = function(path)
	local there = sys.files.status(path)
	return there and there.size or 0
end, read_file = sys.files.read_file, lasts = function(path)
	if given.holds(path) then return "removed" end
	for _, one in ipairs(TEMPORARY) do if path:sub(1, #one) == one then return "unsure" end end
	-- What a sandboxed program gives through the document portal is there as long as that allows it.
	return path:find("^/run/user/%d+/doc/") and "unsure" or "stays"
end, is_in_trash = trash.is_in, copies = copies.known, offered_of = copies.offered_of, file_with = given.address_with, offer = function(things, verb) return require("everything.handed").offer(things, verb, on_disk.path_of, sys.files.shown, sys.files.read_file) end,
	say = function(text) program.say(text) end, later = function(fn) sys.wake(fn, sys.now_ms() + 1000) end })
end
tools[#tools + 1] = { id = "shelf", run = function() program.show_shelf(nil) end }
tools[#tools + 1] = { id = "hide_all_windows", run = function() program.toggle_windows() end }
local sound_connections = require("everything.starting.sound_connections").places({ sys = sys, saving = saving, state = state, log = log, open = function(at, title) program.open(at, title) end })
local remote_search = remote_places.saved and shipped.sources.servers and require("everything.remote_source")({ id = "servers", label = shipped.sources.servers.label, scope = shipped.sources.servers.scope, saved = remote_places.saved, open = function(address, name)
	-- Only what the person asks for here logs in.
	remote_places.remote.connect(address)
	program.open(on_disk.place_at(reach, address), name)
end })
local listings = require("everything.starting.lists")({ sys = sys, sounds = sound_connections.listed, software = require("everything.starting.software")({ sys = sys, home = home, getenv = os.getenv }), trash = trash, folder = disk.at, interval_ms = function() return settings.now().live_list_interval_seconds.value * 1000 end, open = function(at, title) program.open(at, title) end, reach = reach, shipped = shipped, written = require("everything.words").new({ zone = zone, unix_time = sys.unix_time }).of,
	say = say, notify = function(text, clicked) program.notify(text, clicked) end, notifies_drives = function() return settings.now().notify_connected_drives.value end })
for at, write in pairs(listings.begins) do begins[at] = write end
-- After the windows are there: it connects to the system's bus.
if listings.watch_drives then sys.wake(listings.watch_drives, sys.now_ms() + 3000) end
for at, write in pairs(sound_connections.begins) do begins[at] = write end
-- Among the lists' actions, which also work without a window.
for _, one in ipairs(sound_connections.tools) do listings.tools[#listings.tools + 1] = one end
-- In every window's search too, as the shelf is.
for _, one in ipairs(listings.tools) do tools[#tools + 1] = one end
for _, one in ipairs(copies.tools) do tools[#tools + 1] = one end
if remote_search then
	listings.tools[#listings.tools + 1] = { id = "connect_to_server", run = function() program.open_list(remote_search.listed) end }
	tools[#tools + 1] = listings.tools[#listings.tools]
end
tools[#tools + 1] = require("everything.font_shown")({ confirm = function(asked) program.confirm(asked) end, say = function(text) program.say(text) end, name_of = sys.fonts.name, shown = sys.files.shown })
local pick = require("everything.eyedropper").new({ windows = windows, person = person, stands = sys.stands, take_screens = sys.take_screens, pick_elsewhere = sys.pick_color, picture_of = picture_of, style = ways.letters,
	colors = function() return look.seen(nil, nil).panel end, write = function(color) return notations.by_id(settings.now().color_notation.value).write(color) end,
	now_ms = sys.now_ms, wake = sys.wake, log = log, say = function(text) program.say(text) end })
-- inside: the window that it was called from, or nil
local function copy_color(inside)
	pick(function(color, at)
		local own = at or inside
		if not color then return end
		local text = notations.by_id(settings.now().color_notation.value).write(color)
		if own then own.copy_text("clipboard", text) end
		program.say((own and "Copied " or "") .. text)
	end)
end
tools[#tools + 1] = { id = "pick_color", run = copy_color }
tools[#tools + 1] = { id = "waiting", run = function() program.show_waiting() end }
if sys.capturing then tools[#tools + 1] = { id = "capture_screen", run = function() program.capture_screen() end } end
copies.restore(function(fn) windows:when_used(fn) end)
clipboard.watch(copies)

local endings = shipped.opens
for _, one in ipairs(sys.languages) do if #one.endings > 0 then endings = endings .. " " .. table.concat(one.endings, " ") end end

local versions = require("everything.versions").new({ source = source, root = root, id_path = state .. "/newest", files = sys.files, execute = function(line) os.execute(line) end, wake = sys.wake, now_ms = sys.now_ms, own_state = own_state })
program = require("everything.program").new({ history = listings.history, versions = versions, stands = sys.stands, hiding = require("everything.hiding").new({ set_hidden = sys.set_windows_hidden, stage = ways.stage, sound = function() return settings.now().sound.while_windows_hidden.value end }), origin_of = require("everything.origins").new(sys.files), open_link = sys.open_address and function(address, told) sys.open_address(address, function(why) if why then told(why) end end) end, is_gone = things.is_gone, keeping = kept.keeping,
	download = sys.network and require("everything.downloads")({ to = sys.network.to, secure = sys.network.secure, tools = sys.network.tools, most_bytes = 256 * 1024 * 1024 --[[ they're held in memory until they're complete ]] }), target_of = target_of, palette = shipped.palette, pick_color = function(got) pick(function(color) if color then got(color) end end) end, lists = listings.tools, copy_color = function() copy_color(nil) end, copies = copies, places = (function(all)
		places_known = all
		return saved_searches and saved_searches.named(all) or all
	end)(listings.named({ [copying.PLACE] = { name = "Clipboard history", empty = nil }, [require("everything.shelf").PLACE] = { name = require("everything.shelf").TITLE, empty = "Drag files, images or text here" }, [require("everything.trash_place").PLACE] = { name = require("everything.trash_place").TITLE, empty = shipped.list_empty.trash } })), shelf = shelf, properties = set_properties, conditions = function(scopes) return set_properties and set_properties.suggest(true, scopes) or require("everything.typed_conditions").plain(scopes) end, searches = saved_searches or nil, open_with = sys.open_with and sys.open_with(endings), reach = reach, types = types, ways = ways.list, windows = windows, person = person, person_of = person_of, journal = journal, hold_ending = sys.hold_ending, unix_time = sys.unix_time, follow = follow, now_ms = sys.now_ms, wake = sys.wake, log = log,
	present = function(bound)
		return require("everything.desktop_presentation")({ states = require("everything.window_states").new({ stands = sys.stands, wake = sys.wake, now_ms = sys.now_ms }), windows = windows, person = person, bindings = bound, hands = shipped.hands, beside = shipped.beside, tools = tools, blurs = look.blurs, now_ms = sys.now_ms, log = log, picture_of = picture_of, tabs_above = function() return settings.now().tabs.strip_position.value == "above_controls" end })
	end,
	indexes = { folders = indexes.folders, open = function(bound, pending)
		return require("everything.indexed_window").open({ folders = indexes.folders, shown = sys.files.shown, bytes = require("everything.words").bytes, open_settings = open_settings, seen = function() return look.seen(nil, nil) end, bindings = bound, windows = windows, person = person, log = log }, pending)
	end },
	share = function(path, bound)
		return require("everything.sharing_window").open({ sharing = sharing, shown = sys.files.shown, is_folder = function(which) return sys.files.kind(which) == "dir" end, has_home = function(which) return which == "/" or (home .. "/"):sub(1, #which + 1) == which .. "/" end, open_settings = open_settings, memory = sys.memory, seen = function() return look.seen(nil, nil) end, bindings = bound, windows = windows, person = person, log = log }, path)
	end,
	list = lists.list, measure = require("everything.starting.space")(disk), mount_image = listings.mount_image, move_all = disk.move_all, smalls = require("everything.smalls")({ kept = require("everything.starting.thumbnails")({ sys = sys, settings = settings, log = log, path_of = on_disk.path_of, ways = ways.list }), glance = lists.glance, reach = reach, types = types, ways = ways.list, side = function() return SMALL end, most_bytes = MOST_FOR_SMALL, target_of = target_of, follow_look = function(hear) return look.follow(hear) end, looked = function(one)
		-- A model's preview depends on settings, and the waveform of an audio file without a cover has the look's color (wave_color of starting.ways).
		local name = one.name:lower()
		if require("files.kinds").of(name) == "audio" then return ("%08x"):format(look.seen(nil, nil).colors.pale) end
		if not models.way or not (name:find("%.glb$") or name:find("%.gltf$") or name:find("%.vrm$")) then return "" end
		local how = require("everything.ways.model").opens(look.seen("model", on_disk.path_of(one.at) or one.at).model)
		local all = {}
		for i, number in ipairs(how.light) do all[i] = ("%g"):format(number) end
		return table.concat(all, " ") .. (" %g %s %g"):format(how.field or 0, how.file_camera and "camera" or "free", how.smooth or 0)
	end }),
	notebooks = notebooks,
	anywhere = require("everything.starting.anywhere")({ sys = sys, source = source, is_hyprland = os.getenv("HYPRLAND_INSTANCE_SIGNATURE") ~= nil }),
	sources = (function()
		local out = sources.readings()
		do
			local tools = { now_ms = sys.now_ms, wake = sys.wake }
			local look = looking.new({ tools = tools, reach = reach, types = types, roots = function()
				local roots = {}
				for i, one in ipairs(notebooks.folders()) do roots[i] = { at = on_disk.at_of(reach, one.path), name = one.name, folder = disk.at(one.path), path = one.path } end
				return roots
			end, read_properties = nil, folder_at = disk.at, index = index_of, names = indexes.names, titled = true, kind_of = kind_of })
			local function read(folder, paths, told) return require("notes.in_folder").read(tools, disk.at(folder.path), paths, told) end
			local function open(at, title) program.open(at, title) end
			for _, one in ipairs(sources.notes({ folders = notebooks.folders, look = look, has_texts = function(path) return has_index(path) end, path_of = on_disk.path_of, read = read, open = open })) do out[#out + 1] = one end
		end
		for _, one in ipairs(listings.sources) do out[#out + 1] = one end
		if saved_searches and shipped.sources.searches then out[#out + 1] = saved_searches.source("searches", shipped.sources.searches.label, shipped.sources.searches.scope, function(at, title) program.open(at, title) end) end
		if set_properties and shipped.sources.properties then out[#out + 1] = set_properties.source("properties", shipped.sources.properties.label, shipped.sources.properties.scope, function(at, title) program.open(at, title) end) end
		if remote_search then out[#out + 1] = remote_search.source end
		-- Other programs, last: for what this one has no way of its own for. Nothing of it is read or loaded before somebody types a text.
		local apps = shipped.sources.applications
		if apps and sys.applications then
			local tools = { now_ms = sys.now_ms, wake = sys.wake }
			out[#out + 1] = require("everything.application_source")({ id = "applications", label = apps.label, scope = apps.scope, tools = tools, say = function(text) program.say(text) end, load = function() return sys.applications(disk.at) end })
		end
		return out
	end)(),
	-- Things that have no place yet, such as a picture of the screen: with the state, as they're unsaved changes of nothing (docs/capture.md).
	drop_draft = function(path) sys.files.remove(path) end, drafts = function() return made(state .. "/drafts") end, drafts_path = state .. "/drafts",
	capture_screen = require("everything.starting.capture")(sys), blank_picture = require("everything.starting.asking")({ sys = sys, directory = state .. "/asked" }).blank_picture,
	write_file = function(path, bytes)
		local ok, why = sys.files.replace_file(path, bytes, false)
		return not ok and (why or "it can't be written") or nil
	end,
	-- The desktop's own notifications. Without a session bus each call fails, and nobody is told.
	notifier = jit.os == "Linux" and sys.bus and function() return require("notifications.desktop")({ now_ms = sys.now_ms, wake = sys.wake }, sys.bus("session").service("org.freedesktop.Notifications"), "Everything") end or nil,
	shipped = {
		anywhere = shipped.anywhere,
		sources = shipped.sources,
		people = people,
		bindings = keys,
		drops = shipped.drops,
		slots = shipped.slots,
		most_buttons = shipped.most_buttons,
		changes = shipped.changes,
		offers = shipped.offers,
		groups = shipped.groups,
		layout = around.all[shipped.around],
		blank = ways.blank,
	},
	remote = remote_places.places,
	look = look, licenses = source .. "/licenses", settings = settings, settings_file = settings_file, applied = function(path) return (path == settings_path or path == sys.files.realpath(settings_path)) and settings.applied or nil end,
	file_system_of = function(path)
		local there = sys.files.status(path)
		return there and there.device
	end,
	trash = trash, make_folders = function(path)
		-- From the first folder that is missing on: those above it are there.
		local missing = {}
		while path ~= "/" and path ~= "" and not sys.files.kind(path) do
			missing[#missing + 1] = path
			path = path:match("^(.+)/[^/]+$") or "/"
		end
		for i = #missing, 1, -1 do
			local ok, why = sys.files.make_dir(missing[i])
			if not ok then return why or "the folder can't be created" end
		end
		return nil
	end, shown = sys.files.shown, file_with = given.file_with, own = own, home = home, clock = clock_now, written = require("everything.words").new({ zone = zone, unix_time = sys.unix_time }).of, date_text = date_text, kind = sys.files.kind, read_file = sys.files.read_file, is_file = function(path) return sys.files.kind(path) == "file" end,
	open_place = function(address, told) return remote_places.place(address, told) end,
	open_inside = opener.open_inside, packing = require("everything.starting.packing")(sys), given_place = given.place, room = function(path) return sys.room and sys.room(path) or nil end,
	folder = disk.at, copy = disk.copy, find = function(roots) return looking.new({ tools = { now_ms = sys.now_ms, wake = sys.wake }, reach = reach, types = types, roots = roots, read_properties = ways.metadata.properties, folder_at = disk.at, index = index_of, names = indexes.names, kind_of = kind_of }) end })

local page
if on_web then
	local path = assert(sys.files.written(on_web), "no folder can be called that")
	assert(sys.files.kind(path), path .. " doesn't exist")
	shares.prepare(function(why)
		if not why then page, why = shares.serve({ is_on = true, listen = { require("everything.sharing").HERE }, port = 0, addresses = {}, changes_without_encryption = false, keeps_versions = true }, {}, {}, function() end) end
		if not page then return log(tostring(why)) end
		io.stdout:write(page:invite(require("everything.sharing").gives(path, on_web_changes == true)), "\n")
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
			-- An action that was asked for with the start is done before the windows of the last run come back: a picture of the screen is of what was there.
			hear_asked(true, function() program.start() end)
			if early then sys.wake(function() program.say(early) end, sys.now_ms() + 1000) end
		end
		-- A thing is looked at before it has a window, and while there is none, nobody else waits for what comes.
		repeat
			windows:run()
			if program.is_opening() then sys.wait(100)
			-- Others can go on looking at what is shared.
			-- Nor does it end without a window if the person wants it to stay, to be called up again.
			-- Nor while something that was copied in a window is still on the clipboard: it would be gone with the program (docs/capture.md).
			elseif (sharing.handing() or sharing.is_preparing() or program.stays() or (sys.is_lending ~= nil and sys.is_lending())) and not program.is_ending() and not windows:is_open() then sys.wait(-1) end
		until not windows:is_open() and not program.is_opening() and (program.is_ending() or not (sharing.handing() or sharing.is_preparing() or program.stays() or (sys.is_lending ~= nil and sys.is_lending())))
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
kept.on_disk.settle()
saving.finish()
-- What failed until now is part of the session: a setting that couldn't be saved, for example.
program.finish()
clipboard.close()
sharing.stop()
indexes.close()
if page then page:stop() end
remote_places.close()
disk.close()
saving.finish()
if answers then answers.stop() end
free()
if versions then versions.finish() end
if not ok and was_shown ~= INTERRUPTED then error(was_shown, 0) end
