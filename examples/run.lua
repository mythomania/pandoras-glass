-- Starts one of the examples and hands it what it uses of the system:
--
--   bin/luajit examples/run.lua [window]
--   bin/luajit examples/run.lua songs [scale=1.5] [rtl] [state=FILE]
--     scale: how much larger the text is; rtl: from right to left; FILE: where it keeps what was done and where one was,
--     else $XDG_STATE_HOME/everything/songs. Whoever deletes it starts anew.
local root = (arg[0]:match("^(.*)/[^/]*$") or ".") .. "/.."
local library = dofile(root .. "/lua/sandbox.lua").modules(root .. "/lua/")
library.install()

local function log(message) io.stderr:write(message, "\n") end
local cache_home = os.getenv("XDG_CACHE_HOME") or os.getenv("HOME") .. "/.cache"
local sys = dofile(root .. "/lua/linux.lua")({
	root = root, app_id = "org.example.Window", shm_name = "example-window",
	font_cache = cache_home .. "/example-window/fonts", log = log,
})
local font = root .. "/data/fonts/MPLUS1p-Regular.ttf"

local function songs(options)
	local plain = require("things.plain")
	local path = options.state or (os.getenv("XDG_STATE_HOME") or os.getenv("HOME") .. "/.local/state") .. "/everything/songs"
	local saved, written = nil, nil
	local file = io.open(path, "rb")
	if file then
		written = file:read("*a")
		file:close()
		local why
		saved, why = plain.read(written)
		if not saved then
			-- It isn't written over, as somebody may still want to know what was in it.
			log(path .. " can't be read, so nothing will be kept: " .. why)
			path = nil
		end
	end
	local list = sys.fonts.list({ assert(sys.fonts.face(font)) }, { system = true })
	local person = require("ui.person").new(list, tonumber(options.scale) or 1, options.rtl ~= nil)
	local program = library.load(root .. "/examples/songs.lua")()({ person = person, now_ms = sys.now_ms, count = 100000,
		saved = saved })
	local function save()
		local text = plain.write(program.out())
		if not path or text == written then return end
		os.execute("mkdir -p '" .. path:match("^(.*)/[^/]*$"):gsub("'", "'\\''") .. "'")
		-- All of it or nothing: a reader never finds half a file.
		local new, why = io.open(path .. ".new", "wb")
		if new then
			new:write(text)
			new:close()
			new, why = os.rename(path .. ".new", path)
		end
		if new then written = text else log("what was done can't be kept: " .. why) end
	end
	local ok, why = require("ui.window").run(sys, { title = "Songs", person = person, kept = program.kept, here = program.here,
		root = program.root, paused = save, log = log })
	if not ok then
		log(why)
		os.exit(1)
	end
end

local options = {}
for i = 2, #arg do options[arg[i]:match("^[^=]*")] = arg[i]:match("=(.*)") or "" end
if arg[1] == "songs" then
	songs(options)
elseif not arg[1] or arg[1] == "window" then
	library.load(root .. "/examples/window.lua")(sys, font, log)
else
	log("There is no example " .. arg[1] .. ", only window and songs.")
	os.exit(1)
end
