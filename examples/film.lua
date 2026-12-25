-- Plays a film, or a file with sound alone, in a window. It is started by examples/run.lua, which calls what this returns
-- with linux.lua's sys, the fonts for the times, the film's path, and where to report what goes wrong.
--
-- The keys are those of mpv:
--   space, p          play or pause
--   left, right       5 seconds back or on; with Shift 1
--   down, up          a minute back or on
--   home              to the beginning
--   comma, period     one picture back or on
--   [ ]               slower or faster by a tenth; backspace: as it was made
--   9 0, m            quieter or louder, or silent
--   #                 the next of its sounds
--   j                 the next of its subtitles, or none after the last
--   q, escape         end
-- A click on the picture plays or pauses too, and the bar below can be dragged. Subtitles in a file of their own beside the
-- film, with the same name but for .srt, .ass or .vtt, are shown from the start, as mpv does it.
local display_list = require("draw.list")
local images = require("text.glyphs")
local layout = require("text.layout")
local films = require("film.film")
local memories = require("bind.memory")
local players = require("film.player")
local raster = require("draw.raster")
local windows = require("window.window")

--: extends(layout.Layout, display_list.Layout)

-- In logical pixels: the bar with which a window without the compositor's own can be moved and closed, the one with the times, what
-- the times need on it, and the text. The largest window that it opens by itself.
local TITLE, BAR, TIMES, SIZE = 32, 36, 130, 14
local WIDEST, HIGHEST = 1280, 720
local BLACK, PLATE, GROOVE, DONE, TEXT = 0xff000000, 0xff282c34, 0xff4b5263, 0xff61afef, 0xffe6e6e6
-- Subtitles: their size as a share of the height, the smallest and the largest (logical pixels), and what is behind them.
local SHARE, SMALLEST, LARGEST, SHADE = 1 / 18, 14, 48, 0xb0000000
local BESIDE = { ".srt", ".ass", ".vtt" }
-- How long after it's drawn a frame is about seen (ms). The compositor doesn't say.
local SEEN = 10

--: Wanted = { title = String, width = Number, height = Number, min_width = Optional(Number), min_height = Optional(Number) }
--: System = { now_ms = Function({}, { Number }), glyphs = images.M, memory = memories.Memory, wait = Function({ Number }, { Boolean }), open_window = Function({ Wanted }, { Optional(windows.Window), Optional(String) }), open_film = Function({ films.From, films.Opened }, {}), play_film = Function({ films.Film, Optional(players.Wanted) }, { players.Player }) }

local function clock(seconds)
	--: is(seconds, Number)
	local whole = math.floor(seconds)
	local minutes = math.floor(whole / 60) % 60
	if whole >= 3600 then return ("%d:%02d:%02d"):format(math.floor(whole / 3600), minutes, whole % 60) end
	return ("%d:%02d"):format(minutes, whole % 60)
end
--: is_function(clock, { Number }, { String })

-- The same picture turned clockwise by 90, 180 or 270 degrees.
local function turned(memory, image, degrees)
	--: is(memory, memories.Memory)
	--: is(image, raster.Image)
	--: is(degrees, Number)
	local px, w, h = image.px, image.w, image.h
	local out = memory.UInt32s(w * h)
	for y = 0, h - 1 do
		for x = 0, w - 1 do
			local to
			if degrees == 90 then
				to = x * h + h - 1 - y
			elseif degrees == 180 then
				to = (h - 1 - y) * w + w - 1 - x
			else
				to = (w - 1 - x) * h + y
			end
			out:set(to, px:get(y * w + x))
		end
	end
	local swaps = degrees ~= 180
	return { px = out, w = swaps and h or w, h = swaps and w or h }
end
--: is_function(turned, { memories.Memory, raster.Image, Number }, { raster.Image })

