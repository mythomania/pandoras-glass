-- How things look and are arranged, as data. The window computes with it (ui.dress), the page gets a style sheet from it
-- (ui.page).
--
--   looks.color("ink", 0xff20242b) -> color; a page knows it by its name
--   looks.INK: the color of the text in the same place; looks.NONE: no color
--   looks.sheet({ song = rule }) -> the same, whose rules now know what they are called
--   looks.over(rule, other) -> the rule that holds if other lies over rule; either can be nil
--   looks.words(rule) -> the same without its name and conditions, as if it stood in a condition
--   looks.now(rule, met) -> the rule without conditions; met: whether the condition of that number is met
--   looks.check(kind, rule): an error if things of that kind can't look so, in a window or in a page
--   looks.focus(kind, under, over) -> what shows that the keys go to something, if the look says nothing of it
--
-- A rule that is named like a kind holds for all things of that kind. The one that a thing names lies over it.
-- Lengths are in heights of the person's text: 1 is 16 pixels at the usual size. What concerns text (size, color, halo, weight,
-- align) holds for all that is inside, too, until something there says its own; nothing else is passed on.
local highlights = require("ui.highlight")
local filling = require("ui.filling")
local lays = require("ui.lays")
local texts = require("unicode.texts")

local M = {}

--: Color = { name = String, value = Number }
-- What is around letters, softly, so that they can be read over anything. wide: how far it goes, in parts of their size; 0: there is none.
--: Halo = { color = Color, wide = Number }

-- What can lie behind or in front, in the box with its border. at: from 0 to 1, never falling. angle, in degrees: where it
-- goes to, 0 upward, clockwise. x, y: its middle, rx, ry: its radii, all in parts of the box. repeats: from the last to
-- the first, again and again. None of it is turned around where the person reads from right to left.
--: Stop = { at = Number, color = Color }
--: Linear = { kind = "linear", angle = Number, stops = List(Stop), repeats = Optional(Boolean) }
--: Radial = { kind = "radial", x = Number, y = Number, rx = Number, ry = Number, stops = List(Stop), repeats = Optional(Boolean) }
--: Conic = { kind = "conic", x = Number, y = Number, angle = Number, stops = List(Stop) }
-- picture: a name; the program hands over what it stands for. mode: how it fills the box (ui.filling).
-- wide: how wide it is at its own size; or scale: how many logical pixels one of its own is, 1 if nothing is said. size: how many of its own it has, width and height, if that isn't how many the program hands over.
-- insets: only in nine parts, and then always: how many of its own pixels belong to its edges at the top, right, bottom and left; sides: how wide those are here, else as many at that scale.
-- One in nine parts takes the place of `line`, has no round corners, and is the last of what is behind.
--: Picture = { kind = "picture", picture = String, mode = String, wide = Optional(Number), scale = Optional(Number), size = Optional(List(Number)), insets = Optional(List(Number)), sides = Optional(List(Number)) }
--: Layer = OneOf(Linear, Radial, Conic, Picture)
-- blur: over how much of the way its edge fades. spread: how much larger than the box it is. inside: it falls into the box, below a
-- frame.
--: Shadow = { x = Number, y = Number, blur = Number, spread = Optional(Number), color = Color, inside = Optional(Boolean) }
-- points: in parts of the box, y down.
--: Round = { kind = "round", round = Number }
--: Ellipse = { kind = "ellipse" }
--: Points = { kind = "points", points = List({ Number, Number }) }
--: Cut = OneOf(Round, Ellipse, Points)

