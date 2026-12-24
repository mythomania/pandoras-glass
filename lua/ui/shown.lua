-- Shows a description (ui.things) in a window, with the look that it names: the same that ui.page writes as HTML and CSS.
-- What a word of a look means is said twice, here and there, and tests/page_test.lua compares both.
--
--   shown.new({ person, kept, now_ms, page }) -> root, for ui.tree and ui.window. page(): the description; it is asked
--     again when something that it read has changed. kept: the one of this window.
local arrange = require("ui.arrange")
local bars = require("ui.bar")
local behaviors = require("ui.behaviors")
local elements = require("ui.elements")
local keeping = require("ui.kept")
local lays = require("ui.lays")
local layouts = require("text.layout")
local lists = require("ui.list")
local looks = require("ui.looks")
local menus = require("ui.menu")
local things = require("ui.things")
local tree = require("ui.tree")
local types = require("ui.lays.types")

local M = {}

local floor, max, min = math.floor, math.max, math.min

--: Options = { person = elements.Person, kept = keeping.Kept, now_ms = Function({}, { Number }), page = Function({}, { things.Page }) }

-- What is passed on to what is inside.
--: Ink = { size = Number, color = looks.Color, align = String }
-- What conditions ask about a thing, and about those around it. name: of the rule that it names itself. path: its name for
-- ui.state.
--: Near = { kind = String, name = Optional(String), path = String, chosen = Boolean, off = Boolean, states = Optional(List(String)), above = Optional(Near) }
--: Around = { ink = Ink, path = String, near = Optional(Near) }

-- A condition of a rule. fluid: it is only about the pointer and the focus and changes no size, so that the drawing can
-- see to it by itself, and nothing is described anew when the pointer moves.
--: Condition = { when = looks.When, fluid = Boolean }
--: Box = { names = List(String), arrange = elements.Arrange }
-- A rule with the conditions that are met. boxes: its arrangements, one for each row of names.
--: Now = { rule = looks.Rule, boxes = List(Box) }
-- nows: by the numbers of the conditions that are met, as bits.
--: Rules = { rule = looks.Rule, conditions = List(Condition), nows = Map(Number, Now) }
-- A rule as things of one kind wear it. plate: whether it can have anything behind it; boxed: whether it has any use for
-- a box; felt: whether it asks for the pointer.
--: Worn = { rules = Rules, name = Optional(String), plate = Boolean, boxed = Boolean, felt = Boolean, draw = elements.Draw }
-- A look, prepared. watched: the names of rules around that something inside asks about, and whether for the pointer.
--: Dress = { sheet = looks.Sheet, worn = Map(String, Map(looks.Rule, Worn)), watched = Map(String, Boolean) }

-- What is kept of a table from one description to the next. sign: what else its rows were made with.
--: Table = { el = things.Table, rule = looks.Rule, dress = Dress, ink = Ink, near = Optional(Near), sign = String, bar = bars.Bar, view = Function({ String }, { elements.Element }), thumb = Function({ String }, { elements.Element }), menu = menus.Menu, sheet = elements.Element, asked = Optional(String) }

-- How wide the scroll bar of a window is, and how small its thumb gets; logical pixels.
local BAR, THUMB = 14, 28

local NONE = {}
--: is(NONE, looks.Rule)
local NO_NAMES = {}
--: is(NO_NAMES, List(String))
local BLACK = looks.color("ink", 0xff000000)

local function bit(mask, i)
	--: is(mask, Number)
	--: is(i, Number)
	return floor(mask / 2 ^ (i - 1)) % 2 == 1
end

local function same_names(a, b)
	--: is(a, List(String))
	--: is(b, List(String))
	if #a ~= #b then return false end
	for i, name in ipairs(a) do
		if b[i] ~= name then return false end
	end
	return true
end

-- Color, seen through: how much of it is left, 0 to 1.
local function thin(color, part)
	--: is(color, looks.Color)
	--: is(part, Number)
	return floor(255 * part + 0.5) * 2 ^ 24 + color.value % 2 ^ 24
end

-- Of the thumb of a scroll bar. args: from and to, and the color of the text
local function draw_thumb(list, w, h, args, status)
	local from, to = args[1] or 0, args[2] or 1
	if to - from >= 1 then return end
	local y, size = bars.thumb(from, to, h, THUMB)
	list:round_rect(3, y, w - 6, size, 4, thin({ name = "", value = args[3] or 0 }, status.pressed and 0.6 or status.hovered and 0.45 or 0.3))
end
--: is(draw_thumb, elements.Draw)

