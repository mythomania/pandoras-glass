-- What text in a terminal looks like: the numbers of SGR (ECMA-48, 8.3.117, with what xterm and Kitty have added) as Looks.
--
--   looks.PLAIN: the Look of text that nobody has said anything of, and plain(): the Style with it
--   looks.pen() -> a Pen: what is written from now on looks like that
--   Pen: set(numbers): of SGR. style() -> its Style: the same table for the same look, as long as it's in use
--     erased() -> the Style of what is erased with it, which keeps only the color behind the text
--     copy() -> another Pen like it. describe() -> its numbers, as a program can ask for them
--   looks.numbers(text) -> the numbers of a sequence such as "38:2::1:2:3;1"
--   looks.is_same(a, b)
--   Look: text_color, back_color, underline_color: nil for what the terminal has. link: where it leads, one of http, https and mailto, or nil: what the
--     program said, not what the text looks like
--   Color: "numbered": from the terminal's 256; the first 16 are a matter of taste
--   Style: a Look, and what only the terminal itself needs. may_stay: DECSCA: selective erasing leaves it
local M = {}

--: Color = OneOf({ is = "numbered", number = Number }, { is = "exact", red = Number, green = Number, blue = Number })
--: Underline = OneOf("none", "single", "double", "curly", "dotted", "dashed")
--: Look = { is_bold = Boolean, is_faint = Boolean, is_italic = Boolean, underline = Underline, is_blinking = Boolean, is_inverse = Boolean, is_hidden = Boolean, is_struck = Boolean, is_overlined = Boolean, text_color = Optional(Color), back_color = Optional(Color), underline_color = Optional(Color), link = Optional(String) }
-- turned: what became of it by the numbers of a sequence, as they were written: the same ones come again and again
--: Style = { look = Look, may_stay = Boolean, key = String, turned = Map(String, Style) }
-- One number and those that belong to it, which stand after colons.
--: Numbers = List(List(Number))

local floor, max, min = math.floor, math.max, math.min

local UNDERLINES = { "single", "double", "curly", "dotted", "dashed" }
--: is(UNDERLINES, List(Underline))
-- How many Styles are remembered, before those that nobody uses are let go.
local MOST_KNOWN = 4096

local known = {}
--: is(known, Map(String, Style))
local count = 0

local function style_of(key, look, may_stay)
	--: is(key, String)
	--: is(look, Look)
	--: is(may_stay, Boolean)
	local one = known[key]
	if one then return one end
	if count >= MOST_KNOWN then
		known, count = {}, 0
	end
	local style = { key = key, look = look, may_stay = may_stay, turned = {} }
	--: is(style, Style)
	known[key] = style
	count = count + 1
	return style
end
--: is_function(style_of, { String, Look, Boolean }, { Style })

M.PLAIN = { is_bold = false, is_faint = false, is_italic = false, underline = "none", is_blinking = false, is_inverse = false, is_hidden = false, is_struck = false,
	is_overlined = false, text_color = nil, back_color = nil, underline_color = nil, link = nil }
--: is(M.PLAIN, Look)

local function color_key(color)
	--: is(color, Optional(Color))
	if not color then return "" end
	if color.is == "numbered" then return "n" .. color.number end
	return ("e%d.%d.%d"):format(color.red, color.green, color.blue)
end
--: is_function(color_key, { Optional(Color) }, { String })

local function key_of(look, may_stay)
	--: is(look, Look)
	--: is(may_stay, Boolean)
	return (look.is_bold and "b" or "") .. (look.is_faint and "f" or "") .. (look.is_italic and "i" or "") .. (look.is_blinking and "k" or "")
		.. (look.is_inverse and "v" or "") .. (look.is_hidden and "h" or "") .. (look.is_struck and "s" or "") .. (look.is_overlined and "o" or "")
		.. (may_stay and "p" or "") .. ";" .. look.underline .. ";" .. color_key(look.text_color) .. ";" .. color_key(look.back_color) .. ";"
		.. color_key(look.underline_color) .. ";" .. (look.link or "")
end
--: is_function(key_of, { Look, Boolean }, { String })

function M.is_same(a, b)
	--: is(a, Look)
	--: is(b, Look)
	return a == b or key_of(a, false) == key_of(b, false)
end

-- The Style of text that nothing has to be known of but its Look.
function M.style(look)
	--: is(look, Look)
	return style_of(key_of(look, false), look, false)
end

function M.plain() return style_of(key_of(M.PLAIN, false), M.PLAIN, false) end

