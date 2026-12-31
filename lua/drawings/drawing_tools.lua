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
local change_tracking = require("object_store.change_tracking")
local dependent_edits = require("boards.dependent_edits")
local chooser = require("ui.chooser")
local color_choosers = require("ui.color_chooser")
local display_lists = require("draw.display_list")
local drawings = require("drawings.drawing")
local json = require("web.json")
local style_sheets = require("ui.style_sheets")
local item_renderer = require("boards.item_renderer")
local zoomable_plane = require("ui.zoomable_plane")
local selection_tool = require("boards.selection_tool")
local json_validation = require("web.json_validation")

local M = {}

local abs, max, min, sqrt = math.abs, math.max, math.min, math.sqrt

--: local Json = json.Json
--: local Board = boards.Board
--: local Item = boards.Item
--: local Edit = boards.Edit
--: local Point = boards.Point
--: local NamedColor = color_choosers.NamedColor
--: ReadOnlyModeCallbacks = { open = Function({ Optional(Item) }, { Boolean }), on_edit_refused = Function({}, {}) }
--: DrawingToolsOptions = { color_dialog = Optional(color_choosers.Dialog), plane = zoomable_plane.Plane, origin = Function({}, { Number, Number }), board = Function({}, { Optional(Board) }), edit = Function({ List(Edit), String }, {}), on_displayed_board_changed = Function({}, {}), find_drag_binding_id = Function({ String }, { Optional(String) }), new_id = Function({}, { String }),
--:   read_only_mode_callbacks = Optional(ReadOnlyModeCallbacks), enabled_tool_ids = Optional(List(String)), is_selection_tool_default = Boolean, measure = drawings.TextMeasurer, color = Number, line_width = Number, text_size_per_line_width = Number, has_freehand_strokes = Boolean, palette = List(NamedColor), ask = drawings.TextPrompt, show_message = Function({ String }, {}), open = Function({ Item }, {}), pick_color = Optional(color_choosers.ScreenColorPicker), saved_state = Optional(Json) }
--: DrawingTools = {
--:   tools = List(drawings.DrawingTool),
--:   selection_tool = selection_tool.Selecting,
--:   get_displayed_board = Function({}, { Optional(Board), Optional(item_renderer.ItemTranslation) }),
--:   draw = Function({ display_lists.DisplayList, Number, Number, Number }, {}),
--:   resize = Function({ Number }, {}),
--:   choosers = Function({}, { List(chooser.Chooser) }),
--:   serialize_state = Function({}, { Json }),
--:   get_active_tool_id = Function({}, { Optional(String) }),
--:   create_text_item = Function({ String }, { Item }),
--:   paste = Function({ Board, Number, Number }, { Number }),
--: }
-- What is being drawn: its points on the board. start: what it begins at. from, to: what the line holds on to: not where both ends are at the same.
--: ItemDraft = { discriminator = String, points = List(Point), start_item_id = Optional(String), source_item_id = Optional(String), target_item_id = Optional(String) }

-- Logical pixels: how far from an item a press still hits it; what is smaller was a click; and how far the pointer moves until a line gets another point.
local HIT_DISTANCE_PX, MIN_DRAG_PX, MIN_POINT_DISTANCE_PX = 6, 3, 1.5
local LINE_WIDTHS = drawings.LINE_WIDTHS
-- A card that a click makes, on a board whose texts are cards.
local CARD_WIDTH, CARD_HEIGHT = 260, 80
-- The action of each tool, and what it draws, if anything.
local TOOL_IDS = { "draw_select", "draw_pen", "draw_rectangle", "draw_ellipse", "draw_arrow", "draw_text", "draw_erase" } --: is(TOOL_IDS, List(String))
local DRAFT_KIND_BY_TOOL_ID = { draw_pen = "pen", draw_rectangle = "rectangle", draw_ellipse = "ellipse", draw_arrow = "arrow", draw_text = "text" } --: is(DRAFT_KIND_BY_TOOL_ID, Map(String, String))
local EDIT_LABEL_BY_DRAFT_KIND = { pen = "add line", rectangle = "add rectangle", ellipse = "add ellipse", arrow = "add arrow", text = "add text" } --: is(EDIT_LABEL_BY_DRAFT_KIND, Map(String, String))
local USAGE_HINT_BY_TOOL_ID = { draw_select = "Click to select, drag to move, double-click to change the text", draw_erase = "Click or drag over items to erase them", draw_pen = "Drag to draw", draw_rectangle = "Drag to draw. Hold Shift for a square",
	draw_ellipse = "Drag to draw. Hold Shift for a circle", draw_arrow = "Drag from the start to the tip. Hold Shift for steps of 45°", draw_text = "Click where the text begins" } --: is(USAGE_HINT_BY_TOOL_ID, Map(String, String))
