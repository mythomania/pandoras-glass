-- Coarse opaque area of an animated picture with transparency, over all frames, for a window that lets the pointer through elsewhere. For still pictures, draw.opaque_region is exact.
--
--   solids.new(picture, told) -> solid; picture: one, or anything that is read like one. One that moves is there wherever one of its frames is. told(): once it's known
--   solid:rects(x, y, scale, leeway, w, h) -> where that is in a room of w by h that shows the picture from x, y on, each of its pixels as large as scale: whole numbers, `leeway` more around each, so
--     that a thin line can be had; nil: it isn't known yet, it can't be read, or there's nothing anywhere, which is no reason for it not to be had at all
--   solid:rects_of(memory, across, down, w, h, boxes) -> the same for a picture that fills this room in another way. across(x), down(y): which place of the picture is seen there. boxes: Rects in pixels of the picture that are opaque, too
--   solid:stop(): nobody wants to know any more
local memories = require("bind.memory")
local find_opaque_rectangles = require("draw.opaque_region")
local large_image = require("image.large_image")
local pictures = require("image.image")
local popups = require("window.popup")

local M = {}

local ceil, floor, max, min = math.ceil, math.floor, math.max, math.min

-- It's read as large as this at most, and that many of its pixels in each direction are one cell: a line of one pixel in a picture of 4000 still makes one of these an eighth opaque.
local MAX_READ_SIDE_PX, CELL_SIDE_PX = 512, 4
-- What is less opaque than this (of 255) counts as nothing.
local MIN_VISIBLE_ALPHA = 64
-- How many rectangles a window's input region gets at most.
local MAX_RECTANGLES = 1000

--: local Rect = popups.Rect

local OpaqueRegion = {}
OpaqueRegion.__index = OpaqueRegion

function M.create_opaque_region(picture, callback)
	--: is(picture, large_image.ImageSource); is(callback, Function({}, {}))
	--: returns(OpaqueRegion)
	-- cells: row after row, for those that have something.
	local self = setmetatable({ column_count = 0, row_count = 0, width = picture.width, height = picture.height, opaque_cells = {}, is_loaded = false, has_opaque_cells = false, request = nil, is_canceled = false }, OpaqueRegion)
	--: is(self.opaque_cells, Set(Number))
	--: is(self.request, Optional(large_image.CancelableRequest))
	local step = max(1, max(picture.width, picture.height) / MAX_READ_SIDE_PX)
	local size = { width = max(1, floor(picture.width / step + 0.5)), height = max(1, floor(picture.height / step + 0.5)) } --: is(size, pictures.ImageSize)
	self.column_count, self.row_count = ceil(size.width / CELL_SIDE_PX), ceil(size.height / CELL_SIDE_PX)
	local function add_opaque_cells(image)
		--: is(image, pictures.Image)
		--: returns()
		local px, opaque_cells, column_count = image.px, self.opaque_cells, self.column_count
		for y = 0, min(image.h, size.height) - 1 do
			local row_offset, first_cell = y * image.w, floor(y / CELL_SIDE_PX) * column_count
			for x = 0, min(image.w, size.width) - 1 do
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
		local read_options = { output_size = size, frame_number = frame_number, should_average_pixels = true } --: is(read_options, pictures.ImageReadOptions)
		self.request = picture:read(read_options, function(image)
			self.request = nil
			if self.is_canceled then return end
			if image then
				add_opaque_cells(image)
				if frame_number + 1 < picture.frame_count then return read_frame(frame_number + 1) end
			end
			self.is_loaded = image ~= nil
			callback()
		end)
	end
	read_frame(0)
	return self
end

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
					-- What is as wide as the one above it is one with it.
					local key = ("%d %d"):format(left, right)
					local rectangle = rectangles_above[key]
					if rectangle then rectangle.h = bottom - rectangle.y else
						local new_rectangle = { x = left, y = top, w = right - left, h = bottom - top } --: is(new_rectangle, Rect)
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
		for row = get_cell_index(rectangle.y, self.height, row_count), get_cell_index(rectangle.y + rectangle.h, self.height, row_count) do
			for column = get_cell_index(rectangle.x, self.width, column_count), get_cell_index(rectangle.x + rectangle.w, self.width, column_count) do is_cell_opaque:set(row * column_count + column, 1) end
		end
	end
	local px, columns_by_x = memory.UInt32s(w * h), memory.Int32s(w)
	for x = 0, w - 1 do columns_by_x:set(x, get_cell_index(image_x_from_x(x + 0.5), self.width, column_count)) end
	for y = 0, h - 1 do
		local first_cell = get_cell_index(image_y_from_y(y + 0.5), self.height, row_count) * column_count
		for x = 0, w - 1 do if is_cell_opaque:get(first_cell + columns_by_x:get(x)) ~= 0 then px:set(y * w + x, 0xff000000) end end
	end
	local pixel_buffer = { px = px, w = w, h = h, stride = w, memory = memory } --: is(pixel_buffer, find_opaque_rectangles.PixelBuffer)
	return find_opaque_rectangles(pixel_buffer, 1, MAX_RECTANGLES)
end

function OpaqueRegion:cancel()
	self.is_canceled = true
	local request = self.request
	if request then request:cancel() end
	self.request = nil
end

M.Solid = OpaqueRegion

return M
