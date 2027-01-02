-- Layouts for elements (LayoutManager and ScrollingLayout in ui.elements). Programs can also create their own, which don't have to be
-- registered.
local controls = require("ui.control")
local scroll_bars = require("ui.bar")
local elements = require("ui.elements")
local zoomable_planes = require("ui.zoomable_plane")

local key_navigation_steps = require("ui.key_navigation_steps")

local M = {}

local ceil, floor, max, min, huge = math.ceil, math.floor, math.max, math.min, math.huge

-- flex_factors: by child index, the share of the remaining space. Children without a factor get the size that they need.

-- Returns a layout that places children below each other.
function M.create_column_layout(gap_px, flex_factors)
	--: is(gap_px, Number)
	--: is(flex_factors, Optional(List(Number)))
	--: returns(elements.LayoutManager)
	return {
		measure_intrinsic_widths = function(children)
			local min_width, max_width = 0, 0
			for i = 1, children.count do
				local child = children.get_child(i)
				local child_min_width, child_max_width = child:measure_intrinsic_widths()
				min_width, max_width = max(min_width, child_min_width), max(max_width, child_max_width)
			end
			return min_width, max_width
		end,
		place_children = function(children, available_space)
			local used_height, total_flex_factor = max(0, children.count - 1) * gap_px, 0
			for i = 1, children.count do
				local child = children.get_child(i)
				local flex_factor = flex_factors and flex_factors[i] or 0
				total_flex_factor = total_flex_factor + flex_factor
				if flex_factor == 0 or not available_space.height then
					local _, height = child:measure(available_space.width, nil)
					used_height = used_height + height
				end
			end
			local y, spare_height = 0, max(0, (available_space.height or 0) - used_height)
			for i = 1, children.count do
				local child = children.get_child(i)
				local flex_factor, assigned_height = flex_factors and flex_factors[i] or 0, nil
				if flex_factor > 0 and available_space.height then assigned_height = spare_height * flex_factor / total_flex_factor end
				local width, child_height = child:measure(available_space.width, assigned_height)
				child:set_position(available_space.is_right_to_left and available_space.width - width or 0, y)
				y = y + (assigned_height or child_height) + gap_px
			end
			return available_space.width, max(0, y - gap_px)
		end,
	}
end

-- Returns a layout for three children: a header, the main content, and a sidebar with this width. The sidebar is beside the main content,
-- or below it if the available width is less than min_two_column_width_px. The main content and the sidebar have a fixed height.
function M.create_sidebar_layout(width, min_two_column_width_px)
	--: is(width, Number)
	--: is(min_two_column_width_px, Number)
	--: returns(elements.LayoutManager)
	return {
		measure_intrinsic_widths = function(children)
			local min_width, max_width = children.get_child(1):measure_intrinsic_widths()
			return min_width, max_width
		end,
		place_children = function(children, available_space)
			local header, main, sidebar = children.get_child(1), children.get_child(2), children.get_child(3)
			local header_width, y = header:measure(available_space.width, nil)
			header:set_position(available_space.is_right_to_left and available_space.width - header_width or 0, 0)
			local remaining_height = max(0, (available_space.height or 0) - y)
			if available_space.width < min_two_column_width_px then
				main:measure(available_space.width, remaining_height * 3 / 5)
				main:set_position(0, y)
				sidebar:measure(available_space.width, remaining_height * 2 / 5)
				sidebar:set_position(0, y + remaining_height * 3 / 5)
			else
				main:measure(available_space.width - width, remaining_height)
				main:set_position(available_space.is_right_to_left and width or 0, y)
				sidebar:measure(width, remaining_height)
				sidebar:set_position(available_space.is_right_to_left and 0 or available_space.width - width, y)
			end
			return available_space.width, y + remaining_height
		end,
	}
end

