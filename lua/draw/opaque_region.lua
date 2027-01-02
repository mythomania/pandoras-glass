-- Finds where a drawn image is visible, for a window that lets the pointer through elsewhere.
local display_lists = require("draw.display_list")
local memories = require("bind.memory")
local raster = require("draw.raster")

--: local Rect = display_lists.LogicalRect
--: local Bytes = memories.Bytes
-- What find_input_rectangles needs of a surface. The pixels are premultiplied 0xAARRGGBB.
--: PixelBuffer = { pixels = memories.UInt32s, width = Number, height = Number, stride = Number, memory = memories.Memory }
--: extends(raster.Surface, PixelBuffer)

local ceil, floor, max, min = math.ceil, math.floor, math.max, math.min

local M = {}

-- What is thinner than MIN_THICKNESS logical pixels would be too hard to hit, so it's extended by EXTENSION pixels on both sides.
local MIN_THICKNESS, EXTENSION = 6, 4
-- A pixel counts as visible from this fraction of the highest alpha in the image, but at least from MIN_ALPHA of 255.
-- Soft shadows are fainter.
local MIN_ALPHA_FRACTION, MIN_ALPHA = 1 / 4, 8

-- Copies the visible cells, with thin runs extended, along one direction: line_step is the distance between two lines (rows or columns)
-- in the cells, and cell_step the distance between two cells of a line.
local function extend_thin_runs(source, target, line_count, line_step, line_length, cell_step)
	--: is(source, Bytes); is(target, Bytes); is(line_count, Number); is(line_step, Number); is(line_length, Number); is(cell_step, Number)
	--: returns()
	for line = 0, line_count - 1 do
		local offset, position = line * line_step, 0
		while position < line_length do
			if source:get(offset + position * cell_step) == 0 then position = position + 1 continue end
			local run_start = position
			while position < line_length and source:get(offset + position * cell_step) ~= 0 do position = position + 1 end
			if position - run_start < MIN_THICKNESS then
				for extended = max(0, run_start - EXTENSION), min(line_length, position + EXTENSION) - 1 do
					target:set(offset + extended * cell_step, 1)
				end
			end
		end
	end
end

-- The visible cells as rectangles on a grid of this size. nil: they need more than max_rectangles.
local function find_grid_rectangles(is_visible, width, height, grid_size, max_rectangles)
	--: is(is_visible, Bytes); is(width, Number); is(height, Number); is(grid_size, Number); is(max_rectangles, Number)
	--: returns(Optional(List(Rect)))
	local rectangles, previous_row_by_edges = {}, {} --: is(rectangles, List(Rect)); is(previous_row_by_edges, Map(Number, Rect))
	local column_count = ceil(width / grid_size)
	local function has_visible_cell(column, top)
		--: is(column, Number); is(top, Number)
		--: returns(Boolean)
		for y = top, min(height, top + grid_size) - 1 do
			for x = column * grid_size, min(width, (column + 1) * grid_size) - 1 do if is_visible:get(y * width + x) ~= 0 then return true end end
		end
		return false
	end
	for top = 0, height - 1, grid_size do
		local row_by_edges, column = {}, 0 --: is(row_by_edges, Map(Number, Rect))
		while column < column_count do
			if not has_visible_cell(column, top) then column = column + 1 continue end
			local first_column = column
			while column < column_count and has_visible_cell(column, top) do column = column + 1 end
			local left, right, bottom = first_column * grid_size, min(width, column * grid_size), min(height, top + grid_size)
			-- A rectangle of the row above that has the same left and right edge is extended.
			local edges = left * 65536 + right
			local rectangle = previous_row_by_edges[edges]
			if rectangle then rectangle.height = bottom - rectangle.y else
				if #rectangles == max_rectangles then return nil end
				local new_rectangle = { x = left, y = top, width = right - left, height = bottom - top } --: is(new_rectangle, Rect)
				rectangle, rectangles[#rectangles + 1] = new_rectangle, new_rectangle
			end
			row_by_edges[edges] = rectangle
		end
		previous_row_by_edges = row_by_edges
	end
	return rectangles
end

-- The rectangles, in whole logical pixels, where a window that shows this image should receive the pointer. A shape that needs more than
-- max_rectangles is approximated on a coarser grid. scale: pixels of the image per logical pixel.
-- nil: the image is visible everywhere, so the input needn't be restricted. An empty list: it's visible nowhere.
function M.find_input_rectangles(image, scale, max_rectangles)
	--: is(image, PixelBuffer); is(scale, Number); is(max_rectangles, Number)
	--: returns(Optional(List(Rect)))
	local pixels, stride = image.pixels, image.stride
	-- Alpha is in the highest bits, so the largest pixel has the highest alpha.
	local highest_pixel = 0
	for y = 0, image.height - 1 do
		for x = 0, image.width - 1 do highest_pixel = max(highest_pixel, pixels:get(y * stride + x)) end
		if highest_pixel >= 255 * 2 ^ 24 then break end
	end
	if highest_pixel < MIN_ALPHA * 2 ^ 24 then return {} end
	local min_visible_pixel = max(MIN_ALPHA, floor(floor(highest_pixel / 2 ^ 24) * MIN_ALPHA_FRACTION)) * 2 ^ 24
	local width, height = max(1, floor(image.width / scale + 0.5)), max(1, floor(image.height / scale + 0.5))
	local is_visible, is_extended = image.memory.Bytes(width * height), image.memory.Bytes(width * height)
	local is_all_visible = true
	for y = 0, height - 1 do
		local first_row, last_row = floor(y * scale), min(image.height, ceil((y + 1) * scale)) - 1
		for x = 0, width - 1 do
			local has_visible_pixel = false
			for row = first_row, last_row do
				for column = floor(x * scale), min(image.width, ceil((x + 1) * scale)) - 1 do
					if pixels:get(row * stride + column) >= min_visible_pixel then has_visible_pixel = true end
				end
			end
			if has_visible_pixel then
				is_visible:set(y * width + x, 1)
				is_extended:set(y * width + x, 1)
			else is_all_visible = false end
		end
	end
	if is_all_visible then return nil end
	extend_thin_runs(is_visible, is_extended, height, width, width, 1)
	extend_thin_runs(is_visible, is_extended, width, 1, height, width)
	local grid_size = 1
	while true do
		local rectangles = find_grid_rectangles(is_extended, width, height, grid_size, max_rectangles)
		if rectangles then return rectangles end
		grid_size = grid_size * 2
	end
end

return M