-- lay: how what is inside is arranged. across, down: room between the edge and what is inside, on both sides; before,
-- after, top, bottom: on that side alone, where before is the side at which the person begins to read.
-- line: a border of one pixel, which takes up room. ring: a frame of two pixels that lies over the edge and takes up none.
-- least_w, most_w, least_h, most_h: how small and large it can be, all of it, with room and border. What is higher than most_h
-- scrolls in a group, a table, a plane, a dialog, a menu and a field of several lines, and is cut off in others.
-- spread: only for one_of: all that can be chosen is seen at once, each with a button. It can't depend on a condition, as it is
-- something else in a page.
-- weight: from 100 to 900, 400 is usual. align: "start", "center" or "end", where a line of text is; as the person reads,
-- whatever language the text is in.
-- selected: only for a field: what is behind selected text; nil: something made of its color and halo. selected_line: a line around that; in a page only above and below, as CSS allows no outline for selected text.
-- behind: over `fill`, a later one over the earlier. front: over what is inside, but within the border.
-- of: for things of which kind it is. Without it, a rule that nothing has yet where the style sheet of a page is made isn't in there, and what comes later with it has no look.
-- All of it: solid: from 0, not to be seen, to 1. turned: degrees, clockwise, around its middle. scaled: how many times as large.
-- These two take up the room that it would have otherwise. blend: how it's mixed with what is behind it, as
-- draw.list has it. cut: only what lies in this shape is seen, with shadows and border.
-- Any of these, and front, make it a group of its own: what blends in there sees only what is in there, and it lies over
-- what stands beside it.
--: Rule = { name = Optional(String), of = Optional(String), spread = Optional(Boolean), lay = Optional(lays.Lay), across = Optional(Number), down = Optional(Number), before = Optional(Number), after = Optional(Number), top = Optional(Number), bottom = Optional(Number), least_w = Optional(Number), most_w = Optional(Number), least_h = Optional(Number), most_h = Optional(Number), size = Optional(Number), weight = Optional(Number), color = Optional(Color), halo = Optional(Halo), selected = Optional(Color), selected_line = Optional(Color), align = Optional(String), fill = Optional(Color), line = Optional(Color), round = Optional(Number), ring = Optional(Color), behind = Optional(List(Layer)), front = Optional(List(Layer)), shadows = Optional(List(Shadow)), solid = Optional(Number), turned = Optional(Number), scaled = Optional(Number), blend = Optional(String), cut = Optional(Cut), when = Optional(List(When)) }

-- What a rule says while something is so; all that is named has to be. Of several that are met, a later one wins.
--   hovered, pressed, chosen: also if that is something inside of it. chosen: also that a check is on. active: the keys go
--   there; for what is pressed that is only shown if they came there by Tab, as in browsers, and for a group, table,
--   cell or check if they go to anything in it.
--   open: what it opens is open: the menu of a button, the submenu of an item, what can be chosen of a one_of, what unfolds.
--   That of a dialog isn't asked, as nothing else can be used then.
--   off: it does nothing at the moment. state: one of the program's own words, which the thing has in `states`; a check that
--   is partly on has "mixed".
--   within: something around it that has the rule of that name, or is of that kind, is so, instead of itself.
--   below, above: the page has less width than that, or at least that much. dark, still, no_hover: the person wants dark
--   colors, or less movement; there is no pointer that can be over something without pressing.
--   What the pointer and the keys do can't be asked of page and top, which are always there.
-- usual: not said by the look, but by M.focus.
--: When = { hovered = Optional(Boolean), pressed = Optional(Boolean), chosen = Optional(Boolean), active = Optional(Boolean), open = Optional(Boolean), off = Optional(Boolean), state = Optional(String), within = Optional(String), below = Optional(Number), above = Optional(Number), dark = Optional(Boolean), still = Optional(Boolean), no_hover = Optional(Boolean), usual = Optional(Boolean), lay = Optional(lays.Lay), across = Optional(Number), down = Optional(Number), before = Optional(Number), after = Optional(Number), top = Optional(Number), bottom = Optional(Number), least_w = Optional(Number), most_w = Optional(Number), least_h = Optional(Number), most_h = Optional(Number), size = Optional(Number), weight = Optional(Number), color = Optional(Color), halo = Optional(Halo), selected = Optional(Color), selected_line = Optional(Color), align = Optional(String), fill = Optional(Color), line = Optional(Color), round = Optional(Number), ring = Optional(Color), behind = Optional(List(Layer)), front = Optional(List(Layer)), shadows = Optional(List(Shadow)), solid = Optional(Number), turned = Optional(Number), scaled = Optional(Number), blend = Optional(String), cut = Optional(Cut) }

-- All rules of a look by name. Those named like a kind of ui.things (page, top, heading, text, link, button, field, check,
-- one_of, range, meter, picture, unfold, group, table, row, cell, plane, mark, dialog) hold for everything of that kind, and so do those for the
-- parts that some have: box, what is ticked of a check; summary, the line of an unfold that is always there;
-- menu, item and separator; draft, what somebody is drawing on a plane, which is M.DRAFT if the look says nothing of it. choices holds instead of one_of where that is `spread`.
--: Sheet = Map(String, Rule)

