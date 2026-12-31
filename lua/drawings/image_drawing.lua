-- Drawing over a picture: the tools (drawings.drawing_tools) with a board as large as is needed, and what is seen of it (boards.window_renderer).
--
--   on_picture.new(options) -> a drawing.Drawing. Options: those of the tools that are its own matter, and
--     items(), edit(edits, text): what is drawn over it now, and how that is changed: it has to be in items() afterwards. style: of letters, as boards.window_renderer has it. now_ms
--     copy, copied: of pdog.viewer's Around, for the clipboard
--   Drawing: tools: Tools as in pdog.viewer. over(w, h): what is seen over a plane of this size, for ui.page_description' Plane
--     resize, choosers, out: as drawings.drawing_tools has them. is_drawing(): whether one of the tools is in use; is_selecting(): the one for selecting. is_selected(): whether something is. select_all(), duplicate(). boxes(): where the items are, in units of the plane
--     clipboard: drawings.clipboard's, for what is selected. Of what another program gives, only text becomes an item
--   on_picture.COLORS, SOURCES: how boards.item_renderer draws it: the colors are those of the items, whatever is behind them, and there is nothing of other files
local color_choosers = require("ui.color_chooser")
local boards = require("boards.board")
local clipboards = require("drawings.clipboard")
local display = require("draw.list")
local drawings = require("drawings.drawing")
local drawn = require("boards.window_renderer")
local elements = require("ui.elements")
local json = require("web.json")
local layouts = require("text.layout")
local paints = require("draw.gradients_and_images")
local painting = require("boards.item_renderer")
local planes = require("ui.zoomable_plane")
local selections = require("window.data_exchange")
local tools = require("drawings.drawing_tools")

local M = {}

--: local Item = boards.Item
--: ImageDrawingOptions = { plane = planes.Plane, origin = Function({}, { Number, Number }), items = Function({}, { List(Item) }), edit = Function({ List(boards.Edit), String }, {}), find_drag_binding_id = Function({ String }, { Optional(String) }), new_id = Function({}, { String }), style = Function({ Number }, { layouts.TextStyle }), now_ms = Function({}, { Number }), size = Number,
--:   show_message = Function({ String }, {}), palette = List(color_choosers.NamedColor), ask = drawings.TextPrompt, color_dialog = Optional(color_choosers.Dialog), pick_color = Optional(color_choosers.ScreenColorPicker), saved_state = Optional(json.Json), copy = Function({ selections.DataSource }, {}), read_clipboard = Function({ selections.DataOfferCallback }, {}) }

local BLACK, WHITE, ACCENT = 0xff000000, 0xffffffff, 0xff2f6fe0

M.BOARD_COLORS = { ink = BLACK, muted_color = 0xff808080, line = 0xff808080, raised = WHITE, is_dark = false }
--: is(M.BOARD_COLORS, painting.Colors)
local NOT_HERE = { name = "", image = nil, text = nil, error_message = nil } --: is(NOT_HERE, painting.FilePreview)
M.EMPTY_FILE_SOURCES = { picture = function() return nil, "" end, file = function() return NOT_HERE end }
--: is(M.EMPTY_FILE_SOURCES, painting.Sources)
local RENDER_OPTIONS = { background_color = nil, colors = M.BOARD_COLORS, text_halo = nil, sources = M.EMPTY_FILE_SOURCES } --: is(RENDER_OPTIONS, drawn.BoardRenderOptions)

function M.new(o)
	--: is(o, ImageDrawingOptions)
	--: returns(drawings.ImageDrawing)
	local version, units = 0, 1
	-- The same one as long as nothing changes, as what is known about it is kept by it.
	local board = drawings.create_board(o.items())
	local function now()
		--: returns(boards.Board)
		local items = o.items()
		if board.items ~= items then
			board = drawings.create_board(items)
			version = version + 1
		end
		return board
	end
	local painter = drawn.new(o.style, o.now_ms)
	local first_color = o.palette[1]
	local all = tools.new({ plane = o.plane, origin = o.origin, board = now, edit = o.edit, on_displayed_board_changed = function() version = version + 1 end, find_drag_binding_id = o.find_drag_binding_id, new_id = o.new_id, enabled_tool_ids = nil, is_selection_tool_default = false, measure = function(text, size) return painter.measure(text, size) end, color = first_color and first_color.color or BLACK, line_width = o.size,
		text_size_per_line_width = drawings.TEXT_SIZE_PER_LINE_WIDTH, has_freehand_strokes = false, palette = o.palette, ask = o.ask, show_message = o.show_message, open = function() end, color_dialog = o.color_dialog, pick_color = o.pick_color, saved_state = o.saved_state })
	-- The part of the board that was drawn last.
	local seen_last = nil --: is(seen_last, Optional(painting.Box))
	local function draw(list, w, h, seen)
		--: is(list, display.DisplayList); is(w, Number); is(h, Number); is(seen, Optional(planes.Area))
		--: returns()
		local x, y = o.origin()
		local scale = w / units
		seen_last = seen and { x = x + seen.x / scale, y = y + seen.y / scale, w = seen.w / scale, h = seen.h / scale } or { x = x, y = y, w = units, h = h / scale }
		local shown, moved = all.get_displayed_board()
		if not shown then return end
		local area = { x = x, y = y, w = units, h = h / scale } --: is(area, painting.Box)
		-- All at once: there is little of it.
		local is_whole = painter.draw(list, shown, x, y, scale, area, RENDER_OPTIONS, moved)
		if not is_whole then
			while not is_whole do is_whole = painter.prepare_next_items() end
			painter.draw(list, shown, x, y, scale, area, RENDER_OPTIONS, moved)
		end
		all.draw(list, scale, ACCENT, WHITE)
	end
	local function draws(list, w, h, _, status)
		local seen = status.visible_box
		draw(list, w, h, seen and { x = seen.x, y = seen.y, w = seen.w, h = seen.h } or nil)
	end
	--: is(draws, elements.Draw)
	local clipboard = clipboards.new({ board = now, get_visible_box = function() return seen_last end, copy_selected_items = all.selection_tool.lift, remove_selection = all.selection_tool.remove, paste = all.paste, text_item = all.create_text_item, measure = function(text, size) return painter.measure(text, size) end,
		copy = o.copy, read_clipboard = o.read_clipboard, show_message = o.show_message, read_pasted_items = nil, find_board_address = nil })
	return { clipboard = clipboard, tools = all.tools, change_line_width_by_steps = all.resize, create_choosers = all.choosers, serialize_state = all.serialize_state, create_overlay = function(w)
		units = w
		all.get_active_tool_id()
		now()
		return { draw = draws, version = version }
	end, is_tool_active = function() return all.get_active_tool_id() ~= nil end, is_selection_tool_active = function() return all.get_active_tool_id() == "draw_select" end, has_selection = function() return all.selection_tool.get_selected_ids()[1] ~= nil end, select_all = all.selection_tool.choose_all, duplicate_selection = all.selection_tool.duplicate, handle_held_key = function(id, is_down, input) return not (is_down and all.get_active_tool_id() == nil) and all.selection_tool.handle_drag_key(id, is_down, input) end, list_item_bounds = function()
		local x, y = o.origin()
		local out = {} --: is(out, List(planes.Area))
		for _, item in ipairs(now().items) do
			local box, line = painting.find_bounding_box(drawings.create_board({ item })), (item.style.line_width or 0) / 2
			if box then out[#out + 1] = { x = box.x - x - line, y = box.y - y - line, w = box.w + 2 * line, h = box.h + 2 * line } end
		end
		return out
	end }
end

return M
