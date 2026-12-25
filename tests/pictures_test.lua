-- examples/pictures.lua without a window (ui.trial), with the files of tests/picture/ (picture_test.lua says what they are), and how a large
-- picture is read as it is seen (picture.large), with a pretended one.
local display = require("draw.list")
local larges = require("picture.large")
local persons = require("ui.person")
local pictures = require("picture.picture")
local processes = require("locked.process")
local timers = require("ui.timer")
local trials = require("ui.trial")
local support = ...
local eq, memory, c = support.eq, support.memory, support.libc

local T = {}

-- The viewer ----------------------------------------------------------------------------------------

local W, H = 900, 600

-- names: of files. In the end, act's processes are ended.
local function with_viewer(names, act, scale)
	scale = scale or 1
	local problems = {}
	local sockets, _, pair = support.connections(function(why) problems[#problems + 1] = why end)
	local idle, other_end = pair()
	local started = {}
	local start = processes({ c = c, memory = memory, architecture = support.architecture, root = support.root, socket = sockets,
		read_file = function(path) return (support.files.read_file(path)) end, now_ms = support.now_ms, log = function(why) problems[#problems + 1] = why end })
	local its = pictures({ files = support.files, memory = memory, root = support.root, socket = sockets, now_ms = support.now_ms, start = function(work)
		local process, why = start(work)
		started[#started + 1] = process
		return process, why
	end })
	local paths, waits = {}, 0
	for i, name in ipairs(names) do paths[i] = name:find("/", 1, true) and name or support.root .. "/tests/picture/" .. name end
	-- Counts what hasn't come yet. What is canceled never does.
	local function counting(request)
		waits = waits + 1
		local ended = false
		local function over() if not ended then ended, waits = true, waits - 1 end end
		local real = request(over)
		return { cancel = function()
			over()
			real:cancel()
		end }
	end
	local function read(from, options, done) return counting(function(over) return its.read(from, options, function(...) over() done(...) end) end) end
	local function open(from, done)
		return counting(function(over) return its.open(from, function(picture, why)
			over()
			if picture then
				local plain = picture.read
				function picture:read(options, shown) return counting(function(other) return plain(self, options, function(...) other() shown(...) end) end) end
			end
			done(picture, why)
		end) end)
	end
	local person, clock = persons.new(support.style(16).fonts, 1, false), { now = 0 }
	local program = support.example("pictures")({ person = person, memory = memory, paths = paths, open = open, read = read, scale = function() return scale end })
	local t
	local give_up = support.now_ms() + 60000
	t = trials.new({ person = person, glyphs = support.glyphs(), memory = memory, kept = program.kept, root = program.root, w = W, h = H, clock = clock, scale = scale, opens = true,
		came = function()
			if waits == 0 then return false end
			assert(other_end.fd and support.now_ms() < give_up, "nothing happens")
			idle:recv(16, 20)
			return true
		end })
	local ok, why = xpcall(function() act(t, program) end, support.traceback)
	program.close()
	for _, process in ipairs(started) do process:close() end
	if not ok then error(why, 0) end
	eq(table.concat(problems, "\n"), "")
end

local function title(t)
	local function text(node)
		if node.key == "name" then return node.el.text or (node.nodes[1] and node.nodes[1].el.text) end
		for _, child in ipairs(node.nodes) do
			local found = text(child)
			if found then return found end
		end
	end
	return text(t.ui.root)
end
local function pixel(t, x, y) return ("%06x"):format(t.surface.px:get(math.floor(y) * t.surface.stride + math.floor(x)) % 2 ^ 24) end
-- Where all of the picture is.
local function placed(t, name)
	local view = t:need("group", name)
	return view.nodes[1], view
end
local function is_near(got, want)
	for i = 1, 5, 2 do
		if math.abs(tonumber(got:sub(i, i + 1), 16) - tonumber(want:sub(i, i + 1), 16)) > 24 then error(got .. ", not " .. want, 2) end
	end
end

function T.side_by_side_and_one_of_them()
	with_viewer({ "alpha.png", "bits.bmp", "four.jpg", "grid.avif" }, function(t)
		eq(title(t), "4 pictures")
		-- Each is as large as it is in its place.
		t:press("row", "four.jpg")
		t:key("enter")
		eq(title(t), "four.jpg   48 × 32   100%")
		local all, view = placed(t, "four.jpg")
		eq(all.w, 48)
		eq(all.x, (view.w - 48) / 2)
		is_near(pixel(t, view.sx + all.x + 6, view.sy + all.y + 6), "c81e28")
		is_near(pixel(t, view.sx + all.x + 42, view.sy + all.y + 26), "f0f0e6")
		-- The keys go to the buttons as long as there is nothing beside it.
		t:key("left")
		eq(title(t):match("^%S+"), "bits.bmp")
		t:key("right")
		t:key("right")
		eq(title(t):match("^%S+"), "grid.avif")
		t:key("right")
		eq(title(t):match("^%S+"), "alpha.png")
		t:key("escape")
		eq(title(t), "4 pictures")
		-- It is where one was, and the keys go on there.
		t:key("down")
		t:key("up")
		t:key("home")
		t:key("enter")
		eq(title(t):match("^%S+"), "alpha.png")
		t:key("escape")
		t:type("fo")
		t:key("enter")
		eq(title(t):match("^%S+"), "four.jpg")
	end)
end

function T.the_keys_work_from_the_start()
	with_viewer({ "alpha.png", "bits.bmp", "four.jpg" }, function(t)
		t:key("enter")
		eq(title(t):match("^%S+"), "alpha.png")
		t:key("escape")
		t:key("right")
		t:key("enter")
		eq(title(t):match("^%S+"), "bits.bmp")
	end)
end

function T.larger_and_smaller()
	with_viewer({ "four.jpg" }, function(t)
		-- The only one is shown at once, and has the keys.
		for _ = 1, 15 do t:type("+") end
		eq(title(t), "four.jpg   48 × 32   2842%")
		local all, view = placed(t, "four.jpg")
		assert(all.x < 0 and all.y < 0, "not in the middle")
		t:key("right")
		eq(all.x, placed(t, "four.jpg").x)
		t:wheel(view.sx + 50, view.sy + 50, -500, -500)
		all = placed(t, "four.jpg")
		eq(all.y, 0)
		is_near(pixel(t, view.sx + 5, view.sy + 5), "c81e28")
		t:type("0")
		eq(title(t), "four.jpg   48 × 32   100%")
		t:press("button", "Wide")
		all, view = placed(t, "four.jpg")
		eq(all.w, view.w)
	end)
end

function T.what_cant_be_read_says_so()
	with_viewer({ "nothing.png", "four.jpg" }, function(t)
		local _, text = nil, nil
		local function look(node)
			local words = node.el.kind == "text" and node.el.text or ""
			if words:find("^nothing.png: .") then text = words end
			for _, child in ipairs(node.nodes) do look(child) end
		end
		look(t.ui.root)
		assert(text, "nobody says it")
		t:double("row", "nothing.png")
		text = nil
		look(t.ui.root)
		assert(text, "nobody says it of the one")
		t:key("right")
		eq(title(t):match("^%S+"), "four.jpg")
	end)
end

function T.pictures_that_move()
	with_viewer({ "anim.gif" }, function(t)
		local seen = {}
		-- Red for 0.2 seconds, green for 0.5, and blue for 1.
		for i = 0, 17 do
			local all, view = placed(t, "anim.gif")
			local rgb = pixel(t, view.sx + all.x + 10, view.sy + all.y + 5)
			local r, g, b = tonumber(rgb:sub(1, 2), 16), tonumber(rgb:sub(3, 4), 16), tonumber(rgb:sub(5, 6), 16)
			seen[#seen + 1] = r > g and r > b and "r" or g > b and "g" or "b"
			if i < 17 then t:wait(100) end
		end
		local text = table.concat(seen)
		assert(text:find("^r+g+b+r*$"), text)
	end)
end

function T.as_sharp_as_the_screen()
	with_viewer({ "four.jpg" }, function(t)
		local all, view = placed(t, "four.jpg")
		-- One of its pixels is a logical one, so four of the screen's.
		eq(all.w, 48)
		is_near(pixel(t, 2 * (view.sx + all.x + 42), 2 * (view.sy + all.y + 6)), "1eb43c")
	end, 2)
end

-- As it is seen -------------------------------------------------------------------------------------

-- A picture that only counts what is asked of it. Each of its pixels says where it is.
local function pretended(w, h, more)
	local picture = { width = w, height = h, count = 1, has_alpha = false, asked = {}, waiting = nil }
	for name, value in pairs(more or {}) do picture[name] = value end
	function picture:read(options, done)
		assert(not self.waiting, "one at a time")
		local part = options.part or { x = 0, y = 0, width = w, height = h }
		self.asked[#self.asked + 1] = ("%d %d %d %d as %d %d of %d"):format(part.x, part.y, part.width, part.height, options.size.width, options.size.height, options.number)
		local request = { is_cancelled = false }
		function request:cancel() self.is_cancelled = true end
		self.request = request
		self.waiting = function(why)
			self.waiting = nil
			if request.is_cancelled then return end
			local wide, high = options.size.width, options.size.height
			if why then return done(nil, why) end
			done({ px = memory.UInt32s(wide * high), w = wide, h = high, number = options.number, length = self.length, width = w, height = h })
		end
		return request
	end
	return picture
end
-- Where pictures were drawn, and how many pixels they have.
local function drawn(large, w, h, seen, scale)
	local list, out = display.new(), {}
	large:draw(list, w, h, { x = seen[1], y = seen[2], w = seen[3], h = seen[4] }, scale)
	for i, op in ipairs(list.ops) do
		out[i] = ("%g %g %g %g"):format(op.shape.x, op.shape.y, op.shape.w, op.shape.h)
	end
	return table.concat(out, "; ")
end

function T.only_what_is_seen_is_read()
	local picture = pretended(4000, 6000)
	local clock = timers.new()
	local large = larges.new(picture, clock)
	-- All of it, on a screen with two device pixels for each logical one.
	eq(drawn(large, 400, 600, { 0, 0, 400, 600 }, 2), "")
	eq(picture.asked[1], "0 0 4000 6000 as 800 1200 of 0")
	-- Nothing else is asked for as long as that is on its way.
	drawn(large, 400, 600, { 0, 0, 400, 600 }, 2)
	eq(#picture.asked, 1)
	picture.waiting()
	eq(drawn(large, 400, 600, { 0, 0, 400, 600 }, 2), "0 0 400 600")
	eq(#picture.asked, 1)
	-- Smaller needs nothing new.
	drawn(large, 200, 300, { 0, 0, 200, 300 }, 2)
	eq(#picture.asked, 1)
	-- Larger: what is there already, until the part is there, with a quarter more on each side.
	eq(drawn(large, 4000, 6000, { 1000, 2000, 400, 600 }, 1), "0 0 4000 6000")
	eq(picture.asked[2], "900 1850 600 900 as 600 900 of 0")
	picture.waiting()
	eq(drawn(large, 4000, 6000, { 1000, 2000, 400, 600 }, 1), "900 1850 600 900")
	eq(drawn(large, 4000, 6000, { 1090, 2100, 400, 600 }, 1), "900 1850 600 900")
	eq(#picture.asked, 2)
	-- Beyond that, both.
	eq(drawn(large, 4000, 6000, { 1200, 2000, 400, 600 }, 1), "0 0 4000 6000; 900 1850 600 900")
	eq(picture.asked[3], "1100 1850 600 900 as 600 900 of 0")
	picture.waiting()
	-- Never more pixels than it has, and nothing beyond its edges.
	eq(drawn(large, 40000, 60000, { 0, 0, 400, 600 }, 2), "0 0 40000 60000; 11000 18500 6000 9000")
	eq(picture.asked[4], "0 0 50 75 as 50 75 of 0")
	picture.waiting()
	eq(drawn(large, 40000, 60000, { 0, 0, 400, 600 }, 2), "0 0 500 750")
	large:stop()
end

function T.trouble_with_what_is_seen()
	local picture = pretended(1000, 1000)
	local large = larges.new(picture, timers.new())
	drawn(large, 100, 100, { 0, 0, 100, 100 }, 1)
	picture.waiting("it is damaged")
	eq(large.why, "it is damaged")
	-- The same isn't tried again.
	drawn(large, 100, 100, { 0, 0, 100, 100 }, 1)
	eq(#picture.asked, 1)
	drawn(large, 200, 200, { 0, 0, 200, 200 }, 1)
	eq(#picture.asked, 2)
	picture.waiting()
	eq(large.why, nil)
	drawn(large, 1000, 1000, { 0, 0, 200, 200 }, 1)
	large:stop()
	eq(picture.request.is_cancelled, true)
end

function T.what_can_be_seen_through_is_drawn_once()
	local picture = pretended(1000, 1000, { has_alpha = true })
	local large = larges.new(picture, timers.new())
	drawn(large, 100, 100, { 0, 0, 100, 100 }, 1)
	picture.waiting()
	drawn(large, 1000, 1000, { 0, 0, 100, 100 }, 1)
	picture.waiting()
	eq(drawn(large, 1000, 1000, { 0, 0, 100, 100 }, 1), "0 0 125 125")
	eq(drawn(large, 1000, 1000, { 200, 0, 100, 100 }, 1), "0 0 1000 1000")
	large:stop()
end

return T
