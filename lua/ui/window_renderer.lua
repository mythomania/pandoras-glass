-- Shows a description (ui.page_description) in a window, with the look that it names: the same that ui.page writes as HTML and CSS.
-- What a word of a look means is said twice, in ui.window_styles and in ui.page.
--
--   shown.new({ person, kept, page, pictures, documents, open }) -> root, for ui.element_tree and ui.window. page(): the description;
--     it is asked again when something that it read has changed. kept: the one of this window. pictures(name): what the program
--     has under that name; large(name): the same for a plane, if it is read as it's seen, such as by image.large_image. open(address): a link was followed.
local arrange = require("ui.layout_functions")
local changes = require("object_store.change_tracking")
local bars = require("ui.bar")
local behaviors = require("ui.behaviors")
local display = require("draw.display_list")
local dresses = require("ui.window_styles")
local code_colors = require("ui.code_colors")
local controls = require("ui.control")
local elements = require("ui.elements")
local field_search = require("ui.field_search")
local fields = require("ui.text_field")
local filling = require("ui.object_fit")
local harfbuzz = require("text.harfbuzz")
local keeping = require("ui.persistent_state")
local looks = require("ui.style_sheets")
local marks = require("ui.control_symbols")
local menus = require("ui.menu")
local pixel_images = require("draw.pixel_image")
local radios = require("ui.radios")
local searching = require("ui.search")
local selects = require("ui.select")
local surfaces = require("ui.zoomable_plane")
local texts = require("unicode.text_operations")
local things = require("ui.page_description")
local toolbars = require("ui.toolbar")
local tree = require("ui.element_tree")
local typing = require("ui.text_field_renderer")


local M = {}

-- Which bar a key opens (ui.search), where nothing else takes it.
local SEARCHES = { ["ctrl+f"] = "find", ["ctrl+h"] = "replace", ["ctrl+g"] = "line" } --: is(SEARCHES, Map(String, String))

local max, min, huge = math.max, math.min, math.huge

-- draw(list, w, h, seen, scale): what is there of it by now, as large as w and h; seen: which part of that is, scale: how many device pixels
-- a logical one has. changes: "" when it would draw something else.
--: LargeImage = { changes = changes.Changes, draw = Method({ display.DisplayList, Number, Number, controls.Box, Number }, {}) }
-- A document: its element, which if the second argument says so is only as high as what is in it, and the bar that it shows where it is with. pages.document_element's Part is one.
-- searched: what Ctrl+F looks through, unless a button or the menu of the page has these keys; nil: it can't be searched. is_still: it's as large as it says and never scrolls, so it has no bar.
--: DocumentView = {
--:   create_element = Method({ String, Boolean }, { elements.Element }), scroll_bar_state = bars.ScrollBarState, searchable_content = Optional(searching.SearchableContent),
--:   has_fixed_size = Optional(Boolean),
--: }
--: Options = {
--:   find_large_image = Optional(Function({ String }, { Optional(LargeImage) })), person = elements.UserPreferences, ui_state = keeping.UiState,
--:   page = Function({}, { things.Page }), pictures = Optional(Function({ String }, { Optional(pixel_images.PixelImage) })),
--:   documents = Optional(Function({ String }, { DocumentView })), open = Optional(Function({ String }, {})),
--: }

--: local Ink = dresses.Ink
--: local Near = dresses.Near
--: local Dress = dresses.Dress
--: local Worn = dresses.Worn
--: Around = { behind = Optional(elements.GroupBackdrop), ink = Ink, path = String, near = Optional(Near) }

-- What is kept of a table from one description to the next. sign: what else its rows were made with. shown: how often something was to be brought into view
-- when it was described last.
--: Table = {
--:   el = things.TableElement, columns = String, rule = looks.StyleRule, dress = Dress, ink = Ink, near = Optional(Near), sign = String,
--:   bar = bars.ScrollBarState, view = Function({ String }, { elements.Element }), thumb = Function({ String }, { elements.Element }),
--:   menu = menus.Menu, sheet = elements.Element, asked = Optional(String), shown = Optional(Number),
--: }
-- And of a menu, by the place of what it belongs to; items: as they are now.
--: Menu = { menu = menus.Menu, items = Function({}, { List(things.MenuItem) }) }
-- option: makes the element of one that can be chosen; it is another function if anything that it says may be different.
--: Choosing = {
--:   el = things.SingleChoiceElement, select = selects.Select, radios = radios.RadioGroup, bar = bars.ScrollBarState,
--:   option = Function({ String }, { elements.Element }), dress = Dress, ink = Ink, near = Near, value = Optional(String),
--: }

-- A picture as it was handed over last; it can be another one under the same name.
--: Image = { image = pixel_images.PixelImage, draw = elements.DrawFunction }
--: Under = { large = Optional(LargeImage), image = Optional(pixel_images.PixelImage), draw = elements.DrawFunction }

-- What is kept of a plane; el: as it was described last. dress, ink, sign: what else its marks were made with, as for a table. arranged: for the places that `places` says.
--: Plane = {
--:   el = things.PlaneElement, dress = Dress, ink = Ink, sign = String, near = Near, places = String, arranged = elements.LayoutManager,
--:   across = bars.ScrollBarState, fill = elements.ScrollingLayout, size = dresses.Size, make = Function({ String }, { elements.Element }),
--: }

-- How small the thumb of a scroll bar gets, logical pixels.
local THUMB, BAR = 28, dresses.BAR
-- Heights of the text: how wide a field and what opens a list can be, and would like to be; how high a field of several lines
-- is, a list that opens gets, and a table that isn't the page's main.
local FIELD_LEAST, FIELD, LINES, OPTIONS, TABLE = 3, 12, 10, 15, 20
-- Between a text and what belongs to it.
local GAP = 0.5
-- A box that can be ticked.
local BOX = 1.125
-- How high a slider is.
local RANGE = 1.5
-- How thick the bar of a meter is, in the room of a slider.
local METER = 0.375

local NONE = {}
--: is(NONE, looks.StyleRule)
local NO_NAMES = dresses.NO_NAMES
-- For what is held on a plane and drawn scaled around its middle: its only child has the size w, h, around the middle of the room.
local function held_at(w, h)
	--: is(w, Number); is(h, Number)
	--: returns(elements.LayoutManager)
	return { measure_intrinsic_widths = function() return 0, 0 end, place_children = function(children, room)
		local height = room.height or 0
		for i = 1, children.count do
			children.get_child(i):measure(w, h)
			children.get_child(i):set_position((room.width - w) / 2, (height - h) / 2)
		end
		return room.width, height
	end }
end
-- Each child fills the room.
local HELD = { measure_intrinsic_widths = function() return 0, 0 end, place_children = function(children, room)
	for i = 1, children.count do
		children.get_child(i):measure(room.width, room.height)
		children.get_child(i):set_position(0, 0)
	end
	return room.width, room.height or 0
end } --: is(HELD, elements.LayoutManager)
local BLACK = looks.create_color("ink", 0xff000000)

-- Of the thumb of a scroll bar. args: from and to, and the color of the text
local function draw_thumb(list, w, h, args, status)
	local from, to = args[1] or 0, args[2] or 1
	if to - from >= 1 then return end
	local y, size = bars.compute_thumb_extent(from, to, h, THUMB)
	if (args[4] or 0) > 0 then list:round_rect(2, y - 1, w - 4, size + 2, 5, dresses.thin(args[4] or 0, 0.5)) end
	list:round_rect(3, y, w - 6, size, 4, dresses.thin(args[3] or 0, status.is_pressed and 0.6 or status.is_hovered and 0.45 or 0.3))
end
--: is(draw_thumb, elements.DrawFunction)
local function draw_across(list, w, h, args, status)
	local from, to = args[1] or 0, args[2] or 1
	if to - from >= 1 then return end
	local x, size = bars.compute_thumb_extent(from, to, w, THUMB)
	if (args[4] or 0) > 0 then list:round_rect(x - 1, 2, size + 2, h - 4, 5, dresses.thin(args[4] or 0, 0.5)) end
	list:round_rect(x, 3, size, h - 6, 4, dresses.thin(args[3] or 0, status.is_pressed and 0.6 or status.is_hovered and 0.45 or 0.3))
end
--: is(draw_across, elements.DrawFunction)

-- Two pieces that a window with a title bar has: what is always there, and what is left.
local SPLIT, ALONE, PLAIN = arrange.create_column_layout(0, { 0, 1 }), arrange.create_column_layout(0, { 1 }), arrange.create_padded_layout(0, 0)

-- What scrolls by itself, with its bar beside it. most: how high it can be; nil: it is as high as the room.
local function beside_bar(most)
	--: is(most, Optional(Number))
	--: returns(elements.LayoutManager)
	return {
		measure_intrinsic_widths = function() return BAR, TABLE * 16 end,
		place_children = function(children, room)
			--: is(children, elements.LayoutChildren); is(room, elements.AvailableSpace)
			local child, bar, h = children.get_child(1), children.get_child(2), room.height or 0
			local _, height = child:measure(max(0, room.width - BAR), most or h)
			if most then h = height end
			child:set_position(room.is_right_to_left and BAR or 0, 0)
			bar:measure(BAR, h)
			bar:set_position(room.is_right_to_left and 0 or room.width - BAR, 0)
			return room.width, h
		end,
	}
end
local WHOLE, PART, STILL = beside_bar(nil), beside_bar(TABLE * 16), arrange.create_padded_layout(0, 0)

