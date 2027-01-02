-- A view that scrolls a single element, instead of the items of a source.
local controls = require("ui.control")
local elements = require("ui.elements")
local scroll_bars = require("ui.bar")
local style_sheets = require("ui.style_sheets")

local M = {}

-- The items of a view with a single element.
local SINGLE_ITEM_SOURCE = { count_items = function() return 1 end, find_key_at = function() return "all" end, find_index_of = function(key) return 1, key == "all" end,
	get_name = function() return "" end }
--: is(SINGLE_ITEM_SOURCE, controls.ItemSource)
local function create_empty_drawing()
	--: returns(elements.Element)
	return { discriminator = "drawing", width = 0, height = 0, draw = function() end, draw_arguments = {} }
end

function M.create_single_element_view(element, scrolling_layout, scroll_bar_state, should_fit_content, anchored_style_sheet)
	--: is(anchored_style_sheet, Optional(style_sheets.StyleSheet))
	--: is(element, elements.Element)
	--: is(scrolling_layout, elements.ScrollingLayout)
	--: is(scroll_bar_state, scroll_bars.ScrollBarState)
	--: is(should_fit_content, Boolean)
	--: returns(elements.Element)
	return { discriminator = "view", key = "all", single_element = element, item_source = SINGLE_ITEM_SOURCE, create_item_element = create_empty_drawing, scrolling_layout = scrolling_layout, scroll_bar_state = scroll_bar_state, should_fit_content = should_fit_content, anchored_style_sheet = anchored_style_sheet }
end

return M
