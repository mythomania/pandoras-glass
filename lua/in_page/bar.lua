-- The bar at the top of a window in a page: the path, what is said about the thing, and the buttons. On the desktop these are beside the window (everything.presentation's controls). There is no room beside one in a page, and a finger can't point at something without pressing it.
--
--   bar.with_rules(sheet, seen) -> the look of a view, with rules for the bar above it. The same one for the same sheet
--   bar.changes(difference, go, rule) -> the group that shows what was changed in a text. go(line): shows this line of the text, counted from 1
--   bar.new(picture_of) -> a Bar. picture_of: in_page.parts'
--     bar.of(options) -> group: the bar. panels: those of its choosers. Options:
--       tabs_above: the strip of a window's tabs (the control "tabs") is the first line, and not the last. title: the name if no control has one. above: the things that it's in, with links to them, the outermost first
--       opened: the id of the chooser whose panel is open, or nil. open_chooser(id): another one; nil: none. close(): closes the window; nil: it has no button for that. menu(): what its menu has now
--     bar.pictures(name) -> a picture that the bar uses, or nil
--   bar.BUTTONS: the key of the row of buttons, of which those that don't fit are left out
local choosers = require("ui.chooser")
local code_colors = require("ui.code_colors")
local controls = require("ui.control")
local looks = require("ui.looks")
local markings = require("ui.marking")
local paints = require("draw.paint")
local parts = require("in_page.parts")
local presentations = require("everything.presentation")
local seens = require("everything.seen")
local signs = require("ui.signs")
local texts = require("unicode.texts")
local things = require("ui.things")
local toolbars = require("ui.toolbar")

-- The class that in_page.playing_here looks for, and ui.styles draws.
local LEVELS = "bar_levels"
local weak = require("web.weak")

local M = {}
M.BUTTONS = "buttons"

--: local Difference = parts.Difference
--: local Rule = Function({ String }, { Optional(looks.Rule) })
--: Options = { tabs_above = Boolean, title = String, above = List(parts.Above), controls = List(presentations.Control), seen = seens.Seen, rule = Rule, opened = Optional(String), open_chooser = Function({ Optional(String) }, {}), close = Optional(Function({}, {})), menu = Function({}, { List(things.Item) }) }
--: local PictureOf = Function({ String, Number, Number }, { paints.Image })
--: Made = { group = things.Group, panels = List(things.Dialog) }
--: Bar = { of = Function({ Options }, { Made }), pictures = Function({ String }, { Optional(paints.Image) }) }

local function halo_of(name, colors)
	--: is(name, String); is(colors, markings.Colors)
	local halo = colors.halo
	if not halo then return nil end
	return { color = looks.color(name, halo.color), wide = halo.wide }
end
--: is_function(halo_of, { String, markings.Colors }, { Optional(looks.Halo) })

local function danger_halo(name, colors)
	--: is(name, String); is(colors, markings.Colors)
	local halo = colors.danger_halo
	return halo and { color = looks.color(name, halo.color), wide = halo.wide } or nil
end
--: is_function(danger_halo, { String, markings.Colors }, { Optional(looks.Halo) })
local DESTRUCTIVE, ON = { "destructive" }, { "on" } --: is(DESTRUCTIVE, List(String)); is(ON, List(String))

local with_rules = weak.create() --: is(with_rules, weak.Weak(looks.Sheet, looks.Sheet))
function M.with_rules(sheet, seen)
	--: is(sheet, looks.Sheet); is(seen, seens.Seen)
	local known = with_rules.get(sheet)
	if known then return known end
	local marking, panel, changed = seen.marking, seen.panel, code_colors.changed(seen.colors.ink)
	local halo, panel_halo = halo_of("bar_halo", marking), halo_of("bar_panel_halo", panel)
	local fill, line, active = looks.color("bar_menu", marking.fill), looks.color("bar_line", marking.line), looks.color("bar_active", marking.active)
	local destructive = { state = "destructive", color = looks.color("bar_danger", marking.danger), halo = danger_halo("bar_danger_halo", marking) } --: is(destructive, looks.When)
	local all = {} --: is(all, looks.Sheet)
	for name, rule in pairs(sheet) do all[name] = rule end
	all.bar = { lay = { kind = "across", gap = 0.25 }, across = 0.5, down = 0.25 }
	all.bar_buttons = { lay = { kind = "across", gap = 0.25 } }
	all.bar_toolbar = { lay = { kind = "across", gap = 0.5 } }
	all.bar_range = { least_w = 8 }
	all[LEVELS] = { least_w = 6, most_w = 6 }
	all.bar_short_range = { most_w = 5 }
	all.bar_path = { lay = { kind = "across", gap = 0.25 } }
	all.bar_above = { down = 0.25, when = { { hovered = true, solid = 0.7 } } }
	all.bar_between = { down = 0.25, solid = 0.5 }
	all.bar_name = { weight = 600, down = 0.25 }
	all.bar_line = { size = 0.875, solid = 0.75, down = 0.25 }
	all.bar_press = { across = 0.625, down = 0.375, round = 0.375, when = { { hovered = true, fill = looks.color("bar_pointed", 0x20808080) }, { state = "destructive", color = looks.color("bar_panel_danger", panel.danger), halo = danger_halo("bar_panel_danger_halo", panel) } } }
	-- As opaque as what is beside a window on the desktop, whatever is behind the window.
	all.bar_button = { across = 0.625, down = 0.375, round = 0.375, line = line, fill = fill, halo = halo, when = { { hovered = true, fill = active }, { state = "on", fill = active }, destructive } }
	-- One of a few choices that stay in view: joined, the current one marked.
	all.bar_segments = { lay = { kind = "across", gap = 0 }, round = 0.375, line = line, fill = fill, halo = halo }
	all.bar_segment = { across = 0.5, down = 0.375, round = 0.375, when = { { hovered = true, fill = active }, { state = "on", fill = active } } }
	-- The tabs of the window: each is its name and a button that closes it, and the one that is shown is marked.
	all.bar_tabs = { lay = { kind = "across", gap = 0.25 } }
	all.bar_tab = { lay = { kind = "across", gap = 0 }, round = 0.375, line = line, fill = fill, halo = halo, when = { { state = "on", fill = active } } }
	all.bar_tab_part = { across = 0.5, down = 0.25, round = 0.375, when = { { hovered = true, fill = active } } }
	all.changes = { lay = { kind = "down", gap = 0.75 }, across = 0.75, down = 0.5 }
	all.change = { lay = { kind = "down" } }
	all.added = { fill = looks.color("added", changed.added), across = 0.25 }
	all.removed = { fill = looks.color("removed", changed.removed), across = 0.25 }
	all.bar_pale = { size = 0.875, solid = 0.75 }
	all.bar_panel = { lay = { kind = "down", gap = 0.625 }, across = 0.875, down = 0.75, round = 0.5, line = looks.color("bar_panel_line", panel.line), fill = looks.color("bar_panel_fill", panel.fill), halo = panel_halo }
	all.bar_groups = { lay = { kind = "tiles", gap = 1.25, least = 9 } }
	all.bar_group = { lay = { kind = "down", gap = 0.25 } }
	all.bar_one = { spread = true, lay = { kind = "down", gap = 0.25 } }
	all.bar_field = { across = 0.375, down = 0.25, round = 0.375, line = looks.color("bar_line", seen.colors.line) }
	-- As the marking menu of a window on the desktop.
	all.menu = { fill = fill, line = line, round = 0.375, down = 0.25, halo = halo }
	all.item = { across = 0.75, down = 0.375, when = { { active = true, fill = active }, destructive } }
	local out = looks.sheet(all)
	with_rules.set(sheet, out)
	return out
end
--: is_function(M.with_rules, { looks.Sheet, seens.Seen }, { looks.Sheet })

-- So many lines of changes are shown at once.
local MOST_CHANGED = 1000

-- A minus or plus before each line says it without colors, too.
function M.changes(difference, go, rule)
	--: is(difference, Difference); is(go, Function({ Number }, {})); is(rule, Rule)
	local regions, left = difference.regions, MOST_CHANGED
	local children = { { kind = "text", key = "count", look = rule("bar_pale"), text = #regions == 1 and "1 change" or #regions .. " changes", live = "status" } } --: is(children, List(things.Thing))
	for _, region in ipairs(regions) do
		if left <= 0 then
			children[#children + 1] = { kind = "text", key = "more", look = rule("bar_pale"), text = "The other changes aren't shown." }
			break
		end
		local line = region.from_after + 1
		local name = region.to_after > line and "Lines " .. line .. "–" .. region.to_after or "Line " .. line
		local inside = { { kind = "button", key = "go", look = rule("bar_press"), text = name, press = function() go(line) end } } --: is(inside, List(things.Thing))
		local function add(key, sign, lines, from, to)
			--: is(key, String); is(sign, String); is(lines, List(String)); is(from, Number); is(to, Number)
			if from == to then return end
			local last, some = math.min(to, from + math.max(1, left)), {} --: is(some, List(String))
			for i = from + 1, last do some[#some + 1] = sign .. " " .. (lines[i] or "") end
			left = left - (last - from)
			if last < to then some[#some + 1] = "…" end
			inside[#inside + 1] = { kind = "text", key = key, look = rule(key), letters = "fixed", text = table.concat(some, "\n") }
		end
		add("removed", "−", difference.before, region.from_before, region.to_before)
		add("added", "+", difference.after, region.from_after, region.to_after)
		children[#children + 1] = { kind = "group", key = region.from_before .. " " .. region.from_after, look = rule("change"), label = name, children = inside }
	end
	return { kind = "group", key = "changes", look = rule("changes"), label = "Changes", children = children }
end
--: is_function(M.changes, { Difference, Function({ Number }, {}), Rule }, { things.Group })

-- Exactly one of these, as a list's source.
local function source_of(all)
	--: is(all, List(choosers.Choice))
	local function find(id)
		--: is(id, String)
		for i, one in ipairs(all) do if one.id == id then return i end end
		return nil
	end
	--: is_function(find, { String }, { Optional(Number) })
	return { count = function() return #all end, key_at = function(i)
		local one = all[i]
		return one and one.id or nil
	end, name = function(id)
		local i = find(id)
		local one = i and all[i]
		return one and one.label or id
	end, index_of = function(id)
		local i = find(id)
		return i, i ~= nil
	end }
end
--: is_function(source_of, { List(choosers.Choice) }, { controls.Source })

-- The panel of a ui.chooser. What can be set is in fields of the browser.
local function panel_of(own, is_open, close, rule)
	--: is(own, choosers.Chooser); is(is_open, Boolean); is(close, Function({}, {})); is(rule, Rule)
	local children = {} --: is(children, List(things.Thing))
	if is_open then
		local field, clear = own.field, own.clear
		local labeled, others = {}, {} --: is(labeled, List(things.Thing)); is(others, List(things.Thing))
		for i, group in ipairs(own.groups()) do
			local label, kind = group.label, group.is
			local inside = {} --: is(inside, List(things.Thing))
			if label ~= "" then inside[1] = { kind = "text", key = "label", look = rule("bar_pale"), text = label } end
			if kind == "one" then
				local value = nil --: is(value, Optional(String))
				for _, one in ipairs(group.choices) do if one.is_on and not value then value = one.id end end
				inside[#inside + 1] = { kind = "one_of", key = "choices", look = rule("bar_one"), label = label ~= "" and label or own.label, source = source_of(group.choices), value = value, set = function(id) own.pick(id) end }
			else
				for _, one in ipairs(group.choices) do
					local id, note = one.id, one.note
					local text = note and one.label .. " (" .. note .. ")" or one.label
					if kind == "any" then inside[#inside + 1] = { kind = "check", key = id, text = text, checked = tostring(one.is_on), set = function() own.pick(id) end }
					else inside[#inside + 1] = { kind = "button", key = id, look = rule("bar_press"), states = one.is_destructive and DESTRUCTIVE or nil, text = text, label = one.label, press = function()
						own.pick(id)
						close()
					end } end
				end
			end
			if #group.choices > 0 then
				local to = label ~= "" and labeled or others
				to[#to + 1] = { kind = "group", key = tostring(i - 1), look = rule("bar_group"), label = label ~= "" and label or own.label, children = inside }
			end
		end
		if field then children[1] = { kind = "field", key = "field", look = rule("bar_field"), label = own.label, field = field, done = function(how) if how == "enter" then close() end end } end
		if #labeled > 0 then children[#children + 1] = { kind = "group", key = "groups", look = rule("bar_groups"), children = labeled } end
		for _, one in ipairs(others) do children[#children + 1] = one end
		if clear and own.is_kept() then
			children[#children + 1] = { kind = "button", key = "clear", look = rule("bar_press"), text = "Remove " .. texts.fold(own.label), press = function()
				clear()
				close()
			end }
		end
		children[#children + 1] = { kind = "button", key = "close", look = rule("bar_press"), text = "Close", press = close }
	end
	return { kind = "dialog", key = "chooser " .. own.id, look = rule("bar_panel"), name = own.label, open = is_open, close = close, children = children }
end
--: is_function(panel_of, { choosers.Chooser, Boolean, Function({}, {}), Rule }, { things.Dialog })

function M.new(picture_of)
	--: is(picture_of, PictureOf)
	-- Pictures that are only made of colors and lines, by their names.
	local drawn = {} --: is(drawn, Map(String, paints.Image))
	local function draw(name, side, inside)
		--: is(name, String); is(side, Number); is(inside, String)
		if not drawn[name] then drawn[name] = picture_of('<svg xmlns="http://www.w3.org/2000/svg" width="' .. side .. '" height="' .. side .. '">' .. inside .. "</svg>", side, side) end
		return name
	end
	-- One of ui.signs' in this color: the same shapes as beside a window. nil: there is no such sign.
	local function sign_picture(name, color)
		--: is(name, Optional(String)); is(color, Number)
		if not name then return nil end
		local strokes, solids = signs.path(name)
		if not strokes or not solids then return nil end
		local hex = looks.hex(color)
		return draw("sign " .. name .. " " .. color, signs.SIDE, '<path d="' .. strokes .. '" fill="none" stroke="' .. hex .. '" stroke-width="' .. tostring(signs.WIDE) .. '" stroke-linecap="round" stroke-linejoin="round"/><path d="' .. solids .. '" fill="' .. hex .. '"/>')
	end
	--: is_function(sign_picture, { Optional(String), Number }, { Optional(String) })
	-- One that is transparent is crossed out.
	local function swatch(color)
		--: is(color, Number)
		local hex = looks.hex(color)
		return draw("swatch " .. hex, 16, (color < 2 ^ 24 and '<path d="M3 13L13 3" stroke="#888" stroke-width="1.5"/>' or '<circle cx="8" cy="8" r="7" fill="' .. hex .. '"/>') .. '<circle cx="8" cy="8" r="7" fill="none" stroke="#888"/>')
	end

	-- What a View's toolbar has in it now, as things.
	local function tools_of(own, run, rule, color)
		--: is(own, toolbars.Toolbar); is(run, Optional(Function({ String }, {}))); is(rule, Rule); is(color, Number)
		local out = {} --: is(out, List(things.Thing))
		for _, part in ipairs(own.parts()) do
			if part.is == "button" then
				local id, picture = part.id, sign_picture(part.sign, color)
				out[#out + 1] = { kind = "button", key = id, look = rule("bar_button"), text = picture and "" or part.label, label = part.label, press = function() if run then run(id) end end, picture = picture }
			elseif part.is == "slider" then
				local slider = part --: is(slider, toolbars.Slider)
				local value, text, set = slider.value, slider.text, slider.set
				out[#out + 1] = { kind = "range", key = slider.id, look = rule(slider.wide and "bar_short_range" or "bar_range"), label = slider.label, value = value(), text = text(), set = set, wave = slider.peaks and slider.peaks() or nil }
			elseif part.is == "levels" then
				-- Its shape comes from in_page.playing_here while something sounds, not from here.
				local id, action = part.id, part.action or part.id
				out[#out + 1] = { kind = "button", key = id, look = rule(LEVELS), text = "", label = part.label, press = function() if run then run(action) end end }
			elseif part.is == "text" then out[#out + 1] = { kind = "text", key = part.id, look = rule("bar_line"), text = part.text }
			else end
		end
		return { kind = "group", key = "toolbar " .. own.id, look = rule("bar_toolbar"), label = own.label, children = out }
	end
	--: is_function(tools_of, { toolbars.Toolbar, Optional(Function({ String }, {})), Rule, Number }, { things.Group })

	return { pictures = function(name) return drawn[name] end, of = function(o)
		local rule, seen, open_chooser = o.rule, o.seen, o.open_chooser
		-- What a button with a sign shows, as beside a window (ui.buttons).
		local shows, ink = seen.button_content, seen.colors.ink
		local function pictured(name, is_destructive)
			--: is(name, Optional(String)); is(is_destructive, Optional(Boolean))
			if shows == "label" then return nil end
			return sign_picture(name, is_destructive and seen.marking.danger or ink)
		end
		--: is_function(pictured, { Optional(String), Optional(Boolean) }, { Optional(String) })
		local path, bar, tools, first, choices, actions, last = {}, {}, {}, {}, {}, {}, {}
		--: is(path, List(things.Thing)); is(bar, List(things.Thing)); is(tools, List(things.Thing)); is(first, List(things.Thing)); is(choices, List(things.Thing)); is(actions, List(things.Thing)); is(last, List(things.Thing))
		local playing = {} --: is(playing, List(things.Thing))
		local panels, has_name = {}, false --: is(panels, List(things.Dialog))
		local strip = nil --: is(strip, Optional(things.Thing))
		for _, one in ipairs(o.above) do
			path[#path + 1] = { kind = "link", key = one.to, look = rule("bar_above"), text = one.name, to = one.to }
			path[#path + 1] = { kind = "text", key = one.to .. " /", look = rule("bar_between"), text = "/" }
		end
		for _, one in ipairs(o.controls) do if one.id == "name" then has_name = true end end
		-- Elsewhere, what is said or asked takes the place of the name.
		if not has_name then path[#path + 1] = { kind = "heading", key = "name", look = rule("bar_name"), text = o.title } end
		for _, one in ipairs(o.controls) do
			local field, done, chooser, buttons, run = one.field, one.done, one.chooser, one.buttons, one.run
			local toolbar = one.toolbar
			if one.id == "name" then
				path[#path + 1] = { kind = "heading", key = "name", look = rule("bar_name"), text = one.label }
				if #one.lines > 0 then bar[#bar + 1] = { kind = "text", key = "lines", look = rule("bar_line"), text = table.concat(one.lines, "\n") } end
			elseif one.id == "said" then
				bar[#bar + 1] = { kind = "text", key = "said", look = rule("bar_line"), text = one.label, live = "status" }
			elseif one.id == "typed" and field then
				bar[#bar + 1] = { kind = "field", key = "typed", look = rule("bar_field"), label = one.label, field = field, done = function(how)
					local text = nil --: is(text, Optional(String))
					if how == "enter" then text = field:text() end
					if done then done(text) end
				end }
			elseif one.id == "tabs" and one.tabs then
				local all = {} --: is(all, List(things.Thing))
				for i, tab in ipairs(one.tabs) do
					local name, cross = (tab.is_unsaved and "• " or "") .. tab.label, pictured("close", false)
					all[i] = { kind = "group", key = "tab " .. i, look = rule("bar_tab"), states = tab.is_shown and ON or nil, children = {
						{ kind = "button", key = "show", look = rule("bar_tab_part"), text = name, label = tab.is_shown and name .. " (shown)" or name, press = tab.show },
						{ kind = "button", key = "close", look = rule("bar_tab_part"), picture = cross, text = cross and "" or "×", label = "Close tab “" .. tab.label .. "”", press = tab.close },
					} }
				end
				strip = { kind = "group", key = "tabs", look = rule("bar_tabs"), label = one.label, children = all }
			elseif toolbar then playing[#playing + 1] = tools_of(toolbar, run, rule, seen.colors.ink)
			elseif chooser then
				local id, label, says, is_all = chooser.id, chooser.label, chooser.says(), chooser.id == "more"
				local color, text, picture = chooser.color and chooser.color(), "", nil --: is(picture, Optional(String))
				local to = is_all and last or choices
				-- The few choices that everybody knows by their signs stay in view, joined; the button then only opens the rest.
				local joined = nil --: is(joined, Optional(choosers.Group))
				for _, group in ipairs(shows == "icon" and chooser.groups() or {}) do
					local all = group.is_segmented and group.is == "one" and #group.choices >= 2 and #group.choices <= signs.MOST_JOINED
					for _, choice in ipairs(group.choices) do all = all and choice.sign ~= nil and signs.SIGNS[choice.sign] ~= nil end
					if all and not joined then joined = group end
				end
				if joined then
					local segments = {} --: is(segments, List(things.Thing))
					for _, choice in ipairs(joined.choices) do
						local choice_id, hint = choice.id, choice.hint
						local name = choice.label .. (choice.is_on and " (on)" or "") .. (hint and " · " .. hint or "")
						segments[#segments + 1] = { kind = "button", key = choice_id, look = rule("bar_segment"), states = choice.is_on and ON or nil, picture = pictured(choice.sign, false), text = "", label = name, press = function() chooser.pick(choice_id) end }
					end
					segments[#segments + 1] = { kind = "button", key = "chooser " .. id, look = rule("bar_segment"), picture = pictured("more_choices", false), text = "", label = label .. " options", press = function() open_chooser(id) end }
					to[#to + 1] = { kind = "group", key = "segments " .. id, look = rule("bar_segments"), label = label, children = segments }
				else
					if color then picture = swatch(color)
					else
						local on = nil --: is(on, Optional(String))
						for _, group in ipairs(one.sign and {} or chooser.groups()) do
							for _, choice in ipairs(group.is == "one" and group.choices or {}) do if choice.is_on then on = on or choice.sign end end
						end
						picture = pictured(one.sign or on, false)
						if picture and shows == "icon" and (is_all or chooser.is_brief) then text = "" elseif is_all then text = label else text = says or label end
					end
					local opener = { kind = "button", key = "chooser " .. id, look = rule("bar_button"), text = text, picture = picture, label = says and label .. ": " .. says or label, press = function() open_chooser(id) end }
					--: is(opener, things.Button)
					to[#to + 1] = opener
				end
				panels[#panels + 1] = panel_of(chooser, o.opened == id, function() open_chooser(nil) end, rule)
			elseif buttons then
				local to = one.id == "actions" and actions or one.id == "tools" and tools or first
				for _, button in ipairs(buttons()) do
					local id, label, sign = button.id, button.label, button.sign
					if id ~= "close" then
						local picture = pictured(sign, button.is_destructive)
						local is_alone = picture and shows == "icon"
						to[#to + 1] = { kind = "button", key = one.id .. " " .. id, look = rule("bar_button"), states = button.is_destructive and DESTRUCTIVE or button.is_on and ON or nil, picture = picture, text = is_alone and "" or (button.is_on and not picture and "✓ " or "") .. label, label = button.is_on and label .. " (on)" or label, press = function()
							if run then run(id) end
						end }
					end
				end
			end
		end
		for _, one in ipairs(last) do bar[#bar + 1] = one end
		local close = o.close
		if close then
			local picture = pictured("close", false)
			bar[#bar + 1] = { kind = "button", key = "close", look = rule("bar_button"), picture = picture, text = picture and shows == "icon" and "" or "Close", label = "Close", press = close }
		end
		-- The menu that a right click opens, wherever that was.
		bar[#bar + 1] = { kind = "group", key = "menu", label = "Menu", menu = o.menu, children = {} }
		for _, one in ipairs(playing) do bar[#bar + 1] = one end
		-- The settings of a tool have to stay within reach, so these have a line of their own, or two.
		local with_choices = #tools > 0 and tools or first
		for _, one in ipairs(choices) do with_choices[#with_choices + 1] = one end
		for _, one in ipairs(actions) do first[#first + 1] = one end
		if #tools > 0 then bar[#bar + 1] = { kind = "group", key = "tools", look = rule("bar_buttons"), label = "Tools", children = tools } end
		if #first > 0 then bar[#bar + 1] = { kind = "group", key = M.BUTTONS, look = rule("bar_buttons"), label = "Actions", children = first } end
		local children = {} --: is(children, List(things.Thing))
		if strip and o.tabs_above then children[1] = strip end
		children[#children + 1] = { kind = "group", is_navigation = true, key = "path", label = "Path", look = rule("bar_path"), children = path }
		for _, one in ipairs(bar) do children[#children + 1] = one end
		if strip and not o.tabs_above then children[#children + 1] = strip end
		return { group = { kind = "group", key = "bar", look = rule("bar"), children = children }, panels = panels }
	end }
end
--: is_function(M.new, { PictureOf }, { Bar })

return M