-- Whether something other than what is painted behind it can change.
local function moves(w, rule)
	--: is(w, looks.When)
	--: is(rule, looks.Rule)
	return w.lay ~= nil or w.across ~= nil or w.down ~= nil or w.before ~= nil or w.after ~= nil or w.top ~= nil or w.bottom ~= nil
		or w.least_w ~= nil or w.most_w ~= nil or w.least_h ~= nil or w.size ~= nil or w.color ~= nil or w.align ~= nil
		-- A border takes up room, but another color of it doesn't.
		or w.line ~= nil and rule.line == nil
end

local function paints(w)
	--: is(w, looks.When)
	return w.fill ~= nil or w.line ~= nil or w.ring ~= nil
end

local function boxes(w)
	--: is(w, looks.When)
	return paints(w) or w.lay ~= nil or w.across ~= nil or w.down ~= nil or w.before ~= nil or w.after ~= nil or w.top ~= nil
		or w.bottom ~= nil or w.least_w ~= nil or w.most_w ~= nil or w.least_h ~= nil
end

local function now_of(rules, mask)
	--: is(rules, Rules)
	--: is(mask, Number)
	local known = rules.nows[mask]
	if known then return known end
	local now = { rule = looks.now(rules.rule, function(i) return bit(mask, i) end), boxes = {} }
	--: is(now, Now)
	rules.nows[mask] = now
	return now
end
--: is_function(now_of, { Rules, Number }, { Now })

-- own: how wide it is by itself, whatever is in it; nil for as wide as that.
--: Shape = { em = Number, rtl = Boolean, plate = Boolean, middle = Boolean, own = Optional(List(Number)) }

-- The arrangement of a thing with room, border and a plate behind it.
local function box_of(rule, names, o)
	--: is(rule, looks.Rule)
	--: is(names, List(String))
	--: is(o, Shape)
	local em, rtl, first, own = o.em, o.rtl, o.plate and 1 or 0, o.own
	local border = rule.line and 1 or 0
	local before, after = (rule.before or rule.across or 0) * em + border, (rule.after or rule.across or 0) * em + border
	local top, bottom = (rule.top or rule.down or 0) * em + border, (rule.bottom or rule.down or 0) * em + border
	local least_w, most_w, least_h = rule.least_w and rule.least_w * em or own and own[1] or 0, rule.most_w and rule.most_w * em or math.huge, (rule.least_h or 0) * em
	local left = rtl and after or before
	-- What stands alone in it needs none.
	local lay = rule.lay and #names > 0 and lays.of(rule.lay) or #names > 0 and lays.NONE or nil

	local function kids_of(children, w)
		--: is(children, elements.Items)
		--: is(w, Number)
		local owns = {}
		--: is(owns, List(Number))
		local kids = { count = children.count - first, names = names,
			widths = function(i)
				local a, b = children.at(first + i):widths()
				return a / em, b / em
			end,
			least = function(i)
				local a = children.at(first + i):least()
				return a and a / em
			end,
			height = function(i, wide)
				local got, h = children.at(first + i):measure(wide * em, nil)
				owns[i] = got
				return h / em
			end,
			put = function(i, x, y, wide, h)
				local child = children.at(first + i)
				if h then owns[i] = child:measure(wide * em, h * em) end
				child:put(left + (rtl and w - x * em - (owns[i] or 0) or x * em), top + y * em)
			end }
		--: is(kids, types.Kids)
		return kids
	end
	--: is_function(kids_of, { elements.Items, Number }, { types.Kids })

	local room = before + after
	local limits = { least = rule.least_w and (least_w - room) / em, most = rule.most_w and (most_w - room) / em }
	--: is(limits, types.Limits)
	local arrangement = {
		widths = function(children)
			local a, b = 0, 0
			if own then a, b = own[1] or 0, own[2] or 0 else
				if lay then
					a, b = lay.widths(kids_of(children, 0), limits)
					a, b = a * em, b * em
				elseif children.count > first then a, b = children.at(first + 1):widths() end
				a, b = a + before + after, b + before + after
			end
			a = max(least_w, min(most_w, a))
			return a, max(a, min(most_w, b))
		end,
		place = function(children, room)
			local w = max(least_w, min(most_w, room.w), before + after)
			local inside, high = max(0, w - before - after), max(room.h or 0, least_h)
			local inner, h = max(0, high - top - bottom), 0
			if lay then
				h = lay.place({ w = inside / em, h = inner > 0 and inner / em or nil }, kids_of(children, inside)) * em
			elseif children.count > first then
				local child = children.at(first + 1)
				local got, ch = child:measure(inside, not o.middle and room.h and inner or nil)
				child:put(rtl and left + inside - got or left, top + (o.middle and max(0, inner - ch) / 2 or 0))
				h = ch
			end
			high = max(high, h + top + bottom)
			if first == 1 then
				local plate = children.at(1)
				plate:measure(w, high)
				plate:put(0, 0)
			end
			return w, high
		end,
	}
	--: is(arrangement, elements.Arrange)
	return arrangement
end
--: is_function(box_of, { looks.Rule, List(String), Shape }, { elements.Arrange })

