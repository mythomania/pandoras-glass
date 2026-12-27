-- What the elements of an SVG file look like: the cascade of CSS over its attributes, its style sheets and its `style` (SVG 2, 6), and the values that several properties have in common.
--
--   style.sheets(root) -> Sheets: of all <style> in it
--   style.of(sheets, element, parent) -> a Style: every property that has a value here, as it's written, but for font-size, which is in CSS pixels. parent: that of the element around it, or nil
--   style.color(text, current) -> r, g, b, a, each from 0 to 1, or nil if it isn't one. current: the Style whose `color` currentColor stands for
--   style.length(text, base, font_px) -> in user units, or nil. base: what 100 % is
--   style.number(text, usual) -> a number or a percentage, from 0 to 1 where it's a share
--   style.transform(text) -> a draw.affine
local affine = require("draw.affine")
local css = require("pages.css")
local harfbuzz = require("text.harfbuzz")
local media = require("pages.media")
local paths = require("svg.paths")
local selectors = require("pages.selectors")
local tree = require("pages.tree")
local values = require("pages.values")

local M = {}

--: local Affine = harfbuzz.Affine
--: local Element = tree.Element
--: Style = Map(String, String)
--: Said = { name = String, value = String, is_important = Boolean }
--: Rule = { selector = selectors.Selector, order = Number, says = List(Said) }
-- By what each element that a rule is about has for sure, such as "class a".
--: Sheets = { rules = Map(String, List(Rule)), has_any = Boolean }

local function set_of(text)
	--: is(text, String)
	local all = {} --: is(all, Set(String))
	for one in text:gmatch("%S+") do all[one] = true end
	return all
end
--: is_function(set_of, { String }, { Set(String) })

local INHERITED = set_of([[clip-rule color color-interpolation color-interpolation-filters cursor direction dominant-baseline fill fill-opacity fill-rule font-family font-size font-stretch font-style font-variant font-weight
	image-rendering letter-spacing line-height marker-end marker-mid marker-start paint-order shape-rendering stroke stroke-dasharray stroke-dashoffset stroke-linecap stroke-linejoin stroke-miterlimit stroke-opacity stroke-width
	text-align text-anchor text-rendering visibility white-space word-spacing writing-mode]])
-- Those that an attribute can say, too.
local OWN = set_of([[alignment-baseline baseline-shift clip-path display filter flood-color flood-opacity isolation mask mask-type mix-blend-mode opacity overflow stop-color stop-opacity text-decoration
	text-decoration-line transform transform-origin unicode-bidi vector-effect]])
-- What only CSS says as a property where SVG has an attribute.
local GEOMETRY = set_of("x y width height cx cy r rx ry d")
local SIZES = { ["xx-small"] = 9, ["x-small"] = 10, small = 13, medium = 16, large = 18, ["x-large"] = 24, ["xx-large"] = 32 } --: is(SIZES, Map(String, Number))
local USUAL_PX = 16
-- Of px, as CSS has it.
local UNITS = { px = 1, pt = 4 / 3, pc = 16, mm = 96 / 25.4, cm = 96 / 2.54, ["in"] = 96, q = 96 / 101.6 } --: is(UNITS, Map(String, Number))

function M.length(text, base, font_px)
	--: is(text, Optional(String)); is(base, Number); is(font_px, Number)
	if not text then return nil end
	local number, unit = text:match("^%s*([+-]?[%d.]+[eE]?[+-]?%d*)%s*(%%?%a*)%s*$")
	-- "1em" isn't a number with an exponent.
	if not number or not tonumber((number:gsub("^%+", ""))) then number, unit = text:match("^%s*([+-]?[%d.]+)%s*(%%?%a*)%s*$") end
	local value = number and tonumber((number:gsub("^%+", "")))
	if not value or value ~= value or math.abs(value) == math.huge then return nil end
	local kind = (unit or ""):lower()
	if kind == "" then return value end
	if kind == "%" then return value * base / 100 end
	if kind == "em" then return value * font_px elseif kind == "rem" then return value * USUAL_PX elseif kind == "ex" or kind == "ch" then return value * font_px / 2 end
	local by = UNITS[kind]
	return by and value * by or nil
end
--: is_function(M.length, { Optional(String), Number, Number }, { Optional(Number) })

function M.number(text, usual)
	--: is(text, Optional(String)); is(usual, Number)
	local number, unit = (text or ""):match("^%s*([+-]?[%d.]+[eE]?[+-]?%d*)%s*(%%?)%s*$")
	local value = number and tonumber((number:gsub("^%+", "")))
	if not value or value ~= value then return usual end
	return unit == "%" and value / 100 or value
end
--: is_function(M.number, { Optional(String), Number }, { Number })

