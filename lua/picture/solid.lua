-- Coarse opaque area of an animated picture with transparency, over all frames, for a window that lets the pointer through elsewhere. For still pictures, draw.filled is exact.
--
--   solids.new(picture, told) -> solid; picture: one, or anything that is read like one. One that moves is there wherever one of its frames is. told(): once it's known
--   solid:rects(x, y, scale, leeway, w, h) -> where that is in a room of w by h that shows the picture from x, y on, each of its pixels as large as scale: whole numbers, `leeway` more around each, so
--     that a thin line can be had; nil: it isn't known yet, it can't be read, or there's nothing anywhere, which is no reason for it not to be had at all
--   solid:rects_of(memory, across, down, w, h, boxes) -> the same for a picture that fills this room in another way. across(x), down(y): which place of the picture is seen there. boxes: Rects in pixels of the picture that are opaque, too
--   solid:stop(): nobody wants to know any more
local memories = require("bind.memory")
local filled = require("draw.filled")
local larges = require("picture.large")
local pictures = require("picture.picture")
local popups = require("window.popup")

local M = {}

local ceil, floor, max, min = math.ceil, math.floor, math.max, math.min

-- It's read as large as this at most, and that many of its pixels in each direction are one cell: a line of one pixel in a picture of 4000 still makes one of these an eighth opaque.
local SIDE, CELL = 512, 4
-- What is less opaque than this (of 255) counts as nothing.
local FAINT = 64
-- How many rectangles a window's input region gets at most.
local MOST_PLACES = 1000

--: local Rect = popups.Rect

local Solid = {}
Solid.__index = Solid

function M.new(picture, told)
	--: is(picture, larges.Source); is(told, Function({}, {}))
	-- cells: row after row, for those that have something.
	local self = setmetatable({ across = 0, down = 0, width = picture.width, height = picture.height, cells = {}, is_known = false, has_any = false, request = nil, is_over = false }, Solid)
	--: is(self.cells, Set(Number))
	--: is(self.request, Optional(pictures.Request))
	local step = max(1, max(picture.width, picture.height) / SIDE)
	local size = { width = max(1, floor(picture.width / step + 0.5)), height = max(1, floor(picture.height / step + 0.5)) } --: is(size, pictures.Size)
	self.across, self.down = ceil(size.width / CELL), ceil(size.height / CELL)
	local function add(image)
		--: is(image, pictures.Image)
		local px, cells, across = image.px, self.cells, self.across
		for y = 0, min(image.h, size.height) - 1 do
			local from, row = y * image.w, floor(y / CELL) * across
			for x = 0, min(image.w, size.width) - 1 do
				if px:get(from + x) >= FAINT * 2 ^ 24 then
					cells[row + floor(x / CELL)] = true
					self.has_any = true
				end
			end
		end
	end
	--: is_function(add, { pictures.Image }, {})
	local function read(number)
		--: is(number, Number)
		local wanted = { size = size, number = number, is_mean = true } --: is(wanted, pictures.Wanted)
		self.request = picture:read(wanted, function(image)
			self.request = nil
			if self.is_over then return end
			if image then
				add(image)
				if number + 1 < picture.count then return read(number + 1) end
			end
			self.is_known = image ~= nil
			told()
		end)
	end
	--: is_function(read, { Number }, {})
	read(0)
	return self
end
--: is_function(M.new, { larges.Source, Function({}, {}) }, { Solid })

function Solid:rects(x, y, scale, leeway, w, h)
	--: is(x, Number); is(y, Number); is(scale, Number); is(leeway, Number); is(w, Number); is(h, Number)
	if not self.is_known or not self.has_any then return nil end
	local across, down, cells = self.across, self.down, self.cells
	local wide, high = self.width * scale / across, self.height * scale / down
	local out, above = {}, {} --: is(out, List(Rect)); is(above, Map(String, Rect))
	for row = 0, down - 1 do
		local here, column = {}, 0 --: is(here, Map(String, Rect))
		while column < across do
			if cells[row * across + column] then
				local first = column
				while column < across and cells[row * across + column] do column = column + 1 end
				local left, right = max(0, floor(x + first * wide - leeway)), min(w, ceil(x + column * wide + leeway))
				local top, bottom = max(0, floor(y + row * high - leeway)), min(h, ceil(y + (row + 1) * high + leeway))
				if right > left and bottom > top then
					-- What is as wide as the one above it is one with it.
					local key = ("%d %d"):format(left, right)
					local one = above[key]
					if one then one.h = bottom - one.y else
						local new = { x = left, y = top, w = right - left, h = bottom - top } --: is(new, Rect)
						one, out[#out + 1] = new, new
					end
					here[key] = one
				end
			else column = column + 1 end
		end
		above = here
	end
	return out
end
--: is_function(Solid.rects, { Solid, Number, Number, Number, Number, Number, Number }, { Optional(List(Rect)) })

function Solid:rects_of(memory, across, down, w, h, boxes)
	--: is(memory, memories.Memory); is(across, Function({ Number }, { Number })); is(down, Function({ Number }, { Number })); is(w, Number); is(h, Number); is(boxes, List(Rect))
	if not self.is_known then return nil end
	local columns, rows = self.across, self.down
	local function cell_of(place, size, count)
		--: is(place, Number); is(size, Number); is(count, Number)
		return max(0, min(count - 1, floor(place / size * count)))
	end
	--: is_function(cell_of, { Number, Number, Number }, { Number })
	local seen = memory.Bytes(columns * rows)
	for i = 0, columns * rows - 1 do if self.cells[i] then seen:set(i, 1) end end
	for _, one in ipairs(boxes) do
		for row = cell_of(one.y, self.height, rows), cell_of(one.y + one.h, self.height, rows) do
			for column = cell_of(one.x, self.width, columns), cell_of(one.x + one.w, self.width, columns) do seen:set(row * columns + column, 1) end
		end
	end
	local px, at = memory.UInt32s(w * h), memory.Int32s(w)
	for x = 0, w - 1 do at:set(x, cell_of(across(x + 0.5), self.width, columns)) end
	for y = 0, h - 1 do
		local row = cell_of(down(y + 0.5), self.height, rows) * columns
		for x = 0, w - 1 do if seen:get(row + at:get(x)) ~= 0 then px:set(y * w + x, 0xff000000) end end
	end
	local drawn = { px = px, w = w, h = h, stride = w, new = memory } --: is(drawn, filled.Drawn)
	return filled(drawn, 1, MOST_PLACES)
end
--: is_function(Solid.rects_of, { Solid, memories.Memory, Function({ Number }, { Number }), Function({ Number }, { Number }), Number, Number, List(Rect) }, { Optional(List(Rect)) })

function Solid:stop()
	self.is_over = true
	local request = self.request
	if request then request:cancel() end
	self.request = nil
end

M.Solid = Solid

return M