-- Returns a layout that places children beside each other in reading direction, vertically centered. If there isn't enough space, each
-- child gets narrower in proportion to how much it can shrink.
function M.create_row_layout(gap_px, flex_factors)
	--: is(gap_px, Number)
	--: is(flex_factors, Optional(List(Number)))
	--: returns(elements.LayoutManager)
	return {
		measure_intrinsic_widths = function(children)
			local min_width, max_width = max(0, children.count - 1) * gap_px, max(0, children.count - 1) * gap_px
			for i = 1, children.count do
				local child = children.get_child(i)
				local child_min_width, child_max_width = child:measure_intrinsic_widths()
				min_width, max_width = min_width + child_min_width, max_width + child_max_width
			end
			return min_width, max_width
		end,
		place_children = function(children, available_space)
			local min_total_width, max_total_width, total_flex_factor = max(0, children.count - 1) * gap_px, max(0, children.count - 1) * gap_px, 0
			for i = 1, children.count do
				local child = children.get_child(i)
				local child_min_width, child_max_width = child:measure_intrinsic_widths()
				min_total_width, max_total_width, total_flex_factor = min_total_width + child_min_width, max_total_width + child_max_width, total_flex_factor + (flex_factors and flex_factors[i] or 0)
			end
			local shrink_ratio = max_total_width > min_total_width and min(1, max(0, max_total_width - available_space.width) / (max_total_width - min_total_width)) or 0
			local spare_width = max(0, available_space.width - max_total_width)
			local height, assigned_widths, measured_widths, heights = 0, {}, {}, {}
			--: is(assigned_widths, List(Number))
			--: is(measured_widths, List(Number))
			--: is(heights, List(Number))
			for i = 1, children.count do
				local child = children.get_child(i)
				local child_min_width, child_max_width = child:measure_intrinsic_widths()
				local assigned_width = child_max_width - (child_max_width - child_min_width) * shrink_ratio + (total_flex_factor > 0 and spare_width * (flex_factors and flex_factors[i] or 0) / total_flex_factor or 0)
				local measured_width, child_height = child:measure(assigned_width, available_space.height)
				assigned_widths[i], measured_widths[i], heights[i], height = assigned_width, measured_width, child_height, max(height, child_height)
			end
			local x = 0
			for i = 1, children.count do
				local child = children.get_child(i)
				local assigned_width, child_height = assigned_widths[i] or 0, heights[i] or 0
				child:set_position(available_space.is_right_to_left and available_space.width - x - (measured_widths[i] or 0) or x, (height - child_height) / 2)
				x = x + assigned_width + gap_px
			end
			return total_flex_factor > 0 and available_space.width or min(available_space.width, x - gap_px), height
		end,
	}
end

-- Returns a layout in which the last child with a padding determines the size, and the others fill the whole area behind it.
function M.create_padded_layout(horizontal_padding_px, vertical_padding_px)
	--: is(horizontal_padding_px, Number)
	--: is(vertical_padding_px, Number)
	--: returns(elements.LayoutManager)
	return {
		measure_intrinsic_widths = function(children)
			if children.count == 0 then return 0, 0 end
			local child = children.get_child(children.count)
			local child_min_width, width = child:measure_intrinsic_widths()
			return child_min_width + 2 * horizontal_padding_px, width + 2 * horizontal_padding_px
		end,
		place_children = function(children, available_space)
			if children.count == 0 then return 0, 0 end
			local child = children.get_child(children.count)
			local width, height = child:measure(max(0, available_space.width - 2 * horizontal_padding_px), available_space.height and max(0, available_space.height - 2 * vertical_padding_px) or nil)
			child:set_position(horizontal_padding_px, vertical_padding_px)
			width, height = width + 2 * horizontal_padding_px, max(available_space.height or 0, height + 2 * vertical_padding_px)
			for i = 1, children.count - 1 do
				local other_child = children.get_child(i)
				other_child:measure(width, height)
				other_child:set_position(0, 0)
			end
			return width, height
		end,
	}
end

