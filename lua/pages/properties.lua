-- The properties of CSS that we do: how their values are read, and what they make of an element's Style. This is the subset. What isn't here is outside.
--
--   properties.read(name, words, is_old) -> List(Said): what a declaration says of each single property. is_old: a page in quirks mode, or an old attribute, where a length needs no unit.
--     An empty list: no browser would take it. Said.set is nil if it's a value that we don't do
--   properties.initial(making) -> the Style of what has no parent. properties.inherited(parent) -> a new Style with what is passed on
--   properties.is_inherited(name), properties.copy(name, to, from)
--   properties.physical(name, is_rtl) -> the property that one such as "margin-inline-start" stands for
--   properties.FIRST: those that others need to know first, in this order
local css = require("pages.css")
local known = require("pages.browser_css_names")
local known_values = require("pages.browser_css_values")
local values = require("pages.css_values")

local M = {}

--: local Word = css.Word
--: local Length = values.Length
--: Display = OneOf("none", "contents", "block", "inline", "inline-block", "list-item", "flow-root", "table", "inline-table", "table-row-group", "table-header-group", "table-footer-group", "table-row", "table-cell", "table-column", "table-column-group", "table-caption")
--: Edge = { width = Number, style = String, color = Optional(Number) }
-- across, down: of an ellipse.
--: Corner = { across = Length, down = Length }
--: Shadow = { x = Number, y = Number, blur = Number, spread = Number, color = Optional(Number), is_inside = Boolean }
-- What an element looks like. Lengths in CSS pixels, colors 0xAARRGGBB. What is nil: the color of an edge or a shadow: that of the text. width, height, margins: auto. most_w, most_h: none. line_px, line_factor: both nil: what the font says.
-- raised: how far above the line's baseline, for vertical_align "length". underlines: those of all around it that go through its text.
-- size_word: which word its size comes from, "" if none does. has_own_size: it doesn't go by any size around it. opacity: of all of it. quotes: those that open and close, for each depth; nil: what the language has. canvas: "light" or "dark", what color-scheme came to. pieces: of `content`, for what comes before and after; nil: normal.
--: Decoration = { line = OneOf("underline", "overline", "line-through"), style = String, color = Number, thickness = Optional(Number), size = Number, offset = Optional(Number) }
--: Piece = { discriminator = OneOf("text", "open", "close"), text = String }
--: Style = { display = Display, is_rtl = Boolean, margin_top = Optional(Length), margin_right = Optional(Length), margin_bottom = Optional(Length), margin_left = Optional(Length), padding_top = Length, padding_right = Length, padding_bottom = Length, padding_left = Length, border_top = Edge, border_right = Edge, border_bottom = Edge, border_left = Edge, corner_top_left = Corner, corner_top_right = Corner, corner_bottom_right = Corner, corner_bottom_left = Corner, width = Optional(Length), height = Optional(Length), least_w = Length, most_w = Optional(Length), least_h = Length, most_h = Optional(Length), has_border_box = Boolean, color = Number, background = Number, font_size = Number, families = List(String), weight = Number, is_italic = Boolean, line_factor = Optional(Number), line_px = Optional(Number), letter_px = Number, word_px = Number, align = String, indent = Length, transform = String, decorations = List(Decoration), own_lines = List(String), line_style = String, line_color = Optional(Number), line_thickness = Optional(values.Sum), line_offset = Optional(Number), white_space = String, wrap_anywhere = String, word_break = String, tab = Number, tab_px = Optional(Number), vertical_align = String, raised = Length, bullet = String, bullet_text = String, is_bullet_inside = Boolean, is_collapsed = Boolean, spacing_x = Number, spacing_y = Number, is_caption_below = Boolean, hides_empty = Boolean, is_fixed_table = Boolean, is_visible = Boolean, overflow_x = String, overflow_y = String, opacity = Number, shadows = List(Shadow), text_shadows = List(Shadow), pieces = Optional(List(Piece)), quotes = Optional(List(String)), isolates = String, size_word = String, has_own_size = Boolean, canvas = OneOf("light", "dark"), hyphens = String, is_centered_inside = Boolean, float = String, clear = String, is_positioned = Boolean, is_moved = Boolean, has_usual_top = Boolean, has_usual_bottom = Boolean }

-- What a value needs to know of where it is. style: of this element, as far as it is known by now. parent: of the one around it. is_dark: what the person wants.
--: Making = { style = Style, parent = Style, root_px = Number, w = Number, h = Number, is_dark = Boolean, zero = Number, text_px = Number, body_color = Number, density = Number, is_old = Boolean }
--: Effect = Function({ Making }, {})
--: Said = { name = String, set = Optional(Effect) }
--: Read = Function({ List(Word), Boolean }, { Optional(Effect) })
--: Copy = Function({ Style, Style }, {})
--: Property = { is_inherited = Boolean, read = Read, copy = Copy }

local PROPERTIES = {}
--: is(PROPERTIES, Map(String, Property))
local INHERITED, PASSED = true, false

local function define(name, is_inherited, copy, read)
	--: is(name, String); is(is_inherited, Boolean); is(copy, Copy); is(read, Read)
	--: returns()
	PROPERTIES[name] = { is_inherited = is_inherited, read = read, copy = copy }
end

local function set_of(text)
	--: is(text, String)
	--: returns(Set(String))
	local all = {}
	--: is(all, Set(String))
	for one in text:gmatch("%S+") do all[one] = true end
	return all
end

local function scale_of(on, font)
	--: is(on, Making); is(font, Number)
	--: returns(values.Scale)
	return { font = font, root = on.root_px, w = on.w, h = on.h, zero = on.zero }
end
local function at(sum, on)
	--: is(sum, values.Sum); is(on, Making)
	--: returns(Length)
	return values.resolve_length(sum, scale_of(on, on.style.font_size))
end
local function px(sum, on)
	--: is(sum, values.Sum); is(on, Making)
	--: returns(Number)
	return at(sum, on).px
end
local function not_below(length)
	--: is(length, Length)
	--: returns(Length)
	if length.percent == 0 and length.px < 0 then return { px = 0, percent = 0 } end
	return length
end

local ZERO = { px = 0, percent = 0 }
--: is(ZERO, Length)
M.ZERO = ZERO

-- What Chromium has, light and dark.
local SYSTEM = { canvas = { 0xFFFFFFFF, 0xFF121212 }, canvastext = { 0xFF000000, 0xFFFFFFFF }, linktext = { 0xFF0000EE, 0xFF9E9EFF } }
--: is(SYSTEM, Map(String, { Number, Number }))
local function system_color(name, canvas)
	--: is(name, String); is(canvas, OneOf("light", "dark"))
	--: returns(Optional(Number))
	local both = SYSTEM[name]
	return both and (canvas == "dark" and both[2] or both[1]) or nil
end
-- nil: that of the text.
local function argb_of(color, on)
	--: is(color, values.Color); is(on, Making)
	--: returns(Optional(Number))
	if color.system == "body" then return on.body_color end
	if color.system then return system_color(color.system, on.style.canvas) end
	return color.argb
end

-- Only one of these words.
local function choice(name, is_inherited, words, copy, set)
	--: is(words, String)
	--: is(name, String); is(is_inherited, Boolean); is(copy, Copy); is(set, Function({ Style, String }, {}))
	--: returns()
	local all = set_of(words)
	define(name, is_inherited, copy, function(said)
		local word = values.word(said)
		if not word or not all[word] then return nil end
		return function(on) set(on.style, word) end
	end)
end

-- Boxes -------------------------------------------------------------------------------------------------------------------

local DISPLAYS = { none = "none", contents = "contents", block = "block", inline = "inline", ["inline-block"] = "inline-block", ["list-item"] = "list-item", ["flow-root"] = "flow-root", table = "table", ["inline-table"] = "inline-table",
	["table-row-group"] = "table-row-group", ["table-header-group"] = "table-header-group", ["table-footer-group"] = "table-footer-group", ["table-row"] = "table-row", ["table-cell"] = "table-cell", ["table-column"] = "table-column",
	["table-column-group"] = "table-column-group", ["table-caption"] = "table-caption" }
