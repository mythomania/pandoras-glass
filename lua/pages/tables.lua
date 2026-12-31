-- Tables: CSS Tables 3, and where it leaves things open, as browsers do them.
--
--   tables.new(within) -> { widths, width, lay }. within: how what is in a cell is laid out
--   widths(box) -> least, most: of the table with its border, without margins
--   width(box, avail) -> how wide it is. avail: how much room there is
--   lay(box, avail) -> Placed
local boxes = require("pages.box_tree")
local placed = require("pages.layout_boxes")
local properties = require("pages.properties")
local values = require("pages.css_values")

local M = {}

local max, min = math.max, math.min

--: local Style = properties.Style
--: local Edge = properties.BorderSide
--: local Placed = placed.Placed
--: local Box = boxes.Box
-- inner_widths: least and most, without border and padding. inside: what is in it, for a width, as children of a Placed as high as they
-- are. block, block_widths: of a caption, with all around it.
--: Within = { inner_widths = Function({ Box }, { Number, Number }), inside = Function({ Box, Number }, { Placed }), block = Function({ Box, Number }, { Placed }), block_widths = Function({ Box }, { Number, Number }) }
--: Tables = { widths = Function({ Box }, { Number, Number }), width = Function({ Box, Number }, { Number }), lay = Function({ Box, Number }, { Placed }) }
-- row, column: from 1. edges: its border and padding, without percentages.
--: Spot = { cell = boxes.Cell, style = Style, row = Number, column = Number, rows = Number, columns = Number, edges = placed.Edges, least = Number, most = Number, percent = Number, is_fixed = Boolean, sides = Optional(Sides) }
--: Side = { edge = Edge, color = Number, rank = Number }
--: Sides = { top = Optional(Side), right = Optional(Side), bottom = Optional(Side), left = Optional(Side) }
-- is_begun: a cell begins in it. gap: the spacing before it; without a cell there is none, as only what reaches over it knows of it.
--: Track = { is_begun = Boolean, gap = Number, least = Number, most = Number, percent = Number, is_fixed = Boolean, column = Optional(boxes.Column) }
--: RowAt = { row = boxes.Row, group = boxes.Group, is_first = Boolean, is_last = Boolean }
-- across: the borders between columns, by row and then column; down: those between rows. Only if they are one with those of the cells.
--: Grid = { spots = List(Spot), rows = List(RowAt), tracks = List(Track), across = Map(Number, Side), down = Map(Number, Side), border = placed.Edges, spacing_x = Number, spacing_y = Number, least = Number, most = Number }

local FAR = 100000

local RANKS = { inset = 1, groove = 2, outset = 3, ridge = 4, dotted = 5, dashed = 6, solid = 7, double = 8 }
--: is(RANKS, Map(String, Number))

-- Which of two borders at the same place is drawn (CSS 2.2, 17.6.2.1). rank: a cell's counts more than a row's, and so on.
local function stronger(one, other)
	--: is(one, Optional(Side)); is(other, Optional(Side))
	--: returns(Optional(Side))
	if not one then return other end
	if not other then return one end
	if one.edge.style == "hidden" then return one elseif other.edge.style == "hidden" then return other end
	local a, b = placed.get_used_border_width(one.edge), placed.get_used_border_width(other.edge)
	if a ~= b then return a > b and one or other end
	local c, d = RANKS[one.edge.style] or 0, RANKS[other.edge.style] or 0
	if c ~= d then return c > d and one or other end
	return other.rank > one.rank and other or one
end

