-- What is drawn over something with a width and a height, such as a picture: a board (boards.board) in units of what is drawn on, whose items stay objects until they become part of it.
--
--   drawing.board(items) -> the Board. drawing.LETTERS: the letters of a text are this many times as large as the lines are wide
--   drawing.items_json(items), items_of(json); edits_json(edits), edits_of(json): to keep them. An error if it isn't one
--   drawing.of_shapes(json), of_change(json) -> items; the edits of a change, and those that undo it: what versions of the program before boards have kept
--     A shape there: id: a number. is: "pen", "rectangle", "ellipse", "arrow" or "text". points: the way of the pointer, two opposite corners, the start and the tip, or the top left corner. stroke, fill: 0xAARRGGBB; fill 0: none
--       size: the width of the lines, which lay inside of the corners. Texts don't say how large they are: measure(text, size of the letters) -> width, height
--   drawing.size_for(w, h) -> the width of lines that suits something of this size: one of drawing.SIZES, which are offered
local boards = require("boards.board")
local board_codec = require("boards.board_codec")
local carried = require("web.codec")
local changing = require("boards.dependent_edits")
local choosers = require("ui.chooser")
local clipboards = require("drawings.clipboard")
local json = require("web.json")
local looks = require("ui.style_sheets")
local planes = require("ui.zoomable_plane")
local saved_board = require("boards.saved_board")
local values = require("web.json_validation")

local M = {}

local abs, max, min = math.abs, math.max, math.min

--: local Json = json.Json
--: local Item = boards.Item
--: local Edit = boards.Edit
-- What the tools for drawing are for whoever has something to draw on (drawings.image_drawing).
--: DrawingTool = { yields_escape = Optional(Boolean), press = Optional(Function({ String }, { Boolean })), is_active_after_undo = Optional(Boolean), id = String, usage_hint = String, activate = Function({}, {}), finish = Function({}, {}), cancel_current_operation = Function({}, { Boolean }) }
--: TextPrompt = Function({ String, String, Optional(planes.Area), Function({ String }, {}) }, {})
--: ImageDrawing = { change_line_width_by_steps = Function({ Number }, {}), tools = List(DrawingTool), create_overlay = Function({ Number, Number }, { planes.PlaneOverlay }), create_choosers = Function({}, { List(choosers.Chooser) }), serialize_state = Function({}, { Json }), is_tool_active = Function({}, { Boolean }), list_item_bounds = Function({}, { List(planes.Area) }), is_selection_tool_active = Function({}, { Boolean }), has_selection = Function({}, { Boolean }), select_all = Function({}, {}), duplicate_selection = Function({}, {}), clipboard = clipboards.DrawingClipboard, handle_held_key = Function({ String, Boolean, Optional(String) }, { Boolean }) }
--: TextMeasurer = Function({ String, Number }, { Number, Number })
--: ReversibleEdits = { redo_edits = List(Edit), undo_edits = List(Edit) }

M.TEXT_SIZE_PER_LINE_WIDTH = 6
-- The widths that are offered, in units of what is drawn on.
local LINE_WIDTHS = { 1, 2, 4, 8, 16, 32, 64 } --: is(LINE_WIDTHS, List(Number))
M.LINE_WIDTHS = LINE_WIDTHS

local SUPPORTED_FEATURES = { "text", "shape", "stroke", "line", "turned", "free ends", "shape text", "groups", "order", "color", "fill", "line_width", "opacity", "text_size", "dash", "align", "is_rounded" } --: is(SUPPORTED_FEATURES, List(String))

function M.create_board(items)
	--: is(items, List(Item))
	--: returns(boards.Board)
	return { items = items, supported_features = SUPPORTED_FEATURES, background = nil }
end

local item_kind, edit_kind = board_codec.Item(carried.DATA_ONLY_ENDPOINT), board_codec.Edit(carried.DATA_ONLY_ENDPOINT)
local function saved(text)
	--: is(text, String)
	--: returns(Optional(Json))
	local value = json.parse(text)
	if value == nil then return nil end
	return saved_board.to_saved(value)
