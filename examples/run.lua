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
--     scale: how much larger the text is; rtl: from right to left; FILE: where it keeps what was done and where one was,
--     else song-list or controls in $XDG_STATE_HOME/everything. Whoever deletes it starts anew. DIR: where it writes what its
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
local root = (arg[0]:match("^(.*)/[^/]*$") or ".") .. "/.."
local library = dofile(root .. "/lua/sandbox.lua").modules(root .. "/lua/")
library.install()

local function log(message) io.stderr:write(message, "\n") end
local cache_home = os.getenv("XDG_CACHE_HOME") or os.getenv("HOME") .. "/.cache"
local sys = dofile(root .. "/lua/linux.lua")({
	root = root, app_id = "org.example.Window", shm_name = "example-window",
	font_cache = cache_home .. "/example-window/fonts", log = log, libraries = arg[1] == "falling" and { "box2d" } or {},
})
local font = root .. "/data/fonts/MPLUS1p-Regular.ttf"

-- What was kept under name, and a function that keeps something else; state=FILE says where.
local function state(options, name)
	local path = options.state or (os.getenv("XDG_STATE_HOME") or os.getenv("HOME") .. "/.local/state") .. "/everything/" .. name
	local plain = require("things.plain")
	local saved, written, why
	local file = io.open(path, "rb")
	if file then
		written = file:read("*a")
		file:close()
		saved, why = plain.read(written)
		if not saved then
			-- It isn't written over, as somebody may still want to know what was in it.
			log(path .. " can't be read, so nothing will be kept: " .. why)
			path = nil
		end
	end
	return saved, function(value)
		local text = plain.write(value)
		if not path or text == written then return end
		local ok, error = sys.replace_file(path, text)
		if ok then written = text else log("what was done can't be kept: " .. error) end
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

