-- Starts one of the examples and hands it what it uses of the system:
--
--   bin/luajit examples/run.lua [window]
--   bin/luajit examples/run.lua songs [scale=1.5] [rtl] [state=FILE]
--   bin/luajit examples/run.lua songs browser[=PORT] [address=ADDRESS] [window] [rtl]
--   bin/luajit examples/run.lua songs page=DIR [rtl]
--   bin/luajit examples/run.lua controls [the same]
--   bin/luajit examples/run.lua falling     plays sounds
--   bin/luajit examples/run.lua film FILE   plays a film or a sound; examples/film.lua has the keys
--   bin/luajit examples/run.lua pictures FILE...   shows a picture, or those of a folder with FOLDER/*; examples/pictures.lua has the keys
--   bin/luajit examples/run.lua scans [state=FILE] PICTURE...   scanned pages, with who is on them and what is said there. FILE is as
--     below, and the pictures are copied to FILE-contents beside it
--     scale: how much larger the text is; rtl: from right to left; FILE: the store (docs/store.md) with what was done and where one was,
--     else songs, controls or scans in $XDG_STATE_HOME/everything/stores. Whoever deletes it, with those beside it that are called the same and
--     end in -wal and -shm, starts anew. DIR: where it writes what its
--     first window shows as a page instead of opening it: controls.html, or list.html and tiles.html, and their style sheets.
--     browser: hands the page out to browsers on this machine, until it's stopped with Ctrl+C, and prints a link to it. All of them show
--     the same songs, those that a window of the songs has, and what was done and what is open in them is kept there, too: so
--     only one program at a time can have that FILE.
--     address: for a phone, which can't reach "localhost": under which address the page is reached, such as
--     https://machine.example.ts.net. Something has to stand there and hand everything on to PORT, as the page is still handed out on
--     this machine only. With Tailscale 1.52 or later:
--       tailscale serve PORT               until Ctrl+C, at the address that it prints; or in the background, also after a restart:
--       tailscale serve --bg PORT          and to end that: tailscale serve --https=443 off
--       tailscale serve --https=8443 PORT  if something else is at 443 already; the address then ends in :8443
--       tailscale serve status             shows what there is
--     All devices in that network can then reach it, but only who has a link gets in. Not "tailscale funnel": that is the whole internet.
--     window: opens a window with the link, a picture of it to scan and who is connected, instead of printing it, and the songs in
--     another; closing the last one ends it.
--     The page of the controls has the whole program with it, and nothing of that is kept. So have the songs with page=DIR.
-- DRAWS_ON in the environment: "card" or "software", as linux.system has it.
local root = (arg[0]:match("^(.*)/[^/]*$") or ".") .. "/.."
local library = dofile(root .. "/lua/sandbox.lua").modules(root .. "/lua/")
library.install()

-- LuaJIT's own error at Ctrl+C.
local INTERRUPTED = "interrupted!"
-- Whoever catches the errors of what it calls, as storing does, catches this one, too, and says it here. So it's raised again, until nobody
-- catches it.
local function log(message)
	if message:sub(-#INTERRUPTED) == INTERRUPTED then error(INTERRUPTED, 0) end
	io.stderr:write(message, "\n")
end
local sys = dofile(root .. "/lua/computer.lua")({
	root = root, app_id = "org.example.Window", draws_on = ({ card = "card", software = "software" })[os.getenv("DRAWS_ON") or ""],
	name = "example-window", log = log, libraries = arg[1] == "falling" and { "box2d" } or (arg[1] == "songs" or arg[1] == "controls" or arg[1] == "scans") and { "rows" } or {},
})
local font = root .. "/data/fonts/MPLUS1p-Regular.ttf"

-- So long after something was done in a window, what is open in it is kept (ms).
local KEPT_AFTER = 1000

-- What ui.kept gives as text, for example.own.
local function ui_texts()
	local plain = require("things.plain")
	return { write = function(saved, part) return plain.write(saved[part] or {}) end, read = function(parts)
		local saved = {}
		for _, part in ipairs({ "choices", "places", "fields", "focus", "planes" }) do
			local value = plain.read(parts[part] or "{}")
			if type(value) ~= "table" then return nil end
			saved[part] = value
		end
		return saved
	end }
end

-- A program's own store (example.own), which nothing else is told of; state=FILE says where. -> own, a function that closes it, nil, and
-- things.store's keeper; or nil, nil and why it couldn't be opened
local function own_store(options, name)
	local path = options.state
	if not path then
		local directory = (os.getenv("XDG_STATE_HOME") or os.getenv("HOME") .. "/.local/state") .. "/everything/stores"
		os.execute("mkdir -p '" .. directory:gsub("'", "'\\''") .. "'")
		path = directory .. "/" .. name
	end
	local keeper, why = sys.open_store(path)
	if not keeper then
		log("nothing that is done here will be kept: " .. why)
		return nil, nil, why
	end
	local own = require("example.own").new({ keeper = keeper, name = name, now_ms = sys.now_ms, wake = sys.wake, log = log, ui = ui_texts() })
	return own, function()
		own:close()
		local lost = keeper.close()
		if lost > 0 then log(("%d changes couldn't be stored, as something else was storing all the time"):format(lost)) end
	end, nil, keeper
end

-- save, called a while after the first time that something was done since the last one -> a function to call when something is done
local function now_and_then(save)
	local is_due = false
	local function due()
		is_due = false
		save()
	end
	return function()
		if not is_due then sys.wake(due, sys.now_ms() + KEPT_AFTER) end
		is_due = true
	end
end

local function person_and_windows(options, name)
	local list = sys.fonts.list({ assert(sys.fonts.face(font)) }, { system = true })
	local bus = sys.accessibility_bus()
	return require("ui.person").new(list, tonumber(options.scale) or 1, options.rtl ~= nil),
		require("ui.window").new(sys, bus and require("ui.atspi").new(bus, name))
end

local function person_alone(options)
	return require("ui.person").new(sys.fonts.list({ assert(sys.fonts.face(font)) }, { system = true }), 1, options.rtl ~= nil)
end

-- described: descriptions by the name that their files get. more: of pages.html, what else they have
local function write_pages(options, described, more)
	local pages = require("ui.page")
	local function write(name, text)
		local file = assert(io.open(options.page .. "/" .. name, "wb"))
		file:write(text)
		file:close()
	end
	assert(os.execute("mkdir -p '" .. options.page:gsub("'", "'\\''") .. "'") == 0, "there is no " .. options.page)
	write("base.css", pages.BASE)
	for name, page in pairs(described) do
		write(name .. ".css", pages.css(page))
		write(name .. ".html", pages.html(page, { language = "en", rtl = options.rtl ~= nil, rows = more.rows, scripts = more.scripts,
			styles = { "base.css", name .. ".css" } }))
	end
end

local function quoted(text) return "'" .. text:gsub("'", "'\\''") .. "'" end

-- Does act, then finish, also if it was interrupted, which is a way to end it and no error, or failed.
local function until_ended(act, finish)
	local ok, why = xpcall(act, function(why)
		why = tostring(why)
		return why:sub(-#INTERRUPTED) == INTERRUPTED and INTERRUPTED or debug.traceback(why, 2)
	end)
	finish()
	if not ok and why ~= INTERRUPTED then error(why, 0) end
end

local TYPES = { html = "text/html; charset=utf-8", css = "text/css; charset=utf-8", js = "text/javascript; charset=utf-8" }

-- All files in the directory, by path.
local function files_in(directory)
	local content = {}
	local found = assert(io.popen("cd " .. quoted(directory) .. " && find . -type f"))
	for path in found:lines() do
		local file = assert(io.open(directory .. "/" .. path, "rb"))
		content[path:sub(2)] = { type = TYPES[path:match("%w+$")] or "application/octet-stream", body = file:read("*a") }
		file:close()
	end
	found:close()
	return content
end

-- Hands something out -> the handing, and a function that shows the link until the last window is closed. what: { name, content, things,
-- stamp, records, is_going, devices, keep } as for web.server; gives: what whoever is connected can do, as a sentence. Optional: person, windows: those
-- that it has already
local function hand_out(options, what)
	local port = tonumber(options.browser) or 0
	local function origins(at) return { options.address or ("http://localhost:%d"):format(at), ("http://localhost:%d"):format(at) } end
	local handing = assert(sys.web:hand_out({ name = what.name, port = port, things = what.things, stamp = what.stamp, records = what.records, is_going = what.is_going, devices = what.devices, keep = what.keep, content = what.content,
		origins = origins }))
	return handing, function()
		if options.window then
			local person, windows = what.person, what.windows
			if not windows then person, windows = person_and_windows(options, "Connect a device") end
			local kept, look = require("ui.kept").new(nil), require("example.connecting_look")
			local view = require("web.connecting").new({ handing = handing, gives = what.gives,
				copy = function(text) windows:copy(text) end, timers = kept:timers(), memory = sys.memory })
			local function page()
				return { title = "Connect a device", look = look, top = {}, main = { kind = "group", key = "all", look = look.everything, children = view:things(look) } }
			end
			assert(windows:open({ title = "Connect a device", person = person, kept = kept, paused = function() end, closed = function() end, log = log,
				root = require("ui.shown").new({ person = person, kept = kept, page = page, pictures = function(which) return view:picture(which) end }),
				frame = require("example.frame")(person, "Connect a device") }))
			return windows:run()
		end
		local count
		while true do
			if #handing.devices:list() ~= count then
				count = #handing.devices:list()
				print((count == 0 and ("Open this in a browser%s within five minutes. It works once:\n  "):format(options.address and "" or " on this machine") or "For another browser:\n  ") .. handing:invite())
				io.stdout:flush()
			end
			sys.wait(-1)
		end
	end
end

-- Has make write a page and builds what belongs to it. For browsers it lies in a directory of its own, which use(directory) is told, and
-- which is gone when that has returned the handing, what shows its link, and optional, what has to be done at the end.
-- more: further arguments of page/build.
local function as_page(options, more, make, use)
	local function build(before, after)
		make()
		return os.execute(before .. quoted(root .. "/page/build") .. " " .. quoted(options.page) .. " " .. more .. after)
	end
	if not options.browser then return assert(build("", "") == 0, "page/build failed") end
	local handing, act, finish, directory
	until_ended(function()
		local made = assert(io.popen("mktemp -d"))
		directory = made:read("*l")
		made:close()
		options.page = directory .. "/page"
		-- What it needs for itself is gone with the rest. As long as this waits, only what it waits for gets Ctrl+C, and says so.
		local errors = directory .. "/errors"
		local status = build("TMPDIR=" .. quoted(directory) .. " ", " 2> " .. quoted(errors))
		if status ~= 0 then
			local file = assert(io.open(errors, "rb"))
			local why = file:read("*a")
			file:close()
			error((status % 128 == 2 or status == 130 * 256 or why:find(INTERRUPTED, 1, true)) and INTERRUPTED or why .. "page/build failed", 0)
		end
		handing, act, finish = use(directory)
	end, function()
		if directory then os.execute("rm -r " .. quoted(directory)) end
	end)
	if handing then
		until_ended(act, function()
			if finish then finish() end
			handing:stop()
		end)
	end
end

local COUNT = 100000

-- windows: ui.window's, or nil for none. own: nil if there is no store; why: why there is none -> the program,
-- and save()
local function songs_program(person, windows, own, why)
	local opened, program, songs = require("example.song_opened"), nil, nil
	local function save() if own then opened.keep_windows(own, program.out()) end end
	if own then
		songs = require("example.stored_songs").new(own, COUNT)
		local function bring()
			local from = sys.now_ms()
			-- It rests as long as it worked, so that the window has its turn.
			if songs:work(2) then sys.wake(bring, 2 * sys.now_ms() - from + 1) end
		end
		sys.wake(bring, sys.now_ms())
	end
	local used = now_and_then(save)
	program = library.load(root .. "/examples/songs.lua")()({ person = person, now_ms = sys.now_ms, songs = songs and songs:source(), count = COUNT,
		opened = own and opened.new(own), saved = own and opened.windows(own),
		storing = function() if own then return own:says() end return "Nothing that is done here will be kept: " .. why end,
		open = windows and function(one)
			local ok, problem = windows:open({ title = one.title, person = person, kept = one.kept, frame = one.frame, root = one.root,
				paused = save, used = used, closed = function()
					one.closed()
					save()
				end, log = log })
			if not ok then log(problem) end
		end })
	return program, save
end

-- With the songs in it, as the other half of the program: what the pages do is done there, and what is open in them is kept with it.
local function songs_for_browsers(options)
	local pages, files = require("example.song_pages"), nil
	-- Only the program and its style sheets. What there is to see is made for each device as it comes.
	local function make()
		assert(os.execute("mkdir -p " .. quoted(options.page)) == 0, "there is no " .. options.page)
		local function write(name, text)
			local file = assert(io.open(options.page .. "/" .. name, "wb"))
			file:write(text)
			file:close()
		end
		local program = library.load(root .. "/examples/songs.lua")()({ person = person_alone(options), now_ms = sys.now_ms, count = 1 })
		local _, page = program.page(program.place, "")
		files = pages.sheets(page)
		local file = assert(io.open(root .. "/examples/songs_page.js", "rb"))
		write("songs_page.js", file:read("*a"))
		file:close()
	end
	as_page(options, "handed=lua/example/song_handed.lua:Handed one=songs_page.js", make, function(directory)
		local made = library.load(directory .. "/handed.lua")()
		local file = assert(io.open(directory .. "/stamp", "rb"))
		local stamp = file:read("*l")
		file:close()
		for _, name in ipairs({ "songs_page.js", "songs_page.js.map" }) do
			local text = assert(io.open(options.page .. "/" .. name, "rb"))
			files[name] = text:read("*a")
			text:close()
		end
		local own, close, why = own_store(options, "songs")
		local records = own and require("example.line_records")
		-- Before anything else is changed.
		local pages_of_the_line = own and records.new(own)
		local person, windows
		if options.window then person, windows = person_and_windows(options, "Songs") else person = person_alone(options) end
		local program, save = songs_program(person, windows, own, why)
		-- Only who is let in has something that is kept.
		local function only_of(list)
			local still = { [program.place] = true }
			for _, device in ipairs(list) do still[device.id] = true end
			for _, place in ipairs(program.handing:places()) do if not still[place] then program.handing:let_out(place) end end
		end
		local devices = own and records.devices(own) or {}
		-- The last time, the program may have ended in between.
		only_of(devices)
		local handing, act = hand_out(options, { name = "songs", person = person, windows = windows, things = function(device) return made(program.handing:of(device)) end, stamp = stamp,
			records = pages_of_the_line, is_going = function() return own ~= nil and own:is_waiting() end, devices = devices, keep = function(list)
				if own then records.keep(own, list) end
				only_of(list)
			end, gives = "Whoever is connected sees the same songs as here, and can change them.",
			content = pages.new(program, require("web.files").new(files), options.rtl ~= nil) })
		return handing, act, function()
			save()
			if close then close() end
		end
	end)
end

local function songs(options)
	if options.browser then return songs_for_browsers(options) end
	if options.page then
		return as_page(options, "", function()
			local all = library.load(root .. "/examples/songs.lua")()({ person = person_alone(options), now_ms = sys.now_ms, count = COUNT })
			local looks = require("example.song_looks")
			local _, page = all.page(all.place, "1")
			write_pages(options, { list = page(looks.list), tiles = page(looks.tiles) }, { rows = 100, scripts = { "example/song_program.js" } })
		end)
	end
	local own, close, why = own_store(options, "songs")
	-- For the next time that devices can come, as it can be found out only now what of theirs was done.
	if own then require("example.line_records").new(own) end
	local person, windows = person_and_windows(options, "Songs")
	local _, save = songs_program(person, windows, own, why)
	until_ended(function() windows:run() end, function()
		save()
		if close then close() end
	end)
end

local function controls(options)
	if options.page or options.browser then
		return as_page(options, options.browser and "one=example/controls_program.js" or "", function()
			write_pages(options, { controls = library.load(root .. "/examples/controls.lua")()({ person = person_alone(options), now_ms = sys.now_ms }).page() },
				{ rows = 200, scripts = { "example/controls_program.js" } })
		end, function()
			local content = files_in(options.page)
			content["/"] = content["/controls.html"]
			return hand_out(options, { name = "controls", things = function() return {} end, stamp = "", content = function(path) return content[path] end,
				gives = "Whoever is connected gets this page, with controls of its own. Nothing here is changed by it." })
		end)
	end
	local person, windows = person_and_windows(options, "Controls")
	local own, close = own_store(options, "controls")
	local thing, saved = own and own.program.named("controls"), nil
	local ui = own and own:ui(thing)
	if ui then
		saved = { ui = ui, values = { wrap = thing.flag("wrap") == true, size = thing.text("size") or "Medium", number = thing.text("number") or "50", naming = thing.flag("naming") == true } }
	end
	local program = library.load(root .. "/examples/controls.lua")()({ person = person, now_ms = sys.now_ms, saved = saved })
	local function save()
		if not own then return end
		local out = program.out()
		own:put_ui(thing, out.ui, { kind = "controls", wrap = out.values.wrap, size = out.values.size, number = out.values.number, naming = out.values.naming })
	end
	local ok, why = windows:open({ title = "Controls", person = person, kept = program.kept, root = program.root, paused = save, used = now_and_then(save), closed = save,
		frame = require("example.frame")(person, "Controls"), log = log })
	if not ok then log(why) end
	until_ended(function() windows:run() end, function()
		save()
		if close then close() end
	end)
end

local options = {}
for i = 2, #arg do options[arg[i]:match("^[^=]*")] = arg[i]:match("=(.*)") or "" end
if options.address then
	options.address = require("web.server").origin(options.address)
	if not options.address or not tonumber(options.browser) then
		log("address= is for the name alone, such as https://machine.example.ts.net, and needs browser=PORT, so that it's known where to hand things on to.")
		os.exit(1)
	end
end
if arg[1] == "songs" then
	songs(options)
elseif arg[1] == "controls" then
	controls(options)
elseif arg[1] == "falling" then
	library.load(root .. "/examples/falling.lua")()(sys, require("c.box2d")(sys.libraries.box2d), log)
elseif arg[1] == "film" and arg[2] then
	library.load(root .. "/examples/film.lua")()(sys, sys.fonts.list({ assert(sys.fonts.face(font)) }, { system = true }), arg[2], log)
	if sys.sound.problem then log("nothing was heard: " .. sys.sound.problem) end
	sys.sound:close()
elseif arg[1] == "pictures" and arg[2] then
	local person, windows = person_and_windows({}, "Pictures")
	local program = library.load(root .. "/examples/pictures.lua")()({ person = person, memory = sys.memory, paths = { unpack(arg, 2) }, open = sys.open_picture, read = sys.read_picture,
		scale = function() return windows.all[1] and windows.all[1].win.scale or 1 end })
	local ok, why = windows:open({ title = "Pictures", person = person, kept = program.kept, root = program.root, paused = function() end, closed = program.close,
		frame = require("example.frame")(person, "Pictures"), log = log })
	if not ok then log(why) end
	until_ended(function() windows:run() end, function() end)
elseif arg[1] == "scans" and #arg > 1 then
	-- A page is known by where its picture is.
	local directory, paths = assert(io.popen("pwd")), {}
	local here = directory:read("*l")
	directory:close()
	for i = 2, #arg do
		if not arg[i]:find("^state=") then paths[#paths + 1] = arg[i]:sub(1, 1) == "/" and arg[i] or here .. "/" .. arg[i] end
	end
	local own, close, _, keeper = own_store(options, "scans")
	-- There is nothing to do with a page without one.
	if not own then os.exit(1) end
	local person, windows = person_and_windows({}, "Scans")
	local program = library.load(root .. "/examples/scans.lua")()({ person = person, keeper = keeper, own = own, paths = paths, now_ms = sys.now_ms, open = sys.open_picture })
	local ok, why = windows:open({ title = "Scans", person = person, kept = program.kept, root = program.root, paused = program.keep, used = now_and_then(program.keep), closed = program.keep,
		frame = require("example.frame")(person, "Scans"), log = log })
	if not ok then log(why) end
	until_ended(function() windows:run() end, function()
		program.keep()
		program.close()
		close()
	end)
elseif not arg[1] or arg[1] == "window" then
	library.load(root .. "/examples/window.lua")()(sys, sys.fonts.list({ assert(sys.fonts.face(font)) }, { system = true }), log)
else
	log("There is no example " .. arg[1] .. ", only window, songs, controls, falling, film FILE, pictures FILE... and scans PICTURE...")
	os.exit(1)
end
