-- Starts the program, and hands it what it uses of the computer. This is the only file of it that has the computer, and that knows which impls there are.
--
--   bin/everything           opens finding, if it runs already: something for a key of the desktop
--   bin/everything PATH...   opens files and folders, in the instance that runs already if there is one. Also file:// addresses; what comes after "--" is always a path
--   bin/everything drop=FILE opens what was dropped on another program, such as the shell that draws the desktop, as everything.handed_over describes it; drop=- reads it from the input. If the program doesn't run yet, that
--                            starts it as a program of its own and ends at once, so that it doesn't end with whoever called it
--   bin/everything show=shelf  opens the shelf (docs/shelf.md): something for a key of the desktop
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
local shows --: is(shows, Optional(String))
-- `do ID [ARGUMENTS]` is an action for the running program, or for this one (asked.action_in reads it each time: this function has no local left for it).
for _, one in ipairs((select(3, require("everything.asked").action_in(arg)))) do
	local where = not is_path and one:match("^state=(.+)$")
	local shares = not is_path and one:match("^web=(.+)$")
	local changes = not is_path and one:match("^change=(.+)$")
	local from = not is_path and one:match("^drop=(.+)$")
	local show = not is_path and one:match("^show=(.*)$")
	if where then state = where
	elseif show then
		if show ~= "shelf" then
			log("Can't show " .. show .. ". There is only show=shelf.")
			os.exit(1)
		end
		shows = show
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
		log("There is no option " .. one .. ". Usage: everything [drop=FILE] [show=shelf] [state=DIR] [web=PATH] [change=PATH] [--] [PATH...], or everything do ACTION [ARGUMENTS as a JSON object]")
		os.exit(1)
	else named[#named + 1] = one end
end
do
	local action = require("everything.asked").action_in(arg)
	if action and not action:find("^[%w_.]+$") then
		log("Usage: everything do ACTION [ARGUMENTS as a JSON object]. A file that is called “do” is opened with: everything -- do")
		os.exit(1)
	end
end
-- If the program runs already, a start only passes on what to open, or calls up finding. That is done with the C library alone: loading all that a program with windows needs
-- takes about six times as long. In the same order as below: what to open is written before the other is told. The folder is the one that the system has for the state.
local is_passed = false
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
		local action, action_args = asks.action_in(arg)
		if action then is_passed = asking.put_action(action, action_args, token) == true
		elseif #wanted > 0 or token and not dropped and not shows then is_passed = asking.put(wanted, token) == true end
		if dropped and asking.put_given(dropped, token) then dropped, is_passed = nil, true end
		if shows and asking.put_shown(shows, token) then shows, is_passed = nil, true end
		if (is_passed or #wanted == 0 and not token and not dropped and not action) and require("linux.calling")(few.c, few.memory, "everything " .. directory) then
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
local sys = dofile(root .. "/lua/computer.lua")({ root = root, app_id = "everything", name = "everything", log = log, libraries = { "tls", "rows" }, index_keeping = "everything/index_start.lua" })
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
if shows then
	local ok, trouble = asked.put_shown(shows, token)
	if not ok then log("Can't pass on what to show: " .. tostring(trouble)) end
end
-- Here no instance runs: it would have been told above.
if is_handed and jit.os == "Linux" and #named == 0 and not own_state and not on_web and os.execute(("setsid -f '%s' </dev/null >/dev/null 2>&1"):format((sys.files.realpath(source .. "/bin/everything") or source .. "/bin/everything"):gsub("'", "'\\''"))) == 0 then os.exit(0) end
if asks.action_in(arg) and not is_passed then
	local ok, trouble = asked.put_action(asks.action_in(arg) or "", (select(2, asks.action_in(arg))), token)
	if not ok then log("Can't pass on what to do: " .. tostring(trouble)) end
elseif (#wanted > 0 or token and not shows) and not is_passed then
	local ok, trouble = asked.put(wanted, token)
	if not ok then log("Can't pass on what to open: " .. tostring(trouble)) end
end

local program, sharing, indexes, windows
-- done: called when the actions that were asked for allow other windows to open.
local function hear_asked(is_start, done)
	-- The same can have been asked for twice, such as by a start that failed.
	local paths, by, is_given, is_in, is_shown, acts = {}, nil, false, {}, false, {}
	for _, one in ipairs(asked.take()) do
		acts[#acts + 1] = one.action
		for _, path in ipairs(one.paths) do
			if not is_in[path] then paths[#paths + 1], is_in[path] = path, true end
		end
		by = one.token or by
		if one.shown then is_shown = true end
		if one.given then
			is_given = true
			local it, trouble = require("everything.handed_over").read(one.given, function(fn) sys.wake(fn, sys.now_ms()) end)
			if it then program.dropped(it.given, it.spot) else program.say("Can't open what was dropped: " .. tostring(trouble)) end
		end
	end
	if is_shown then program.show_shelf(by) end
	if #paths > 0 or not is_start and not is_given and not is_shown and #acts == 0 then program.asked(paths, by) end
	local function go(i)
		local one = acts[i]
		if not one then return done() end
		program.act(one.id, one.args, function() go(i + 1) end)
	end
	go(1)
end
-- Until the program is there, what is asked for waits in its folder.
local free, why = sys.only_one("everything " .. state, function() if program then hear_asked(false, function() end) end end)
if not free then
	if why ~= "it runs already" then log(why) end
	os.exit(why == "it runs already" and #not_there == 0 and 0 or 1)
end

local sharings = require("everything.sharing")
local described, hash = require("web.described"), require("web.hash")
local around, days, looking, on_disk, shipped, zones = require("everything.around"), require("times.days"), require("everything.looking"), require("everything.disk"), require("everything.shipped"), require("times.zones")
-- How large pictures in lists are (device pixels: 8 lines of text on a screen of 200 %), and of how large files (bytes).
local SMALL, MOST_FOR_SMALL = 320, 64 * 2 ^ 20
-- What the program saves for itself. So much may wait in memory before long texts wait instead (bytes).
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
local disk = sys.disk_folders()
local trash = sys.trash(disk.at)
-- What reads files that have files in them (docs/archives.md), in the order in which they're tried. Those that the system's libarchive reads are only there where the system gives one.
local packed_tools = { now_ms = sys.now_ms, wake = sys.wake, unix_time = sys.unix_time, memory = sys.memory }
local inside_formats = { require("files.formats.zip")(packed_tools), require("files.formats.tar")(packed_tools), require("files.formats.gzip")(packed_tools), require("files.formats.asar")(packed_tools) }
if sys.libarchive then
	local with_library = { tools = packed_tools, libarchive = sys.libarchive }
	for _, name in ipairs({ "7z", "RAR" }) do inside_formats[#inside_formats + 1] = require("files.formats.solid")(with_library, name) end
	for _, name in ipairs({ "xz", "zstd", "bzip2" }) do inside_formats[#inside_formats + 1] = require("files.formats.packed")(with_library, name) end
end
local opener = require("everything.opening")({ at = disk.at, kind = function(path) return sys.files.kind(path) end, home = home, tools = { now_ms = sys.now_ms, wake = sys.wake }, formats = inside_formats })
local notations = require("colors.notation")
local copying = require("everything.copies")
local stores_at = state .. "/stores"
local keeper, why_no_store
if sys.files.make_private(stores_at) then keeper, why_no_store = sys.open_store(stores_at .. "/everything") else why_no_store = "can't create " .. stores_at end
if not keeper then log("The clipboard history is only kept until the program ends: " .. tostring(why_no_store)) end
local tools_ = { now_ms = sys.now_ms, wake = sys.wake }
local clipboard_rules = require("clipboard.rules")
local json = require("web.json")
local NONE = { is_on = false, rules = {}, other_programs = false, most_format_bytes = 0, most_bytes = 0 }
local first_rules = assert(clipboard_rules.read(json.read_any(shipped.clipboard).fields, NONE))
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
local shelf_folder = require("everything.shelf_folder").new({ history = history, folder_at = disk.at, path_of = on_disk.path_of, tools = tools_ })
begins[require("everything.shelf").PLACE] = function(side) return require("folders.folder_carried").Folder(side).write(shelf_folder.folder, require("everything.shelf").PLACE) end
-- What an address can lead to: with more here, other kinds of things are there.
local types = described.with({}, { require("folders.folder_types"), require("files.file_types"), require("everything.opener_types") })

-- Where things go that aren't put into a folder, and what is removed ------------------------------------

local function made(path)
	local ok, trouble = sys.files.make_private(path)
	if not ok then return nil, "Can't create " .. path .. ": " .. tostring(trouble) end
	return path
end
local function own() return made(assert(sys.own_path("data")) .. "/things") end
-- Things that have no place yet, such as a picture of the screen: with the state, as they're unsaved changes of nothing (docs/capture.md).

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
local lists = require("everything.listed_here")({ disk = disk, reached = reached, reach = reach, types = types, path_of = on_disk.path_of })
-- Pictures that are only seen in part have no file, and other programs want one. By their content, so that the same one is there once. After a week nobody needs one any more (seconds).
local given, KEPT_FOR = sys.own_directory("cache"), 7 * 86400
given = given and made(given .. "/given")
-- With all in it, as what was unpacked for another program can be a folder (docs/archives.md). Links aren't followed.
local function remove_given(path)
	for _, each in ipairs(sys.files.list(path) or {}) do
		local own = path .. "/" .. each.name
		local there = sys.files.status(own)
		if there and there.kind == "dir" then remove_given(own) else sys.files.remove(own) end
	end
	sys.files.remove_dir(path)
end
for _, one in ipairs(given and sys.files.list(given) or {}) do
	local own = given .. "/" .. one.name
	local there = sys.files.status(own)
	if there and there.kind == "dir" and there.mtime < sys.unix_time() - KEPT_FOR then remove_given(own) end
end
local function file_with(name, content)
	local place = given and made(given .. "/" .. hash.hex(hash.sha256(content)):sub(1, 24))
	local path = place and place .. "/" .. name:gsub("/", " ")
	local there = path and sys.files.status(path)
	if not path or not (there and there.size == #content or sys.replace_file(path, content, true)) then return nil end
	return path
end
local follow = require("everything.following").new({ reach = reach, path_of = on_disk.path_of, at_path = function(path) return on_disk.folder_at(reach, path) end, now_ms = sys.now_ms, wake = sys.wake })
local lettered, choices, persons = {}, require("text.font_choice"), require("ui.person")
-- For what the system has no font for, or if it's chosen.
local shipped_face = assert(sys.fonts.face(root .. "/data/fonts/MPLUS1p-Regular.ttf"))
-- The fonts for each choice that was made, false for those that there would be anyway.
local chosen_fonts = {}
local function fonts_for(choice, letters)
	local key = (letters or "") .. "\0" .. choices.key(choice)
	if chosen_fonts[key] == nil then chosen_fonts[key] = sys.fonts.chosen(choice, letters, shipped_face) or false end
	return chosen_fonts[key] or nil
end
local function letters_of(letters)
	if lettered[letters] == nil then
		local choice = choices.none()
		choice.family = letters == "fixed" and "monospace" or letters
		lettered[letters] = fonts_for(choice, letters == "fixed" and letters or nil) or false
	end
	return lettered[letters] or nil
end
local fonts = assert(letters_of("sans-serif"))
-- The name of the font without a setting.
local function usual_font(is_code)
	local name = is_code and "monospace" or "sans-serif"
	return sys.fonts.preferred_face({ name }, nil, nil) and name or sys.fonts.family(shipped_face)
end
-- What can be chosen as a font: first those that the system's settings (fontconfig) have for the general names, and the program's own.
local font_choices
local function font_families()
	if font_choices then return font_choices end
	local shipped_name = sys.fonts.family(shipped_face)
	font_choices = {}
	for _, name in ipairs({ "sans-serif", "serif", "monospace" }) do
		local face = sys.fonts.preferred_face({ name }, nil, nil)
		if face then font_choices[#font_choices + 1] = { name = name, label = name .. " (" .. sys.fonts.family(face) .. ")", is_fixed = name == "monospace", is_general = true } end
	end
	font_choices[#font_choices + 1] = { name = shipped_name, label = shipped_name .. " (built-in)", is_fixed = false, is_general = true }
	for _, one in ipairs(sys.fonts.families()) do
		if one.name ~= shipped_name then font_choices[#font_choices + 1] = { name = one.name, label = one.name, is_fixed = one.is_fixed, is_general = false } end
	end
	return font_choices
end
local is_still_now, all_persons = false, setmetatable({}, { __mode = "k" })
-- Whoever reads text with the fonts of a look, whatever it currently says.
local function person_of(seen)
	local new = persons.new(fonts, 1, false, nil, letters_of, function(letters)
		local look_now = seen()
		local choice = look_now[letters == "fixed" and "code_font" or "font"]
		return choice and { fonts = fonts_for(choice, letters), size = choice.size or 1 } or nil
	end)
	new.still, all_persons[new] = is_still_now, true
	return new
end
local look
local person = person_of(function() return look.seen(nil, nil) end)
local bus = sys.accessibility_bus()
local copies
windows = require("ui.window").new(sys, bus and require("ui.atspi").new(bus, "Everything"), function(offered) return copies and copies.heard(offered) or offered end)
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

-- The settings ---------------------------------------------------------------------------------------
--
-- One file for the person to read and change (docs/settings.md). It's made when they first change something, or open it. Only this part opens it.
local own_settings, settings_before, settings_described = require("everything.settings"), require("everything.settings_before"), require("everything.settings_described")
local settings_at = assert(sys.own_path("settings"))
local settings_path = settings_at .. "/" .. own_settings.NAME
local function tell(why)
	log(why)
	if program then program.say(why) end
end
-- Where it's written: what a link leads to, if that can be; not one that Home Manager has put there, where what is changed would be gone with the next switch. Nor a file that somebody has made read-only, which could be replaced.
local function settings_target()
	local is_link = sys.files.is_link(settings_path)
	if not is_link and not sys.files.kind(settings_path) then return settings_path, nil end
	local target = sys.files.realpath(settings_path)
	if target and sys.files.can_write(target) and sys.files.can_write((target:match("^(.*)/"))) then return target, nil end
	return nil, own_settings.NAME .. (is_link and " is a link to " .. tostring(target or sys.files.read_link(settings_path)) .. ", which is read-only" or " is read-only") .. ". Changes apply and are kept, but not in this file."
end
-- What was in several files before is taken over once. They stay as they are.
local taken_over
if not sys.files.kind(settings_path) and not sys.files.is_link(settings_path) then
	local files, faults = {}, {}
	for _, name in ipairs({ "look", "clipboard", "sharing", "indexing", "notebooks" }) do
		local path = settings_at .. "/" .. name .. ".json"
		local text = saving.read(sys.files.realpath(path) or path)
		if text and text:find("%S") then
			files[name] = json.read_any(text)
			if not files[name] then faults[#faults + 1] = name .. ".json, which isn't valid JSON" end
		end
	end
	files.open = json.read_any(saving.read(state .. "/open.json") or "")
	-- A change of look.json that wasn't written yet.
	local held = files.open and files.open.is == "object" and files.open.fields.look
	held = type(held) == "table" and held.is == "object" and held.fields.held
	if type(held) == "string" and json.read_any(held) then files.look = json.read_any(held) end
	local fields = settings_before.all(files, json.read_any(shipped.clipboard).fields.rules, settings_described.holds, faults)
	table.sort(faults)
	local missing = #faults > 0 and "Not taken over: " .. table.concat(faults, "; ") .. "." or ""
	if next(fields) then
		local text, why = own_settings.text_of(fields)
		if not text then log("The settings of earlier versions can't be taken over: " .. tostring(why))
		else
			local ok, trouble = sys.files.make_private(settings_at)
			if ok then ok, trouble = sys.replace_file(settings_path, text) end
			-- Then it's tried again with the first change.
			if not ok then log("Can't save " .. settings_path .. ": " .. tostring(trouble)) end
			taken_over = text
		end
	end
	if taken_over then missing = "All settings are in " .. own_settings.NAME .. " now. The previous settings files are unchanged, but no longer used. " .. missing end
	if missing ~= "" then
		log(missing)
		-- Beside a window, once there is one.
		sys.wake(function() if program then program.say(missing) end end, sys.now_ms() + 3000)
	end
end
local card_ids, command_ids = {}, {}
for _, card in ipairs(sys.graphics and sys.graphics.list() or {}) do if card.id ~= "" then card_ids[#card_ids + 1] = card.id end end
do
	local known = {}
	for _, list in ipairs({ shipped.bindings, require("ui.text_commands").bindings }) do for _, one in ipairs(list) do
		if not known[one.id] then command_ids[#command_ids + 1] = one.id end
		known[one.id] = true
	end end
	table.sort(command_ids)
end
local settings = own_settings.new({ others = { appearance = true, default_view = true, json_schemas = true, web_access = true, model_limits = true }, now = settings_before.now, problem = function()
	local _, why = settings_target()
	return why
end, description = { type = settings_described.type({ "folder", "picture", "film", "model", "data", "text", "unknown" }, card_ids, command_ids), names = {}, opens = { "appearance", "appearance/default" }, has_all = true, holds = function(names)
	return look and look.holds(names) or settings_described.holds(names)
end, note = function(names, said) return look and look.note(names, said) end },
	now_ms = sys.now_ms, wake = sys.wake, told = tell, read = function() return saving.read(sys.files.realpath(settings_path) or settings_path) or taken_over end, write = function(bytes, done)
		local target, no = settings_target()
		if not target then return done(false, no) end
		local there, why = sys.files.make_private(settings_at)
		if not there then return done(false, "Can't create " .. settings_at .. ": " .. tostring(why)) end
		saving.replace(target, bytes, function(ok, trouble)
			if ok then taken_over = nil end
			done(ok, trouble and "Can't save " .. own_settings.NAME .. ": " .. trouble or "")
		end)
	end })
-- Its path without links; it's created if necessary. Or nil and why.
local function settings_file()
	settings.flush()
	if not sys.files.kind(settings_path) then
		local ok, why = sys.files.make_private(settings_at)
		if ok then ok, why = sys.replace_file(settings_path, taken_over or "", true) end
		if not ok then return nil, "Can't save " .. own_settings.NAME .. ": " .. tostring(why) end
		settings.again()
	end
	return sys.files.realpath(settings_path) or settings_path, ""
end
local function open_settings()
	local path, why = settings_file()
	if path then program.asked({ path }) else program.say(why) end
end
look = require("everything.look").new({ first = shipped.look, settings = settings, usual_font = usual_font, told = tell })
local function own_partials()
	local layers = look.own()
	local partials = { layers.all, layers.light, layers.dark }
	for _, all in ipairs({ layers.types, layers.things }) do for _, one in pairs(all) do partials[#partials + 1] = one end end
	return partials
end
local backgrounds = require("everything.checking_backgrounds").new({ read = sys.read_picture, home = home, told = function(text, why)
	log(text .. " " .. why)
	if program then program.say(text) end
end })
-- Which fonts and background pictures of the settings can't be used is told once they have stayed the same for a moment, as a name may still be typed.
local NAMES_SETTLED_MS = 1500
local fonts_told, names_changed_at = {}, 0
local function check_names()
	if sys.now_ms() < names_changed_at + NAMES_SETTLED_MS - 5 then return end
	local wrong, new, partials = {}, {}, own_partials()
	backgrounds.check_all(partials)
	for _, one in ipairs(partials) do
		for _, choice in pairs({ font = one.font, fixed = one.code_font }) do
			local _, faults = sys.fonts.chosen(choice, choice == one.code_font and "fixed" or nil, shipped_face)
			for _, why in ipairs(faults) do
				if not wrong[why] and not fonts_told[why] then new[#new + 1] = why end
				wrong[why] = true
			end
		end
	end
	fonts_told = wrong
	if #new > 0 then
		table.sort(new)
		local text = "Font settings: " .. table.concat(new, "; ") .. ". The next font in the order is used."
		log(text)
		if program then program.say(text) end
	end
end
local function names_changed()
	names_changed_at = sys.now_ms()
	sys.wake(check_names, names_changed_at + NAMES_SETTLED_MS)
end
look.follow(names_changed)
names_changed()
if sys.graphics then
	local function card_changed()
		sys.graphics.choose(look.own().graphics_card or "none", function(why)
			log(why)
			if program then program.say(why) end
		end)
	end
	look.follow(card_changed)
	card_changed()
end
-- The clipboard of the desktop, once it's open; nil: there is none that programs without focus can use.
local desktop
-- Whether that is the one of XWayland, which only runs for it on some desktops.
local is_x11 = false
local function watch_desktop(is_start)
	if desktop or not copies or not sys.clipboards or not own_rules.is_on then return end
	desktop = sys.clipboards.open(false)
	if not desktop and own_rules.other_programs then
		desktop = sys.clipboards.open(true)
		is_x11 = desktop ~= nil
	end
	if desktop then copies.watch(desktop, is_start == true) end
end
settings.add(function(fields)
	local own = fields.clipboard_history
	local new, why = clipboard_rules.read(type(own) == "table" and own.is == "object" and own.fields or {}, first_rules)
	if not new then return { "clipboard_history: " .. tostring(why) } end
	own_rules = new
	watch_desktop(false)
	return {}
end)
local function set_clipboard(name, value)
	local why = settings.set({ "clipboard_history", name }, value)
	if why then program.say("Can't change the clipboard settings: " .. why) end
	return not why
end
local function remember_others(is_on)
	if not set_clipboard("record_other_programs", is_on) then return end
	program.say(not is_on and "Copies from other programs are no longer remembered" or desktop and "Copies from other programs are remembered now" or "This desktop doesn't tell programs what other programs copy")
end
local function switch_clipboard(is_on) set_clipboard("enabled", is_on) end
-- For how long what is copied now is kept, as far as the rules don't depend on what it is.
local function days_kept()
	local rule = clipboard_rules.decide(own_rules)(clipboard_rules.properties({ types = {}, origin = own_rules.other_programs and clipboard_rules.ANOTHER or clipboard_rules.THIS, program = nil, is_secret = false, is_encrypted = false, is_removable = false, hour = 0 }))
	return keeper and rule and rule.remember == "on disk" and rule.days or nil
end
local function leave_out(id, is_so)
	local own, all = settings.fields().clipboard_history, {}
	local before = type(own) == "table" and own.is == "object" and own.fields.excluded_programs
	for _, one in ipairs(type(before) == "table" and before.is == "list" and before.items or {}) do if type(one) ~= "string" or one:lower() ~= id:lower() then all[#all + 1] = one end end
	if is_so then all[#all + 1] = id end
	if not set_clipboard("excluded_programs", #all > 0 and { is = "list", items = all } or nil) then return end
	if not is_so and clipboard_rules.leaves_out(own_rules, id) then return program.say("A rule in " .. own_settings.NAME .. " excludes this program. Change it there.") end
	local name = sys.clipboards.name_of(id)
	program.say(is_so and "Copies from " .. name .. " are no longer remembered" or "Copies from " .. name .. " are remembered again")
end
-- It can be a link, or be in a linked folder, and it doesn't have to be there yet.
require("everything.following_files").new({ files = sys.files, follow = follow, at_of = function(path) return on_disk.folder_at(reach, path) end })(settings_path, settings.again)
sys.hear_shade(look.by_desktop)
sys.hear_stillness(function(is_still)
	is_still_now = is_still
	for one in pairs(all_persons) do one.still = is_still end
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
local function listed_schemas()
	if not schema_list then
		local packed = sys.files.read_file(root .. "/data/schemas/schemastore.txt.gz")
		schema_list = packed and require("inflate")(sys.memory).decompress(packed)
	end
	return schema_list
end
local function read_kept_schema(address) return saving.read(kept_schema(address)) end
local loading = sys.network and require("everything.web_loading").new({ network = sys.network, settings = function() return look.own().web_access end, change = look.change_web_access, files = sys.files, saving = saving, unix_time = sys.unix_time, log = log, state = state, cache = sys.own_path("cache"),
	path_of = on_disk.path_of, place_of = sys.place_of, read_picture = sys.read_picture })
local known_schemas = schema_files.new({ settings = look.schemas, may = loading and loading.may_schema or function() return false end, home = home, read_local = read_local_schema, fetch = fetch_schema, list = listed_schemas, kept = read_kept_schema, keep = function(address, text)
	local ok, why = sys.files.make_private(schemas_kept)
	if not ok then return "Can't keep the schema: " .. tostring(why) end
	saving.replace(kept_schema(address), text, function(_, trouble) if trouble then log("Can't keep the schema: " .. trouble) end end)
end })
local data_schemas = { known = known_schemas, path_of = on_disk.path_of, follow = look.follow, allow = loading and loading.allow_schema or function() return "This program was started without the network." end, choose = function(path, address) return look.set_schema(schema_files.pattern_of(path), address) end, is_chosen = function(path)
	for _, one in ipairs(look.schemas().files) do if one.pattern == schema_files.pattern_of(path) then return true end end
	return false
end }
-- Files with the name of a film and an ending of subtitles, also with something in between, such as a language.
local SUBTITLES = { srt = true, ass = true, ssa = true, vtt = true }
local function subtitles_beside(path)
	local folder, name = path:match("^(.*)/([^/]*)$")
	local stem, out = name and name:match("^(.+)%.[^.]*$"), {}
	if not stem then return out end
	for _, one in ipairs(sys.files.list(folder == "" and "/" or folder) or {}) do
		local ending = one.name:sub(1, #stem + 1) == stem .. "." and one.name:match("%.([^.]+)$")
		if ending and one.name ~= name and SUBTITLES[ending:lower()] then out[#out + 1] = { path = folder .. "/" .. one.name, name = one.name, tag = one.name:sub(#stem + 2, -#ending - 2) } end
	end
	table.sort(out, function(a, b) return a.name < b.name end)
	return out
end
local metadata = require("picture.metadata.reading").new({ memory = sys.memory, open = sys.open_picture, chunk = require("draw.png_chunk")(sys.memory) })
local cropping = require("picture.crop_file").new({ memory = sys.memory, reading = metadata, now_ms = sys.now_ms, wake = sys.wake, quality = function() return look.own().jpeg_quality end })
-- Without the size of the interface: a picture has its own.
local function letters(size) return { fonts = person.style(16).fonts, size = size } end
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
local function pixels_of(shapes, area) return require("drawings.drawn").pixels(sys.memory, sys.glyphs, shapes, { x = area.x, y = area.y, w = area.width, h = area.height }, letters) end
local data_way = require("everything.ways.data")({ now_ms = sys.now_ms, wake = sys.wake }, coloring, look.view, data_schemas, font_families)
-- A file that a model names: only below the folder of the model's file, also where links lead.
local function model_path_beside(path, names)
	local folder = path:match("^(.*)/[^/]*$") or ""
	local real_folder, real = sys.files.realpath(folder == "" and "/" or folder), sys.files.realpath(folder .. "/" .. table.concat(names, "/"))
	if not real_folder or not real or real:sub(1, #real_folder + 1) ~= (real_folder == "/" and "/" or real_folder .. "/") then return nil end
	return real
end
-- How many bytes of a file beside a model are read at once.
local MODEL_PIECE = 4 * 2 ^ 20
local function model_beside(path, names, into, done)
	local real = model_path_beside(path, names)
	if not real then return done("it isn't in the model's folder") end
	local file = sys.files.open(real)
	if not file then return done("it can't be opened") end
	-- In pieces, between which everything else gets its turn: the file can be large and on a slow disk.
	local at, size = 0, into:size()
	local function go_on()
		local count = math.min(MODEL_PIECE, size - at)
		local got = count > 0 and file:fill(into:part(at, count)) or 0
		at = at + count
		if got ~= count or at >= size then
			file:close()
			return done(got ~= count and "it's shorter than the model says" or nil)
		end
		sys.wake(go_on, 0)
	end
	go_on()
end
local model_card, read_model = sys.model_card, sys.read_model
-- What model_limits of the settings says, or what is usual.
local function model_limit(name, usual)
	local limits = look.own().model_limits
	return limits and limits[name] or usual
end
local function limit_models()
	if sys.limit_models then sys.limit_models(model_limit("max_reader_memory_mebibytes", 512) * 2 ^ 20, model_limit("max_read_seconds", 20) * 1000) end
end
limit_models()
look.follow(limit_models)
local model_opening = model_card and read_model and require("model.opening")({ memory = sys.memory, wake = sys.wake,
	read = function(path, done) read_model({ path = path, bytes = nil }, done) end, beside = model_beside, path_beside = model_path_beside,
	picture = function(from, done)
		local side = math.floor(model_limit("max_texture_size_pixels", 2048))
		sys.read_picture(from, { fit = { width = side, height = side } }, done)
	end,
	drawer = require("model.card_drawer")({ memory = sys.memory, card = model_card, wake = sys.wake, now_ms = sys.now_ms,
		most_bytes = function() return model_limit("max_geometry_mebibytes", 256) * 2 ^ 20 end, longest_ms = function() return model_limit("max_draw_seconds_per_frame", 10) * 1000 end,
		most_textures = function() return model_limit("max_texture_memory_mebibytes", 256) * 2 ^ 20 end }) })
local model_way = model_opening and require("everything.ways.model").new({ now_ms = sys.now_ms, opener = require("everything.opening_models")({ path_of = on_disk.path_of, opening = model_opening, set_of = function(path) return look.seen("model", path).model end }) })
local text_way = require("everything.ways.text")(coloring, nil, require("everything.text_place"))
local ways = {
	require("everything.ways.folder")({ blank = blank, search = require("everything.finding_in_files")({ search = require("everything.file_search").new({ most_bytes = require("everything.open_text").MOST_BYTES, tools = { now_ms = sys.now_ms, wake = sys.wake }, folder = disk.at, index = function(path) return indexes and indexes.place(path) end }), coloring = coloring }), draw_table = function(first, small)
		local grid = require("ui.grid").new({ tools = { now_ms = sys.now_ms, wake = sys.wake }, table = first, is_small = true })
		return require("ui.grid_shown").new(grid, { person = small.person, kept = small.kept, name = small.key, small = { size = small.size, high = small.high, round = small.seen().round.control * 0.5 }, colors = function() return small.seen().cells end })
	end }),
	require("everything.ways.picture")({ checkers = checkers_of, opener = require("everything.opening_pictures")({ open = sys.open_picture, read = sys.read_picture, png = require("draw.png_file")(sys.memory), reading = metadata, cropping = cropping, pixels = pixels_of, memory = sys.memory, home = home, unreadable = backgrounds.check }), draw = function(wanted)
		return require("drawings.tools").new({ plane = wanted.plane, origin = wanted.origin, shapes = wanted.shapes, edit = wanted.edit, size = wanted.size, say = wanted.say, ask = wanted.ask, pick_color = wanted.pick_color, saved = wanted.saved, style = letters, palette = shipped.palette })
	end }),
	require("everything.ways.film")({ open = sys.open_film, play = sys.play_film, memory = sys.memory, takes_planes = sys.graphics and sys.graphics.draws, path_of = on_disk.path_of, beside = subtitles_beside, small = function(from, side, told)
		sys.read_picture(from, { fit = { width = side, height = side } }, function(image) told(image) end)
	end }),
	require("everything.ways.table")({ tools = { now_ms = sys.now_ms, wake = sys.wake, unix_time = sys.unix_time, memory = sys.memory }, open_database = sys.open_database, path_of = on_disk.path_of, coloring = coloring, view_of = look.view }),
	data_way,
	require("everything.ways.metadata")({ reading = metadata, data = data_way }),
	require("everything.ways.link")(),
	require("everything.ways.document").new({ text = text_way, view_of = look.view, web = loading and loading.way or nil, draw = require("everything.drawn_document")({ tools = { now_ms = sys.now_ms, wake = sys.wake }, colorer = coloring.colorer, languages = function() return sys.languages end,
		path_of = on_disk.path_of, screen = function() return { w = 1920, h = 1080, density = 1 } end, web = loading and loading.drawn or nil, read_picture = function(path, fit, done)
			-- Never a device or a pipe, which a document from somebody else could name.
			local about = sys.files.status(path)
			if not about or about.kind ~= "file" then return done(nil, "It isn't there.") end
			sys.read_picture({ path = path }, { fit = fit }, done)
		end }) }),
	text_way,
	require("everything.ways.unknown")(),
}
-- After the Way for texts, so that a text isn't looked through for an archive each time it opens.
table.insert(ways, #ways, require("everything.ways.archive")({ folder = ways[1] }))
-- Before the Way for tables and data, which would show a .gltf as JSON.
if model_way then table.insert(ways, 4, model_way) end

-- Sharing with other devices ---------------------------------------------------------------------------
--
-- Off until the person turns it on.
local tiles, notebook_folders
-- What each device has done, for as long as the program runs.
local histories, made_pictures, open_models = {}, {}, {}
local model_writer = nil
local function begin_shared(now, gives, device, is_private)
	local shared_folder = require("everything.shared_folder")
	histories[device] = histories[device] or shared_folder.history()
	local change = nil
	if sharings.may_change(now, gives, is_private) then
		change = { only_saves = false, trash = trash, at = disk.at, copy = disk.copy, keep = now.keeps_versions and function(path, content, told)
			trash.add(path, content, function(new_path, why) told(not new_path and why or nil) end)
		end or nil }
	end
	local editing = require("everything.editing_pictures")
	made_pictures[device] = made_pictures[device] or editing.made()
	local function notebooks_in(outer, label, is_single)
		return function() return require("everything.shared_notebooks").of(notebook_folders(), outer, label, is_single) end
	end
	local function edits_of(shared)
		local originals = shared.originals
		return originals and editing.new({ tools = { now_ms = sys.now_ms, wake = sys.wake }, open = sys.open_picture, cropping = cropping, pixels = pixels_of, made = made_pictures[device], originals = originals,
			without = require("picture.metadata.removing")({ reading = metadata, open = sys.open_picture, png = require("draw.png_file")(sys.memory), cropping = cropping }) })
	end
	local function models_of(shared, is_alone)
		if not model_opening then return nil end
		local drawing_models, tools = require("everything.drawing_models"), { now_ms = sys.now_ms, wake = sys.wake }
		open_models[device] = open_models[device] or drawing_models.kept()
		model_writer = model_writer or require("picture.written").new({ tools = tools, write_jpeg = require("picture.jpeg_file")(sys.memory), write_png = require("draw.png_file")(sys.memory) })
		return drawing_models.new({ tools = tools, memory = sys.memory, opening = model_opening, written = model_writer, path_of = shared.path_of, is_alone = is_alone, kept = open_models[device], most_bytes = function() return model_limit("max_geometry_mebibytes", 256) * 2 ^ 20 end,
			page_limits = function() return { geometry_bytes = model_limit("max_web_page_geometry_mebibytes", 64) * 2 ^ 20, texture_bytes = model_limit("max_web_page_texture_memory_mebibytes", 64) * 2 ^ 20 } end,
			set_of = function(path) return look.seen("model", path).model end, opens = require("everything.ways.model").opens })
	end
	local function documents_of(shared)
		return require("everything.rendering_texts")({ tools = { now_ms = sys.now_ms, wake = sys.wake }, path_of = shared.path_of, can_change = change ~= nil,
			web = loading and { may = loading.drawn.may, get = loading.get, allow = function(path, done) loading.access.allow(path, "file", "", done) end } or nil })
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
		return { folder = own.folder, name = name or "/", notebooks = notebooks_in(path, name or "/", false), can_change = change ~= nil, files = own.files, removed = own.removed, edits = edits_of(own), models = models_of(own, false), documents = documents_of(own) }
	end
	if kind == "file" and name then
		place = place == "" and "/" or place
		local own = limited(require("folders.single")(disk.at(place), name), place, true)
		return { folder = own.folder, can_change = change ~= nil, edits = edits_of(own), models = models_of(own, true), documents = documents_of(own), name = "Shared", notebooks = notebooks_in(place, "Shared", true), shows = require("everything.thing").in_folder(reach, "", name) }
	end
	return nil, (name or "What was shared") .. " isn't there anymore."
end
-- By where the sources are, as several versions can be installed.
local script_path = (sys.own_directory("cache") or state) .. "/page-" .. hash.hex(hash.sha256(sys.files.realpath(source) or source)):sub(1, 16) .. ".js"
local function prepare(told)
	local stream, trouble = sys.build_page(script_path)
	if not stream then return told("The web page can't be built: " .. tostring(trouble)) end
	stream:watch(function()
		local text, why = stream:read(65536)
		if text == "" then return end
		stream:close()
		-- After an error, an older page is still there, which might not fit.
		told(text ~= "done" and "The web page can't be built: " .. tostring(text or why) or nil)
	end)
end
-- Sources of the search window that both this computer's own one and pages have. Each reading is loaded when a text is first read by it.
local function reading_sources()
	local searched, out = require("everything.sources"), {}
	for _, one in ipairs({ { id = "calculator", load = function() return require("readings.calculation").reading end }, { id = "units", load = function() return require("readings.units").reading end } }) do
		local said = shipped.sources[one.id]
		if said then out[#out + 1] = searched.of_reading(one.id, said.label, said.scope, one.load) end
	end
	return out
end
-- Notes are files, found as files are; no notebook is opened (everything.note_files says why). o: as everything.notes_source has it, without what it's called
local function note_sources(o)
	local out, notes, tasks, tools = {}, shipped.sources.notes, shipped.sources.tasks, { now_ms = sys.now_ms, wake = sys.wake }
	if notes then out[#out + 1] = require("everything.notes_source").new({ id = "notes", label = notes.label, scope = notes.scope, folders = o.folders, look = o.look, has_texts = o.has_texts, path_of = o.path_of, read = o.read, open = o.open }) end
	if tasks then
		local tasks_of = require("everything.note_files").tasks(tools, require("notes.day_names").clock(sys.unix_time, zone.offset_seconds), require("boards.canvas").reader(tools))
		out[#out + 1] = require("everything.task_source")({ id = "tasks", label = tasks.label, scope = tasks.scope, folders = o.folders, look = o.look, path_of = o.path_of, read = o.read, open = o.open, tasks_of = tasks_of })
	end
	return out
end
-- Search in a shared folder doesn't read metadata, because its results would tell others what is in it, such as prompts.
local function serve(now, bases, devices, keep)
	local script = sys.files.read_file(script_path)
	if not script then return nil, "The web page couldn't be built." end
	local tools = { now_ms = sys.now_ms, wake = sys.wake }
	tiles = tiles or require("picture.making_tiles").new({ tools = tools, open_picture = sys.open_picture, written = require("picture.written").new({ tools = tools, write_jpeg = require("picture.jpeg_file")(sys.memory), write_png = require("draw.png_file")(sys.memory) }) })
	return require("everything.web_page").serve({ web = sys.web, port = now.port, places = now.listen, bases = bases, devices = devices, keep = keep, begin = function(gives, device, is_private) return begin_shared(now, gives, device, is_private) end, search = function(one, shared)
		local others, places = reading_sources(), require("everything.shared_notebooks").new(tools, reach, one, shared)
		local look = looking.new({ tools = tools, reach = reach, types = types, roots = places.roots, read_properties = nil, index = function(path) return indexes.place(path) end })
		for _, source in ipairs(note_sources({ folders = places.folders, look = look, has_texts = function()
			for _, notebook in ipairs(shared()) do if notebook.path and indexes.place(notebook.path) then return true end end
			return false
		end, path_of = places.path_of, read = places.read, open = function() end })) do others[#others + 1] = source end
		return require("everything.searched")(tools, looking.new({ tools = tools, reach = reach, types = types, roots = function() return { one } end, read_properties = nil }), others)
	end, tiles = tiles, colors = require("everything.coloring_texts")(coloring.colorer, coloring.outliner, tools),
		helping = require("everything.helping_texts")(require("everything.device_helpers")(tools, { settings = look.schemas, list = listed_schemas, kept = read_kept_schema }), tools), script = script,
		look = settings.fields, background = function(path)
			if path:sub(1, 2) == "~/" then path = home .. path:sub(2) end
			local place, name = path:match("^(.*)/([^/]+)$")
			place = place == "" and "/" or place or "/"
			local shared_folder = require("everything.shared_folder")
			return shared_folder.new({ folder = require("folders.single")(disk.at(place), name or ""), path = place, history = shared_folder.history(), tools = tools, change = nil }).folder
		end })
end
-- The folders that the person named as notebooks, by path. Nothing looks for notebooks by itself.
-- journal_…: of a graph of Logseq, how it calls the pages of days (everything.note_files), read from its settings when the folder is named.
-- format: "obsidian" for Markdown files, which is what one without it is, "logseq" or "org". It's found out when the folder is named, and the person can correct it there.
local NOTEBOOK_KINDS = { obsidian = true, logseq = true, org = true }
function notebook_folders()
	local own, out = settings.fields().notebooks, {}
	for path, one in pairs(type(own) == "table" and own.is == "object" and own.fields or {}) do
		local f = type(one) == "table" and one.is == "object" and one.fields or {}
		local title, file, folder = f.journal_title_format, f.journal_file_name_format, f.journal_folder
		out[#out + 1] = { path = path, name = path:match("([^/]+)/*$") or path, kind = NOTEBOOK_KINDS[f.format] and f.format or "obsidian",
			days = type(title) == "string" and type(file) == "string" and type(folder) == "string" and { title = title, file = file, folder = folder } or nil }
	end
	table.sort(out, function(a, b) return a.path < b.path end)
	return out
end
-- A graph of Logseq has its settings in "logseq"; files of Org are told by their names, if no Markdown is beside them.
local function notebook_kind(path)
	if sys.files.kind(path .. "/logseq/config.edn") or sys.files.kind(path .. "/logseq/pages-metadata.edn") then return "logseq" end
	local has_org, has_markdown = false, false
	for _, one in ipairs(sys.files.list(path) or {}) do
		local name = one.name
		if name:lower():match("%.org$") then has_org = true elseif name:lower():match("%.md$") then has_markdown = true end
	end
	return has_org and not has_markdown and "org" or "obsidian"
end
local notebooks = { has = function(path)
	for _, one in ipairs(notebook_folders()) do if one.path == path then return true end end
	return false
end, set = function(path, is_one)
	local fields
	if is_one then
		fields = { format = notebook_kind(path) }
		if fields.format == "logseq" then
			local said = require("notes.logseq").settings(sys.files.read_file(path .. "/logseq/config.edn") or "")
			fields.journal_title_format, fields.journal_file_name_format, fields.journal_folder = said.title_format, said.file_format, said.journals
		end
	end
	return settings.set({ "notebooks", path }, fields and { is = "object", fields = fields })
end, has_texts = function(path) return indexes.place(path) ~= nil end }
local devices_path = state .. "/devices.json"
sharing = sharings.new({ settings = settings, read_devices = function() return saving.read(devices_path) end, write_devices = function(text)
	saving.replace(devices_path, text, function(ok, trouble)
		if not ok then log("Can't save which devices are connected: " .. trouble) end
	end)
end, prepare = prepare, serve = function(now, bases, devices, keep) return serve(now, bases, devices, keep) end, addresses = sys.addresses, log = log })
local indexes_at = (sys.own_path("cache") or state) .. "/indexes"
-- Its process has low priority, and is only there once a folder is indexed.
local slow_disk
do
	local text_files, open_text = require("everything.text_files"), require("everything.open_text")
	local limit = sys.most_followed()
	indexes = require("everything.indexed_folders").new({ keeps_apart = true, tools = { now_ms = sys.now_ms, wake = sys.wake, unix_time = sys.unix_time }, settings = settings,
		folder_at = function(path)
			slow_disk = slow_disk or sys.disk_folders(true)
			return slow_disk.at(path)
		end, is_folder = function(path) return sys.files.kind(path) == "dir" end, open_index = sys.open_index, place_of = function(path, directory) return sys.place_of(path, directory) end,
		prepare = function()
			local there, why = sys.files.make_private(indexes_at)
			return not there and "Can't create " .. indexes_at .. ": " .. tostring(why) or nil
		end, directory = indexes_at, list_files = function()
			local names = {}
			for i, one in ipairs(sys.files.kind(indexes_at) == "dir" and sys.files.list(indexes_at) or {}) do names[i] = one.name end
			return names
		end, remove_file = function(name) sys.files.remove(indexes_at .. "/" .. name) end, size_of = function(name)
			local there = sys.files.status(indexes_at .. "/" .. name)
			return there and there.size or 0
		end, power = sys.power(), room = function() return sys.room(indexes_at) end,
		-- Other programs need them as well: at most a quarter of what the system allows all together.
		most_followed = limit and math.min(20000, math.floor(limit / 4)) or 20000,
		read_text = function(bytes)
			if not text_files.is_text(bytes) then return nil, "binary" end
			local text = text_files.read(bytes)
			return text, text and "" or "encoded"
		end, most_searched = open_text.MOST_BYTES, read_properties = metadata.properties, log = log })
end

-- The names in searched folders that have no index, kept in memory.
local names = require("everything.known_names").new({ tools = { now_ms = sys.now_ms, wake = sys.wake, unix_time = sys.unix_time },
	-- LuaJIT's own pace is 200: the heap doubles before it's collected. A new pace counts from the end of a collection, so one is done first.
	listing = function(so)
		collectgarbage("setpause", so and 125 or 200)
		if so then collectgarbage() end
	end, titled = function(path)
		for _, one in ipairs(notebook_folders()) do if one.path == path then return require("everything.note_files").titled(one) end end
		return nil
	end })

local people, tools = {}, {}
for id, one in pairs(shipped.people) do people[id] = one end
-- Another lens (lens.lens) is another line here.
for i, kind in ipairs({ require("lens.kinds.magnifier").kind, require("lens.kinds.fisheye").kind, require("lens.kinds.glass").kind, require("lens.kinds.gravity").kind }) do
	people[kind.id] = { label = kind.label, words = kind.words, is_here = true }
	tools[i] = require("lens.over_windows")({ windows = windows, stands = sys.stands, person = person, now_ms = sys.now_ms, wake = sys.wake, log = log }, kind)
end
-- What a text can do by keys. The text runs these itself (ui.typing); here they get their labels, and show their keys.
local keys, commands = {}, require("ui.text_commands")
for _, one in ipairs(shipped.bindings) do keys[#keys + 1] = one end
for _, one in ipairs(commands.bindings) do keys[#keys + 1] = one end
for _, one in ipairs(commands.list) do if one.label then people[one.id] = { label = one.label, is_here = true } end end

copies = copying.new({ mark = "application/x-everything-copy-" .. sys.random(8):gsub(".", function(c) return ("%02x"):format(c:byte()) end), others = sys.clipboards and { is_on = function() return own_rules.other_programs end, needs_x11 = function() return desktop == nil end, uses_x11 = function() return is_x11 end, set = remember_others, name_of = sys.clipboards.name_of, leaves_out = function(id) return clipboard_rules.leaves_out(own_rules, id) end, leave_out = leave_out } or nil,
	switch = { is_on = function() return own_rules.is_on end, set = switch_clipboard, days = days_kept }, history = history, reach = reach, path_of = on_disk.path_of, shown = sys.files.shown, read_file = sys.files.read_file, file_with = function(name, content)
		local path = file_with(name, content)
		return path and require("loose.handing").address_of(path)
	end, open_list = function(list) return program.open_list(list) end, open = function(at, name) program.open(at, name) end, confirm = function(asked) program.confirm(asked) end, settings = open_settings,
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
shelf = require("everything.shelf").new({ history = history, folder = shelf_folder, reach = reach, place_of = function(path) return sys.place_of(path, state) end, kind = sys.files.kind, size = function(path)
	local there = sys.files.status(path)
	return there and there.size or 0
end, read_file = sys.files.read_file, lasts = function(path)
	if given and path:sub(1, #given + 1) == given .. "/" then return "removed" end
	for _, one in ipairs(TEMPORARY) do if path:sub(1, #one) == one then return "unsure" end end
	-- What a sandboxed program gives through the document portal is there as long as that allows it.
	return path:find("^/run/user/%d+/doc/") and "unsure" or "stays"
end, is_in_trash = trash.is_in, copies = copies.known, offered_of = copies.offered_of, file_with = function(name, content)
	local path = file_with(name, content)
	return path and require("loose.handing").address_of(path)
end, offer = function(things, verb) return require("everything.handed").offer(things, verb, on_disk.path_of, sys.files.shown, sys.files.read_file) end,
	say = function(text) program.say(text) end, later = function(fn) sys.wake(fn, sys.now_ms() + 1000) end })
end
tools[#tools + 1] = { id = "shelf", run = function() program.show_shelf(nil) end }
for _, one in ipairs(copies.tools) do tools[#tools + 1] = one end
tools[#tools + 1] = require("everything.font_shown")({ confirm = function(asked) program.confirm(asked) end, say = function(text) program.say(text) end, name_of = sys.fonts.name, shown = sys.files.shown })
local pick = require("everything.eyedropper").new({ windows = windows, person = person, stands = sys.stands, take_screens = sys.take_screens, pick_elsewhere = sys.pick_color, picture_of = picture_of, style = letters,
	colors = function() return look.seen(nil, nil).panel end, write = function(color) return notations.by_id(look.own().color_notation).write(color) end,
	now_ms = sys.now_ms, wake = sys.wake, log = log, say = function(text) program.say(text) end })
-- inside: the window that it was called from, or nil
local function copy_color(inside)
	pick(function(color, at)
		local own = at or inside
		if not color then return end
		local text = notations.by_id(look.own().color_notation).write(color)
		if own then own.copy_text("clipboard", text) end
		program.say((own and "Copied " or "") .. text)
	end)
end
tools[#tools + 1] = { id = "pick_color", run = copy_color }
if sys.capturing then tools[#tools + 1] = { id = "capture_screen", run = function() program.capture_screen() end } end
copies.restore(function(fn) windows:when_used(fn) end)
watch_desktop(true)

local endings = shipped.opens
for _, one in ipairs(sys.languages) do if #one.endings > 0 then endings = endings .. " " .. table.concat(one.endings, " ") end end

local versions = require("everything.versions").new({ source = source, root = root, id_path = state .. "/newest", files = sys.files, execute = function(line) os.execute(line) end, wake = sys.wake, now_ms = sys.now_ms, own_state = own_state })
program = require("everything.program").new({ versions = versions, stands = sys.stands, origin_of = require("everything.origins").new(sys.files), open_link = sys.open_address and function(address, told) sys.open_address(address, function(why) if why then told(why) end end) end,
	download = sys.network and require("everything.downloads")({ to = sys.network.to, secure = sys.network.secure, tools = sys.network.tools, most_bytes = 256 * 1024 * 1024 --[[ they're held in memory until they're complete ]] }), target_of = target_of, pick_color = function(got) pick(function(color) if color then got(color) end end) end, copy_color = function() copy_color(nil) end, copies = copies, places = { [copying.PLACE] = { name = "Clipboard history", empty = nil }, [require("everything.shelf").PLACE] = { name = require("everything.shelf").TITLE, empty = "Drag files, images or text here" } }, shelf = shelf, open_with = sys.open_with and sys.open_with(endings), reach = reach, types = types, ways = ways, windows = windows, person = person, person_of = person_of, journal = journal, hold_ending = sys.hold_ending, unix_time = sys.unix_time, follow = follow, now_ms = sys.now_ms, wake = sys.wake, log = log,
	present = function(bound)
		return require("everything.desktop_presentation")({ windows = windows, person = person, bindings = bound, hands = shipped.hands, beside = shipped.beside, tools = tools, blurs = look.blurs, now_ms = sys.now_ms, log = log, picture_of = picture_of })
	end,
	indexes = { folders = indexes, open = function(bound, pending)
		return require("everything.indexed_window").open({ folders = indexes, shown = sys.files.shown, bytes = require("everything.words").bytes, open_settings = open_settings, seen = function() return look.seen(nil, nil) end, bindings = bound, windows = windows, person = person, log = log }, pending)
	end },
	share = function(path, bound)
		return require("everything.sharing_window").open({ sharing = sharing, shown = sys.files.shown, is_folder = function(which) return sys.files.kind(which) == "dir" end, has_home = function(which) return which == "/" or (home .. "/"):sub(1, #which + 1) == which .. "/" end, open_settings = open_settings, memory = sys.memory, seen = function() return look.seen(nil, nil) end, bindings = bound, windows = windows, person = person, log = log }, path)
	end,
	list = lists.list, move_all = disk.move_all, smalls = require("everything.smalls")({ glance = lists.glance, reach = reach, types = types, ways = ways, side = function() return SMALL end, most_bytes = MOST_FOR_SMALL, target_of = target_of, follow_look = function(hear) return look.follow(hear) end, looked = function(one)
		-- Only a model's preview depends on settings.
		local name = one.name:lower()
		if not model_way or not (name:find("%.glb$") or name:find("%.gltf$")) then return "" end
		local how = require("everything.ways.model").opens(look.seen("model", on_disk.path_of(one.at) or one.at).model)
		local all = {}
		for i, number in ipairs(how.light) do all[i] = ("%g"):format(number) end
		return table.concat(all, " ") .. (" %g %s %g"):format(how.field or 0, how.file_camera and "camera" or "free", how.smooth or 0)
	end }),
	notebooks = notebooks,
	anywhere = (function()
		-- Starting the program again calls up the search window, which every desktop can bind a key to. Nothing is written into a desktop's settings from here.
		local command = sys.files.realpath(source .. "/bin/everything") or source .. "/bin/everything"
		local shelf_hint = "To open the shelf from anywhere, set a key for this command in your desktop's keyboard settings: " .. command .. " show=shelf"
		local hint = "To open search from anywhere, set a key for this command in your desktop's keyboard settings: " .. command
		-- Hyprland reads hyprland.lua from 0.55, and hyprland.conf no more from 0.57 (hypr.land/news/update55, update57).
		if os.getenv("HYPRLAND_INSTANCE_SIGNATURE") then
			hint = "To open search from anywhere, add a line such as this to your Hyprland configuration.\nIn hyprland.lua (Hyprland 0.55 and later): hl.bind(\"SUPER + space\", hl.dsp.exec_cmd(\"" .. command .. "\"))\nIn hyprland.conf (before 0.57): bind = SUPER, space, exec, " .. command
			shelf_hint = "To open the shelf from anywhere, add this line to your Hyprland configuration.\nIn hyprland.lua (Hyprland 0.55 and later): hl.bind(\"CTRL + ALT + S\", hl.dsp.exec_cmd(\"" .. command .. " show=shelf\"))\nIn hyprland.conf (before 0.57): bind = CTRL ALT, S, exec, " .. command .. " show=shelf"
		end
		return { keys = sys.keys, hint = hint, shelf_hint = shelf_hint }
	end)(),
	sources = (function()
		local out = reading_sources()
		do
			local tools = { now_ms = sys.now_ms, wake = sys.wake }
			local look = looking.new({ tools = tools, reach = reach, types = types, roots = function()
				local roots = {}
				for i, one in ipairs(notebook_folders()) do roots[i] = { at = on_disk.at_of(reach, one.path), name = one.name, folder = disk.at(one.path), path = one.path } end
				return roots
			end, read_properties = nil, folder_at = disk.at, index = function(path) return indexes.place(path) end, names = names, titled = true })
			local function read(folder, paths, told) return require("notes.in_folder").read(tools, disk.at(folder.path), paths, told) end
			local function open(at, title) program.open(at, title) end
			for _, one in ipairs(note_sources({ folders = notebook_folders, look = look, has_texts = function(path) return indexes.place(path) ~= nil end, path_of = on_disk.path_of, read = read, open = open })) do out[#out + 1] = one end
		end
		-- Other programs, last: for what this one has no way of its own for. Nothing of it is read or loaded before somebody types a text.
		local apps = shipped.sources.applications
		if apps and sys.applications then
			local tools = { now_ms = sys.now_ms, wake = sys.wake }
			out[#out + 1] = require("everything.application_source")({ id = "applications", label = apps.label, scope = apps.scope, tools = tools, say = function(text) program.say(text) end, load = function() return sys.applications(disk.at) end })
		end
		return out
	end)(),
	drop_draft = function(path) sys.files.remove(path) end, drafts = function() return made(state .. "/drafts") end, drafts_path = state .. "/drafts",
	-- A picture of all screens as a PNG file (docs/capture.md).
	capture_screen = sys.capturing and function(told)
		sys.capturing().take({ from = "screens", with_pointer = false }, function(taken, why)
			if not taken then return told(nil, why) end
			local image, is_resampled = require("screens.joined")(sys.memory, taken.parts)
			if not image then return told(nil, "there is no screen") end
			told(require("draw.png_file")(sys.memory)(image), nil, is_resampled and "The screens have different scales. Those that aren't the densest were enlarged to fit." or nil)
		end)
	end or nil,
	shipped = { anywhere = shipped.anywhere, sources = shipped.sources, people = people, bindings = keys, drops = shipped.drops, slots = shipped.slots, signs = shipped.signs, most_buttons = shipped.most_buttons, changes = shipped.changes, offers = shipped.offers, groups = shipped.groups, layout = around.all[shipped.around], blank = blank }, look = look, settings = settings, settings_file = settings_file, applied = function(path) return (path == settings_path or path == sys.files.realpath(settings_path)) and settings.applied or nil end,
	file_system_of = function(path)
		local there = sys.files.status(path)
		return there and there.device
	end,
	trash = trash, shown = sys.files.shown, file_with = file_with, own = own, home = home, clock = clock_now, written = require("everything.words").new({ zone = zone, unix_time = sys.unix_time }).of, date_text = date_text, kind = sys.files.kind, read_file = sys.files.read_file, is_file = function(path) return sys.files.kind(path) == "file" end,
	open_inside = opener.open_inside, given_place = function(key) return given and made(given .. "/" .. key) or nil end, room = function(path) return sys.room and sys.room(path) or nil end,
	folder = disk.at, copy = disk.copy, find = function(roots) return looking.new({ tools = { now_ms = sys.now_ms, wake = sys.wake }, reach = reach, types = types, roots = roots, read_properties = metadata.properties, folder_at = disk.at, index = function(path) return indexes.place(path) end, names = names }) end })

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
			-- An action that was asked for with the start is done before the windows of the last run come back: a picture of the screen is of what was there.
			hear_asked(true, function() program.start() end)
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
saving.finish()
-- What failed until now is part of the session: a setting that couldn't be saved, for example.
program.finish()
if desktop then desktop.close() end
if keeper then keeper.close() end
sharing.stop()
indexes.close()
if slow_disk then slow_disk.close() end
if page then page:stop() end
disk.close()
saving.finish()
free()
if versions then versions.finish() end
if not ok and was_shown ~= INTERRUPTED then error(was_shown, 0) end
