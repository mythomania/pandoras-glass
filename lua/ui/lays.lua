-- The layouts that a look can choose. Each is a module that implements it for windows and as CSS for
-- pages. To add one, write a module of the same form and add a line here.
--
--   lays.of(lay) -> arrangement (ui.layouts.layout_interface); always the same one for the same table
--   lays.NONE: the default if a look doesn't specify one: children below each other
local wrapping_row = require("ui.layouts.wrapping_row")
local column = require("ui.layouts.column")
local grid_areas = require("ui.layouts.grid_areas")
local tile_grid = require("ui.layouts.tile_grid")
local layout_interface = require("ui.layouts.layout_interface")

local M = {}

--: LayoutStyle = OneOf(column.ColumnStyle, wrapping_row.WrappingRowStyle, grid_areas.GridAreasStyle, tile_grid.TileGridStyle)

local layouts_by_style = {}
--: is(layouts_by_style, Map(LayoutStyle, layout_interface.Layout))

local function create_layout(layout_style)
	--: is(layout_style, LayoutStyle)
	--: returns(layout_interface.Layout)
	if layout_style.discriminator == "down" then return column.create_layout(layout_style)
	elseif layout_style.discriminator == "across" then return wrapping_row.create_layout(layout_style)
	elseif layout_style.discriminator == "places" then return grid_areas.create_layout(layout_style)
	else return tile_grid.create_layout(layout_style) end
end

M.DEFAULT_LAYOUT = column.create_layout({ discriminator = "down" })

function M.get_layout(layout_style)
	--: is(layout_style, LayoutStyle)
	--: returns(layout_interface.Layout)
	local layout = layouts_by_style[layout_style]
	if not layout then
		layout = create_layout(layout_style)
		layouts_by_style[layout_style] = layout
	end
	return layout
end

return M