local REMOVAL_KEYS = { delete = true, backspace = true, ["shift+delete"] = true } --: is(REMOVAL_KEYS, Set(String))

-- The point that Shift makes of the second one.
local function constrain_point(draft_kind, start, stop)
	--: is(draft_kind, String); is(start, Point); is(stop, Point)
	--: returns(Point)
	local dx, dy = stop.x - start.x, stop.y - start.y
	if draft_kind == "arrow" then
		local length, angle_step = sqrt(dx * dx + dy * dy), math.pi / 4
		local angle = math.floor(math.atan2(dy, dx) / angle_step + 0.5) * angle_step
		return { x = start.x + math.cos(angle) * length, y = start.y + math.sin(angle) * length }
	end
	local side = max(abs(dx), abs(dy))
	return { x = start.x + (dx < 0 and -side or side), y = start.y + (dy < 0 and -side or side) }
end

local function parse_color(color)
	--: is(color, Optional(String))
	--: returns(Optional(Number))
	return color and style_sheets.any_hex(color) or nil
end

function M.new(options)
	--: is(options, DrawingToolsOptions)
	--: returns(DrawingTools)
	local plane, change_tracker = options.plane, change_tracking.new()
	local stroke_color, fill_color, line_width = options.color, 0, options.line_width
	pcall(function()
		local fields = json_validation.expect_fields(options.saved_state)
		stroke_color, fill_color, line_width = json_validation.expect_number(fields.stroke), json_validation.expect_number(fields.fill), json_validation.expect_number(fields.size)
	end)
	-- using: the action of the tool in use. erased: what the eraser met since it was pressed, and erased_to: where it was last. known: the ids of what the settings were taken from.
	local active_tool_id, draft, erased_ids, last_erased_point, settings_source_id = nil, nil, nil, nil, ""
	--: is(active_tool_id, Optional(String)); is(draft, Optional(ItemDraft)); is(erased_ids, Optional(Set(String))); is(last_erased_point, Optional(Point)); is(settings_source_id, String)
	local created_selection_tool = nil --: is(created_selection_tool, Optional(selection_tool.Selecting))
	local read_only_mode = options.read_only_mode_callbacks
	local function can_change()
		--: returns(Boolean)
		return active_tool_id ~= nil or read_only_mode == nil
	end
	local function get_selected_ids()
		--: returns(List(String))
		return created_selection_tool and created_selection_tool.get_selected_ids() or {}
	end

	local function get_selected_items()
		--: returns(List(Item))
		local board, items = options.board(), {} --: is(items, List(Item))
		if not board then return items end
		local index_by_id = boards.numbers(board)
		for _, id in ipairs(get_selected_ids()) do
			local item = board.items[index_by_id[id] or 0]
			if item then items[#items + 1] = item end
		end
		return items
	end
	local function get_line_width(item)
		--: is(item, Item)
		--: returns(Optional(Number))
		local text_size = item.content.discriminator == "text" and item.style.text_size or nil
		return text_size and max(1, math.floor(text_size / options.text_size_per_line_width + 0.5)) or item.style.line_width
	end
	local function handle_change()
		-- The settings are those of what was selected last.
		local selected_ids = get_selected_ids()
		local first_id = selected_ids[1]
		local source_id = first_id and not selected_ids[2] and first_id or ""
		if source_id ~= settings_source_id then
			settings_source_id = source_id
			local item = source_id ~= "" and get_selected_items()[1] or nil
			if item then
				stroke_color, line_width = parse_color(item.style.color) or stroke_color, get_line_width(item) or line_width
				local is_shape = item.content.discriminator == "shape"
				if is_shape then fill_color = parse_color(item.style.fill) or 0 end
			end
		end
		change_tracker:record_change("")
		options.on_displayed_board_changed()
	end

	local function create_style(draft_kind)
		--: is(draft_kind, String)
		--: returns(boards.ItemStyle)
		local is_filled = (draft_kind == "rectangle" or draft_kind == "ellipse") and fill_color >= 2 ^ 24
		return { color = style_sheets.hex(stroke_color), fill = is_filled and style_sheets.hex(fill_color) or nil, line_width = draft_kind ~= "text" and line_width or nil, opacity = nil, text_size = draft_kind == "text" and line_width * options.text_size_per_line_width or nil, dash = nil, align = nil, is_rounded = false }
	end
	local function create_line_end(item_id, has_arrow)
		--: is(item_id, Optional(String)); is(has_arrow, Boolean)
		--: returns(boards.LineEnd)
		return { connected_item_id = item_id, has_arrow = has_arrow, is_aimed = item_id ~= nil }
	end
	-- What this draft becomes. id: "" while it's drawn.
	local function create_item_from_draft(id, current_draft, board)
		--: is(id, String); is(current_draft, ItemDraft); is(board, Board)
		--: returns(Optional(Item))
		local first_point, last_point = current_draft.points[1], current_draft.points[#current_draft.points]
		if not first_point or not last_point then return nil end
		local rectangle, relative_points = dependent_edits.boxed(current_draft.points) --: is(rectangle, boards.RotatedRectangle)
		local content = nil --: is(content, Optional(boards.ItemContent))
		if current_draft.discriminator == "pen" then content = { discriminator = "stroke", relative_points = relative_points, is_free = options.has_freehand_strokes }
		elseif current_draft.discriminator == "arrow" then
			local index_by_id = boards.numbers(board)
			local source_item, target_item = board.items[index_by_id[current_draft.source_item_id or ""] or 0], board.items[index_by_id[current_draft.target_item_id or ""] or 0]
			if source_item or target_item then
				local function get_end_rectangle(item, point)
					--: is(item, Optional(Item)); is(point, Point)
					--: returns(boards.RotatedRectangle)
					return item and item.rectangle or { x = point.x, y = point.y, width = 0, height = 0, turned_radians = 0 }
				end
				local start, stop = boards.get_line_endpoints(get_end_rectangle(source_item, first_point), get_end_rectangle(target_item, last_point))
				rectangle, relative_points = dependent_edits.boxed({ source_item and start or first_point, target_item and stop or last_point })
			end
			content = { discriminator = "line", relative_points = relative_points, source_end = create_line_end(current_draft.source_item_id, false), target_end = create_line_end(current_draft.target_item_id, true), text = nil, is_square = false }
		elseif current_draft.discriminator == "ellipse" then content = { discriminator = "shape", shape = "ellipse", text = nil }
		else content = { discriminator = "shape", shape = "rectangle", text = nil } end
		if not content then return nil end
		return { id = id, rectangle = rectangle, style = create_style(current_draft.discriminator), metadata = { groups = {}, frame = nil, link = nil, is_locked = false }, content = content }
	end
	local function add_item(item, edit_label)
		--: is(item, Item); is(edit_label, String)
		--: returns()
		local board = options.board()
		if not board then return end
		item.metadata = { groups = {}, frame = dependent_edits.frame_at(board, item.rectangle, nil), link = nil, is_locked = false }
		options.edit({ { discriminator = "add", item = item, above_item_id = nil } }, edit_label)
		handle_change()
	end

	-- Asks for the text of something that is here.
	local function ask_for_text(label, text, rectangle, callback)
		--: is(label, String); is(text, String); is(rectangle, boards.RotatedRectangle); is(callback, Function({ String }, {}))
		--: returns()
		local x, y = options.origin()
		options.ask(label, text, { x = rectangle.x - x, y = rectangle.y - y, w = rectangle.width, h = rectangle.height }, callback)
	end
	-- A board without sizes of letters has cards instead of texts.
	local function has_cards()
		--: returns(Boolean)
		local board = options.board()
		return board ~= nil and not boards.supports_feature(board, "text_size")
	end
	local function create_text_item(text, x, y)
		--: is(text, String); is(x, Number); is(y, Number)
		--: returns(Item)
		local style, is_card, width, height = create_style("text"), has_cards(), CARD_WIDTH, CARD_HEIGHT
		if is_card then style.color, style.text_size = nil, nil else width, height = options.measure(text, style.text_size or 1) end
		return { id = options.new_id(), rectangle = { x = x, y = y, width = width, height = height, turned_radians = 0 }, style = style, metadata = { groups = {}, frame = nil, link = nil, is_locked = false }, content = { discriminator = "text", text = text, is_markdown = is_card, is_wrapped = is_card } }
	end
	-- A new text that begins here.
	local function ask_for_new_text(x, y)
		--: is(x, Number); is(y, Number)
		--: returns()
		local is_card = has_cards()
		if not options.board() then return end
		local height = is_card and CARD_HEIGHT or line_width * options.text_size_per_line_width * 1.25
		ask_for_text("Text", "", { x = x, y = y, width = is_card and CARD_WIDTH or height * 6, height = height, turned_radians = 0 }, function(text)
			if text == "" then return end
			local item = create_text_item(text, x, y)
			add_item(item, "add text")
			if created_selection_tool and (not active_tool_id or active_tool_id == "draw_select") then created_selection_tool.choose({ item.id }) end
		end)
	end
	-- Asks for the text in an item, at its place; whether it can have one.
	local function edit_item_text(item)
		--: is(item, Item)
		--: returns(Boolean)
		local board, content, rectangle, old_text = options.board(), item.content, item.rectangle, nil --: is(old_text, Optional(String))
		if not board then return false end
		if content.discriminator == "text" or content.discriminator == "group" then old_text = content.text elseif (content.discriminator == "shape" or content.discriminator == "line") and (content.discriminator == "line" or boards.supports_feature(board, "shape text")) then old_text = content.text or "" else end
		if not old_text then return false end
		ask_for_text(content.discriminator == "group" and "Name" or "Text", old_text, rectangle, function(new_text)
			if new_text == old_text then return end
			local new_content, edits = nil, {} --: is(new_content, Optional(boards.ItemContent)); is(edits, List(Edit))
			if content.discriminator == "text" then
				if new_text == "" then return options.edit(dependent_edits.removed(board, { item.id }), "delete item") end
				new_content = { discriminator = "text", text = new_text, is_markdown = content.is_markdown, is_wrapped = content.is_wrapped }
				local text_size = item.style.text_size
				if text_size and not content.is_wrapped then
					local width, height = options.measure(new_text, text_size)
					edits[#edits + 1] = { discriminator = "place", id = item.id, rectangle = { x = rectangle.x, y = rectangle.y, width = width, height = height, turned_radians = rectangle.turned_radians } }
				end
			elseif content.discriminator == "group" then new_content = { discriminator = "group", text = new_text }
			elseif content.discriminator == "shape" then new_content = { discriminator = "shape", shape = content.shape, text = new_text ~= "" and new_text or nil }
			elseif content.discriminator == "line" then new_content = { discriminator = "line", relative_points = content.relative_points, source_end = content.source_end, target_end = content.target_end, text = new_text ~= "" and new_text or nil, is_square = content.is_square }
			else end
			if new_content then edits[#edits + 1] = { discriminator = "what", id = item.id, content = new_content } end
			options.edit(edits, "change text")
		end)
		return true
	end
	local selection = selection_tool.new({ plane = plane, origin = options.origin, board = options.board, edit = options.edit, on_display_changed = handle_change, find_drag_action = options.find_drag_binding_id, new_id = options.new_id, can_change = can_change, refused = function() if read_only_mode then read_only_mode.on_edit_refused() end end, open = function(item)
		if read_only_mode and not can_change() and read_only_mode.open(item) then return end
		if can_change() and not edit_item_text(item) then options.open(item) end
	end, open_empty = function(x, y)
		if can_change() then ask_for_new_text(x, y) elseif read_only_mode then read_only_mode.open(nil) end
	end })
	created_selection_tool = selection

	-- What is selected with other colors or another width.
	local function apply_settings_to_selection(changed_setting, edit_label)
		--: is(changed_setting, String); is(edit_label, String)
		--: returns()
		if active_tool_id and active_tool_id ~= "draw_select" then return end
		local edits = {} --: is(edits, List(Edit))
		for _, item in ipairs(get_selected_items()) do
			local style, rectangle, text_size = item.style, item.rectangle, nil --: is(text_size, Optional(Number))
			local content = item.content
			local new_style = { color = style.color, fill = style.fill, line_width = style.line_width, opacity = style.opacity, text_size = style.text_size, dash = style.dash, align = style.align, is_rounded = style.is_rounded } --: is(new_style, boards.ItemStyle)
			if changed_setting == "color" then new_style.color = style_sheets.hex(stroke_color)
			elseif changed_setting == "fill" then
				if content.discriminator ~= "shape" then continue end
				new_style.fill = fill_color >= 2 ^ 24 and style_sheets.hex(fill_color) or nil
			elseif content.discriminator == "text" then
				if content.is_markdown then continue end
				text_size = line_width * options.text_size_per_line_width
				new_style.text_size = text_size
			elseif content.discriminator == "shape" or content.discriminator == "line" or content.discriminator == "stroke" then new_style.line_width = line_width
			else continue end
			edits[#edits + 1] = { discriminator = "look", id = item.id, style = new_style }
			local text_content = content.discriminator == "text" and content or nil
			if text_size and text_content and not text_content.is_wrapped then
				local width, height = options.measure(text_content.text, text_size)
				edits[#edits + 1] = { discriminator = "place", id = item.id, rectangle = { x = rectangle.x, y = rectangle.y, width = width, height = height, turned_radians = rectangle.turned_radians } }
			end
		end
		if #edits > 0 then options.edit(edits, edit_label) end
	end

	local function get_board_point(event)
		--: is(event, zoomable_plane.PlanePointerEvent)
		--: returns(Point)
		local x, y = options.origin()
		return { x = event.x + x, y = event.y + y }
	end
	-- What an end of an arrow holds on to, if it's put here.
	local function find_item_to_connect(point, units_per_pixel)
		--: is(point, Point); is(units_per_pixel, Number)
		--: returns(Optional(String))
		local board = options.board()
		return board and selection_tool.holder(board, point.x, point.y, HIT_DISTANCE_PX * units_per_pixel) or nil
	end
	-- All that is on the way from the last point, as a fast pointer is only reported far apart.
	local function erase_items_on_way(event)
		--: is(event, zoomable_plane.PlanePointerEvent)
		--: returns()
		local board, point, ids_to_erase = options.board(), get_board_point(event), erased_ids
		local previous_point = last_erased_point or point
		last_erased_point = point
		if not ids_to_erase or not board then return end
		local dx, dy = point.x - previous_point.x, point.y - previous_point.y
		local step_count = math.ceil(sqrt(dx * dx + dy * dy) / (HIT_DISTANCE_PX * event.unit)) + 1
		for step = 0, step_count do
			local item = selection_tool.top(board, previous_point.x + dx * step / step_count, previous_point.y + dy * step / step_count, HIT_DISTANCE_PX * event.unit)
			if item then ids_to_erase[item.id] = true end
		end
	end

	local draw_tool = { on_pointer_down = function(event)
		local point, draft_kind = get_board_point(event), active_tool_id and DRAFT_KIND_BY_TOOL_ID[active_tool_id]
		if active_tool_id == "draw_erase" then
			erased_ids, last_erased_point = {}, nil
			erase_items_on_way(event)
		elseif draft_kind then draft = { discriminator = draft_kind, points = draft_kind == "pen" and { point } or { point, point }, start_item_id = draft_kind == "arrow" and find_item_to_connect(point, event.unit) or nil, source_item_id = nil, target_item_id = nil } end
		handle_change()
	end, move = function(event)
		local point, current_draft = get_board_point(event), draft
		if erased_ids then erase_items_on_way(event)
		elseif current_draft and current_draft.discriminator ~= "text" then
			local points, last_point = current_draft.points, current_draft.points[#current_draft.points]
			local first_point = points[1]
			if current_draft.discriminator == "pen" then
				if last_point and abs(point.x - last_point.x) < MIN_POINT_DISTANCE_PX * event.unit and abs(point.y - last_point.y) < MIN_POINT_DISTANCE_PX * event.unit then return end
				points[#points + 1] = point
			elseif first_point then
				current_draft.points = { first_point, event.shift and constrain_point(current_draft.discriminator, first_point, point) or point }
				local target_item_id = current_draft.discriminator == "arrow" and find_item_to_connect(point, event.unit) or nil
				local is_same = target_item_id == current_draft.start_item_id
				current_draft.source_item_id, current_draft.target_item_id = not is_same and current_draft.start_item_id or nil, not is_same and target_item_id or nil
			end
		else return end
		handle_change()
	end, on_pointer_up = function(event)
		local finished_draft, ids_to_erase, board = draft, erased_ids, options.board()
		draft, erased_ids = nil, nil
		if ids_to_erase and board then
			local ids = {} --: is(ids, List(String))
			for _, item in ipairs(board.items) do if ids_to_erase[item.id] then ids[#ids + 1] = item.id end end
			if #ids > 0 then options.edit(dependent_edits.removed(board, ids), #ids == 1 and "erase item" or ("erase %d items"):format(#ids)) end
		elseif finished_draft and board then
			local first_point, last_point = finished_draft.points[1], finished_draft.points[#finished_draft.points]
			if finished_draft.discriminator == "text" then if first_point then ask_for_new_text(first_point.x, first_point.y) end
			elseif finished_draft.discriminator == "pen" or first_point and last_point and max(abs(first_point.x - last_point.x), abs(first_point.y - last_point.y)) >= MIN_DRAG_PX * event.unit then
				if finished_draft.discriminator == "arrow" and not boards.supports_feature(board, "free ends") and not (finished_draft.source_item_id and finished_draft.target_item_id) then options.show_message("Arrows must connect two items here.") else
					local item = create_item_from_draft(options.new_id(), finished_draft, board)
					if item then add_item(item, EDIT_LABEL_BY_DRAFT_KIND[finished_draft.discriminator] or "") end
				end
			end
		end
		handle_change()
	end, cancel = function()
		local was_active = draft ~= nil or erased_ids ~= nil
		draft, erased_ids = nil, nil
		if was_active then handle_change() end
		return was_active
	end, cursor = function() return active_tool_id == "draw_text" and "text" or "crosshair" end } --: is(draw_tool, zoomable_plane.PlaneTool)
	-- A drag with a key held for it (hands.hold) is the same in every tool. lent: this press is one.
	local plain_draw_tool, is_selecting_with_key = draw_tool, false
	draw_tool = { on_pointer_down = function(event)
		is_selecting_with_key = selection.is_keyed()
		return (is_selecting_with_key and selection.hand or plain_draw_tool).on_pointer_down(event)
	end, move = function(event) return (is_selecting_with_key and selection.hand or plain_draw_tool).move(event) end, on_pointer_up = function(at)
		local pressed_tool = is_selecting_with_key and selection.hand or plain_draw_tool
		is_selecting_with_key = false
		return pressed_tool.on_pointer_up(at)
	end, cancel = function()
		local pressed_tool = is_selecting_with_key and selection.hand or plain_draw_tool
		is_selecting_with_key = false
		return pressed_tool.cancel()
	end, cursor = function(event) return (is_selecting_with_key or selection.is_keyed()) and selection.hand.cursor(event) or plain_draw_tool.cursor(event) end }

	local function handle_key(key_name)
		--: is(key_name, String)
		--: returns(Boolean)
		if active_tool_id ~= "draw_select" then return REMOVAL_KEYS[key_name] == true end
		if not REMOVAL_KEYS[key_name] then return (key_name ~= "escape" or #selection.get_selected_ids() > 0) and selection.key(key_name) end
		selection.remove()
		-- Also with nothing selected: outside of a drawing it would remove what is drawn on.
		return true
	end

	local tools = {} --: is(tools, List(drawings.DrawingTool))
	for _, id in ipairs(TOOL_IDS) do
		local is_enabled = options.enabled_tool_ids == nil
		for _, enabled_id in ipairs(options.enabled_tool_ids or {}) do is_enabled = is_enabled or enabled_id == id end
		if not is_enabled then continue end
		local plane_tool = id == "draw_select" and selection.hand or draw_tool
		tools[#tools + 1] = { id = id, is_active_after_undo = true, press = handle_key, usage_hint = USAGE_HINT_BY_TOOL_ID[id] or "", activate = function()
			active_tool_id = id
			if id ~= "draw_select" then selection.choose({}) end
			plane:set_tool(plane_tool)
			handle_change()
		end, finish = function()
			plane_tool.cancel()
			active_tool_id = nil
			if not options.is_selection_tool_default then selection.choose({}) end
			plane:set_tool(options.is_selection_tool_default and selection.hand or nil)
			handle_change()
		end, cancel_current_operation = plane_tool.cancel }
	end
	selection.hand.key = selection.key
	if options.is_selection_tool_default then plane:set_tool(selection.hand) end

	local function color_chooser(id, label, get_color, set_color, can_be_none)
		--: is(id, String); is(label, String); is(get_color, Function({}, { Number })); is(set_color, Function({ Number }, {})); is(can_be_none, Boolean)
		--: returns(chooser.Chooser)
		return color_choosers.new({ id = id, label = label, get_color = function()
			change_tracker:read("")
			return get_color()
		end, set = set_color, list_other_choices = function() return can_be_none and { { id = "none", label = "None", color = 0, is_checked = get_color() == 0 } } or {} end, pick = function() set_color(0) end, palette = options.palette,
			ask = function(question, text, _, callback) options.ask(question, text, nil, callback) end, dialog = options.color_dialog, pick_color = options.pick_color, preview_color = nil, show_message = options.show_message })
	end
	local stroke_color_chooser = color_chooser("stroke_color", "Color", function() return stroke_color end, function(color)
		stroke_color = color
		apply_settings_to_selection("color", "change color")
		handle_change()
	end, false)
	local fill_color_chooser = color_chooser("fill_color", "Fill", function() return fill_color end, function(color)
		fill_color = color
		apply_settings_to_selection("fill", "change fill")
		handle_change()
	end, true)
	local line_width_chooser = { id = "stroke_size", label = "Size", get_value_text = function()
		change_tracker:read("")
		return tostring(line_width) .. " px"
	end, is_kept = function() return true end, groups = function()
		change_tracker:read("")
		local choices, is_known = {}, false --: is(choices, List(chooser.Choice))
		for index, offered_width in ipairs(LINE_WIDTHS) do
			choices[index] = { id = tostring(offered_width), label = tostring(offered_width) .. " px", is_checked = offered_width == line_width }
			is_known = is_known or offered_width == line_width
		end
		if not is_known then choices[#choices + 1] = { id = tostring(line_width), label = tostring(line_width) .. " px", is_checked = true } end
		return { { label = "", discriminator = "one", choices = choices } }
	end, pick = function(picked)
		for _, offered_width in ipairs(LINE_WIDTHS) do if tostring(offered_width) == picked then line_width = offered_width end end
		apply_settings_to_selection("size", "change size")
		handle_change()
	end } --: is(line_width_chooser, chooser.Chooser)

	return { tools = tools, selection_tool = selection, get_displayed_board = function()
		change_tracker:read("")
		local board, item_translation = selection.get_displayed_board()
		local current_draft, ids_to_erase = draft, erased_ids
		if not board or not current_draft and not ids_to_erase then return board, item_translation end
		local items = {} --: is(items, List(Item))
		for _, item in ipairs(board.items) do if not ids_to_erase or not ids_to_erase[item.id] then items[#items + 1] = item end end
		local draft_item = current_draft and current_draft.discriminator ~= "text" and create_item_from_draft("", current_draft, board) or nil
		if draft_item then items[#items + 1] = draft_item end
		return { items = items, supported_features = board.supported_features, background = board.background }, item_translation
	end, draw = function(list, scale, accent, paper) if active_tool_id == "draw_select" or not active_tool_id and options.is_selection_tool_default then selection.draw(list, scale, accent, paper) end end, resize = function(step_count)
		if not can_change() then return end
		local index = 1
		for candidate, offered_width in ipairs(LINE_WIDTHS) do if offered_width <= line_width then index = candidate end end
		local new_width = LINE_WIDTHS[max(1, min(#LINE_WIDTHS, index + step_count))] or line_width
		if new_width == line_width then return end
		line_width = new_width
		apply_settings_to_selection("size", "change size")
		handle_change()
	end, choosers = function()
		change_tracker:read("")
		if not can_change() then return {} end
		local board, shown_choosers = options.board(), {} --: is(shown_choosers, List(chooser.Chooser))
		if not board or not active_tool_id and #selection.get_selected_ids() == 0 then return shown_choosers end
		-- All of them with each tool, so that no other button comes to lie under the pointer when the tool or the selection changes.
		if boards.supports_feature(board, "color") then shown_choosers[#shown_choosers + 1] = stroke_color_chooser end
		if boards.supports_feature(board, "fill") then shown_choosers[#shown_choosers + 1] = fill_color_chooser end
		if boards.supports_feature(board, "line_width") then shown_choosers[#shown_choosers + 1] = line_width_chooser end
		return shown_choosers
	end, serialize_state = function() return { discriminator = "object", fields = { stroke = stroke_color, fill = fill_color, size = line_width } } end, get_active_tool_id = function()
		change_tracker:read("")
		return active_tool_id
	end, create_text_item = function(text) return create_text_item(text, 0, 0) end, paste = function(source, x, y)
		local count = selection.paste(source, x, y, line_width * options.text_size_per_line_width)
		handle_change()
		return count
	end }
end

return M