-- Places the items of a view below each other. Starts at an item whose position is known, and continues in both directions until the view
-- is full. So the heights of invisible items don't have to be known, and visible items don't move when such a height turns out to be
-- different.
-- While scrolling, it measures the skipped items for at most one view height. It assumes that the others have the average height of these,
-- because nothing that was visible before stays visible anyway.
-- leading_space_px, trailing_space_px: scroll with the items.
local function place_visible_lines(children, space, first_index, first_offset_px, leading_space_px, trailing_space_px)
	--: is(children, elements.LayoutChildren)
	--: is(space, elements.AvailableSpace)
	--: is(first_index, Number)
	--: is(first_offset_px, Number)
	--: is(leading_space_px, Number)
	--: is(trailing_space_px, Number)
	--: returns(Number, Number)
	local height, count, max_overscroll_before = space.height or 0, children.count, space.max_overscroll_before or 0
	if count == 0 then return 1, 0 end
	first_index = max(1, min(first_index, count))
	local function measure_item_height(index)
		--: is(index, Number)
		--: returns(Number)
		local _, item_height = children.get_child(index):measure(space.width, nil)
		return item_height
	end
	while true do
		local measured_count, measured_height = 0, 0
		while first_offset_px > 0 and first_index > 1 do
			first_index = first_index - 1
			local item_height = measure_item_height(first_index)
			first_offset_px, measured_height, measured_count = first_offset_px - item_height, measured_height + item_height, measured_count + 1
			if measured_height >= height and first_offset_px > 0 then
				local skip = min(first_index - 1, floor(first_offset_px * measured_count / measured_height))
				first_index, first_offset_px, measured_height = first_index - skip, first_offset_px - skip * measured_height / measured_count, -huge
			end
		end
		first_offset_px = min(first_offset_px, first_index == 1 and leading_space_px + max_overscroll_before or 0)
		-- Not checked with visible_index: items of height 0 at the top move it past the first item.
		local layout_pass_starts_at_top_of_content = first_index == 1 and first_offset_px >= leading_space_px
		local visible_index, visible_offset, y = first_index, first_offset_px, first_offset_px
		measured_count, measured_height = 0, 0
		while first_index <= count and y < height do
			local child = children.get_child(first_index)
			local width, item_height = child:measure(space.width, nil)
			-- Narrower items are aligned with the side where reading starts.
			child:set_position(space.is_right_to_left and space.width - width or 0, y)
			y, first_index, measured_height, measured_count = y + item_height, first_index + 1, measured_height + item_height, measured_count + 1
			if measured_height >= height and y < 0 then
				local skip = min(count - first_index, floor(-y * measured_count / measured_height))
				first_index, y, measured_height = first_index + skip, y + skip * measured_height / measured_count, -huge
			end
			if y <= 0 and first_index <= count then visible_index, visible_offset = first_index, y end
		end
		if first_index > count then y = y + trailing_space_px + (space.max_overscroll_after or 0) end
		if y >= height or layout_pass_starts_at_top_of_content then return visible_index, visible_offset end
		-- The content ends above the bottom of the view, although there is more above.
		first_index, first_offset_px = visible_index, visible_offset + height - y
	end
end

-- compute_column_count: returns the number of columns for a size.
local function create_key_navigation(compute_column_count)
	--: is(compute_column_count, Function({ elements.AvailableSpace }, { Number }))
	--: returns(Function({ String, elements.AvailableSpace, Number, Number, Number }, { Optional(Number) }))
	return function(key, available_space, visible_count, index, count)
		return key_navigation_steps.find_item_delta(key, compute_column_count(available_space), available_space.is_right_to_left, visible_count, index, count)
	end
end

-- Several items beside each other, as one item for place_visible_lines(). It includes the space below the row.
local ItemRow = {}
ItemRow.__index = ItemRow

function ItemRow:measure_intrinsic_widths() return 0, self.column_width end
function ItemRow:get_min_and_empty_width()
	--: returns(Optional(Number), Number)
	return nil, 0
end

function ItemRow:measure(width, _)
	--: is(width, Number)
	--: is(_, Optional(Number))
	--: returns(Number, Number)
	local height, has_equal_heights, items = 0, true, self.items
	--: is(items, elements.LayoutChildren)
	for i = self.first_index, self.last_index do
		local _, item_height = items.get_child(i):measure(self.column_width, nil)
		has_equal_heights = has_equal_heights and (i == self.first_index or item_height == height)
		height = max(height, item_height)
	end
	self.common_item_height = not has_equal_heights and height or nil
	return width, height + self.space_below_px
end

function ItemRow:set_position(_, y)
	--: is(_, Number)
	--: is(y, Number)
	--: returns()
	for i = self.first_index, self.last_index do
		local column = i - self.first_index
		-- Items that are narrower than the column are aligned with the side where reading starts.
		local child = self.items.get_child(i)
		local width = child:measure(self.column_width, self.common_item_height)
		child:set_position((self.is_right_to_left and self.column_count - 1 - column or column) * (self.column_width + self.gap_px) + (self.is_right_to_left and self.column_width - width or 0), y)
	end
end
function ItemRow:get_content_height()
	--: returns(Optional(Number))
	return nil
end
--: extends(ItemRow, elements.LayoutChild)
local function layout_child_from_item_row(line)
	--: is(line, ItemRow)
	--: returns(elements.LayoutChild)
	return line
end

