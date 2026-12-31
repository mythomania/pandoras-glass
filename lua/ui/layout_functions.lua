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
			local narrow, width = 0, 0
			for i = 1, children.count do
				local child = children.get_child(i)
				local n, w = child:measure_intrinsic_widths()
				narrow, width = max(narrow, n), max(width, w)
			end
			return narrow, width
		end,
		place_children = function(children, room)
			local taken, all = max(0, children.count - 1) * gap_px, 0
			for i = 1, children.count do
				local child = children.get_child(i)
				local share = flex_factors and flex_factors[i] or 0
				all = all + share
				if share == 0 or not room.height then
					local _, height = child:measure(room.width, nil)
					taken = taken + height
				end
			end
			local y, left = 0, max(0, (room.height or 0) - taken)
			for i = 1, children.count do
				local child = children.get_child(i)
				local share, height = flex_factors and flex_factors[i] or 0, nil
				if share > 0 and room.height then height = left * share / all end
				local width, ch = child:measure(room.width, height)
				child:set_position(room.is_right_to_left and room.width - width or 0, y)
				y = y + (height or ch) + gap_px
			end
			return room.width, max(0, y - gap_px)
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
			local least_w, most_w = children.get_child(1):measure_intrinsic_widths()
			return least_w, most_w
		end,
		place_children = function(children, room)
			local top, main, side = children.get_child(1), children.get_child(2), children.get_child(3)
			local w, y = top:measure(room.width, nil)
			top:set_position(room.is_right_to_left and room.width - w or 0, 0)
			local left = max(0, (room.height or 0) - y)
			if room.width < min_two_column_width_px then
				main:measure(room.width, left * 3 / 5)
				main:set_position(0, y)
				side:measure(room.width, left * 2 / 5)
				side:set_position(0, y + left * 3 / 5)
			else
				main:measure(room.width - width, left)
				main:set_position(room.is_right_to_left and width or 0, y)
				side:measure(width, left)
				side:set_position(room.is_right_to_left and 0 or room.width - width, y)
			end
			return room.width, y + left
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
			local narrow, width = max(0, children.count - 1) * gap_px, max(0, children.count - 1) * gap_px
			for i = 1, children.count do
				local child = children.get_child(i)
				local n, w = child:measure_intrinsic_widths()
				narrow, width = narrow + n, width + w
			end
			return narrow, width
		end,
		place_children = function(children, room)
			local least, most, all = max(0, children.count - 1) * gap_px, max(0, children.count - 1) * gap_px, 0
			for i = 1, children.count do
				local child = children.get_child(i)
				local n, width = child:measure_intrinsic_widths()
				least, most, all = least + n, most + width, all + (flex_factors and flex_factors[i] or 0)
			end
			local give = most > least and min(1, max(0, most - room.width) / (most - least)) or 0
			local spare = max(0, room.width - most)
			local height, widths, owns, heights = 0, {}, {}, {}
			--: is(widths, List(Number))
			--: is(owns, List(Number))
			--: is(heights, List(Number))
			for i = 1, children.count do
				local child = children.get_child(i)
				local n, width = child:measure_intrinsic_widths()
				local given = width - (width - n) * give + (all > 0 and spare * (flex_factors and flex_factors[i] or 0) / all or 0)
				local own, h = child:measure(given, room.height)
				widths[i], owns[i], heights[i], height = given, own, h, max(height, h)
			end
			local x = 0
			for i = 1, children.count do
				local child = children.get_child(i)
				local width, h = widths[i] or 0, heights[i] or 0
				child:set_position(room.is_right_to_left and room.width - x - (owns[i] or 0) or x, (height - h) / 2)
				x = x + width + gap_px
			end
			return all > 0 and room.width or min(room.width, x - gap_px), height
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
			local n, width = child:measure_intrinsic_widths()
			return n + 2 * horizontal_padding_px, width + 2 * horizontal_padding_px
		end,
		place_children = function(children, room)
			if children.count == 0 then return 0, 0 end
			local child = children.get_child(children.count)
			local width, height = child:measure(max(0, room.width - 2 * horizontal_padding_px), room.height and max(0, room.height - 2 * vertical_padding_px) or nil)
			child:set_position(horizontal_padding_px, vertical_padding_px)
			width, height = width + 2 * horizontal_padding_px, max(room.height or 0, height + 2 * vertical_padding_px)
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
	local function height_of(i)
		--: is(i, Number)
		--: returns(Number)
		local _, h = children.get_child(i):measure(space.width, nil)
		return h
	end
	while true do
		local passed, past = 0, 0
		while first_offset_px > 0 and first_index > 1 do
			first_index = first_index - 1
			local h = height_of(first_index)
			first_offset_px, past, passed = first_offset_px - h, past + h, passed + 1
			if past >= height and first_offset_px > 0 then
				local skip = min(first_index - 1, floor(first_offset_px * passed / past))
				first_index, first_offset_px, past = first_index - skip, first_offset_px - skip * past / passed, -huge
			end
		end
		first_offset_px = min(first_offset_px, first_index == 1 and leading_space_px + max_overscroll_before or 0)
		local first, first_offset, y = first_index, first_offset_px, first_offset_px
		passed, past = 0, 0
		while first_index <= count and y < height do
			local child = children.get_child(first_index)
			local width, h = child:measure(space.width, nil)
			-- Narrower items are aligned with the side where reading starts.
			child:set_position(space.is_right_to_left and space.width - width or 0, y)
			y, first_index, past, passed = y + h, first_index + 1, past + h, passed + 1
			if past >= height and y < 0 then
				local skip = min(count - first_index, floor(-y * passed / past))
				first_index, y, past = first_index + skip, y + skip * past / passed, -huge
			end
			if y <= 0 and first_index <= count then first, first_offset = first_index, y end
		end
		if first_index > count then y = y + trailing_space_px + (space.max_overscroll_after or 0) end
		if y >= height or first == 1 and first_offset >= leading_space_px then return first, first_offset end
		-- The content ends above the bottom of the view, although there is more above.
		first_index, first_offset_px = first, first_offset + height - y
	end
