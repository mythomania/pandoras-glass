-- A lens: a round area in which content is shown changed, such as larger.
--
-- Drawing and hit testing use the same function, a Kind's `at`. All in logical pixels.
--
-- Kind:
--   id, label, words: as an action in the command palette (pdog.default_configuration's Person)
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
local display = require("draw.display_list")
local layouts = require("text.layout")
local paints = require("draw.paint")
local shapes = require("draw.shape")
local windows = require("window.window")

local M = {}

local cos, exp, floor, max, min, rad, sin = math.cos, math.exp, math.floor, math.max, math.min, math.rad, math.sin

--: Amount = { default_amount = Number, min_amount = Number, max_amount = Number, step_factor = Optional(Number) }
--: LensOptions = { fonts = layouts.LayoutFonts, amount_range = Optional(Amount) }
--: LensType = { id = String, label = String, keywords = String, clicks = String, amount_range = Amount, plain = Optional(Function({ Number }, { Number })), draw = Optional(Function({ display.DisplayList, Number, Number, Number, Number }, {})), map_to_content = Function({ Number, Number, Number, Number }, { Number, Number }) }
--: is_data_type(LensType)
--: extends(layouts.TextLayout, display.RecordableTextLayout)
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
	--: is(kind, LensType); is(x, Number); is(y, Number); is(r, Number); is(own, LensOptions)
	--: returns(Lens)
	local range = own.amount_range or kind.amount_range
	return setmetatable({ kind = kind, x = x, y = y, r = r, amount = max(range.min_amount, min(range.max_amount, range.default_amount)), range = range, fonts = own.fonts, said = nil, laid = nil, is_held = false, count = 0 }, Lens)
end

function Lens:say(scale)
	--: is(scale, Optional(Number))
	--: returns()
	local plain = self.kind.plain
	if not plain then return end
	local percent = plain(self.amount) * (scale or 1) * 100
	local text = percent < 10 and ("%.1f %%"):format(percent) or ("%.0f %%"):format(percent)
	if text == self.said then return end
	local laid = layouts.create_layout(text, { fonts = self.fonts, size = LETTERS }) --: is(laid, Optional(layouts.TextLayout))
	self.said, self.laid, self.count = text, laid, self.count + 1
end

-- Where that is: left, top and how wide it is; nil: it says nothing.
local function said_at(self)
	--: is(self, Lens)
	--: returns(Optional(Number), Number, Number)
	local laid = self.laid --: is(laid, Optional(layouts.TextLayout))
	if not laid then return nil, 0, 0 end
	local by, wide = self.r + RIM / 2, laid.width + 2 * PAD
	return self.x + cos(rad(SAID_AT)) * by - wide / 2, self.y + sin(rad(SAID_AT)) * by - HIGH / 2, wide
end

function Lens:move(x, y)
	--: is(x, Number); is(y, Number)
	--: returns()
	if x == self.x and y == self.y then return end
	self.x, self.y, self.count = x, y, self.count + 1
end

function Lens:hold(whether)
	--: is(whether, Boolean)
	--: returns()
	if whether == self.is_held then return end
	self.is_held = whether
	if not self.kind.plain then self.count = self.count + 1 end
end

-- steps: of the wheel, more than 0 for larger
function Lens:strengthen(steps)
	--: is(steps, Number)
	--: returns()
	local range = self.range
	local now = max(range.min_amount, min(range.max_amount, self.amount * (range.step_factor or STEP) ^ steps))
	if now ~= self.amount then self.amount, self.count = now, self.count + 1 end
end

-- The center of a button.
local function button_at(self, angle)
	--: is(self, Lens); is(angle, Number)
	--: returns(Number, Number)
	local by = self.r + RIM / 2
	return self.x + cos(rad(angle)) * by, self.y + sin(rad(angle)) * by
end

function Lens:part_at(x, y)
	--: is(x, Number); is(y, Number)
	--: returns(Optional(String))
	for _, one in ipairs(BUTTONS) do
		local bx, by = button_at(self, one.angle)
		if (x - bx) ^ 2 + (y - by) ^ 2 <= BUTTON ^ 2 then return one.name end
	end
	local left, top, wide = said_at(self)
	if left and x >= left and x < left + wide and y >= top and y < top + HIGH then return "rim" end
	local far = (x - self.x) ^ 2 + (y - self.y) ^ 2
	return far < self.r ^ 2 and "inside" or far <= (self.r + RIM) ^ 2 and "rim" or nil
end

function Lens:content_at(x, y)
	--: is(x, Number); is(y, Number)
	--: returns(Number, Number)
	local u, v = self.kind.map_to_content(x - self.x, y - self.y, self.r, self.amount)
	return self.x + u, self.y + v
end

function Lens:box()
	--: returns(Number, Number, Number, Number)
	local far = self.r + max(RIM, RIM / 2 + BUTTON) + SHADOW * 2
	return self.x - far, self.y - far, self.x + far, self.y + far
end

function Lens:box_of(x0, y0, x1, y1)
	--: is(x0, Number); is(y0, Number); is(x1, Number); is(y1, Number)
	--: returns(Optional(Number), Number, Number, Number)
	local left, top, right, bottom, plain = self.x - self.r, self.y - self.r, self.x + self.r, self.y + self.r, self.kind.plain
	-- For a distorting one, only the way from the lens to the content is known.
	if not plain then return left, top, right, bottom end
	local by = plain(self.amount)
	x0, y0 = max(left, self.x + (x0 - self.x) * by), max(top, self.y + (y0 - self.y) * by)
	x1, y1 = min(right, self.x + (x1 - self.x) * by), min(bottom, self.y + (y1 - self.y) * by)
	if x0 >= x1 or y0 >= y1 then return nil, 0, 0, 0 end
	return x0, y0, x1, y1
end

local function circle(x, y, r)
	--: is(x, Number); is(y, Number); is(r, Number)
	--: returns(shapes.Shape)
	return { x = x - r, y = y - r, width = 2 * r, height = 2 * r, corner_radius = r, corners = nil, blur = nil, path = nil, border = nil, hole = nil }
end

-- What of list lies in it, unchanged.
function Lens:cut_to(on, list)
	--: is(on, display.DisplayList); is(list, display.DisplayList)
	--: returns()
	on:group(list, { clip_shape = circle(self.x, self.y, self.r) })
end

-- Two surfaces are never sure to change in the same frame. Near the inner edge of the ring, the hole can be behind by almost the whole width of that before it shows outside.
function Lens:covers() return self.r + 2 end

-- The shadow of a disk, as if it was blurred by SHADOW. Drawing a blurred shape takes several ms for each frame on the processor; a gradient less than 1.
local function shadow_of(x, y, r)
	--: is(x, Number); is(y, Number); is(r, Number)
	--: returns(paints.Paint)
	local far, stops = r + SHADOW * 2, {} --: is(stops, paints.ColorStops)
	for i = -4, 8 do
		local at = i * SHADOW / 4
		-- Close to the integral of a Gaussian with a deviation of half of that.
		stops[#stops + 1] = { (r + at) / far, floor(DARK / 2 ^ 24 / (1 + exp(3.4 * at / SHADOW)) + 0.5) * 2 ^ 24 }
	end
	return { discriminator = "radial", x = x, y = y, radius_x = far, radius_y = far, color_stops = stops }
end

-- The ring and what is on it.
function Lens:draw_frame(on)
	--: is(on, display.DisplayList)
	--: returns()
	local x, y, r = self.x, self.y, self.r
	local out = r + RIM
	local shadow = circle(x, y + 2, out + SHADOW * 2)
	shadow.hole = circle(x, y, out - 1)
	on:shape(shadow, shadow_of(x, y + 2, out))
	on:shape({ x = x - out, y = y - out, width = 2 * out, height = 2 * out, corner_radius = out, border = RIM }, RING)
	on:shape({ x = x - out, y = y - out, width = 2 * out, height = 2 * out, corner_radius = out, border = 1 }, EDGE)
	on:shape({ x = x - r - 1, y = y - r - 1, width = 2 * r + 2, height = 2 * r + 2, corner_radius = r + 1, border = 1 }, EDGE)
	for _, one in ipairs(BUTTONS) do
		local bx, by = button_at(self, one.angle)
		on:shape(circle(bx, by, BUTTON), RING)
		on:shape({ x = bx - BUTTON, y = by - BUTTON, width = 2 * BUTTON, height = 2 * BUTTON, corner_radius = BUTTON, border = 1 }, EDGE)
		if one.name == "close" then
			on:stroke({ bx - 3.5, by - 3.5, bx + 3.5, by + 3.5 }, 1.5, SIGN)
			on:stroke({ bx + 3.5, by - 3.5, bx - 3.5, by + 3.5 }, 1.5, SIGN)
		else
			on:stroke({ bx - 4.5, by, bx + 4.5, by }, 1.5, SIGN)
			if one.name == "larger" then on:stroke({ bx, by - 4.5, bx, by + 4.5 }, 1.5, SIGN) end
		end
	end
	local left, top, wide = said_at(self)
	local laid = self.laid --: is(laid, Optional(layouts.TextLayout))
	if left and laid then
		on:shape({ x = left, y = top, width = wide, height = HIGH, corner_radius = HIGH / 2 }, RING)
		on:shape({ x = left, y = top, width = wide, height = HIGH, corner_radius = HIGH / 2, border = 1 }, EDGE)
		on:text(laid, left + PAD, top + (HIGH - laid.height) / 2, SIGN)
	end
end

function Lens:draw_through(on, content)
	--: is(on, display.DisplayList); is(content, display.DisplayList)
	--: returns()
	local x, y, r, kind, amount = self.x, self.y, self.r, self.kind, self.amount
	local plain, own = kind.plain, kind.draw
	if plain then
		local by = plain(self.amount)
		on:group(content, { transform = { a = by, b = 0, c = 0, d = by, e = x - by * x, f = y - by * y }, clip_shape = circle(x, y, r / by) })
	else
		local bent = display.new()
		bent:distorted_group(content, { x = x - r, y = y - r, width = 2 * r, height = 2 * r }, function(px, py)
			local u, v = kind.map_to_content(px - x, py - y, r, amount)
			return x + u, y + v
		end, self.is_held)
		on:group(bent, { clip_shape = circle(x, y, r) })
	end
	if own then own(on, x, y, r, amount) end
end

function Lens:draw(on, content, w, h)
	--: is(on, display.DisplayList); is(content, display.DisplayList); is(w, Number); is(h, Number)
	--: returns()
	-- Without the hole, content that isn't opaque would be seen twice.
	on:group(content, { clip_shape = { x = 0, y = 0, width = w, height = h, hole = circle(self.x, self.y, self.r) } })
	self:draw_through(on, content)
	self:draw_frame(on)
end

-- Whether Escape in that window closes a lens over it: yes, unless a menu is open there, which is closed first.
function M.is_closed_by(e, win)
	--: is(e, windows.KeyPressEvent); is(win, windows.Window)
	--: returns(Boolean)
	if e.key_name ~= "escape" then return false end
	for _, popup in ipairs(win:list_visible_popups()) do if popup.has_grab then return false end end
	return true
end

return M
