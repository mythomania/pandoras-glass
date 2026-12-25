-- Starts one of the examples and hands it what it uses of the system:
--
--   bin/luajit examples/run.lua [window]
--   bin/luajit examples/run.lua songs [scale=1.5] [rtl] [state=FILE]
--   bin/luajit examples/run.lua songs browser[=PORT] [window] [rtl]
--   bin/luajit examples/run.lua songs page=DIR [rtl]
--   bin/luajit examples/run.lua controls [the same]
--   bin/luajit examples/run.lua falling     plays sounds
--     scale: how much larger the text is; rtl: from right to left; FILE: where it keeps what was done and where one was,
--     else song-list or controls in $XDG_STATE_HOME/everything. Whoever deletes it starts anew. DIR: where it writes what its
--     first window shows as a page instead of opening it: controls.html, or list.html and tiles.html, and their style sheets.
--     browser: hands the page out to browsers on this machine, until it's stopped with Ctrl+C, and prints a link to it.
--     window: opens a window with the link, a picture of it to scan and who is connected, instead of printing it; closing
--     that ends it.
--     The page has the whole program with it, with songs of its own; nothing is kept.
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
		os.execute("mkdir -p '" .. path:match("^(.*)/[^/]*$"):gsub("'", "'\\''") .. "'")
		-- All of it or nothing: a reader never finds half a file.
		local new, error = io.open(path .. ".new", "wb")
		if new then
			new:write(text)
			new:close()
			new, error = os.rename(path .. ".new", path)
		end
		if new then written = text else log("what was done can't be kept: " .. error) end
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

local TYPES = { html = "text/html; charset=utf-8", css = "text/css; charset=utf-8", js = "text/javascript; charset=utf-8" }

-- Hands out the page in options.page; first: the file that it begins with.
local function hand_out(options, name, first)
	local content = {}
	local found = assert(io.popen("cd " .. quoted(options.page) .. " && find . -type f"))
	for path in found:lines() do
		local file = assert(io.open(options.page .. "/" .. path, "rb"))
		content[path:sub(2)] = { type = TYPES[path:match("%w+$")] or "application/octet-stream", body = file:read("*a") }
		file:close()
	end
	found:close()
	os.execute("rm -r " .. quoted(options.page))
	content["/"] = content["/" .. first]
	local port = tonumber(options.browser) or 0
	local handing = assert(sys.web:hand_out({ name = name, port = port, things = {}, stamp = "", content = function(path) return content[path] end,
		origins = function(at) return { ("http://localhost:%d"):format(at) } end }))
	if options.window then
		local person, windows = person_and_windows(options, "Connect a device")
		local kept, look = require("ui.kept").new(nil), require("example.connecting_look")
		local view = require("web.connecting").new({ handing = handing, gives = "Whoever is connected gets this page, with songs or controls of its own. Nothing here is changed by it.",
			copy = function(text) windows:copy(text) end, timers = kept:timers(), memory = sys.memory })
		local function page()
			return { title = "Connect a device", look = look, top = {}, main = { kind = "group", key = "all", look = look.everything, children = view:things(look) } }
		end
		assert(windows:open({ title = "Connect a device", person = person, kept = kept, paused = function() end, closed = function() end, log = log,
			root = require("ui.shown").new({ person = person, kept = kept, page = page, pictures = function(which) return view:picture(which) end }),
			frame = require("example.frame")(person, "Connect a device") }))
		windows:run()
		return handing:stop()
	end
	local count
	while true do
		if #handing.devices:list() ~= count then
			count = #handing.devices:list()
			print((count == 0 and "Open this in a browser on this machine within five minutes. It works once:\n  " or "For another browser:\n  ") .. handing:invite())
			io.stdout:flush()
		end
		sys.wait(-1)
	end
end

-- Has make write a page, builds what belongs to it, and hands it out if that is wanted.
local function as_page(options, name, first, make)
	if options.browser then
		local made = assert(io.popen("mktemp -d"))
		options.page = made:read("*l")
		made:close()
	end
	make()
	assert(os.execute(quoted(root .. "/page/build") .. " " .. quoted(options.page)) == 0, "page/build failed")
	if options.browser then hand_out(options, name, first) end
end

local function songs(options)
	if options.page or options.browser then
		return as_page(options, "songs", "list.html", function()
			local all, looks = library.load(root .. "/examples/songs.lua")()({ person = person_alone(options), now_ms = sys.now_ms, count = 100000,
				open = function() end }), require("example.song_looks")
			local describe = require("example.song_page")(all.windows[1].view)
			write_pages(options, { list = describe(looks.list), tiles = describe(looks.tiles) }, { rows = 100, scripts = { "example/song_program.js" } })
		end)
	end
	local saved, keep = state(options, "song-list")
	local person, windows = person_and_windows(options, "Songs")
	local program
	local function save() keep(program.out()) end
	program = library.load(root .. "/examples/songs.lua")()({ person = person, now_ms = sys.now_ms, count = 100000, saved = saved,
		open = function(one)
			local ok, why = windows:open({ title = one.title, person = person, kept = one.kept, frame = one.frame, root = one.root,
				paused = save, closed = function()
					one.closed()
					save()
				end, log = log })
			if not ok then log(why) end
		end })
	windows:run()
	save()
end

local function controls(options)
	local saved, keep = state(options, "controls")
	if options.page or options.browser then
		return as_page(options, "controls", "controls.html", function()
			write_pages(options, { controls = library.load(root .. "/examples/controls.lua")()({ person = person_alone(options), now_ms = sys.now_ms }).page() },
				{ rows = 200, scripts = { "example/controls_program.js" } })
		end)
	end
	local person, windows = person_and_windows(options, "Controls")
	local program = library.load(root .. "/examples/controls.lua")()({ person = person, now_ms = sys.now_ms, saved = saved })
	local function save() keep(program.out()) end
	local ok, why = windows:open({ title = "Controls", person = person, kept = program.kept, root = program.root, paused = save, closed = save,
		frame = require("example.frame")(person, "Controls"), log = log })
	if not ok then log(why) end
	windows:run()
end

local options = {}
for i = 2, #arg do options[arg[i]:match("^[^=]*")] = arg[i]:match("=(.*)") or "" end
if arg[1] == "songs" then
	songs(options)
elseif arg[1] == "controls" then
	controls(options)
elseif arg[1] == "falling" then
	library.load(root .. "/examples/falling.lua")()(sys, require("c.box2d")(sys.libraries.box2d), log)
elseif not arg[1] or arg[1] == "window" then
	library.load(root .. "/examples/window.lua")()(sys, sys.fonts.list({ assert(sys.fonts.face(font)) }, { system = true }), log)
else
	log("There is no example " .. arg[1] .. ", only window, songs, controls and falling.")
	os.exit(1)
end