local known_colors, count_colors = {}, 0 --: is(known_colors, Map(String, Number))
local CURRENT, NONE = -1, -2
function M.color(text, current)
	--: is(text, String); is(current, Optional(Style))
	local argb = known_colors[text]
	if not argb then
		local found = values.color(css.trimmed(css.words(text, 0)))
		-- Colors of the system don't mean anything in a picture.
		argb = not found and NONE or found and (found.argb or found.system and 0xff000000) or CURRENT
		count_colors = count_colors + 1
		if count_colors > 10000 then known_colors, count_colors = {}, 0 end
		known_colors[text] = argb
	end
	if argb == NONE then return nil end
	if argb == CURRENT then
		local own = current and current.color
		if not own or own:lower() == "currentcolor" then return 0, 0, 0, 1 end
		return M.color(own, nil)
	end
	return math.floor(argb / 65536) % 256 / 255, math.floor(argb / 256) % 256 / 255, argb % 256 / 255, math.floor(argb / 16777216) / 255
end
--: is_function(M.color, { String, Optional(Style) }, { Optional(Number), Optional(Number), Optional(Number), Optional(Number) })

function M.transform(text)
	--: is(text, Optional(String))
	local out = { a = 1, b = 0, c = 0, d = 1, e = 0, f = 0 } --: is(out, Affine)
	for name, inside in (text or ""):gmatch("(%a+)%s*(%b())") do
		-- CSS writes units.
		local n = paths.numbers((inside:sub(2, -2):gsub("(%d)px", "%1"):gsub("(%d)deg", "%1")))
		local a, b, c, d, e, f = n[1] or 0, n[2], n[3], n[4], n[5], n[6]
		local by = nil --: is(by, Optional(Affine))
		if name == "matrix" and b and c and d and e and f then by = { a = a, b = b, c = c, d = d, e = e, f = f }
		elseif name == "translate" then by = { a = 1, b = 0, c = 0, d = 1, e = a, f = b or 0 }
		elseif name == "translateX" then by = { a = 1, b = 0, c = 0, d = 1, e = a, f = 0 }
		elseif name == "translateY" then by = { a = 1, b = 0, c = 0, d = 1, e = 0, f = a }
		elseif name == "scale" and n[1] then by = { a = a, b = 0, c = 0, d = b or a, e = 0, f = 0 }
		elseif name == "scaleX" and n[1] then by = { a = a, b = 0, c = 0, d = 1, e = 0, f = 0 }
		elseif name == "scaleY" and n[1] then by = { a = 1, b = 0, c = 0, d = a, e = 0, f = 0 }
		elseif name == "rotate" then
			local x, y, co, si = b or 0, c or 0, math.cos(math.rad(a)), math.sin(math.rad(a))
			by = { a = co, b = si, c = -si, d = co, e = x - co * x + si * y, f = y - si * x - co * y }
		elseif name == "skewX" then by = { a = 1, b = 0, c = math.tan(math.rad(a)), d = 1, e = 0, f = 0 }
		elseif name == "skewY" then by = { a = 1, b = math.tan(math.rad(a)), c = 0, d = 1, e = 0, f = 0 } end
		-- One mistake, and all of it counts as not said.
		if not by then return { a = 1, b = 0, c = 0, d = 1, e = 0, f = 0 } end
		out = affine.times(out, by)
	end
	return out
end
--: is_function(M.transform, { Optional(String) }, { Affine })

