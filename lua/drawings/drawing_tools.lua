-- The tools for drawing on a board (boards.board), and for selecting on it: the same ones for a picture (drawings.image_drawing) and for a board in a file (pdog.viewers.board). They don't know where the board is kept, nor who shows it.
--
--   tools.new(options) -> Tools. Options:
--     plane; origin(): the point of the board that is at the plane's top left corner now
--     board(), edit(edits, text), changed(), drag_of(input), new_id: as boards.selection_tool has them
--     only: the ids of the tools that there are, or nil for all. The first one, "draw_select", is also in use while there is no other one, if is_always: then nothing has to be chosen before something can be selected
--     viewing: with is_always, while no tool is in use, nothing is changed. refused(): somebody tried. open(item): a double click on it, or on nothing (nil), or Enter: whether that was all, or it can be edited now
--     measure(text, size of the letters) -> width, height. color: of lines at first, and size: their width. letters: how many times as large as that letters are. palette: the colors that are offered
--     is_free: what the pen draws is smoothed, and as wide as Excalidraw's
--     ask(label, text, area, got): asks for a text. area: where it's going to be, in units of the plane, or nil
--     say(text): tells the user something. open(item): a double click on something without text. pick_color; saved: a previous out(), or nil
--   Tools: tools: Tools as in pdog.viewer. hands: boards.selection_tool's
--     shown() -> the board as it's seen, with what is just being drawn or erased, and what a drag moves of it, as boards.selection_tool has both. draw(list, scale, accent, paper): what is over it, such as handles
--     resize(by): the lines are so many of the offered sizes wider, or with less than 0 thinner
--     choosers(): for the colors and the width (ui.chooser). They're those of what is selected, and of what is drawn next
--     out(): these settings, to be kept. in_use(): the id of the tool, or nil
--     text_item(text) -> an Item with this text as the text tool makes it now, at 0, 0. paste(source, x, y): as boards.selection_tool has it, with the letters of that tool
local boards = require("boards.board")
local changes = require("object_store.change_tracking")
local changing = require("boards.dependent_edits")
local choosers = require("ui.chooser")
local color_choosers = require("ui.color_chooser")
local display = require("draw.list")
local drawings = require("drawings.drawing")
local json = require("web.json")
local looks = require("ui.style_sheets")
local painting = require("boards.item_renderer")
local planes = require("ui.zoomable_plane")
local selecting = require("boards.selection_tool")
local values = require("web.json_validation")

local M = {}

local abs, max, min, sqrt = math.abs, math.max, math.min, math.sqrt

--: local Json = json.Json
--: local Board = boards.Board
--: local Item = boards.Item
--: local Edit = boards.Edit
--: local Point = boards.Point
--: local Named = color_choosers.NamedColor
--: ReadOnlyModeCallbacks = { open = Function({ Optional(Item) }, { Boolean }), on_edit_refused = Function({}, {}) }
--: DrawingToolsOptions = { color_dialog = Optional(color_choosers.Dialog), plane = planes.Plane, origin = Function({}, { Number, Number }), board = Function({}, { Optional(Board) }), edit = Function({ List(Edit), String }, {}), on_displayed_board_changed = Function({}, {}), find_drag_binding_id = Function({ String }, { Optional(String) }), new_id = Function({}, { String }),
--:   read_only_mode_callbacks = Optional(ReadOnlyModeCallbacks), enabled_tool_ids = Optional(List(String)), is_selection_tool_default = Boolean, measure = drawings.TextMeasurer, color = Number, line_width = Number, text_size_per_line_width = Number, has_freehand_strokes = Boolean, palette = List(Named), ask = drawings.TextPrompt, show_message = Function({ String }, {}), open = Function({ Item }, {}), pick_color = Optional(color_choosers.ScreenColorPicker), saved_state = Optional(Json) }
--: DrawingTools = {
--:   tools = List(drawings.DrawingTool),
--:   selection_tool = selecting.Selecting,
--:   get_displayed_board = Function({}, { Optional(Board), Optional(painting.ItemTranslation) }),
--:   draw = Function({ display.DisplayList, Number, Number, Number }, {}),
--:   resize = Function({ Number }, {}),
--:   choosers = Function({}, { List(choosers.Chooser) }),
--:   serialize_state = Function({}, { Json }),
--:   get_active_tool_id = Function({}, { Optional(String) }),
--:   create_text_item = Function({ String }, { Item }),
--:   paste = Function({ Board, Number, Number }, { Number }),
--: }
-- What is being drawn: its points on the board. start: what it begins at. from, to: what the line holds on to: not where both ends are at the same.
--: ItemDraft = { discriminator = String, points = List(Point), start_item_id = Optional(String), source_item_id = Optional(String), target_item_id = Optional(String) }

