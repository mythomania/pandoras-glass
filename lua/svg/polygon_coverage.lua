-- Calculates how much of each pixel a set of polygons covers, by the nonzero or the even-odd rule. Unlike in draw.outline_area, the
-- polygons may cross themselves and overlap. The coverage is exact horizontally, and sampled at SCANLINES_PER_PIXEL lines vertically.
local memories = require("bind.memory")

local M = {}

local floor, max, min = math.floor, math.max, math.min

local SCANLINES_PER_PIXEL = 16

local PolygonCoverage = {}
PolygonCoverage.__index = PolygonCoverage

-- Calculates the coverage of the pixels from x0, y0 to before x1, y1.
function M.create_polygon_coverage(memory, x0, y0, x1, y1)
	--: is(memory, memories.Memory); is(x0, Number); is(y0, Number); is(x1, Number); is(y1, Number)
	--: returns(PolygonCoverage)
	local width = max(0, x1 - x0)
	local edge_tops, edge_bottoms, edge_xs, edge_slopes, edge_windings, next_edges, first_edges = {}, {}, {}, {}, {}, {}, {} --: is(edge_tops, List(Number)); is(edge_bottoms, List(Number)); is(edge_xs, List(Number)); is(edge_slopes, List(Number)); is(edge_windings, List(Number)); is(next_edges, List(Number)); is(first_edges, Map(Number, Number))
	return setmetatable({ x0 = x0, y0 = y0, x1 = x1, y1 = y1, edge_count = 0, edge_tops = edge_tops, edge_bottoms = edge_bottoms, edge_xs = edge_xs, edge_slopes = edge_slopes, edge_windings = edge_windings, first_edges = first_edges, next_edges = next_edges, coverage_changes = memory.Floats(width + 2), row_coverage = memory.Floats(width + 2) }, PolygonCoverage)
end

-- Removes all polygons.
function PolygonCoverage:clear()
	--: returns()
	self.edge_count, self.first_edges = 0, {}
end

-- points: x and y of each point in turn, in pixels. The polygon is closed automatically.
function PolygonCoverage:add_polygon(points)
	--: is(points, List(Number))
	--: returns()
	local number_count = #points
	if number_count < 4 then return end
	local x0, y0, y1 = self.x0, self.y0, self.y1
	local edge_tops, edge_bottoms, edge_xs, edge_slopes, edge_windings, first_edges, next_edges, edge_count = self.edge_tops, self.edge_bottoms, self.edge_xs, self.edge_slopes, self.edge_windings, self.first_edges, self.next_edges, self.edge_count
	local ax, ay = (points[number_count - 1] or 0) - x0, points[number_count] or 0
	for i = 1, number_count - 1, 2 do
		local bx, by = (points[i] or 0) - x0, points[i + 1] or 0
		if ay ~= by then
			local winding, top_x, top_y, bottom_x, bottom_y = 1, ax, ay, bx, by
			if ay > by then winding, top_x, top_y, bottom_x, bottom_y = -1, bx, by, ax, ay end
			if bottom_y > y0 and top_y < y1 then
				local slope = (bottom_x - top_x) / (bottom_y - top_y)
				local row = max(y0, floor(top_y))
				edge_count = edge_count + 1
				edge_tops[edge_count], edge_bottoms[edge_count], edge_xs[edge_count], edge_slopes[edge_count], edge_windings[edge_count] = top_y, bottom_y, top_x, slope, winding
				next_edges[edge_count] = first_edges[row] or 0
				first_edges[row] = edge_count
			end
		end
		ax, ay = bx, by
	end
	self.edge_count = edge_count
end

