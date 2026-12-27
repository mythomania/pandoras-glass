-- The tools for drawing on a board (boards.board), and for selecting on it: the same ones for a picture (drawings.on_picture) and for a board in a file (everything.ways.board). They don't know where the board is kept, nor who shows it.
--
--   tools.new(options) -> Tools. Options:
--     plane; origin(): the point of the board that is at the plane's top left corner now
--     board(), edit(edits, text), changed(), drag_of(input), new_id: as boards.selecting has them
--     only: the ids of the tools that there are, or nil for all. The first one, "draw_select", is also in use while there is no other one, if is_always: then nothing has to be chosen before something can be selected
--     measure(text, size of the letters) -> width, height. color: of lines at first, and size: their width. letters: how many times as large as that letters are. palette: the colors that are offered
--     is_free: what the pen draws is smoothed, and as wide as Excalidraw's
--     ask(label, text, area, got): asks for a text. area: where it's going to be, in units of the plane, or nil
--     say(text): tells the user something. open(item): a double click on something without text. pick_color; saved: a previous out(), or nil
--   Tools: tools: Tools as in everything.way. hands: boards.selecting's
--     shown() -> the board as it's seen, with what is just being drawn or erased, and what a drag moves of it, as boards.selecting has both. draw(list, scale, accent, paper): what is over it, such as handles
--     resize(by): the lines are so many of the offered sizes wider, or with less than 0 thinner
--     choosers(): for the colors and the width (ui.chooser). They're those of what is selected, and of what is drawn next
--     out(): these settings, to be kept. in_use(): the id of the tool, or nil
--     text_item(text) -> an Item with this text as the text tool makes it now, at 0, 0. paste(source, x, y): as boards.selecting has it, with the letters of that tool
local boards = require("boards.board")
local changes = require("things.changes")
local changing = require("boards.changing")
local choosers = require("ui.chooser")
local display = require("draw.list")
local drawings = require("drawings.drawing")
local json = require("web.json")
local looks = require("ui.looks")
local painting = require("boards.painting")
local planes = require("ui.plane")
local selecting = require("boards.selecting")
local values = require("web.values")

local M = {}

local abs, max, min, sqrt = math.abs, math.max, math.min, math.sqrt

--: local Json = json.Json
--: local Board = boards.Board
--: local Item = boards.Item
--: local Edit = boards.Edit
--: local Point = boards.Point
--: Named = { label = String, color = Number }
--: Options = { plane = planes.Plane, origin = Function({}, { Number, Number }), board = Function({}, { Optional(Board) }), edit = Function({ List(Edit), String }, {}), changed = Function({}, {}), drag_of = Function({ String }, { Optional(String) }), new_id = Function({}, { String }),
--:   only = Optional(List(String)), is_always = Boolean, measure = drawings.Measure, color = Number, size = Number, letters = Number, is_free = Boolean, palette = List(Named), ask = drawings.Ask, say = Function({ String }, {}), open = Function({ Item }, {}), pick_color = Optional(Function({ Function({ Number }, {}) }, {})), saved = Optional(Json) }
--: Tools = {
--:   tools = List(drawings.Tool),
--:   hands = selecting.Selecting,
--:   shown = Function({}, { Optional(Board), Optional(painting.Moved) }),
--:   draw = Function({ display.DisplayList, Number, Number, Number }, {}),
--:   resize = Function({ Number }, {}),
--:   choosers = Function({}, { List(choosers.Chooser) }),
--:   out = Function({}, { Json }),
--:   in_use = Function({}, { Optional(String) }),
--:   text_item = Function({ String }, { Item }),
--:   paste = Function({ Board, Number, Number }, { Number }),
--: }
-- What is being drawn: its points on the board. start: what it begins at. from, to: what the line holds on to: not where both ends are at the same.
--: Draft = { is = String, points = List(Point), start = Optional(String), from = Optional(String), to = Optional(String) }