local function run(sys, fonts, path, log)
	--: is(sys, System)
	--: is(fonts, layout.Fonts)
	--: is(path, String)
	--: is(log, Function({ String }, {}))
	local function open(its_path)
		--: is(its_path, String)
		local came, why, is_known = nil, nil, false
		--: is(came, Optional(films.Film))
		--: is(why, Optional(String))
		local from = { path = its_path, bytes = nil }
		--: is(from, films.From)
		sys.open_film(from, function(film, trouble) came, why, is_known = film, trouble, true end)
		while not is_known do sys.wait(-1) end
		return came, why
	end
	--: is_function(open, { String }, { Optional(films.Film), Optional(String) })
	local came, why = open(path)
	if not came then return log(path .. " can't be played: " .. (why or "")) end
	local film = came
	--: is(film, films.Film)
	local pictures = film.pictures
	local on_side = pictures ~= nil and pictures.turned % 180 ~= 0
	-- As it is seen.
	local wide, high = 480, 0
	if pictures then
		wide, high = pictures.width, pictures.height
		if on_side then wide, high = high, wide end
	end
	local least = math.min(1, WIDEST / wide, HIGHEST / math.max(high, 1))
	local title = film.about.title or path:match("[^/]*$") or path
	local opened, trouble = sys.open_window({ title = title, width = math.max(320, math.floor(wide * least)), height = math.floor(high * least) + BAR,
		min_width = 320, min_height = BAR + TITLE })
	if not opened then
		film:close()
		return log(trouble or "there is no window")
	end
	local win = opened
	--: is(win, windows.Window)
	local player = sys.play_film(film)
	-- All subtitles that there are, and which of them is shown, or 0.
	local texts, others, shown_text = {}, {}, 0
	--: is(texts, List({ film = films.Film, n = Number }))
	--: is(others, List(films.Film))
	for i, text in ipairs(film.texts) do
		texts[#texts + 1] = { film = film, n = i }
	end
	for _, ending in ipairs(BESIDE) do
		local beside = path:match("^(.*)%.[^./]*$")
		local other = beside and beside .. ending ~= path and open(beside .. ending)
		if other then
			others[#others + 1] = other
			if other.texts[1] then texts[#texts + 1] = { film = other, n = 1 } end
			if shown_text == 0 then shown_text = #texts end
		end
	end
	local function read()
		local text = texts[shown_text]
		if text then player:read(text.n, text.film) else player:read(nil) end
	end
	read()
	local speed, volume, is_silent, track = 1, 1, false, 1
	local style = { fonts = fonts, size = SIZE }
	--: is(style, layout.Wanted)

	-- What is drawn: the picture of the film and, if it's turned, what became of it.
	local drawn, image, drawn_second = nil, nil, -1
	local drawn_lines = player:lines()
	--: is(drawn, Optional(films.Picture))
	--: is(image, Optional(raster.Image))
	local is_dirty, is_open, is_dragging, x, y = true, true, false, 0, 0

	-- The place for the picture, device pixels.
	local function place()
		local top = win.csd and math.floor(TITLE * win.scale + 0.5) or 0
		return top, math.max(1, win.w), math.max(1, win.h - top - math.floor(BAR * win.scale + 0.5))
	end
	--: is_function(place, {}, { Number, Number, Number })

	-- Has the pictures made as large as they fit.
	local function fit()
		is_dirty = true
		if not pictures then return end
		local _, w, h = place()
		local by = math.min(w / wide, h / high)
		local size = { width = math.max(1, math.floor(wide * by + 0.5)), height = math.max(1, math.floor(high * by + 0.5)) }
		if on_side then size.width, size.height = size.height, size.width end
		--: is(size, films.Size)
		player:resize(size)
	end

	-- Where the groove of the bar begins and how long it is, logical pixels.
	local function groove() return 12, math.max(1, win.w / win.scale - TIMES - 24) end
	--: is_function(groove, {}, { Number, Number })

	-- Below one another, from the lower or the upper edge or in the middle, as each of them says.
	local function draw_lines(list, lines)
		--: is(list, display_list.DisplayList)
		--: is(lines, List(films.Line))
		local top, room_w, room_h = place()
		local w, h, y0 = room_w / win.scale, room_h / win.scale, top / win.scale
		local size = math.max(SMALLEST, math.min(LARGEST, h * SHARE))
		local rows = { {}, {}, {} }
		--: is(rows, List(List({ block = layout.Layout, line = films.Line })))
		-- Those that are pictures go where they belong on the film's.
		local seen = image
		for _, line in ipairs(seen and lines or {}) do
			for _, one in ipairs(line.pictures) do
				if seen then
					local left, upper = math.floor((room_w - seen.w) / 2), top + math.floor((room_h - seen.h) / 2)
					local x_at, y_at = (left + one.left * seen.w) / win.scale, (upper + one.top * seen.h) / win.scale
					local w_at, h_at = one.width * seen.w / win.scale, one.height * seen.h / win.scale
					list:shape({ x = x_at, y = y_at, w = w_at, h = h_at }, { kind = "picture", image = one, x = x_at, y = y_at, w = w_at, h = h_at })
				end
			end
		end
		for _, line in ipairs(lines) do
			if line.text == "" then continue end
			local column = (line.place - 1) % 3
			local own = { fonts = fonts, size = size, align = column == 0 and "left" or column == 1 and "center" or "right" }
			--: is(own, layout.Wanted)
			local block = layout.new(line.text, own)
			block:set_width(w * 0.9)
			table.insert(assert(rows[math.floor((line.place - 1) / 3) + 1]), { block = block, line = line })
		end
		for i, row in ipairs(rows) do
			local high_all = 0
			for _, one in ipairs(row) do high_all = high_all + one.block.height end
			local y_at = i == 1 and y0 + h - high_all - size / 2 or i == 2 and y0 + (h - high_all) / 2 or y0 + size / 2
			for _, one in ipairs(row) do
				local block, column = one.block, (one.line.place - 1) % 3
				local wide_text = 0
				for _, text_line in ipairs(block.lines) do wide_text = math.max(wide_text, text_line.width) end
				local left = w * 0.05 + (w * 0.9 - wide_text) * column / 2
				list:fill(left - size / 4, y_at, wide_text + size / 2, block.height, SHADE)
				list:text(block, w * 0.05, y_at, one.line.parts[1] and one.line.parts[1].color or TEXT)
				y_at = y_at + block.height
			end
		end
	end

	local function draw(surface, at)
		--: is(surface, raster.Surface)
		--: is(at, Number)
		local list = display_list.new()
		local w, h, scale = win.w / win.scale, win.h / win.scale, win.scale
		list:fill(0, 0, w, h, BLACK)
		local seen = image
		if seen then
			local top, room_w, room_h = place()
			list:image(seen, math.floor((room_w - seen.w) / 2) / scale, (top + math.floor((room_h - seen.h) / 2)) / scale, seen.w / scale, seen.h / scale)
		end
		draw_lines(list, drawn_lines)
		if win.csd then
			list:fill(0, 0, w, TITLE, PLATE)
			list:text(layout.new(title, style), 12, 6, TEXT)
			list:fill(w - TITLE, 0, TITLE, TITLE, PLATE)
			list:stroke({ w - 22, 10, w - 10, 22 }, 2, TEXT)
			list:stroke({ w - 10, 10, w - 22, 22 }, 2, TEXT)
		end
		list:fill(0, h - BAR, w, BAR, PLATE)
		local left, long = groove()
		local length = film.length or 0
		list:round_rect(left, h - BAR / 2 - 3, long, 6, 3, GROOVE)
		if length > 0 then list:round_rect(left, h - BAR / 2 - 3, math.max(6, long * math.min(1, at / length)), 6, 3, DONE) end
		list:text(layout.new(clock(at) .. " / " .. clock(length), style), left + long + 12, h - BAR + 8, TEXT)
		list:replay(surface, 0, 0, scale, sys.glyphs)
		win:present({ { 0, 0, win.w, win.h } })
	end

	local function toggle()
		if player.is_playing then player:pause() else player:play() end
	end
	local function skip(seconds)
		--: is(seconds, Number)
		local _, at = player:now()
		player:go(at + seconds)
	end
	local function set_speed(to)
		--: is(to, Number)
		speed = math.max(0.25, math.min(4, to))
		player:set_speed(speed)
	end
	local function set_volume(to)
		--: is(to, Number)
		volume, is_silent = math.max(0, math.min(1, to)), false
		player:set_volume(volume)
	end
	-- To where the pointer is on the bar.
	local function drag(is_dragged)
		--: is(is_dragged, Boolean)
		local left, long = groove()
		player:go(math.max(0, math.min(1, (x / win.scale - left) / long)) * (film.length or 0), is_dragged)
	end

	local function press(e)
		--: is(e, windows.Key)
		local key = e.key
		if key == "q" or key == "escape" then
			is_open = false
		elseif key == "space" or key == "p" then
			if not e["repeat"] then toggle() end
		elseif key == "left" or key == "right" then
			skip((key == "left" and -1 or 1) * (e.shift and 1 or 5))
		elseif key == "down" or key == "up" then
			skip(key == "down" and -60 or 60)
		elseif key == "home" then
			player:go(0)
		elseif (e.text == "," or e.text == ".") and pictures then
			player:step(e.text == "," and -1 or 1)
		elseif e.text == "[" then
			set_speed(speed / 1.1)
		elseif e.text == "]" then
			set_speed(speed * 1.1)
		elseif key == "backspace" then
			set_speed(1)
		elseif e.text == "9" or e.text == "0" then
			set_volume(volume + (e.text == "9" and -0.05 or 0.05))
		elseif key == "m" then
			is_silent = not is_silent
			player:set_volume(is_silent and 0 or volume)
		elseif e.text == "#" and film.sounds[1] then
			track = track % #film.sounds + 1
			player:listen(track)
		elseif key == "j" and texts[1] then
			shown_text = (shown_text + 1) % (#texts + 1)
			read()
		else
			-- Nothing else is of use here.
		end
		is_dirty = true
	end

	local function handle(e)
		--: is(e, windows.Event)
		if e.type == "close" then
			is_open = false
		elseif e.type == "resize" or e.type == "decoration" then
			fit()
		elseif e.type == "key" then
			press(e)
		elseif e.type == "pointer_move" then
			x, y = e.x, e.y
			if is_dragging then drag(true) end
		elseif e.type == "pointer_button" and e.button == 1 then
			x, y = e.x, e.y
			is_dirty = true
			if not e.down then
				if is_dragging then
					is_dragging = false
					drag(false)
				end
			elseif win.csd and y < TITLE * win.scale then
				if x >= win.w - TITLE * win.scale then is_open = false else win:begin_move() end
			elseif y >= win.h - BAR * win.scale then
				is_dragging = true
				drag(true)
			else
				toggle()
			end
		else
			-- Nothing else is of use here.
		end
	end

	fit()
	player:play()
	while is_open do
		if win:ready() then
			local shown, at = player:now(SEEN)
			local lines = player:lines(SEEN)
			if lines ~= drawn_lines then drawn_lines, is_dirty = lines, true end
			if shown and shown ~= drawn then
				image = shown
				if pictures and pictures.turned ~= 0 then image = turned(sys.memory, shown, pictures.turned) end
			end
			-- Nothing is drawn as long as everything stays as it is.
			if is_dirty or shown ~= drawn or math.floor(at) ~= drawn_second then
				local surface = win:buffer()
				if surface then
					draw(surface, at)
					drawn, drawn_second, is_dirty = shown, math.floor(at), false
				end
			end
		end
		for _, e in ipairs(win:poll(-1)) do handle(e) end
	end
	local problem = player.problem
	player:close()
	film:close()
	for _, other in ipairs(others) do other:close() end
	win:close()
	if win.dead and win.dead ~= "closed" then log(win.dead) end
	if problem then log("not all of it could be played: " .. problem) end
end

return run