function M.numbers(text)
	--: is(text, String)
	local all = {}
	--: is(all, Numbers)
	for part in (text .. ";"):gmatch("([^;]*);") do
		local own = {}
		--: is(own, List(Number))
		for digits in (part .. ":"):gmatch("([^:]*):") do
			-- -1: nothing was said there. No number that means something is larger.
			own[#own + 1] = min(tonumber(digits) or -1, 2147483647)
		end
		all[#all + 1] = own
	end
	return all
end
--: is_function(M.numbers, { String }, { Numbers })

local function numbered(number)
	--: is(number, Number)
	return { is = "numbered", number = number }
end
--: is_function(numbered, { Number }, { Color })

-- The color that begins at all[at], which is 38, 48 or 58, and where the next number is. Both ways of writing it: 38;2;r;g;b as programs do, and
-- 38:2:space:r:g:b as ISO 8613-6 has it, also without the space.
local function color_at(all, at)
	--: is(all, Numbers)
	--: is(at, Number)
	local own = all[at] or {}
	if #own > 1 then
		local kind = own[2]
		if kind == 5 then
			local number = own[3] or -1
			return number >= 0 and number <= 255 and numbered(number) or nil, at + 1
		end
		if kind ~= 2 then return nil, at + 1 end
		local from = #own >= 6 and 4 or 3
		local r, g, b = own[from] or 0, own[from + 1] or 0, own[from + 2] or 0
		return { is = "exact", red = max(0, min(255, r)), green = max(0, min(255, g)), blue = max(0, min(255, b)) }, at + 1
	end
	local function number(i)
		--: is(i, Number)
		local one = all[at + i]
		return one and max(0, one[1] or 0) or 0
	end
	--: is_function(number, { Number }, { Number })
	if number(1) == 5 then return number(2) <= 255 and numbered(number(2)) or nil, at + 3 end
	if number(1) ~= 2 then return nil, at + 2 end
	return { is = "exact", red = min(255, number(2)), green = min(255, number(3)), blue = min(255, number(4)) }, at + 5
end
--: is_function(color_at, { Numbers, Number }, { Optional(Color), Number })

local Pen = {}
Pen.__index = Pen

local function copied(look)
	--: is(look, Look)
	return { is_bold = look.is_bold, is_faint = look.is_faint, is_italic = look.is_italic, underline = look.underline, is_blinking = look.is_blinking,
		is_inverse = look.is_inverse, is_hidden = look.is_hidden, is_struck = look.is_struck, is_overlined = look.is_overlined, text_color = look.text_color,
		back_color = look.back_color, underline_color = look.underline_color, link = look.link }
end
--: is_function(copied, { Look }, { Look })

function M.pen()
	local self = setmetatable({ look = copied(M.PLAIN), is_shared = false, may_stay = false, made = nil, bare = nil }, Pen)
	--: is(self.look, Look)
	--: is(self.may_stay, Boolean); is(self.is_shared, Boolean)
	--: is(self.made, Optional(Style))
	--: is(self.bare, Optional(Style))
	return self
end

function Pen:copy()
	local other = M.pen()
	other.look, other.may_stay = copied(self.look), self.may_stay
	return other
end

function Pen:style()
	local made = self.made
	if made then return made end
	local style = style_of(key_of(self.look, self.may_stay), self.look, self.may_stay)
	self.made, self.is_shared = style, true
	return style
end

-- The look of a Style never changes, so the pen goes on with another one.
function Pen:own()
	if self.is_shared then self.look, self.is_shared = copied(self.look), false end
end

function Pen:erased()
	local bare = self.bare
	if bare then return bare end
	local style
	local back = self.look.back_color
	if back then
		local look = copied(M.PLAIN)
		look.back_color = back
		style = style_of(key_of(look, false), look, false)
	else
		style = M.plain()
	end
	self.bare = style
	return style
end

function Pen:changed()
	self.made, self.bare = nil, nil
end

function Pen:set_link(link)
	--: is(link, Optional(String))
	self:own()
	self.look.link = link
	self:changed()
end

-- may: whether selective erasing leaves what is written from now on (DECSCA).
function Pen:set_may_stay(may)
	--: is(may, Boolean)
	self.may_stay = may
	self:changed()
end

function Pen:reset()
	local link = self.look.link
	self.look, self.is_shared = copied(M.PLAIN), false
	self.look.link = link
end

function Pen:set(all)
	--: is(all, Numbers)
	self:own()
	local at = 1
	while at <= #all do
		local own = all[at] or {}
		local n, look, after = max(0, own[1] or 0), self.look, at + 1
		if n == 0 then self:reset()
		elseif n == 1 then look.is_bold = true
		elseif n == 2 then look.is_faint = true
		elseif n == 3 then look.is_italic = true
		elseif n == 4 then
			local kind = own[2] or 1
			look.underline = kind == 0 and "none" or UNDERLINES[kind] or "single"
		elseif n == 5 or n == 6 then look.is_blinking = true
		elseif n == 7 then look.is_inverse = true
		elseif n == 8 then look.is_hidden = true
		elseif n == 9 then look.is_struck = true
		elseif n == 21 then look.underline = "double"
		elseif n == 22 then look.is_bold, look.is_faint = false, false
		elseif n == 23 then look.is_italic = false
		elseif n == 24 then look.underline = "none"
		elseif n == 25 then look.is_blinking = false
		elseif n == 27 then look.is_inverse = false
		elseif n == 28 then look.is_hidden = false
		elseif n == 29 then look.is_struck = false
		elseif n >= 30 and n <= 37 then look.text_color = numbered(n - 30)
		elseif n == 38 then look.text_color, after = color_at(all, at)
		elseif n == 39 then look.text_color = nil
		elseif n >= 40 and n <= 47 then look.back_color = numbered(n - 40)
		elseif n == 48 then look.back_color, after = color_at(all, at)
		elseif n == 49 then look.back_color = nil
		elseif n == 53 then look.is_overlined = true
		elseif n == 55 then look.is_overlined = false
		elseif n == 58 then look.underline_color, after = color_at(all, at)
		elseif n == 59 then look.underline_color = nil
		elseif n >= 90 and n <= 97 then look.text_color = numbered(n - 82)
		elseif n >= 100 and n <= 107 then look.back_color = numbered(n - 92) end
		at = after
	end
	self:changed()
end

-- The same, for numbers that were written like this.
function Pen:set_written(text, all)
	--: is(text, String)
	--: is(all, Numbers)
	local from = self:style()
	local to = from.turned[text]
	if to then
		self.look, self.is_shared, self.made, self.bare = to.look, true, to, nil
	else
		self:set(all)
		from.turned[text] = self:style()
	end
end

-- The looks that DECCARA sets in what is there already, and DECRARA turns around: `turns` says which.
function M.altered(style, all, turns)
	--: is(style, Style)
	--: is(all, Numbers)
	--: is(turns, Boolean)
	local pen = M.pen()
	pen.look, pen.may_stay = copied(style.look), style.may_stay
	if not turns then
		for _, own in ipairs(all) do
			local n = max(0, own[1] or 0)
			-- Only these, of all that SGR has (VT420's manual).
			if n == 0 or n == 1 or n == 4 or n == 5 or n == 7 or n == 8 or n == 22 or n == 24 or n == 25 or n == 27 or n == 28 then
				if n == 0 then
					local look = pen.look
					look.is_bold, look.underline, look.is_blinking, look.is_inverse, look.is_hidden = false, "none", false, false, false
				else
					pen:set({ { n } })
				end
			end
		end
	else
		for _, own in ipairs(all) do
			local n, look = max(0, own[1] or 0), pen.look
			if n == 0 or n == 1 then look.is_bold = not look.is_bold end
			if n == 0 or n == 4 then look.underline = look.underline == "none" and "single" or "none" end
			if n == 0 or n == 5 then look.is_blinking = not look.is_blinking end
			if n == 0 or n == 7 then look.is_inverse = not look.is_inverse end
			if n == 8 then look.is_hidden = not look.is_hidden end
		end
	end
	return pen:style()
end
--: is_function(M.altered, { Style, Numbers, Boolean }, { Style })

local function described(color, from, bright, exact)
	--: is(color, Optional(Color))
	--: is(from, Number)
	--: is(bright, Number)
	--: is(exact, Number)
	if not color then return "" end
	if color.is == "exact" then return (";%d:2::%d:%d:%d"):format(exact, color.red, color.green, color.blue) end
	local n = color.number
	if n < 8 and from > 0 then return ";" .. from + n end
	if n < 16 and bright > 0 then return ";" .. bright + n - 8 end
	return (";%d:5:%d"):format(exact, floor(n))
end
--: is_function(described, { Optional(Color), Number, Number, Number }, { String })

-- The numbers that make this look of a plain one.
function M.described(look)
	--: is(look, Look)
	local out = "0"
	if look.is_bold then out = out .. ";1" end
	if look.is_faint then out = out .. ";2" end
	if look.is_italic then out = out .. ";3" end
	if look.underline == "single" then out = out .. ";4" end
	if look.underline == "double" then out = out .. ";21" end
	for kind, name in ipairs(UNDERLINES) do if kind > 2 and look.underline == name then out = out .. ";4:" .. kind end end
	if look.is_blinking then out = out .. ";5" end
	if look.is_inverse then out = out .. ";7" end
	if look.is_hidden then out = out .. ";8" end
	if look.is_struck then out = out .. ";9" end
	if look.is_overlined then out = out .. ";53" end
	return out .. described(look.text_color, 30, 90, 38) .. described(look.back_color, 40, 100, 48) .. described(look.underline_color, 0, 0, 58)
end
--: is_function(M.described, { Look }, { String })

function Pen:describe() return M.described(self.look) end

return M
