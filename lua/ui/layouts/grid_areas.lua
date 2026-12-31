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
	local growing = true
	while growing and remaining_size > 1e-9 do
		local growing_track_count, size_per_track = 0, huge
		for i = first_track, last_track do
			local track, room = tracks[i], (growth_limits[i] or 0) - (current_sizes[i] or 0) - (added_sizes[i] or 0)
			if track and not track.fixed_size and room > 1e-9 then growing_track_count, size_per_track = growing_track_count + 1, min(size_per_track, room) end
		end
		growing = growing_track_count > 0
		if growing then
			size_per_track = min(size_per_track, remaining_size / growing_track_count)
			for i = first_track, last_track do
				local track, room = tracks[i], (growth_limits[i] or 0) - (current_sizes[i] or 0) - (added_sizes[i] or 0)
				if track and not track.fixed_size and room > 1e-9 then added_sizes[i], remaining_size = (added_sizes[i] or 0) + size_per_track, remaining_size - size_per_track end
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
	local function sum_flex_factors(need)
		--: is(need, SpaceRequirement)
		--: returns(Number)
		local all = 0
		for i = need.first_track, need.last_track do
			local track = tracks[i]
			all = all + (track and track.flex_factor or 0)
		end
		return all
	end
	for _, need in ipairs(requirements) do
		local i, track = need.first_track, tracks[need.first_track]
		max_span = max(max_span, need.last_track - i + 1)
		if i == need.last_track and track and not track.fixed_size and track.flex_factor == 0 then
			base_sizes[i] = max(base_sizes[i] or 0, need.min_size)
			growth_limits[i] = max(growth_limits[i] == huge and 0 or growth_limits[i] or 0, need.preferred_size, base_sizes[i] or 0)
		end
	end
	-- Children that span several tracks, starting with those that span two. All with the same span start with the same sizes, and the
	-- largest result is used.
	local function grow(sizes, more)
		--: is(sizes, Map(Number, Number))
		--: is(more, Map(Number, Number))
		--: returns()
		for i in ipairs(tracks) do sizes[i] = (sizes[i] or 0) + (more[i] or 0) end
	end
	for length = 2, max_span do
		local more = {}
		--: is(more, Map(Number, Number))
		local function plan(got)
			--: is(got, Map(Number, Number))
			--: returns()
			for i in ipairs(tracks) do more[i] = max(more[i] or 0, got[i] or 0) end
		end
		local function each(f)
			--: is(f, Function({ SpaceRequirement }, {}))
			--: returns()
			for _, need in ipairs(requirements) do
				if need.last_track - need.first_track + 1 == length and sum_flex_factors(need) == 0 then f(need) end
			end
		end
		each(function(need) plan(distribute_extra_space(need.min_size, gap, need.first_track, need.last_track, base_sizes, growth_limits, tracks)) end)
		grow(base_sizes, more)
		for i in ipairs(tracks) do growth_limits[i] = max(growth_limits[i] or 0, base_sizes[i] or 0) end
		-- The same for the growth limits. Tracks that don't have one yet can take all of the space.
		local free = {}
		--: is(free, List(Boolean))
		for i in ipairs(tracks) do free[i] = growth_limits[i] == huge end
		for step = 1, 2 do
			local now, to = {}, {}
			--: is(now, Map(Number, Number))
			--: is(to, Map(Number, Number))
			for i in ipairs(tracks) do
				now[i] = growth_limits[i] == huge and base_sizes[i] or growth_limits[i] or 0
				to[i] = free[i] and huge or now[i] or 0
			end
			more = {}
			each(function(need) plan(distribute_extra_space(step == 1 and need.min_size or need.preferred_size, gap, need.first_track, need.last_track, now, to, tracks)) end)
			each(function(need)
				for i = need.first_track, need.last_track do
					if growth_limits[i] == huge then growth_limits[i] = now[i] or 0 end
				end
			end)
			for i in ipairs(tracks) do
				if growth_limits[i] ~= huge then growth_limits[i] = (growth_limits[i] or 0) + (more[i] or 0) end
			end
		end
	end
	-- If a child covers any flexible track, only the flexible ones grow for it.
	local more = {}
	--: is(more, Map(Number, Number))
	for _, need in ipairs(requirements) do
		local all, left = sum_flex_factors(need), need.min_size - (need.last_track - need.first_track) * gap
		for i = need.first_track, need.last_track do left = left - (base_sizes[i] or 0) end
		for i = need.first_track, need.last_track do
			local track = tracks[i]
			if track and track.flex_factor > 0 and left > 0 then more[i] = max(more[i] or 0, left * track.flex_factor / all) end
		end
	end
	grow(base_sizes, more)
	for i, track in ipairs(tracks) do
		if growth_limits[i] == huge or track.flex_factor > 0 then growth_limits[i] = base_sizes[i] or 0 end
	end
	return base_sizes, growth_limits
