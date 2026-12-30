-- The shape of the program's icon: three cards, fanned out, the right one in front. lua/windows/packaged/icon.lua draws it in glass, and pdog.tray_picture in one color.
--
--   Lengths are in 64ths of the icon's width, and y goes down. A card is named by its number: 1 is in front, CARD_COUNT at the back
--   distance(card, x, y) -> how far a point is from the edge of a card, less than 0 inside
--   on_card(card, x, y) -> the point as seen from the center of a card: across, down
local M = { HALF_WIDTH = 12, HALF_HEIGHT = 21, CARD_COUNT = 3 }

local ROUND = 5.5
local PIVOT_X, PIVOT_Y, PIVOT_BELOW = 32, 56, 27 -- the point the cards turn around, and how far it is below their centers
local TURN = math.rad(23)
local COS, SIN = {}, {} --: is(COS, List(Number)); is(SIN, List(Number))
for card, turn in ipairs({ TURN, 0, -TURN }) do COS[card], SIN[card] = math.cos(turn), math.sin(turn) end

local abs, max, min, sqrt = math.abs, math.max, math.min, math.sqrt

function M.on_card(card, x, y)
	--: is(card, Number); is(x, Number); is(y, Number)
	--: returns(Number, Number)
	local cos, sin = COS[card] or 1, SIN[card] or 0
	x, y = x - PIVOT_X, y - PIVOT_Y
	return x * cos + y * sin, y * cos - x * sin + PIVOT_BELOW
end

function M.distance(card, x, y)
	--: is(card, Number); is(x, Number); is(y, Number)
	--: returns(Number)
	local across, down = M.on_card(card, x, y)
	across, down = abs(across) - M.HALF_WIDTH + ROUND, abs(down) - M.HALF_HEIGHT + ROUND
	return sqrt(max(across, 0) ^ 2 + max(down, 0) ^ 2) + min(max(across, down), 0) - ROUND
end

return M