-- The view of a table with room around it, and the scroll bar at the edge. children: the plate if there is one, the view, the bar
local function around_table(rule, o)
	--: is(rule, looks.Rule)
	--: is(o, Shape)
	local em, border, first = o.em, rule.line and 1 or 0, o.plate and 1 or 0
	local before, after = (rule.before or rule.across or 0) * em + border, (rule.after or rule.across or 0) * em + border
	local top, bottom = (rule.top or rule.down or 0) * em + border, (rule.bottom or rule.down or 0) * em + border
	local arrangement = {
		widths = function() return BAR + before + after, BAR + before + after end,
		place = function(children, room)
			local all, h = room.w - BAR, room.h or 0
			local w = max((rule.least_w or 0) * em, rule.most_w and min(rule.most_w * em, all) or all)
			local view, bar, x = children.at(first + 1), children.at(first + 2), o.rtl and BAR + all - w or 0
			if first == 1 then
				children.at(1):measure(w, h)
				children.at(1):put(x, 0)
			end
			view:measure(max(0, w - before - after), max(0, h - top - bottom))
			view:put(x + (o.rtl and after or before), top)
			bar:measure(BAR, h)
			bar:put(o.rtl and 0 or all, 0)
			return room.w, h
		end,
	}
	--: is(arrangement, elements.Arrange)
	return arrangement
end
--: is_function(around_table, { looks.Rule, Shape }, { elements.Arrange })

local SPLIT, PLAIN = arrange.column(0, { 0, 1 }), arrange.behind(0, 0)

-- The kinds that say themselves how they are drawn while the pointer is over them, as nothing in them can be pressed.
local ALONE = { button = true, field = true, item = true }
--: is(ALONE, Map(String, Boolean))
-- Those that always show that the keys go there. A button only does if they came by Tab.
local ALWAYS = { field = true, row = true, item = true }
--: is(ALWAYS, Map(String, Boolean))
-- Those that can't have the focus themselves, but what is in them can.
local HOLDS = { group = true, table = true, cell = true }
--: is(HOLDS, Map(String, Boolean))

local function has(states, word)
	--: is(states, Optional(List(String)))
	--: is(word, String)
	for _, one in ipairs(states or NO_NAMES) do
		if one == word then return true end
	end
	return false
end

-- "ctrl+shift+z", as things say which keys they take.
local function pressed_keys(e)
	--: is(e, elements.Key)
	return (e.ctrl and "ctrl+" or "") .. (e.alt and "alt+" or "") .. (e.shift and "shift+" or "") .. (e.super and "super+" or "") .. (e.key or "")
end

-- The button that these keys press.
local function button_for(all, keys)
	--: is(all, List(things.Thing))
	--: is(keys, String)
	for _, el in ipairs(all) do
		if el.kind == "button" then
			for _, one in ipairs(el.keys or NO_NAMES) do
				if one == keys then return el end
			end
		elseif el.kind == "group" then
			local found = button_for(el.children, keys)
			if found then return found end
		else
			-- Nothing else takes keys that are pressed elsewhere.
		end
	end
	return nil
end
--: is_function(button_for, { List(things.Thing), String }, { Optional(things.Button) })

