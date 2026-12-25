-- Two real browsers and a window that show the songs of one program, over the line, as examples/run.lua has it (tests/songs_shared.js).
local support = ...
local files_of = require("web.files")
local pages = require("example.song_pages")
local persons = require("ui.person")
local servers = require("linux.system")
local trials = require("ui.trial")

local T = {}

-- What it takes is much less (seconds).
local LONGEST = support.LONGEST
local COUNT = 100000

local function check(kind)
	local bun = support.program("BUN", "bun")
	if not bun then support.skip("there is no bun, which drives the browsers (BUN says where it is)") end
	local browser = kind == "firefox" and support.program("FIREFOX", "firefox", "firefox-esr")
		or kind == "chromium" and support.program("CHROMIUM", "chromium", "chromium-browser", "google-chrome")
	if not browser then support.skip(("there is no %s in PATH (%s says where it is)"):format(kind, kind:upper())) end
	local log, directory = {}, support.directory()
	local sys = servers({ c = support.libc, hb = support.harfbuzz, memory = support.memory, architecture = support.architecture, getenv = function() end,
		root = support.root, app_id = "org.example.Test", shm_name = "test", log = function(message) log[#log + 1] = message end })
	local person, clock = persons.new(support.style(16).fonts, 1, false), { now = 0 }
	local program, trial, handing, port, saved = nil, nil, nil, 0, nil
	local ok, why = pcall(function()
		support.run(5, "mkdir", directory.path .. "/page")
		directory.write("page/songs_page.js", support.read(support.root .. "/examples/songs_page.js"))
		local built, said = support.run(LONGEST, support.root .. "/page/build", directory.path .. "/page", "handed=lua/example/song_handed.lua:Handed", "one=songs_page.js")
		if not built then error(said, 0) end
		local made, stamp = support.made(directory.path .. "/handed.lua"), directory.read("stamp"):match("%x+")
		local files
		local function start()
			program = support.example("songs")({ person = person, now_ms = function() return clock.now end, count = COUNT, saved = saved, open = function(one)
				trial = trials.new({ person = person, glyphs = support.glyphs(), memory = support.memory, kept = one.kept, root = one.root, w = 640, h = 480, clock = clock })
			end })
			handing = assert(sys.web:hand_out({ name = "songs", port = port, things = function(device) return made(program.handing:of(device)) end, stamp = stamp, saved = saved and saved.handing,
				origins = function(at) return { "http://songs.localhost:" .. at } end, content = pages.new(program, files, false) }))
			port = handing.port
		end
		local function out()
			local all = program.out()
			all.handing = handing:out()
			return support.through_text(all)
		end
		local _, page = support.example("songs")({ person = person, now_ms = function() return clock.now end, count = 1 }).page("window", "")
		files = pages.sheets(page)
		files["songs_page.js"] = directory.read("page/songs_page.js")
		files = files_of.new(files)
		start()
		directory.write("link", handing:invite())
		directory.write("link2", handing:invite())
		local does = {
			-- Everything is as it was at the last "keep" or "stop", as if the power had gone.
			keep = function() saved = out() end,
			stop = function()
				saved = out()
				handing:stop()
			end,
			["power off"] = function() handing:stop() end,
			start = start,
			key = function(what)
				local held, key = what:match("^(.*)%+(.-)$")
				trial:key(key or what, held)
			end,
			type = function(what) trial:type(what) end,
			row = function(id)
				clock.now = clock.now + 1000
				-- As if somebody had scrolled there.
				program.windows[1].view.choice:only({ id })
				trial:settle()
				local node = trial:need("grid", "Songs").seen.items[id]
				trial:press_at(node.sx + 20, node.sy + 8)
			end,
			-- What the window says of the songs.
			says = function(id)
				trial:settle()
				local song = program.songs:get(id)
				local node = trial:need("grid", "Songs").seen.items[id]
				return ("%s, %s, %s"):format(program.windows[1].view.source.count() .. " songs", song and song.title or "gone", node and "seen" or "not seen")
			end,
			steps = function()
				local all = {}
				for _, place in ipairs(program.handing:places()) do
					all[#all + 1] = #program.handing:out()[place].history.done
				end
				table.sort(all)
				return table.concat(all, " ")
			end,
			finish = function()
				handing:finish(handing.devices:list()[tonumber(1)].id)
			end,
		}
		support.run(LONGEST, "sh", "-c", 'timeout -k 5 "$0" "$@" > /dev/null 2> "$5/errors" &', tostring(LONGEST), bun, support.root .. "/tests/songs_shared.js",
			kind, browser, directory.path)
		local done, last = 0, sys.now_ms() + (LONGEST + 6) * 1000
		local function has(name) return (pcall(directory.read, name)) end
		while not has("out") and sys.now_ms() < last do
			sys.wait(10)
			if has("ask") then
				local number, what, more = directory.read("ask"):match("^(%d+) (%S+) ?(.*)$")
				if tonumber(number) > done then
					done = tonumber(number)
					if what == "power" then what = "power off" end
					local fine, said = pcall(does[what], more)
					directory.write("did.new", number .. " " .. (fine and (said or "") or "failed: " .. tostring(said)))
					support.run(5, "mv", directory.path .. "/did.new", directory.path .. "/did")
				end
			end
		end
		if not has("out") then error(kind .. " didn't get through: " .. directory.read("errors"), 0) end
		local wrong = directory.read("out")
		if wrong ~= "" then error(wrong, 0) end
		support.eq(table.concat(log, "\n"), "", "what the program logged")
	end)
	if handing then handing:stop() end
	directory.remove()
	if not ok then error(why, 0) end
end

function T.two_browsers_and_a_window_in_chromium() check("chromium") end
function T.two_browsers_and_a_window_in_firefox() check("firefox") end

return T
