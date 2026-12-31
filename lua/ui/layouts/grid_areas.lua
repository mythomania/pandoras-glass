-- A grid layout that names the areas of the grid row by row. A name that appears in several adjacent cells covers all of them. Children are
-- vertically centered in their rows. Children with the same name are in the same area, and so are overlays with the area that they cover.
-- Later children are above earlier ones.
--
-- The sizes of columns and rows are computed like the tracks of a CSS grid (CSS Grid Layout, 12.4 to 12.7,
-- https://www.w3.org/TR/css-grid-2/#algo-track-sizing).
local layout_interface = require("ui.layouts.layout_interface")

local M = {}

local huge, max, min = math.huge, math.max, math.min

-- area_names_by_row: the names of style rules. "." is an empty cell. should_align_to_end: if there is more height than needed, put it above
-- the first row instead of distributing it among all rows.
-- area_by_overlay_name: names that aren't in area_names_by_row, with the area that they share.
--: GridAreasStyle = {
--:   discriminator = "places",
--:   should_align_to_end = Optional(Boolean),
--:   gap_rem = Optional(Number),
--:   columns = List(layout_interface.ColumnSize),
--:   area_names_by_row = List(List(String)),
--:   area_by_overlay_name = Optional(Map(String, String)),
--: }
-- The columns and rows that a name covers.
--: GridArea = { first_column = Number, last_column = Number, first_row = Number, last_row = Number }
-- The space that is needed in a range of tracks.
--: SpaceRequirement = { first_track = Number, last_track = Number, min_size = Number, preferred_size = Number }
-- fixed_size: nil for tracks without one. flex_factor: the share of the remaining space, 0 for a track that depends on its content.
--: Track = { fixed_size = Optional(Number), flex_factor = Number }

-- Returns how much to add to each track in a range so that their sum is the required size. growth_limits: the size up to which each track
-- grows before the others grow beyond theirs.
local function distribute_extra_space(required_size, gap, first_track, last_track, current_sizes, growth_limits, tracks)
	--: is(required_size, Number)
	--: is(gap, Number)
	--: is(first_track, Number)
	--: is(last_track, Number)
	--: is(current_sizes, Map(Number, Number))
	--: is(growth_limits, Map(Number, Number))
	--: is(tracks, List(Track))
	--: returns(Map(Number, Number))
	local remaining_size, growable_track_count, added_sizes = required_size - (last_track - first_track) * gap, 0, {}
	--: is(added_sizes, Map(Number, Number))
	for i = first_track, last_track do
		local track = tracks[i]
		remaining_size, added_sizes[i] = remaining_size - (current_sizes[i] or 0), 0
		if track and not track.fixed_size then growable_track_count = growable_track_count + 1 end
	end
	if remaining_size <= 0 or growable_track_count == 0 then return added_sizes end
	-- Distribute the space equally up to the limit of each track, and then equally beyond the limits.
	local can_grow = true
	while can_grow and remaining_size > 1e-9 do
		local growing_track_count, size_per_track = 0, huge
		for i = first_track, last_track do
			local track, growth_space = tracks[i], (growth_limits[i] or 0) - (current_sizes[i] or 0) - (added_sizes[i] or 0)
			if track and not track.fixed_size and growth_space > 1e-9 then growing_track_count, size_per_track = growing_track_count + 1, min(size_per_track, growth_space) end
		end
		can_grow = growing_track_count > 0
		if can_grow then
			size_per_track = min(size_per_track, remaining_size / growing_track_count)
			for i = first_track, last_track do
				local track, growth_space = tracks[i], (growth_limits[i] or 0) - (current_sizes[i] or 0) - (added_sizes[i] or 0)
				if track and not track.fixed_size and growth_space > 1e-9 then added_sizes[i], remaining_size = (added_sizes[i] or 0) + size_per_track, remaining_size - size_per_track end
			end
		end
	end
	if remaining_size > 1e-9 then
		for i = first_track, last_track do
			local track = tracks[i]
			if track and not track.fixed_size then added_sizes[i] = (added_sizes[i] or 0) + remaining_size / growable_track_count end
		end
	end
	return added_sizes
end

-- Returns the minimum size of each track, and the size up to which it grows.
local function compute_track_sizes(tracks, gap, requirements)
	--: is(tracks, List(Track))
	--: is(gap, Number)
	--: is(requirements, List(SpaceRequirement))
	--: returns(Map(Number, Number), Map(Number, Number))
	local base_sizes, growth_limits, max_span = {}, {}, 1
	--: is(base_sizes, Map(Number, Number))
	--: is(growth_limits, Map(Number, Number))
	for i, track in ipairs(tracks) do base_sizes[i], growth_limits[i] = track.fixed_size or 0, track.fixed_size or huge end
	local function sum_flex_factors(requirement)
		--: is(requirement, SpaceRequirement)
		--: returns(Number)
		local total_flex_factor = 0
		for i = requirement.first_track, requirement.last_track do
			local track = tracks[i]
			total_flex_factor = total_flex_factor + (track and track.flex_factor or 0)
		end
		return total_flex_factor
	end
	for _, requirement in ipairs(requirements) do
		local i, track = requirement.first_track, tracks[requirement.first_track]
		max_span = max(max_span, requirement.last_track - i + 1)
		if i == requirement.last_track and track and not track.fixed_size and track.flex_factor == 0 then
			base_sizes[i] = max(base_sizes[i] or 0, requirement.min_size)
			growth_limits[i] = max(growth_limits[i] == huge and 0 or growth_limits[i] or 0, requirement.preferred_size, base_sizes[i] or 0)
		end
	end
	-- Children that span several tracks, starting with those that span two. All with the same span start with the same sizes, and the
	-- largest result is used.
	local function add_sizes(sizes, added_sizes)
		--: is(sizes, Map(Number, Number))
		--: is(added_sizes, Map(Number, Number))
		--: returns()
		for i in ipairs(tracks) do sizes[i] = (sizes[i] or 0) + (added_sizes[i] or 0) end
	end
	for length = 2, max_span do
		local added_sizes = {}
		--: is(added_sizes, Map(Number, Number))
		local function keep_largest_sizes(sizes)
			--: is(sizes, Map(Number, Number))
			--: returns()
			for i in ipairs(tracks) do added_sizes[i] = max(added_sizes[i] or 0, sizes[i] or 0) end
		end
		local function for_each_requirement(callback)
			--: is(callback, Function({ SpaceRequirement }, {}))
			--: returns()
			for _, need in ipairs(requirements) do
				if need.last_track - need.first_track + 1 == length and sum_flex_factors(need) == 0 then callback(need) end
			end
		end
		for_each_requirement(function(need) keep_largest_sizes(distribute_extra_space(need.min_size, gap, need.first_track, need.last_track, base_sizes, growth_limits, tracks)) end)
		add_sizes(base_sizes, added_sizes)
		for i in ipairs(tracks) do growth_limits[i] = max(growth_limits[i] or 0, base_sizes[i] or 0) end
		-- The same for the growth limits. Tracks that don't have one yet can take all of the space.
		local is_unlimited = {}
		--: is(is_unlimited, List(Boolean))
		for i in ipairs(tracks) do is_unlimited[i] = growth_limits[i] == huge end
		for step = 1, 2 do
			local current_sizes, limits = {}, {}
			--: is(current_sizes, Map(Number, Number))
			--: is(limits, Map(Number, Number))
			for i in ipairs(tracks) do
				current_sizes[i] = growth_limits[i] == huge and base_sizes[i] or growth_limits[i] or 0
				limits[i] = is_unlimited[i] and huge or current_sizes[i] or 0
			end
			added_sizes = {}
			for_each_requirement(function(need) keep_largest_sizes(distribute_extra_space(step == 1 and need.min_size or need.preferred_size, gap, need.first_track, need.last_track, current_sizes, limits, tracks)) end)
			for_each_requirement(function(need)
				for i = need.first_track, need.last_track do
					if growth_limits[i] == huge then growth_limits[i] = current_sizes[i] or 0 end
				end
			end)
			for i in ipairs(tracks) do
				if growth_limits[i] ~= huge then growth_limits[i] = (growth_limits[i] or 0) + (added_sizes[i] or 0) end
			end
		end
	end
	-- If a child covers any flexible track, only the flexible ones grow for it.
	local added_sizes = {}
	--: is(added_sizes, Map(Number, Number))
	for _, requirement in ipairs(requirements) do
		local total_flex_factor, remaining_size = sum_flex_factors(requirement), requirement.min_size - (requirement.last_track - requirement.first_track) * gap
		for i = requirement.first_track, requirement.last_track do remaining_size = remaining_size - (base_sizes[i] or 0) end
		for i = requirement.first_track, requirement.last_track do
			local track = tracks[i]
			if track and track.flex_factor > 0 and remaining_size > 0 then added_sizes[i] = max(added_sizes[i] or 0, remaining_size * track.flex_factor / total_flex_factor) end
		end
	end
	add_sizes(base_sizes, added_sizes)
	for i, track in ipairs(tracks) do
		if growth_limits[i] == huge or track.flex_factor > 0 then growth_limits[i] = base_sizes[i] or 0 end
	end
	return base_sizes, growth_limits
end

function M.create_layout(style)
	--: is(style, GridAreasStyle)
	--: returns(layout_interface.Layout)
	local gap, area_names_by_row, column_count, total_flex_factor = style.gap_rem or 0, style.area_names_by_row, #style.columns, 0
	local areas_by_name, columns, rows = {}, {}, {}
	--: is(areas_by_name, Map(String, GridArea))
	--: is(columns, List(Track))
	--: is(rows, List(Track))
	for column_index, column in ipairs(style.columns) do
		local flex_factor = column.discriminator == "share" and column.flex_factor or 0
		columns[column_index], total_flex_factor = { fixed_size = column.discriminator == "fixed" and column.size_rem or nil, flex_factor = flex_factor }, total_flex_factor + flex_factor
	end
	for row_index, area_names in ipairs(area_names_by_row) do
		rows[row_index] = { flex_factor = 0 }
		for column_index, name in ipairs(area_names) do
			local area = areas_by_name[name]
			if area then area.first_column, area.last_column, area.last_row = min(area.first_column, column_index), max(area.last_column, column_index), row_index else
				areas_by_name[name] = { first_column = column_index, last_column = column_index, first_row = row_index, last_row = row_index }
			end
		end
	end
	for overlay_name, area_name in pairs(style.area_by_overlay_name or {}) do areas_by_name[overlay_name] = areas_by_name[area_name] or error("the arrangement has no place " .. area_name .. " for " .. overlay_name .. " to lie over", 0) end

	local function get_child_area(children, child_index)
		--: is(children, layout_interface.LayoutChildren)
		--: is(child_index, Number)
		--: returns(GridArea)
		local name = children.style_names[child_index] or ""
		return areas_by_name[name] or error("the arrangement has no place for " .. name, 0)
	end

	local function list_width_requirements(children)
		--: is(children, layout_interface.LayoutChildren)
		--: returns(List(SpaceRequirement))
		local requirements = {}
		--: is(requirements, List(SpaceRequirement))
		for i = 1, children.count do
			local area = get_child_area(children, i)
			local min_width, preferred_width = children.get_intrinsic_widths(i)
			local declared_min_width, empty_width = children.get_min_and_empty_width(i)
			min_width = declared_min_width or min_width
			-- As in CSS, the content of a child that covers a flexible column and another one doesn't affect their minimum widths. Only its
			-- explicit minimum width does, or otherwise its padding.
			if area.last_column > area.first_column then
				for column_index = area.first_column, area.last_column do
					local column = columns[column_index]
					if column and column.flex_factor > 0 then min_width = declared_min_width or empty_width end
				end
			end
			requirements[i] = { first_track = area.first_column, last_track = area.last_column, min_size = min_width, preferred_size = preferred_width }
		end
		return requirements
	end

	-- Returns the widths of the columns. available_width: without gaps.
	local function compute_column_widths(min_widths, max_widths, available_width)
		--: is(min_widths, Map(Number, Number))
		--: is(max_widths, Map(Number, Number))
		--: is(available_width, Number)
		--: returns(Map(Number, Number))
		local remaining_width, can_grow = available_width, true
		for column_index = 1, column_count do remaining_width = remaining_width - (min_widths[column_index] or 0) end
		while remaining_width > 1e-9 and can_grow do
			local growing_column_count, added_width = 0, huge
			for column_index = 1, column_count do
				local growth_space = (max_widths[column_index] or 0) - (min_widths[column_index] or 0)
				if growth_space > 1e-9 then growing_column_count, added_width = growing_column_count + 1, min(added_width, growth_space) end
			end
			can_grow = growing_column_count > 0
			added_width = min(added_width, remaining_width / max(1, growing_column_count))
			for column_index = 1, column_count do
				if (max_widths[column_index] or 0) - (min_widths[column_index] or 0) > 1e-9 then min_widths[column_index], remaining_width = (min_widths[column_index] or 0) + added_width, remaining_width - added_width end
			end
		end
		-- A column whose longest word is wider than its share gets the width of that word, and the other flexible columns share the rest.
		local remaining_flex_factor, flexible_width, has_min_width, is_settled = total_flex_factor, max(0, remaining_width), {}, total_flex_factor == 0
		--: is(has_min_width, Map(Number, Boolean))
		for column_index, column in ipairs(columns) do
			if column.flex_factor > 0 then flexible_width = flexible_width + (min_widths[column_index] or 0) end
		end
		while not is_settled do
			is_settled = true
			for column_index, column in ipairs(columns) do
				if column.flex_factor > 0 and not has_min_width[column_index] and (min_widths[column_index] or 0) > flexible_width * column.flex_factor / max(remaining_flex_factor, 1) + 1e-9 then
					is_settled, has_min_width[column_index] = false, true
					flexible_width, remaining_flex_factor = flexible_width - (min_widths[column_index] or 0), remaining_flex_factor - column.flex_factor
				end
			end
		end
		for column_index, column in ipairs(columns) do
			if column.flex_factor > 0 and not has_min_width[column_index] then min_widths[column_index] = flexible_width * column.flex_factor / max(remaining_flex_factor, 1) end
		end
		return min_widths
	end

	local layout = {
		compute_intrinsic_widths = function(children)
			--: is(children, layout_interface.LayoutChildren)
			local requirements = list_width_requirements(children)
			local min_widths, max_widths = compute_track_sizes(columns, gap, requirements)
			local min_width, preferred_width, flex_unit = max(0, column_count - 1) * gap, max(0, column_count - 1) * gap, 0
			-- If the space is unlimited, the column that needs the most in relation to its flex factor determines the size of all flexible
			-- columns.
			for column_index, column in ipairs(columns) do
				if column.flex_factor > 0 then flex_unit = max(flex_unit, (min_widths[column_index] or 0) / max(1, column.flex_factor)) end
			end
			for _, need in ipairs(requirements) do
				local remaining_width, flex_factor = need.preferred_size - (need.last_track - need.first_track) * gap, 0
				for column_index = need.first_track, need.last_track do
					local column = columns[column_index]
					if column and column.flex_factor > 0 then flex_factor = flex_factor + column.flex_factor else remaining_width = remaining_width - (max_widths[column_index] or 0) end
				end
				if flex_factor > 0 then flex_unit = max(flex_unit, remaining_width / max(1, flex_factor)) end
			end
			for column_index, column in ipairs(columns) do
				min_width, preferred_width = min_width + (min_widths[column_index] or 0), preferred_width + (column.flex_factor > 0 and max(min_widths[column_index] or 0, flex_unit * column.flex_factor) or max_widths[column_index] or 0)
			end
			return min_width, preferred_width
		end,
		place_children = function(available_size, children)
			--: is(available_size, layout_interface.AvailableSize)
			--: is(children, layout_interface.LayoutChildren)
			local min_widths, max_widths = compute_track_sizes(columns, gap, list_width_requirements(children))
			local column_widths = compute_column_widths(min_widths, max_widths, available_size.width - max(0, column_count - 1) * gap)
			local column_xs, x, child_heights, child_widths, height_requirements = {}, 0, {}, {}, {}
			--: is(column_xs, List(Number))
			--: is(child_heights, List(Number))
			--: is(child_widths, List(Number))
			--: is(height_requirements, List(SpaceRequirement))
			for column_index = 1, column_count do column_xs[column_index], x = x, x + (column_widths[column_index] or 0) + gap end
			for i = 1, children.count do
				local area = get_child_area(children, i)
				local width = (column_xs[area.last_column] or 0) + (column_widths[area.last_column] or 0) - (column_xs[area.first_column] or 0)
				local height = children.measure_height(i, width)
				child_widths[i], child_heights[i], height_requirements[i] = width, height, { first_track = area.first_row, last_track = area.last_row, min_size = height, preferred_size = height }
			end
			local row_heights = compute_track_sizes(rows, gap, height_requirements)
			local height = max(0, #area_names_by_row - 1) * gap
			for row_index = 1, #area_names_by_row do height = height + (row_heights[row_index] or 0) end
			local extra_row_height, row_ys, y = max(0, (available_size.height or 0) - height) / max(1, #area_names_by_row), {}, 0
			if style.should_align_to_end then extra_row_height, y = 0, max(0, (available_size.height or 0) - height) end
			--: is(row_ys, List(Number))
			for row_index = 1, #area_names_by_row do
				local row_height = (row_heights[row_index] or 0) + extra_row_height
				row_heights[row_index], row_ys[row_index], y = row_height, y, y + row_height + gap
			end
			for i = 1, children.count do
				local area = get_child_area(children, i)
				local top = row_ys[area.first_row] or 0
				children.place_child(i, column_xs[area.first_column] or 0, top + ((row_ys[area.last_row] or 0) + (row_heights[area.last_row] or 0) - top - (child_heights[i] or 0)) / 2, child_widths[i] or 0, nil)
			end
			return style.should_align_to_end and max(height, available_size.height or 0) or height + extra_row_height * #area_names_by_row
		end,
		create_css_declarations = function()
			local quoted_rows, tracks = {}, {}
			--: is(quoted_rows, List(String))
			--: is(tracks, List(String))
			for row_index, area_names in ipairs(area_names_by_row) do quoted_rows[row_index] = '"' .. table.concat(area_names, " ") .. '"' end
			for _, column in ipairs(style.columns) do
				if column.discriminator == "fixed" then tracks[#tracks + 1] = layout_interface.format_rem(column.size_rem)
				elseif column.discriminator == "fit" then tracks[#tracks + 1] = "minmax(auto, max-content)"
				else tracks[#tracks + 1] = layout_interface.format_number(column.flex_factor) .. "fr" end
			end
			local css = { "display: grid", "grid-template: " .. table.concat(quoted_rows, " ") .. " / " .. table.concat(tracks, " "),
				"align-items: center" }
			--: is(css, List(String))
			if style.should_align_to_end then css[#css + 1] = "align-content: end" end
			if gap > 0 then css[#css + 1] = "gap: " .. layout_interface.format_rem(gap) end
			return css
		end,
	}
	--: is(layout, layout_interface.Layout)
	return layout
end

return M