function M.new(o)
	--: is(o, Options)
	local person, state, rtl = o.person, o.kept:state(), o.person.rtl
	-- Lengths of looks are in heights of the person's text.
	local em = person.style(16).size
	local dresses, inks, styles, tables, fills, beside = {}, {}, {}, {}, {}, {}
	--: is(dresses, Map(looks.Sheet, Dress))
	--: is(inks, Map(String, Ink))
	--: is(styles, Map(String, layouts.Wanted))
	--: is(tables, Map(String, Table))
	--: is(fills, Map(lays.Lay, elements.Fill))
	--: is(beside, Map(looks.Rule, elements.Arrange))

	-- The same one for the same values, as others tell by that whether it is another.
	local function ink_of(size, color, align)
		--: is(size, Number)
		--: is(color, looks.Color)
		--: is(align, String)
		local name = size .. " " .. color.value .. " " .. align
		local ink = inks[name] or { size = size, color = color, align = align }
		--: is(ink, Ink)
		inks[name] = ink
		return ink
	end
	--: is_function(ink_of, { Number, looks.Color, String }, { Ink })

	local function ink_in(ink, rule)
		--: is(ink, Ink)
		--: is(rule, looks.Rule)
		if not rule.size and not rule.color and not rule.align then return ink end
		return ink_of(rule.size or ink.size, rule.color or ink.color, rule.align or ink.align)
	end
	--: is_function(ink_in, { Ink, looks.Rule }, { Ink })

	-- At which edge lines begin is a matter of the page and not of the language that a text is in.
	local function style_of(ink)
		--: is(ink, Ink)
		local align = ink.align == "center" and "center" or (ink.align == "end") == rtl and "left" or "right"
		local name = ink.size .. " " .. align
		local known = styles[name]
		if known then return known end
		local base = person.style(ink.size * 16)
		local style = { fonts = base.fonts, size = base.size, align = align, direction = base.direction, language = base.language }
		--: is(style, layouts.Wanted)
		styles[name] = style
		return style
	end
	--: is_function(style_of, { Ink }, { layouts.Wanted })

	local function dress_of(sheet)
		--: is(sheet, looks.Sheet)
		local known = dresses[sheet]
		if known then return known end
		local watched, worn = {}, {}
		--: is(watched, Map(String, Boolean))
		--: is(worn, Map(String, Map(looks.Rule, Worn)))
		for _, rule in pairs(looks.sheet(sheet)) do
			for _, w in ipairs(rule.when or {}) do
				if w.within then watched[w.within] = watched[w.within] or w.hovered or w.pressed or false end
			end
		end
		local dress = { sheet = sheet, watched = watched, worn = worn }
		--: is(dress, Dress)
		dresses[sheet] = dress
		return dress
	end
	--: is_function(dress_of, { looks.Sheet }, { Dress })

	-- look: the rule that lies over that of the kind.
	local function wear(dress, kind, look)
		--: is(dress, Dress)
		--: is(kind, String)
		--: is(look, Optional(looks.Rule))
		local by = dress.worn[kind] or {}
		--: is(by, Map(looks.Rule, Worn))
		dress.worn[kind] = by
		local known = by[look or NONE]
		if known then return known end
		local rule = looks.over(dress.sheet[kind], look)
		local conditions, name = {}, look and look.name or dress.sheet[kind] and kind
		--: is(conditions, List(Condition))
		local plain = looks.words(rule)
		local plate, boxed = paints(plain), boxes(plain)
		local felt = dress.watched[name or kind] == true or dress.watched[kind] == true
		for i, w in ipairs(rule.when or {}) do
			local pointer, alone = w.hovered or w.pressed, ALONE[kind] == true
			-- A drawing isn't told of what is inside.
			local fluid = not w.within and not (w.active and HOLDS[kind]) and (pointer and alone or w.active and not pointer) and (not w.active or ALWAYS[kind] or alone) and not moves(w, rule)
			conditions[i] = { when = w, fluid = fluid or false }
			plate, boxed = plate or paints(w), boxed or boxes(w)
			if pointer and not w.within then felt = true end
		end
		local always = ALWAYS[kind] == true
		local rules = { rule = rule, conditions = conditions, nows = {} }
		--: is(rules, Rules)
		-- args: the conditions that are met, and the fluid ones that may be
		local function draw(list, w, h, args, status)
			local mask, may = args[1] or 0, args[2] or 0
			if may > 0 then
				for i, c in ipairs(conditions) do
					local when = c.when
					if bit(may, i) and (not when.hovered or status.hovered) and (not when.pressed or status.pressed)
						and (not when.active or status.focused and (always or status.by_key)) then
						mask = mask + 2 ^ (i - 1)
					end
				end
			end
			local r = now_of(rules, mask).rule
			local round = (r.round or 0) * em
			if r.fill or r.line then
				list:round_rect(0, 0, w, h, round, r.fill and r.fill.value or 0, r.line and 1 or 0, r.line and r.line.value or 0)
			end
			if r.ring then list:round_rect(0, 0, w, h, round, 0, 2, r.ring.value) end
		end
		--: is(draw, elements.Draw)
		local worn = { rules = rules, name = name, plate = plate, boxed = boxed, felt = felt, draw = draw }
		--: is(worn, Worn)
		by[look or NONE] = worn
		return worn
	end
	--: is_function(wear, { Dress, String, Optional(looks.Rule) }, { Worn })

	-- Whether what w asks about the thing itself or one around it is so. pointer: whether to ask for the pointer and the
	-- focus, too.
	local function so_of(w, on, pointer)
		--: is(w, looks.When)
		--: is(on, Near)
		--: is(pointer, Boolean)
		if w.chosen and not on.chosen or w.off and not on.off or w.state and not has(on.states, w.state) then return false end
		if not pointer then return true end
		if w.hovered and not state:hovered(on.path) or w.pressed and not state:pressed(on.path) then return false end
		if not w.active then return true end
		if HOLDS[on.kind] then return state:holds(on.path) end
		local active, by_key = state:active(on.path)
		return active and (by_key or ALWAYS[on.kind] == true)
	end
	local function so(w, near, pointer)
		--: is(w, looks.When)
		--: is(near, Near)
		--: is(pointer, Boolean)
		if w.below and not state:below(w.below * em) or w.above and state:below(w.above * em) or w.dark and not person.dark
			or w.still and not person.still or w.no_hover and not person.no_hover then return false end
		if not w.within then return so_of(w, near, pointer) end
		local above, met = near.above, false
		while above and not met do
			met = (above.name == w.within or above.kind == w.within) and so_of(w, above, pointer)
			above = above.above
		end
		return met
	end

	-- Which conditions are met, and which fluid ones may be, as bits.
	local function met(worn, near)
		--: is(worn, Worn)
		--: is(near, Near)
		local mask, may = 0, 0
		for i, c in ipairs(worn.rules.conditions) do
			if so(c.when, near, not c.fluid) then
				if c.fluid then may = may + 2 ^ (i - 1) else mask = mask + 2 ^ (i - 1) end
			end
		end
		return mask, may
	end
	--: is_function(met, { Worn, Near }, { Number, Number })

	-- One element around children, with all that worn says about a box. own: widths of its own, for fields.
	--: Dressed = { key = Optional(String), is = Optional(elements.Is), names = List(String), children = List(elements.Element), middle = Boolean, one = Boolean, own = Optional(List(Number)), above = Optional(elements.Above) }
	local function box(worn, mask, may, d)
		--: is(worn, Worn)
		--: is(mask, Number)
		--: is(may, Number)
		--: is(d, Dressed)
		local now, made = now_of(worn.rules, mask), nil
		--: is(made, Optional(elements.Arrange))
		for _, one in ipairs(now.boxes) do
			if same_names(one.names, d.names) then made = one.arrange end
		end
		if not made then
			made = box_of(now.rule, d.names, { em = em, rtl = rtl, plate = worn.plate, middle = d.middle, own = d.own })
			now.boxes[#now.boxes + 1] = { names = d.names, arrange = made }
		end
		local children = d.children
		if worn.plate then
			table.insert(children, 1, { kind = "drawing", w = 0, h = 0, draw = worn.draw, args = { mask, may } })
		end
		return { kind = "group", key = d.key, is = d.is, arrange = made, children = children, one = d.one, felt = worn.felt,
			above = d.above, least = now.rule.least_w and now.rule.least_w * em or d.own and d.own[1] }
	end
	--: is_function(box, { Worn, Number, Number, Dressed }, { elements.Element })

	local function text_in(words, ink, key, is)
		--: is(words, String)
		--: is(ink, Ink)
		--: is(key, Optional(String))
		--: is(is, Optional(elements.Is))
		return { kind = "text", key = key, is = is, text = words, style = style_of(ink), color = ink.color.value, wide = true }
	end
	--: is_function(text_in, { String, Ink, Optional(String), Optional(elements.Is) }, { elements.Element })

	-- A thing's own mark for conditions.
	local function near_of(kind, look, around, path, off, states)
		--: is(kind, String)
		--: is(look, Optional(looks.Rule))
		--: is(around, Around)
		--: is(path, String)
		--: is(off, Optional(Boolean))
		--: is(states, Optional(List(String)))
		return { kind = kind, name = look and look.name, path = path, chosen = false, off = off or false, states = states, above = around.near }
	end
	--: is_function(near_of, { String, Optional(looks.Rule), Around, String, Optional(Boolean), Optional(List(String)) }, { Near })

	-- A text with what its rule says about a box, if it says anything of that.
	local function words_of(dress, around, kind, look, states, key, words, is)
		--: is(dress, Dress)
		--: is(around, Around)
		--: is(kind, String)
		--: is(look, Optional(looks.Rule))
		--: is(states, Optional(List(String)))
		--: is(key, String)
		--: is(words, String)
		--: is(is, Optional(elements.Is))
		local worn = wear(dress, kind, look)
		local mask, may = 0, 0
		if #worn.rules.conditions > 0 then
			mask, may = met(worn, near_of(kind, look, around, around.path .. "/" .. tree.step(key), false, states))
		end
		local ink = ink_in(around.ink, now_of(worn.rules, mask).rule)
		if not worn.boxed and not worn.felt then return text_in(words, ink, key, is) end
		return box(worn, mask, may, { key = key, is = is, names = NO_NAMES, children = { text_in(words, ink, nil, nil) }, middle = false,
			one = false, own = nil })
	end
	--: is_function(words_of, { Dress, Around, String, Optional(looks.Rule), Optional(List(String)), String, String, Optional(elements.Is) }, { elements.Element })

	local function field_of(dress, around, el)
		--: is(dress, Dress)
		--: is(around, Around)
		--: is(el, things.Field)
		local worn, path = wear(dress, "field", el.look), around.path .. "/" .. tree.step(el.key) .. "/field"
		local mask, may = met(worn, near_of("field", el.look, around, path, false, el.states))
		local ink, field = ink_in(around.ink, now_of(worn.rules, mask).rule), el.field
		local style = style_of(ink)
		field:wear(style)
		return box(worn, mask, may, { key = el.key, is = nil, names = NO_NAMES, middle = true, one = true,
			own = { style.size * 3, style.size * 12 }, children = { { kind = "text", key = "field", text = field.editor.text, style = style,
				color = ink.color.value, editor = field.editor, stamp = field:shown(), selection = thin(ink.color, 0.25), caret = ink.color.value,
				is = behaviors.edit({ name = el.label, field = field, done = el.done }) } } })
	end
	--: is_function(field_of, { Dress, Around, things.Field }, { elements.Element })

	-- What a table shows of one thing.
	local function cell_of(dress, around, cell, role)
		--: is(dress, Dress)
		--: is(around, Around)
		--: is(cell, things.Cell)
		--: is(role, String)
		local name, field = cell.look.name or "", cell.field
		if not field then
			local words = cell.text or ""
			return words_of(dress, around, "cell", cell.look, cell.states, name, words, { role = role, name = words })
		end
		local worn, path = wear(dress, "cell", cell.look), around.path .. "/" .. tree.step(name)
		local near = near_of("cell", cell.look, around, path, false, cell.states)
		local mask, may = met(worn, near)
		local inside = field_of(dress, { ink = ink_in(around.ink, now_of(worn.rules, mask).rule), path = path, near = near }, field)
		if not worn.boxed and not worn.felt then
			return { kind = "group", key = name, is = { role = role }, arrange = PLAIN, children = { inside } }
		end
		return box(worn, mask, may, { key = name, is = { role = role }, names = NO_NAMES, children = { inside }, middle = false, one = false, own = nil })
	end
	--: is_function(cell_of, { Dress, Around, things.Cell, String }, { elements.Element })

	local function row_of(kept, id)
		--: is(kept, Table)
		--: is(id, String)
		local el, dress = kept.el, kept.dress
		local list, states, path = el.list, el.row_states, "/" .. tree.step(el.key) .. "/" .. tree.step(el.shows or "rows") .. "/" .. tree.step(id)
		local worn = wear(dress, "row", el.row_look)
		local near = { kind = "row", name = el.row_look and el.row_look.name, path = path, chosen = list ~= nil and list.o.choice:has(id), off = false,
			states = states and states(id), above = kept.near }
		--: is(near, Near)
		local mask, may = met(worn, near)
		local around, children, names = { ink = ink_in(kept.ink, now_of(worn.rules, mask).rule), path = path, near = near }, {}, {}
		--: is(around, Around)
		--: is(children, List(elements.Element))
		--: is(names, List(String))
		for i, cell in ipairs(el.row(id)) do
			children[i], names[i] = cell_of(dress, around, cell, list and "gridcell" or "cell"), cell.look.name or ""
		end
		local is = list and list:row(id) or { role = "row", name = el.source.name(id) }
		--: is(is, elements.Is)
		if list and el.menu then
			local choice, menu = list.o.choice, kept.menu
			is.context = function(p)
				-- As file managers do: beside what is chosen, it is about the one under the pointer.
				if not choice:has(id) then choice:only({ id }) end
				kept.asked = id
				menu:show_at(p.x, p.y)
			end
			if menu:opened() and kept.asked == id then children[#children + 1] = kept.sheet end
		end
		return box(worn, mask, may, { key = nil, is = is, names = names, children = children, middle = false, one = false, own = nil })
	end
	--: is_function(row_of, { Table, String }, { elements.Element })

	-- The menu of a table, above everything else; a press beside it only closes it.
	local function menu_of(dress, ink, menu)
		--: is(dress, Dress)
		--: is(ink, Ink)
		--: is(menu, menus.Menu)
		local function item(key)
			for _, one in ipairs(menu.items()) do
				if one.key == key then
					local worn = wear(dress, "item", nil)
					local mask, may = met(worn, { kind = "item", name = nil, path = "", chosen = false, off = one.disabled or false, states = nil, above = nil })
					return box(worn, mask, may, { key = nil, is = menu:item(one), names = NO_NAMES, middle = true, one = false, own = nil,
						children = { text_in(one.name, ink_in(ink, now_of(worn.rules, mask).rule), nil, nil) } })
				end
			end
			return text_in("", ink, nil, nil)
		end
		--: is_function(item, { String }, { elements.Element })
		local function away()
			menu:hide()
			return false
		end
		return elements.part("menu", function()
			local _, x, y = menu:opened()
			local items, names, worn = {}, {}, wear(dress, "menu", nil)
			--: is(items, List(elements.Element))
			--: is(names, List(String))
			for i, one in ipairs(menu.items()) do items[i], names[i] = elements.part(one.key, item, one.key), one.key end
			local mask, may = met(worn, { kind = "menu", name = nil, path = "", chosen = false, off = false, states = nil, above = nil })
			return box(worn, mask, may, { key = "menu", is = menu:is(), names = names, children = items, middle = false, one = false, own = nil,
				above = { put = arrange.at(x or 0, y or 0), away = away } })
		end)
	end
	--: is_function(menu_of, { Dress, Ink, menus.Menu }, { elements.Element })

	local function fill_of(lay)
		--: is(lay, Optional(lays.Lay))
		if not lay then return arrange.lines end
		local known = fills[lay]
		if known then return known end
		local fill = nil
		--: is(fill, Optional(elements.Fill))
		if lay.kind == "tiles" then fill = arrange.grid(lay.least * em, (lay.gap or 0) * em)
		elseif lay.kind == "down" then fill = arrange.grid(nil, (lay.gap or 0) * em)
		else error("the lines of a table can be arranged as down or tiles, not as " .. lay.kind, 0) end
		fills[lay] = fill
		return fill
	end
	--: is_function(fill_of, { Optional(lays.Lay) }, { elements.Fill })

	-- All that rows are made with beyond what they read: what is so of those around them.
	local function sign_of(near)
		--: is(near, Optional(Near))
		local sign = ""
		while near do
			sign = sign .. near.kind .. " " .. (near.name or "") .. (near.off and " off" or "") .. " " .. table.concat(near.states or NO_NAMES, " ") .. "/"
			near = near.above
		end
		return sign
	end

	local function table_of(dress, around, el)
		--: is(dress, Dress)
		--: is(around, Around)
		--: is(el, things.Table)
		local worn, path = wear(dress, "table", el.look), "/" .. tree.step(el.key)
		local near = near_of("table", el.look, around, path, false, el.states)
		local mask, may = met(worn, near)
		local rule, ink = now_of(worn.rules, mask).rule, around.ink
		ink = ink_in(ink, rule)
		local sign, kept = sign_of(near), tables[el.key]
		if not kept or kept.el.row ~= el.row or kept.el.row_look ~= el.row_look or kept.el.list ~= el.list or kept.dress ~= dress or kept.ink ~= ink
			or kept.sign ~= sign or kept.el.shows ~= el.shows or kept.el.source ~= el.source or kept.rule ~= rule then
			local bar, menu = kept and kept.bar or bars.new(), kept and kept.menu or menus.new({ name = el.name, now_ms = o.now_ms, rtl = rtl, items = function()
				local items, now = {}, tables[el.key]
				--: is(items, List(menus.Item))
				local buttons = now and now.el.menu
				for i, one in ipairs(buttons and buttons() or {}) do items[i] = { key = one.key, name = one.text, run = one.press, disabled = one.off } end
				return items
			end })
			local function item(id)
				local now = tables[el.key]
				return now and row_of(now, id) or text_in("", ink, nil, nil)
			end
			--: is_function(item, { String }, { elements.Element })
			-- A part, as another song that is active changes nothing else on the page.
			local list, fill = el.list, fill_of(rule.lay)
			local function view()
				return { kind = "view", key = el.shows or "rows", source = el.source, item = item, fill = fill, bar = bar,
					is = list and list:grid() or { role = "table", name = el.name } }
			end
			--: is_function(view, { String }, { elements.Element })
			local function thumb()
				local from, to = bar:shows()
				return { kind = "drawing", draw = draw_thumb, args = { from, to, ink.color.value }, w = BAR, h = 0,
					is = behaviors.scroll_bar({ name = el.name, bar = bar, least = THUMB, track = function(at)
						bar:go(at)
						return true
					end }) }
			end
			--: is_function(thumb, { String }, { elements.Element })
			local new = { el = el, rule = rule, dress = dress, ink = ink, near = near, sign = sign, bar = bar, menu = menu, view = view, thumb = thumb,
				sheet = menu_of(dress, ink, menu), asked = kept and kept.asked }
			--: is(new, Table)
			tables[el.key] = new
			kept = new
		end
		kept.el, kept.near = el, near
		local arranged = beside[rule] or around_table(rule, { em = em, rtl = rtl, plate = worn.plate, middle = false, own = nil })
		beside[rule] = arranged
		local children = { { kind = "part", make = kept.view, given = "" }, elements.part("bar", kept.thumb) }
		--: is(children, List(elements.Element))
		if worn.plate then table.insert(children, 1, { kind = "drawing", w = 0, h = 0, draw = worn.draw, args = { mask, may } }) end
		return { kind = "group", key = el.key, arrange = arranged, children = children, felt = worn.felt }
	end
	--: is_function(table_of, { Dress, Around, things.Table }, { elements.Element })

	local thing

	-- Things, arranged as the rule of what is around them says.
	local function all_of(dress, around, kind, el)
		--: is(dress, Dress)
		--: is(around, Around)
		--: is(kind, String)
		--: is(el, things.Group)
		local worn, path = wear(dress, kind, el.look), around.path .. (el.key ~= "" and "/" .. tree.step(el.key) or "")
		local near = near_of(kind, el.look, around, path, false, el.states)
		local mask, may = met(worn, near)
		local children, names, inside = {}, {}, { ink = ink_in(around.ink, now_of(worn.rules, mask).rule), path = path, near = near }
		--: is(children, List(elements.Element))
		--: is(names, List(String))
		--: is(inside, Around)
		for i, child in ipairs(el.children) do
			children[i], names[i] = thing(dress, inside, child), child.look and child.look.name or child.kind
		end
		return box(worn, mask, may, { key = el.key ~= "" and el.key or nil, is = el.label and { role = "group", name = el.label } or nil, names = names,
			children = children, middle = false, one = false, own = nil })
	end
	--: is_function(all_of, { Dress, Around, String, things.Group }, { elements.Element })

	function thing(dress, around, el)
		--: is(dress, Dress)
		--: is(around, Around)
		--: is(el, things.Thing)
		if el.kind == "heading" then
			return words_of(dress, around, "heading", el.look, el.states, el.key, el.text, { role = "heading", name = el.text })
		elseif el.kind == "text" then
			return words_of(dress, around, "text", el.look, el.states, el.key, el.text, nil)
		elseif el.kind == "button" then
			local worn = wear(dress, "button", el.look)
			local mask, may = met(worn, near_of("button", el.look, around, around.path .. "/" .. tree.step(el.key), el.off, el.states))
			return box(worn, mask, may, { key = el.key, names = NO_NAMES, middle = true, one = false, own = nil,
				is = behaviors.button({ name = el.label or el.text, press = el.press, disabled = el.off }),
				children = { text_in(el.text, ink_in(around.ink, now_of(worn.rules, mask).rule), nil, nil) } })
		elseif el.kind == "field" then
			return field_of(dress, around, el)
		elseif el.kind == "group" then
			return all_of(dress, around, "group", el)
		else
			error("a table can be as long as it likes, so it has to be the page's main", 0)
		end
	end
	--: is_function(thing, { Dress, Around, things.Thing }, { elements.Element })

	-- What the page is and looks like, for what is in it.
	-- path: of the elements around what is in it.
	local function page_now(path)
		--: is(path, String)
		local page = o.page()
		local dress = dress_of(page.look)
		local worn = wear(dress, "page", nil)
		local near = { kind = "page", name = nil, path = "", chosen = false, off = false, states = nil, above = nil }
		--: is(near, Near)
		local mask, may = met(worn, near)
		local around = { ink = ink_in(ink_of(1, BLACK, "start"), now_of(worn.rules, mask).rule), path = path, near = near }
		--: is(around, Around)
		return { page = page, dress = dress, worn = worn, mask = mask, may = may, around = around }
	end

	-- A main that isn't a table scrolls as a whole, so it is the only item of a view.
	local ONE = { count = function() return 1 end, key_at = function() return "all" end, index_of = function(key) return 1, key == "all" end,
		name = function() return "" end }
	--: is(ONE, elements.Source)
	local bar = bars.new()
	local function main_of()
		local p = page_now("/main/all/all")
		return thing(p.dress, p.around, p.page.main)
	end
	--: is_function(main_of, { String }, { elements.Element })
	local function main_thumb()
		local p, from, to = page_now(""), bar:shows()
		return { kind = "drawing", draw = draw_thumb, args = { from, to, p.around.ink.color.value }, w = BAR, h = 0,
			is = behaviors.scroll_bar({ name = p.page.title, bar = bar, least = THUMB, track = function(at)
				bar:go(at)
				return true
			end }) }
	end
	--: is_function(main_thumb, { String }, { elements.Element })
	local MAIN = around_table(NONE, { em = em, rtl = rtl, plate = false, middle = false, own = nil })

	return function()
		local p = page_now("")
		local page, dress, main = p.page, p.dress, p.page.main
		local children = { all_of(dress, p.around, "top", { kind = "group", key = "", children = page.top }) }
		--: is(children, List(elements.Element))
		if main.kind == "table" then children[2] = table_of(dress, p.around, main) else
			children[2] = { kind = "group", key = "main", arrange = MAIN, children = {
				{ kind = "view", key = "all", source = ONE, item = main_of, fill = arrange.lines, bar = bar },
				elements.part("bar", main_thumb),
			} }
		end
		return box(p.worn, p.mask, p.may, { key = nil, names = NO_NAMES, middle = false, one = false, own = nil,
			children = { { kind = "group", arrange = SPLIT, children = children } },
			is = { role = "group", name = page.title, key = function(e)
				local keys = pressed_keys(e)
				local found = button_for(page.top, keys) or button_for({ main }, keys)
				if not found then return false end
				if not found.off and not e.again then found.press() end
				return true
			end } })
	end
end
--: is_function(M.new, { Options }, { Function({ String }, { elements.Element }) })

return M