-- LuaJIT's own error at Ctrl+C.
local INTERRUPTED = "interrupted!"
-- Does act, then finish, also if it was interrupted, which is a way to end it and no error, or failed.
local function until_ended(act, finish)
	local ok, why = xpcall(act, function(why)
		why = tostring(why)
		return why:sub(-#INTERRUPTED) == INTERRUPTED and INTERRUPTED or debug.traceback(why, 2)
	end)
	finish()
	if not ok and why ~= INTERRUPTED then error(why, 0) end
end

-- Until the last one is closed, or Ctrl+C.
local function run(windows) until_ended(function() windows:run() end, function() end) end

-- What was done in browsers is saved so long after (ms).
local SAVED_AFTER = 1000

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
-- stamp, saved } as for web.server; gives: what whoever is connected can do, as a sentence. Optional: person, windows: those that
-- it has already; turn(): called whenever something has happened, if there is no window -> in how many ms it has to be called again, or nil
local function hand_out(options, what)
	local port = tonumber(options.browser) or 0
	local function origins(at) return { options.address or ("http://localhost:%d"):format(at), ("http://localhost:%d"):format(at) } end
	local handing = assert(sys.web:hand_out({ name = what.name, port = port, things = what.things, stamp = what.stamp, saved = what.saved, content = what.content,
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
			sys.wait(what.turn and what.turn() or -1)
		end
	end
end

-- Has make write a page and builds what belongs to it. For browsers it lies in a directory of its own, which use(directory) is told, and
-- which is gone when that has returned the handing, what shows its link, and optional, what has to be done at the end.
-- handed: "handed=FILE:TYPE" for page/build, or "".
local function as_page(options, handed, make, use)
	local function build(before, after)
		make()
		return os.execute(before .. quoted(root .. "/page/build") .. " " .. quoted(options.page) .. " " .. handed .. after)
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

-- windows: ui.window's, or nil for none. save(): called when it's a good time for that.
local function songs_program(person, saved, windows, save)
	return library.load(root .. "/examples/songs.lua")()({ person = person, now_ms = sys.now_ms, count = 100000, saved = saved,
		open = windows and function(one)
			local ok, why = windows:open({ title = one.title, person = person, kept = one.kept, frame = one.frame, root = one.root,
				paused = save, closed = function()
					one.closed()
					save()
				end, log = log })
			if not ok then log(why) end
		end })
end

-- With the songs in it, as the other half of the program: what the pages do is done there, and what is open in them is kept with it.
local function songs_for_browsers(options)
	local pages, changes = require("example.song_pages"), require("things.changes")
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
		for name, text in pairs(pages.sheets(page)) do write(name, text) end
		local file = assert(io.open(root .. "/examples/songs_page.js", "rb"))
		write("songs_page.js", file:read("*a"))
		file:close()
	end
	as_page(options, "handed=lua/example/song_handed.lua:Handed", make, function(directory)
		local saved, keep = state(options, "song-list")
		local made = library.load(directory .. "/handed.lua")()
		local file = assert(io.open(directory .. "/stamp", "rb"))
		local stamp = file:read("*l")
		file:close()
		local person, windows, program, handing, act, noted, due
		if options.window then person, windows = person_and_windows(options, "Songs") else person = person_alone(options) end
		-- The songs, what is open, and what the line has to know so as not to do anything twice: all at once, as the parts belong together.
		local function save()
			if not handing then return end
			due = nil
			-- Only who is still let in has something that is kept.
			local there = {}
			for _, device in ipairs(handing.devices:list()) do there[device.id] = true end
			for _, place in ipairs(program.handing:places()) do
				if place ~= program.place and not there[place] then program.handing:let_out(place) end
			end
			local out = program.out()
			out.handing = handing:out()
			keep(out)
			changes.reading(noted, function()
				for _, of in ipairs({ program.songs.changes, program.handing.changes, handing.devices.changes }) do of:read("*") end
				return true
			end)
		end
		-- What was done in a browser is saved soon after.
		noted = changes.reader(function()
			due = sys.now_ms() + SAVED_AFTER
			local one = windows and windows.all[1]
			if one then one.ui.hub.kept:timers():after(SAVED_AFTER, function() if due then save() end end) end
		end)
		program = songs_program(person, saved, windows, save)
		handing, act = hand_out(options, { name = "songs", person = person, windows = windows, things = made(program.handing.handed), stamp = stamp,
			saved = saved and saved.handing, gives = "Whoever is connected sees the same songs as here, and can change them.",
			content = pages.new(program, files_in(options.page), options.rtl ~= nil), turn = function()
				if due and sys.now_ms() >= due then save() end
				return due and math.max(0, math.ceil(due - sys.now_ms()))
			end })
		-- They may come over the line before they ask for a page.
		for _, device in ipairs(handing.devices:list()) do program.handing:let_in(device.id) end
		save()
		return handing, act, save
	end)
end

local function songs(options)
	if options.browser then return songs_for_browsers(options) end
	if options.page then
		return as_page(options, "", function()
			local all, looks = songs_program(person_alone(options)), require("example.song_looks")
			local _, page = all.page(all.place, "1")
			write_pages(options, { list = page(looks.list), tiles = page(looks.tiles) }, { rows = 100, scripts = { "example/song_program.js" } })
		end)
	end
	local saved, keep = state(options, "song-list")
	local person, windows = person_and_windows(options, "Songs")
	local program
	local function save()
		local out = program.out()
		-- What devices have, for the next time that they can come.
		out.handing = saved and saved.handing
		keep(out)
	end
	program = songs_program(person, saved, windows, save)
	run(windows)
	save()
end

local function controls(options)
	local saved, keep = state(options, "controls")
	if options.page or options.browser then
		return as_page(options, "", function()
			write_pages(options, { controls = library.load(root .. "/examples/controls.lua")()({ person = person_alone(options), now_ms = sys.now_ms }).page() },
				{ rows = 200, scripts = { "example/controls_program.js" } })
		end, function()
			local content = files_in(options.page)
			content["/"] = content["/controls.html"]
			return hand_out(options, { name = "controls", things = {}, stamp = "", content = function(path) return content[path] end,
				gives = "Whoever is connected gets this page, with controls of its own. Nothing here is changed by it." })
		end)
	end
	local person, windows = person_and_windows(options, "Controls")
	local program = library.load(root .. "/examples/controls.lua")()({ person = person, now_ms = sys.now_ms, saved = saved })
	local function save() keep(program.out()) end
	local ok, why = windows:open({ title = "Controls", person = person, kept = program.kept, root = program.root, paused = save, closed = save,
		frame = require("example.frame")(person, "Controls"), log = log })
	if not ok then log(why) end
	run(windows)
	save()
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
	library.load(root .. "/examples/pictures.lua")()(sys, sys.fonts.list({ assert(sys.fonts.face(font)) }, { system = true }), { unpack(arg, 2) }, log)
elseif not arg[1] or arg[1] == "window" then
	library.load(root .. "/examples/window.lua")()(sys, sys.fonts.list({ assert(sys.fonts.face(font)) }, { system = true }), log)
else
	log("There is no example " .. arg[1] .. ", only window, songs, controls, falling, film FILE and pictures FILE...")
	os.exit(1)
end
