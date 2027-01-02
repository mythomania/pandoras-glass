-- The bar at the top of a window in a page: the path, what is said about the thing, and the buttons. On the desktop these are beside the window (pdog.presentation's controls). There is no room beside one in a page, and a finger can't point at something without pressing it.
--
--   bar.with_rules(sheet, seen) -> the look of a view, with rules for the bar above it. The same one for the same sheet
--   bar.changes(difference, go, rule) -> the group that shows what was changed in a text. go(line): shows this line of the text, counted from 1
--   bar.new(picture_of) -> a Bar. picture_of: browser_client.javascript_modules'
--     bar.of(options) -> group: the bar. panels: those of its choosers. Options:
--       tabs_above: the strip of a window's tabs (the control "tabs") is the first line, and not the last. title: the name if no control has one. above: the things that it's in, with links to them, the outermost first
--       opened: the id of the chooser whose panel is open, or nil. open_chooser(id): another one; nil: none. close(): closes the window; nil: it has no button for that. menu(): what its menu has now
--     bar.pictures(name) -> a picture that the bar uses, or nil
--   bar.BUTTONS: the key of the row of buttons, of which those that don't fit are left out
local choosers = require("ui.chooser")
local code_colors = require("ui.code_colors")
local controls = require("ui.control")
local looks = require("ui.style_sheets")
local markings = require("ui.marking_menu")
local parts = require("browser_client.javascript_modules")
local pixel_images = require("draw.pixel_image")
local presentations = require("pdog.presentation")
local seens = require("pdog.theme")
local signs = require("ui.icons")
local texts = require("unicode.text_operations")
local things = require("ui.page_description")
local toolbars = require("ui.toolbar")

-- The class that browser_client.audio_element_player looks for, and ui.style_sheet_css draws.
local LEVELS = "bar_levels"
local weak = require("web.weak_map")

local M = {}
M.BUTTONS = "buttons"

--: local Difference = parts.Difference
--: local Rule = Function({ String }, { Optional(looks.StyleRule) })
--: Options = { tabs_above = Boolean, title = String, above = List(parts.Above), controls = List(presentations.Control), seen = seens.Theme, rule = Rule, opened = Optional(String), open_chooser = Function({ Optional(String) }, {}), close = Optional(Function({}, {})), menu = Function({}, { List(things.MenuItem) }) }
--: is_data_type(Options)
--: local PictureOf = Function({ String, Number, Number }, { pixel_images.PixelImage })
--: Made = { group = things.GroupElement, panels = List(things.DialogElement) }
--: Bar = { of = Function({ Options }, { Made }), pictures = Function({ String }, { Optional(pixel_images.PixelImage) }) }

local function halo_of(name, colors)
	--: is(name, String); is(colors, markings.ControlColors)
	--: returns(Optional(looks.TextHalo))
	local halo = colors.text_halo
	if not halo then return nil end
	return { color = looks.create_color(name, halo.color), width_em = halo.width_em }
end

local function danger_halo(name, colors)
	--: is(name, String); is(colors, markings.ControlColors)
	--: returns(Optional(looks.TextHalo))
	local halo = colors.destructive_text_halo
	return halo and { color = looks.create_color(name, halo.color), width_em = halo.width_em } or nil
end
local DESTRUCTIVE, ON = { "destructive" }, { "on" } --: is(DESTRUCTIVE, List(String)); is(ON, List(String))

local with_rules = weak.create() --: is(with_rules, weak.WeakTable(looks.StyleSheet, looks.StyleSheet))
function M.with_rules(sheet, seen)
	--: is(sheet, looks.StyleSheet); is(seen, seens.Theme)
	--: returns(looks.StyleSheet)
	local known = with_rules.get(sheet)
	if known then return known end
	local marking, panel, changed = seen.marking, seen.panel, code_colors.get_diff_background_colors(seen.colors.text_color)
	local halo, panel_halo = halo_of("bar_halo", marking), halo_of("bar_panel_halo", panel)
	local fill, line, active = looks.create_color("bar_menu", marking.background_color), looks.create_color("bar_line", marking.border_color), looks.create_color("bar_active", marking.active_background_color)
	local destructive = { state_name = "destructive", text_color = looks.create_color("bar_danger", marking.destructive_text_color), text_halo = danger_halo("bar_danger_halo", marking) } --: is(destructive, looks.ConditionalStyle)
	local all = {} --: is(all, looks.StyleSheet)
	for name, rule in pairs(sheet) do all[name] = rule end
	all.bar = { layout = { discriminator = "across", gap_rem = 0.25 }, padding_inline_rem = 0.5, padding_block_rem = 0.25 }
	all.bar_buttons = { layout = { discriminator = "across", gap_rem = 0.25 } }
	all.bar_toolbar = { layout = { discriminator = "across", gap_rem = 0.5 } }
	all.bar_range = { min_width_rem = 8 }
	all[LEVELS] = { min_width_rem = 6, max_width_rem = 6 }
	all.bar_short_range = { max_width_rem = 5 }
	all.bar_path = { layout = { discriminator = "across", gap_rem = 0.25 } }
	all.bar_above = { padding_block_rem = 0.25, conditional_styles = { { is_hovered = true, opacity = 0.7 } } }
	all.bar_between = { padding_block_rem = 0.25, opacity = 0.5 }
	all.bar_name = { font_weight = 600, padding_block_rem = 0.25 }
	all.bar_line = { font_size_rem = 0.875, opacity = 0.75, padding_block_rem = 0.25 }
	all.bar_press = { padding_inline_rem = 0.625, padding_block_rem = 0.375, corner_radius_rem = 0.375, conditional_styles = { { is_hovered = true, background_color = looks.create_color("bar_pointed", 0x20808080) }, { state_name = "destructive", text_color = looks.create_color("bar_panel_danger", panel.destructive_text_color), text_halo = danger_halo("bar_panel_danger_halo", panel) } } }
	-- As opaque as what is beside a window on the desktop, whatever is behind the window.
	all.bar_button = { padding_inline_rem = 0.625, padding_block_rem = 0.375, corner_radius_rem = 0.375, border_color = line, background_color = fill, text_halo = halo, conditional_styles = { { is_hovered = true, background_color = active }, { state_name = "on", background_color = active }, destructive } }
	-- One of a few choices that stay in view: joined, the current one marked.
	all.bar_segments = { layout = { discriminator = "across", gap_rem = 0 }, corner_radius_rem = 0.375, border_color = line, background_color = fill, text_halo = halo }
	all.bar_segment = { padding_inline_rem = 0.5, padding_block_rem = 0.375, corner_radius_rem = 0.375, conditional_styles = { { is_hovered = true, background_color = active }, { state_name = "on", background_color = active } } }
	-- The tabs of the window: each is its name and a button that closes it, and the one that is shown is marked.
	all.bar_tabs = { layout = { discriminator = "across", gap_rem = 0.25 } }
	all.bar_tab = { layout = { discriminator = "across", gap_rem = 0 }, corner_radius_rem = 0.375, border_color = line, background_color = fill, text_halo = halo, conditional_styles = { { state_name = "on", background_color = active } } }
	all.bar_tab_part = { padding_inline_rem = 0.5, padding_block_rem = 0.25, corner_radius_rem = 0.375, conditional_styles = { { is_hovered = true, background_color = active } } }
	all.changes = { layout = { discriminator = "down", gap_rem = 0.75 }, padding_inline_rem = 0.75, padding_block_rem = 0.5 }
	all.change = { layout = { discriminator = "down" } }
	all.added = { background_color = looks.create_color("added", changed.added), padding_inline_rem = 0.25 }
	all.removed = { background_color = looks.create_color("removed", changed.removed), padding_inline_rem = 0.25 }
	all.bar_pale = { font_size_rem = 0.875, opacity = 0.75 }
	all.bar_panel = { layout = { discriminator = "down", gap_rem = 0.625 }, padding_inline_rem = 0.875, padding_block_rem = 0.75, corner_radius_rem = 0.5, border_color = looks.create_color("bar_panel_line", panel.border_color), background_color = looks.create_color("bar_panel_fill", panel.background_color), text_halo = panel_halo }
	all.bar_groups = { layout = { discriminator = "tiles", gap_rem = 1.25, min_column_width_rem = 9 } }
	all.bar_group = { layout = { discriminator = "down", gap_rem = 0.25 } }
	all.bar_one = { should_show_all_options = true, layout = { discriminator = "down", gap_rem = 0.25 } }
	all.bar_field = { padding_inline_rem = 0.375, padding_block_rem = 0.25, corner_radius_rem = 0.375, border_color = looks.create_color("bar_line", seen.colors.border_color) }
	-- As the marking menu of a window on the desktop.
	all.menu = { background_color = fill, border_color = line, corner_radius_rem = 0.375, padding_block_rem = 0.25, text_halo = halo }
	all.item = { padding_inline_rem = 0.75, padding_block_rem = 0.375, conditional_styles = { { is_focused = true, background_color = active }, destructive } }
	local out = looks.create_style_sheet(all)
	with_rules.set(sheet, out)
	return out
end

-- So many lines of changes are shown at once.
local MOST_CHANGED = 1000

-- A minus or plus before each line says it without colors, too.
function M.changes(difference, go, rule)
	--: is(difference, Difference); is(go, Function({ Number }, {})); is(rule, Rule)
	--: returns(things.GroupElement)
	local regions, left = difference.regions, MOST_CHANGED
	local children = { { discriminator = "text", key = "count", style_rule = rule("bar_pale"), text = #regions == 1 and "1 change" or #regions .. " changes", live_region_politeness = "status" } } --: is(children, List(things.PageElement))
	for _, region in ipairs(regions) do
		if left <= 0 then
			children[#children + 1] = { discriminator = "text", key = "more", style_rule = rule("bar_pale"), text = "The other changes aren't shown." }
			break
		end
		local line = region.from_after + 1
		local name = region.to_after > line and "Lines " .. line .. "–" .. region.to_after or "Line " .. line
		local inside = { { discriminator = "button", key = "go", style_rule = rule("bar_press"), text = name, press = function() go(line) end } } --: is(inside, List(things.PageElement))
		local function add(key, sign, lines, from, to)
			--: is(key, String); is(sign, String); is(lines, List(String)); is(from, Number); is(to, Number)
			--: returns()
			if from == to then return end
			local last, some = math.min(to, from + math.max(1, left)), {} --: is(some, List(String))
			for i = from + 1, last do some[#some + 1] = sign .. " " .. (lines[i] or "") end
			left = left - (last - from)
			if last < to then some[#some + 1] = "…" end
			inside[#inside + 1] = { discriminator = "text", key = key, style_rule = rule(key), font_family = "fixed", text = table.concat(some, "\n") }
		end
		add("removed", "−", difference.before, region.from_before, region.to_before)
		add("added", "+", difference.after, region.from_after, region.to_after)
		children[#children + 1] = { discriminator = "group", key = region.from_before .. " " .. region.from_after, style_rule = rule("change"), accessible_name = name, children = inside }
	end
	return { discriminator = "group", key = "changes", style_rule = rule("changes"), accessible_name = "Changes", children = children }
end

-- Exactly one of these, as a list's source.
local function source_of(all)
	--: is(all, List(choosers.ChooserChoice))
	--: returns(controls.ItemSource)
	local function find(id)
		--: is(id, String)
		--: returns(Optional(Number))
		for i, one in ipairs(all) do if one.id == id then return i end end
		return nil
	end
	return { count_items = function() return #all end, find_key_at = function(i)
		local one = all[i]
		return one and one.id or nil
	end, get_name = function(id)
		local i = find(id)
		local one = i and all[i]
		return one and one.label or id
	end, find_index_of = function(id)
		local i = find(id)
		return i, i ~= nil
	end }
end

-- The panel of a ui.chooser. What can be set is in fields of the browser.
local function panel_of(own, is_open, close, rule)
	--: is(own, choosers.Chooser); is(is_open, Boolean); is(close, Function({}, {})); is(rule, Rule)
	--: returns(things.DialogElement)
	local children = {} --: is(children, List(things.PageElement))
	if is_open then
		local field, clear = own.text_field, own.clear_value
		local labeled, others = {}, {} --: is(labeled, List(things.PageElement)); is(others, List(things.PageElement))
		for i, group in ipairs(own.list_groups()) do
			local label, kind = group.label, group.discriminator
			local inside = {} --: is(inside, List(things.PageElement))
			if label ~= "" then inside[1] = { discriminator = "text", key = "label", style_rule = rule("bar_pale"), text = label } end
			if kind == "one" then
				local value = nil --: is(value, Optional(String))
				for _, one in ipairs(group.choices) do if one.is_checked and not value then value = one.id end end
				inside[#inside + 1] = { discriminator = "one_of", key = "choices", style_rule = rule("bar_one"), accessible_name = label ~= "" and label or own.label, item_source = source_of(group.choices), selected_key = value, set_selected_key = function(id) own.select_choice(id) end }
			else
				for _, one in ipairs(group.choices) do
					local id, note = one.id, one.secondary_text
					local text = note and one.label .. " (" .. note .. ")" or one.label
					if kind == "any" then inside[#inside + 1] = { discriminator = "check", key = id, text = text, checked_state = one.is_checked and "true" or "false", set_checked = function() own.select_choice(id) end }
					else inside[#inside + 1] = { discriminator = "button", key = id, style_rule = rule("bar_press"), state_names = one.is_destructive and DESTRUCTIVE or nil, text = text, accessible_name = one.label, press = function()
						own.select_choice(id)
						close()
					end } end
				end
			end
			if #group.choices > 0 then
				local to = label ~= "" and labeled or others
				to[#to + 1] = { discriminator = "group", key = tostring(i - 1), style_rule = rule("bar_group"), accessible_name = label ~= "" and label or own.label, children = inside }
			end
		end
		if field then children[1] = { discriminator = "field", key = "field", style_rule = rule("bar_field"), accessible_name = own.label, text_field = field, on_editing_ended = function(how) if how == "enter" then close() end end } end
		if #labeled > 0 then children[#children + 1] = { discriminator = "group", key = "groups", style_rule = rule("bar_groups"), children = labeled } end
		for _, one in ipairs(others) do children[#children + 1] = one end
		if clear and own.is_always_visible() then
			children[#children + 1] = { discriminator = "button", key = "clear", style_rule = rule("bar_press"), text = "Remove " .. texts.lowercase_ascii(own.label), press = function()
				clear()
				close()
			end }
		end
		children[#children + 1] = { discriminator = "button", key = "close", style_rule = rule("bar_press"), text = "Close", press = close }
	end
	return { discriminator = "dialog", key = "chooser " .. own.id, style_rule = rule("bar_panel"), accessible_name = own.label, is_open = is_open, close = close, children = children }
end

function M.new(picture_of)
	--: is(picture_of, PictureOf)
	--: returns(Bar)
	-- Pictures that are only made of colors and lines, by their names.
	local drawn = {} --: is(drawn, Map(String, pixel_images.PixelImage))
	local function draw(name, side, inside)
		--: is(name, String); is(side, Number); is(inside, String)
		--: returns(String)
		if not drawn[name] then drawn[name] = picture_of('<svg xmlns="http://www.w3.org/2000/svg" width="' .. side .. '" height="' .. side .. '">' .. inside .. "</svg>", side, side) end
		return name
	end
	-- One of ui.icons' in this color: the same shapes as beside a window. nil: there is no such sign.
	local function sign_picture(name, color)
		--: is(name, Optional(String)); is(color, Number)
		--: returns(Optional(String))
		if not name then return nil end
		local strokes, solids = signs.get_svg_paths(name)
		if not strokes or not solids then return nil end
		local hex = looks.format_hex_color(color)
		return draw("sign " .. name .. " " .. color, signs.ICON_SIZE_PX, '<path d="' .. strokes .. '" fill="none" stroke="' .. hex .. '" stroke-width="' .. tostring(signs.STROKE_WIDTH_PX) .. '" stroke-linecap="round" stroke-linejoin="round"/><path d="' .. solids .. '" fill="' .. hex .. '"/>')
	end
	-- One that is transparent is crossed out.
	local function swatch(color)
		--: is(color, Number)
		--: returns(String)
		local hex = looks.format_hex_color(color)
		return draw("swatch " .. hex, 16, (color < 2 ^ 24 and '<path d="M3 13L13 3" stroke="#888" stroke-width="1.5"/>' or '<circle cx="8" cy="8" r="7" fill="' .. hex .. '"/>') .. '<circle cx="8" cy="8" r="7" fill="none" stroke="#888"/>')
	end

	-- What a View's toolbar has in it now, as things.
	local function tools_of(own, run, rule, color)
		--: is(own, toolbars.Toolbar); is(run, Optional(Function({ String }, {}))); is(rule, Rule); is(color, Number)
		--: returns(things.GroupElement)
		local out = {} --: is(out, List(things.PageElement))
		for _, part in ipairs(own.list_items()) do
			if part.discriminator == "button" then
				local id, picture = part.id, sign_picture(part.icon_name, color)
				out[#out + 1] = { discriminator = "button", key = id, style_rule = rule("bar_button"), text = picture and "" or part.label, accessible_name = part.label, press = function() if run then run(id) end end, picture_name = picture }
			elseif part.discriminator == "slider" then
				local slider = part --: is(slider, toolbars.ToolbarSlider)
				local value, text, set = slider.get_value, slider.get_value_text, slider.set_value
				out[#out + 1] = { discriminator = "range", key = slider.id, style_rule = rule(slider.width_px and "bar_short_range" or "bar_range"), accessible_name = slider.label, value = value(), value_text = text(), set_value = set, waveform = slider.get_waveform and slider.get_waveform() or nil }
			elseif part.discriminator == "levels" then
				-- Its shape comes from browser_client.audio_element_player while something sounds, not from here.
				local id, action = part.id, part.action_id or part.id
				out[#out + 1] = { discriminator = "button", key = id, style_rule = rule(LEVELS), text = "", accessible_name = part.label, press = function() if run then run(action) end end }
			elseif part.discriminator == "text" then out[#out + 1] = { discriminator = "text", key = part.id, style_rule = rule("bar_line"), text = part.text }
			else end
		end
		return { discriminator = "group", key = "toolbar " .. own.id, style_rule = rule("bar_toolbar"), accessible_name = own.label, children = out }
	end

	return { pictures = function(name) return drawn[name] end, of = function(o)
		local rule, seen, open_chooser = o.rule, o.seen, o.open_chooser
		-- What a button with a sign shows, as beside a window (ui.buttons).
		local shows, ink = seen.button_content, seen.colors.text_color
		local function pictured(name, is_destructive)
			--: is(name, Optional(String)); is(is_destructive, Optional(Boolean))
			--: returns(Optional(String))
			if shows == "label" then return nil end
			return sign_picture(name, is_destructive and seen.marking.destructive_text_color or ink)
		end
		local path, bar, tools, first, choices, actions, last = {}, {}, {}, {}, {}, {}, {}
		--: is(path, List(things.PageElement)); is(bar, List(things.PageElement)); is(tools, List(things.PageElement)); is(first, List(things.PageElement)); is(choices, List(things.PageElement)); is(actions, List(things.PageElement)); is(last, List(things.PageElement))
		local playing = {} --: is(playing, List(things.PageElement))
		local panels, has_name = {}, false --: is(panels, List(things.DialogElement))
		local strip = nil --: is(strip, Optional(things.PageElement))
		for _, one in ipairs(o.above) do
			path[#path + 1] = { discriminator = "link", key = one.to, style_rule = rule("bar_above"), text = one.name, target_url = one.to }
			path[#path + 1] = { discriminator = "text", key = one.to .. " /", style_rule = rule("bar_between"), text = "/" }
		end
		for _, one in ipairs(o.controls) do if one.id == "name" then has_name = true end end
		-- Elsewhere, what is said or asked takes the place of the name.
		if not has_name then path[#path + 1] = { discriminator = "heading", key = "name", style_rule = rule("bar_name"), text = o.title } end
		for _, one in ipairs(o.controls) do
			local field, done, chooser, buttons, run = one.field, one.on_editing_finished, one.chooser, one.buttons, one.run
			local toolbar = one.toolbar
			if one.id == "name" then
				path[#path + 1] = { discriminator = "heading", key = "name", style_rule = rule("bar_name"), text = one.label }
				if #one.lines > 0 then bar[#bar + 1] = { discriminator = "text", key = "lines", style_rule = rule("bar_line"), text = table.concat(one.lines, "\n") } end
			elseif one.id == "said" then
				bar[#bar + 1] = { discriminator = "text", key = "said", style_rule = rule("bar_line"), text = one.label, live_region_politeness = "status" }
			elseif one.id == "typed" and field then
				bar[#bar + 1] = { discriminator = "field", key = "typed", style_rule = rule("bar_field"), accessible_name = one.label, text_field = field, on_editing_ended = function(how)
					local text = nil --: is(text, Optional(String))
					if how == "enter" then text = field:get_text() end
					if done then done(text) end
				end }
				if #one.lines > 0 then bar[#bar + 1] = { discriminator = "text", key = "typed_lines", style_rule = rule("bar_line"), text = table.concat(one.lines, "\n"), live_region_politeness = "status" } end
			elseif one.id == "tabs" and one.tabs then
				local all = {} --: is(all, List(things.PageElement))
				for i, tab in ipairs(one.tabs) do
					local name, cross = (tab.is_unsaved and "• " or "") .. tab.label, pictured("close", false)
					all[i] = { discriminator = "group", key = "tab " .. i, style_rule = rule("bar_tab"), state_names = tab.is_active and ON or nil, children = {
						{ discriminator = "button", key = "show", style_rule = rule("bar_tab_part"), text = name, accessible_name = tab.is_active and name .. " (shown)" or name, press = tab.activate },
						{ discriminator = "button", key = "close", style_rule = rule("bar_tab_part"), picture_name = cross, text = cross and "" or "×", accessible_name = "Close tab “" .. tab.label .. "”", press = tab.close },
					} }
				end
				strip = { discriminator = "group", key = "tabs", style_rule = rule("bar_tabs"), accessible_name = one.label, children = all }
			elseif toolbar then playing[#playing + 1] = tools_of(toolbar, run, rule, seen.colors.text_color)
			elseif chooser then
				local id, label, says, is_all = chooser.id, chooser.label, chooser.get_value_text(), chooser.id == "more"
				local color, text, picture = chooser.get_color and chooser.get_color(), "", nil --: is(picture, Optional(String))
				local to = is_all and last or choices
				-- The few choices that everybody knows by their signs stay in view, joined; the button then only opens the rest.
				local joined = nil --: is(joined, Optional(choosers.ChoiceGroup))
				for _, group in ipairs(shows == "icon" and chooser.list_groups() or {}) do
					local all = group.is_segmented and group.discriminator == "one" and #group.choices >= 2 and #group.choices <= signs.MAX_SEGMENT_COUNT
					for _, choice in ipairs(group.choices) do all = all and choice.icon_name ~= nil and signs.ICONS[choice.icon_name] ~= nil end
					if all and not joined then joined = group end
				end
				if joined then
					local segments = {} --: is(segments, List(things.PageElement))
					for _, choice in ipairs(joined.choices) do
						local choice_id, hint = choice.id, choice.shortcut_text
						local name = choice.label .. (choice.is_checked and " (on)" or "") .. (hint and " · " .. hint or "")
						segments[#segments + 1] = { discriminator = "button", key = choice_id, style_rule = rule("bar_segment"), state_names = choice.is_checked and ON or nil, picture_name = pictured(choice.icon_name, false), text = "", accessible_name = name, press = function() chooser.select_choice(choice_id) end }
					end
					segments[#segments + 1] = { discriminator = "button", key = "chooser " .. id, style_rule = rule("bar_segment"), picture_name = pictured("more_choices", false), text = "", accessible_name = label .. " options", press = function() open_chooser(id) end }
					to[#to + 1] = { discriminator = "group", key = "segments " .. id, style_rule = rule("bar_segments"), accessible_name = label, children = segments }
				else
					if color then picture = swatch(color)
					else
						local on = nil --: is(on, Optional(String))
						for _, group in ipairs(one.sign and {} or chooser.list_groups()) do
							for _, choice in ipairs(group.discriminator == "one" and group.choices or {}) do if choice.is_checked then on = on or choice.icon_name end end
						end
						picture = pictured(one.sign or on, false)
						if picture and shows == "icon" and (is_all or chooser.is_icon_only) then text = "" elseif is_all then text = label else text = says or label end
					end
					local opener = { discriminator = "button", key = "chooser " .. id, style_rule = rule("bar_button"), text = text, picture_name = picture, accessible_name = says and label .. ": " .. says or label, press = function() open_chooser(id) end }
					--: is(opener, things.ButtonElement)
					to[#to + 1] = opener
				end
				panels[#panels + 1] = panel_of(chooser, o.opened == id, function() open_chooser(nil) end, rule)
			elseif buttons then
				local to = one.id == "actions" and actions or one.id == "tools" and tools or first
				for _, button in ipairs(buttons()) do
					local id, label, sign = button.id, button.label, button.icon_name
					if id ~= "close" then
						local picture = pictured(sign, button.is_destructive)
						local is_alone = picture and shows == "icon"
						to[#to + 1] = { discriminator = "button", key = one.id .. " " .. id, style_rule = rule("bar_button"), state_names = button.is_destructive and DESTRUCTIVE or button.is_checked and ON or nil, picture_name = picture, text = is_alone and "" or (button.is_checked and not picture and "✓ " or "") .. label, accessible_name = button.is_checked and label .. " (on)" or label, press = function()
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
			bar[#bar + 1] = { discriminator = "button", key = "close", style_rule = rule("bar_button"), picture_name = picture, text = picture and shows == "icon" and "" or "Close", accessible_name = "Close", press = close }
		end
		-- The menu that a right click opens, wherever that was.
		bar[#bar + 1] = { discriminator = "group", key = "menu", accessible_name = "Menu", list_menu_items = o.menu, children = {} }
		for _, one in ipairs(playing) do bar[#bar + 1] = one end
		-- The settings of a tool have to stay within reach, so these have a line of their own, or two.
		local with_choices = #tools > 0 and tools or first
		for _, one in ipairs(choices) do with_choices[#with_choices + 1] = one end
		for _, one in ipairs(actions) do first[#first + 1] = one end
		if #tools > 0 then bar[#bar + 1] = { discriminator = "group", key = "tools", style_rule = rule("bar_buttons"), accessible_name = "Tools", children = tools } end
		if #first > 0 then bar[#bar + 1] = { discriminator = "group", key = M.BUTTONS, style_rule = rule("bar_buttons"), accessible_name = "Actions", children = first } end
		local children = {} --: is(children, List(things.PageElement))
		if strip and o.tabs_above then children[1] = strip end
		children[#children + 1] = { discriminator = "group", is_navigation = true, key = "path", accessible_name = "Path", style_rule = rule("bar_path"), children = path }
		for _, one in ipairs(bar) do children[#children + 1] = one end
		if strip and not o.tabs_above then children[#children + 1] = strip end
		return { group = { discriminator = "group", key = "bar", style_rule = rule("bar"), children = children }, panels = panels }
	end }
end

return M