-- Returns a layout for a view with columns of the same width, as many as fit with this minimum width. Each row is as high as its highest
-- item. min_column_width_px: nil for a single column. ui.layouts.tile_grid and ui.layouts.column do the same for small numbers of elements
-- that don't scroll.
function M.create_scrolling_grid_layout(min_column_width_px, gap_px, leading_space_px, trailing_space_px)
	--: is(min_column_width_px, Optional(Number))
	--: is(gap_px, Number)
	--: is(leading_space_px, Optional(Number))
	--: is(trailing_space_px, Optional(Number))
	--: returns(elements.ScrollingLayout)
	local space_before, space_after = leading_space_px or 0, trailing_space_px or 0
	local function compute_column_count(available_space)
		--: is(available_space, elements.AvailableSpace)
		--: returns(Number)
		return min_column_width_px and max(1, floor((available_space.width + gap_px) / (min_column_width_px + gap_px) + 1e-6)) or 1
	end
	return { find_item_delta_for_key = create_key_navigation(compute_column_count), leading_space_px = space_before, trailing_space_px = space_after, place_visible_items = function(items, available_space, index, offset)
		local column_count, count = compute_column_count(available_space), items.count
		if column_count == 1 and gap_px == 0 then return place_visible_lines(items, available_space, index, offset, space_before, space_after) end
		local column_width, row_count, rows_by_index = (available_space.width - (column_count - 1) * gap_px) / column_count, ceil(count / column_count), {}
		--: is(rows_by_index, Map(Number, elements.LayoutChild))
		local function get_row(row_index)
			--: is(row_index, Number)
			--: returns(elements.LayoutChild)
			local layout_child = rows_by_index[row_index]
			if layout_child then return layout_child end
			local new_row = layout_child_from_item_row(setmetatable({ items = items, first_index = (row_index - 1) * column_count + 1, last_index = min(count, row_index * column_count), column_width = column_width,
				gap_px = gap_px, space_below_px = row_index < row_count and gap_px or 0, is_right_to_left = available_space.is_right_to_left, column_count = column_count, common_item_height = nil }, ItemRow))
			rows_by_index[row_index] = new_row
			return new_row
		end
		local row_index, row_offset = place_visible_lines({ count = row_count, get_child = get_row }, available_space, floor((index - 1) / column_count) + 1, offset, space_before, space_after)
		return (row_index - 1) * column_count + 1, row_offset
	end }
end

-- For a view with a single item that can be larger than the view, such as a text. The item is at least as high as the view.
M.single_item_layout = { place_visible_items = function(items, available_space, _, offset)
	if items.count == 0 then return 1, 0 end
	local child, height = items.get_child(1), available_space.height or 0
	local _, item_height = child:measure(available_space.width, available_space.height)
	-- Never scroll above the start, because a gap above a text looks wrong.
	offset = max(min(offset, 0), min(0, height - item_height) - (available_space.max_overscroll_after or 0))
	child:set_position(0, offset)
	return 1, offset
end, find_item_delta_for_key = function() return nil end }
--: is(M.single_item_layout, elements.ScrollingLayout)

-- Returns the layout for the view of a plane. Its only item is as large as the scaled plane. content_width, content_height: in units of the
-- plane. view_path: identifies the view for the horizontal scroll bar. get_plane_content: returns the marks on the plane.
function M.create_plane_layout(plane, content_width, content_height, horizontal_scroll_bar, view_path, get_plane_content)
	--: is(plane, zoomable_planes.PlaneView)
	--: is(content_width, Number)
	--: is(content_height, Number)
	--: is(horizontal_scroll_bar, scroll_bars.ScrollBarState)
	--: is(view_path, String)
	--: is(get_plane_content, Function({}, { zoomable_planes.PlaneContent }))
	--: returns(elements.ScrollingLayout)
	return { place_visible_items = function(items, available_space, _, offset)
		plane.changes:record_read("wanted")
		plane:scroll_to_active_mark(get_plane_content())
		horizontal_scroll_bar.changes:record_read("wanted")
		local view_size, x, requested_visible_start = { width = available_space.width, height = available_space.height or 0 }, available_space.horizontal_scroll_position or 0, horizontal_scroll_bar.requested_visible_start
		--: is(view_size, zoomable_planes.ViewSize)
		local width, height = plane:compute_scaled_size(content_width, content_height, view_size)
		if requested_visible_start then x, horizontal_scroll_bar.requested_visible_start = available_space.is_right_to_left and available_space.width - width + requested_visible_start * width or -requested_visible_start * width, nil end
		local left, top
		left, top, available_space.horizontal_scroll_position = plane:update_layout(content_width, content_height, view_size, available_space.is_right_to_left, x, offset)
		-- update_layout() may have changed the scale.
		width, height = plane:compute_scaled_size(content_width, content_height, view_size)
		local child = items.get_child(1)
		child:measure(width, height)
		child:set_position(left, top)
		horizontal_scroll_bar:set_visible_range(view_path, max(0, -left) / width, min(width, available_space.width - left) / width)
		return 1, top
	end, find_item_delta_for_key = function() return nil end }
end