function M.new(within)
	--: is(within, Within)
	--: returns(Tables)
	local grids = weak_map()
	--: is(grids, Map(Box, Grid))

	local function side_width(side)
		--: is(side, Optional(Side))
		--: returns(Number)
		return side and placed.get_used_border_width(side.edge) or 0
	end

	local function grid_of(box, made)
		--: is(box, Box); is(made, boxes.Table)
		--: returns(Grid)
		local known = grids[box]
		if known then return known end
		local style = box.style
		local is_joined = style.has_collapsed_borders
		local rows, spots, taken, count = {}, {}, {}, 0
		--: is(rows, List(RowAt)); is(spots, List(Spot)); is(taken, Map(Number, Spot))
		for _, group in ipairs(made.groups) do
			for i, row in ipairs(group.rows) do rows[#rows + 1] = { row = row, group = group, is_first = i == 1, is_last = i == #group.rows } end
		end
		-- Which cell is where.
		local number = 0
		for _, group in ipairs(made.groups) do
			local group_end = number + #group.rows
			for _, row in ipairs(group.rows) do
				number = number + 1
				local column = 1
				for _, cell in ipairs(row.cells) do
					while taken[number * FAR + column] do column = column + 1 end
					local high = cell.rows == 0 and group_end - number + 1 or min(cell.rows, group_end - number + 1)
					local spot = { cell = cell, style = cell.box.style, row = number, column = column, rows = high, columns = cell.columns, edges = placed.edges(cell.box.style, 0), least = 0, most = 0, percent = 0, is_fixed = false, sides = nil }
					--: is(spot, Spot)
					spots[#spots + 1] = spot
					for r = number, number + high - 1 do for c = column, column + cell.columns - 1 do taken[r * FAR + c] = spot end end
					column = column + cell.columns
					count = max(count, column - 1)
				end
			end
		end
		local tracks = {}
		--: is(tracks, List(Track))
		for _, column in ipairs(made.columns) do
			for _ = 1, column.span do
				local own = column.style.width
				local track = { is_begun = true, gap = 0, least = 0, most = 0, percent = own and own.percentage > 0 and own.percentage or 0, is_fixed = own ~= nil and own.percentage == 0, column = column }
				--: is(track, Track)
				if own and own.percentage == 0 then track.most = own.px end
				if column.style.min_width.px > 0 then track.least, track.most = column.style.min_width.px, max(track.most, column.style.min_width.px) end
				tracks[#tracks + 1] = track
			end
		end
		while #tracks < count do tracks[#tracks + 1] = { is_begun = false, gap = 0, least = 0, most = 0, percent = 0, is_fixed = false, column = nil } end
		count = #tracks

		-- Borders that are one.
		local across, down = {}, {}
		--: is(across, Map(Number, Side)); is(down, Map(Number, Side))
		local border = placed.edges(style, 0)
		if is_joined then
			local function put(into, row, column, own, edge, rank)
				--: is(into, Map(Number, Side)); is(row, Number); is(column, Number); is(own, Style); is(edge, Edge); is(rank, Number)
				--: returns()
				if edge.style == "none" then return end
				local side = { edge = edge, color = edge.color or own.color, rank = rank }
				--: is(side, Side)
				into[row * FAR + column] = stronger(into[row * FAR + column], side)
			end
			-- Those further up and left are put first: they win if all else is the same.
			for _, spot in ipairs(spots) do
				local own = spot.style
				for r = spot.row, spot.row + spot.rows - 1 do
					put(across, r, spot.column - 1, own, own.border_left, 6)
					put(across, r, spot.column + spot.columns - 1, own, own.border_right, 6)
				end
				for c = spot.column, spot.column + spot.columns - 1 do
					put(down, spot.row - 1, c, own, own.border_top, 6)
					put(down, spot.row + spot.rows - 1, c, own, own.border_bottom, 6)
				end
			end
			for r, at in ipairs(rows) do
				local own, around = at.row.style, at.group.style
				put(across, r, 0, own, own.border_left, 5)
				put(across, r, count, own, own.border_right, 5)
				put(across, r, 0, around, around.border_left, 4)
				put(across, r, count, around, around.border_right, 4)
				for c = 1, count do
					local above, below = taken[(r - 1) * FAR + c], taken[(r + 1) * FAR + c]
					local here = taken[r * FAR + c]
					if not here or here ~= above then put(down, r - 1, c, own, own.border_top, 5) end
					if not here or here ~= below then put(down, r, c, own, own.border_bottom, 5) end
					if at.is_first then put(down, r - 1, c, around, around.border_top, 4) end
					if at.is_last then put(down, r, c, around, around.border_bottom, 4) end
				end
			end
			for c, track in ipairs(tracks) do
				local column = track.column
				if column then
					local own = column.style
					for r = 1, #rows do
						if taken[r * FAR + c] ~= taken[r * FAR + c - 1] or c == 1 then put(across, r, c - 1, own, own.border_left, 3) end
						if taken[r * FAR + c] ~= taken[r * FAR + c + 1] or c == count then put(across, r, c, own, own.border_right, 3) end
					end
					put(down, 0, c, own, own.border_top, 3)
					put(down, #rows, c, own, own.border_bottom, 3)
				end
			end
			for r = 1, #rows do
				put(across, r, 0, style, style.border_left, 1)
				put(across, r, count, style, style.border_right, 1)
			end
			for c = 1, count do
				put(down, 0, c, style, style.border_top, 1)
				put(down, #rows, c, style, style.border_bottom, 1)
			end
			border = { top = 0, right = 0, bottom = 0, left = 0 }
			--: is(border, placed.Edges)
			for r = 1, #rows do
				border.left, border.right = max(border.left, side_width(across[r * FAR]) / 2), max(border.right, side_width(across[r * FAR + count]) / 2)
			end
			for c = 1, count do
				border.top, border.bottom = max(border.top, side_width(down[c]) / 2), max(border.bottom, side_width(down[#rows * FAR + c]) / 2)
			end
			for _, spot in ipairs(spots) do
				local left, right, top, bottom = 0, 0, 0, 0
				for r = spot.row, spot.row + spot.rows - 1 do
					left = max(left, side_width(across[r * FAR + spot.column - 1]))
					right = max(right, side_width(across[r * FAR + spot.column + spot.columns - 1]))
				end
				for c = spot.column, spot.column + spot.columns - 1 do
					top = max(top, side_width(down[(spot.row - 1) * FAR + c]))
					bottom = max(bottom, side_width(down[(spot.row + spot.rows - 1) * FAR + c]))
				end
				local own = spot.style
				spot.edges = { top = top / 2 + placed.resolve_length(own.padding_top, 0), right = right / 2 + placed.resolve_length(own.padding_right, 0), bottom = bottom / 2 + placed.resolve_length(own.padding_bottom, 0), left = left / 2 + placed.resolve_length(own.padding_left, 0) }
			end
		end

		-- How wide each cell would be.
		local spacing_x = is_joined and 0 or style.border_spacing_x
		for _, track in ipairs(tracks) do if track.column then track.gap = spacing_x end end
		for _, spot in ipairs(spots) do
			local first = tracks[spot.column]
			if first then first.gap, first.is_begun = spacing_x, true end
		end
		for _, spot in ipairs(spots) do
			local own, edges = spot.style, spot.edges.left + spot.edges.right
			local least, most = within.inner_widths(spot.cell.box)
			least, most = least + edges, most + edges
			local width = own.width
			if width and width.percentage > 0 then spot.percent = width.percentage
			elseif width and width.percentage == 0 and width.px > 0 then
				most, spot.is_fixed = max(least, own.has_border_box and width.px or width.px + edges), true
			end
			local lowest = own.min_width.px > 0 and (own.has_border_box and own.min_width.px or own.min_width.px + edges) or 0
			least, most = max(least, lowest), max(most, lowest)
			local highest = own.max_width
			if highest and highest.percentage == 0 then most = max(least, min(most, own.has_border_box and highest.px or highest.px + edges)) end
			spot.least, spot.most = least, most
			if spot.columns == 1 then
				local track = tracks[spot.column]
				if track then
					-- One that says how wide it is counts more than one that doesn't.
					if spot.is_fixed and not track.is_fixed then track.is_fixed, track.most = true, max(spot.most, track.least)
					elseif spot.is_fixed or not track.is_fixed then track.most = max(track.most, most) end
					track.least = max(track.least, least)
					track.percent = max(track.percent, spot.percent)
				end
			end
		end
		for _, track in ipairs(tracks) do track.most = max(track.most, track.least) end
		-- What reaches over several columns, those over few first.
		local wide = {}
		--: is(wide, List(Spot))
		for _, spot in ipairs(spots) do if spot.columns > 1 then wide[#wide + 1] = spot end end
		table.sort(wide, function(a, b)
			--: is(a, Spot); is(b, Spot)
			if a.columns ~= b.columns then return a.columns < b.columns end
			if a.row ~= b.row then return a.row < b.row end
			return a.column < b.column
		end)
		for _, spot in ipairs(wide) do
			local own = {}
			--: is(own, List(Track))
			local least, most, percent = 0, 0, 0
			for c = spot.column, spot.column + spot.columns - 1 do
				local track = tracks[c]
				-- One that nobody begins in has no width of its own.
				if track and (c == spot.column or track.is_begun) then own[#own + 1], least, most, percent = track, least + track.least, most + track.most, percent + track.percent end
			end
			local gaps = 0
			for i, track in ipairs(own) do if i > 1 then gaps = gaps + track.gap end end
			if spot.percent > percent then
				-- Shared among those that have none, by how wide they are.
				local all, free = 0, 0
				for _, track in ipairs(own) do if track.percent == 0 then all, free = all + track.most, free + 1 end end
				for _, track in ipairs(own) do
					if track.percent == 0 then track.percent = (spot.percent - percent) * (all > 0 and track.most / all or 1 / free) end
				end
			end
			local more = spot.least - gaps - least
			if more > 0 then
				-- First up to as wide as they want to be, then by that.
				local room = most - least
				local first = min(more, room)
				for _, track in ipairs(own) do if room > 0 then track.least = track.least + first * (track.most - track.least) / room end end
				more = more - first
				if more > 0 then
					local all, free = 0, 0
					for _, track in ipairs(own) do if not track.is_fixed and track.percent == 0 then all, free = all + track.most, free + 1 end end
					local is_any = free == 0
					if is_any then for _, track in ipairs(own) do all, free = all + track.most, free + 1 end end
					for _, track in ipairs(own) do
						if is_any or not track.is_fixed and track.percent == 0 then
							track.least = track.least + more * (all > 0 and track.most / all or 1 / free)
							track.most = max(track.most, track.least)
						end
					end
				end
			end
			most = 0
			for _, track in ipairs(own) do most = most + track.most end
			more = spot.most - gaps - most
			if more > 0 then
				local all, free = 0, 0
				for _, track in ipairs(own) do if not track.is_fixed and track.percent == 0 then all, free = all + track.most, free + 1 end end
				local is_any = free == 0
				if is_any then for _, track in ipairs(own) do all, free = all + track.most, free + 1 end end
				for _, track in ipairs(own) do
					if is_any or not track.is_fixed and track.percent == 0 then track.most = track.most + more * (all > 0 and track.most / all or 1 / free) end
				end
			end
		end

		-- How wide the whole of it would be.
		local around = border.left + border.right + (count > 0 and spacing_x or 0)
		for _, track in ipairs(tracks) do around = around + track.gap end
		local least, most, percent, rest, by_percent = 0, 0, 0, 0, 0
		for _, track in ipairs(tracks) do
			least, most = least + track.least, most + track.most
			local own = min(track.percent, 100 - percent)
			if track.percent > 0 then
				percent = percent + own
				if own > 0 then by_percent = max(by_percent, track.most * 100 / own) end
			else rest = rest + track.most end
		end
		if percent > 0 then
			most = max(most, by_percent)
			if rest > 0 then most = max(most, percent < 100 and rest * 100 / (100 - percent) or 1e6) end
		end
		local grid = { spots = spots, rows = rows, tracks = tracks, across = across, down = down, border = border, spacing_x = spacing_x, spacing_y = (is_joined or count == 0) and 0 or style.border_spacing_y, least = least + around, most = max(least, most) + around }
		--: is(grid, Grid)
		grids[box] = grid
		return grid
	end

	local function caption_least(made)
		--: is(made, boxes.Table)
		--: returns(Number)
		local least = 0
		for _, caption in ipairs(made.captions) do least = max(least, (within.block_widths(caption))) end
		return least
	end

	-- What a length that a table has for itself is with its border.
	local function outer(style, grid, length, of)
		--: is(style, Style); is(grid, Grid); is(length, values.Length); is(of, Number)
		--: returns(Number)
		local own = placed.resolve_length(length, of)
		if style.has_border_box then return own end
		return own + grid.border.left + grid.border.right
	end

	local function widths(box)
		--: is(box, Box)
		--: returns(Number, Number)
		local made = box.what
		if made.discriminator ~= "table" then return 0, 0 end
		local grid, style = grid_of(box, made), box.style
		local least, most = max(grid.least, caption_least(made)), grid.most
		local width = style.width
		if width and width.percentage == 0 then
			local own = outer(style, grid, width, 0)
			if style.has_fixed_table_layout then least, most = own, own else least, most = max(least, own), max(least, own) end
		end
		if style.min_width.percentage == 0 then least = max(least, outer(style, grid, style.min_width, 0) * (style.min_width.px > 0 and 1 or 0)) end
		return least, max(least, most)
	end

	-- How wide each column is, for all of them together.
	local function shares(grid, room, is_fixed)
		--: is(grid, Grid); is(room, Number); is(is_fixed, Boolean)
		--: returns(List(Number))
		local tracks, out = grid.tracks, {}
		--: is(out, List(Number))
		if is_fixed then
			local own = {}
			--: is(own, List(Track))
			for i, track in ipairs(tracks) do
				local column = track.column
				local width = column and column.style.width
				own[i] = { is_begun = track.is_begun, gap = track.gap, least = 0, most = width and width.px or 0, percent = width and width.percentage or 0, is_fixed = width ~= nil and width.percentage == 0, column = column }
			end
			for _, spot in ipairs(grid.spots) do
				local width = spot.style.width
				if spot.row == 1 and width then
					local px = width.px + (spot.style.has_border_box and 0 or spot.edges.left + spot.edges.right)
					for c = spot.column, spot.column + spot.columns - 1 do
						local track = own[c]
						if track and not track.is_fixed and track.percent == 0 then
							if width.percentage > 0 then track.percent = width.percentage / spot.columns else track.most, track.is_fixed = (px - (spot.columns - 1) * grid.spacing_x) / spot.columns, true end
						end
					end
				end
			end
			local used, free = 0, 0
			for i, track in ipairs(own) do
				out[i] = track.is_fixed and track.most or track.percent > 0 and track.percent * room / 100 or 0
				used = used + (out[i] or 0)
				if not track.is_fixed and track.percent == 0 then free = free + 1 end
			end
			if free > 0 then
				for i, track in ipairs(own) do if not track.is_fixed and track.percent == 0 then out[i] = max(0, room - used) / free end end
			elseif used > 0 and room > used then for i in ipairs(own) do out[i] = (out[i] or 0) * room / used end end
			return out
		end
		-- CSS Tables 3, 4.5.3: four guesses, each wider than the one before; the width is between two of them.
		local guesses = { {}, {}, {}, {} }
		--: is(guesses, List(List(Number)))
		local sums = { 0, 0, 0, 0 }
		--: is(sums, List(Number))
		local left = 100
		for i, track in ipairs(tracks) do
			local percent = min(track.percent, left)
			left = left - percent
			local by_percent = max(track.least, percent * room / 100)
			for k, guess in ipairs(guesses) do
				local own = track.least
				if track.percent > 0 then own = k > 1 and by_percent or track.least
				elseif track.is_fixed then own = k > 2 and track.most or track.least
				else own = k > 3 and track.most or track.least end
				guess[i] = own
				sums[k] = (sums[k] or 0) + own
			end
		end
		for k = 1, 3 do
			local low, high, a, b = guesses[k], guesses[k + 1], sums[k] or 0, sums[k + 1] or 0
			if low and high and room < b then
				local part = b > a and max(0, room - a) / (b - a) or 0
				for i in ipairs(tracks) do out[i] = (low[i] or 0) + ((high[i] or 0) - (low[i] or 0)) * part end
				return out
			end
		end
		local widest, more = guesses[4] or {}, room - (sums[4] or 0)
		--: Kind = Function({ Track }, { Boolean })
		local kinds = {
			function(track) return not track.is_fixed and track.percent == 0 and track.most > 0 end,
			function(track) return track.is_fixed and track.percent == 0 and track.most > 0 end,
			function(track) return track.percent > 0 end,
		}
		--: is(kinds, List(Kind))
		for i in ipairs(tracks) do out[i] = widest[i] or 0 end
		if more <= 0 then return out end
		for k, is_one in ipairs(kinds) do
			local all = 0
			for _, track in ipairs(tracks) do if is_one(track) then all = all + (k == 3 and track.percent or track.most) end end
			if all > 0 then
				for i, track in ipairs(tracks) do if is_one(track) then out[i] = (out[i] or 0) + more * (k == 3 and track.percent or track.most) / all end end
				return out
			end
		end
		for i in ipairs(tracks) do out[i] = (out[i] or 0) + more / #tracks end
		return out
	end

	local function width_in(box, avail)
		--: is(box, Box); is(avail, Number)
		--: returns(Number)
		local made, style = box.what, box.style
		if made.discriminator ~= "table" then return 0 end
		local grid, width = grid_of(box, made), style.width
		local is_fixed = style.has_fixed_table_layout and width ~= nil
		local wide = width and outer(style, grid, width, avail) or min(max(grid.least, avail), grid.most)
		local most = style.max_width
		if most then wide = min(wide, outer(style, grid, most, avail)) end
		if style.min_width.px > 0 or style.min_width.percentage > 0 then wide = max(wide, outer(style, grid, style.min_width, avail)) end
		if not is_fixed then wide = max(wide, grid.least) end
		return max(wide, caption_least(made))
	end

	local function lay(box, avail)
		--: is(box, Box); is(avail, Number)
		--: returns(Placed)
		local made, style = box.what, box.style
		if made.discriminator ~= "table" then error("not a table", 0) end
		local grid = grid_of(box, made)
		local is_fixed = style.has_fixed_table_layout and style.width ~= nil
		local wide = width_in(box, avail)
		local count = #grid.tracks
		local border = grid.border
		local room = wide - border.left - border.right - (count > 0 and grid.spacing_x or 0)
		for _, track in ipairs(grid.tracks) do room = room - track.gap end
		local columns = shares(grid, max(0, room), is_fixed)
		if is_fixed then
			local all = 0
			for _, one in ipairs(columns) do all = all + one end
			wide = max(wide, wide - room + all)
		end
		-- Where each column begins, from the left edge; in text from right to left the first is on the right.
		local lefts, x = {}, border.left
		--: is(lefts, List(Number))
		for i, one in ipairs(columns) do
			local track = grid.tracks[i]
			if track then x = x + track.gap end
			lefts[i] = x
			x = x + one
		end

		--: Held = { spot = Spot, inside = Placed, w = Number, h = Number, baseline = Number }
		local held, heights, ups = {}, {}, {}
		--: is(held, List(Held)); is(heights, List(Number)); is(ups, List(Number))
		local fixed_rows = {}
		--: is(fixed_rows, Set(Number))
		for r, at in ipairs(grid.rows) do
			local own = at.row.style.height
			heights[r], ups[r] = own and own.percentage == 0 and own.px or 0, 0
			if own and own.percentage == 0 and own.px > 0 then fixed_rows[r] = true end
		end
		for _, spot in ipairs(grid.spots) do
			local w = 0
			for c = spot.column, spot.column + spot.columns - 1 do
				local track = grid.tracks[c]
				w = w + (columns[c] or 0) + (track and c > spot.column and track.gap or 0)
			end
			local inside = within.inside(spot.cell.box, max(0, w - spot.edges.left - spot.edges.right))
			local own, high = spot.style, inside.h + spot.edges.top + spot.edges.bottom
			local height = own.height
			if height and height.percentage == 0 and height.px > 0 then fixed_rows[spot.row] = true end
			if height and height.percentage == 0 then high = max(high, own.has_border_box and height.px or height.px + spot.edges.top + spot.edges.bottom) end
			if own.min_height.px > 0 then high = max(high, own.has_border_box and own.min_height.px or own.min_height.px + spot.edges.top + spot.edges.bottom) end
			local one = { spot = spot, inside = inside, w = w, h = high, baseline = spot.edges.top + (inside.first or inside.h) }
			--: is(one, Held)
			held[#held + 1] = one
			if own.vertical_align ~= "top" and own.vertical_align ~= "middle" and own.vertical_align ~= "bottom" then ups[spot.row] = max(ups[spot.row] or 0, one.baseline) end
		end
		local function is_on_baseline(spot)
			--: is(spot, Spot)
			--: returns(Boolean)
			local how = spot.style.vertical_align
			return how ~= "top" and how ~= "middle" and how ~= "bottom"
		end
		for _, one in ipairs(held) do
			local r = one.spot.row
			if one.spot.rows == 1 then
				local high = one.h
				if is_on_baseline(one.spot) then high = max(high, (ups[r] or 0) + one.h - one.baseline) end
				heights[r] = max(heights[r] or 0, high)
			end
		end
		-- What reaches over several rows, those over few first.
		local tall = {}
		--: is(tall, List(Held))
		for _, one in ipairs(held) do if one.spot.rows > 1 then tall[#tall + 1] = one end end
		table.sort(tall, function(a, b)
			--: is(a, Held); is(b, Held)
			if a.spot.rows ~= b.spot.rows then return a.spot.rows < b.spot.rows end
			return a.spot.row < b.spot.row
		end)
		local function share(from, to, more)
			--: is(from, Number); is(to, Number); is(more, Number)
			--: returns()
			-- By how high they are, those first that don't say how high.
			local all, free = 0, 0
			for r = from, to do if not fixed_rows[r] and (heights[r] or 0) > 0 then all = all + (heights[r] or 0) end end
			if all == 0 then
				-- Then those in which nothing is.
				local empty = {}
				--: is(empty, List(Number))
				for r = from, to do if not fixed_rows[r] and heights[r] == 0 then empty[#empty + 1] = r end end
				for _, r in ipairs(empty) do heights[r] = more / #empty end
				if #empty > 0 then return end
			end
			local is_any = all == 0
			if is_any then for r = from, to do all, free = all + (heights[r] or 0), free + 1 end end
			for r = from, to do
				local own = heights[r] or 0
				if is_any or not fixed_rows[r] then heights[r] = own + more * (all > 0 and own / all or is_any and 1 / free or 0) end
			end
		end
		for _, one in ipairs(tall) do
			local high, last = grid.spacing_y * (one.spot.rows - 1), one.spot.row + one.spot.rows - 1
			for r = one.spot.row, last do high = high + (heights[r] or 0) end
			if one.h > high then
				-- Rows with nothing in them that starts there get it, else all of them.
				local empty = nil
				--: is(empty, Optional(Number))
				for r = one.spot.row, last do if heights[r] == 0 then empty = r end end
				if empty then heights[empty] = one.h - high else share(one.spot.row, last, one.h - high) end
			end
		end
		local total = border.top + border.bottom + grid.spacing_y * (#grid.rows > 0 and #grid.rows + 1 or 0)
		for _, one in ipairs(heights) do total = total + one end
		local asked_h = 0
		local own_h = style.height
		if own_h and own_h.percentage == 0 then asked_h = own_h.px + (style.has_border_box and 0 or border.top + border.bottom) end
		if style.min_height.px > 0 then asked_h = max(asked_h, style.min_height.px + (style.has_border_box and 0 or border.top + border.bottom)) end
		if asked_h > total then
			if #grid.rows > 0 then
				-- What is more goes to the body, if there is one.
				local from, to = nil, 0
				--: is(from, Optional(Number))
				for r, at in ipairs(grid.rows) do if at.group.what == "table-row-group" then from, to = from or r, r end end
				share(from or 1, from and to or #grid.rows, asked_h - total)
			end
			total = asked_h
		end
		local tops, y = {}, border.top + grid.spacing_y
		--: is(tops, List(Number))
		for r in ipairs(grid.rows) do
			tops[r] = y
			y = y + (heights[r] or 0) + grid.spacing_y
		end

		-- Put together.
		local body = placed.new(0, 0, wide, total)
		body.style, body.element = style, box.element
		if style.has_collapsed_borders then
			-- Its own border is one of the lines.
			local bare = properties.create_inherited_style(style)
			bare.background_color, bare.box_shadows, bare.border_top_left_radius, bare.border_top_right_radius, bare.border_bottom_left_radius, bare.border_bottom_right_radius = style.background_color, style.box_shadows, style.border_top_left_radius, style.border_top_right_radius, style.border_bottom_left_radius, style.border_bottom_right_radius
			body.style = bare
		end
		local group_at = nil
		--: is(group_at, Optional(Placed))
		for r, at in ipairs(grid.rows) do
			local top, high = tops[r] or 0, heights[r] or 0
			local inner = grid.spacing_x + border.left
			if at.is_first and at.group.element then
				group_at = placed.new(inner, top, wide - inner - grid.spacing_x - border.right, high)
				group_at.element = at.group.element
				body.children[#body.children + 1] = group_at
			end
			if group_at and at.group.element then group_at.h = top + high - group_at.y end
			if at.row.element then
				local own = placed.new(inner, top, wide - inner - grid.spacing_x - border.right, high)
				own.element = at.row.element
				body.children[#body.children + 1] = own
			end
		end
		local first, last = nil, nil
		--: is(first, Optional(Number)); is(last, Optional(Number))
		for _, one in ipairs(held) do
			local spot, inside = one.spot, one.inside
			local own = spot.style
			local high = grid.spacing_y * (spot.rows - 1)
			for r = spot.row, spot.row + spot.rows - 1 do high = high + (heights[r] or 0) end
			local left = lefts[spot.column] or 0
			if style.is_rtl then left = wide - left - one.w end
			local top = tops[spot.row] or 0
			local cell = placed.new(left, top, one.w, high)
			local row = grid.rows[spot.row]
			local is_shown = own.is_visible and not (own.hides_empty_cells and not style.has_collapsed_borders and #inside.children == 0 and not inside.content)
			if is_shown then
				local track = grid.tracks[spot.column]
				local column = track and track.column
				if column then
					if column.group and column.group.background_color ~= column.style.background_color then cell.fills[#cell.fills + 1] = column.group.background_color end
					cell.fills[#cell.fills + 1] = column.style.background_color
				end
				if row then
					cell.fills[#cell.fills + 1] = row.group.style.background_color
					cell.fills[#cell.fills + 1] = row.row.style.background_color
				end
				if style.has_collapsed_borders then cell.fills[#cell.fills + 1] = own.background_color else cell.style = own end
			end
			cell.element, cell.opacity, cell.is_visible = spot.cell.box.element, own.opacity, own.is_visible
			local down, how = spot.edges.top, own.vertical_align
			local free = high - spot.edges.top - spot.edges.bottom - inside.h
			if how == "middle" then down = down + free / 2 elseif how == "bottom" then down = down + free
			elseif how ~= "top" then down = (ups[spot.row] or 0) - one.baseline + spot.edges.top end
			inside.x, inside.y = spot.edges.left, down
			cell.is_cut = own.overflow_x ~= "visible"
			cell.children[1] = inside
			local own_first = inside.first
			if own_first and spot.row == 1 and not first and how ~= "top" and how ~= "middle" and how ~= "bottom" then first = top + down + own_first end
			if inside.last then last = top + down + inside.last end
			body.children[#body.children + 1] = cell
		end
		if not first then
			for _, one in ipairs(held) do
				if one.spot.row == 1 and one.inside.first and not first then first = (tops[1] or 0) + one.inside.y + one.inside.first end
			end
		end
		if style.has_collapsed_borders then
			local lines = {}
			--: is(lines, List(placed.Line))
			local function x_of(c)
				--: is(c, Number)
				--: returns(Number)
				local at = c < count and lefts[c + 1] or (lefts[count] or border.left) + (columns[count] or 0)
				return style.is_rtl and wide - at or at
			end
			local function y_of(r)
				--: is(r, Number)
				--: returns(Number)
				return r < #grid.rows and tops[r + 1] or (tops[#grid.rows] or border.top) + (heights[#grid.rows] or 0)
			end
			local function width_at(map, r, c)
				--: is(map, Map(Number, Side)); is(r, Number); is(c, Number)
				--: returns(Number)
				return side_width(map[r * FAR + c])
			end
			for r = 1, #grid.rows do
				for c = 0, count do
					local side = grid.across[r * FAR + c]
					local w = side_width(side)
					if side and w > 0 then lines[#lines + 1] = { x = x_of(c) - w / 2, y = y_of(r - 1), w = w, h = heights[r] or 0, edge = side.edge, color = side.color, is_across = false } end
				end
			end
			for r = 0, #grid.rows do
				for c = 1, count do
					local side = grid.down[r * FAR + c]
					local w = side_width(side)
					if side and w > 0 then
						-- Over the corners, too.
						local a, b = max(width_at(grid.across, r, c - 1), width_at(grid.across, r + 1, c - 1)) / 2, max(width_at(grid.across, r, c), width_at(grid.across, r + 1, c)) / 2
						local from, to = x_of(c - 1), x_of(c)
						if style.is_rtl then from, to, a, b = to, from, b, a end
						lines[#lines + 1] = { x = from - a, y = y_of(r) - w / 2, w = to - from + a + b, h = w, edge = side.edge, color = side.color, is_across = true }
					end
				end
			end
			local rules = placed.new(0, 0, wide, total)
			local content = { discriminator = "rules", lines = lines }
			--: is(content, placed.Rules)
			rules.content = content
			body.children[#body.children + 1] = rules
		end

		if #made.captions == 0 then
			body.first, body.last = first, last
			return body
		end
		local whole = placed.new(0, 0, wide, 0)
		local at = 0
		local function put_captions(is_below)
			--: is(is_below, Boolean)
			--: returns()
			for _, caption in ipairs(made.captions) do
				if caption.style.is_caption_at_bottom == is_below then
					local own = within.block(caption, wide)
					own.y = own.y + at
					whole.children[#whole.children + 1] = own
					at = own.y + own.h
				end
			end
		end
		put_captions(false)
		whole.element, body.element = box.element, nil
		body.y = at
		whole.children[#whole.children + 1] = body
		at = at + total
		put_captions(true)
		whole.h, whole.content_h = at, at
		whole.first, whole.last = first and first + body.y, last and last + body.y
		return whole
	end

	return { widths = widths, width = width_in, lay = lay }
end

return M