end

function M.create_layout(style)
	--: is(style, GridAreasStyle)
	--: returns(layout_interface.Layout)
	local gap, lines, count, shares = style.gap_rem or 0, style.area_names_by_row, #style.columns, 0
	local spans, columns, rows = {}, {}, {}
	--: is(spans, Map(String, GridArea))
	--: is(columns, List(Track))
	--: is(rows, List(Track))
	for c, column in ipairs(style.columns) do
		local share = column.discriminator == "share" and column.flex_factor or 0
		columns[c], shares = { fixed_size = column.discriminator == "fixed" and column.size_rem or nil, flex_factor = share }, shares + share
	end
	for l, line in ipairs(lines) do
		rows[l] = { flex_factor = 0 }
		for c, name in ipairs(line) do
			local s = spans[name]
			if s then s.first_column, s.last_column, s.last_row = min(s.first_column, c), max(s.last_column, c), l else
				spans[name] = { first_column = c, last_column = c, first_row = l, last_row = l }
			end
		end
	end
	for name, under in pairs(style.area_by_overlay_name or {}) do spans[name] = spans[under] or error("the arrangement has no place " .. under .. " for " .. name .. " to lie over", 0) end

	local function span_of(children, i)
		--: is(children, layout_interface.LayoutChildren)
		--: is(i, Number)
		--: returns(GridArea)
		local name = children.style_names[i] or ""
		return spans[name] or error("the arrangement has no place for " .. name, 0)
	end

	local function needs(children)
		--: is(children, layout_interface.LayoutChildren)
		--: returns(List(SpaceRequirement))
		local list = {}
		--: is(list, List(SpaceRequirement))
		for i = 1, children.count do
			local s = span_of(children, i)
			local a, b = children.get_intrinsic_widths(i)
			local says, bare = children.get_min_and_empty_width(i)
			a = says or a
			-- As in CSS, the content of a child that covers a flexible column and another one doesn't affect their minimum widths. Only its
			-- explicit minimum width does, or otherwise its padding.
			if s.last_column > s.first_column then
				for c = s.first_column, s.last_column do
					local column = columns[c]
					if column and column.flex_factor > 0 then a = says or bare end
				end
			end
			list[i] = { first_track = s.first_column, last_track = s.last_column, min_size = a, preferred_size = b }
		end
		return list
	end

	-- Returns the widths of the columns. room: the available width without gaps.
	local function widths(least, most, room)
		--: is(least, Map(Number, Number))
		--: is(most, Map(Number, Number))
		--: is(room, Number)
		--: returns(Map(Number, Number))
		local left, open = room, true
		for c = 1, count do left = left - (least[c] or 0) end
		while left > 1e-9 and open do
			local able, part = 0, huge
			for c = 1, count do
				local more = (most[c] or 0) - (least[c] or 0)
				if more > 1e-9 then able, part = able + 1, min(part, more) end
			end
			open = able > 0
			part = min(part, left / max(1, able))
			for c = 1, count do
				if (most[c] or 0) - (least[c] or 0) > 1e-9 then least[c], left = (least[c] or 0) + part, left - part end
			end
		end
		-- A column whose longest word is wider than its share gets the width of that word, and the other flexible columns share the rest.
		local all, free, out, settled = shares, max(0, left), {}, shares == 0
		--: is(out, Map(Number, Boolean))
		for c, column in ipairs(columns) do
			if column.flex_factor > 0 then free = free + (least[c] or 0) end
		end
		while not settled do
			settled = true
			for c, column in ipairs(columns) do
				if column.flex_factor > 0 and not out[c] and (least[c] or 0) > free * column.flex_factor / max(all, 1) + 1e-9 then
					settled, out[c] = false, true
					free, all = free - (least[c] or 0), all - column.flex_factor
				end
			end
		end
		for c, column in ipairs(columns) do
			if column.flex_factor > 0 and not out[c] then least[c] = free * column.flex_factor / max(all, 1) end
		end
		return least
	end

	local arrangement = {
		compute_intrinsic_widths = function(children)
			--: is(children, layout_interface.LayoutChildren)
			local all = needs(children)
			local track_sizes, most = compute_track_sizes(columns, gap, all)
			local a, b, one = max(0, count - 1) * gap, max(0, count - 1) * gap, 0
			-- If the space is unlimited, the column that needs the most in relation to its flex factor determines the size of all flexible
			-- columns.
			for c, column in ipairs(columns) do
				if column.flex_factor > 0 then one = max(one, (track_sizes[c] or 0) / max(1, column.flex_factor)) end
			end
			for _, need in ipairs(all) do
				local left, share = need.preferred_size - (need.last_track - need.first_track) * gap, 0
				for c = need.first_track, need.last_track do
					local column = columns[c]
					if column and column.flex_factor > 0 then share = share + column.flex_factor else left = left - (most[c] or 0) end
				end
				if share > 0 then one = max(one, left / max(1, share)) end
			end
			for c, column in ipairs(columns) do
				a, b = a + (track_sizes[c] or 0), b + (column.flex_factor > 0 and max(track_sizes[c] or 0, one * column.flex_factor) or most[c] or 0)
			end
			return a, b
		end,
		place_children = function(available_size, children)
			--: is(available_size, layout_interface.AvailableSize)
			--: is(children, layout_interface.LayoutChildren)
			local track_sizes, most = compute_track_sizes(columns, gap, needs(children))
			local wide = widths(track_sizes, most, available_size.width - max(0, count - 1) * gap)
			local xs, x, hs, ws, high_needs = {}, 0, {}, {}, {}
			--: is(xs, List(Number))
			--: is(hs, List(Number))
			--: is(ws, List(Number))
			--: is(high_needs, List(SpaceRequirement))
			for c = 1, count do xs[c], x = x, x + (wide[c] or 0) + gap end
			for i = 1, children.count do
				local s = span_of(children, i)
				local width = (xs[s.last_column] or 0) + (wide[s.last_column] or 0) - (xs[s.first_column] or 0)
				local height = children.measure_height(i, width)
				ws[i], hs[i], high_needs[i] = width, height, { first_track = s.first_row, last_track = s.last_row, min_size = height, preferred_size = height }
			end
			local highs = compute_track_sizes(rows, gap, high_needs)
			local height = max(0, #lines - 1) * gap
			for l = 1, #lines do height = height + (highs[l] or 0) end
			local more, ys, y = max(0, (available_size.height or 0) - height) / max(1, #lines), {}, 0
			if style.should_align_to_end then more, y = 0, max(0, (available_size.height or 0) - height) end
			--: is(ys, List(Number))
			for l = 1, #lines do
				local h = (highs[l] or 0) + more
				highs[l], ys[l], y = h, y, y + h + gap
			end
			for i = 1, children.count do
				local s = span_of(children, i)
				local top = ys[s.first_row] or 0
				children.place_child(i, xs[s.first_column] or 0, top + ((ys[s.last_row] or 0) + (highs[s.last_row] or 0) - top - (hs[i] or 0)) / 2, ws[i] or 0, nil)
			end
			return style.should_align_to_end and max(height, available_size.height or 0) or height + more * #lines
		end,
		create_css_declarations = function()
			local names, tracks = {}, {}
			--: is(names, List(String))
			--: is(tracks, List(String))
			for l, line in ipairs(lines) do names[l] = '"' .. table.concat(line, " ") .. '"' end
			for _, column in ipairs(style.columns) do
				if column.discriminator == "fixed" then tracks[#tracks + 1] = layout_interface.format_rem(column.size_rem)
				elseif column.discriminator == "fit" then tracks[#tracks + 1] = "minmax(auto, max-content)"
				else tracks[#tracks + 1] = layout_interface.format_number(column.flex_factor) .. "fr" end
			end
			local css = { "display: grid", "grid-template: " .. table.concat(names, " ") .. " / " .. table.concat(tracks, " "),
				"align-items: center" }
			--: is(css, List(String))
			if style.should_align_to_end then css[#css + 1] = "align-content: end" end
			if gap > 0 then css[#css + 1] = "gap: " .. layout_interface.format_rem(gap) end
			return css
		end,
	}
	--: is(arrangement, layout_interface.Layout)
	return arrangement
end

return M