-- Returns the layout for the content of a plane: the first child is the picture, and the others are placed in these areas above it.
-- plane_width, plane_height: in units of the plane.
function M.create_plane_content_layout(areas, plane_width, plane_height)
	--: is(areas, List(zoomable_planes.PlaneArea))
	--: is(plane_width, Number)
	--: is(plane_height, Number)
	--: returns(elements.LayoutManager)
	return {
		measure_intrinsic_widths = function() return 0, 0 end,
		place_children = function(children, available_space)
			local width, height = available_space.width, available_space.height or 0
			for i = 1, children.count do
				local child, area = children.get_child(i), areas[i - 1]
				if area then
					child:measure(area.width * width / plane_width, area.height * height / plane_height)
					child:set_position(area.x * width / plane_width, area.y * height / plane_height)
				else
					child:measure(width, height)
					child:set_position(0, 0)
				end
			end
			return width, height
		end,
	}
end

local ITEM_DELTA_BY_KEY = { up = -1, down = 1 }
--: is(ITEM_DELTA_BY_KEY, Map(String, Number))

M.scrolling_list_layout = { place_visible_items = function(items, available_space, index, offset) return place_visible_lines(items, available_space, index, offset, 0, 0) end, find_item_delta_for_key = function(key, _, visible_count)
	return ITEM_DELTA_BY_KEY[key] or key == "page_down" and max(1, visible_count - 1) or key == "page_up" and -max(1, visible_count - 1) or nil
end }
--: is(M.scrolling_list_layout, elements.ScrollingLayout)

-- The following functions place an overlay (OverlayPlacement.measure_and_place). They keep it within the bounds of the UI.

local function place_within_ui(child, width, height, x, y, space)
	--: is(child, elements.LayoutChild)
	--: is(width, Number)
	--: is(height, Number)
	--: is(x, Number)
	--: is(y, Number)
	--: is(space, elements.AvailableSpace)
	--: returns()
	child:set_position(max(0, min(x, space.width - width)), max(0, min(y, (space.height or 0) - height)))
end

local function measure_overlay(child, min_width, available_space)
	--: is(child, elements.LayoutChild)
	--: is(min_width, Number)
	--: is(available_space, elements.AvailableSpace)
	--: returns(Number, Number)
	local _, width = child:measure_intrinsic_widths()
	local assigned_width = min(available_space.width, max(min_width, width))
	local measured_width, measured_height = child:measure(assigned_width, nil)
	if available_space.height and measured_height > available_space.height then measured_width, measured_height = child:measure(assigned_width, available_space.height) end
	return measured_width, measured_height
end

-- Places it below the element that it belongs to, or above it if there is only space there. It's at least as wide as that element.
function M.place_below(child, anchor_box, space)
	--: is(child, elements.LayoutChild)
	--: is(anchor_box, controls.Box)
	--: is(space, elements.AvailableSpace)
	--: returns()
	local width, overlay_height = measure_overlay(child, anchor_box.width, space)
	local y, height = anchor_box.y + anchor_box.height, space.height or 0
	if y + overlay_height > height and anchor_box.y - overlay_height >= 0 then y = anchor_box.y - overlay_height end
	place_within_ui(child, width, overlay_height, space.is_right_to_left and anchor_box.x + anchor_box.width - width or anchor_box.x, y, space)
end

-- Places it after the element in reading direction, or before it if there is only space there. For submenus.
function M.place_beside(child, anchor_box, space)
	--: is(child, elements.LayoutChild)
	--: is(anchor_box, controls.Box)
	--: is(space, elements.AvailableSpace)
	--: returns()
	local width, height = measure_overlay(child, 0, space)
	local left, right = anchor_box.x - width, anchor_box.x + anchor_box.width
	local x = right
	if space.is_right_to_left and left >= 0 or right + width > space.width and left >= 0 then x = left end
	place_within_ui(child, width, height, x, anchor_box.y, space)
end

-- Returns a function that places its corner at a point relative to the element. For context menus.
function M.create_placement_at_point(x, y)
	--: is(x, Number)
	--: is(y, Number)
	--: returns(Function({ elements.LayoutChild, controls.Box, elements.AvailableSpace }, {}))
	return function(child, anchor_box, available_space)
		local width, height = measure_overlay(child, 0, available_space)
		place_within_ui(child, width, height, anchor_box.x + x - (available_space.is_right_to_left and width or 0), anchor_box.y + y, available_space)
	end
end

function M.place_centered(child, _, space)
	--: is(_, controls.Box)
	--: is(child, elements.LayoutChild)
	--: is(space, elements.AvailableSpace)
	--: returns()
	local width, height = measure_overlay(child, 0, space)
	place_within_ui(child, width, height, (space.width - width) / 2, ((space.height or 0) - height) / 2, space)
end

return M