function M.color(name, value)
	--: is(name, String)
	--: is(value, Number)
	return { name = name, value = value }
end
--: is_function(M.color, { String, Number }, { Color })

local HEX = { "0", "1", "2", "3", "4", "5", "6", "7", "8", "9", "a", "b", "c", "d", "e", "f" } --: is(HEX, List(String))
local VALUES = {} --: is(VALUES, Map(String, Number))
for i, digit in ipairs(HEX) do VALUES[digit] = i - 1 end

-- As in CSS: "#20242b", or "#20242b80" for one that is seen through.
function M.hex(value)
	--: is(value, Number)
	local out, a = "#", math.floor(value / 2 ^ 24) % 256
	for _, byte in ipairs({ math.floor(value / 2 ^ 16) % 256, math.floor(value / 2 ^ 8) % 256, value % 256 }) do out = out .. (HEX[math.floor(byte / 16) + 1] or "") .. (HEX[byte % 16 + 1] or "") end
	return a == 255 and out or out .. (HEX[math.floor(a / 16) + 1] or "") .. (HEX[a % 16 + 1] or "")
end
--: is_function(M.hex, { Number }, { String })

-- The opaque color with these six digits.
function M.of_hex(digits)
	--: is(digits, String)
	local out = 255
	for digit in digits:gmatch("%x") do out = out * 16 + (VALUES[texts.fold(digit)] or 0) end
	return out
end
--: is_function(M.of_hex, { String }, { Number })

-- What M.hex gives, also with spaces around it or without "#"; nil: it isn't one.
function M.any_hex(text)
	--: is(text, String)
	local digits, clear = text:match("^%s*#?(%x%x%x%x%x%x)(%x%x)%s*$")
	if not digits then digits = text:match("^%s*#?(%x%x%x%x%x%x)%s*$") end
	if not digits then return nil end
	-- of_hex puts 255 before the digits, so the last byte is the one that was given.
	local a = clear and M.of_hex(clear) % 256 or 255
	return a * 2 ^ 24 + M.of_hex(digits) % 2 ^ 24
end
--: is_function(M.any_hex, { String }, { Optional(Number) })

-- The background of selected text of the color `ink`, and the color of a line around it, or nil for none. halo: the color around the letters: what is behind isn't known then, and the two can be recognized over anything (ui.highlight).
function M.selected(ink, halo)
	--: is(ink, Number); is(halo, Optional(Number))
	if not halo then return ink % 2 ^ 24 + 0x40 * 2 ^ 24, nil end
	local found = highlights.of(ink, halo, ink)
	return found.fill, found.edge
end
--: is_function(M.selected, { Number, Optional(Number) }, { Number, Optional(Number) })

M.INK, M.NONE = M.color("currentcolor", 0xff000000), M.color("transparent", 0)
-- Dark in light, so that it can be seen on any picture.
M.DRAFT = { name = "draft", ring = M.color("draft-line", 0xff000000), shadows = { { x = 0, y = 0, blur = 0, spread = 0.125, color = M.color("draft-around", 0xffffffff) } } }
--: is(M.DRAFT, Rule)

-- Puts what w says over what rule says.
local function put(rule, w)
	--: is(rule, Rule)
	--: is(w, When)
	rule.lay, rule.across, rule.down = w.lay or rule.lay, w.across or rule.across, w.down or rule.down
	-- One side was said for itself; both sides, said later, win over it.
	if w.across then rule.before, rule.after = nil, nil end
	if w.down then rule.top, rule.bottom = nil, nil end
	rule.before, rule.after = w.before or rule.before, w.after or rule.after
	rule.top, rule.bottom = w.top or rule.top, w.bottom or rule.bottom
	rule.least_w, rule.most_w = w.least_w or rule.least_w, w.most_w or rule.most_w
	rule.least_h, rule.most_h = w.least_h or rule.least_h, w.most_h or rule.most_h
	rule.size, rule.weight, rule.color, rule.align = w.size or rule.size, w.weight or rule.weight, w.color or rule.color, w.align or rule.align
	rule.halo, rule.selected, rule.selected_line = w.halo or rule.halo, w.selected or rule.selected, w.selected_line or rule.selected_line
	rule.fill, rule.line, rule.round, rule.ring = w.fill or rule.fill, w.line or rule.line, w.round or rule.round, w.ring or rule.ring
	rule.behind, rule.front, rule.shadows = w.behind or rule.behind, w.front or rule.front, w.shadows or rule.shadows
	rule.solid, rule.turned, rule.scaled = w.solid or rule.solid, w.turned or rule.turned, w.scaled or rule.scaled
	rule.blend, rule.cut = w.blend or rule.blend, w.cut or rule.cut