end
function M.serialize_items(items)
	--: is(items, List(Item))
	--: returns(Json)
	local out = {} --: is(out, List(Json))
	for _, item in ipairs(items) do out[#out + 1] = saved(item_kind.write(item, "")) end
	return { discriminator = "list", items = out }
end
function M.parse_items(value)
	--: is(value, Optional(Json))
	--: returns(List(Item))
	local items = {} --: is(items, List(Item))
	for i, one in ipairs(values.expect_items(value)) do items[i] = item_kind.read(saved_board.from_saved(one)) end
	return items
end
function M.serialize_edits(edits)
	--: is(edits, List(Edit))
	--: returns(Json)
	local out = {} --: is(out, List(Json))
	for _, edit in ipairs(edits) do out[#out + 1] = saved(edit_kind.write(edit, "")) end
	return { discriminator = "list", items = out }
end
function M.parse_edits(value)
	--: is(value, Optional(Json))
	--: returns(List(Edit))
	local edits = {} --: is(edits, List(Edit))
	for i, one in ipairs(values.expect_items(value)) do edits[i] = edit_kind.read(saved_board.from_saved(one)) end
	return edits
end

-- Before boards ------------------------------------------------------------------------------------------------

local function of_shape(value, measure)
	--: is(value, Optional(Json)); is(measure, TextMeasurer)
	--: returns(Item)
	local f, points = values.expect_fields(value), {} --: is(points, List(boards.Point))
	local items, is, size, fill, text = values.expect_items(f.points), values.expect_text(f.is), values.expect_number(f.size), values.expect_number(f.fill), values.expect_text(f.text)
	for i = 1, #items - 1, 2 do points[#points + 1] = { x = values.expect_number(items[i]), y = values.expect_number(items[i + 1]) } end
	local a, b = points[1], points[2]
	if not a then values.reject("a shape") end
	local first = a or { x = 0, y = 0 }
	local last = b or first
	local place, own = changing.boxed(points) --: is(place, boards.RotatedRectangle)
	local what = nil --: is(what, Optional(boards.ItemContent))
	local look = { color = looks.hex(values.expect_number(f.stroke)), fill = nil, line_width = size, opacity = nil, text_size = nil, dash = nil, align = nil, is_rounded = false } --: is(look, boards.ItemStyle)
	if is == "pen" then what = { discriminator = "stroke", relative_points = own, is_free = false }
	elseif is == "rectangle" or is == "ellipse" then
		local w, h = abs(first.x - last.x), abs(first.y - last.y)
		-- Now the middle of the line is on the edge.
		local inside = min(size, w, h) / 2
		place = { x = min(first.x, last.x) + inside, y = min(first.y, last.y) + inside, width = max(0, w - 2 * inside), height = max(0, h - 2 * inside), turned_radians = 0 }
		what = { discriminator = "shape", shape = is == "ellipse" and "ellipse" or "rectangle", text = nil }
		look.fill = fill >= 2 ^ 24 and looks.hex(fill) or nil
	elseif is == "arrow" and b then
		what = { discriminator = "line", relative_points = own, source_end = { connected_item_id = nil, has_arrow = false, is_aimed = false }, target_end = { connected_item_id = nil, has_arrow = true, is_aimed = false }, text = nil, is_square = false }
	elseif is == "text" then
		local letters = size * M.TEXT_SIZE_PER_LINE_WIDTH
		local w, h = measure(text, letters)
		place = { x = first.x, y = first.y, width = w, height = h, turned_radians = 0 }
		look.text_size, look.line_width = letters, nil
		what = { discriminator = "text", text = text, is_markdown = false, is_wrapped = false }
	end
	if not what then values.reject("a shape") end
	return { id = ("shape %d"):format(values.expect_number(f.id)), rectangle = place, style = look, metadata = { groups = {}, frame = nil, link = nil, is_locked = false }, content = what or { discriminator = "unknown", name = is } }
end

function M.parse_legacy_shapes(value, measure)
	--: is(value, Optional(Json)); is(measure, TextMeasurer)
	--: returns(List(Item))
	local items = {} --: is(items, List(Item))
	for _, one in ipairs(values.expect_items(value)) do items[#items + 1] = of_shape(one, measure) end
	return items
end

function M.parse_legacy_change(value, measure)
	--: is(value, Optional(Json)); is(measure, TextMeasurer)
	--: returns(ReversibleEdits)
	local f = values.expect_fields(value)
	local function edits(gone, come)
		--: is(gone, Optional(Json)); is(come, Optional(Json))
		--: returns(List(Edit))
		local out, had = {}, {} --: is(out, List(Edit)); is(had, Map(String, Item))
		for _, one in ipairs(values.expect_items(gone)) do
			local item = of_shape(values.expect_fields(one).shape, measure)
			had[item.id] = item
		end
		-- What was only changed keeps its place in the order.
		for _, one in ipairs(values.expect_items(come)) do
			local item = of_shape(values.expect_fields(one).shape, measure)
			if had[item.id] then
				had[item.id] = nil
				out[#out + 1] = { discriminator = "place", id = item.id, rectangle = item.rectangle }
				out[#out + 1] = { discriminator = "what", id = item.id, content = item.content }
				out[#out + 1] = { discriminator = "look", id = item.id, style = item.style }
			else out[#out + 1] = { discriminator = "add", item = item, above_item_id = nil } end
		end
		for id in pairs(had) do out[#out + 1] = { discriminator = "remove", id = id } end
		return out
	end
	return { redo_edits = edits(f.from, f.to), undo_edits = edits(f.to, f.from) }
end

function M.choose_line_width(w, h)
	--: is(w, Number); is(h, Number)
	--: returns(Number)
	local best = 1
	for _, one in ipairs(LINE_WIDTHS) do if one <= max(2, max(w, h) / 250) then best = one end end
	return best
end

return M