-- Logical pixels: how far from an item a press still hits it; what is smaller was a click; and how far the pointer moves until a line gets another point.
local NEAR, TINY, APART = 6, 3, 1.5
local SIZES = drawings.SIZES
-- A card that a click makes, on a board whose texts are cards.
local CARD_WIDE, CARD_HIGH = 260, 80
-- The action of each tool, and what it draws, if anything.
local IDS = { "draw_select", "draw_pen", "draw_rectangle", "draw_ellipse", "draw_arrow", "draw_text", "draw_erase" } --: is(IDS, List(String))
local DRAWS = { draw_pen = "pen", draw_rectangle = "rectangle", draw_ellipse = "ellipse", draw_arrow = "arrow", draw_text = "text" } --: is(DRAWS, Map(String, String))
local TEXTS = { pen = "add line", rectangle = "add rectangle", ellipse = "add ellipse", arrow = "add arrow", text = "add text" } --: is(TEXTS, Map(String, String))
local SAYS = { draw_select = "Click to select, drag to move, double-click to change the text", draw_erase = "Click or drag over items to erase them", draw_pen = "Drag to draw", draw_rectangle = "Drag to draw. Hold Shift for a square",
	draw_ellipse = "Drag to draw. Hold Shift for a circle", draw_arrow = "Drag from the start to the tip. Hold Shift for steps of 45°", draw_text = "Click where the text begins" } --: is(SAYS, Map(String, String))
local REMOVES = { delete = true, backspace = true, ["shift+delete"] = true } --: is(REMOVES, Set(String))

-- The point that Shift makes of the second one.
local function straight(is, from, to)
	--: is(is, String); is(from, Point); is(to, Point)
	local dx, dy = to.x - from.x, to.y - from.y
	if is == "arrow" then
		local long, step = sqrt(dx * dx + dy * dy), math.pi / 4
		local angle = math.floor(math.atan2(dy, dx) / step + 0.5) * step
		return { x = from.x + math.cos(angle) * long, y = from.y + math.sin(angle) * long }
	end
	local side = max(abs(dx), abs(dy))
	return { x = from.x + (dx < 0 and -side or side), y = from.y + (dy < 0 and -side or side) }
end
--: is_function(straight, { String, Point, Point }, { Point })

local function number_of(color)
	--: is(color, Optional(String))
	return color and looks.any_hex(color) or nil
end
--: is_function(number_of, { Optional(String) }, { Optional(Number) })