end

local function words(rule)
	--: is(rule, Rule)
	return { lay = rule.lay, across = rule.across, down = rule.down, before = rule.before, after = rule.after, top = rule.top,
		bottom = rule.bottom, least_w = rule.least_w, most_w = rule.most_w, least_h = rule.least_h, most_h = rule.most_h, size = rule.size,
		weight = rule.weight, color = rule.color, halo = rule.halo, selected = rule.selected, selected_line = rule.selected_line, align = rule.align, fill = rule.fill, line = rule.line, round = rule.round, ring = rule.ring,
		behind = rule.behind, front = rule.front, shadows = rule.shadows, solid = rule.solid, turned = rule.turned, scaled = rule.scaled,
		blend = rule.blend, cut = rule.cut }
end
--: is_function(words, { Rule }, { When })
M.words = words

function M.over(rule, other)
	--: is(rule, Optional(Rule))
	--: is(other, Optional(Rule))
	local out, all, parts = { name = other and other.name, of = other and other.of }, {}, {}
	--: is(out, Rule)
	--: is(all, List(When)); is(parts, List(Rule))
	if rule then parts[1] = rule end
	if other then parts[#parts + 1] = other end
	for _, one in ipairs(parts) do
		put(out, words(one))
		out.spread = one.spread or out.spread
		for _, w in ipairs(one.when or {}) do all[#all + 1] = w end
	end
	if #all > 0 then out.when = all end
	return out
end
--: is_function(M.over, { Optional(Rule), Optional(Rule) }, { Rule })

function M.now(rule, met)
	--: is(rule, Rule)
	--: is(met, Function({ Number }, { Boolean }))
	local out = {}
	--: is(out, Rule)
	put(out, words(rule))
	for i, w in ipairs(rule.when or {}) do
		if met(i) then put(out, w) end
	end
	return out
end
--: is_function(M.now, { Rule, Function({ Number }, { Boolean }) }, { Rule })

-- Who has the keys ------------------------------------------------------------------------------------

-- Those that the keys can go to.
local TAKES = { link = true, button = true, field = true, box = true, one_of = true, range = true, summary = true, item = true, row = true }
--: is(TAKES, Map(String, Boolean))

-- Whether it says anything that can be seen.
local function says(w)
	--: is(w, When)
	return (w.size or w.weight or w.color or w.halo or w.fill or w.line or w.ring or w.behind or w.front or w.shadows or w.solid or w.turned or w.scaled
		or w.blend or w.cut or w.across or w.down or w.before or w.after or w.top or w.bottom or w.least_w or w.least_h) ~= nil
end

-- Whether it says what is different when it is active, and nothing else has to be so.
local function shows(rule)
	--: is(rule, Optional(Rule))
	for _, w in ipairs(rule and rule.when or {}) do
		if w.active and not (w.within or w.hovered or w.pressed or w.chosen or w.open or w.off or w.state or w.below or w.above or w.dark or w.still or w.no_hover) then
			if says(w) then return true end
		end
	end
	return false
end

-- Who has the keys has to be seen (WCAG 2.2, 2.4.7), also when a look has forgotten it. Then it is a ring in the color of the
-- text, which can be seen on whatever the text can be read on. under, over: the rule of the kind and the one that lies over it.
-- at: before which condition of over this one belongs: those that say something for some cases only win over it.
--: Shown = { when = When, at = Number }
function M.focus(kind, under, over)
	--: is(kind, String)
	--: is(under, Optional(Rule))
	--: is(over, Optional(Rule))
	if not TAKES[kind] or shows(under) or shows(over) then return nil end
	local when, at = over and over.when or {}, nil
	--: is(at, Optional(Number))
	for i, w in ipairs(when) do
		if w.active and not w.within then at = at or i end
	end
	return { when = { active = true, usual = true, ring = M.INK }, at = at or #when + 1 }
end
--: is_function(M.focus, { String, Optional(Rule), Optional(Rule) }, { Optional(Shown) })

M.TAKES = TAKES

-- What can't be said ------------------------------------------------------------------------------------

local WHOLE = { page = true, top = true }
--: is(WHOLE, Map(String, Boolean))
-- In a page nothing can lie over what is in these.
local BARE = { page = true, top = true, field = true, box = true, one_of = true, range = true, meter = true, picture = true, summary = true, table = true, plane = true, mark = true, draft = true, separator = true }
--: is(BARE, Map(String, Boolean))

local function is_frame(layer)
	--: is(layer, Layer)
	return layer.kind == "picture" and filling.is_nine(layer.mode)
end
M.is_frame = is_frame

-- kind: as in a look, or "main" for the table that a page is about.
function M.check(kind, rule)
	--: is(kind, String)
	--: is(rule, Rule)
	local all, name = { words(rule) }, rule.name or kind
	--: is(all, List(When))
	for _, w in ipairs(rule.when or {}) do all[#all + 1] = w end
	local line, frame, front, most_h = false, false, false, false
	for _, w in ipairs(all) do
		if WHOLE[kind] and (w.solid or w.turned or w.scaled or w.blend or w.cut) then
			error(name .. ": what is always there is always all there; what is in it can be turned, scaled, blended, cut or let through", 0)
		end
		if kind == "main" and (w.behind or w.solid or w.turned or w.scaled or w.blend or w.cut) then
			error(name .. ": a table that the page is about is as long as all its rows, of which only those that are seen are known; what lies behind can be said of the page", 0)
		end
		if (kind == "menu" or kind == "choices") and w.lay and w.lay.kind == "places" then
			error(name .. ": all that is in it has the same name, so it can't have places", 0)
		end
		if (kind == "menu" or kind == "dialog") and w.lay and w.lay.kind == "tiles" then
			error(name .. ": it is as wide as what is in it, so how many columns there are would be a guess", 0)
		end
		if kind == "plane" and (w.lay or w.across or w.down or w.before or w.after or w.top or w.bottom) then
			error(name .. ": what is on a plane has its place there, up to the edge", 0)
		end
		if (kind == "mark" or kind == "draft") and (w.lay or w.least_w or w.most_w or w.least_h or w.most_h) then
			error(name .. ": it is as large as it is on its plane, and at most a text is in it", 0)
		end
		if kind == "draft" and (w.across or w.down or w.before or w.after or w.top or w.bottom) then
			error(name .. ": it is as large as it is on its plane, and there is nothing in it", 0)
		end
		if (kind == "mark" or kind == "draft") and not w.within and (w.active or w.open or w.off) then
			error(name .. ": the keys are never there; the row of a mark has them, or the plane", 0)
		end
		if kind == "page" and (w.shadows or w.line or w.ring or w.round) then
			error(name .. ": the page has no edge that could have a shadow, a line, a ring or round corners", 0)
		end
		for i, layer in ipairs(w.behind or {}) do
			if is_frame(layer) then
				frame = true
				if i < #(w.behind or {}) then error(name .. ": a frame is the last of what is behind", 0) end
				if kind == "page" then error(name .. ": the page has no edge that could have a frame", 0) end
			end
		end
		for _, layer in ipairs(w.front or {}) do
			if is_frame(layer) then error(name .. ": a frame lies behind", 0) end
		end
		line, front, most_h = line or w.line ~= nil, front or w.front ~= nil, most_h or w.most_h ~= nil
	end
	if frame and line then error(name .. ": a frame takes the place of the line", 0) end
	if front and BARE[kind] then error(name .. ": nothing can lie in front of a " .. kind, 0) end
	if front and most_h then error(name .. ": what scrolls or is cut off can't have anything in front of it", 0) end
end

function M.sheet(rules)
	--: is(rules, Sheet)
	for name, rule in pairs(rules) do
		rule.name = name
		for _, w in ipairs(rule.when or {}) do
			if WHOLE[w.within or name] and (w.hovered or w.pressed or w.active) then
				error(name .. ": whether the pointer or the keys are in " .. (w.within or name) .. " can't be asked", 0)
			end
		end
	end
	return rules
end
--: is_function(M.sheet, { Sheet }, { Sheet })

return M