-- In a box of w by h. A mark without corners is a dot.
-- halo: the color of a line around it, or 0 for none.
local function draw_mark(list, mark, w, h, color, halo)
	--: is(list, display.DisplayList)
	--: is(mark, marks.Mark)
	--: is(w, Number)
	--: is(h, Number)
	--: is(color, Number)
	--: is(halo, Number)
	--: returns()
	if #mark.points == 0 then return list:round_rect(w / 4, h / 4, w / 2, h / 2, min(w, h) / 4, color, 0, 0) end
	local contour = {}
	--: is(contour, harfbuzz.Contour)
	local around = {} --: is(around, List(Number))
	for i, p in ipairs(mark.points) do
		contour[i] = { p[1] * w, p[2] * h, 1 }
		around[2 * i - 1], around[2 * i] = p[1] * w, p[2] * h
	end
	if halo > 0 then
		around[#around + 1], around[#around + 2] = around[1], around[2]
		list:stroke(around, 2, halo)
	end
	list:shape({ path = { contour } }, color)
end

local function draw_nothing() end
--: is(draw_nothing, elements.DrawFunction)
local function nothing()
	--: returns(elements.Element)
	return { discriminator = "drawing", width = 0, height = 0, draw = draw_nothing, draw_arguments = {} }
end

-- "ctrl+shift+z", as things say which keys they take.
local function pressed_keys(e)
	--: is(e, controls.Key)
	--: returns(String)
	return (e.is_ctrl_pressed and "ctrl+" or "") .. (e.is_alt_pressed and "alt+" or "") .. (e.is_shift_pressed and "shift+" or "") .. (e.is_super_pressed and "super+" or "") .. (e.key_name or "")
end

local function has(all, one)
	--: is(all, Optional(List(String)))
	--: is(one, String)
	--: returns(Boolean)
	for _, other in ipairs(all or NO_NAMES) do
		if other == one then return true end
	end
	return false
end

-- The first button of which ok says so.
local function button_of(all, ok)
	--: is(all, List(things.PageElement))
	--: is(ok, Function({ things.ButtonElement }, { Boolean }))
	--: returns(Optional(things.ButtonElement))
	for _, el in ipairs(all) do
		if el.discriminator == "button" then
			if ok(el) then return el end
		elseif el.discriminator == "group" then
			local button = button_of(el.children, ok)
			if button then return button end
		elseif el.discriminator == "unfold" then
			local button = el.is_open and button_of({ el.content }, ok) or nil
			if button then return button end
		else
			-- In a table there can be any number, of which most aren't here.
		end
	end
	return nil
end

-- Whether Tab gets to anything in it.
local function takes_keys(el)
	--: is(el, things.PageElement)
	--: returns(Boolean)
	if el.discriminator == "group" then
		if el.list_menu_items then return true end
		for _, child in ipairs(el.children) do
			if takes_keys(child) then return true end
		end
		return false
	end
	return el.discriminator ~= "heading" and el.discriminator ~= "text" and el.discriminator ~= "picture"
end

-- Things on one line, `gap` apart, centered on each other: one gives way if there isn't enough room, and one stands at the far
-- end. Logical pixels.
local function line_of(gap, gives, ends)
	--: is(gap, Number)
	--: is(gives, Number)
	--: is(ends, Optional(Number))
	--: returns(elements.LayoutManager)
	local arrangement = {
		measure_intrinsic_widths = function(children)
			local a, b = 0, 0
			for i = 1, children.count do
				local least, width = children.get_child(i):measure_intrinsic_widths()
				a, b = a + (i == gives and least or width), b + width
			end
			local gaps = max(0, children.count - 1) * gap
			return a + gaps, b + gaps
		end,
		place_children = function(children, room)
			local widths, heights, taken, height = {}, {}, max(0, children.count - 1) * gap, 0
			--: is(widths, List(Number))
			--: is(heights, List(Number))
			for i = 1, children.count do
				local _, width = children.get_child(i):measure_intrinsic_widths()
				widths[i] = width
				if i ~= gives then taken = taken + width end
			end
			local least, width = 0, 0
			if gives <= children.count then least, width = children.get_child(gives):measure_intrinsic_widths() end
			widths[gives] = max(least, min(width, room.width - taken))
			for i = 1, children.count do
				local got, h = children.get_child(i):measure(widths[i] or 0, nil)
				widths[i], heights[i], height = got, h, max(height, h)
			end
			local x, all = 0, max(room.height or 0, height)
			for i = 1, children.count do
				local w = widths[i] or 0
				if i == ends then x = max(x, room.width - w) end
				children.get_child(i):set_position(room.is_right_to_left and room.width - x - w or x, (all - (heights[i] or 0)) / 2)
				x = x + w + gap
			end
			return room.width, all
		end,
	}
	--: is(arrangement, elements.LayoutManager)
	return arrangement
end

function M.new(o)
	--: is(o, Options)
	--: returns(Function({ String }, { elements.Element }))
	local person, rtl, asking = o.person, o.person.is_right_to_left, o.ui_state:get_item_query_queue()
	local dresser = dresses.new({ person = person, state = o.ui_state:get_interaction_state(), pictures = o.pictures })
	local em, wear, met, inked, rule_of, box, text_in = dresser.em, dresser.wear, dresser.met, dresser.inked, dresser.rule, dresser.box, dresser.text
	local tables, fills, beside, opened, choosing, viewing, lines, signs, images, planes, unders = {}, {}, {}, {}, {}, {}, {}, {}, {}, {}, {}
	--: is(unders, Map(String, Under))
	--: is(planes, Map(String, Plane))
	--: is(tables, Map(String, Table))
	--: is(fills, Map(looks.StyleRule, elements.ScrollingLayout))
	--: is(beside, Map(looks.StyleRule, elements.LayoutManager))
	--: is(opened, Map(String, Menu))
	--: is(choosing, Map(String, Choosing))
	--: is(viewing, Map(String, bars.ScrollBarState))
	--: is(lines, Map(String, elements.LayoutManager))
	--: is(signs, Map(String, elements.DrawFunction))
	--: is(images, Map(String, Image))

	-- A thing's own mark for conditions.
	local function near_of(kind, look, around, path, off, states)
		--: is(kind, String)
		--: is(look, Optional(looks.StyleRule))
		--: is(around, Around)
		--: is(path, String)
		--: is(off, Optional(Boolean))
		--: is(states, Optional(List(String)))
		--: returns(Near)
		return { kind = kind, name = look and look.name, path = path, chosen = false, open = false, off = off or false, states = states, above = around.near }
	end

	-- Always the same for the same numbers.
	local function line(gap, gives, ends)
		--: is(gap, Number)
		--: is(gives, Number)
		--: is(ends, Optional(Number))
		--: returns(elements.LayoutManager)
		local name = gap .. " " .. gives .. " " .. (ends or 0)
		local made = lines[name] or line_of(gap, gives, ends)
		lines[name] = made
		return made
	end

	-- What draws a mark (ui.control_symbols) into its square; args: the color, and that of its halo or 0
	local function sign(name)
		--: is(name, String)
		--: returns(elements.DrawFunction)
		local known = signs[name]
		if known then return known end
		local mark = marks.get_symbol(name, rtl)
		local function draw(list, w, h, args)
			draw_mark(list, mark, w, h, args[1] or 0, args[2] or 0)
		end
		--: is(draw, elements.DrawFunction)
		signs[name] = draw
		return draw
	end

	-- name: nil for only the room of one.
	local function mark_in(name, ink)
		--: is(name, Optional(String))
		--: is(ink, Ink)
		--: returns(elements.Element)
		local size = marks.get_symbol(name or "tick", rtl).size * ink.size * em
		return { discriminator = "drawing", width = size, height = size, draw = name and sign(name) or draw_nothing, draw_arguments = { ink.color.value, ink.halo and ink.halo.color or 0 } }
	end

	-- Pictures ---------------------------------------------------------------------------------------

	-- Draws the picture as large as it fits.
	local function image_of(name)
		--: is(name, String)
		--: returns(elements.DrawFunction)
		local image, known = dresser.picture(name) or error("nobody handed over the picture " .. name, 0), images[name]
		if known and known.image == image then return known.draw end
		local function draw(list, w, h, corners)
			local x, y, width, height = filling.compute_image_rect("fit", image.width, image.height, w, h, 1)
			local round = #corners > 0
			local into = round and display.new() or list
			into:shape({ x = x, y = y, width = width, height = height }, { discriminator = "image", image = image, x = x, y = y, width = width, height = height })
			if round then list:group(into, { clip_shape = { x = 0, y = 0, width = w, height = h, corners = corners } }) end
		end
		--: is(draw, elements.DrawFunction)
		images[name] = { image = image, draw = draw }
		return draw
	end

	-- look: nil for one that belongs to a button or a link.
	local function picture_of(dress, around, name, label, look, states, key)
		--: is(dress, Dress)
		--: is(around, Around)
		--: is(name, String)
		--: is(label, String)
		--: is(look, Optional(looks.StyleRule))
		--: is(states, Optional(List(String)))
		--: is(key, String)
		--: returns(elements.Element)
		local worn = wear(dress, "picture", look)
		local mask, may = met(worn, near_of("picture", look, around, around.path .. "/" .. tree.path_component_from_key(key), false, states))
		local image = dresser.picture(name) or error("nobody handed over the picture " .. name, 0)
		return dresser.pictured(worn, mask, may, inked(around.ink, rule_of(worn, mask)), { key = key, w = image.width, h = image.height,
			is = label ~= "" and { role = "img", name = label } or nil,
			draw = image_of(name) })
	end

	-- Texts ------------------------------------------------------------------------------------------

	-- A text with what its rule says about a box, if it says anything of that.
	local function words_of(dress, around, kind, look, states, key, words, is, letters)
		--: is(dress, Dress)
		--: is(around, Around)
		--: is(kind, String)
		--: is(look, Optional(looks.StyleRule))
		--: is(states, Optional(List(String)))
		--: is(key, String)
		--: is(words, String)
		--: is(is, Optional(controls.ControlProperties)); is(letters, Optional(String))
		--: returns(elements.Element)
		local worn = wear(dress, kind, look)
		local mask, may = 0, 0
		if #worn.rules.conditions > 0 then
			mask, may = met(worn, near_of(kind, look, around, around.path .. "/" .. tree.path_component_from_key(key), false, states))
		end
		local ink = inked(around.ink, rule_of(worn, mask))
		if words == "" and not worn.boxed and not worn.felt then
			-- As in a page, where a paragraph without words has no line.
			return { discriminator = "group", key = key, control = is, layout_manager = PLAIN, children = {} }
		end
		if not worn.boxed and not worn.felt then return text_in(words, ink, key, is, letters) end
		local children = {}
		--: is(children, List(elements.Element))
		if words ~= "" then children[1] = text_in(words, ink, nil, nil, letters) end
		return box(worn, mask, may, ink, { key = key, is = is, names = NO_NAMES, children = children })
	end

	-- What can be pressed and is called something, with a picture before that and a mark after it. above: what it opens.
	--: Pressed = {
	--:   key = Optional(String), text = String, picture = Optional(String), mark = Optional(String), is = controls.ControlProperties,
	--:   above = Optional(elements.Element),
	--: }
	local function pressed_of(dress, inside, worn, mask, may, d)
		--: is(dress, Dress)
		--: is(inside, Around)
		--: is(worn, Worn)
		--: is(mask, Number)
		--: is(may, Number)
		--: is(d, Pressed)
		--: returns(elements.Element)
		local ink, children, names, picture = inside.ink, {}, {}, d.picture
		--: is(children, List(elements.Element))
		--: is(names, List(String))
		if picture then children[1], names[1] = picture_of(dress, inside, picture, "", nil, nil, "picture"), "picture" end
		children[#children + 1], names[#names + 1] = text_in(d.text, ink, nil, nil), "text"
		if d.mark then children[#children + 1], names[#names + 1] = mark_in(d.mark, ink), "mark" end
		if not picture or not rule_of(worn, mask).layout then
			if #children > 1 then
				children = { { discriminator = "group", layout_manager = line(GAP * ink.size * em, picture and 2 or 1, d.mark and #children or nil), children = children } }
			end
			names = NO_NAMES
		end
		children[#children + 1] = d.above
		-- Browsers have the text of a button in the middle of its height, but not that of a link.
		return box(worn, mask, may, ink, { key = d.key, is = d.is, names = names, middle = picture ~= nil or d.is.role ~= "link", full = picture ~= nil, children = children })
	end

	-- Scrolling --------------------------------------------------------------------------------------

	local function bar_of(path)
		--: is(path, String)
		--: returns(bars.ScrollBarState)
		local bar = viewing[path] or bars.new()
		viewing[path] = bar
		return bar
	end

	-- The thumb of the bar at path; a part of its own, as it changes with each step.
	local thumbs = {}
	--: is(thumbs, Map(String, Function({ String }, { elements.Element })))
	-- across: it goes from side to side.
	local function thumb_of(name, bar, ink, path, across)
		--: is(across, Optional(Boolean))
		--: is(name, String)
		--: is(bar, bars.ScrollBarState)
		--: is(ink, Ink)
		--: is(path, String)
		--: returns(elements.Element)
		local sort = path .. "\n" .. name .. "\n" .. ink.color.value .. (across and " across " or " ") .. (ink.halo and ink.halo.color or 0)
		local known = thumbs[sort]
		if known then return elements.create_part(across and "across" or "bar", known) end
		local function make()
			--: returns(elements.Element)
			local from, to = bar:get_visible_range()
			return { discriminator = "drawing", draw = across and draw_across or draw_thumb, draw_arguments = { from, to, ink.color.value, ink.halo and ink.halo.color or 0 }, width = across and 0 or BAR, height = across and BAR or 0,
				control = behaviors.create_scroll_bar_control({ is_horizontal = across, name = name, scroll_bar_state = bar, min_thumb_length_px = THUMB, on_track_press = function(at)
					bar:scroll_to_fraction(at)
					return true
				end }) }
		end
		thumbs[sort] = make
		return elements.create_part(across and "across" or "bar", make)
	end

	-- What of a rule holds for what is scrolled in the box that has the rest of it.
	local inners = {}
	--: is(inners, Map(looks.StyleRule, Worn))
	local function inner_of(dress, rule)
		--: is(dress, Dress)
		--: is(rule, looks.StyleRule)
		--: returns(Worn)
		local known = inners[rule]
		if known then return known end
		local made = wear(dress, "inside", { layout = rule.layout, padding_inline_rem = rule.padding_inline_rem, padding_block_rem = rule.padding_block_rem, padding_inline_start_rem = rule.padding_inline_start_rem, padding_inline_end_rem = rule.padding_inline_end_rem,
			padding_top_rem = rule.padding_top_rem, padding_bottom_rem = rule.padding_bottom_rem })
		inners[rule] = made
		return made
	end

	-- Menus ------------------------------------------------------------------------------------------

	local function items_of(items)
		--: is(items, List(things.MenuItem))
		--: returns(List(menus.MenuItem))
		local out = {}
		--: is(out, List(menus.MenuItem))
		for i, item in ipairs(items) do
			local more = item.list_submenu_items
			out[i] = { state_names = item.state_names, key = item.key, name = item.text, run = item.press, checked_state = item.checked_state, is_disabled = item.is_disabled, has_separator_above = item.has_separator_above,
				list_submenu_items = more and function() return items_of(more()) end or nil }
		end
		return out
	end

	-- The menu of what is at path, whose items are these at the moment.
	local function menu_at(path, name, items)
		--: is(path, String)
		--: is(name, String)
		--: is(items, Function({}, { List(things.MenuItem) }))
		--: returns(menus.Menu)
		local menu = opened[path]
		if not menu then
			local function now()
				--: returns(List(menus.MenuItem))
				local one = opened[path]
				return items_of(one and one.items() or {})
			end
			menu = { menu = menus.new({ name = name, item_query_queue = asking, timer_queue = o.ui_state:get_timer_queue(), is_right_to_left = rtl, list_items = now }), items = items }
			--: is(menu, Menu)
		end
		menu.items, menu.menu.o.name = items, name
		opened[path] = menu
		return menu.menu
	end

	-- One item of a menu or of what can be chosen. mark: "" for only its room.
	-- letters: the family of fonts that the text is written in; nil: that of everything else. one_line: cut off if it doesn't fit, for rows that are all as high as each other
	local function item_of(dress, inside, path, key, text, mark, is, off, chosen, above, letters, one_line, states)
		--: is(states, Optional(List(String)))
		--: is(one_line, Boolean)
		--: is(letters, Optional(String))
		--: is(dress, Dress)
		--: is(inside, Around)
		--: is(path, String)
		--: is(key, String)
		--: is(text, String)
		--: is(mark, Optional(String))
		--: is(is, controls.ControlProperties)
		--: is(off, Boolean)
		--: is(chosen, Boolean)
		--: is(above, Optional(elements.Element))
		--: returns(elements.Element)
		local worn, near = wear(dress, "item", nil), near_of("item", nil, inside, path .. "/" .. tree.path_component_from_key(key), off, states)
		near.chosen, near.open = chosen, above ~= nil
		local mask, may = met(worn, near)
		local ink = inked(inside.ink, rule_of(worn, mask))
		local children = { { discriminator = "text", text = text, style = dresser.style(ink, letters), color = ink.color.value, text_halo = ink.halo, should_fill_width = true, is_single_line = one_line } }
		--: is(children, List(elements.Element))
		if mark then
			children[2] = mark_in(mark ~= "" and mark or nil, ink)
			children = { { discriminator = "group", layout_manager = line(GAP * ink.size * em, 1, 2), children = children } }
		end
		children[#children + 1] = above
		return box(worn, mask, may, ink, { key = key, is = is, names = NO_NAMES, middle = true, children = children })
	end

	-- A menu that is open, above everything else. path: of what it belongs to.
	local function menu_of(dress, around, menu, path)
		--: is(dress, Dress)
		--: is(around, Around)
		--: is(menu, menus.Menu)
		--: is(path, String)
		--: returns(elements.Element)
		path = path .. "/menu"
		local worn, near = wear(dress, "menu", nil), near_of("menu", nil, around, path, false, nil)
		local mask, may = met(worn, near)
		local rule = rule_of(worn, mask)
		local inside, children, names = { ink = inked(around.ink, rule), path = path .. "/all/all", near = near }, {}, {}
		--: is(inside, Around)
		--: is(children, List(elements.Element))
		--: is(names, List(String))
		for _, item in ipairs(menu.items()) do
			if item.has_separator_above then
				local other = wear(dress, "separator", nil)
				local bits, may_be = met(other, near_of("separator", nil, inside, "", false, nil))
				local ink = inked(inside.ink, rule_of(other, bits))
				children[#children + 1], names[#names + 1] = box(other, bits, may_be, ink, { key = "before " .. item.key, is = { role = "separator" }, names = NO_NAMES, children = {} }), "separator"
			end
			local sub = item.list_submenu_items and menu:get_submenu(item)
			local below = sub and sub:get_open_state() and menu_of(dress, inside, sub, inside.path .. "/" .. tree.path_component_from_key(item.key)) or nil
			local mark = sub and "beside" or item.checked_state and (item.checked_state == "true" and "tick" or "") or nil
			children[#children + 1], names[#names + 1] = item_of(dress, inside, inside.path, item.key, item.name, mark, menu:get_item_control(item),
				item.is_disabled or false, item.checked_state == "true", below, nil, false, item.state_names), "item"
		end
		local _, x, y = menu:get_open_state()
		local function away()
			menu:close()
			return false
		end
		local bar = bar_of(path)
		return dresser.scrolls(worn, mask, may, inside.ink, { key = "menu", is = menu:get_menu_control(), alone = dress.blends, sides = false, within = true, bar = bar,
			thumb = thumb_of(menu.o.name, bar, inside.ink, path),
			view = elements.create_single_element_view(box(inner_of(dress, rule), 0, 0, inside.ink, { names = names, children = children }), arrange.scrolling_list_layout, bar, true),
			-- A press beside it only closes it.
			above = { measure_and_place = menu.parent_menu and arrange.place_beside or x and y and arrange.create_placement_at_point(x, y) or arrange.place_below, on_outside_press = not menu.parent_menu and away or nil } })
	end

	-- Fields and choices -----------------------------------------------------------------------------

	--: Searchable = { label = String, document = Optional(String), searched = searching.SearchableContent }
	local search, field_searches = searching.new(o.ui_state), weak_map() --: is(field_searches, Map(fields.Field, searching.SearchableContent))
	local function search_of(field)
		--: is(field, fields.Field)
		--: returns(searching.SearchableContent)
		local known = field_searches[field]
		if known then return known end
		local new = field_search.new(field, o.ui_state:get_timer_queue()) --: is(new, searching.SearchableContent)
		field_searches[field] = new
		return new
	end
	local function open_field_search(label, field, how)
		--: is(label, String); is(field, fields.Field); is(how, String)
		--: returns()
		search:open(label, search_of(field), how)
	end

	local function field_of(dress, around, el, fills_page)
		--: is(dress, Dress)
		--: is(around, Around)
		--: is(el, things.FieldElement)
		--: is(fills_page, Boolean)
		--: returns(elements.Element)
		local field, path = el.text_field, around.path .. "/" .. tree.path_component_from_key(el.key)
		local several = field.edited_text.multiline
		local worn = wear(dress, "field", el.style_rule)
		local mask, may = met(worn, near_of("field", el.style_rule, around, path .. (several and "/all/all" or "") .. "/field", false, el.state_names))
		local rule = rule_of(worn, mask)
		local ink = inked(around.ink, rule)
		local style = dresser.style(ink, el.font_family, el.tab_width, el.should_indent_wrapped_lines)
		local ed = typing.wear(field, style)
		if several and not field.edited_text.password then field.finds = function(how) open_field_search(el.accessible_name, field, how) end end
		local selection, selection_line = looks.compute_selection_colors(ink.color.value, ink.halo and ink.halo.color)
		if rule.selected_text_background_color then selection, selection_line = rule.selected_text_background_color.value, rule.selected_text_outline_color and rule.selected_text_outline_color.value or nil end
		-- For lines that aren't wrapped.
		local across = several and el.display_options and not el.display_options.should_wrap_lines and bar_of(path .. "/across") or nil
		local text = { discriminator = "text", key = "field", text = several and "" or field.edited_text:text(), style = style, color = ink.color.value, text_halo = ink.halo, editor = ed,
			editor_revision = field:get_edit_revision(), highlight_revision = field:colored(), highlight_colors = field.coloring and (el.highlight_colors or code_colors.get_syntax_colors(ink.color.value)) or nil, selection_color = selection, selection_outline_color = selection_line, caret_color = field:can_change() and ink.color.value or nil, horizontal_scroll_bar = across, display_options = several and el.display_options or nil, line_number_color = several and el.has_line_numbers and dresses.thin(ink.color.value, 0.6) or nil,
			control = typing.edit({ name = el.accessible_name, field = field, on_editing_ended = el.on_editing_ended }) }
		--: is(text, elements.Element)
		local own = { style.size * FIELD_LEAST, style.size * FIELD }
		if not several then
			return box(worn, mask, may, ink, { key = el.key, names = NO_NAMES, middle = true, one = true, own = own, children = { text } })
		end
		local bar = bar_of(path)
		return dresser.scrolls(worn, mask, may, ink, { key = el.key, one = true, own = own, sides = false, bar = bar, high = not fills_page and style.size * LINES or nil,
			view = elements.create_single_element_view(box(inner_of(dress, rule), 0, 0, ink, { names = NO_NAMES, children = { text } }), arrange.single_item_layout, bar, false, fills_page and dress.sheet or nil),
			thumb = thumb_of(el.accessible_name, bar, ink, path), below = across and thumb_of(el.accessible_name, across, ink, path, true) })
	end

	-- What is ticked. mark: nil if it isn't. path: of the check that it belongs to.
	local function tick_box(dress, around, path, mark, off, chosen, states)
		--: is(dress, Dress)
		--: is(around, Around)
		--: is(path, String)
		--: is(mark, Optional(String))
		--: is(off, Boolean)
		--: is(chosen, Boolean)
		--: is(states, List(String))
		--: returns(elements.Element)
		local worn, near = wear(dress, "box", nil), near_of("box", nil, around, path, off, states)
		near.chosen = chosen
		local mask, may = met(worn, near)
		local ink = inked(around.ink, rule_of(worn, mask))
		local size = BOX * ink.size * em
		return dresser.square(worn, mask, may, ink, size, { discriminator = "drawing", width = 0, height = 0, draw = mark and sign(mark) or draw_nothing, draw_arguments = { ink.color.value, ink.halo and ink.halo.color or 0 } })
	end

	-- A box and what it means.
	--: Checking = {
	--:   key = String, text = String, look = Optional(looks.StyleRule), states = List(String), mark = Optional(String), chosen = Boolean,
	--:   off = Boolean, is = controls.ControlProperties,
	--: }
	local function check_of(dress, around, d)
		--: is(dress, Dress)
		--: is(around, Around)
		--: is(d, Checking)
		--: returns(elements.Element)
		local worn, path = wear(dress, "check", d.look), around.path .. "/" .. tree.path_component_from_key(d.key)
		local near = near_of("check", d.look, around, path, d.off, d.states)
		near.chosen = d.chosen
		local mask, may = met(worn, near)
		local rule = rule_of(worn, mask)
		local inside = { ink = inked(around.ink, rule), path = path, near = near }
		--: is(inside, Around)
		local children, names = { tick_box(dress, inside, path, d.mark, d.off, d.chosen, d.states), text_in(d.text, inside.ink, nil, nil) }, { "box", "text" }
		--: is(children, List(elements.Element))
		--: is(names, List(String))
		if not rule.layout then
			children, names = { { discriminator = "group", layout_manager = line(GAP * inside.ink.size * em, 2, nil), children = children } }, NO_NAMES
		end
		return box(worn, mask, may, inside.ink, { key = d.key, is = d.is, names = names, middle = true, children = children })
	end

	local range_sizes = {} --: is(range_sizes, Map(Number, elements.LayoutManager))
	local function range_of(dress, around, el)
		--: is(dress, Dress); is(around, Around); is(el, things.SliderElement)
		--: returns(elements.Element)
		local path = around.path .. "/" .. tree.path_component_from_key(el.key)
		local worn = wear(dress, "range", el.style_rule)
		local mask, may = met(worn, near_of("range", el.style_rule, around, path, el.is_disabled or false, el.state_names))
		local ink = inked(around.ink, rule_of(worn, mask))
		local size, set, value = ink.size * em, el.set_value, el.value
		local arranged = range_sizes[size]
		if not arranged then
			local made = { measure_intrinsic_widths = function() return FIELD_LEAST * size, FIELD * size end, place_children = function(children, room)
				local h = RANGE * size
				children.get_child(1):measure(room.width, h)
				children.get_child(1):set_position(0, 0)
				return room.width, h
			end } --: is(made, elements.LayoutManager)
			arranged, range_sizes[size] = made, made
		end
		local is = { role = "slider", name = el.accessible_name, value_text = el.value_text, is_disabled = el.is_disabled, is_focusable = true, cursor_shape = "pointer", on_pointer_input = function(p)
			if el.is_disabled or p.discriminator ~= "press" and p.discriminator ~= "move" and p.discriminator ~= "release" or p.discriminator == "press" and p.button ~= "left" then return false end
			if p.discriminator ~= "move" or p.button == "left" then set(toolbars.value_from_pointer_input(p), p.discriminator ~= "release") end
			return true
		end, on_key = function(e)
			local by = e.key_name == "left" and (rtl and 0.01 or -0.01) or e.key_name == "right" and (rtl and -0.01 or 0.01) or nil
			local to = e.key_name == "home" and 0 or e.key_name == "end" and 1 or by and max(0, min(1, value + by))
			if el.is_disabled or not to or e.is_ctrl_pressed or e.is_alt_pressed or e.is_shift_pressed then return false end
			set(to, false)
			return true
		end } --: is(is, controls.ControlProperties)
		local color, wave, live = ink.color.value, el.waveform, el.get_live_value
		local drawing = { discriminator = "drawing", width = 0, height = 0, draw = wave and toolbars.get_waveform_draw_function(wave) or toolbars.draw_slider, draw_arguments = { value, color, dresses.thin(color, 0.3), ink.halo and ink.halo.color or 0 } } --: is(drawing, elements.Element)
		if live then drawing = toolbars.create_live_slider_drawing(live, wave, { color, dresses.thin(color, 0.3), ink.halo and ink.halo.color or 0 }) end
		return box(worn, mask, may, ink, { key = el.key, is = is, names = NO_NAMES, middle = true, own = { size * FIELD_LEAST, size * FIELD }, children = { { discriminator = "group", layout_manager = arranged, children = { drawing } } } })
	end

	-- args: the value, its color, that of the rest, that of the outline or 0, and how thick the bar is.
	local function draw_meter(list, w, h, args)
		local value, color, line, outline, thick = args[1] or 0, args[2] or 0, args[3] or 0, args[4] or 0, args[5] or 0
		local y, filled = h / 2 - thick / 2, w * max(0, min(1, value))
		if outline ~= 0 then list:round_rect(-1.5, y - 1.5, w + 3, thick + 3, thick / 2 + 1.5, outline) end
		list:round_rect(0, y, w, thick, thick / 2, line)
		-- A share too small for round ends is still seen as one.
		if filled > 0 then list:round_rect(rtl and w - max(thick, filled) or 0, y, max(thick, filled), thick, thick / 2, color) end
	end
	--: is(draw_meter, elements.DrawFunction)
	-- As a slider's room, so that a line with one or the other is as high. Nothing of it can be pressed, and the keys don't go there.
	local function meter_of(dress, around, el)
		--: is(dress, Dress); is(around, Around); is(el, things.MeterElement)
		--: returns(elements.Element)
		local path = around.path .. "/" .. tree.path_component_from_key(el.key)
		local worn = wear(dress, "meter", el.style_rule)
		local mask, may = met(worn, near_of("meter", el.style_rule, around, path, false, el.state_names))
		local ink = inked(around.ink, rule_of(worn, mask))
		local size, color = ink.size * em, ink.color.value
		local arranged = range_sizes[size]
		if not arranged then
			local made = { measure_intrinsic_widths = function() return FIELD_LEAST * size, FIELD * size end, place_children = function(children, room)
				local h = RANGE * size
				children.get_child(1):measure(room.width, h)
				children.get_child(1):set_position(0, 0)
				return room.width, h
			end } --: is(made, elements.LayoutManager)
			arranged, range_sizes[size] = made, made
		end
		local is = { role = "meter", name = el.accessible_name, value_text = tostring(max(0, min(1, el.value))) } --: is(is, controls.ControlProperties)
		local drawing = { discriminator = "drawing", width = 0, height = 0, draw = draw_meter, draw_arguments = { el.value, color, dresses.thin(color, 0.3), ink.halo and ink.halo.color or 0, METER * size } } --: is(drawing, elements.Element)
		return box(worn, mask, may, ink, { key = el.key, is = is, names = NO_NAMES, middle = true, own = { size * FIELD_LEAST, size * FIELD }, children = { { discriminator = "group", layout_manager = arranged, children = { drawing } } } })
	end

	-- Text and mark: the text gets all the room but that for the mark, and what doesn't fit isn't seen.
	local shut = {}
	--: is(shut, Map(Number, elements.LayoutManager))
	local function shut_of(size)
		--: is(size, Number)
		--: returns(elements.LayoutManager)
		local known = shut[size]
		if known then return known end
		local apart = 2 * marks.get_symbol("down", rtl).size * size
		local made = { measure_intrinsic_widths = function() return apart, apart end, place_children = function(children, room)
			local text, mark = children.get_child(1), children.get_child(2)
			local w = max(0, room.width - apart)
			local _, h = text:measure(w, nil)
			local mw, mh = mark:measure(apart, nil)
			text:set_position(rtl and apart or 0, 0)
			mark:set_position(rtl and 0 or room.width - mw, (h - mh) / 2)
			return room.width, h
		end }
		--: is(made, elements.LayoutManager)
		shut[size] = made
		return made
	end

	local function choose_of(dress, around, el)
		--: is(dress, Dress)
		--: is(around, Around)
		--: is(el, things.SingleChoiceElement)
		--: returns(elements.Element)
		local path, source = around.path .. "/" .. tree.path_component_from_key(el.key), el.item_source
		local spread = things.shows_all_options(el, dress.sheet)
		local kind = spread and "choices" or "one_of"
		local worn, near = wear(dress, kind, el.style_rule), near_of(kind, el.style_rule, around, path, el.is_disabled, el.state_names)
		local kept = choosing[path]
		near.open = kept ~= nil and not spread and kept.select:is_open()
		local mask, may = met(worn, near)
		local rule = rule_of(worn, mask)
		local inside = { ink = inked(around.ink, rule), path = path, near = near }
		--: is(inside, Around)
		if not kept then
			local function now()
				--: returns(things.SingleChoiceElement)
				local one = choosing[path]
				return one and one.el or el
			end
			-- It asks for its source and value anew each time.
			local whole = { count_items = function() return now().item_source.count_items() end, find_key_at = function(i) return now().item_source.find_key_at(i) end,
				find_index_of = function(key) return now().item_source.find_index_of(key) end, get_name = function(key) return now().item_source.get_name(key) end, get_font_family = function(key)
					local letters = now().item_source.get_font_family
					return letters and letters(key) or nil
				end }
			--: is(whole, controls.ItemSource)
			local new = { el = el, radios = radios.new(), bar = bars.new(), option = function() return nothing() end, dress = dress, ink = inside.ink, near = near, value = nil,
				select = selects.new({ name = el.accessible_name, item_source = whole, source_queries = asking:create_queries_for_source(whole), get_selected_key = function() return now().selected_key end,
					on_key_selected = function(key) now().set_selected_key(key) end, is_disabled = function() return now().is_disabled == true end }) }
			--: is(new, Choosing)
			choosing[path] = new
			kept = choosing[path]
		end
		kept.el, kept.select.o.name = el, el.accessible_name
		if spread then
			local o = { name = el.accessible_name, source = source, selected_key = el.selected_key, on_value_changed = el.set_selected_key, disabled = el.is_disabled, is_right_to_left = rtl }
			--: is(o, radios.RadioGroupOptions)
			local children, names = {}, {}
			--: is(children, List(elements.Element))
			--: is(names, List(String))
			for i = 1, source.count_items() do
				local key = source.find_key_at(i)
				if key then
					local chosen = el.selected_key == key
					children[#children + 1], names[#names + 1] = check_of(dress, inside, { key = key, text = source.get_name(key), look = nil, states = { "one" }, mark = chosen and "dot" or nil,
						chosen = chosen, off = el.is_disabled or false, is = kept.radios:get_radio_control(o, key) }), "check"
				end
			end
			return box(worn, mask, may, inside.ink, { key = el.key, is = kept.radios:get_group_control(o), names = names, start = true, children = children })
		end
		local ink, select = inside.ink, kept.select
		local shows = { discriminator = "text", text = el.selected_key and source.get_name(el.selected_key) or "", style = dresser.style(ink, el.selected_key and source.get_font_family and source.get_font_family(el.selected_key) or nil), color = ink.color.value, text_halo = ink.halo, should_fill_width = true, is_single_line = true }
		--: is(shows, elements.Element)
		local children = { { discriminator = "group", layout_manager = shut_of(ink.size * em), children = { shows, mark_in("down", ink) } } }
		--: is(children, List(elements.Element))
		if select:is_open() then
			local over = path .. "/options"
			local menu, menu_near = wear(dress, "menu", nil), near_of("menu", nil, inside, over, false, nil)
			local bits, may_be = met(menu, menu_near)
			local menu_rule = rule_of(menu, bits)
			local within = { ink = inked(ink, menu_rule), path = over, near = menu_near }
			--: is(within, Around)
			if kept.dress ~= dress or kept.ink ~= within.ink or kept.value ~= el.selected_key or kept.near.kind ~= "menu" then
				kept.dress, kept.ink, kept.near, kept.value = dress, within.ink, menu_near, el.selected_key
				kept.option = function(key)
					local is = select:get_option_control(key)
					local element = item_of(dress, within, over .. "/view", key, select.source.get_name(key), is.is_selected and "tick" or "", is, false, is.is_selected == true, nil, select.source.get_font_family and select.source.get_font_family(key) or nil, true)
					element.key = nil
					return element
				end
			end
			local fill = fills[menu_rule] or arrange.create_scrolling_grid_layout(nil, 0, (menu_rule.padding_top_rem or menu_rule.padding_block_rem or 0) * em, (menu_rule.padding_bottom_rem or menu_rule.padding_block_rem or 0) * em)
			fills[menu_rule] = fill
			children[2] = dresser.scrolls(menu, bits, may_be, within.ink, { key = "options", sides = true, bar = kept.bar, most = OPTIONS * em,
				view = { discriminator = "view", key = "view", item_source = select.source, create_item_element = kept.option, scrolling_layout = fill, scroll_bar_state = kept.bar, should_fit_content = true,
					control = select:get_list_control() }, thumb = thumb_of(el.accessible_name, kept.bar, within.ink, over),
				above = { measure_and_place = arrange.place_below, on_outside_press = function()
					select:close()
					return false
				end } })
		end
		return box(worn, mask, may, ink, { key = el.key, is = select:get_button_control(), names = NO_NAMES, middle = true, children = children,
			own = { ink.size * em * FIELD_LEAST, ink.size * em * FIELD }, mark = 2 * marks.get_symbol("down", rtl).size * ink.size * em })
	end

	-- Planes -----------------------------------------------------------------------------------------

	-- The picture of one, as large as there is room.
	local function under_of(el)
		--: is(el, things.PlaneElement)
		--: returns(elements.Element)
		local name = el.picture_name
		if not name then return nothing() end
		local large, known = o.find_large_image and o.find_large_image(name), unders[name]
		local image = not large and (dresser.picture(name) or error("nobody handed over the picture " .. name, 0)) or nil
		if not known or known.large ~= large or known.image ~= image then
			local function draw(list, w, h, _, status)
				local seen, scale = status.visible_box, status.pixels_per_unit
				if large and seen and scale then large:draw(list, w, h, seen, scale)
				elseif image then list:shape({ x = 0, y = 0, width = w, height = h }, { discriminator = "image", image = image, x = 0, y = 0, width = w, height = h }) end
			end
			--: is(draw, elements.DrawFunction)
			known = { large = large, image = image, draw = draw }
			--: is(known, Under)
			unders[name] = known
		end
		local version = 0
		if large then
			large.changes:read("")
			version = large.changes.version
		end
		return { discriminator = "drawing", width = 0, height = 0, needs_visible_box = large ~= nil, draw_arguments = { version }, draw = known.draw }
	end

	-- All that rows and marks are made with beyond what they read: what is so of those around them.
	local function sign_of(near)
		--: is(near, Optional(Near))
		--: returns(String)
		local out = ""
		while near do
			out = out .. near.kind .. " " .. (near.name or "") .. (near.off and " off" or "") .. " " .. table.concat(near.states or NO_NAMES, " ") .. "/"
			near = near.above
		end
		return out
	end

	-- The picture and the marks. path: of all of it.
	local function on_plane(plane, path)
		--: is(plane, Plane)
		--: is(path, String)
		--: returns(elements.Element)
		local el, dress, list = plane.el, plane.dress, plane.el.list_box
		local children, places, area = { under_of(el) }, {}, el.plane_view:get_visible_selected_area()
		--: is(children, List(elements.Element))
		--: is(places, List(surfaces.PlaneArea))
		local over = el.overlay
		if over then children[2], places[1] = { discriminator = "drawing", key = "over", width = 0, height = 0, draw = over.draw, draw_arguments = { over.version }, needs_visible_box = over.needs_visible_box }, { x = 0, y = 0, width = el.content_width, height = el.content_height } end
		local scale = el.placed_elements and el.placed_elements[1] and el.plane_view:get_scale() or 1
		for _, placed_element in ipairs(el.placed_elements or {}) do
			local inside = { placed_element.element } --: is(inside, List(elements.Element))
			-- An empty element that the pointer is over covers the one behind it (ui.input), and what it's over is then the plane.
			if not placed_element.takes_pointer then inside[2] = { discriminator = "group", key = "cover", is_hover_tracked = true, layout_manager = HELD, children = {} } end
			-- It's laid out at the size that it has at 100 %, and drawn at the scale of the plane, so that zooming doesn't wrap its text differently.
			local whole = { discriminator = "group", key = "whole", layout_manager = HELD, clip_border = { border_width_px = 0, corner_radius_px = 0 }, effects = scale ~= 1 and { scale = scale } or nil, children = inside } --: is(whole, elements.Element)
			children[#children + 1], places[#places + 1] = { discriminator = "group", key = "held " .. placed_element.key, layout_manager = held_at(placed_element.width, placed_element.height), should_block_key_propagation = true, children = { whole } }, { x = placed_element.x, y = placed_element.y, width = placed_element.width, height = placed_element.height }
		end
		for _, mark in ipairs(el.marks or {}) do
			local worn = wear(dress, "mark", mark.style_rule)
			local near = { kind = "mark", name = mark.style_rule and mark.style_rule.name, path = path .. "/" .. tree.path_component_from_key(mark.key), chosen = list ~= nil and list.list_options.list_selection:is_key_selected(mark.key), open = false,
				off = false, states = mark.state_names, above = plane.near }
			--: is(near, Near)
			local mask, may = met(worn, near)
			local ink, written, inside = inked(plane.ink, rule_of(worn, mask)), mark.text, {} --: is(inside, List(elements.Element))
			if written and written ~= "" then inside[1] = { discriminator = "text", text = written, style = dresser.style(ink, nil), color = ink.color.value, text_halo = ink.halo, should_fill_width = true, is_single_line = true } end
			children[#children + 1], places[#places + 1] = box(worn, mask, may, ink, { key = mark.key, names = NO_NAMES, children = inside }),
				{ x = mark.x, y = mark.y, width = mark.width, height = mark.height }
		end
		if area then
			local worn = wear(dress, "draft", nil)
			local mask, may = met(worn, { kind = "draft", path = path .. "/draft", chosen = false, open = false, off = false, above = plane.near })
			children[#children + 1], places[#places + 1] = box(worn, mask, may, inked(plane.ink, rule_of(worn, mask)), { names = NO_NAMES, children = {} }), area
		end
		local texts = {}
		--: is(texts, List(String))
		for i, at in ipairs(places) do texts[i] = ("%g %g %g %g"):format(at.x, at.y, at.width, at.height) end
		local text = table.concat(texts, "\n")
		-- Always the same one for the same places.
		if plane.places ~= text then plane.places, plane.arranged = text, arrange.create_plane_content_layout(places, el.content_width, el.content_height) end
		return { discriminator = "group", layout_manager = plane.arranged, children = children }
	end

	-- All that says where held elements are.
	local function held_as_text(placed_elements)
		--: is(placed_elements, Optional(List(surfaces.PlacedElement)))
		--: returns(String)
		local parts = {} --: is(parts, List(String))
		for i, placed_element in ipairs(placed_elements or {}) do parts[i] = ("%s\0%g %g %g %g %s"):format(placed_element.key, placed_element.x, placed_element.y, placed_element.width, placed_element.height, placed_element.takes_pointer and "1" or "0") end
		return table.concat(parts, "\0")
	end

	-- All that says where marks are and how they look.
	local function marks_as_text(marks)
		--: is(marks, Optional(List(surfaces.PlaneMark)))
		--: returns(String)
		local parts = {}
		--: is(parts, List(String))
		for i, mark in ipairs(marks or {}) do
			parts[i] = ("%s\0%s\0%s\0%g %g %g %g\0%s"):format(mark.key, mark.style_rule and mark.style_rule.name or "", table.concat(mark.state_names or NO_NAMES, " "), mark.x, mark.y, mark.width, mark.height, mark.text or "")
		end
		return table.concat(parts, "\0")
	end

	-- The rule of a plane with what it's filled with. The same one for the same list, as what is made of a rule is kept.
	local filled = weak_map() --: is(filled, Map(List(looks.PictureLayer), looks.StyleRule))
	local function plane_look(el)
		--: is(el, things.PlaneElement)
		--: returns(Optional(looks.StyleRule))
		local fills = el.background_images
		if not fills or #fills == 0 then return el.style_rule end
		local rule = filled[fills]
		if rule then return rule end
		local behind = {} --: is(behind, List(looks.BackgroundLayer))
		for i, picture in ipairs(fills) do behind[i] = picture end
		local new = looks.merge_rules(el.style_rule, { background_layers = behind })
		new.name = el.style_rule and el.style_rule.name
		filled[fills] = new
		return new
	end

	local function plane_of(dress, around, el, fills_page)
		--: is(dress, Dress)
		--: is(around, Around)
		--: is(el, things.PlaneElement)
		--: is(fills_page, Boolean)
		--: returns(elements.Element)
		local worn, path = wear(dress, "plane", plane_look(el)), around.path .. "/" .. tree.path_component_from_key(el.key)
		local near = near_of("plane", el.style_rule, around, path, false, el.state_names)
		local mask, may = met(worn, near)
		local ink, bar, kept, sign, given = inked(around.ink, rule_of(worn, mask)), bar_of(path), planes[path], sign_of(near), marks_as_text(el.marks) .. (el.overlay and "\0\0" .. el.overlay.version or "") .. (el.placed_elements and "\0\0\0" .. held_as_text(el.placed_elements) or "")
		if not kept or kept.el.plane_view ~= el.plane_view or kept.el.content_width ~= el.content_width or kept.el.content_height ~= el.content_height or kept.el.picture_name ~= el.picture_name or kept.el.list_box ~= el.list_box or kept.dress ~= dress
			or kept.ink ~= ink or kept.sign ~= sign then
			local plane, w, h, across = el.plane_view, el.content_width, el.content_height, kept and kept.across or bars.new()
			local new = { el = el, dress = dress, ink = ink, sign = sign, near = near, places = "", arranged = arrange.create_plane_content_layout({}, w, h), across = across,
				fill = arrange.scrolling_list_layout, size = function(width, height) return plane:compute_scaled_size(w, h, { width = width, height = height }) end, make = nothing }
			--: is(new, Plane)
			new.fill = arrange.create_plane_layout(plane, w, h, across, path .. "/all", function() return new.el end)
			new.make = function() return on_plane(new, path .. "/all/all") end
			planes[path] = new
			kept = planes[path]
		end
		kept.el, kept.near = el, near
		local view = elements.create_single_element_view(elements.create_part("all", kept.make, given), kept.fill, bar, false)
		if view.discriminator == "view" then view.control, view.reports_content_height = el.plane_view:get_control(el), true else end
		local em_of = dresser.style(ink).size
		return dresser.scrolls(worn, mask, may, ink, { key = el.key, one = true, ring = true, sides = false, bar = bar, high = not fills_page and LINES * em_of or nil,
			own = { 0, TABLE * em }, view = view, thumb = thumb_of(el.accessible_name, bar, ink, path),
			across = { lies_over = el.plane_view.resizable_window ~= nil or el.plane_view.default_fit_mode ~= "whole", size = kept.size, thumb = thumb_of(el.accessible_name, kept.across, ink, path, true) } })
	end

	local named = {}
	--: is(named, Map(String, String))
	-- The documents and texts of a page that can be searched.
	local function searchable(page)
		--: is(page, things.Page)
		--: returns(List(Searchable))
		local documents, found = o.documents, {}
		--: is(found, List(Searchable))
		local function look(all)
			--: is(all, List(things.PageElement))
			--: returns()
			for _, el in ipairs(all) do
				if el.discriminator == "document" then
					local searched = documents and documents(el.document_name).searchable_content
					if searched then found[#found + 1] = { label = el.accessible_name, document = el.document_name, searched = searched } end
				elseif el.discriminator == "field" then
					if el.text_field.edited_text.multiline and not el.text_field.edited_text.password then found[#found + 1] = { label = el.accessible_name, searched = search_of(el.text_field) } end
				elseif el.discriminator == "group" then look(el.children)
				elseif el.discriminator == "unfold" then if el.is_open then look({ el.content }) end
				else end
			end
		end
		look({ page.main_element })
		if page.sidebar then look({ page.sidebar }) end
		look(page.header_elements)
		return found
	end

	-- What the program describes, and the bar while something in there is searched.
	local function described()
		--: returns(things.Page)
		local page = o.page()
		local bar = search:create_search_bar(page.style_sheet)
		if not bar then return page end
		local is_there = false
		for _, one in ipairs(searchable(page)) do is_there = is_there or one.searched == search.searchable_content end
		if not is_there then return page end
		local top = {}
		--: is(top, List(things.PageElement))
		for i, el in ipairs(page.header_elements) do top[i] = el end
		top[#top + 1] = bar
		return { list_menu_items = page.list_menu_items, title = page.title, style_sheet = page.style_sheet, header_elements = top, main_element = page.main_element, sidebar = page.sidebar, dialogs = page.dialogs }
	end

	-- What is searched already, or the document that has the focus, or else the first; whether there is one that can be searched. A text with the focus opens it itself (ui.text_commands).
	local function open_search(mode)
		--: is(mode, String)
		--: returns(Boolean)
		local found, at = searchable(o.page()), o.ui_state:get_interaction_state().focused_path
		local one = found[1]
		for _, el in ipairs(found) do
			for path, name in pairs(named) do if name == el.document and at and texts.starts(at, path .. "/") then one = el end end
			if el.searched == search.searchable_content then one = el break end
		end
		if not one or mode ~= "find" and not one.searched.editable_content then return false end
		search:open(one.label, one.searched, mode)
		return true
	end

	local function document_of(around, el, fills_page)
		--: is(around, Around); is(el, things.DocumentElement); is(fills_page, Boolean)
		--: returns(elements.Element)
		local documents = o.documents
		if not documents then error("nobody has said what the document " .. el.document_name .. " is", 0) end
		if el.style_rule then error("the document " .. el.document_name .. " looks as it says itself, not as a look does", 0) end
		local document_view, path = documents(el.document_name), around.path .. "/" .. tree.path_component_from_key(el.key)
		named[path] = el.document_name
		if document_view.has_fixed_size then return { discriminator = "group", key = el.key, layout_manager = STILL, children = { document_view:create_element("document", false) } } end
		return { discriminator = "group", key = el.key, layout_manager = fills_page and WHOLE or PART, clip_border = { border_width_px = 0, corner_radius_px = 0 }, children = { document_view:create_element("document", not fills_page), thumb_of(el.accessible_name, document_view.scroll_bar_state, around.ink, path) } }
	end

	-- Tables -----------------------------------------------------------------------------------------

	local thing

	-- What a table shows of one thing.
	local function cell_of(dress, around, cell, role)
		--: is(dress, Dress)
		--: is(around, Around)
		--: is(cell, things.TableCell)
		--: is(role, String)
		--: returns(elements.Element)
		local name, el = cell.style_rule.name or "", cell.page_element
		if not el then
			local words = cell.text or ""
			return words_of(dress, around, "cell", cell.style_rule, cell.state_names, name, words, { role = role, name = words })
		end
		local worn, path = wear(dress, "cell", cell.style_rule), around.path .. "/" .. tree.path_component_from_key(name)
		local near = near_of("cell", cell.style_rule, around, path, false, cell.state_names)
		local mask, may = met(worn, near)
		local ink = inked(around.ink, rule_of(worn, mask))
		local within = { ink = ink, path = path, near = near }
		--: is(within, Around)
		local inside = thing(dress, within, el)
		if not worn.boxed and not worn.felt then
			return { discriminator = "group", key = name, control = { role = role }, layout_manager = PLAIN, children = { inside } }
		end
		return box(worn, mask, may, ink, { key = name, is = { role = role }, names = NO_NAMES, children = { inside } })
	end

	-- path: of the table's view.
	local function row_of(kept, path, id)
		--: is(kept, Table)
		--: is(path, String)
		--: is(id, String)
		--: returns(elements.Element)
		local el, dress = kept.el, kept.dress
		local list, states = el.list_box, el.get_row_state_names
		local worn = wear(dress, "row", el.row_style_rule)
		path = path .. "/" .. tree.path_component_from_key(id)
		local near = { kind = "row", name = el.row_style_rule and el.row_style_rule.name, path = path, chosen = list ~= nil and list.list_options.list_selection:is_key_selected(id), open = false, off = false,
			states = states and states(id), above = kept.near }
		--: is(near, Near)
		local mask, may = met(worn, near)
		local around, children, names = { ink = inked(kept.ink, rule_of(worn, mask)), path = path, near = near }, {}, {}
		--: is(around, Around)
		--: is(children, List(elements.Element))
		--: is(names, List(String))
		for i, cell in ipairs(el.create_row_cells(id, false)) do
			children[i], names[i] = cell_of(dress, around, cell, list and "gridcell" or "cell"), cell.style_rule.name or ""
		end
		local is = list and list:get_row_control(id) or { role = "row", name = el.item_source.get_name(id) }
		--: is(is, controls.ControlProperties)
		if list and el.list_menu_items then
			local choice, menu = list.list_options.list_selection, kept.menu
			is.open_context_menu = function(p)
				-- As file managers do: beside what is chosen, it is about the one under the pointer.
				if not choice:is_key_selected(id) then choice:set_selected_keys_and_activate_first({ id }) end
				kept.asked = id
				menu:open_at(p.x, p.y)
			end
			if menu:get_open_state() and kept.asked == id then children[#children + 1] = kept.sheet end
		end
		return box(worn, mask, may, around.ink, { is = is, names = names, children = children })
	end

	local function fill_of(rule)
		--: is(rule, looks.StyleRule)
		--: returns(elements.ScrollingLayout)
		local scrolling_layout, lay = fills[rule], rule.layout
		if scrolling_layout then return scrolling_layout end
		local top, bottom, fill = (rule.padding_top_rem or rule.padding_block_rem or 0) * em, (rule.padding_bottom_rem or rule.padding_block_rem or 0) * em, nil
		--: is(fill, Optional(elements.ScrollingLayout))
		if not lay then fill = arrange.create_scrolling_grid_layout(nil, 0, top, bottom)
		elseif lay.discriminator == "tiles" then fill = arrange.create_scrolling_grid_layout(lay.min_column_width_rem * em, (lay.gap_rem or 0) * em, top, bottom)
		elseif lay.discriminator == "down" then fill = arrange.create_scrolling_grid_layout(nil, (lay.gap_rem or 0) * em, top, bottom)
		else error("the lines of a table can be arranged as down or tiles, not as " .. lay.discriminator, 0) end
		fills[rule] = fill
		return fill
	end

	-- is_main: it has the whole page below what is always there.
	local function table_of(dress, around, el, is_main)
		--: is(dress, Dress)
		--: is(around, Around)
		--: is(el, things.TableElement)
		--: is(is_main, Boolean)
		--: returns(elements.Element)
		local worn, path = wear(dress, "table", el.style_rule), around.path .. "/" .. tree.path_component_from_key(el.key)
		local near = near_of("table", el.style_rule, around, path, false, el.state_names)
		local mask, may = met(worn, near)
		local rule = rule_of(worn, mask)

		local ink, sign, kept = inked(around.ink, rule), sign_of(near), tables[path]
		local bar = kept and kept.bar or bars.new()
		local scrolled = false
		if not is_main and not el.list_box then
			local from, to = bar:get_visible_range()
			scrolled = to - from < 1
		end
		local names = {}
		--: is(names, List(String))
		for i, column in ipairs(el.columns) do names[i] = column.name end
		local columns = table.concat(names, "\0")
		if not kept or kept.columns ~= columns or kept.el.create_row_cells ~= el.create_row_cells or kept.el.row_style_rule ~= el.row_style_rule or kept.el.list_box ~= el.list_box or kept.dress ~= dress or kept.ink ~= ink
			or kept.sign ~= sign or kept.el.content_key ~= el.content_key or kept.el.item_source ~= el.item_source or kept.rule ~= rule then
			if is_main then looks.validate_rule("main", worn.rules.rule) end
			local menu = menu_at(path, el.accessible_name, function()
				local now = tables[path]
				local items = now and now.el.list_menu_items
				return items and items() or {}
			end)
			local inside = path .. "/" .. tree.path_component_from_key(el.content_key or "rows")
			local function item(id)
				--: is(id, String)
				--: returns(elements.Element)
				local now = tables[path]
				return now and row_of(now, inside, id) or text_in("", ink, nil, nil)
			end
			-- A part, as another song that is active changes nothing else on the page.
			local list, fill = el.list_box, fill_of(rule)
			local function view()
				--: returns(elements.Element)
				local is = list and list:get_grid_control() or { role = "table", name = el.accessible_name }
				--: is(is, controls.ControlProperties)
				is.column_names = names
				-- Gray is seen on everything that text with a halo can be on.
				local line, halo = ink.color.value, ink.halo and ink.halo.color
				local frame = list and list:create_selection_frame(halo and 0x50808080 or line % 2 ^ 24 + 0x28 * 2 ^ 24, line, halo)
				if frame then frame.can_start_in_items = not (rule.layout and rule.layout.discriminator == "tiles") end
				is.selection_frame = frame
				-- What was asked for together with showing something else, such as by an undo that ends a search.
				local now = tables[path]
				if now then
					is.should_reveal_active_item = now.shown ~= nil and is.scroll_request_id ~= nil and now.shown ~= is.scroll_request_id
					now.shown = is.scroll_request_id
				end
				return { discriminator = "view", key = el.content_key or "rows", item_source = el.item_source, create_item_element = item, scrolling_layout = fill, scroll_bar_state = bar, should_fit_content = not is_main, reports_content_height = is_main,
					anchored_style_sheet = is_main and dress.sheet or nil,
					control = is }
			end
			local new = { el = el, columns = columns, rule = rule, dress = dress, ink = ink, near = near, sign = sign, bar = bar, menu = menu, view = view,
				thumb = function() return nothing() end, asked = kept and kept.asked, shown = kept and kept.shown,
				sheet = elements.create_part("menu", function() return menu_of(dress, around, menu, inside) end) }
			--: is(new, Table)
			tables[path] = new
			kept = tables[path]
		end
		kept.el, kept.near = el, near
		local part, thumb = elements.create_part("", kept.view), thumb_of(el.accessible_name, bar, ink, path)
		part.key = nil
		if not is_main then
			return dresser.scrolls(worn, mask, may, ink, { key = el.key, sides = true, bar = bar, most = TABLE * em, view = part, thumb = thumb,
				own = { 0, TABLE * em }, ring = scrolled,
				-- Without anything that takes the keys in it, it has to take them itself to be scrolled by them.
				is = scrolled and { role = "group", name = el.accessible_name, is_focusable = true, key_scroll_bar = bar } or nil })
		end
		local arranged = beside[rule] or dresser.around_main(worn, mask)
		beside[rule] = arranged
		local children = { part, thumb }
		--: is(children, List(elements.Element))
		return dresser.main(worn, mask, may, ink, el.key, children, arranged)
	end

	-- Those with others in them ------------------------------------------------------------------------

	local function children_of(dress, inside, all)
		--: is(dress, Dress)
		--: is(inside, Around)
		--: is(all, List(things.PageElement))
		--: returns(List(elements.Element), List(String))
		local children, names = {}, {}
		--: is(children, List(elements.Element))
		--: is(names, List(String))
		for i, child in ipairs(all) do
			children[i], names[i] = thing(dress, inside, child), child.style_rule and child.style_rule.name or child.discriminator
		end
		return children, names
	end

	-- Things, arranged as the rule of what is around them says.
	local function all_of(dress, around, kind, el)
		--: is(dress, Dress)
		--: is(around, Around)
		--: is(kind, String)
		--: is(el, things.GroupElement)
		--: returns(elements.Element)
		local worn, path, items = wear(dress, kind, el.style_rule), around.path .. (el.key ~= "" and "/" .. tree.path_component_from_key(el.key) or ""), el.list_menu_items
		local near = near_of(kind, el.style_rule, around, path, false, el.state_names)
		local mask, may = met(worn, near)
		local rule = rule_of(worn, mask)
		local ink, is = inked(around.ink, rule), el.accessible_name and { role = "group", name = el.accessible_name } or nil
		--: is(is, Optional(controls.ControlProperties))
		local above = nil
		--: is(above, Optional(elements.Element))
		if items then
			if el.key == "" then error("a group with a menu needs a key", 0) end
			local menu = menu_at(path, el.accessible_name or "", items)
			is = { role = "group", name = el.accessible_name, is_focusable = true, open_context_menu = function(p) menu:open_at(p.x, p.y) end }
			if menu:get_open_state() then above = menu_of(dress, around, menu, path) end
		end
		local key = el.key ~= "" and el.key or nil
		if not rule.max_height_rem then
			local children, names = children_of(dress, { ink = ink, path = path, near = near }, el.children)
			children[#children + 1] = above
			return box(worn, mask, may, ink, { key = key, is = is, names = names, children = children, ring = items and not worn.shows, last = kind == "top", alone = kind == "top" and dress.blends,
				behind = kind == "top" and around.behind or nil })
		end
		local bar, stops = bar_of(path), false
		for _, child in ipairs(el.children) do stops = stops or takes_keys(child) end
		local from, to = bar:get_visible_range()
		if not stops and not is and to - from < 1 then is = { role = "group", name = el.accessible_name } end
		if not stops and is and to - from < 1 then is.is_focusable, is.key_scroll_bar = true, bar end
		local children, names = children_of(dress, { ink = ink, path = path .. "/all/all", near = near }, el.children)
		return dresser.scrolls(worn, mask, may, ink, { key = key, is = is, sides = false, bar = bar, ring = is ~= nil and is.is_focusable == true, over = above,
			view = elements.create_single_element_view(box(inner_of(dress, rule), 0, 0, ink, { names = names, children = children }), arrange.scrolling_list_layout, bar, true),
			thumb = thumb_of(el.accessible_name or "", bar, ink, path) })
	end

	local function unfold_of(dress, around, el)
		--: is(dress, Dress)
		--: is(around, Around)
		--: is(el, things.DisclosureElement)
		--: returns(elements.Element)
		local worn, path = wear(dress, "unfold", el.style_rule), around.path .. "/" .. tree.path_component_from_key(el.key)
		local near = near_of("unfold", el.style_rule, around, path, false, el.state_names)
		near.open = el.is_open
		local mask, may = met(worn, near)
		local inside = { ink = inked(around.ink, rule_of(worn, mask)), path = path, near = near }
		--: is(inside, Around)
		local summary, about_summary = wear(dress, "summary", nil), near_of("summary", nil, inside, path .. "/summary", false, nil)
		about_summary.open = el.is_open
		local bits, may_be = met(summary, about_summary)
		local ink = inked(inside.ink, rule_of(summary, bits))
		local children = { box(summary, bits, may_be, ink, { key = "summary", names = NO_NAMES, middle = true,
			is = behaviors.create_disclosure_control({ name = el.text, is_open = el.is_open, set_open = el.set_open }),
			children = { { discriminator = "group", layout_manager = line(GAP * ink.size * em, 2, nil), children = { mark_in(el.is_open and "down" or "beside", ink), text_in(el.text, ink, nil, nil) } } } }) }
		--: is(children, List(elements.Element))
		if el.is_open then children[2] = thing(dress, inside, el.content) end
		return box(worn, mask, may, inside.ink, { key = el.key, names = el.is_open and { "summary", "inside" } or { "summary" }, children = children })
	end

	-- The dialog of that key, if there is one and it is open.
	local function dialog_at(key)
		--: is(key, String)
		--: returns(Optional(things.DialogElement))
		for _, dialog in ipairs(described().dialogs or {}) do
			if dialog.key == key and dialog.is_open then return dialog end
		end
		return nil
	end

	-- What the page passes on to what is in it.
	local function page_ink(dress)
		--: is(dress, Dress)
		--: returns(Around, Worn, Number, Number)
		local worn = wear(dress, "page", nil)
		local near = { kind = "page", name = nil, path = "", chosen = false, open = false, off = false, states = nil, above = nil }
		--: is(near, Near)
		local mask, may = met(worn, near)
		local ink = inked(dresser.ink(1, BLACK, 400, "start"), rule_of(worn, mask))
		return { behind = worn.plate and { draw = worn.draw, draw_arguments = { mask, may, ink.color.value, 0 } } or nil, ink = ink, path = "", near = near }, worn, mask, may
	end

	-- path: of the element around it.
	local function dialog_of(dress, path, el)
		--: is(dress, Dress)
		--: is(path, String)
		--: is(el, things.DialogElement)
		--: returns(elements.Element)
		-- In a page it stands after all others, wherever it was opened from.
		local above = page_ink(dress)
		path = path .. "/" .. tree.path_component_from_key(el.key)
		local worn = wear(dress, "dialog", el.style_rule)
		local near = near_of("dialog", el.style_rule, above, path, false, el.state_names)
		local mask, may = met(worn, near)
		local rule = rule_of(worn, mask)
		local ink, bar = inked(above.ink, rule), bar_of(path)
		local within = { ink = ink, path = path .. "/all/all", near = near }
		--: is(within, Around)
		local children, names = children_of(dress, within, el.children)
		return dresser.scrolls(worn, mask, may, ink, { key = el.key, sides = false, within = true, bar = bar, is = behaviors.create_dialog_control({ name = el.accessible_name, close = el.close }),
			view = elements.create_single_element_view(box(inner_of(dress, rule), 0, 0, ink, { names = names, children = children }), arrange.scrolling_list_layout, bar, true),
			thumb = thumb_of(el.accessible_name, bar, ink, path), alone = dress.blends, above = { measure_and_place = arrange.place_centered, on_outside_press = nil } })
	end

	-- The first button that opens the dialog of that key.
	local function opener_of(key)
		--: is(key, String)
		--: returns(Optional(things.ButtonElement))
		local page = described()
		local all = {}
		--: is(all, List(things.PageElement))
		for i, el in ipairs(page.header_elements) do all[i] = el end
		all[#all + 1] = page.main_element
		if page.sidebar then all[#all + 1] = page.sidebar end
		return button_of(all, function(el) return el.opened_dialog_key == key end)
	end

	local function button(dress, around, el)
		--: is(dress, Dress)
		--: is(around, Around)
		--: is(el, things.ButtonElement)
		--: returns(elements.Element)
		local worn, path, name, items, press = wear(dress, "button", el.style_rule), around.path .. "/" .. tree.path_component_from_key(el.key), el.accessible_name or el.text, el.list_menu_items, el.press
		local near, menu = near_of("button", el.style_rule, around, path, el.is_disabled, el.state_names), items and menu_at(path, name, items) or nil
		near.open = menu ~= nil and menu:get_open_state()
		local mask, may = met(worn, near)
		local inside = { ink = inked(around.ink, rule_of(worn, mask)), path = path, near = near }
		--: is(inside, Around)
		if menu then
			local is = menu:get_button_control()
			is.is_disabled = el.is_disabled
			return pressed_of(dress, inside, worn, mask, may, { key = el.key, text = el.text, picture = el.picture_name, mark = "down", is = is,
				-- In a page it stands beside the button and not in it.
				above = menu:get_open_state() and menu_of(dress, around, menu, path) or nil })
		end
		local dialog, above = el.opened_dialog_key and dialog_at(el.opened_dialog_key), nil
		--: is(above, Optional(elements.Element))
		if dialog then
			local first = opener_of(dialog.key)
			if first and first.key == el.key then above = dialog_of(dress, path, dialog) end
		end
		return pressed_of(dress, inside, worn, mask, may, { key = el.key, text = el.text, picture = el.picture_name, above = above,
			is = behaviors.create_button_control({ name = name, is_disabled = el.is_disabled, press = function() if press then press() end end }) })
	end

	function thing(dress, around, el)
		--: is(dress, Dress)
		--: is(around, Around)
		--: is(el, things.PageElement)
		--: returns(elements.Element)
		if el.discriminator == "heading" then
			return words_of(dress, around, "heading", el.style_rule, el.state_names, el.key, el.text, { role = "heading", name = el.text })
		elseif el.discriminator == "text" then
			local role = el.progress and "progressbar" or el.live_region_politeness
			return words_of(dress, around, "text", el.style_rule, el.state_names, el.key, el.text, role and { role = role, name = el.progress and el.accessible_name or el.text, value_text = el.progress and tostring(el.progress) or nil } or nil, el.font_family)
		elseif el.discriminator == "picture" then
			return picture_of(dress, around, el.picture_name, el.alternative_text, el.style_rule, el.state_names, el.key)
		elseif el.discriminator == "link" then
			local worn, path, to, open = wear(dress, "link", el.style_rule), around.path .. "/" .. tree.path_component_from_key(el.key), el.target_url, o.open
			if not things.is_allowed_link_url(to) then error("a link can't lead to " .. to, 0) end
			local near = near_of("link", el.style_rule, around, path, false, el.state_names)
			local mask, may = met(worn, near)
			return pressed_of(dress, { ink = inked(around.ink, rule_of(worn, mask)), path = path, near = near }, worn, mask, may, { key = el.key, text = el.text,
				picture = el.picture_name, is = behaviors.create_link_control({ name = el.accessible_name or el.text, follow = function() if open then open(to) end end }) })
		elseif el.discriminator == "button" then
			return button(dress, around, el)
		elseif el.discriminator == "field" then
			return field_of(dress, around, el, false)
		elseif el.discriminator == "check" then
			local states = { el.checked_state == "mixed" and "mixed" or nil }
			--: is(states, List(String))
			for _, state in ipairs(el.state_names or {}) do states[#states + 1] = state end
			return check_of(dress, around, { key = el.key, text = el.text, look = el.style_rule, states = states, chosen = el.checked_state == "true", off = el.is_disabled or false,
				mark = el.checked_state == "true" and "tick" or el.checked_state == "mixed" and "dash" or nil,
				is = behaviors.create_checkbox_control({ name = el.accessible_name or el.text, checked_state = el.checked_state, set_checked = el.set_checked, is_disabled = el.is_disabled }) })
		elseif el.discriminator == "one_of" then
			return choose_of(dress, around, el)
		elseif el.discriminator == "range" then
			return range_of(dress, around, el)
		elseif el.discriminator == "meter" then
			return meter_of(dress, around, el)
		elseif el.discriminator == "unfold" then
			return unfold_of(dress, around, el)
		elseif el.discriminator == "group" then
			return all_of(dress, around, "group", el)
		elseif el.discriminator == "plane" then
			return plane_of(dress, around, el, false)
		elseif el.discriminator == "document" then return document_of(around, el, false)
		else
			return table_of(dress, around, el, false)
		end
	end

	-- The page ---------------------------------------------------------------------------------------

	-- What the page is and looks like, for what is in it.
	-- path: of the elements around what is in it.
	local function page_now(path)
		--: is(path, String)
		local page = described()
		local dress = dresser.of(page.style_sheet)
		local around, worn, mask, may = page_ink(dress)
		around.path = path
		return { page = page, dress = dress, worn = worn, mask = mask, may = may, around = around }
	end

	-- A main that isn't a table scrolls as a whole, so it is the only item of a view.
	local ONE = { count_items = function() return 1 end, find_key_at = function() return "all" end, find_index_of = function(key) return 1, key == "all" end,
		get_name = function() return "" end }
	--: is(ONE, controls.ItemSource)
	local bar = bars.new()
	local function main_of()
		--: returns(elements.Element)
		local p = page_now("/main/all/all")
		return thing(p.dress, p.around, p.page.main_element)
	end
	local function side_of()
		--: returns(elements.Element)
		local p = page_now("/side/all/all")
		return p.page.sidebar and thing(p.dress, p.around, p.page.sidebar) or { discriminator = "group", layout_manager = PLAIN, children = {} }
	end
	local side_bar, BESIDE = bars.new(), arrange.create_sidebar_layout(22 * em, 48 * em)
	local MAIN = dresser.around_main(wear(dresser.of({}), "inside", nil), 0)

	local looked = elements.create_part("", function()
		local p = page_now("")
		local page, dress, main, ink = p.page, p.dress, p.page.main_element, p.around.ink
		local children = { all_of(dress, p.around, "top", { discriminator = "group", key = "", children = page.header_elements }) }
		--: is(children, List(elements.Element))
		if main.discriminator == "table" then children[2] = table_of(dress, p.around, main, true)
		elseif main.discriminator == "field" and main.text_field.edited_text.multiline then
			-- What sticks out of it as it is turned or larger doesn't lie over the top.
			children[2] = { discriminator = "group", layout_manager = ALONE, clip_border = { border_width_px = 0, corner_radius_px = 0 }, children = { field_of(dress, p.around, main, true) } }
		elseif main.discriminator == "plane" then
			children[2] = { discriminator = "group", layout_manager = ALONE, clip_border = { border_width_px = 0, corner_radius_px = 0 }, children = { plane_of(dress, p.around, main, true) } }
		elseif main.discriminator == "document" then children[2] = document_of(p.around, main, true)
		else
			children[2] = { discriminator = "group", key = "main", layout_manager = MAIN, children = {
				{ discriminator = "view", key = "all", item_source = ONE, create_item_element = main_of, scrolling_layout = arrange.scrolling_list_layout, scroll_bar_state = bar, anchored_style_sheet = dress.sheet },
				thumb_of(page.title, bar, ink, "main"),
			} }
		end
		local about = children[2]
		if about and about.discriminator == "group" then about.has_initial_focus = true else end
		local side = things.get_sidebar(page)
		local only = side and #side.children == 1 and not side.style_rule and side.children[1] or nil
		if only and only.discriminator == "table" then
			children[3] = { discriminator = "group", key = "side", layout_manager = ALONE, clip_border = { border_width_px = 0, corner_radius_px = 0 }, children = { table_of(dress, p.around, only, true) } }
		else end
		if side and not children[3] then
			children[3] = { discriminator = "group", key = "side", layout_manager = MAIN, clip_border = { border_width_px = 0, corner_radius_px = 0 }, children = {
				{ discriminator = "view", key = "all", item_source = ONE, create_item_element = side_of, scrolling_layout = arrange.scrolling_list_layout, scroll_bar_state = side_bar, anchored_style_sheet = dress.sheet },
				thumb_of(side.accessible_name or page.title, side_bar, ink, "side"),
			} }
		end
		local all = { { discriminator = "group", layout_manager = side and BESIDE or SPLIT, children = children } }
		--: is(all, List(elements.Element))
		for _, dialog in ipairs(page.dialogs or {}) do
			if dialog.is_open and not opener_of(dialog.key) then all[#all + 1] = dialog_of(dress, "", dialog) end
		end
		return box(p.worn, p.mask, p.may, ink, { names = NO_NAMES, children = all,
			is = { role = "group", name = page.title, on_key = function(e)
				local keys = pressed_keys(e)
				local function ok(el)
					--: is(el, things.ButtonElement)
					--: returns(Boolean)
					return has(el.shortcuts, keys)
				end
				local found = button_of(page.header_elements, ok) or button_of({ main, side }, ok)
				for _, item in ipairs(not found and page.list_menu_items and page.list_menu_items() or {}) do
					if has(item.shortcuts, keys) then
						if item.press and not item.is_disabled and not e.is_repeat then item.press() end
						return true
					end
				end
				local mode = SEARCHES[keys or ""]
				if not found then return mode ~= nil and open_search(mode) end
				if found.press and not found.is_disabled and not e.is_repeat then found.press() end
				return true
			end } })
	end)
	looked.key, looked.is_page_root = nil, true
	-- Made again only for another description, and not because somebody points at something: elements.View's holds.
	return function()
		described()
		return looked
	end
end

return M
