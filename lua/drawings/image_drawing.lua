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
local display_list = require("draw.list")
local drawings = require("drawings.drawing")
local window_renderer = require("boards.window_renderer")
local elements = require("ui.elements")
local json = require("web.json")
local layouts = require("text.layout")
local gradients_and_images = require("draw.gradients_and_images")
local item_renderer = require("boards.item_renderer")
local zoomable_plane = require("ui.zoomable_plane")
local data_exchange = require("window.data_exchange")
local drawing_tools = require("drawings.drawing_tools")

local M = {}

--: local Item = boards.Item
--: ImageDrawingOptions = { plane = zoomable_plane.Plane, origin = Function({}, { Number, Number }), items = Function({}, { List(Item) }), edit = Function({ List(boards.Edit), String }, {}), find_drag_binding_id = Function({ String }, { Optional(String) }), new_id = Function({}, { String }), style = Function({ Number }, { layouts.TextStyle }), now_ms = Function({}, { Number }), size = Number,
--:   show_message = Function({ String }, {}), palette = List(color_choosers.NamedColor), ask = drawings.TextPrompt, color_dialog = Optional(color_choosers.Dialog), pick_color = Optional(color_choosers.ScreenColorPicker), saved_state = Optional(json.Json), copy = Function({ data_exchange.DataSource }, {}), read_clipboard = Function({ data_exchange.DataOfferCallback }, {}) }

local BLACK, WHITE, ACCENT = 0xff000000, 0xffffffff, 0xff2f6fe0

M.BOARD_COLORS = { ink = BLACK, muted_color = 0xff808080, line = 0xff808080, raised = WHITE, is_dark = false }
--: is(M.BOARD_COLORS, item_renderer.Colors)
local NO_FILE_PREVIEW = { name = "", image = nil, text = nil, error_message = nil } --: is(NO_FILE_PREVIEW, item_renderer.FilePreview)
M.EMPTY_FILE_SOURCES = { picture = function() return nil, "" end, file = function() return NO_FILE_PREVIEW end }
--: is(M.EMPTY_FILE_SOURCES, item_renderer.Sources)
local RENDER_OPTIONS = { background_color = nil, colors = M.BOARD_COLORS, text_halo = nil, sources = M.EMPTY_FILE_SOURCES } --: is(RENDER_OPTIONS, window_renderer.BoardRenderOptions)

function M.new(options)
	--: is(options, ImageDrawingOptions)
	--: returns(drawings.ImageDrawing)
	local version, plane_width_units = 0, 1
	-- The same one as long as nothing changes, as what is known about it is kept by it.
	local board = drawings.create_board(options.items())
	local function get_board()
		--: returns(boards.Board)
		local items = options.items()
		if board.items ~= items then
			board = drawings.create_board(items)
			version = version + 1
		end
		return board
	end
	local board_renderer = window_renderer.new(options.style, options.now_ms)
	local first_color = options.palette[1]
	local board_tools = drawing_tools.new({ plane = options.plane, origin = options.origin, board = get_board, edit = options.edit, on_displayed_board_changed = function() version = version + 1 end, find_drag_binding_id = options.find_drag_binding_id, new_id = options.new_id, enabled_tool_ids = nil, is_selection_tool_default = false, measure = function(text, size) return board_renderer.measure(text, size) end, color = first_color and first_color.color or BLACK, line_width = options.size,
		text_size_per_line_width = drawings.TEXT_SIZE_PER_LINE_WIDTH, has_freehand_strokes = false, palette = options.palette, ask = options.ask, show_message = options.show_message, open = function() end, color_dialog = options.color_dialog, pick_color = options.pick_color, saved_state = options.saved_state })
	-- The part of the board that was drawn last.
	local last_visible_box = nil --: is(last_visible_box, Optional(item_renderer.Box))
	local function draw_visible_part(list, width, height, visible_area)
		--: is(list, display_list.DisplayList); is(width, Number); is(height, Number); is(visible_area, Optional(zoomable_plane.Area))
		--: returns()
		local x, y = options.origin()
		local scale = width / plane_width_units
		last_visible_box = visible_area and { x = x + visible_area.x / scale, y = y + visible_area.y / scale, w = visible_area.w / scale, h = visible_area.h / scale } or { x = x, y = y, w = plane_width_units, h = height / scale }
		local displayed_board, item_translation = board_tools.get_displayed_board()
		if not displayed_board then return end
		local area = { x = x, y = y, w = plane_width_units, h = height / scale } --: is(area, item_renderer.Box)
		-- All at once: there is little of it.
		local is_whole = board_renderer.draw(list, displayed_board, x, y, scale, area, RENDER_OPTIONS, item_translation)
		if not is_whole then
			while not is_whole do is_whole = board_renderer.prepare_next_items() end
			board_renderer.draw(list, displayed_board, x, y, scale, area, RENDER_OPTIONS, item_translation)
		end
		board_tools.draw(list, scale, ACCENT, WHITE)
	end
	local function draw_overlay(list, width, height, _, status)
		local visible_box = status.visible_box
		draw_visible_part(list, width, height, visible_box and { x = visible_box.x, y = visible_box.y, w = visible_box.w, h = visible_box.h } or nil)
	end
	--: is(draw_overlay, elements.Draw)
	local clipboard = clipboards.new({ board = get_board, get_visible_box = function() return last_visible_box end, copy_selected_items = board_tools.selection_tool.lift, remove_selection = board_tools.selection_tool.remove, paste = board_tools.paste, text_item = board_tools.create_text_item, measure = function(text, size) return board_renderer.measure(text, size) end,
		copy = options.copy, read_clipboard = options.read_clipboard, show_message = options.show_message, read_pasted_items = nil, find_board_address = nil })
	return { clipboard = clipboard, tools = board_tools.tools, change_line_width_by_steps = board_tools.resize, create_choosers = board_tools.choosers, serialize_state = board_tools.serialize_state, create_overlay = function(w)
		plane_width_units = w
		board_tools.get_active_tool_id()
		get_board()
		return { draw = draw_overlay, version = version }
	end, is_tool_active = function() return board_tools.get_active_tool_id() ~= nil end, is_selection_tool_active = function() return board_tools.get_active_tool_id() == "draw_select" end, has_selection = function() return board_tools.selection_tool.get_selected_ids()[1] ~= nil end, select_all = board_tools.selection_tool.choose_all, duplicate_selection = board_tools.selection_tool.duplicate, handle_held_key = function(id, is_down, input) return not (is_down and board_tools.get_active_tool_id() == nil) and board_tools.selection_tool.handle_drag_key(id, is_down, input) end, list_item_bounds = function()
		local x, y = options.origin()
		local out = {} --: is(out, List(zoomable_plane.Area))
		for _, item in ipairs(get_board().items) do
			local box, line = item_renderer.find_bounding_box(drawings.create_board({ item })), (item.style.line_width or 0) / 2
			if box then out[#out + 1] = { x = box.x - x - line, y = box.y - y - line, w = box.w + 2 * line, h = box.h + 2 * line } end
		end
		return out
	end }
end

return M
