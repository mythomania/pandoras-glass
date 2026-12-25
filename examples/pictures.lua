-- Shows the pictures of a folder side by side, or one of them, in a window. It is started by examples/run.lua, which calls what this
-- returns with linux.lua's sys, the fonts, the paths of the pictures, and where to report what goes wrong.
--
-- Side by side: the wheel, up, down, page up and page down move them, and a click shows one.
-- One of them:
--   left, right       the one before and after
--   plus, minus, the wheel, 0    larger, smaller, and as large as it fits. Dragging moves it
--   escape            side by side again; q ends
-- What is seen of a large picture is read anew for each place and size, so it's as sharp as the picture has it.
local display_list = require("draw.list")
local images = require("text.glyphs")
local layout = require("text.layout")
local pictures = require("picture.picture")
local raster = require("draw.raster")
local source = require("film.source")
local windows = require("window.window")

--: extends(layout.Layout, display_list.Layout)

-- In logical pixels: the bar with the name, a place in the list, the space between them, and the text.
local BAR, CELL, GAP, SIZE = 32, 180, 12, 13
local BACK, PLATE, EMPTY, TEXT, DIM = 0xff16181d, 0xff282c34, 0xff21252b, 0xffe6e6e6, 0xff8b93a3
-- How many small pictures are kept.
local KEPT = 600

--: Wanted = { title = String, width = Number, height = Number }
--: System = { now_ms = Function({}, { Number }), glyphs = images.M, wait = Function({ Number }, { Boolean }), open_window = Function({ Wanted }, { Optional(windows.Window), Optional(String) }), open_picture = Function({ source.From, pictures.Opened }, { pictures.Request }), read_picture = Function({ source.From, pictures.Wanted, pictures.Shown }, { pictures.Request }) }
-- used: when it was last seen, counted in frames.
--: Small = { request = pictures.Request, image = Optional(pictures.Image), why = Optional(String), used = Number }

