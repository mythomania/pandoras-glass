-- A picture that is read as it is seen, so that also one much larger than the screen is as sharp as it can be, and takes no more room
-- than what is seen of it: all of it once, as large as the place where it is seen, and beyond that only the part in sight. What is there
-- already stands in its place until the rest comes. For what ui.shown calls `large`.
--
--   larges.new(picture, timers) -> large; picture: a picture.picture Picture, which its owner closes, or anything that is read like one; timers: ui.timer's, for one
--     that moves
--   large:draw(list, w, h, seen, scale): as ui.shown's Large, and asks for what is missing
--   large.why: what went wrong when it was read last, or nil. changes: "" when there is something else to see
--   large:stop(): nobody wants to see it any more
local changes = require("things.changes")
local controls = require("ui.control")
local display = require("draw.list")
local pictures = require("picture.picture")
local timers = require("ui.timer")

local M = {}

local abs, ceil, floor, max, min = math.abs, math.ceil, math.floor, math.max, math.min

-- How much more than what is seen is read on each side, in parts of that.
local BESIDE = 0.25
-- The shortest time that one of several is seen (s).
local SHORTEST = 0.02

-- part: which one of the picture it is, in the picture's pixels. sharp: how many of its own pixels one of those has.
--: Piece = { image = pictures.Image, part = pictures.Part, sharp = Number, number = Number }

--: Source = { width = Number, height = Number, count = Number, has_alpha = Boolean, read = Method({ pictures.Wanted, pictures.Shown }, { pictures.Request }) }
--: extends(pictures.Picture, Source)

local Large = {}
Large.__index = Large

function M.new(picture, all)
	--: is(picture, Source)
	--: is(all, timers.Timers)
	local large = setmetatable({ picture = picture, timers = all, whole = nil, piece = nil, request = nil, timer = nil, number = 0, why = nil,
		failed = nil, changes = changes.new() }, Large)
	--: is(large.whole, Optional(Piece))
	--: is(large.piece, Optional(Piece))
	--: is(large.request, Optional(pictures.Request))
	--: is(large.timer, Optional(timers.Timer))
	--: is(large.why, Optional(String))
	--: is(large.failed, Optional(String))
	return large
end

-- One after the other: what came first is shown first, so that something is seen to happen while somebody scrolls. How sharp all of it is
-- depends on what is seen by then.
local function ask(self, part, size, is_whole)
	--: is(self, Large)
	--: is(part, pictures.Part)
	--: is(size, pictures.Size)
	--: is(is_whole, Boolean)
	local number = self.number
	local what = ("%d %d %d %d %d %d %d"):format(part.x, part.y, part.width, part.height, size.width, size.height, number)
	-- What went wrong once isn't tried again and again.
	if self.request or self.failed == what then return end
	-- Of the whole it is known at once how small it can be decoded.
	local wanted = { part = not is_whole and part or nil, size = size, number = number }
	--: is(wanted, pictures.Wanted)
	self.request = self.picture:read(wanted, function(image, why)
		self.request, self.why, self.failed = nil, why, not image and what or nil
		if image then
			local piece = { image = image, part = part, sharp = image.w / part.width, number = number }
			--: is(piece, Piece)
			if is_whole then self.whole = piece else self.piece = piece end
			local length = image.length
			if is_whole and length and self.picture.count > 1 and not self.timer then
				self.timer = self.timers:after(max(SHORTEST, length) * 1000, function()
					self.timer, self.number = nil, (number + 1) % self.picture.count
					self.changes:wrote("")
				end)
			end
		end
		self.changes:wrote("")
	end)
end

function Large:draw(list, w, h, seen, scale)
	--: is(list, display.DisplayList)
	--: is(w, Number)
	--: is(h, Number)
	--: is(seen, controls.Box)
	--: is(scale, Number)
	local picture, whole, piece = self.picture, self.whole, self.piece
	if w <= 0 or h <= 0 or seen.w <= 0 or seen.h <= 0 then return end
	-- Of the picture's pixels: what is seen, and how many device pixels one of them gets.
	local across, down = picture.width / w, picture.height / h
	local x0, y0, x1, y1 = seen.x * across, seen.y * down, (seen.x + seen.w) * across, (seen.y + seen.h) * down
	local sharp = min(1, max(w * scale / picture.width, h * scale / picture.height))
	local function draw(one)
		--: is(one, Piece)
		local part = one.part
		local left, top, wide, high = part.x / across, part.y / down, part.width / across, part.height / down
		list:shape({ x = left, y = top, w = wide, h = high }, { kind = "picture", image = one.image, x = left, y = top, w = wide, h = high })
	end
	-- More pixels than there are places for don't look better, and as many as all of it has are enough.
	local function is_enough(one) return one.sharp >= 1 or abs(one.sharp / sharp - 1) < 0.02 end
	--: is_function(is_enough, { Piece }, { Boolean })
	if not whole or whole.number ~= self.number then
		-- As sharp as it is seen, or if that isn't all of it, so that all of it would fill what is seen.
		local fits = min(sharp, max(seen.w * scale / picture.width, seen.h * scale / picture.height))
		ask(self, { x = 0, y = 0, width = picture.width, height = picture.height },
			{ width = max(1, floor(picture.width * fits + 0.5)), height = max(1, floor(picture.height * fits + 0.5)) }, true)
	end
	if not whole then return end
	if is_enough(whole) or whole.sharp > sharp then return draw(whole) end
	local part = piece and piece.part
	local covers = part ~= nil and part.x <= x0 + 0.01 and part.y <= y0 + 0.01 and part.x + part.width >= x1 - 0.01 and part.y + part.height >= y1 - 0.01
	if not (covers and piece and is_enough(piece) and piece.number == self.number) then
		local more_x, more_y = (x1 - x0) * BESIDE, (y1 - y0) * BESIDE
		local left, top = max(0, floor(x0 - more_x)), max(0, floor(y0 - more_y))
		local wide, high = min(picture.width, ceil(x1 + more_x)) - left, min(picture.height, ceil(y1 + more_y)) - top
		if wide > 0 and high > 0 then
			ask(self, { x = left, y = top, width = wide, height = high }, { width = max(1, floor(wide * sharp + 0.5)), height = max(1, floor(high * sharp + 0.5)) }, false)
		end
	end
	-- What can be seen through would be seen twice.
	if not covers and (not piece or not picture.has_alpha) or not piece then draw(whole) end
	if piece and (covers or not picture.has_alpha) then draw(piece) elseif piece then draw(whole) end
end

function Large:stop()
	local request, timer = self.request, self.timer
	if request then request:cancel() end
	if timer then self.timers:stop(timer) end
	self.request, self.timer = nil, nil
end

M.Large = Large

return M
