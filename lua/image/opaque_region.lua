-- Finds the approximate opaque region of a transparent image over all frames of its animation, for a window that lets the pointer through
-- elsewhere. For still images, draw.opaque_region is exact.
local display_lists = require("draw.display_list")
local memories = require("bind.memory")
local opaque_regions = require("draw.opaque_region")
local large_image = require("image.large_image")
local image_reader = require("image.image_reader")

local M = {}

local ceil, floor, max, min = math.ceil, math.floor, math.max, math.min

-- MAX_READ_SIDE_PX: The image is reduced to this size at most. A line that is 1 pixel wide in an image of 4000 pixels still makes a reduced
-- pixel 1/8 opaque.
-- CELL_SIDE_PX: Size of a cell in reduced pixels.
local MAX_READ_SIDE_PX, CELL_SIDE_PX = 512, 4
-- Less opaque pixels count as transparent.
local MIN_VISIBLE_ALPHA = 64
-- Limit for the input region of a window.
local MAX_RECTANGLES = 1000

--: local Rect = display_lists.LogicalRect

local OpaqueRegion = {}
OpaqueRegion.__index = OpaqueRegion

-- create_opaque_region(image_source, callback): Reads all frames, then calls callback(). callback() isn't called after cancel().
function M.create_opaque_region(image_source, callback)
	--: is(image_source, large_image.ImageSource); is(callback, Function({}, {}))
	--: returns(OpaqueRegion)
	-- opaque_cells: The indexes of the cells, counted row by row, that are opaque in any frame.
	local self = setmetatable({ column_count = 0, row_count = 0, width = image_source.width, height = image_source.height, opaque_cells = {}, is_loaded = false, has_opaque_cells = false, request = nil, is_canceled = false }, OpaqueRegion)
	--: is(self.opaque_cells, Set(Number))
	--: is(self.request, Optional(large_image.CancelableRequest))
	local step = max(1, max(image_source.width, image_source.height) / MAX_READ_SIDE_PX)
	local size = { width = max(1, floor(image_source.width / step + 0.5)), height = max(1, floor(image_source.height / step + 0.5)) } --: is(size, image_reader.ImageSize)
	self.column_count, self.row_count = ceil(size.width / CELL_SIDE_PX), ceil(size.height / CELL_SIDE_PX)
	local function add_opaque_cells(image)
		--: is(image, image_reader.Image)
		--: returns()
		local px, opaque_cells, column_count = image.pixels, self.opaque_cells, self.column_count
		for y = 0, min(image.height, size.height) - 1 do
			local row_offset, first_cell = y * image.width, floor(y / CELL_SIDE_PX) * column_count
			for x = 0, min(image.width, size.width) - 1 do
				if px:get(row_offset + x) >= MIN_VISIBLE_ALPHA * 2 ^ 24 then
					opaque_cells[first_cell + floor(x / CELL_SIDE_PX)] = true
					self.has_opaque_cells = true
				end
			end
		end
	end
	local function read_frame(frame_number)
		--: is(frame_number, Number)
		--: returns()
		local read_options = { output_size = size, frame_number = frame_number, should_average_pixels = true } --: is(read_options, image_reader.ImageReadOptions)
		self.request = image_source:read(read_options, function(image)
			self.request = nil
			if self.is_canceled then return end
			if image then
				add_opaque_cells(image)
				if frame_number + 1 < image_source.frame_count then return read_frame(frame_number + 1) end
			end
			self.is_loaded = image ~= nil
			callback()
		end)
	end
	read_frame(0)
	return self
end