end

-- columns: returns the number of columns for a size.
local function create_key_navigation(columns)
	--: is(columns, Function({ elements.AvailableSpace }, { Number }))
	--: returns(Function({ String, elements.AvailableSpace, Number, Number, Number }, { Optional(Number) }))
	return function(key, room, seen, index, count)
		return key_navigation_steps.find_item_delta(key, columns(room), room.is_right_to_left, seen, index, count)
	end
end

-- Several items beside each other, as one item for place_visible_lines(). It includes the space below the row.
local ItemRow = {}
ItemRow.__index = ItemRow

function ItemRow:measure_intrinsic_widths() return 0, self.w end
function ItemRow:get_min_and_empty_width()
	--: returns(Optional(Number), Number)
	return nil, 0
end

function ItemRow:measure(width, _)
	--: is(width, Number)
	--: is(_, Optional(Number))
	--: returns(Number, Number)
	local height, same, items = 0, true, self.items
	--: is(items, elements.LayoutChildren)
	for i = self.first, self.last do
		local _, h = items.get_child(i):measure(self.w, nil)
		same = same and (i == self.first or h == height)
		height = max(height, h)
	end
	self.high = not same and height or nil
	return width, height + self.below
end

function ItemRow:set_position(_, y)
	--: is(_, Number)
	--: is(y, Number)
	--: returns()
	for i = self.first, self.last do
		local column = i - self.first
		-- Items that are narrower than the column are aligned with the side where reading starts.
		local child = self.items.get_child(i)
		local width = child:measure(self.w, self.high)
		child:set_position((self.rtl and self.n - 1 - column or column) * (self.w + self.gap) + (self.rtl and self.w - width or 0), y)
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
	local before, after = leading_space_px or 0, trailing_space_px or 0
	local function columns(available_space)
		--: is(available_space, elements.AvailableSpace)
		--: returns(Number)
		return min_column_width_px and max(1, floor((available_space.width + gap_px) / (min_column_width_px + gap_px) + 1e-6)) or 1
	end
	return { find_item_delta_for_key = create_key_navigation(columns), leading_space_px = before, trailing_space_px = after, place_visible_items = function(items, room, index, offset)
		local n, count = columns(room), items.count
		if n == 1 and gap_px == 0 then return place_visible_lines(items, room, index, offset, before, after) end
		local width, rows, made = (room.width - (n - 1) * gap_px) / n, ceil(count / n), {}
		--: is(made, Map(Number, elements.LayoutChild))
		local function line(row)
			--: is(row, Number)
			--: returns(elements.LayoutChild)
			local layout_child = made[row]
			if layout_child then return layout_child end
			local child = layout_child_from_item_row(setmetatable({ items = items, first = (row - 1) * n + 1, last = min(count, row * n), w = width,
				gap = gap_px, below = row < rows and gap_px or 0, rtl = room.is_right_to_left, n = n, high = nil }, ItemRow))
			made[row] = child
			return child
		end
		local row, at = place_visible_lines({ count = rows, get_child = line }, room, floor((index - 1) / n) + 1, offset, before, after)
		return (row - 1) * n + 1, at
	end }