-- One declaration as those that it stands for.
local function add_said(out, name, words, is_important)
	--: is(out, List(Said)); is(name, String); is(words, List(css.Word)); is(is_important, Boolean)
	if name == "marker" then
		for _, one in ipairs({ "marker-start", "marker-mid", "marker-end" }) do out[#out + 1] = { name = one, value = css.written(words), is_important = is_important } end
	elseif name == "font" then
		local at = 1
		while at <= #words do
			local word = words[at]
			if not word then break end
			local small = word.text:lower()
			if word.kind == "dimension" or word.kind == "percent" or SIZES[small] or small == "smaller" or small == "larger" then break end
			if small == "italic" or small == "oblique" then out[#out + 1] = { name = "font-style", value = small, is_important = is_important }
			elseif small == "bold" or small == "bolder" or small == "lighter" or word.kind == "number" then out[#out + 1] = { name = "font-weight", value = small, is_important = is_important } end
			at = at + 1
		end
		local size = words[at]
		if not size then return end
		out[#out + 1] = { name = "font-size", value = css.written({ size }), is_important = is_important }
		at = at + 1
		local slash = words[at]
		if slash and slash.kind == "space" then slash = words[at + 1] end
		if slash and slash.kind == "/" then
			while at <= #words and (words[at] or slash).kind ~= "dimension" and (words[at] or slash).kind ~= "number" and (words[at] or slash).kind ~= "percent" and (words[at] or slash).kind ~= "ident" do at = at + 1 end
			at = at + 1
		end
		local rest = {} --: is(rest, List(css.Word))
		for i = at, #words do rest[#rest + 1] = words[i] end
		out[#out + 1] = { name = "font-family", value = css.written(css.trimmed(rest)), is_important = is_important }
	elseif INHERITED[name] or OWN[name] or GEOMETRY[name] or name:sub(1, 2) == "--" then out[#out + 1] = { name = name, value = css.written(words), is_important = is_important } end
end

local function says_of(declarations)
	--: is(declarations, List(css.Declaration))
	local out = {} --: is(out, List(Said))
	for _, one in ipairs(declarations) do add_said(out, one.name, one.words, one.is_important) end
	return out
end
--: is_function(says_of, { List(css.Declaration) }, { List(Said) })

-- A picture is shown the same everywhere, so it's asked for as on a screen with light colors.
local SETTING = { w = 1000, h = 1000, screen_w = 1000, screen_h = 1000, density = 1, is_dark = false, text_px = USUAL_PX, zero = function() return 0.5 end } --: is(SETTING, media.Setting)

function M.sheets(root)
	--: is(root, Element)
	local rules, count = {}, 0 --: is(rules, Map(String, List(Rule)))
	local function add(list)
		--: is(list, List(css.Rule))
		for _, one in ipairs(list) do
			if one.is == "style" then
				local says, all = says_of(one.declarations), selectors.read(one.prelude) or {}
				for _, selector in ipairs(#says > 0 and all or {}) do
					local kind, name = selectors.key(selector)
					local key = kind .. " " .. name
					local own = rules[key] or {}
					count = count + 1
					own[#own + 1], rules[key] = { selector = selector, order = count, says = says }, own
				end
			elseif one.name == "media" then
				if media.matches(one.prelude, SETTING) == "yes" then add(one.rules) end
			else end
		end
	end
	--: is_function(add, { List(css.Rule) }, {})
	for _, one in ipairs(tree.all(root, "style")) do
		local kind = one.attributes.type
		if not kind or kind == "" or kind:lower():find("^text/css") then add(css.sheet(tree.words(one), 0).rules) end
	end
	return { rules = rules, has_any = count > 0 }
end
--: is_function(M.sheets, { Element }, { Sheets })

local known_styles, count_styles = {}, 0 --: is(known_styles, Map(String, List(Said)))

-- var(--a, b), as deep as that makes sense.
local function replaced(value, own, depth)
	--: is(value, String); is(own, Style); is(depth, Number)
	if depth > 8 then return "" end
	return (value:gsub("var(%b())", function(inside)
		local name, comma, other = inside:sub(2, -2):match("^%s*(%-%-[^%s,]+)%s*(,?)(.*)$")
		local found = own[name or ""]
		if found then return replaced(found, own, depth + 1) end
		return comma == "," and replaced(other or "", own, depth + 1) or "none"
	end))
end
--: is_function(replaced, { String, Style, Number }, { String })

function M.of(sheets, element, parent)
	--: is(sheets, Sheets); is(element, Element); is(parent, Optional(Style))
	local own, at = {}, element.attributes --: is(own, Style)
	if parent then for name, value in pairs(parent) do if INHERITED[name] or name:sub(1, 2) == "--" then own[name] = value end end end
	local function put(name, value)
		--: is(name, String); is(value, String)
		local small = value:lower()
		if small == "inherit" then own[name] = parent and parent[name]
		elseif small == "initial" or small == "unset" or small == "revert" then own[name] = INHERITED[name] and small ~= "initial" and parent and parent[name] or nil
		else own[name] = value end
	end
	--: is_function(put, { String, String }, {})
	for name, value in pairs(at) do if INHERITED[name] or OWN[name] then put(name, value) end end
	local important = {} --: is(important, List(Said))
	local function say(all)
		--: is(all, List(Said))
		for _, one in ipairs(all) do if one.is_important then important[#important + 1] = one else put(one.name, one.value) end end
	end
	if sheets.has_any then
		local found = {} --: is(found, List(Rule))
		local function look(key)
			--: is(key, String)
			for _, one in ipairs(sheets.rules[key] or {}) do if selectors.match(one.selector, element, false) == "yes" then found[#found + 1] = one end end
		end
		look("any ")
		look("name " .. element.name)
		if at.id then look("id " .. at.id) end
		for name in (at.class or ""):gmatch("%S+") do look("class " .. name) end
		table.sort(found, function(a, b)
			if a.selector.specificity ~= b.selector.specificity then return a.selector.specificity < b.selector.specificity end
			return a.order < b.order
		end)
		for _, one in ipairs(found) do say(one.says) end
	end
	local written = at.style
	if written then
		local says = known_styles[written]
		if not says then
			says = says_of(css.declarations(written, 0))
			count_styles = count_styles + 1
			if count_styles > 10000 then known_styles, count_styles = {}, 0 end
			known_styles[written] = says
		end
		say(says)
	end
	for _, one in ipairs(important) do put(one.name, one.value) end
	for name, value in pairs(own) do if value:find("var(", 1, true) and name:sub(1, 2) ~= "--" then own[name] = replaced(value, own, 0) end end
	local size, above = own["font-size"], M.length(parent and parent["font-size"], 0, USUAL_PX) or USUAL_PX
	if size then
		local small = size:lower()
		local px = SIZES[small] or small == "smaller" and above / 1.2 or small == "larger" and above * 1.2 or M.length(size, above, above) or above
		own["font-size"] = ("%.6g"):format(math.max(0, px))
	end
	return own
end
--: is_function(M.of, { Sheets, Element, Optional(Style) }, { Style })

return M
