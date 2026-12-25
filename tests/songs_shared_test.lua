-- Two real browsers and a window that show the songs of one program, over the line, as examples/run.lua has it (tests/songs_shared.js).
local support = ...
local files_of = require("web.files")
local pages = require("example.song_pages")
local persons = require("ui.person")
local stored = require("stored")
local servers = require("linux.system")
local trials = require("ui.trial")

local eq, T = support.eq, {}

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
	local program, trial, handing, port = nil, nil, nil, 0
	-- now: the program's store and what it uses of it, on the disk of its own that store is. kept: how that was at the last "keep".
	local store, now, kept = nil, nil, nil
	-- Whether a large change stands still once some of it is done. ticked: when time went on there last.
	local is_held, ticked = false, support.now_ms()
	local function is_standing()
		local _, done = now.own:says()
		return is_held and done ~= nil and done >= 0.2
	end
	local ok, why = pcall(function()
		support.run(5, "mkdir", directory.path .. "/page")
		directory.write("page/songs_page.js", support.read(support.root .. "/examples/songs_page.js"))
		local built, said = support.run(LONGEST, support.root .. "/page/build", directory.path .. "/page", "handed=lua/example/song_handed.lua:Handed", "one=songs_page.js")
		if not built then error(said, 0) end
		local made, stamp = support.made(directory.path .. "/handed.lua"), directory.read("stamp"):match("%x+")
		local files
		store = stored.new(support, COUNT, function(message) log[#log + 1] = message end)
		local line_records = require("example.line_records")
		local function start()
			now = store.start()
			local own = now.own
			program = support.example("songs")({ person = person, now_ms = function() return clock.now end, songs = now.source, opened = now.opened, saved = now.saved, storing = function() return own:says() end, open = function(one)
				trial = trials.new({ person = person, glyphs = support.glyphs(), memory = support.memory, kept = one.kept, root = one.root, w = 640, h = 480, clock = clock })
			end })
			handing = assert(sys.web:hand_out({ name = "songs", port = port, things = function(device) return made(program.handing:of(device)) end, stamp = stamp, records = now.records, devices = line_records.devices(own),
				keep = function(list) line_records.keep(own, list) end,
				origins = function(at) return { "http://songs.localhost:" .. at } end, content = pages.new(program, files, false) }))
			port = handing.port
		end
		local _, page = support.example("songs")({ person = person, now_ms = function() return clock.now end, count = 1 }).page("window", "")
		files = pages.sheets(page)
		files["songs_page.js"] = directory.read("page/songs_page.js")
		files = files_of.new(files)
		start()
		directory.write("link", handing:invite())
		directory.write("link2", handing:invite())
		local does = {
			keep = function() kept = store.files() end,
			hold = function() is_held = true end,
			["go"] = function() is_held = false end,
			stop = function()
				now.keep(program.out())
				handing:stop()
				eq(now.close(), 0)
				now = nil
			end,
			-- The next start finds everything as it was at the last "keep".
			["power off"] = function()
				handing:stop()
				store.cut(kept)
				now, is_held = nil, false
			end,
			-- What is stored by then stays, and what isn't is lost, which nobody is there to say.
			kill = function()
				local count = #log
				handing:stop()
				store.cut()
				now, is_held = nil, false
				for i = #log, count + 1, -1 do log[i] = nil end
			end,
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
				local song = now.source.get(id)
				local node = trial:need("grid", "Songs").seen.items[id]
				return ("%s, %s, %s"):format(program.windows[1].view.source.count() .. " songs", song and song.title or "gone", node and "seen" or "not seen")
			end,
			steps = function()
				local all = {}
				for _, place in ipairs(program.handing:places()) do all[#all + 1] = program.handing:of(place).songs.says().back or "nothing" end
				return table.concat(all, ", ")
			end,
			-- How often a person changed something.
			changes = function()
				local count = 0
				for _, entry in ipairs(now.own.person.log(nil, 1e6)) do if entry.author.program == "" then count = count + 1 end end
				return tostring(count)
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
			-- As linux.stores does it, a piece each time.
			if now then
				if not is_standing() then now.keeper.work(500) end
				local time = support.now_ms()
				now.tick(time - ticked)
				ticked = time
			end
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
	if store then store.remove() end
	directory.remove()
	if not ok then error(why, 0) end
end

function T.two_browsers_and_a_window_in_chromium() check("chromium") end
function T.two_browsers_and_a_window_in_firefox() check("firefox") end

return T
