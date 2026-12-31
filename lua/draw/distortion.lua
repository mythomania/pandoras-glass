-- Plans how a distorted group is drawn: which point of the content is seen where, and at which sizes the content has to be drawn for that.
-- The painters (draw.painter) draw it.
--
-- The mapping is only evaluated at the corners of square cells, and interpolated linearly between them. The content is drawn once for each
-- level, and each level is twice as large as the one before. A cell uses the level that fits how much it magnifies, so that text is sharp
-- where it's large and doesn't alias where it's small.
--
-- All coordinates are in device pixels.
local bounding_box_indexes = require("draw.bounding_box_index")

local abs, ceil, floor, huge, log, max, min = math.abs, math.ceil, math.floor, math.huge, math.log, math.max, math.min

local M = {}

-- scale: how many times larger than the content it's drawn.
-- x, y, width, height: which part of the content, multiplied by scale, it has.
-- left, top, right, bottom: the bounds of the cells that use it, in what is drawn.
--: DistortionLevel = {
--:   scale = Number, x = Number, y = Number, width = Number, height = Number, left = Number, top = Number, right = Number, bottom = Number,
--: }
-- x, y: the top left corner of the first cell.
-- corner_us, corner_vs: the points of the content that are seen at the corners of the cells, row by row, each with column_count + 1.
-- level_index_by_cell: row by row. 0: the cell shows nothing.
--: Distortion = {
--:   x = Number, y = Number, cell_size = Number, column_count = Number, row_count = Number,
--:   corner_us = List(Number), corner_vs = List(Number), level_index_by_cell = List(Number), levels = List(DistortionLevel),
--: }
-- Gets a point of what is drawn and returns the point u, v of the content that is seen there. Continuous, except for reflections and folds.
--: MapToSource = Function({ Number, Number }, { Number, Number })

local CELL_SIZE = 4
-- The scale of a level is 2 to the power of its exponent.
local MIN_LEVEL_EXPONENT, MAX_LEVEL_EXPONENT = -3, 4
-- By how much, as a power of 2, a level can be magnified before the next larger one is used.
local MAX_ENLARGING_EXPONENT = 0.25
-- Where a narrow ring is magnified a lot, the box around what it shows is still large. A level that would need more pixels than this
-- for each drawn pixel is replaced by the next smaller one.
local MAX_LEVEL_PIXELS_PER_DRAWN_PIXEL = 2
-- Additional pixels on each side of a level, for interpolation and for smooth edges of the content.
local MARGIN = 2

