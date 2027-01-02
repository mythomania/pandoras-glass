-- Drawing over an image: the tools (drawings.drawing_tools) for a board that has no file, and an overlay that shows it
-- (boards.window_renderer).
local color_choosers = require("ui.color_chooser")
local boards = require("boards.board")
local clipboards = require("drawings.clipboard")
local display_lists = require("draw.display_list")
local drawings = require("drawings.drawing")
local window_renderer = require("boards.window_renderer")
local elements = require("ui.elements")
local json = require("web.json")
local layouts = require("text.layout")
local paints = require("draw.paint")
local item_renderer = require("boards.item_renderer")
local zoomable_plane = require("ui.zoomable_plane")
local data_exchange = require("window.data_exchange")
local drawing_tools = require("drawings.drawing_tools")

local M = {}

--: local Item = boards.Item
-- get_items(): what is drawn over the image now. It returns the same list until something changes.
-- apply_edits(edits, label): get_items() has to return the changed items afterwards.
-- get_text_style(size): as boards.window_renderer needs it.
-- The other options are those of drawings.drawing_tools and drawings.clipboard.
--: ImageDrawingOptions = {
--:   plane = zoomable_plane.PlaneView, get_origin = Function({}, { Number, Number }), get_items = Function({}, { List(Item) }),
--:   apply_edits = Function({ List(boards.Edit), String }, {}), find_drag_binding_id = Function({ String }, { Optional(String) }),
--:   create_id = Function({}, { String }), get_text_style = Function({ Number }, { layouts.TextStyle }), now_ms = Function({}, { Number }),
--:   initial_line_width = Number, show_message = Function({ String }, {}), palette = List(color_choosers.NamedColor),
--:   ask_for_text = drawings.TextPrompt, color_dialog = Optional(color_choosers.ColorDialog),
--:   pick_color = Optional(color_choosers.ScreenColorPicker), saved_state = Optional(json.Json),
--:   write_clipboard = Function({ data_exchange.DataSource }, {}), read_clipboard = Function({ data_exchange.DataOfferCallback }, {}),
--: }
--: is_data_type(ImageDrawingOptions)

local BLACK, WHITE, ACCENT = 0xff000000, 0xffffffff, 0xff2f6fe0

-- For boards.item_renderer: the background is unknown, so nothing is adapted to it, and there are no other files.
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
	-- The same board as long as nothing changes, as the renderer caches by it.
	local board = drawings.create_board(options.get_items())
	local function get_board()
		--: returns(boards.Board)
		local items = options.get_items()
		if board.items ~= items then
			board = drawings.create_board(items)
			version = version + 1
		end
		return board
	end
	local board_renderer = window_renderer.new(options.get_text_style, options.now_ms)
	local first_color = options.palette[1]
	local board_tools = drawing_tools.new({ plane = options.plane, get_origin = options.get_origin, get_board = get_board, apply_edits = options.apply_edits, on_displayed_board_changed = function() version = version + 1 end, find_drag_binding_id = options.find_drag_binding_id, create_id = options.create_id, enabled_tool_ids = nil, is_selection_tool_default = false, measure_text = function(text, size) return board_renderer.measure(text, size) end, initial_color = first_color and first_color.color or BLACK, initial_line_width = options.initial_line_width,
		text_size_per_line_width = drawings.TEXT_SIZE_PER_LINE_WIDTH, has_freehand_strokes = false, palette = options.palette, ask_for_text = options.ask_for_text, show_message = options.show_message, open_item = function() end, color_dialog = options.color_dialog, pick_color = options.pick_color, saved_state = options.saved_state })
	-- The part of the board that was drawn last.
	local last_visible_box = nil --: is(last_visible_box, Optional(item_renderer.Box))
	local function draw_visible_part(list, width, height, visible_area)
		--: is(list, display_lists.DisplayList); is(width, Number); is(height, Number); is(visible_area, Optional(zoomable_plane.PlaneArea))
		--: returns()
		local x, y = options.get_origin()
		local scale = width / plane_width_units
		last_visible_box = visible_area and { x = x + visible_area.x / scale, y = y + visible_area.y / scale, w = visible_area.width / scale, h = visible_area.height / scale } or { x = x, y = y, w = plane_width_units, h = height / scale }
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
		draw_visible_part(list, width, height, visible_box and { x = visible_box.x, y = visible_box.y, width = visible_box.width, height = visible_box.height } or nil)
	end
	--: is(draw_overlay, elements.DrawFunction)
	local clipboard = clipboards.new({ get_board = get_board, get_visible_box = function() return last_visible_box end, copy_selected_items = board_tools.selection_tool.lift, remove_selection = board_tools.selection_tool.remove, paste_board = board_tools.paste, create_text_item = board_tools.create_text_item, measure_text = function(text, size) return board_renderer.measure(text, size) end,
		write_clipboard = options.write_clipboard, read_clipboard = options.read_clipboard, show_message = options.show_message, read_pasted_items = nil, find_board_address = nil })
	return { clipboard = clipboard, tools = board_tools.tools, change_line_width_by_steps = board_tools.change_line_width_by_steps, list_choosers = board_tools.list_choosers, serialize_state = board_tools.serialize_state, create_overlay = function(width)
		plane_width_units = width
		board_tools.get_active_tool_id()
		get_board()
		return { draw = draw_overlay, version = version }
	end, is_tool_active = function() return board_tools.get_active_tool_id() ~= nil end, is_selection_tool_active = function() return board_tools.get_active_tool_id() == "draw_select" end, has_selection = function() return board_tools.selection_tool.get_selected_ids()[1] ~= nil end, select_all = board_tools.selection_tool.choose_all, duplicate_selection = board_tools.selection_tool.duplicate, handle_held_key = function(id, is_down, input) return not (is_down and board_tools.get_active_tool_id() == nil) and board_tools.selection_tool.handle_drag_key(id, is_down, input) end, list_item_bounds = function()
		local x, y = options.get_origin()
		local out = {} --: is(out, List(zoomable_plane.PlaneArea))
		for _, item in ipairs(get_board().items) do
			local box, line = item_renderer.find_bounding_box(drawings.create_board({ item })), (item.style.line_width or 0) / 2
			if box then out[#out + 1] = { x = box.x - x - line, y = box.y - y - line, width = box.w + 2 * line, height = box.h + 2 * line } end
		end
		return out
	end }
end

return M