end

-- For a view with a single item that can be larger than the view, such as a text. The item is at least as high as the view.
M.single_item_layout = { place_visible_items = function(items, room, _, offset)
	if items.count == 0 then return 1, 0 end
	local child, height = items.get_child(1), room.height or 0
	local _, h = child:measure(room.width, room.height)
	-- Never scroll above the start, because a gap above a text looks wrong.
	offset = max(min(offset, 0), min(0, height - h) - (room.max_overscroll_after or 0))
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
	return { place_visible_items = function(items, room, _, offset)
		plane.changes:read("wanted")
		plane:scroll_to_active_mark(get_plane_content())
		horizontal_scroll_bar.changes:read("wanted")
		local all, x, requested_visible_start = { width = room.width, height = room.height or 0 }, room.horizontal_scroll_position or 0, horizontal_scroll_bar.requested_visible_start
		--: is(all, zoomable_planes.ViewSize)
		local width, height = plane:compute_scaled_size(content_width, content_height, all)
		if requested_visible_start then x, horizontal_scroll_bar.requested_visible_start = room.is_right_to_left and room.width - width + requested_visible_start * width or -requested_visible_start * width, nil end
		local left, top
		left, top, room.horizontal_scroll_position = plane:update_layout(content_width, content_height, all, room.is_right_to_left, x, offset)
		-- update_layout() may have changed the scale.
		width, height = plane:compute_scaled_size(content_width, content_height, all)
		local child = items.get_child(1)
		child:measure(width, height)
		child:set_position(left, top)
		horizontal_scroll_bar:set_visible_range(view_path, max(0, -left) / width, min(width, room.width - left) / width)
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
		place_children = function(children, room)
			local width, height = room.width, room.height or 0
			for i = 1, children.count do
				local child, at = children.get_child(i), areas[i - 1]
				if at then
					child:measure(at.width * width / plane_width, at.height * height / plane_height)
					child:set_position(at.x * width / plane_width, at.y * height / plane_height)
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

M.scrolling_list_layout = { place_visible_items = function(items, room, index, offset) return place_visible_lines(items, room, index, offset, 0, 0) end, find_item_delta_for_key = function(key, _, seen)
	return ITEM_DELTA_BY_KEY[key] or key == "page_down" and max(1, seen - 1) or key == "page_up" and -max(1, seen - 1) or nil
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

local function measure_overlay(child, min_width, space)
	--: is(child, elements.LayoutChild)
	--: is(min_width, Number)
	--: is(space, elements.AvailableSpace)
	--: returns(Number, Number)
	local _, width = child:measure_intrinsic_widths()
	local w = min(space.width, max(min_width, width))
	local cw, ch = child:measure(w, nil)
	if space.height and ch > space.height then cw, ch = child:measure(w, space.height) end
	return cw, ch
end

-- Places it below the element that it belongs to, or above it if there is only space there. It's at least as wide as that element.
function M.place_below(child, anchor_box, space)
	--: is(child, elements.LayoutChild)
	--: is(anchor_box, controls.Box)
	--: is(space, elements.AvailableSpace)
	--: returns()
	local width, h = measure_overlay(child, anchor_box.width, space)
	local y, height = anchor_box.y + anchor_box.height, space.height or 0
	if y + h > height and anchor_box.y - h >= 0 then y = anchor_box.y - h end
	place_within_ui(child, width, h, space.is_right_to_left and anchor_box.x + anchor_box.width - width or anchor_box.x, y, space)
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
	return function(child, around, room)
		local width, height = measure_overlay(child, 0, room)
		place_within_ui(child, width, height, around.x + x - (room.is_right_to_left and width or 0), around.y + y, room)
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