local function run(sys, fonts, paths, log)
	--: is(sys, System)
	--: is(fonts, layout.Fonts)
	--: is(paths, List(String))
	--: is(log, Function({ String }, {}))
	local opened, trouble = sys.open_window({ title = "Pictures", width = 1000, height = 700 })
	if not opened then return log(trouble or "there is no window") end
	local win = opened
	--: is(win, windows.Window)
	local style = { fonts = fonts, size = SIZE }
	--: is(style, layout.Wanted)
	local is_open, is_dirty, frame = true, true, 0

	local function name_of(path)
		--: is(path, String)
		return path:match("[^/]*$") or path
	end
	local function from(path)
		--: is(path, String)
		local one = { path = path, bytes = nil }
		--: is(one, source.From)
		return one
	end

	-- Side by side --------------------------------------------------------
	local small, scroll = {}, 0
	--: is(small, Map(Number, Small))
	local function columns() return math.max(1, math.floor((win.w / win.scale - GAP) / (CELL + GAP))) end
	local function limit(at)
		--: is(at, Number)
		local rows = math.ceil(#paths / columns())
		return math.max(0, math.min(at, rows * (CELL + GAP) + GAP + BAR - win.h / win.scale))
	end

	local function draw_all(list)
		--: is(list, display_list.DisplayList)
		local across, h = columns(), win.h / win.scale
		local first = math.floor(math.max(0, scroll - GAP) / (CELL + GAP)) * across + 1
		for i = first, #paths do
			local x = GAP + (i - 1) % across * (CELL + GAP)
			local y = BAR + GAP + math.floor((i - 1) / across) * (CELL + GAP) - scroll
			if y > h then break end
			local one = small[i]
			if not one then
				local side = math.floor(CELL * win.scale)
				local path = paths[i] or ""
				local request = sys.read_picture(from(path), { fit = { width = side, height = side } }, function(image, why)
					local its = small[i]
					if its then its.image, its.why, is_dirty = image, why and name_of(path) .. ": " .. why, true end
				end)
				local new = { request = request, image = nil, why = nil, used = frame }
				--: is(new, Small)
				one = new
				small[i] = new
			end
			--: is(one, Small)
			one.used = frame
			local image = one.image
			if image then
				local w, high = image.w / win.scale, image.h / win.scale
				list:image(image, x + math.floor((CELL - w) / 2), y + math.floor((CELL - high) / 2), w, high)
			else
				list:fill(x, y, CELL, CELL, EMPTY)
				local why = one.why
				if why then
					local text = layout.new(why, style)
					text:set_width(CELL - 16)
					list:text(text, x + 8, y + 8, DIM)
				end
			end
		end
		-- What went out of sight before it was read needn't be, and only so many are kept.
		local count = 0
		for i, one in pairs(small) do
			count = count + 1
			if one.used < frame and (not one.image and not one.why or count > KEPT) then
				one.request:cancel()
				small[i] = nil
			end
		end
	end

	-- One of them ---------------------------------------------------------
	-- by: device pixels for one of the picture's; nil: as it fits. left, top: which of its pixels is in the middle.
	--: One = { index = Number, picture = Optional(pictures.Picture), why = Optional(String), request = Optional(pictures.Request), image = Optional(pictures.Image), part = Optional(pictures.Part), by = Optional(Number), x = Number, y = Number, number = Number, until_ = Optional(Number), wanted = Optional(String) }
	local one = nil
	--: is(one, Optional(One))

	local function leave()
		local old = one
		if old then
			if old.request then old.request:cancel() end
			if old.picture then old.picture:close() end
		end
		one, is_dirty = nil, true
	end

	local function room() return win.w, math.max(1, win.h - math.floor(BAR * win.scale)) end
	--: is_function(room, {}, { Number, Number })
	local function scale_of(shown, picture)
		--: is(shown, One)
		--: is(picture, pictures.Picture)
		local w, h = room()
		return shown.by or math.min(1, w / picture.width, h / picture.height)
	end
	--: is_function(scale_of, { One, pictures.Picture }, { Number })

	-- Asks for what is to be seen, if that isn't what is there or on its way.
	local ask
	function ask(shown)
		--: is(shown, One)
		local picture = shown.picture
		if not picture then return end
		local w, h = room()
		local by = scale_of(shown, picture)
		local wide, high = math.min(picture.width, math.ceil(w / by)), math.min(picture.height, math.ceil(h / by))
		shown.x = math.max(wide / 2, math.min(picture.width - wide / 2, shown.x))
		shown.y = math.max(high / 2, math.min(picture.height - high / 2, shown.y))
		local part = { x = math.floor(shown.x - wide / 2), y = math.floor(shown.y - high / 2), width = wide, height = high }
		--: is(part, pictures.Part)
		local size = { width = math.max(1, math.floor(wide * by + 0.5)), height = math.max(1, math.floor(high * by + 0.5)) }
		--: is(size, pictures.Size)
		local what = ("%d %d %d %d %d %d %d"):format(part.x, part.y, wide, high, size.width, size.height, shown.number)
		-- What came first is shown first, so that something moves while it's dragged.
		if shown.wanted == what or shown.request then return end
		shown.wanted = what
		shown.request = picture:read({ part = part, size = size, number = shown.number }, function(image, why)
			if image then shown.image, shown.part = image, part end
			shown.why, shown.request, is_dirty = why, nil, true
			ask(shown)
			local length = image and image.length
			if length then shown.until_ = sys.now_ms() + math.max(0.02, length) * 1000 end
		end)
	end

	local function show(index)
		--: is(index, Number)
		leave()
		local path = paths[index]
		if not path then return end
		local shown = { index = index, picture = nil, why = nil, request = nil, image = nil, part = nil, by = nil, x = 0, y = 0, number = 0, until_ = nil, wanted = nil }
		--: is(shown, One)
		one = shown
		shown.request = sys.open_picture(from(path), function(picture, why)
			shown.picture, shown.why, shown.request, is_dirty = picture, why, nil, true
			if picture then
				shown.x, shown.y = picture.width / 2, picture.height / 2
				ask(shown)
			end
		end)
	end

	local function draw_one(list, shown)
		--: is(list, display_list.DisplayList)
		--: is(shown, One)
		local picture, image, part = shown.picture, shown.image, shown.part
		if picture and image and part then
			local w, h = room()
			local by = scale_of(shown, picture)
			-- What is there already stands where it belongs until the new one comes.
			list:image(image, (w / 2 + (part.x - shown.x) * by) / win.scale, BAR + (h / 2 + (part.y - shown.y) * by) / win.scale, part.width * by / win.scale, part.height * by / win.scale)
		end
		local why = shown.why
		if why then list:text(layout.new(why, style), GAP, BAR + GAP, TEXT) end
	end

	local function zoom(factor)
		--: is(factor, Number)
		local shown = one
		local picture = shown and shown.picture
		if not shown or not picture then return end
		shown.by = math.max(1 / 64, math.min(32, scale_of(shown, picture) * factor))
		ask(shown)
		is_dirty = true
	end

	-- ----------------------------------------------------------------------
	local function title()
		local shown = one
		if not shown then return ("%d pictures"):format(#paths) end
		local picture = shown.picture
		local text = name_of(paths[shown.index] or "")
		if picture then text = ("%s   %d x %d   %d%%   %s"):format(text, picture.width, picture.height, math.floor(scale_of(shown, picture) * 100 + 0.5), picture.problem or "") end
		return text
	end

	local function draw(surface)
		--: is(surface, raster.Surface)
		frame = frame + 1
		local list = display_list.new()
		local w, h = win.w / win.scale, win.h / win.scale
		list:fill(0, 0, w, h, BACK)
		if one then draw_one(list, one) else draw_all(list) end
		list:fill(0, 0, w, BAR, PLATE)
		list:text(layout.new(title(), style), GAP, 7, TEXT)
		if win.csd then
			list:stroke({ w - 22, 10, w - 10, 22 }, 2, TEXT)
			list:stroke({ w - 10, 10, w - 22, 22 }, 2, TEXT)
		end
		list:replay(surface, 0, 0, win.scale, sys.glyphs)
		win:present({ { 0, 0, win.w, win.h } })
	end

	local x, y, is_dragging = 0, 0, false
	local function press(e)
		--: is(e, windows.Key)
		local key, shown, page = e.key, one, win.h / win.scale - BAR - CELL
		if key == "q" then
			is_open = false
		elseif shown then
			if key == "escape" then
				leave()
			elseif key == "left" or key == "right" then
				show((shown.index + (key == "left" and -2 or 0)) % #paths + 1)
			elseif e.text == "+" or e.text == "-" then
				zoom(e.text == "+" and 1.25 or 0.8)
			elseif e.text == "0" then
				shown.by = nil
				ask(shown)
			end
		elseif key == "escape" then
			is_open = false
		else
			local by = ({ up = -60, down = 60, page_up = -page, page_down = page })[key or ""]
			if by then scroll = limit(scroll + by) end
		end
		is_dirty = true
	end
	local function click()
		if y < BAR * win.scale then
			if win.csd and x >= win.w - BAR * win.scale then is_open = false elseif win.csd then win:begin_move() end
		elseif one then
			is_dragging = true
		else
			local column = math.floor((x / win.scale - GAP) / (CELL + GAP))
			local index = math.floor((y / win.scale - BAR - GAP + scroll) / (CELL + GAP)) * columns() + column + 1
			if column >= 0 and column < columns() and paths[index] then show(index) end
		end
	end
	local function handle(e)
		--: is(e, windows.Event)
		if e.type == "close" then
			is_open = false
		elseif e.type == "resize" or e.type == "decoration" then
			scroll, is_dirty = limit(scroll), true
			if one then ask(one) end
		elseif e.type == "key" then
			press(e)
		elseif e.type == "pointer_move" then
			local shown = one
			local picture = shown and shown.picture
			if is_dragging and shown and picture then
				local by = scale_of(shown, picture)
				shown.x, shown.y, is_dirty = shown.x - (e.x - x) / by, shown.y - (e.y - y) / by, true
				ask(shown)
			end
			x, y = e.x, e.y
		elseif e.type == "pointer_button" and e.button == 1 then
			x, y = e.x, e.y
			if e.down then click() else is_dragging = false end
		elseif e.type == "scroll" then
			if one then zoom(1.0015 ^ -e.dy) else scroll, is_dirty = limit(scroll + e.dy), true end
		else
			-- Nothing else is of use here.
		end
	end

	if #paths == 1 then show(1) end
	while is_open do
		local shown, most = one, -1
		local until_ = shown and shown.until_
		if shown and until_ then
			most = until_ - sys.now_ms()
			if most <= 0 then
				local picture = shown.picture
				shown.number, shown.until_, most = (shown.number + 1) % (picture and picture.count or 1), nil, -1
				ask(shown)
			end
		end
		if is_dirty and win:ready() then
			local surface = win:buffer()
			if surface then
				is_dirty = false
				draw(surface)
			end
		end
		for _, e in ipairs(win:poll(most)) do handle(e) end
	end
	leave()
	for _, each in pairs(small) do each.request:cancel() end
	win:close()
	if win.dead and win.dead ~= "closed" then log(win.dead) end
end

return run