-- x0, y0, x1, y1: the part that is drawn, in whole pixels. is_coarse: uses half the resolution.
-- nil: nothing of the content is visible there.
function M.create_distortion(map_to_source, content_bounds, x0, y0, x1, y1, is_coarse)
	--: is(map_to_source, MapToSource); is(content_bounds, bounding_box_indexes.BoundingBox)
	--: is(x0, Number); is(y0, Number); is(x1, Number); is(y1, Number); is(is_coarse, Boolean)
	--: returns(Optional(Distortion))
	-- All parts use the same grid, so that they fit together.
	x0, y0 = floor(x0 / CELL_SIZE) * CELL_SIZE, floor(y0 / CELL_SIZE) * CELL_SIZE
	local column_count, row_count = ceil((x1 - x0) / CELL_SIZE), ceil((y1 - y0) / CELL_SIZE)
	if column_count <= 0 or row_count <= 0 then return nil end
	local us, vs, exponent_by_cell, corners_per_row = {}, {}, {}, column_count + 1
	--: is(us, List(Number)); is(vs, List(Number)); is(exponent_by_cell, List(Number))
	for row = 0, row_count do
		for column = 0, column_count do us[#us + 1], vs[#vs + 1] = map_to_source(x0 + column * CELL_SIZE, y0 + row * CELL_SIZE) end
	end

	-- For each level: the bounds u0, v0, u1, v1 of what its cells show, and the first and last + 1 column and row of these cells.
	--: LevelExtent = {
	--:   u0 = Number, v0 = Number, u1 = Number, v1 = Number, first_cell_column = Number, first_cell_row = Number, end_cell_column = Number, end_cell_row = Number,
	--: }
	local extents = {} --: is(extents, Map(Number, LevelExtent))
	local function extend_level(exponent, u0, v0, u1, v1, first_cell_column, first_cell_row, end_cell_column, end_cell_row)
		--: is(exponent, Number); is(u0, Number); is(v0, Number); is(u1, Number); is(v1, Number)
		--: is(first_cell_column, Number); is(first_cell_row, Number); is(end_cell_column, Number); is(end_cell_row, Number)
		--: returns()
		local extent = extents[exponent]
		if not extent then
			extents[exponent] = {
				u0 = u0, v0 = v0, u1 = u1, v1 = v1, first_cell_column = first_cell_column, first_cell_row = first_cell_row, end_cell_column = end_cell_column, end_cell_row = end_cell_row,
			}
			return
		end
		extent.u0, extent.v0, extent.u1, extent.v1 = min(extent.u0, u0), min(extent.v0, v0), max(extent.u1, u1), max(extent.v1, v1)
		extent.first_cell_column, extent.first_cell_row = min(extent.first_cell_column, first_cell_column), min(extent.first_cell_row, first_cell_row)
		extent.end_cell_column, extent.end_cell_row = max(extent.end_cell_column, end_cell_column), max(extent.end_cell_row, end_cell_row)
	end
	for row = 0, row_count - 1 do
		for column = 0, column_count - 1 do
			local corner = row * corners_per_row + column + 1
			local below = corner + corners_per_row
			local u00, u10, u01, u11 = us[corner] or 0, us[corner + 1] or 0, us[below] or 0, us[below + 1] or 0
			local v00, v10, v01, v11 = vs[corner] or 0, vs[corner + 1] or 0, vs[below] or 0, vs[below + 1] or 0
			local u0, v0, u1, v1 = min(u00, u10, u01, u11), min(v00, v10, v01, v11), max(u00, u10, u01, u11), max(v00, v10, v01, v11)
			local exponent = -huge
			if u0 < content_bounds.x1 and v0 < content_bounds.y1 and u1 > content_bounds.x0 and v1 > content_bounds.y0 then
				-- The area of a quadrilateral, from its diagonals.
				local shown_area = abs((u11 - u00) * (v01 - v10) - (u01 - u10) * (v11 - v00)) / 2
				exponent = ceil(log(CELL_SIZE * CELL_SIZE / max(shown_area, 1e-6)) / log(2) / 2 - MAX_ENLARGING_EXPONENT)
				exponent = max(MIN_LEVEL_EXPONENT, min(MAX_LEVEL_EXPONENT, exponent))
				if is_coarse then exponent = max(MIN_LEVEL_EXPONENT, exponent - 1) end
				extend_level(exponent, max(u0, content_bounds.x0), max(v0, content_bounds.y0), min(u1, content_bounds.x1), min(v1, content_bounds.y1),
					column, row, column + 1, row + 1)
			end
			exponent_by_cell[#exponent_by_cell + 1] = exponent
		end
	end

	local max_level_pixels = MAX_LEVEL_PIXELS_PER_DRAWN_PIXEL * column_count * row_count * CELL_SIZE * CELL_SIZE
	local replacement_exponents = {} --: is(replacement_exponents, Map(Number, Number))
	for exponent = MAX_LEVEL_EXPONENT, MIN_LEVEL_EXPONENT + 1, -1 do
		local extent = extents[exponent]
		if extent and (extent.u1 - extent.u0) * (extent.v1 - extent.v0) * 4 ^ exponent > max_level_pixels then
			extents[exponent], replacement_exponents[exponent] = nil, exponent - 1
			extend_level(exponent - 1, extent.u0, extent.v0, extent.u1, extent.v1,
				extent.first_cell_column, extent.first_cell_row, extent.end_cell_column, extent.end_cell_row)
		end
	end
	local levels, index_by_exponent = {}, {} --: is(levels, List(DistortionLevel)); is(index_by_exponent, Map(Number, Number))
	for exponent = MIN_LEVEL_EXPONENT, MAX_LEVEL_EXPONENT do
		local extent, scale = extents[exponent], 2 ^ exponent
		if extent then
			local x, y = floor(extent.u0 * scale) - MARGIN, floor(extent.v0 * scale) - MARGIN
			levels[#levels + 1] = {
				scale = scale, x = x, y = y, width = ceil(extent.u1 * scale) + MARGIN - x, height = ceil(extent.v1 * scale) + MARGIN - y,
				left = x0 + extent.first_cell_column * CELL_SIZE, top = y0 + extent.first_cell_row * CELL_SIZE,
				right = x0 + extent.end_cell_column * CELL_SIZE, bottom = y0 + extent.end_cell_row * CELL_SIZE,
			}
			index_by_exponent[exponent] = #levels
		end
	end
	if #levels == 0 then return nil end
	local level_index_by_cell = {} --: is(level_index_by_cell, List(Number))
	for cell_index, cell_exponent in ipairs(exponent_by_cell) do
		local exponent = cell_exponent --: is(exponent, Optional(Number))
		while exponent and replacement_exponents[exponent] do exponent = replacement_exponents[exponent] end
		level_index_by_cell[cell_index] = exponent and index_by_exponent[exponent] or 0
	end
	return {
		x = x0, y = y0, cell_size = CELL_SIZE, column_count = column_count, row_count = row_count, corner_us = us, corner_vs = vs,
		level_index_by_cell = level_index_by_cell, levels = levels,
	}
end

return M