--: is(DISPLAYS, Map(String, Display))
define("display", PASSED, function(to, from) to.display = from.display end, function(words)
	local display = DISPLAYS[values.word(words) or ""]
	if not display then return nil end
	return function(on) on.style.display = display end
end)

local function margin(name, copy, set)
	--: is(name, String); is(copy, Copy); is(set, Function({ Style, Optional(Length) }, {}))
	--: returns()
	define(name, PASSED, copy, function(words, is_old)
		if values.word(words) == "auto" then return function(on) set(on.style, nil) end end
		local sum = values.length(words, { percent = true, negative = true, old = is_old })
		return sum and function(on) set(on.style, at(sum, on)) end or nil
	end)
end
-- Above and below, it matters whether it is only the usual one of the element.
local function is_usual(words)
	--: is(words, List(css.Word))
	--: returns(Boolean)
	local first = words[1]
	return first ~= nil and first.token_type == "dimension" and first.unit == "__qem"
end
local function high_margin(name, copy, set)
	--: is(name, String); is(copy, Copy); is(set, Function({ Style, Optional(Length), Boolean }, {}))
	--: returns()
	define(name, PASSED, copy, function(words, is_old)
		if values.word(words) == "auto" then return function(on) set(on.style, nil, false) end end
		local sum = values.length(words, { percent = true, negative = true, old = is_old })
		local usual = is_usual(words)
		return sum and function(on) set(on.style, at(sum, on), usual) end or nil
	end)
end
high_margin("margin-top", function(to, from) to.margin_top, to.has_usual_top = from.margin_top, from.has_usual_top end, function(style, v, is_usual_one) style.margin_top, style.has_usual_top = v, is_usual_one end)
margin("margin-right", function(to, from) to.margin_right = from.margin_right end, function(style, v) style.margin_right = v end)
high_margin("margin-bottom", function(to, from) to.margin_bottom, to.has_usual_bottom = from.margin_bottom, from.has_usual_bottom end, function(style, v, is_usual_one) style.margin_bottom, style.has_usual_bottom = v, is_usual_one end)
margin("margin-left", function(to, from) to.margin_left = from.margin_left end, function(style, v) style.margin_left = v end)

local function padding(name, copy, set)
	--: is(name, String); is(copy, Copy); is(set, Function({ Style, Length }, {}))
	--: returns()
	define(name, PASSED, copy, function(words, is_old)
		local sum = values.length(words, { percent = true, old = is_old })
		return sum and function(on) set(on.style, not_below(at(sum, on))) end or nil
	end)
end
padding("padding-top", function(to, from) to.padding_top = from.padding_top end, function(style, v) style.padding_top = v end)
padding("padding-right", function(to, from) to.padding_right = from.padding_right end, function(style, v) style.padding_right = v end)
padding("padding-bottom", function(to, from) to.padding_bottom = from.padding_bottom end, function(style, v) style.padding_bottom = v end)
padding("padding-left", function(to, from) to.padding_left = from.padding_left end, function(style, v) style.padding_left = v end)

-- auto: what this word means: nil.
local function size(name, auto, copy, set)
	--: is(name, String); is(auto, String); is(copy, Copy); is(set, Function({ Style, Optional(Length) }, {}))
	--: returns()
	define(name, PASSED, copy, function(words, is_old)
		if values.word(words) == auto then return function(on) set(on.style, nil) end end
		local sum = values.length(words, { percent = true, old = is_old })
		return sum and function(on) set(on.style, not_below(at(sum, on))) end or nil
	end)
end
size("width", "auto", function(to, from) to.width = from.width end, function(style, v) style.width = v end)
size("height", "auto", function(to, from) to.height = from.height end, function(style, v) style.height = v end)
size("min-width", "auto", function(to, from) to.least_w = from.least_w end, function(style, v) style.least_w = v or ZERO end)
size("min-height", "auto", function(to, from) to.least_h = from.least_h end, function(style, v) style.least_h = v or ZERO end)
size("max-width", "none", function(to, from) to.most_w = from.most_w end, function(style, v) style.most_w = v end)
size("max-height", "none", function(to, from) to.most_h = from.most_h end, function(style, v) style.most_h = v end)

choice("box-sizing", PASSED, "content-box border-box", function(to, from) to.has_border_box = from.has_border_box end, function(style, word) style.has_border_box = word == "border-box" end)

-- Lines are as wide as whole pixels of the device, and never vanish.
local function whole(width, on)
	--: is(width, Number); is(on, Making)
	--: returns(Number)
	if width <= 0 then return 0 end
	return math.max(1, math.floor(width * on.density + 0.001)) / on.density
end

-- An Edge isn't changed once somebody has it; each word makes a new one.
local WIDTHS = { thin = 1, medium = 3, thick = 5 }
--: is(WIDTHS, Map(String, Number))
local function edge(side, get, set)
	--: is(side, String); is(get, Function({ Style }, { Edge })); is(set, Function({ Style, Edge }, {}))
	--: returns()
	local function change(style, width, line)
		--: is(style, Style); is(width, Optional(Number)); is(line, Optional(String))
		--: returns()
		local before = get(style)
		set(style, { width = width or before.width, style = line or before.style, color = before.color })
	end
	define("border-" .. side .. "-width", PASSED, function(to, from) change(to, get(from).width) end, function(words, is_old)
		local word = values.word(words)
		local fixed = word and WIDTHS[word]
		if fixed then return function(on) change(on.style, fixed) end end
		local sum = values.length(words, { old = is_old })
		return sum and function(on) change(on.style, whole(px(sum, on), on)) end or nil
	end)
	local styles = set_of("none hidden solid double dashed dotted groove ridge inset outset")
	define("border-" .. side .. "-style", PASSED, function(to, from) change(to, nil, get(from).style) end, function(words)
		local word = values.word(words)
		if not word or not styles[word] then return nil end
		return function(on) change(on.style, nil, word) end
	end)
	define("border-" .. side .. "-color", PASSED, function(to, from) set(to, { width = get(to).width, style = get(to).style, color = get(from).color }) end, function(words)
		local color = values.color(words)
		return color and function(on)
			local before = get(on.style)
			set(on.style, { width = before.width, style = before.style, color = argb_of(color, on) })
		end or nil
	end)
end
edge("top", function(style) return style.border_top end, function(style, v) style.border_top = v end)
edge("right", function(style) return style.border_right end, function(style, v) style.border_right = v end)
edge("bottom", function(style) return style.border_bottom end, function(style, v) style.border_bottom = v end)
edge("left", function(style) return style.border_left end, function(style, v) style.border_left = v end)

local function corner(name, copy, set)
	--: is(name, String); is(copy, Copy); is(set, Function({ Style, Corner }, {}))
	--: returns()
	define(name, PASSED, copy, function(words, is_old)
		local parts = values.split_by_spaces(words)
		local first, second = parts[1], parts[2]
		if not first or #parts > 2 then return nil end
		local across = values.length(first, { percent = true, old = is_old })
		local down = second and values.length(second, { percent = true, old = is_old }) or not second and across or nil
		if not across or not down then return nil end
		return function(on) set(on.style, { across = at(across, on), down = at(down, on) }) end
	end)
end
corner("border-top-left-radius", function(to, from) to.corner_top_left = from.corner_top_left end, function(style, v) style.corner_top_left = v end)
corner("border-top-right-radius", function(to, from) to.corner_top_right = from.corner_top_right end, function(style, v) style.corner_top_right = v end)
corner("border-bottom-right-radius", function(to, from) to.corner_bottom_right = from.corner_bottom_right end, function(style, v) style.corner_bottom_right = v end)
corner("border-bottom-left-radius", function(to, from) to.corner_bottom_left = from.corner_bottom_left end, function(style, v) style.corner_bottom_left = v end)

define("background-color", PASSED, function(to, from) to.background = from.background end, function(words)
	local color = values.color(words)
	return color and function(on) on.style.background = argb_of(color, on) or on.style.color end or nil
end)
define("background-image", PASSED, function() end, function(words)
	for _, one in ipairs(css.split(words, ",")) do if values.word(one) ~= "none" then return nil end end
	return function() end
end)