-- list_opaque_rectangles(x, y, scale, margin, w, h): Returns the opaque rectangles in integers for an image that is displayed at x, y in an
-- area of w x h, or nil if the region isn't loaded, can't be read, or is empty. Returning nil for an empty region keeps the image
-- reachable.
--   scale: Displayed size of an image pixel.
--   margin: Added on each side, so that the pointer can hit thin lines.
function OpaqueRegion:list_opaque_rectangles(x, y, scale, margin, w, h)
	--: is(x, Number); is(y, Number); is(scale, Number); is(margin, Number); is(w, Number); is(h, Number)
	--: returns(Optional(List(Rect)))
	if not self.is_loaded or not self.has_opaque_cells then return nil end
	local column_count, row_count, opaque_cells = self.column_count, self.row_count, self.opaque_cells
	local cell_width, cell_height = self.width * scale / column_count, self.height * scale / row_count
	local rectangles, rectangles_above = {}, {} --: is(rectangles, List(Rect)); is(rectangles_above, Map(String, Rect))
	for row = 0, row_count - 1 do
		local rectangles_in_row, column = {}, 0 --: is(rectangles_in_row, Map(String, Rect))
		while column < column_count do
			if opaque_cells[row * column_count + column] then
				local first_column = column
				while column < column_count and opaque_cells[row * column_count + column] do column = column + 1 end
				local left, right = max(0, floor(x + first_column * cell_width - margin)), min(w, ceil(x + column * cell_width + margin))
				local top, bottom = max(0, floor(y + row * cell_height - margin)), min(h, ceil(y + (row + 1) * cell_height + margin))
				if right > left and bottom > top then
					-- Extend the rectangle above if it has the same columns.
					local key = ("%d %d"):format(left, right)
					local rectangle = rectangles_above[key]
					if rectangle then rectangle.height = bottom - rectangle.y else
						local new_rectangle = { x = left, y = top, width = right - left, height = bottom - top } --: is(new_rectangle, Rect)
						rectangle, rectangles[#rectangles + 1] = new_rectangle, new_rectangle
					end
					rectangles_in_row[key] = rectangle
				end
			else column = column + 1 end
		end
		rectangles_above = rectangles_in_row
	end
	return rectangles
end

-- list_mapped_opaque_rectangles(memory, image_x_from_x, image_y_from_y, w, h, opaque_rectangles): Returns the opaque rectangles for an
-- image that is displayed in an area of w x h in any arrangement, or nil if the region isn't loaded, is empty or covers
-- all of the area. Returning nil for an empty region keeps the image reachable.
--   image_x_from_x(x), image_y_from_y(y): Return the position in the image that is displayed there.
--   opaque_rectangles: Parts of the image, in image pixels, that count as opaque in any case.
function OpaqueRegion:list_mapped_opaque_rectangles(memory, image_x_from_x, image_y_from_y, w, h, opaque_rectangles)
	--: is(memory, memories.Memory); is(image_x_from_x, Function({ Number }, { Number })); is(image_y_from_y, Function({ Number }, { Number })); is(w, Number); is(h, Number); is(opaque_rectangles, List(Rect))
	--: returns(Optional(List(Rect)))
	if not self.is_loaded then return nil end
	local column_count, row_count = self.column_count, self.row_count
	local function get_cell_index(position, size, cell_count)
		--: is(position, Number); is(size, Number); is(cell_count, Number)
		--: returns(Number)
		return max(0, min(cell_count - 1, floor(position / size * cell_count)))
	end
	local is_cell_opaque = memory.Bytes(column_count * row_count)
	for i = 0, column_count * row_count - 1 do if self.opaque_cells[i] then is_cell_opaque:set(i, 1) end end
	for _, rectangle in ipairs(opaque_rectangles) do
		for row = get_cell_index(rectangle.y, self.height, row_count), get_cell_index(rectangle.y + rectangle.height, self.height, row_count) do
			for column = get_cell_index(rectangle.x, self.width, column_count), get_cell_index(rectangle.x + rectangle.width, self.width, column_count) do is_cell_opaque:set(row * column_count + column, 1) end
		end
	end
	local px, columns_by_x = memory.UInt32s(w * h), memory.Int32s(w)
	for x = 0, w - 1 do columns_by_x:set(x, get_cell_index(image_x_from_x(x + 0.5), self.width, column_count)) end
	for y = 0, h - 1 do
		local first_cell = get_cell_index(image_y_from_y(y + 0.5), self.height, row_count) * column_count
		for x = 0, w - 1 do if is_cell_opaque:get(first_cell + columns_by_x:get(x)) ~= 0 then px:set(y * w + x, 0xff000000) end end
	end
	local pixel_buffer = { pixels = px, width = w, height = h, stride = w, memory = memory } --: is(pixel_buffer, opaque_regions.PixelBuffer)
	local rectangles = opaque_regions.find_input_rectangles(pixel_buffer, 1, MAX_RECTANGLES)
	return rectangles and #rectangles > 0 and rectangles or nil
end

function OpaqueRegion:cancel()
	--: returns()
	self.is_canceled = true
	local request = self.request
	if request then request:cancel() end
	self.request = nil
end


return M