function M.new(o)
	--: is(o, Options)
	local plane, noted = o.plane, changes.new()
	local stroke, fill, size = o.color, 0, o.size
	attempt(function()
		local f = values.fields(o.saved)
		stroke, fill, size = values.number(f.stroke), values.number(f.fill), values.number(f.size)
	end)
	-- using: the action of the tool in use. erased: what the eraser met since it was pressed, and erased_to: where it was last. known: the ids of what the settings were taken from.
	local using, draft, erased, erased_to, known = nil, nil, nil, nil, ""
	--: is(using, Optional(String)); is(draft, Optional(Draft)); is(erased, Optional(Set(String))); is(erased_to, Optional(Point)); is(known, String)
	local made_hands = nil --: is(made_hands, Optional(selecting.Selecting))
	local function chosen_ids() return made_hands and made_hands.chosen() or {} end
	--: is_function(chosen_ids, {}, { List(String) })

	local function chosen()
		local board, out = o.board(), {} --: is(out, List(Item))
		if not board then return out end
		local numbers = boards.numbers(board)
		for _, id in ipairs(chosen_ids()) do
			local one = board.items[numbers[id] or 0]
			if one then out[#out + 1] = one end
		end
		return out
	end
	--: is_function(chosen, {}, { List(Item) })
	local function size_of(item)
		--: is(item, Item)
		local letters = item.what.is == "text" and item.look.text_size or nil
		return letters and max(1, math.floor(letters / o.letters + 0.5)) or item.look.line_width
	end
	--: is_function(size_of, { Item }, { Optional(Number) })
	local function changed()
		-- The settings are those of what was selected last.
		local ids = chosen_ids()
		local first = ids[1]
		local now = first and not ids[2] and first or ""
		if now ~= known then
			known = now
			local one = now ~= "" and chosen()[1] or nil
			if one then
				stroke, size = number_of(one.look.color) or stroke, size_of(one) or size
				local is_shape = one.what.is == "shape"
				if is_shape then fill = number_of(one.look.fill) or 0 end
			end
		end
		noted:wrote("")
		o.changed()
	end

	local function look_of(is)
		--: is(is, String)
		local is_filled = (is == "rectangle" or is == "ellipse") and fill >= 2 ^ 24
		return { color = looks.hex(stroke), fill = is_filled and looks.hex(fill) or nil, line_width = is ~= "text" and size or nil, opacity = nil, text_size = is == "text" and size * o.letters or nil, dash = nil, align = nil, is_rounded = false }
	end
	--: is_function(look_of, { String }, { boards.Look })
	local function free(thing, has_arrow)
		--: is(thing, Optional(String)); is(has_arrow, Boolean)
		return { thing = thing, has_arrow = has_arrow, is_aimed = thing ~= nil }
	end
	--: is_function(free, { Optional(String), Boolean }, { boards.End })
	-- What this draft becomes. id: "" while it's drawn.
	local function made(id, now, board)
		--: is(id, String); is(now, Draft); is(board, Board)
		local a, b = now.points[1], now.points[#now.points]
		if not a or not b then return nil end
		local place, points = changing.boxed(now.points) --: is(place, boards.Place)
		local what = nil --: is(what, Optional(boards.What))
		if now.is == "pen" then what = { is = "stroke", points = points, is_free = o.is_free }
		elseif now.is == "arrow" then
			local numbers = boards.numbers(board)
			local first, last = board.items[numbers[now.from or ""] or 0], board.items[numbers[now.to or ""] or 0]
			if first or last then
				local function around(item, at)
					--: is(item, Optional(Item)); is(at, Point)
					return item and item.place or { x = at.x, y = at.y, width = 0, height = 0, turned_radians = 0 }
				end
				--: is_function(around, { Optional(Item), Point }, { boards.Place })
				local start, stop = boards.ends(around(first, a), around(last, b))
				place, points = changing.boxed({ first and start or a, last and stop or b })
			end
			what = { is = "line", points = points, from = free(now.from, false), to = free(now.to, true), text = nil, is_square = false }
		elseif now.is == "ellipse" then what = { is = "shape", shape = "ellipse", text = nil }
		else what = { is = "shape", shape = "rectangle", text = nil } end
		if not what then return nil end
		return { id = id, place = place, look = look_of(now.is), belongs = { groups = {}, frame = nil, link = nil, is_locked = false }, what = what }
	end
	--: is_function(made, { String, Draft, Board }, { Optional(Item) })
	local function add(item, text)
		--: is(item, Item); is(text, String)
		local board = o.board()
		if not board then return end
		item.belongs = { groups = {}, frame = changing.frame_at(board, item.place, nil), link = nil, is_locked = false }
		o.edit({ { is = "add", item = item, above = nil } }, text)
		changed()
	end
	--: is_function(add, { Item, String }, {})

	-- Asks for the text of something that is here.
	local function ask_for(label, text, place, got)
		--: is(label, String); is(text, String); is(place, boards.Place); is(got, Function({ String }, {}))
		local x, y = o.origin()
		o.ask(label, text, { x = place.x - x, y = place.y - y, w = place.width, h = place.height }, got)
	end
	--: is_function(ask_for, { String, String, boards.Place, Function({ String }, {}) }, {})
	-- A board without sizes of letters has cards instead of texts.
	local function has_cards()
		local board = o.board()
		return board ~= nil and not boards.can_have(board, "text_size")
	end
	--: is_function(has_cards, {}, { Boolean })
	local function text_item(text, x, y)
		--: is(text, String); is(x, Number); is(y, Number)
		local look, is_card, w, h = look_of("text"), has_cards(), CARD_WIDE, CARD_HIGH
		if is_card then look.color, look.text_size = nil, nil else w, h = o.measure(text, look.text_size or 1) end
		return { id = o.new_id(), place = { x = x, y = y, width = w, height = h, turned_radians = 0 }, look = look, belongs = { groups = {}, frame = nil, link = nil, is_locked = false }, what = { is = "text", text = text, is_markdown = is_card, is_wrapped = is_card } }
	end
	--: is_function(text_item, { String, Number, Number }, { Item })
	-- A new text that begins here.
	local function write_new(x, y)
		--: is(x, Number); is(y, Number)
		local is_card = has_cards()
		if not o.board() then return end
		local high = is_card and CARD_HIGH or size * o.letters * 1.25
		ask_for("Text", "", { x = x, y = y, width = is_card and CARD_WIDE or high * 6, height = high, turned_radians = 0 }, function(text)
			if text == "" then return end
			local item = text_item(text, x, y)
			add(item, "add text")
			if made_hands and (not using or using == "draw_select") then made_hands.choose({ item.id }) end
		end)
	end
	--: is_function(write_new, { Number, Number }, {})
	-- Asks for the text in an item, at its place; whether it can have one.
	local function write(item)
		--: is(item, Item)
		local board, what, place, old = o.board(), item.what, item.place, nil --: is(old, Optional(String))
		if not board then return false end
		if what.is == "text" or what.is == "group" then old = what.text elseif (what.is == "shape" or what.is == "line") and (what.is == "line" or boards.can_have(board, "shape text")) then old = what.text or "" else end
		if not old then return false end
		ask_for(what.is == "group" and "Name" or "Text", old, place, function(new)
			if new == old then return end
			local own, out = nil, {} --: is(own, Optional(boards.What)); is(out, List(Edit))
			if what.is == "text" then
				if new == "" then return o.edit(changing.removed(board, { item.id }), "delete item") end
				own = { is = "text", text = new, is_markdown = what.is_markdown, is_wrapped = what.is_wrapped }
				local letters = item.look.text_size
				if letters and not what.is_wrapped then
					local w, h = o.measure(new, letters)
					out[#out + 1] = { is = "place", id = item.id, place = { x = place.x, y = place.y, width = w, height = h, turned_radians = place.turned_radians } }
				end
			elseif what.is == "group" then own = { is = "group", text = new }
			elseif what.is == "shape" then own = { is = "shape", shape = what.shape, text = new ~= "" and new or nil }
			elseif what.is == "line" then own = { is = "line", points = what.points, from = what.from, to = what.to, text = new ~= "" and new or nil, is_square = what.is_square }
			else end
			if own then out[#out + 1] = { is = "what", id = item.id, what = own } end
			o.edit(out, "change text")
		end)
		return true
	end
	--: is_function(write, { Item }, { Boolean })
	local hands = selecting.new({ plane = plane, origin = o.origin, board = o.board, edit = o.edit, changed = changed, drag_of = o.drag_of, new_id = o.new_id, open = function(item) if not write(item) then o.open(item) end end, open_empty = write_new })
	made_hands = hands

	-- What is selected with other colors or another width.
	local function restyle(what, text)
		--: is(what, String); is(text, String)
		if using and using ~= "draw_select" then return end
		local out = {} --: is(out, List(Edit))
		for _, one in ipairs(chosen()) do
			local look, place, letters = one.look, one.place, nil --: is(letters, Optional(Number))
			local own = one.what
			local new = { color = look.color, fill = look.fill, line_width = look.line_width, opacity = look.opacity, text_size = look.text_size, dash = look.dash, align = look.align, is_rounded = look.is_rounded } --: is(new, boards.Look)
			if what == "color" then new.color = looks.hex(stroke)
			elseif what == "fill" then
				if own.is ~= "shape" then continue end
				new.fill = fill >= 2 ^ 24 and looks.hex(fill) or nil
			elseif own.is == "text" then
				if own.is_markdown then continue end
				letters = size * o.letters
				new.text_size = letters
			elseif own.is == "shape" or own.is == "line" or own.is == "stroke" then new.line_width = size
			else continue end
			out[#out + 1] = { is = "look", id = one.id, look = new }
			local text = own.is == "text" and own or nil
			if letters and text and not text.is_wrapped then
				local w, h = o.measure(text.text, letters)
				out[#out + 1] = { is = "place", id = one.id, place = { x = place.x, y = place.y, width = w, height = h, turned_radians = place.turned_radians } }
			end
		end
		if #out > 0 then o.edit(out, text) end
	end
	--: is_function(restyle, { String, String }, {})

	local function point_of(at)
		--: is(at, planes.At)
		local x, y = o.origin()
		return { x = at.x + x, y = at.y + y }
	end
	--: is_function(point_of, { planes.At }, { Point })
	-- What an end of an arrow holds on to, if it's put here.
	local function thing_at(p, unit)
		--: is(p, Point); is(unit, Number)
		local board = o.board()
		return board and selecting.holder(board, p.x, p.y, NEAR * unit) or nil
	end
	--: is_function(thing_at, { Point, Number }, { Optional(String) })
	-- All that is on the way from the last point, as a fast pointer is only reported far apart.
	local function meet(at)
		--: is(at, planes.At)
		local board, p, all = o.board(), point_of(at), erased
		local last = erased_to or p
		erased_to = p
		if not all or not board then return end
		local dx, dy = p.x - last.x, p.y - last.y
		local steps = math.ceil(sqrt(dx * dx + dy * dy) / (NEAR * at.unit)) + 1
		for i = 0, steps do
			local one = selecting.top(board, last.x + dx * i / steps, last.y + dy * i / steps, NEAR * at.unit)
			if one then all[one.id] = true end
		end
	end
	--: is_function(meet, { planes.At }, {})

	local hand = { begin = function(at)
		local p, is = point_of(at), using and DRAWS[using]
		if using == "draw_erase" then
			erased, erased_to = {}, nil
			meet(at)
		elseif is then draft = { is = is, points = is == "pen" and { p } or { p, p }, start = is == "arrow" and thing_at(p, at.unit) or nil, from = nil, to = nil } end
		changed()
	end, move = function(at)
		local p, now = point_of(at), draft
		if erased then meet(at)
		elseif now and now.is ~= "text" then
			local points, last = now.points, now.points[#now.points]
			local first = points[1]
			if now.is == "pen" then
				if last and abs(p.x - last.x) < APART * at.unit and abs(p.y - last.y) < APART * at.unit then return end
				points[#points + 1] = p
			elseif first then
				now.points = { first, at.shift and straight(now.is, first, p) or p }
				local to = now.is == "arrow" and thing_at(p, at.unit) or nil
				local is_same = to == now.start
				now.from, now.to = not is_same and now.start or nil, not is_same and to or nil
			end
		else return end
		changed()
	end, done = function(at)
		local now, all, board = draft, erased, o.board()
		draft, erased = nil, nil
		if all and board then
			local ids = {} --: is(ids, List(String))
			for _, one in ipairs(board.items) do if all[one.id] then ids[#ids + 1] = one.id end end
			if #ids > 0 then o.edit(changing.removed(board, ids), #ids == 1 and "erase item" or ("erase %d items"):format(#ids)) end
		elseif now and board then
			local a, b = now.points[1], now.points[#now.points]
			if now.is == "text" then if a then write_new(a.x, a.y) end
			elseif now.is == "pen" or a and b and max(abs(a.x - b.x), abs(a.y - b.y)) >= TINY * at.unit then
				if now.is == "arrow" and not boards.can_have(board, "free ends") and not (now.from and now.to) then o.say("Arrows must connect two items here.") else
					local item = made(o.new_id(), now, board)
					if item then add(item, TEXTS[now.is] or "") end
				end
			end
		end
		changed()
	end, cancel = function()
		local was = draft ~= nil or erased ~= nil
		draft, erased = nil, nil
		if was then changed() end
		return was
	end, cursor = function() return using == "draw_text" and "text" or "crosshair" end } --: is(hand, planes.Hand)
	-- A drag with a key held for it (hands.hold) is the same in every tool. lent: this press is one.
	local drawing, lent = hand, false
	hand = { begin = function(at)
		lent = hands.is_keyed()
		return (lent and hands.hand or drawing).begin(at)
	end, move = function(at) return (lent and hands.hand or drawing).move(at) end, done = function(at)
		local of = lent and hands.hand or drawing
		lent = false
		return of.done(at)
	end, cancel = function()
		local of = lent and hands.hand or drawing
		lent = false
		return of.cancel()
	end, cursor = function(at) return (lent or hands.is_keyed()) and hands.hand.cursor(at) or drawing.cursor(at) end }

	local function press(name)
		--: is(name, String)
		if using ~= "draw_select" then return REMOVES[name] == true end
		if not REMOVES[name] then return (name ~= "escape" or #hands.chosen() > 0) and hands.key(name) end
		hands.remove()
		-- Also with nothing selected: outside of a drawing it would remove what is drawn on.
		return true
	end
	--: is_function(press, { String }, { Boolean })

	local tools = {} --: is(tools, List(drawings.Tool))
	for _, id in ipairs(IDS) do
		local is_there = o.only == nil
		for _, one in ipairs(o.only or {}) do is_there = is_there or one == id end
		if not is_there then continue end
		local own = id == "draw_select" and hands.hand or hand
		tools[#tools + 1] = { id = id, stays = true, press = press, says = SAYS[id] or "", begin = function()
			using = id
			if id ~= "draw_select" then hands.choose({}) end
			plane:use(own)
			changed()
		end, finish = function()
			own.cancel()
			using = nil
			if not o.is_always then hands.choose({}) end
			plane:use(o.is_always and hands.hand or nil)
			changed()
		end, give_up = own.cancel }
	end
	hands.hand.key = hands.key
	if o.is_always then plane:use(hands.hand) end

	local function color_chooser(id, label, get, set, can_be_none)
		--: is(id, String); is(label, String); is(get, Function({}, { Number })); is(set, Function({ Number }, {})); is(can_be_none, Boolean)
		return { id = id, label = label, color = get, says = function() return nil end, is_kept = function() return true end, groups = function()
			noted:read("")
			local all, now, is_known = {}, get(), false --: is(all, List(choosers.Choice))
			if can_be_none then all[1], is_known = { id = "none", label = "None", color = 0, is_on = now == 0 }, now == 0 end
			for _, one in ipairs(o.palette) do
				all[#all + 1] = { id = looks.hex(one.color), label = one.label, color = one.color, is_on = one.color == now }
				is_known = is_known or one.color == now
			end
			if not is_known then all[#all + 1] = { id = looks.hex(now), label = looks.hex(now), color = now, is_on = true } end
			local more = { { id = "other", label = "Other…", is_on = false } } --: is(more, List(choosers.Choice))
			if o.pick_color then more[2] = { id = "pick", label = "Pick from screen", is_on = false } end
			return { { label = "", is = "one", choices = all }, { label = "", is = "do", choices = more } }
		end, pick = function(picked)
			if picked == "none" then return set(0) end
			for _, one in ipairs(o.palette) do if looks.hex(one.color) == picked then return set(one.color) end end
			local pick_color = o.pick_color
			if picked == "pick" and pick_color then return pick_color(set) end
			if picked ~= "other" then return end
			o.ask(label .. ", such as #e5484d or #e5484d80", looks.hex(get()), nil, function(text)
				local color = looks.any_hex(text)
				if color then set(color) else o.say("“" .. text .. "” isn't a color.") end
			end)
		end }
	end
	--: is_function(color_chooser, { String, String, Function({}, { Number }), Function({ Number }, {}), Boolean }, { choosers.Chooser })
	local of_stroke = color_chooser("stroke_color", "Color", function() return stroke end, function(color)
		stroke = color
		restyle("color", "change color")
		changed()
	end, false)
	local of_fill = color_chooser("fill_color", "Fill", function() return fill end, function(color)
		fill = color
		restyle("fill", "change fill")
		changed()
	end, true)
	local of_size = { id = "stroke_size", label = "Size", says = function()
		noted:read("")
		return tostring(size) .. " px"
	end, is_kept = function() return true end, groups = function()
		noted:read("")
		local all, is_known = {}, false --: is(all, List(choosers.Choice))
		for i, one in ipairs(SIZES) do
			all[i] = { id = tostring(one), label = tostring(one) .. " px", is_on = one == size }
			is_known = is_known or one == size
		end
		if not is_known then all[#all + 1] = { id = tostring(size), label = tostring(size) .. " px", is_on = true } end
		return { { label = "", is = "one", choices = all } }
	end, pick = function(picked)
		for _, one in ipairs(SIZES) do if tostring(one) == picked then size = one end end
		restyle("size", "change size")
		changed()
	end } --: is(of_size, choosers.Chooser)

	return { tools = tools, hands = hands, shown = function()
		noted:read("")
		local board, moved = hands.shown()
		local now, gone = draft, erased
		if not board or not now and not gone then return board, moved end
		local all = {} --: is(all, List(Item))
		for _, one in ipairs(board.items) do if not gone or not gone[one.id] then all[#all + 1] = one end end
		local new = now and now.is ~= "text" and made("", now, board) or nil
		if new then all[#all + 1] = new end
		return { items = all, holds = board.holds, background = board.background }, moved
	end, draw = function(list, scale, accent, paper) if using == "draw_select" or not using and o.is_always then hands.draw(list, scale, accent, paper) end end, resize = function(by)
		local at = 1
		for i, one in ipairs(SIZES) do if one <= size then at = i end end
		local new = SIZES[max(1, min(#SIZES, at + by))] or size
		if new == size then return end
		size = new
		restyle("size", "change size")
		changed()
	end, choosers = function()
		noted:read("")
		local board, out = o.board(), {} --: is(out, List(choosers.Chooser))
		if not board or not using and #hands.chosen() == 0 then return out end
		-- All of them with each tool, so that no other button comes to lie under the pointer when the tool or the selection changes.
		if boards.can_have(board, "color") then out[#out + 1] = of_stroke end
		if boards.can_have(board, "fill") then out[#out + 1] = of_fill end
		if boards.can_have(board, "line_width") then out[#out + 1] = of_size end
		return out
	end, out = function() return { is = "object", fields = { stroke = stroke, fill = fill, size = size } } end, in_use = function()
		noted:read("")
		return using
	end, text_item = function(text) return text_item(text, 0, 0) end, paste = function(source, x, y)
		local count = hands.paste(source, x, y, size * o.letters)
		changed()
		return count
	end }
end
--: is_function(M.new, { Options }, { Tools })

return M