local function shadows(words, is_box)
	--: is(words, List(Word)); is(is_box, Boolean)
	--: returns(Optional(List(Cast)))
	if values.word(words) == "none" then return {} end
	local all = {}
	--: Cast = { sums = List(values.Sum), color = values.Color, is_inside = Boolean }
	--: is(all, List(Cast))
	for _, one in ipairs(css.split(words, ",")) do
		local sums, color, is_inside = {}, nil, false
		--: is(sums, List(values.Sum)); is(color, Optional(values.Color))
		local last_at = 0
		for i, part in ipairs(values.split_by_spaces(one)) do
			local sum = values.length(part, { negative = true })
			if sum and #sums > 0 and last_at ~= i - 1 then return nil end
			if sum then last_at = i end
			local own = not sum and values.color(part) or nil
			if sum then sums[#sums + 1] = sum
			elseif own and not color then color = own
			elseif is_box and not is_inside and values.word(part) == "inset" then is_inside = true
			else return nil end
		end
		local blur = sums[3]
		-- Text that is blurred isn't drawn here.
		if #sums < 2 or #sums > (is_box and 4 or 3) or blur and ((blur.px or 0) < 0 or not is_box and next(blur) ~= nil and (blur.px or 1) ~= 0) then return nil end
		all[#all + 1] = { sums = sums, color = color or { argb = nil }, is_inside = is_inside }
	end
	return all
end
local function cast(all, on)
	--: is(all, List(Cast)); is(on, Making)
	--: returns(List(Shadow))
	local out = {}
	--: is(out, List(Shadow))
	for i, one in ipairs(all) do
		local function length(n)
			local sum = one.sums[n]
			return sum and px(sum, on) or 0
		end
		out[i] = { x = length(1), y = length(2), blur = length(3), spread = length(4), color = argb_of(one.color, on), is_inside = one.is_inside }
	end
	return out
end
define("box-shadow", PASSED, function(to, from) to.shadows = from.shadows end, function(words)
	local all = shadows(words, true)
	return all and function(on) on.style.shadows = cast(all, on) end or nil
end)
define("text-shadow", INHERITED, function(to, from) to.text_shadows = from.text_shadows end, function(words)
	local all = shadows(words, false)
	return all and function(on) on.style.text_shadows = cast(all, on) end or nil
end)

define("opacity", PASSED, function(to, from) to.opacity = from.opacity end, function(words)
	local word = words[1]
	if not word or #words > 1 or word.token_type ~= "number" and word.token_type ~= "percent" then return nil end
	local value = math.max(0, math.min(word.token_type == "percent" and word.number / 100 or word.number, 1))
	return function(on) on.style.opacity = value end
end)
choice("visibility", INHERITED, "visible hidden", function(to, from) to.is_visible = from.is_visible end, function(style, word) style.is_visible = word == "visible" end)
choice("overflow-x", PASSED, "visible hidden clip auto", function(to, from) to.overflow_x = from.overflow_x end, function(style, word) style.overflow_x = word end)
choice("overflow-y", PASSED, "visible hidden clip auto", function(to, from) to.overflow_y = from.overflow_y end, function(style, word) style.overflow_y = word end)
choice("clear", PASSED, "none left right both inline-start inline-end", function(to, from) to.clear = from.clear end, function(style, word) style.clear = word end)
-- Where a box is moved to counts only if it's positioned (pages.styles looks at both).
choice("position", PASSED, "static relative", function(to, from) to.is_positioned = from.is_positioned end, function(style, word) style.is_positioned = word == "relative" end)
for _, name in ipairs({ "top", "right", "bottom", "left" }) do
	define(name, PASSED, function(to, from) to.is_moved = from.is_moved end, function(words, is_old)
		if values.word(words) == "auto" then return function() end end
		local sum = values.length(words, { percent = true, negative = true, old = is_old })
		return sum and function(on)
			local length = at(sum, on)
			if length.px ~= 0 or length.percent ~= 0 then on.style.is_moved = true end
		end or nil
	end)
end
choice("float", PASSED, "none", function(to, from) to.float = from.float end, function(style, word) style.float = word end)

-- Text --------------------------------------------------------------------------------------------------------------------

-- Of the size that the person wants, and of that around it.
local SIZES = { ["xx-small"] = 9 / 16, ["x-small"] = 10 / 16, small = 13 / 16, medium = 1, large = 18 / 16, ["x-large"] = 24 / 16, ["xx-large"] = 2, ["xxx-large"] = 3 }
--: is(SIZES, Map(String, Number))
-- The same for "monospace" alone: browsers round them to what was easy to read on old screens.
local FIXED_SIZES = { ["xx-small"] = 9 / 16, ["x-small"] = 10 / 16, small = 12 / 16, medium = 13 / 16, large = 1, ["x-large"] = 20 / 16, ["xx-large"] = 26 / 16, ["xxx-large"] = 39 / 16 }
--: is(FIXED_SIZES, Map(String, Number))
-- For pages in quirks mode.
local OLD_FIXED_SIZES = { ["x-small"] = 9 / 16, small = 10 / 16, ["xxx-large"] = 40 / 16 }
--: is(OLD_FIXED_SIZES, Map(String, Number))
-- What Chromium takes for any smaller size but 0 that is a part of the size around it.
local LEAST_TEXT = 6
-- How large the text is in the end; whatever is measured in heights of the text goes by the size as it was said.
function M.shown_size(style)
	--: is(style, Style)
	--: returns(Number)
	if style.has_own_size or style.font_size == 0 then return style.font_size end
	return math.max(LEAST_TEXT, style.font_size)
end
-- What "monospace" alone makes of the usual size: browsers have 13 for 16.
local FIXED = 13 / 16
M.FIXED = FIXED
local function is_fixed(families)
	--: is(families, List(String))
	--: returns(Boolean)
	return #families == 1 and families[1] == "monospace"
end
M.is_fixed = is_fixed
define("font-size", INHERITED, function(to, from) to.font_size, to.size_word, to.has_own_size = from.font_size, from.size_word, from.has_own_size end, function(words, is_old)
	local word = values.word(words)
	local fixed = word and SIZES[word]
	local other = word and FIXED_SIZES[word]
	if word and fixed and other then return function(on)
		on.style.font_size, on.style.size_word, on.style.has_own_size = on.text_px * (is_fixed(on.style.families) and (on.is_old and OLD_FIXED_SIZES[word] or other) or fixed), word, false
	end end
	if word == "smaller" then return function(on) on.style.font_size, on.style.size_word = on.parent.font_size / 1.2, "" end end
	if word == "larger" then return function(on) on.style.font_size, on.style.size_word = on.parent.font_size * 1.2, "" end end
	local sum = values.length(words, { percent = true, old = is_old })
	return sum and function(on)
		local around = on.parent.font_size
		local length = values.resolve_length(sum, scale_of(on, around))
		local size = length.px + length.percent * around / 100
		local is_relative = sum.em ~= nil or sum.ch ~= nil or sum["%"] ~= nil
		on.style.font_size, on.style.size_word = math.max(0, size), ""
		if not is_relative then on.style.has_own_size = true end
	end or nil
end)

-- Those that mean another font for each system, or one that nobody has.
local GENERIC = set_of("serif sans-serif monospace cursive fantasy system-ui")
define("font-family", INHERITED, function(to, from) to.families = from.families end, function(words)
	local all = {}
	--: is(all, List(String))
	for _, one in ipairs(css.split(words, ",")) do
		local first = one[1]
		if not first then return nil end
		if first.token_type == "string" then
			if #one > 1 then return nil end
			all[#all + 1] = first.text
		else
			local names = {}
			--: is(names, List(String))
			for _, word in ipairs(one) do
				if word.token_type == "ident" then names[#names + 1] = word.text elseif word.token_type ~= "space" then return nil end
			end
			local name = table.concat(names, " ")
			all[#all + 1] = GENERIC[name:lower()] and name:lower() or name
		end
	end
	return function(on) on.style.families = all end
end)
-- As browsers have it, a size that isn't said in pixels goes along with the family if it becomes "monospace" alone, or no longer is. For once both are known.
function M.settle_size(on)
	--: is(on, Making)
	--: returns()
	local style, parent = on.style, on.parent
	local is = is_fixed(style.families)
	if is == is_fixed(parent.families) or style.has_own_size then return end
	local size = is and on.is_old and OLD_FIXED_SIZES[style.size_word] or (is and FIXED_SIZES or SIZES)[style.size_word]
	style.font_size = size and on.text_px * size or style.font_size * (is and FIXED or 1 / FIXED)
end
define("font-weight", INHERITED, function(to, from) to.weight = from.weight end, function(words)
	local word, first = values.word(words), words[1]
	if word == "normal" then return function(on) on.style.weight = 400 end end
	if word == "bold" then return function(on) on.style.weight = 700 end end
	-- CSS Fonts 4, 2.2.1.
	if word == "bolder" then return function(on)
		local around = on.parent.weight
		on.style.weight = around < 350 and 400 or around < 550 and 700 or math.max(around, 900)
	end end
	if word == "lighter" then return function(on)
		local around = on.parent.weight
		on.style.weight = around < 100 and around or around < 550 and 100 or around < 750 and 400 or 700
	end end
	if not first or #words > 1 or first.token_type ~= "number" or first.number < 1 or first.number > 1000 then return nil end
	return function(on) on.style.weight = first.number end
end)
choice("font-style", INHERITED, "normal italic oblique", function(to, from) to.is_italic = from.is_italic end, function(style, word) style.is_italic = word ~= "normal" end)
define("line-height", INHERITED, function(to, from) to.line_factor, to.line_px = from.line_factor, from.line_px end, function(words)
	if values.word(words) == "normal" then return function(on) on.style.line_factor, on.style.line_px = nil, nil end end
	local sum = values.length(words, { percent = true, number = true })
	if not sum then return nil end
	local factor = sum[""]
	if factor then
		if factor < 0 then return nil end
		return function(on) on.style.line_factor, on.style.line_px = factor, nil end
	end
	return function(on)
		local length = at(sum, on)
		on.style.line_factor, on.style.line_px = nil, math.max(0, length.px + length.percent * on.style.font_size / 100)
	end
end)
local function spacing(name, copy, set)
	--: is(name, String); is(copy, Copy); is(set, Function({ Style, Number }, {}))
	--: returns()
	define(name, INHERITED, copy, function(words, is_old)
		if values.word(words) == "normal" then return function(on) set(on.style, 0) end end
		local sum = values.length(words, { negative = true, old = is_old })
		return sum and function(on) set(on.style, px(sum, on)) end or nil
	end)
end
spacing("letter-spacing", function(to, from) to.letter_px = from.letter_px end, function(style, v) style.letter_px = v end)
spacing("word-spacing", function(to, from) to.word_px = from.word_px end, function(style, v) style.word_px = v end)

define("color", INHERITED, function(to, from) to.color = from.color end, function(words)
	local color = values.color(words)
	return color and function(on) on.style.color = argb_of(color, on) or on.parent.color end or nil
end)
-- -webkit-center and the like also move the boxes inside, as <center> does.
define("text-align", INHERITED, function(to, from) to.align, to.is_centered_inside = from.align, from.is_centered_inside end, function(words)
	local word = values.word(words) or ""
	local plain, inner = word:match("^%-webkit%-(%a+)$"), word:find("^%-webkit%-") ~= nil
	if type(plain) == "string" then word = plain end
	-- For <th>: in the middle, unless somebody around it has said something else.
	if word == "-internal-center" then return function(on)
		if on.parent.align == "start" then on.style.align = "center" else on.style.align = on.parent.align end
	end end
	if inner and not (word == "left" or word == "right" or word == "center") or not (word == "left" or word == "right" or word == "center" or word == "justify" or word == "start" or word == "end") then return nil end
	return function(on) on.style.align, on.style.is_centered_inside = word, inner end
end)
define("text-indent", INHERITED, function(to, from) to.indent = from.indent end, function(words, is_old)
	local sum = values.length(words, { percent = true, negative = true, old = is_old })
	return sum and function(on) on.style.indent = at(sum, on) end or nil
end)
choice("text-transform", INHERITED, "none uppercase lowercase capitalize", function(to, from) to.transform = from.transform end, function(style, word) style.transform = word end)

local LINES = set_of("underline overline line-through")
define("text-decoration-line", PASSED, function(to, from) to.own_lines = from.own_lines end, function(words)
	local lines = {}
	--: is(lines, List(String))
	if values.word(words) ~= "none" then
		local seen = {}
		--: is(seen, Set(String))
		for _, part in ipairs(values.split_by_spaces(words)) do
			local word = values.word(part)
			if not word or not LINES[word] or seen[word] then return nil end
			lines[#lines + 1], seen[word] = word, true
		end
		if #lines == 0 then return nil end
	end
	return function(on) on.style.own_lines = lines end
end)
choice("text-decoration-style", PASSED, "solid double dotted dashed", function(to, from) to.line_style = from.line_style end, function(style, word) style.line_style = word end)
define("text-decoration-color", PASSED, function(to, from) to.line_color = from.line_color end, function(words)
	local color = values.color(words)
	return color and function(on) on.style.line_color = argb_of(color, on) end or nil
end)
define("text-decoration-thickness", PASSED, function(to, from) to.line_thickness = from.line_thickness end, function(words)
	if values.word(words) == "auto" then return function(on) on.style.line_thickness = nil end end
	local sum = values.length(words, { percent = true })
	return sum and function(on)
		local length = at(sum, on)
		on.style.line_thickness = { px = length.px + length.percent * on.style.font_size / 100 }
	end or nil
end)
define("text-underline-offset", INHERITED, function(to, from) to.line_offset = from.line_offset end, function(words)
	if values.word(words) == "auto" then return function(on) on.style.line_offset = nil end end
	local sum = values.length(words, { percent = true, negative = true })
	return sum and function(on)
		local length = at(sum, on)
		on.style.line_offset = length.px + length.percent * on.style.font_size / 100
	end or nil
end)
choice("white-space", INHERITED, "normal nowrap pre pre-wrap pre-line", function(to, from) to.white_space = from.white_space end, function(style, word) style.white_space = word end)
choice("overflow-wrap", INHERITED, "normal break-word anywhere", function(to, from) to.wrap_anywhere = from.wrap_anywhere end, function(style, word) style.wrap_anywhere = word end)
choice("word-break", INHERITED, "normal break-all break-word", function(to, from) to.word_break = from.word_break end, function(style, word) style.word_break = word end)
choice("hyphens", INHERITED, "none manual", function(to, from) to.hyphens = from.hyphens end, function(style, word) style.hyphens = word end)
define("tab-size", INHERITED, function(to, from) to.tab, to.tab_px = from.tab, from.tab_px end, function(words)
	local first = words[1]
	if first and #words == 1 and first.token_type == "number" and first.number >= 0 then return function(on) on.style.tab, on.style.tab_px = first.number, nil end end
	local sum = values.length(words, {})
	return sum and function(on) on.style.tab_px = px(sum, on) end or nil
end)
define("vertical-align", PASSED, function(to, from) to.vertical_align, to.raised = from.vertical_align, from.raised end, function(words, is_old)
	local word = values.word(words)
	if word then
		if not set_of("baseline sub super top text-top middle bottom text-bottom")[word] then return nil end
		return function(on) on.style.vertical_align, on.style.raised = word, ZERO end
	end
	local sum = values.length(words, { percent = true, negative = true, old = is_old })
	return sum and function(on) on.style.vertical_align, on.style.raised = "length", at(sum, on) end or nil
end)
choice("direction", INHERITED, "ltr rtl", function(to, from) to.is_rtl = from.is_rtl end, function(style, word) style.is_rtl = word == "rtl" end)
choice("unicode-bidi", PASSED, "normal isolate plaintext", function(to, from) to.isolates = from.isolates end, function(style, word) style.isolates = word end)

-- Lists and tables ---------------------------------------------------------------------------------------------------------

local BULLETS = set_of("none disclosure-open disclosure-closed disc circle square decimal decimal-leading-zero lower-alpha lower-latin upper-alpha upper-latin lower-roman upper-roman lower-greek")
define("list-style-type", INHERITED, function(to, from) to.bullet, to.bullet_text = from.bullet, from.bullet_text end, function(words)
	local first = words[1]
	if first and #words == 1 and first.token_type == "string" then return function(on) on.style.bullet, on.style.bullet_text = "text", first.text end end
	local word = values.word(words)
	if not word or not BULLETS[word] then return nil end
	return function(on) on.style.bullet, on.style.bullet_text = word, "" end
end)
define("list-style-image", INHERITED, function() end, function(words) return values.word(words) == "none" and function() end or nil end)
choice("list-style-position", INHERITED, "inside outside", function(to, from) to.is_bullet_inside = from.is_bullet_inside end, function(style, word) style.is_bullet_inside = word == "inside" end)
choice("border-collapse", INHERITED, "collapse separate", function(to, from) to.is_collapsed = from.is_collapsed end, function(style, word) style.is_collapsed = word == "collapse" end)
define("border-spacing", INHERITED, function(to, from) to.spacing_x, to.spacing_y = from.spacing_x, from.spacing_y end, function(words, is_old)
	local parts = values.split_by_spaces(words)
	local first, second = parts[1], parts[2]
	if not first or #parts > 2 then return nil end
	local x = values.length(first, { old = is_old })
	local y = second and values.length(second, { old = is_old }) or not second and x or nil
	if not x or not y then return nil end
	return function(on) on.style.spacing_x, on.style.spacing_y = math.floor(px(x, on)), math.floor(px(y, on)) end
end)
choice("caption-side", INHERITED, "top bottom", function(to, from) to.is_caption_below = from.is_caption_below end, function(style, word) style.is_caption_below = word == "bottom" end)
choice("empty-cells", INHERITED, "show hide", function(to, from) to.hides_empty = from.hides_empty end, function(style, word) style.hides_empty = word == "hide" end)
choice("table-layout", PASSED, "auto fixed", function(to, from) to.is_fixed_table = from.is_fixed_table end, function(style, word) style.is_fixed_table = word == "fixed" end)

define("content", PASSED, function(to, from) to.pieces = from.pieces end, function(words)
	local word = values.word(words)
	if word == "normal" or word == "none" then return function(on) on.style.pieces = nil end end
	local pieces = {}
	--: is(pieces, List(Piece))
	for _, one in ipairs(words) do
		local name = one.token_type == "ident" and one.text:lower() or ""
		if one.token_type == "string" then pieces[#pieces + 1] = { discriminator = "text", text = one.text }
		elseif name == "open-quote" then pieces[#pieces + 1] = { discriminator = "open", text = "" }
		elseif name == "close-quote" then pieces[#pieces + 1] = { discriminator = "close", text = "" }
		elseif one.token_type ~= "space" then return nil end
	end
	return function(on) on.style.pieces = pieces end
end)
define("quotes", INHERITED, function(to, from) to.quotes = from.quotes end, function(words)
	local word = values.word(words)
	if word == "auto" then return function(on) on.style.quotes = nil end end
	local all = {}
	--: is(all, List(String))
	if word ~= "none" then
		for _, one in ipairs(words) do if one.token_type == "string" then all[#all + 1] = one.text elseif one.token_type ~= "space" then return nil end end
		if #all == 0 or #all % 2 == 1 then return nil end
	end
	return function(on) on.style.quotes = all end
end)
-- Which one it comes to is settled here; that the page has this color where nothing else is, by whoever draws it.
define("color-scheme", INHERITED, function(to, from) to.canvas = from.canvas end, function(words)
	local light, dark = false, false
	for _, part in ipairs(values.split_by_spaces(words)) do
		local word = values.word(part)
		if word == "light" then light = true elseif word == "dark" then dark = true elseif word ~= "only" and word ~= "normal" then return nil end
	end
	return function(on) on.style.canvas = dark and (on.is_dark or not light) and "dark" or "light" end
end)

-- What nothing follows from here: --------------------------------------------------------------------------------------------
-- how a page is printed, what it does when it is used in ways that a document isn't, and what is only a hint to the browser.
local WITHOUT_EFFECT = set_of([[cursor transition transition-behavior transition-delay transition-duration transition-property transition-timing-function -webkit-transition -webkit-transition-delay
	-webkit-transition-duration -webkit-transition-property -webkit-transition-timing-function    -moz-transition-timing-function
	-webkit-text-size-adjust text-size-adjust orphans widows page page-break-after page-break-before page-break-inside -webkit-font-smoothing -webkit-tap-highlight-color print-color-adjust
	-webkit-print-color-adjust color-adjust pointer-events resize user-select -webkit-user-select -webkit-user-drag -webkit-user-modify will-change scroll-behavior text-rendering touch-action
	overscroll-behavior overscroll-behavior-x overscroll-behavior-y overscroll-behavior-block overscroll-behavior-inline caret-color caret-shape caret-animation speak overflow-anchor scroll-margin scroll-margin-top scroll-margin-right
	scroll-margin-bottom scroll-margin-left scroll-margin-block scroll-margin-block-start scroll-margin-block-end scroll-margin-inline scroll-margin-inline-start scroll-margin-inline-end scroll-padding scroll-padding-top
	scroll-padding-right scroll-padding-bottom scroll-padding-left scroll-snap-align scroll-snap-stop -webkit-box-orient outline-offset background-position background-position-x background-position-y background-repeat background-size
	background-attachment background-origin background-clip -webkit-background-size -webkit-background-origin fill stroke image-orientation interpolate-size
	flex flex-basis flex-direction flex-flow flex-grow flex-shrink flex-wrap order align-content align-items align-self justify-content justify-items justify-self place-content place-items place-self gap row-gap grid-gap
	-webkit-flex -webkit-flex-basis -webkit-flex-direction -webkit-flex-flow -webkit-flex-grow -webkit-flex-shrink -webkit-flex-wrap -webkit-order -webkit-align-content -webkit-align-items -webkit-align-self -webkit-justify-content
	-webkit-box-align -webkit-box-flex -webkit-box-pack -webkit-box-direction    -moz-box-direction
	grid grid-area grid-auto-columns grid-auto-flow grid-auto-rows grid-column grid-column-end grid-column-start grid-row grid-row-end grid-row-start grid-template grid-template-areas grid-template-columns grid-template-rows]])

-- Properties of which only the usual value is done, which changes nothing.
local ONLY = { ["font-variant"] = "normal", ["font-variant-caps"] = "normal", ["font-variant-numeric"] = "normal", ["font-variant-ligatures"] = "normal", ["font-variant-position"] = "normal", ["font-variant-east-asian"] = "normal", ["font-kerning"] = "auto",
	["font-stretch"] = "normal", ["font-feature-settings"] = "normal", ["font-variation-settings"] = "normal", ["font-size-adjust"] = "none", ["outline-style"] = "none", transform = "none", ["-webkit-transform"] = "none", filter = "none", ["-webkit-filter"] = "none", ["clip-path"] = "none",
	["mix-blend-mode"] = "normal", ["writing-mode"] = "horizontal-tb", ["column-count"] = "auto", ["column-width"] = "auto", ["text-align-last"] = "auto", ["animation-name"] = "none", animation = "none", ["-webkit-animation"] = "none", ["object-fit"] = "fill", ["aspect-ratio"] = "auto",
	["text-overflow"] = "clip", ["border-image-source"] = "none", ["border-image"] = "none", ["mask-image"] = "none", mask = "none", ["backdrop-filter"] = "none", isolation = "auto", ["background-blend-mode"] = "normal", ["-webkit-text-fill-color"] = "currentcolor", ["line-break"] = "auto",
	["text-emphasis-style"] = "none", appearance = "none", ["-webkit-appearance"] = "none", ["text-justify"] = "auto", ["shape-outside"] = "none", clip = "auto", contain = "none", ["image-rendering"] = "auto", zoom = "normal", ["hanging-punctuation"] = "none",
	["-webkit-line-clamp"] = "none", ["box-decoration-break"] = "slice", ["-webkit-box-decoration-break"] = "slice", ["text-decoration-skip-ink"] = "auto", ["text-orientation"] = "mixed", ["content-visibility"] = "visible", rotate = "none", scale = "none", translate = "none", perspective = "none" }
--: is(ONLY, Map(String, String))
for name, usual in pairs(ONLY) do
	define(name, PASSED, function() end, function(words)
		local first = words[1]
		if values.word(words) == usual or name == "zoom" and first and #words == 1 and first.number == 1 and first.token_type == "number" then return function() end end
		return nil
	end)
end
for name in ("z-index transform-origin -webkit-transform-origin break-after break-before break-inside column-gap grid-column-gap column-fill column-rule column-rule-color column-rule-style column-rule-width object-position backface-visibility -webkit-backface-visibility animation-duration animation-delay animation-timing-function animation-iteration-count animation-direction animation-fill-mode animation-play-state"):gmatch("%S+") do
	WITHOUT_EFFECT[name] = true
end

-- Several at once ------------------------------------------------------------------------------------------------------------

--: Several = Function({ List(Word), Boolean }, { Optional(Map(String, List(Word))) })
-- names: all that it sets; those that its value doesn't name get their usual value. has_more: it takes words that none of these takes.
--: Short = { names = List(String), read = Several, has_more = Optional(Boolean) }
local SHORT = {}
--: is(SHORT, Map(String, Short))

-- A word that stands between others, for values that are put together here.
local function sign(kind)
	--: is(kind, String)
	--: returns(Word)
	return { token_type = kind, text = kind == "space" and " " or kind, number = 0, unit = "", from = 0, to = 0, is_whole = false }
end

local function sides(name, before, after)
	--: is(name, String); is(before, String); is(after, String)
	--: returns()
	local names = { before .. "top" .. after, before .. "right" .. after, before .. "bottom" .. after, before .. "left" .. after }
	--: is(names, List(String))
	SHORT[name] = { names = names, read = function(words)
		local parts, out = values.split_by_spaces(words), {}
		--: is(out, Map(String, List(Word)))
		local top = parts[1]
		if not top or #parts > 4 or #top == 0 then return nil end
		local right = parts[2] or top
		local bottom, left = parts[3] or top, parts[4] or right
		for i, one in ipairs({ top, right, bottom, left }) do out[names[i] or ""] = one end
		return out
	end }
end
sides("margin", "margin-", "")
sides("inset", "", "")
sides("padding", "padding-", "")
sides("border-width", "border-", "-width")
sides("border-style", "border-", "-style")
sides("border-color", "border-", "-color")

local function two(name, first_name, second_name)
	--: is(name, String); is(first_name, String); is(second_name, String)
	--: returns()
	SHORT[name] = { names = { first_name, second_name }, read = function(words)
		local parts = values.split_by_spaces(words)
		local first = parts[1]
		if not first or #parts > 2 or #first == 0 then return nil end
		return { [first_name] = first, [second_name] = parts[2] or first }
	end }
end
two("margin-inline", "margin-inline-start", "margin-inline-end")
two("margin-block", "margin-top", "margin-bottom")
two("padding-inline", "padding-inline-start", "padding-inline-end")
two("padding-block", "padding-top", "padding-bottom")
two("overflow", "overflow-x", "overflow-y")

-- Whether a value is one of a property, in any browser.
local function takes(name, words, is_old)
	--: is(name, String); is(words, List(Word)); is(is_old, Boolean)
	--: returns(Boolean)
	local own = PROPERTIES[name]
	return own ~= nil and own.read(words, is_old) ~= nil
end

local function borders(name, list)
	--: is(name, String); is(list, List(String))
	--: returns()
	local names = {}
	--: is(names, List(String))
	for _, side in ipairs(list) do for _, what in ipairs({ "-width", "-style", "-color" }) do names[#names + 1] = side .. what end end
	SHORT[name] = { names = names, read = function(words, is_old)
		local out = {}
		--: is(out, Map(String, List(Word)))
		local seen = {}
		--: is(seen, Set(String))
		for _, part in ipairs(values.split_by_spaces(words)) do
			local found = nil
			for _, what in ipairs({ "-width", "-style", "-color" }) do
				if not found and not seen[what] and takes("border-top" .. what, part, is_old) then found = what end
			end
			if not found then return nil end
			seen[found] = true
			for _, side in ipairs(list) do out[side .. found] = part end
		end
		return next(seen) and out or nil
	end }
end
borders("border", { "border-top", "border-right", "border-bottom", "border-left" })
for _, side in ipairs({ "border-top", "border-right", "border-bottom", "border-left", "border-inline-start", "border-inline-end" }) do borders(side, { side }) end
borders("border-block", { "border-top", "border-bottom" })
borders("border-inline", { "border-inline-start", "border-inline-end" })
borders("border-block-start", { "border-top" })
borders("border-block-end", { "border-bottom" })

local CORNERS = { "border-top-left-radius", "border-top-right-radius", "border-bottom-right-radius", "border-bottom-left-radius" }
--: is(CORNERS, List(String))
SHORT["border-radius"] = { names = CORNERS, read = function(words)
	local halves, out = css.split(words, "/"), {}
	--: is(out, Map(String, List(Word)))
	local function four(half)
		--: is(half, List(Word))
		--: returns(Optional(List(List(Word))))
		local parts = values.split_by_spaces(half)
		local first = parts[1]
		if not first or #first == 0 or #parts > 4 then return nil end
		local second = parts[2] or first
		return { first, second, parts[3] or first, parts[4] or second }
	end
	local across = four(halves[1] or {})
	local down = halves[2] and four(halves[2]) or not halves[2] and across or nil
	if not across or not down or #halves > 2 then return nil end
	for i, name in ipairs(CORNERS) do
		local both = {}
		--: is(both, List(Word))
		for _, word in ipairs(across[i] or {}) do both[#both + 1] = word end
		both[#both + 1] = sign("space")
		for _, word in ipairs(down[i] or {}) do both[#both + 1] = word end
		out[name] = both
	end
	return out
end }

-- In this older one, two values are the two halves of an ellipse.
SHORT["-webkit-border-radius"] = { names = CORNERS, read = function(words, is_old)
	local parts, short = values.split_by_spaces(words), SHORT["border-radius"]
	local first, second = parts[1], parts[2]
	if not short then return nil end
	if not first or not second or #parts > 2 then return short.read(words, is_old) end
	local both = {}
	--: is(both, List(Word))
	for _, word in ipairs(first) do both[#both + 1] = word end
	both[#both + 1] = sign("/")
	for _, word in ipairs(second) do both[#both + 1] = word end
	return short.read(both, is_old)
end }

-- Each part goes to the first property that takes it.
local function mixed(name, names)
	--: is(name, String); is(names, List(String))
	--: returns()
	SHORT[name] = { names = names, read = function(words, is_old)
		local out = {}
		--: is(out, Map(String, List(Word)))
		local parts = values.split_by_spaces(words)
		if #(parts[1] or {}) == 0 then return nil end
		for _, part in ipairs(parts) do
			local found = false
			for _, one in ipairs(names) do
				if not found and not out[one] and takes(one, part, is_old) then out[one], found = part, true end
			end
			if not found then return nil end
		end
		return out
	end }
end
mixed("outline", { "outline-style", "outline-width", "outline-color" })
define("outline-width", PASSED, function() end, function(words, is_old) return (WIDTHS[values.word(words) or ""] or values.length(words, { old = is_old })) and function() end or nil end)
define("outline-color", PASSED, function() end, function(words) return (values.color(words) or values.word(words) == "auto" or values.word(words) == "invert") and function() end or nil end)
WITHOUT_EFFECT["outline-color"] = nil

SHORT["list-style"] = { names = { "list-style-type", "list-style-position", "list-style-image" }, read = function(words, is_old)
	local out, nones = {}, 0
	--: is(out, Map(String, List(Word)))
	for _, part in ipairs(values.split_by_spaces(words)) do
		if values.word(part) == "none" then nones = nones + 1
		elseif not out["list-style-position"] and takes("list-style-position", part, is_old) then out["list-style-position"] = part
		elseif not out["list-style-type"] and takes("list-style-type", part, is_old) then out["list-style-type"] = part
		else return nil end
	end
	if nones > 0 and not out["list-style-type"] then out["list-style-type"] = css.tokenize("none", 0) end
	return out
end }

local DECORATION = { "text-decoration-line", "text-decoration-style", "text-decoration-color", "text-decoration-thickness" }
--: is(DECORATION, List(String))
SHORT["text-decoration"] = { names = DECORATION, read = function(words, is_old)
	local out, lines = {}, {}
	--: is(out, Map(String, List(Word))); is(lines, List(Word))
	for _, part in ipairs(values.split_by_spaces(words)) do
		if takes("text-decoration-line", part, is_old) then
			if #lines > 0 then lines[#lines + 1] = sign("space") end
			for _, word in ipairs(part) do lines[#lines + 1] = word end
		elseif not out["text-decoration-style"] and takes("text-decoration-style", part, is_old) then out["text-decoration-style"] = part
		elseif not out["text-decoration-color"] and takes("text-decoration-color", part, is_old) then out["text-decoration-color"] = part
		elseif not out["text-decoration-thickness"] and takes("text-decoration-thickness", part, is_old) then out["text-decoration-thickness"] = part
		else return nil end
	end
	if #lines > 0 then out["text-decoration-line"] = lines end
	return out
end }

-- A color, and nothing else; everything that needs a picture is outside.
SHORT.background = { names = { "background-color", "background-image" }, has_more = true, read = function(words, is_old)
	local out = {}
	--: is(out, Map(String, List(Word)))
	local usual = set_of("repeat repeat-x repeat-y no-repeat scroll fixed local center top bottom left right border-box padding-box content-box round space")
	-- Where it lies is said at once.
	local places, last_place = 0, 0
	for i, part in ipairs(values.split_by_spaces(words)) do
		local word = values.word(part)
		if values.length(part, { percent = true, negative = true }) or word == "left" or word == "right" or word == "top" or word == "bottom" or word == "center" then
			places = places + 1
			if places > 4 or places > 1 and last_place ~= i - 1 then return nil end
			last_place = i
		end
		if not out["background-color"] and takes("background-color", part, is_old) then out["background-color"] = part
		elseif word == "none" and not out["background-image"] then out["background-image"] = part
		elseif not (word and usual[word] and word ~= "content-box" and word ~= "padding-box") and not values.length(part, { percent = true, negative = true }) then return nil end
	end
	return out
end }

local FONT = { "font-style", "font-weight", "font-size", "line-height", "font-family", "font-variant", "font-stretch" }
--: is(FONT, List(String))
SHORT.font = { names = FONT, has_more = true, read = function(words, is_old)
	local out, i = {}, 1
	--: is(out, Map(String, List(Word)))
	-- What comes before the size, in any order.
	while true do
		local word = words[i]
		if not word then return nil end
		if word.token_type == "space" then i = i + 1
		else
			local alone = { word }
			--: is(alone, List(Word))
			if word.token_type == "ident" and word.text:lower() == "normal" then i = i + 1
			elseif takes("font-style", alone, is_old) then out["font-style"], i = alone, i + 1
			elseif takes("font-weight", alone, is_old) and (word.token_type == "ident" or word.token_type == "number") then out["font-weight"], i = alone, i + 1
			else break end
		end
	end
	local size_words, line_words, at_line = {}, {}, false
	--: is(size_words, List(Word)); is(line_words, List(Word))
	while true do
		local word = words[i]
		if not word then return nil end
		if word.token_type == "/" then
			at_line, i = true, i + 1
			local after = words[i]
			if after and after.token_type == "space" then i = i + 1 end
		elseif word.token_type == "space" then
			local after = words[i + 1]
			i = i + 1
			if not after or after.token_type ~= "/" then break end
		else
			local into = at_line and line_words or size_words
			if word.token_type == "function" then
				into[#into + 1] = word
				local inside, past = css.group(words, i)
				for _, one in ipairs(inside) do into[#into + 1] = one end
				into[#into + 1] = sign(")")
				i = past
			else into[#into + 1], i = word, i + 1 end
		end
	end
	local family = {}
	--: is(family, List(Word))
	for k = i, #words do
		local word = words[k]
		if word then family[#family + 1] = word end
	end
	if #family == 0 or not takes("font-size", size_words, is_old) then return nil end
	out["font-size"], out["font-family"] = size_words, family
	if at_line then out["line-height"] = line_words end
	return out
end }

-- Other names of the same. Prefixed ones that browsers still take.
local SAME = { ["word-wrap"] = "overflow-wrap", ["-webkit-box-sizing"] = "box-sizing", ["-webkit-box-shadow"] = "box-shadow",
	["-webkit-opacity"] = "opacity", ["margin-block-start"] = "margin-top", ["margin-block-end"] = "margin-bottom", ["padding-block-start"] = "padding-top", ["padding-block-end"] = "padding-bottom", ["inline-size"] = "width", ["block-size"] = "height", ["min-inline-size"] = "min-width",
	["max-inline-size"] = "max-width", ["min-block-size"] = "min-height", ["max-block-size"] = "max-height", ["-webkit-margin-start"] = "margin-inline-start", ["-webkit-margin-end"] = "margin-inline-end", ["-webkit-padding-start"] = "padding-inline-start", ["-webkit-padding-end"] = "padding-inline-end",
	 ["-webkit-margin-before"] = "margin-top", ["-webkit-margin-after"] = "margin-bottom",
	["-webkit-border-top-left-radius"] = "border-top-left-radius", ["-webkit-border-top-right-radius"] = "border-top-right-radius", ["-webkit-border-bottom-left-radius"] = "border-bottom-left-radius", ["-webkit-border-bottom-right-radius"] = "border-bottom-right-radius",
	["border-block-start-width"] = "border-top-width", ["border-block-start-style"] = "border-top-style", ["border-block-start-color"] = "border-top-color", ["border-block-end-width"] = "border-bottom-width", ["border-block-end-style"] = "border-bottom-style", ["border-block-end-color"] = "border-bottom-color" }
--: is(SAME, Map(String, String))

-- Which side they mean goes by the direction: from left to right, and the other way.
local BY_DIRECTION = {}
--: is(BY_DIRECTION, Map(String, { String, String }))
for _, what in ipairs({ { "margin-inline-", "margin-", "" }, { "padding-inline-", "padding-", "" }, { "border-inline-", "border-", "-width" }, { "border-inline-", "border-", "-style" }, { "border-inline-", "border-", "-color" } }) do
	local before, plain, after = what[1] or "", what[2] or "", what[3] or ""
	BY_DIRECTION[before .. "start" .. after] = { plain .. "left" .. after, plain .. "right" .. after }
	BY_DIRECTION[before .. "end" .. after] = { plain .. "right" .. after, plain .. "left" .. after }
end

function M.physical(name, is_rtl)
	--: is(name, String); is(is_rtl, Boolean)
	--: returns(String)
	local both = BY_DIRECTION[name]
	return both and (is_rtl and both[2] or both[1]) or name
end

M.FIRST = { "direction", "color-scheme", "font-family", "font-size", "color" }
--: is(M.FIRST, List(String))
local IS_FIRST = {}
--: is(IS_FIRST, Set(String))
for _, name in ipairs(M.FIRST) do IS_FIRST[name] = true end
function M.is_first(name)
	--: is(name, String)
	--: returns(Boolean)
	return IS_FIRST[name] == true
end

function M.is_inherited(name)
	--: is(name, String)
	--: returns(Boolean)
	local own = PROPERTIES[name]
	return own ~= nil and own.is_inherited
end
function M.copy(name, to, from)
	--: is(name, String); is(to, Style); is(from, Style)
	--: returns()
	local own = PROPERTIES[name]
	if own then own.copy(to, from) end
end

-- Reading --------------------------------------------------------------------------------------------------------------------

local WIDE = set_of("inherit initial unset revert revert-layer")

local NO_EDGE = { width = 3, style = "none", color = nil }
--: is(NO_EDGE, Edge)
local SQUARE = { across = ZERO, down = ZERO }
--: is(SQUARE, Corner)

function M.initial(text_px, is_dark)
	--: is(text_px, Number); is(is_dark, Boolean)
	--: returns(Style)
	return { display = "inline", is_rtl = false, has_usual_top = false, has_usual_bottom = false, margin_top = ZERO, margin_right = ZERO, margin_bottom = ZERO, margin_left = ZERO, padding_top = ZERO, padding_right = ZERO, padding_bottom = ZERO, padding_left = ZERO, border_top = NO_EDGE, border_right = NO_EDGE,
		border_bottom = NO_EDGE, border_left = NO_EDGE, corner_top_left = SQUARE, corner_top_right = SQUARE, corner_bottom_right = SQUARE, corner_bottom_left = SQUARE, width = nil, height = nil, least_w = ZERO, most_w = nil, least_h = ZERO, most_h = nil,
		has_border_box = false, color = is_dark and 0xFFFFFFFF or 0xFF000000, background = 0, font_size = text_px, families = { "serif" }, weight = 400, is_italic = false, line_factor = nil, line_px = nil, letter_px = 0, word_px = 0, align = "start", indent = ZERO, transform = "none",
		decorations = {}, own_lines = {}, line_style = "solid", line_color = nil, line_thickness = nil, line_offset = nil, white_space = "normal", wrap_anywhere = "normal", word_break = "normal", tab = 8, tab_px = nil, vertical_align = "baseline", raised = ZERO,
		bullet = "disc", bullet_text = "", is_bullet_inside = false, is_collapsed = false, spacing_x = 0, spacing_y = 0, is_caption_below = false, hides_empty = false, is_fixed_table = false, is_visible = true, overflow_x = "visible", overflow_y = "visible", opacity = 1,
		shadows = {}, text_shadows = {}, pieces = nil, quotes = nil, size_word = "medium", has_own_size = false, isolates = "normal", canvas = is_dark and "dark" or "light", hyphens = "manual", is_centered_inside = false, float = "none", clear = "none", is_positioned = false, is_moved = false }
end

function M.inherited(parent)
	--: is(parent, Style)
	--: returns(Style)
	local own = M.initial(16, parent.canvas == "dark")
	for _, property in pairs(PROPERTIES) do if property.is_inherited then property.copy(own, parent) end end
	own.decorations = parent.decorations
	return own
end

local function said(name, set)
	--: is(name, String); is(set, Optional(Effect))
	--: returns(Said)
	return { name = name, set = set }
end

local function wide(name, word)
	--: is(name, String); is(word, String)
	--: returns(Said)
	-- What a style sheet of the browser would say isn't kept.
	if word == "revert" or word == "revert-layer" then return said(name, nil) end
	return said(name, function(on)
		local real = M.physical(name, on.style.is_rtl)
		local own = PROPERTIES[real]
		if not own then return end
		if word == "inherit" or word == "unset" and own.is_inherited then own.copy(on.style, on.parent)
		else own.copy(on.style, M.initial(on.text_px * (name == "font-size" and is_fixed(on.style.families) and FIXED or 1), on.style.canvas == "dark")) end
	end)
end

-- Whether no browser takes a value for several properties at once: a part of it is nothing for any of them.
local function is_wrong_short(name, short, words)
	--: is(name, String); is(short, Short); is(words, List(Word))
	--: returns(Boolean)
	if values.is_wrong(name, words) then return true end
	if short.has_more then return false end
	for _, part in ipairs(values.split_by_spaces(words)) do
		local is_wrong = true
		for _, one in ipairs(short.names) do is_wrong = is_wrong and values.is_wrong(one, part) end
		if is_wrong then return true end
	end
	return false
end

-- Quirks Mode, 3.2: where a length needs no unit. (And, for what follows, a color no "#".)
local UNITLESS = set_of([[border-spacing border-top-width border-right-width border-bottom-width border-left-width border-width bottom font-size height left letter-spacing margin margin-top margin-right margin-bottom margin-left
	max-height max-width min-height min-width padding padding-top padding-right padding-bottom padding-left right text-indent top vertical-align width word-spacing
	background-color color border-top-color border-right-color border-bottom-color border-left-color border-color]])
local HASHLESS = set_of("background-color color border-top-color border-right-color border-bottom-color border-left-color")
local function hashless(word)
	--: is(word, Optional(Word))
	--: returns(Optional(Word))
	if not word then return nil end
	local text = ""
	if word.token_type == "ident" then text = word.text
	elseif (word.token_type == "number" or word.token_type == "dimension") and word.is_whole and word.number >= 0 then
		text = ("%d"):format(word.number) .. word.unit
		text = ("0"):rep(6 - #text) .. text
	end
	if #text ~= 3 and #text ~= 6 or text:find("%X") then return nil end
	return { token_type = "hash", text = text, number = 0, unit = "", from = word.from, to = word.to, is_whole = false }
end

local function by_direction(from_left, from_right)
	--: is(from_left, Effect); is(from_right, Effect)
	--: returns(Effect)
	return function(on) if on.style.is_rtl then from_right(on) else from_left(on) end end
end

function M.read(name, words, is_old)
	--: is(name, String); is(words, List(Word)); is(is_old, Boolean)
	--: returns(List(Said))
	local out = {}
	--: is(out, List(Said))
	if not known.properties[name] then return out end
	if WITHOUT_EFFECT[name] then return out end
	is_old = is_old and UNITLESS[name] == true
	name = SAME[name] or name
	local short, word = SHORT[name], values.word(words)
	if name == "all" then return { said(name, nil) } end
	if short then
		if word and WIDE[word] then
			for i, one in ipairs(short.names) do out[i] = wide(one, word) end
			return out
		end
		local parts = short.read(words, is_old)
		if parts then
			for _, one in ipairs(short.names) do
				local own, value = PROPERTIES[M.physical(one, false)], parts[one]
				local other = BY_DIRECTION[one] and PROPERTIES[M.physical(one, true)]
				local set = value and own and own.read(value, is_old) or nil
				local first = value and #value == 1 and value[1] or nil
				if first and own and not set and is_old and HASHLESS[one] and name == "border-color" then
					local hash = hashless(first)
					set = hash and own.read({ hash }, is_old) or nil
				end
				if set and other and value then set = by_direction(set, other.read(value, is_old) or set) end
				if value and not set then
					if values.is_wrong(one, value) then return {} end
					out[#out + 1] = said(one, nil)
				else out[#out + 1] = value and said(one, set) or wide(one, "initial") end
			end
			return out
		end
		if is_wrong_short(name, short, words) then return out end
		for i, one in ipairs(short.names) do out[i] = said(one, nil) end
		return out
	end
	if word and WIDE[word] then return { wide(name, word) } end
	local own = PROPERTIES[M.physical(name, false)]
	local other = BY_DIRECTION[name] and PROPERTIES[M.physical(name, true)]
	if not own then
		if values.is_wrong(name, words) then return out end
		return { said(name, nil) }
	end
	local set = own.read(words, is_old)
	-- Quirks Mode, 3.1: a color without its "#".
	if not set and is_old and HASHLESS[name] and #words == 1 then
		local hash = hashless(words[1])
		if hash then set = own.read({ hash }, is_old) end
	end
	if not set and values.is_wrong(name, words) then return out end
	out[1] = said(name, set and other and by_direction(set, other.read(words, is_old) or set) or set)
	return out
end

-- Whether browsers take a value for a property; "maybe" if we don't know.
function M.check_browser_support(name, words)
	--: is(name, String); is(words, List(Word))
	--: returns(OneOf("yes", "no", "maybe"))
	if name:sub(1, 2) == "--" then return "yes" end
	if not known.properties[name] then return "no" end
	local first, taken = words[1], known_values.accepted_keywords_by_property[name]
	if first and #words == 1 and first.token_type == "ident" and taken and taken[first.text:lower()] then return "yes" end
	if values.is_wrong(name, words) then return "no" end
	local all = M.read(name, words, false)
	for _, one in ipairs(all) do if not one.set then return "maybe" end end
	return #all > 0 and "yes" or "maybe"
end

-- The names of all that is read here, sorted: those of a single property, those of several at once, and other names for one of them. without_effect: those that change nothing in what we show.
function M.names()
	--: returns(List(String), List(String))
	local read, without_effect = {}, {}
	--: is(read, List(String)); is(without_effect, List(String))
	for name in pairs(PROPERTIES) do read[#read + 1] = name end
	for name in pairs(SHORT) do read[#read + 1] = name end
	for name in pairs(SAME) do read[#read + 1] = name end
	for name in pairs(BY_DIRECTION) do read[#read + 1] = name end
	for name in pairs(WITHOUT_EFFECT) do if not PROPERTIES[name] then without_effect[#without_effect + 1] = name end end
	table.sort(read)
	table.sort(without_effect)
	return read, without_effect
end

return M
