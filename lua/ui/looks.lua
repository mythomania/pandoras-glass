-- How things look and are arranged, as data. The window computes with it (ui.shown), the page gets a style sheet from it
-- (ui.page).
--
--   looks.color("ink", 0xff20242b) -> color; a page knows it by its name
--   looks.sheet({ song = rule }) -> the same, whose rules now know what they are called
--   looks.over(rule, other) -> the rule that holds if other lies over rule; either can be nil
--   looks.words(rule) -> the same without its name and conditions, as if it stood in a condition
--   looks.now(rule, met) -> the rule without conditions; met: whether the condition of that number is met
--
-- A rule that is named like a kind holds for all things of that kind. The one that a thing names lies over it.
-- Lengths are in heights of the person's text: 1 is 16 pixels at the usual size. What concerns text (size, color, align)
-- holds for all that is inside, too, until something there says its own; nothing else is passed on.
local lays = require("ui.lays")

local M = {}

--: Color = { name = String, value = Number }

-- lay: how what is inside is arranged. across, down: room between the edge and what is inside, on both sides; before,
-- after, top, bottom: on that side alone, where before is the side at which the person begins to read.
-- line: a border of one pixel, which takes up room. ring: a frame of two pixels that lies over the edge and takes up none.
-- least_w, most_w, least_h: how small and large it can be, all of it, with room and border.
-- align: "start", "center" or "end", where a line of text is; as the person reads, whatever language the text is in.
--: Rule = { name = Optional(String), lay = Optional(lays.Lay), across = Optional(Number), down = Optional(Number), before = Optional(Number), after = Optional(Number), top = Optional(Number), bottom = Optional(Number), least_w = Optional(Number), most_w = Optional(Number), least_h = Optional(Number), size = Optional(Number), color = Optional(Color), align = Optional(String), fill = Optional(Color), line = Optional(Color), round = Optional(Number), ring = Optional(Color), when = Optional(List(When)) }

-- What a rule says while something is so; all that is named has to be. Of several that are met, a later one wins.
--   hovered, pressed, chosen: also if that is something inside of it. active: the keys go there; for a button that is only
--   shown if they came there by Tab, as in browsers, and for a group, table or cell if they go to anything in it.
--   off: it does nothing at the moment. state: one of the program's own words, which the thing has in `states`.
--   within: something around it that has the rule of that name, or is of that kind, is so, instead of itself.
--   below, above: the window is narrower than that, or at least that wide. dark, still, no_hover: the person wants dark
--   colors, or less movement; there is no pointer that can be over something without pressing.
--   What the pointer and the keys do can't be asked of page and top, which are always there.
--: When = { hovered = Optional(Boolean), pressed = Optional(Boolean), chosen = Optional(Boolean), active = Optional(Boolean), off = Optional(Boolean), state = Optional(String), within = Optional(String), below = Optional(Number), above = Optional(Number), dark = Optional(Boolean), still = Optional(Boolean), no_hover = Optional(Boolean), lay = Optional(lays.Lay), across = Optional(Number), down = Optional(Number), before = Optional(Number), after = Optional(Number), top = Optional(Number), bottom = Optional(Number), least_w = Optional(Number), most_w = Optional(Number), least_h = Optional(Number), size = Optional(Number), color = Optional(Color), align = Optional(String), fill = Optional(Color), line = Optional(Color), round = Optional(Number), ring = Optional(Color) }

-- All rules of a look by name. Those named like a kind of ui.things (page, top, heading, text, button, field, group, table, row,
-- cell), or menu and item, hold for everything of that kind.
--: Sheet = Map(String, Rule)

function M.color(name, value)
	--: is(name, String)
	--: is(value, Number)
	return { name = name, value = value }
end
--: is_function(M.color, { String, Number }, { Color })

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
	rule.least_w, rule.most_w, rule.least_h = w.least_w or rule.least_w, w.most_w or rule.most_w, w.least_h or rule.least_h
	rule.size, rule.color, rule.align = w.size or rule.size, w.color or rule.color, w.align or rule.align
	rule.fill, rule.line, rule.round, rule.ring = w.fill or rule.fill, w.line or rule.line, w.round or rule.round, w.ring or rule.ring
end

local function words(rule)
	--: is(rule, Rule)
	return { lay = rule.lay, across = rule.across, down = rule.down, before = rule.before, after = rule.after, top = rule.top,
		bottom = rule.bottom, least_w = rule.least_w, most_w = rule.most_w, least_h = rule.least_h, size = rule.size, color = rule.color,
		align = rule.align, fill = rule.fill, line = rule.line, round = rule.round, ring = rule.ring }
end
--: is_function(words, { Rule }, { When })
M.words = words

function M.over(rule, other)
	--: is(rule, Optional(Rule))
	--: is(other, Optional(Rule))
	local out, all = { name = other and other.name }, {}
	--: is(out, Rule)
	--: is(all, List(When))
	for _, one in ipairs({ rule or out, other or out }) do
		if one ~= out then
			put(out, words(one))
			for _, w in ipairs(one.when or {}) do all[#all + 1] = w end
		end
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

local WHOLE = { page = true, top = true }
--: is(WHOLE, Map(String, Boolean))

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