-- Logical pixels: how far from an item a press still hits it; what is smaller was a click; and how far the pointer moves until a line gets another point.
local NEAR, TINY, APART = 6, 3, 1.5
local SIZES = drawings.LINE_WIDTHS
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
	--: returns(Point)
	local dx, dy = to.x - from.x, to.y - from.y
	if is == "arrow" then
		local long, step = sqrt(dx * dx + dy * dy), math.pi / 4
		local angle = math.floor(math.atan2(dy, dx) / step + 0.5) * step
		return { x = from.x + math.cos(angle) * long, y = from.y + math.sin(angle) * long }
	end
	local side = max(abs(dx), abs(dy))
	return { x = from.x + (dx < 0 and -side or side), y = from.y + (dy < 0 and -side or side) }
end

local function number_of(color)
	--: is(color, Optional(String))
	--: returns(Optional(Number))
	return color and looks.any_hex(color) or nil
end

function M.new(o)
	--: is(o, DrawingToolsOptions)
	--: returns(DrawingTools)
	local plane, noted = o.plane, changes.new()
	local stroke, fill, size = o.color, 0, o.line_width
	pcall(function()
		local f = values.expect_fields(o.saved_state)
		stroke, fill, size = values.expect_number(f.stroke), values.expect_number(f.fill), values.expect_number(f.size)
	end)
	-- using: the action of the tool in use. erased: what the eraser met since it was pressed, and erased_to: where it was last. known: the ids of what the settings were taken from.
	local using, draft, erased, erased_to, known = nil, nil, nil, nil, ""
	--: is(using, Optional(String)); is(draft, Optional(ItemDraft)); is(erased, Optional(Set(String))); is(erased_to, Optional(Point)); is(known, String)
	local made_hands = nil --: is(made_hands, Optional(selecting.Selecting))
	local viewing = o.read_only_mode_callbacks
	local function can_change()
		--: returns(Boolean)
		return using ~= nil or viewing == nil
	end
	local function chosen_ids()
		--: returns(List(String))
		return made_hands and made_hands.get_selected_ids() or {}
	end

	local function chosen()
		--: returns(List(Item))
		local board, items = o.board(), {} --: is(items, List(Item))
		if not board then return items end
		local numbers = boards.numbers(board)
		for _, id in ipairs(chosen_ids()) do
			local item = board.items[numbers[id] or 0]
			if item then items[#items + 1] = item end
		end
		return items
	end
	local function size_of(item)
		--: is(item, Item)
		--: returns(Optional(Number))
		local letters = item.content.discriminator == "text" and item.style.text_size or nil
		return letters and max(1, math.floor(letters / o.text_size_per_line_width + 0.5)) or item.style.line_width
	end
	local function changed()
		-- The settings are those of what was selected last.
		local ids = chosen_ids()
		local first = ids[1]
		local now = first and not ids[2] and first or ""
		if now ~= known then
			known = now
			local item = now ~= "" and chosen()[1] or nil
			if item then
				stroke, size = number_of(item.style.color) or stroke, size_of(item) or size
				local is_shape = item.content.discriminator == "shape"
				if is_shape then fill = number_of(item.style.fill) or 0 end
			end
		end
		noted:record_change("")
		o.on_displayed_board_changed()
	end

	local function look_of(is)
		--: is(is, String)
		--: returns(boards.ItemStyle)
		local is_filled = (is == "rectangle" or is == "ellipse") and fill >= 2 ^ 24
		return { color = looks.hex(stroke), fill = is_filled and looks.hex(fill) or nil, line_width = is ~= "text" and size or nil, opacity = nil, text_size = is == "text" and size * o.text_size_per_line_width or nil, dash = nil, align = nil, is_rounded = false }
	end
	local function free(thing, has_arrow)
		--: is(thing, Optional(String)); is(has_arrow, Boolean)
		--: returns(boards.LineEnd)
		return { connected_item_id = thing, has_arrow = has_arrow, is_aimed = thing ~= nil }
	end
	-- What this draft becomes. id: "" while it's drawn.
	local function made(id, now, board)
		--: is(id, String); is(now, ItemDraft); is(board, Board)
		--: returns(Optional(Item))
		local a, b = now.points[1], now.points[#now.points]
		if not a or not b then return nil end
		local place, points = changing.boxed(now.points) --: is(place, boards.RotatedRectangle)
		local what = nil --: is(what, Optional(boards.ItemContent))
		if now.discriminator == "pen" then what = { discriminator = "stroke", relative_points = points, is_free = o.has_freehand_strokes }
		elseif now.discriminator == "arrow" then
			local numbers = boards.numbers(board)
			local first, last = board.items[numbers[now.source_item_id or ""] or 0], board.items[numbers[now.target_item_id or ""] or 0]
			if first or last then
				local function around(item, at)
					--: is(item, Optional(Item)); is(at, Point)
					--: returns(boards.RotatedRectangle)
					return item and item.rectangle or { x = at.x, y = at.y, width = 0, height = 0, turned_radians = 0 }
				end
				local start, stop = boards.get_line_endpoints(around(first, a), around(last, b))
				place, points = changing.boxed({ first and start or a, last and stop or b })
			end
			what = { discriminator = "line", relative_points = points, source_end = free(now.source_item_id, false), target_end = free(now.target_item_id, true), text = nil, is_square = false }
		elseif now.discriminator == "ellipse" then what = { discriminator = "shape", shape = "ellipse", text = nil }
		else what = { discriminator = "shape", shape = "rectangle", text = nil } end
		if not what then return nil end
		return { id = id, rectangle = place, style = look_of(now.discriminator), metadata = { groups = {}, frame = nil, link = nil, is_locked = false }, content = what }
	end
	local function add(item, text)
		--: is(item, Item); is(text, String)
		--: returns()
		local board = o.board()
		if not board then return end
		item.metadata = { groups = {}, frame = changing.frame_at(board, item.rectangle, nil), link = nil, is_locked = false }
		o.edit({ { discriminator = "add", item = item, above_item_id = nil } }, text)
		changed()
	end

	-- Asks for the text of something that is here.
	local function ask_for(label, text, place, got)
		--: is(label, String); is(text, String); is(place, boards.RotatedRectangle); is(got, Function({ String }, {}))
		--: returns()
		local x, y = o.origin()
		o.ask(label, text, { x = place.x - x, y = place.y - y, w = place.width, h = place.height }, got)
	end
	-- A board without sizes of letters has cards instead of texts.
	local function has_cards()
		--: returns(Boolean)
		local board = o.board()
		return board ~= nil and not boards.supports_feature(board, "text_size")
	end
	local function text_item(text, x, y)
		--: is(text, String); is(x, Number); is(y, Number)
		--: returns(Item)
		local look, is_card, w, h = look_of("text"), has_cards(), CARD_WIDE, CARD_HIGH
		if is_card then look.color, look.text_size = nil, nil else w, h = o.measure(text, look.text_size or 1) end
		return { id = o.new_id(), rectangle = { x = x, y = y, width = w, height = h, turned_radians = 0 }, style = look, metadata = { groups = {}, frame = nil, link = nil, is_locked = false }, content = { discriminator = "text", text = text, is_markdown = is_card, is_wrapped = is_card } }
	end
	-- A new text that begins here.
	local function write_new(x, y)
		--: is(x, Number); is(y, Number)
		--: returns()
		local is_card = has_cards()
		if not o.board() then return end
		local height = is_card and CARD_HIGH or size * o.text_size_per_line_width * 1.25
		ask_for("Text", "", { x = x, y = y, width = is_card and CARD_WIDE or height * 6, height = height, turned_radians = 0 }, function(text)
			if text == "" then return end
			local item = text_item(text, x, y)
			add(item, "add text")
			if made_hands and (not using or using == "draw_select") then made_hands.choose({ item.id }) end
		end)
	end
	-- Asks for the text in an item, at its place; whether it can have one.
	local function write(item)
		--: is(item, Item)
		--: returns(Boolean)
		local board, what, place, old = o.board(), item.content, item.rectangle, nil --: is(old, Optional(String))
		if not board then return false end
		if what.discriminator == "text" or what.discriminator == "group" then old = what.text elseif (what.discriminator == "shape" or what.discriminator == "line") and (what.discriminator == "line" or boards.supports_feature(board, "shape text")) then old = what.text or "" else end
		if not old then return false end
		ask_for(what.discriminator == "group" and "Name" or "Text", old, place, function(new)
			if new == old then return end
			local own, edits = nil, {} --: is(own, Optional(boards.ItemContent)); is(edits, List(Edit))
			if what.discriminator == "text" then
				if new == "" then return o.edit(changing.removed(board, { item.id }), "delete item") end
				own = { discriminator = "text", text = new, is_markdown = what.is_markdown, is_wrapped = what.is_wrapped }
				local letters = item.style.text_size
				if letters and not what.is_wrapped then
					local w, h = o.measure(new, letters)
					edits[#edits + 1] = { discriminator = "place", id = item.id, rectangle = { x = place.x, y = place.y, width = w, height = h, turned_radians = place.turned_radians } }
				end
			elseif what.discriminator == "group" then own = { discriminator = "group", text = new }
			elseif what.discriminator == "shape" then own = { discriminator = "shape", shape = what.shape, text = new ~= "" and new or nil }
			elseif what.discriminator == "line" then own = { discriminator = "line", relative_points = what.relative_points, source_end = what.source_end, target_end = what.target_end, text = new ~= "" and new or nil, is_square = what.is_square }
			else end
			if own then edits[#edits + 1] = { discriminator = "what", id = item.id, content = own } end
			o.edit(edits, "change text")
		end)
		return true
	end
	local hands = selecting.new({ plane = plane, origin = o.origin, board = o.board, edit = o.edit, on_display_changed = changed, find_drag_action = o.find_drag_binding_id, new_id = o.new_id, can_change = can_change, refused = function() if viewing then viewing.on_edit_refused() end end, open = function(item)
		if viewing and not can_change() and viewing.open(item) then return end
		if can_change() and not write(item) then o.open(item) end
	end, open_empty = function(x, y)
		if can_change() then write_new(x, y) elseif viewing then viewing.open(nil) end
	end })
	made_hands = hands

	-- What is selected with other colors or another width.
	local function restyle(what, text)
		--: is(what, String); is(text, String)
		--: returns()
		if using and using ~= "draw_select" then return end
		local edits = {} --: is(edits, List(Edit))
		for _, item in ipairs(chosen()) do
			local look, place, letters = item.style, item.rectangle, nil --: is(letters, Optional(Number))
			local own = item.content
			local new = { color = look.color, fill = look.fill, line_width = look.line_width, opacity = look.opacity, text_size = look.text_size, dash = look.dash, align = look.align, is_rounded = look.is_rounded } --: is(new, boards.ItemStyle)
			if what == "color" then new.color = looks.hex(stroke)
			elseif what == "fill" then
				if own.discriminator ~= "shape" then continue end
				new.fill = fill >= 2 ^ 24 and looks.hex(fill) or nil
			elseif own.discriminator == "text" then
				if own.is_markdown then continue end
				letters = size * o.text_size_per_line_width
				new.text_size = letters
			elseif own.discriminator == "shape" or own.discriminator == "line" or own.discriminator == "stroke" then new.line_width = size
			else continue end
			edits[#edits + 1] = { discriminator = "look", id = item.id, style = new }
			local text = own.discriminator == "text" and own or nil
			if letters and text and not text.is_wrapped then
				local w, h = o.measure(text.text, letters)
				edits[#edits + 1] = { discriminator = "place", id = item.id, rectangle = { x = place.x, y = place.y, width = w, height = h, turned_radians = place.turned_radians } }
			end
		end
		if #edits > 0 then o.edit(edits, text) end
	end

	local function point_of(at)
		--: is(at, planes.PlanePointerEvent)
		--: returns(Point)
		local x, y = o.origin()
		return { x = at.x + x, y = at.y + y }
	end
	-- What an end of an arrow holds on to, if it's put here.
	local function thing_at(p, unit)
		--: is(p, Point); is(unit, Number)
		--: returns(Optional(String))
		local board = o.board()
		return board and selecting.holder(board, p.x, p.y, NEAR * unit) or nil
	end
	-- All that is on the way from the last point, as a fast pointer is only reported far apart.
	local function meet(at)
		--: is(at, planes.PlanePointerEvent)
		--: returns()
		local board, p, all = o.board(), point_of(at), erased
		local last = erased_to or p
		erased_to = p
		if not all or not board then return end
		local dx, dy = p.x - last.x, p.y - last.y
		local steps = math.ceil(sqrt(dx * dx + dy * dy) / (NEAR * at.unit)) + 1
		for i = 0, steps do
			local item = selecting.top(board, last.x + dx * i / steps, last.y + dy * i / steps, NEAR * at.unit)
			if item then all[item.id] = true end
		end
	end

	local hand = { on_pointer_down = function(at)
		local p, is = point_of(at), using and DRAWS[using]
		if using == "draw_erase" then
			erased, erased_to = {}, nil
			meet(at)
		elseif is then draft = { discriminator = is, points = is == "pen" and { p } or { p, p }, start_item_id = is == "arrow" and thing_at(p, at.unit) or nil, source_item_id = nil, target_item_id = nil } end
		changed()
	end, move = function(at)
		local p, now = point_of(at), draft
		if erased then meet(at)
		elseif now and now.discriminator ~= "text" then
			local points, last = now.points, now.points[#now.points]
			local first = points[1]
			if now.discriminator == "pen" then
				if last and abs(p.x - last.x) < APART * at.unit and abs(p.y - last.y) < APART * at.unit then return end
				points[#points + 1] = p
			elseif first then
				now.points = { first, at.shift and straight(now.discriminator, first, p) or p }
				local to = now.discriminator == "arrow" and thing_at(p, at.unit) or nil
				local is_same = to == now.start_item_id
				now.source_item_id, now.target_item_id = not is_same and now.start_item_id or nil, not is_same and to or nil
			end
		else return end
		changed()
	end, on_pointer_up = function(at)
		local now, all, board = draft, erased, o.board()
		draft, erased = nil, nil
		if all and board then
			local ids = {} --: is(ids, List(String))
			for _, item in ipairs(board.items) do if all[item.id] then ids[#ids + 1] = item.id end end
			if #ids > 0 then o.edit(changing.removed(board, ids), #ids == 1 and "erase item" or ("erase %d items"):format(#ids)) end
		elseif now and board then
			local a, b = now.points[1], now.points[#now.points]
			if now.discriminator == "text" then if a then write_new(a.x, a.y) end
			elseif now.discriminator == "pen" or a and b and max(abs(a.x - b.x), abs(a.y - b.y)) >= TINY * at.unit then
				if now.discriminator == "arrow" and not boards.supports_feature(board, "free ends") and not (now.source_item_id and now.target_item_id) then o.show_message("Arrows must connect two items here.") else
					local item = made(o.new_id(), now, board)
					if item then add(item, TEXTS[now.discriminator] or "") end
				end
			end
		end
		changed()
	end, cancel = function()
		local was = draft ~= nil or erased ~= nil
		draft, erased = nil, nil
		if was then changed() end
		return was
	end, cursor = function() return using == "draw_text" and "text" or "crosshair" end } --: is(hand, planes.PlaneTool)
	-- A drag with a key held for it (hands.hold) is the same in every tool. lent: this press is one.
	local drawing, lent = hand, false
	hand = { on_pointer_down = function(at)
		lent = hands.is_keyed()
		return (lent and hands.hand or drawing).on_pointer_down(at)
	end, move = function(at) return (lent and hands.hand or drawing).move(at) end, on_pointer_up = function(at)
		local of = lent and hands.hand or drawing
		lent = false
		return of.on_pointer_up(at)
	end, cancel = function()
		local of = lent and hands.hand or drawing
		lent = false
		return of.cancel()
	end, cursor = function(at) return (lent or hands.is_keyed()) and hands.hand.cursor(at) or drawing.cursor(at) end }

	local function press(name)
		--: is(name, String)
		--: returns(Boolean)
		if using ~= "draw_select" then return REMOVES[name] == true end
		if not REMOVES[name] then return (name ~= "escape" or #hands.get_selected_ids() > 0) and hands.key(name) end
		hands.remove()
		-- Also with nothing selected: outside of a drawing it would remove what is drawn on.
		return true
	end

	local tools = {} --: is(tools, List(drawings.DrawingTool))
	for _, id in ipairs(IDS) do
		local is_there = o.enabled_tool_ids == nil
		for _, one in ipairs(o.enabled_tool_ids or {}) do is_there = is_there or one == id end
		if not is_there then continue end
		local plane_tool = id == "draw_select" and hands.hand or hand
		tools[#tools + 1] = { id = id, is_active_after_undo = true, press = press, usage_hint = SAYS[id] or "", activate = function()
			using = id
			if id ~= "draw_select" then hands.choose({}) end
			plane:set_tool(plane_tool)
			changed()
		end, finish = function()
			plane_tool.cancel()
			using = nil
			if not o.is_selection_tool_default then hands.choose({}) end
			plane:set_tool(o.is_selection_tool_default and hands.hand or nil)
			changed()
		end, cancel_current_operation = plane_tool.cancel }
	end
	hands.hand.key = hands.key
	if o.is_selection_tool_default then plane:set_tool(hands.hand) end

	local function color_chooser(id, label, get, set, can_be_none)
		--: is(id, String); is(label, String); is(get, Function({}, { Number })); is(set, Function({ Number }, {})); is(can_be_none, Boolean)
		--: returns(choosers.Chooser)
		return color_choosers.new({ id = id, label = label, get_color = function()
			noted:read("")
			return get()
		end, set = set, list_other_choices = function() return can_be_none and { { id = "none", label = "None", color = 0, is_checked = get() == 0 } } or {} end, pick = function() set(0) end, palette = o.palette,
			ask = function(asks, text, _, got) o.ask(asks, text, nil, got) end, dialog = o.color_dialog, pick_color = o.pick_color, preview_color = nil, show_message = o.show_message })
	end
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
	local of_size = { id = "stroke_size", label = "Size", get_value_text = function()
		noted:read("")
		return tostring(size) .. " px"
	end, is_kept = function() return true end, groups = function()
		noted:read("")
		local all, is_known = {}, false --: is(all, List(choosers.Choice))
		for i, one in ipairs(SIZES) do
			all[i] = { id = tostring(one), label = tostring(one) .. " px", is_checked = one == size }
			is_known = is_known or one == size
		end
		if not is_known then all[#all + 1] = { id = tostring(size), label = tostring(size) .. " px", is_checked = true } end
		return { { label = "", discriminator = "one", choices = all } }
	end, pick = function(picked)
		for _, one in ipairs(SIZES) do if tostring(one) == picked then size = one end end
		restyle("size", "change size")
		changed()
	end } --: is(of_size, choosers.Chooser)

	return { tools = tools, selection_tool = hands, get_displayed_board = function()
		noted:read("")
		local board, moved = hands.get_displayed_board()
		local now, gone = draft, erased
		if not board or not now and not gone then return board, moved end
		local all = {} --: is(all, List(Item))
		for _, item in ipairs(board.items) do if not gone or not gone[item.id] then all[#all + 1] = item end end
		local new = now and now.discriminator ~= "text" and made("", now, board) or nil
		if new then all[#all + 1] = new end
		return { items = all, supported_features = board.supported_features, background = board.background }, moved
	end, draw = function(list, scale, accent, paper) if using == "draw_select" or not using and o.is_selection_tool_default then hands.draw(list, scale, accent, paper) end end, resize = function(by)
		if not can_change() then return end
		local at = 1
		for i, one in ipairs(SIZES) do if one <= size then at = i end end
		local new = SIZES[max(1, min(#SIZES, at + by))] or size
		if new == size then return end
		size = new
		restyle("size", "change size")
		changed()
	end, choosers = function()
		noted:read("")
		if not can_change() then return {} end
		local board, out = o.board(), {} --: is(out, List(choosers.Chooser))
		if not board or not using and #hands.get_selected_ids() == 0 then return out end
		-- All of them with each tool, so that no other button comes to lie under the pointer when the tool or the selection changes.
		if boards.supports_feature(board, "color") then out[#out + 1] = of_stroke end
		if boards.supports_feature(board, "fill") then out[#out + 1] = of_fill end
		if boards.supports_feature(board, "line_width") then out[#out + 1] = of_size end
		return out
	end, serialize_state = function() return { discriminator = "object", fields = { stroke = stroke, fill = fill, size = size } } end, get_active_tool_id = function()
		noted:read("")
		return using
	end, create_text_item = function(text) return text_item(text, 0, 0) end, paste = function(source, x, y)
		local count = hands.paste(source, x, y, size * o.text_size_per_line_width)
		changed()
		return count
	end }
end

return M