-- Calls callback(y, row_coverage, start_x, end_x) for each row that polygons cover, from top to bottom. row_coverage:get(x - x0) is the
-- coverage of pixel x, from 0 to 1, for start_x <= x < end_x. The other pixels of the row aren't covered, and their values are undefined.
-- row_coverage is only valid during the call.
function PolygonCoverage:visit_covered_rows(is_even_odd, callback)
	--: is(is_even_odd, Boolean); is(callback, Function({ Number, memories.Floats, Number, Number }, {}))
	--: returns()
	if self.edge_count == 0 then return end
	local width, x0, y1, coverage_changes, row_coverage = self.x1 - self.x0, self.x0, self.y1, self.coverage_changes, self.row_coverage
	local edge_tops, edge_bottoms, edge_xs, edge_slopes, edge_windings, first_edges, next_edges = self.edge_tops, self.edge_bottoms, self.edge_xs, self.edge_slopes, self.edge_windings, self.first_edges, self.next_edges
	local active_edges, active_edge_count = {}, 0 --: is(active_edges, List(Number))
	local crossing_xs, crossing_windings = {}, {} --: is(crossing_xs, List(Number)); is(crossing_windings, List(Number))
	if width <= 0 then return end
	for y = self.y0, y1 - 1 do
		local kept_edge_count = 0
		for i = 1, active_edge_count do
			local edge = active_edges[i] or 0
			if (edge_bottoms[edge] or 0) > y then
				kept_edge_count = kept_edge_count + 1
				active_edges[kept_edge_count] = edge
			end
		end
		active_edge_count = kept_edge_count
		local edge = first_edges[y] or 0
		while edge > 0 do
			active_edge_count = active_edge_count + 1
			active_edges[active_edge_count] = edge
			edge = next_edges[edge] or 0
		end
		if active_edge_count > 0 then
			-- One scanline is exact if all edges are vertical and span the whole row.
			local scanline_count = 1
			for i = 1, active_edge_count do
				local active_edge = active_edges[i] or 0
				if (edge_slopes[active_edge] or 0) ~= 0 or (edge_tops[active_edge] or 0) > y or (edge_bottoms[active_edge] or 0) < y + 1 then
					scanline_count = SCANLINES_PER_PIXEL
					break
				end
			end
			local scanline_height, min_x, max_x = 1 / scanline_count, width, 0
			for scanline = 0, scanline_count - 1 do
				local scanline_y, crossing_count = y + (scanline + 0.5) * scanline_height, 0
				for i = 1, active_edge_count do
					local active_edge = active_edges[i] or 0
					local edge_top = edge_tops[active_edge] or 0
					if edge_top <= scanline_y and (edge_bottoms[active_edge] or 0) > scanline_y then
						local crossing_x, edge_winding = max(0, min(width, (edge_xs[active_edge] or 0) + (edge_slopes[active_edge] or 0) * (scanline_y - edge_top))), edge_windings[active_edge] or 0
						local position = crossing_count
						while position > 0 and (crossing_xs[position] or 0) > crossing_x do
							crossing_xs[position + 1], crossing_windings[position + 1] = crossing_xs[position] or 0, crossing_windings[position] or 0
							position = position - 1
						end
						crossing_xs[position + 1], crossing_windings[position + 1] = crossing_x, edge_winding
						crossing_count = crossing_count + 1
					end
				end
				local winding, span_start_x = 0, 0
				for i = 1, crossing_count do
					local previous_winding = winding
					winding = is_even_odd and 1 - winding or winding + (crossing_windings[i] or 0)
					if previous_winding == 0 then span_start_x = crossing_xs[i] or 0
					elseif winding == 0 then
						local span_end_x = crossing_xs[i] or 0
						if span_end_x > span_start_x then
							local first_pixel, last_pixel = floor(span_start_x), floor(span_end_x)
							local start_area, end_area = (span_start_x - first_pixel) * scanline_height, (span_end_x - last_pixel) * scanline_height
							coverage_changes:set(first_pixel, coverage_changes:get(first_pixel) + scanline_height - start_area)
							coverage_changes:set(first_pixel + 1, coverage_changes:get(first_pixel + 1) + start_area)
							coverage_changes:set(last_pixel, coverage_changes:get(last_pixel) - scanline_height + end_area)
							coverage_changes:set(last_pixel + 1, coverage_changes:get(last_pixel + 1) - end_area)
							if first_pixel < min_x then min_x = first_pixel end
							if last_pixel + 2 > max_x then max_x = last_pixel + 2 end
						end
					end
				end
			end
			if min_x < max_x then
				local coverage, end_x = 0, min(width, max_x)
				for x = min_x, end_x - 1 do
					coverage = coverage + coverage_changes:get(x)
					row_coverage:set(x, coverage < 1e-4 and 0 or coverage > 0.9999 and 1 or coverage)
				end
				coverage_changes:fill(min_x, min(width + 2, max_x) - min_x, 0)
				if min_x < end_x then callback(y, row_coverage, x0 + min_x, x0 + end_x) end
			end
		end
	end
end

M.PolygonCoverage = PolygonCoverage

return M
