-- A lens: a round area in which content is shown changed, such as larger.
--
-- Drawing and hit testing use the same function, a Kind's `at`. All in logical pixels.
--
-- Kind:
--   id, label, words: as an action in the command palette (everything.shipped's Person)
--   at(x, y, r, amount) -> x, y: the point of the content that is shown at x, y. Both from the center of the lens. r: its radius. amount: how strong it is
--   plain(amount) -> how much larger everything in it is, if `at` does nothing else; nil: `at` distorts
--   draw(on, x, y, r, amount): what lies over the content, such as a reflection; nil: nothing
--   amount: { first, least, most, step }. step: how many times stronger one step of the wheel or a button makes it; nil: STEP
--   clicks: what the pointer hits inside it: "shown": what is shown there, "through": what is there without the lens, "none": nothing
--
--   lens.new(kind, x, y, r, own) -> Lens, with its center at x, y. own: what isn't up to the kind: fonts: for what it says; amount: instead of the kind's
--   lens:say(scale): shows on the ring how large the content is seen in it, in percent. scale: the content's own, 1 for original size; nil: it has none, and counts as 1. Only where everything is made larger evenly
--   lens:part_at(x, y) -> "inside", "rim", "close", "larger", "smaller", or nil: beside it
--   lens:hold(whether): while it's held, it moves, and may be less sharp
--   lens:content_at(x, y) -> the point of the content there. Also beside the lens, as if it went on
--   lens:box() -> x0, y0, x1, y1: all that is drawn of it
--   lens:box_of(x0, y0, x1, y1) -> where that part of the content is shown in it, as a box, or nil
--   lens:covers() -> up to where the lens hides what is under it, from its center: within the ring
--   lens:draw_through(on, content): the content as it's seen in the lens. lens:draw_frame(on): the ring and what is on that
--   lens:cut_to(on, list): what of the list lies in it, unchanged
--   lens:draw(on, content, w, h): the content, w by h, with the lens over it
--   lens.SCROLLED: so much of a touchpad's scrolling is one step, logical pixels
--   lens.count: another number after each change
local display = require("draw.list")
local layouts = require("text.layout")
local paints = require("draw.paint")
local shapes = require("draw.shape")
local windows = require("window.window")

local M = {}

local cos, exp, floor, max, min, rad, sin = math.cos, math.exp, math.floor, math.max, math.min, math.rad, math.sin

--: Amount = { first = Number, least = Number, most = Number, step = Optional(Number) }
--: Own = { fonts = layouts.Fonts, amount = Optional(Amount) }
--: Kind = { id = String, label = String, words = String, clicks = String, amount = Amount, plain = Optional(Function({ Number }, { Number })), draw = Optional(Function({ display.DisplayList, Number, Number, Number, Number }, {})), at = Function({ Number, Number, Number, Number }, { Number, Number }) }
--: extends(layouts.Layout, display.Layout)
--: Button = { name = String, angle = Number }

-- How wide the ring is that it's held by, the buttons on that, and how far the shadow goes.
local RIM, BUTTON, SHADOW = 10, 11, 12
-- One step of the wheel or a button, unless the amount says it.
local STEP = 1.25
M.SCROLLED = 50
local RING, EDGE, DARK, SIGN = 0xfff2f4f8, 0xff5a6270, 0x60000000, 0xff1d2127
-- Where they are on the ring, in degrees clockwise from the right.
-- What it says is opposite to the buttons for that. In logical pixels: the size of its letters, how high it is, and what is around the text.
local SAID_AT, LETTERS, HIGH, PAD = 135, 12, 20, 7
local BUTTONS = { { name = "close", angle = -45 }, { name = "larger", angle = 33 }, { name = "smaller", angle = 57 } }
--: is(BUTTONS, List(Button))

local Lens = {}
Lens.__index = Lens

function M.new(kind, x, y, r, own)
	--: is(kind, Kind); is(x, Number); is(y, Number); is(r, Number); is(own, Own)
	local range = own.amount or kind.amount
	return setmetatable({ kind = kind, x = x, y = y, r = r, amount = max(range.least, min(range.most, range.first)), range = range, fonts = own.fonts, said = nil, laid = nil, is_held = false, count = 0 }, Lens)
end

function Lens:say(scale)
	--: is(scale, Optional(Number))
	local plain = self.kind.plain
	if not plain then return end
	local percent = plain(self.amount) * (scale or 1) * 100
	local text = percent < 10 and ("%.1f %%"):format(percent) or ("%.0f %%"):format(percent)
	if text == self.said then return end
	local laid = layouts.new(text, { fonts = self.fonts, size = LETTERS }) --: is(laid, Optional(layouts.Layout))
	self.said, self.laid, self.count = text, laid, self.count + 1
end
--: is_function(Lens.say, { Lens, Optional(Number) }, {})

-- Where that is: left, top and how wide it is; nil: it says nothing.
local function said_at(self)
	--: is(self, Lens)
	local laid = self.laid --: is(laid, Optional(layouts.Layout))
	if not laid then return nil, 0, 0 end
	local by, wide = self.r + RIM / 2, laid.width + 2 * PAD
	return self.x + cos(rad(SAID_AT)) * by - wide / 2, self.y + sin(rad(SAID_AT)) * by - HIGH / 2, wide
end
--: is_function(said_at, { Lens }, { Optional(Number), Number, Number })

function Lens:move(x, y)
	--: is(x, Number); is(y, Number)
	if x == self.x and y == self.y then return end
	self.x, self.y, self.count = x, y, self.count + 1
end

function Lens:hold(whether)
	--: is(whether, Boolean)
	if whether == self.is_held then return end
	self.is_held = whether
	if not self.kind.plain then self.count = self.count + 1 end
end

-- steps: of the wheel, more than 0 for larger
function Lens:strengthen(steps)
	--: is(steps, Number)
	local range = self.range
	local now = max(range.least, min(range.most, self.amount * (range.step or STEP) ^ steps))
	if now ~= self.amount then self.amount, self.count = now, self.count + 1 end
end

-- The center of a button.
local function button_at(self, angle)
	--: is(self, Lens); is(angle, Number)
	local by = self.r + RIM / 2
	return self.x + cos(rad(angle)) * by, self.y + sin(rad(angle)) * by
end
--: is_function(button_at, { Lens, Number }, { Number, Number })

function Lens:part_at(x, y)
	--: is(x, Number); is(y, Number)
	for _, one in ipairs(BUTTONS) do
		local bx, by = button_at(self, one.angle)
		if (x - bx) ^ 2 + (y - by) ^ 2 <= BUTTON ^ 2 then return one.name end
	end
	local left, top, wide = said_at(self)
	if left and x >= left and x < left + wide and y >= top and y < top + HIGH then return "rim" end
	local far = (x - self.x) ^ 2 + (y - self.y) ^ 2
	return far < self.r ^ 2 and "inside" or far <= (self.r + RIM) ^ 2 and "rim" or nil
end
--: is_function(Lens.part_at, { Lens, Number, Number }, { Optional(String) })

function Lens:content_at(x, y)
	--: is(x, Number); is(y, Number)
	local u, v = self.kind.at(x - self.x, y - self.y, self.r, self.amount)
	return self.x + u, self.y + v
end
--: is_function(Lens.content_at, { Lens, Number, Number }, { Number, Number })

function Lens:box()
	local far = self.r + max(RIM, RIM / 2 + BUTTON) + SHADOW * 2
	return self.x - far, self.y - far, self.x + far, self.y + far
end
--: is_function(Lens.box, { Lens }, { Number, Number, Number, Number })

function Lens:box_of(x0, y0, x1, y1)
	--: is(x0, Number); is(y0, Number); is(x1, Number); is(y1, Number)
	local left, top, right, bottom, plain = self.x - self.r, self.y - self.r, self.x + self.r, self.y + self.r, self.kind.plain
	-- For a distorting one, only the way from the lens to the content is known.
	if not plain then return left, top, right, bottom end
	local by = plain(self.amount)
	x0, y0 = max(left, self.x + (x0 - self.x) * by), max(top, self.y + (y0 - self.y) * by)
	x1, y1 = min(right, self.x + (x1 - self.x) * by), min(bottom, self.y + (y1 - self.y) * by)
	if x0 >= x1 or y0 >= y1 then return nil, 0, 0, 0 end
	return x0, y0, x1, y1
end
--: is_function(Lens.box_of, { Lens, Number, Number, Number, Number }, { Optional(Number), Number, Number, Number })

local function circle(x, y, r)
	--: is(x, Number); is(y, Number); is(r, Number)
	return { x = x - r, y = y - r, w = 2 * r, h = 2 * r, round = r, corners = nil, blur = nil, path = nil, border = nil, hole = nil }
end
--: is_function(circle, { Number, Number, Number }, { shapes.Shape })

-- What of list lies in it, unchanged.
function Lens:cut_to(on, list)
	--: is(on, display.DisplayList); is(list, display.DisplayList)
	on:group(list, { cut = circle(self.x, self.y, self.r) })
end

-- Two surfaces are never sure to change in the same frame. Near the inner edge of the ring, the hole can be behind by almost the whole width of that before it shows outside.
function Lens:covers() return self.r + 2 end

-- The shadow of a disk, as if it was blurred by SHADOW. Drawing a blurred shape takes several ms for each frame on the processor; a gradient less than 1.
local function shadow_of(x, y, r)
	--: is(x, Number); is(y, Number); is(r, Number)
	local far, stops = r + SHADOW * 2, {} --: is(stops, paints.Stops)
	for i = -4, 8 do
		local at = i * SHADOW / 4
		-- Close to the integral of a Gaussian with a deviation of half of that.
		stops[#stops + 1] = { (r + at) / far, floor(DARK / 2 ^ 24 / (1 + exp(3.4 * at / SHADOW)) + 0.5) * 2 ^ 24 }
	end
	return { kind = "radial", x = x, y = y, rx = far, ry = far, stops = stops }
end
--: is_function(shadow_of, { Number, Number, Number }, { paints.Paint })

-- The ring and what is on it.
function Lens:draw_frame(on)
	--: is(on, display.DisplayList)
	local x, y, r = self.x, self.y, self.r
	local out = r + RIM
	local shadow = circle(x, y + 2, out + SHADOW * 2)
	shadow.hole = circle(x, y, out - 1)
	on:shape(shadow, shadow_of(x, y + 2, out))
	on:shape({ x = x - out, y = y - out, w = 2 * out, h = 2 * out, round = out, border = RIM }, RING)
	on:shape({ x = x - out, y = y - out, w = 2 * out, h = 2 * out, round = out, border = 1 }, EDGE)
	on:shape({ x = x - r - 1, y = y - r - 1, w = 2 * r + 2, h = 2 * r + 2, round = r + 1, border = 1 }, EDGE)
	for _, one in ipairs(BUTTONS) do
		local bx, by = button_at(self, one.angle)
		on:shape(circle(bx, by, BUTTON), RING)
		on:shape({ x = bx - BUTTON, y = by - BUTTON, w = 2 * BUTTON, h = 2 * BUTTON, round = BUTTON, border = 1 }, EDGE)
		if one.name == "close" then
			on:stroke({ bx - 3.5, by - 3.5, bx + 3.5, by + 3.5 }, 1.5, SIGN)
			on:stroke({ bx + 3.5, by - 3.5, bx - 3.5, by + 3.5 }, 1.5, SIGN)
		else
			on:stroke({ bx - 4.5, by, bx + 4.5, by }, 1.5, SIGN)
			if one.name == "larger" then on:stroke({ bx, by - 4.5, bx, by + 4.5 }, 1.5, SIGN) end
		end
	end
	local left, top, wide = said_at(self)
	local laid = self.laid --: is(laid, Optional(layouts.Layout))
	if left and laid then
		on:shape({ x = left, y = top, w = wide, h = HIGH, round = HIGH / 2 }, RING)
		on:shape({ x = left, y = top, w = wide, h = HIGH, round = HIGH / 2, border = 1 }, EDGE)
		on:text(laid, left + PAD, top + (HIGH - laid.height) / 2, SIGN)
	end
end

function Lens:draw_through(on, content)
	--: is(on, display.DisplayList); is(content, display.DisplayList)
	local x, y, r, kind, amount = self.x, self.y, self.r, self.kind, self.amount
	local plain, own = kind.plain, kind.draw
	if plain then
		local by = plain(self.amount)
		on:group(content, { map = { by, 0, 0, by, x - by * x, y - by * y }, cut = circle(x, y, r / by) })
	else
		local bent = display.new()
		bent:bend(content, { x = x - r, y = y - r, w = 2 * r, h = 2 * r }, function(px, py)
			local u, v = kind.at(px - x, py - y, r, amount)
			return x + u, y + v
		end, self.is_held)
		on:group(bent, { cut = circle(x, y, r) })
	end
	if own then own(on, x, y, r, amount) end
end

function Lens:draw(on, content, w, h)
	--: is(on, display.DisplayList); is(content, display.DisplayList); is(w, Number); is(h, Number)
	-- Without the hole, content that isn't opaque would be seen twice.
	on:group(content, { cut = { x = 0, y = 0, w = w, h = h, hole = circle(self.x, self.y, self.r) } })
	self:draw_through(on, content)
	self:draw_frame(on)
end

-- Whether Escape in that window closes a lens over it: yes, unless a menu is open there, which is closed first.
function M.is_closed_by(e, win)
	--: is(e, windows.Key); is(win, windows.Window)
	if e.key ~= "escape" then return false end
	for _, popup in ipairs(win:popups_shown()) do if popup.grab then return false end end
	return true
end
--: is_function(M.is_closed_by, { windows.Key, windows.Window }, { Boolean })

return M
