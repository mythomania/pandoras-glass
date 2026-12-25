-- Starts one of the examples and hands it what it uses of the system:
--
--   bin/luajit examples/run.lua [window]
--   bin/luajit examples/run.lua songs [scale=1.5] [rtl] [state=FILE]
--   bin/luajit examples/run.lua songs page=DIR [rtl] [state=FILE]
--   bin/luajit examples/run.lua controls [the same]
--   bin/luajit examples/run.lua falling     plays sounds
--     scale: how much larger the text is; rtl: from right to left; FILE: where it keeps what was done and where one was,
--     else song-list or controls in $XDG_STATE_HOME/everything. Whoever deletes it starts anew. DIR: where it writes what its
--     first window shows as a page instead of opening it, in both looks: list.html and tiles.html, and their style sheets.
--     They show the first 200 songs and can only be looked at, as nothing in them does anything yet.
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

local function write_pages(options, saved)
	local pages, looks = require("ui.page"), require("example.song_looks")
	local list = sys.fonts.list({ assert(sys.fonts.face(font)) }, { system = true })
	local program = library.load(root .. "/examples/songs.lua")()({ person = require("ui.person").new(list, 1, options.rtl ~= nil),
		now_ms = sys.now_ms, count = 100000, saved = saved, open = function() end })
	local describe = require("example.song_page")(program.windows[1].view)
	local function write(name, text)
		local file = assert(io.open(options.page .. "/" .. name, "wb"))
		file:write(text)
		file:close()
	end
	assert(os.execute("mkdir -p '" .. options.page:gsub("'", "'\\''") .. "'") == 0, "there is no " .. options.page)
	write("base.css", pages.BASE)
	for _, name in ipairs({ "list", "tiles" }) do
		local page = describe(looks[name])
		write(name .. ".css", pages.css(page))
		write(name .. ".html", pages.html(page, { language = "en", rtl = options.rtl ~= nil, rows = 200, styles = { "base.css", name .. ".css" } }))
	end
end

local function songs(options)
	local saved, keep = state(options, "song-list")
	if options.page then return write_pages(options, saved) end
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
