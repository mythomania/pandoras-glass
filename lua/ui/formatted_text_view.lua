-- A formatted text (ui.page_description) in a window: the elements that ui.markup makes for a page, laid out by lua/pages in the look of the window. It is as high as what is in it, and what is around it scrolls.
--
--   views.new(person, ui_state, path, open, get_picture, get_code_ranges) -> View; one for each place, for as long as it's there. path: of the element that `part` gives. open: follows an address. get_code_ranges: as for ui.markup
--   view:update(content_blocks, ink, em, gap_rem, get_rule): what is to be there now
--     ink: of the text around it. em: how many logical pixels 1rem is. gap_rem: between the blocks, nil: the usual one
--     get_rule(kind, link_path): the rule that holds for a part now, nil: the look has none. link_path: of a link that was laid out, for whether somebody points at it
--   view.part: its element and what Ctrl+F looks through (pages.document_element)
local code_colors = require("ui.code_colors")
local colorers = require("writing.syntax_highlighter")
local documents = require("documents.document")
local dresses = require("ui.window_styles")
local elements = require("ui.elements")
local formatted = require("ui.formatted_text_styles")
local keeping = require("ui.persistent_state")
local looks = require("ui.style_sheets")
local markup = require("ui.markup")
local page_fonts = require("pages.fonts")
local paints = require("draw.gradients_and_images")
local parts = require("pages.document_element")
local tree = require("pages.dom_tree")
local viewings = require("pages.document_view")

local M = {}

-- What was known of the code when the elements were made.
--: KnownCode = { code_block = documents.Code, known_ranges = Optional(List(colorers.HighlightedRange)) }

local View = {}
View.__index = View

local function css_color(color)
	--: is(color, looks.Color)
	--: returns(String)
	return color == looks.INK and "currentcolor" or color == looks.NONE and "transparent" or looks.hex(color.value)
end

-- As ui.styles writes it for a page.
local function halo_css(width_em, color)
	--: is(width_em, Number); is(color, String)
	--: returns(String)
	if width_em <= 0 then return "text-shadow: none" end
	local one = ("0 0 %gem %s"):format(width_em * 1.5, color)
	return "text-shadow: " .. table.concat({ one, one, one, one }, ", ")
end

-- A rule whose conditions are settled, as CSS that lua/pages knows; ui.styles says the same for a page. text_px: how large letters of the size 1 are, which isn't em if the person has chosen another size for these fonts.
local function declarations(rule, em, text_px, is_rtl)
	--: is(rule, looks.Rule); is(em, Number); is(text_px, Number); is(is_rtl, Boolean)
	--: returns(String)
	local out = {}
	--: is(out, List(String))
	local function length(name, value)
		--: is(name, String); is(value, Optional(Number))
		--: returns()
		if value then out[#out + 1] = ("%s: %gpx"):format(name, value * em) end
	end
	length("padding-inline-start", rule.padding_inline_start_rem or rule.padding_inline_rem)
	length("padding-inline-end", rule.padding_inline_end_rem or rule.padding_inline_rem)
	length("padding-top", rule.top or rule.padding_block_rem)
	length("padding-bottom", rule.bottom or rule.padding_block_rem)
	length("min-width", rule.min_width_rem)
	length("max-width", rule.max_width_rem)
	length("min-height", rule.min_height_rem)
	length("max-height", rule.max_height_rem)
	if rule.size then out[#out + 1] = ("font-size: %gpx"):format(rule.size * text_px) end
	length("border-radius", rule.corner_radius_rem)
	if rule.weight then out[#out + 1] = ("font-weight: %d"):format(rule.weight) end
	if rule.color then out[#out + 1] = "color: " .. css_color(rule.color) end
	if rule.text_halo then out[#out + 1] = halo_css(rule.text_halo.width_em, css_color(rule.text_halo.color)) end
	if rule.align then out[#out + 1] = "text-align: " .. (rule.align == "center" and "center" or (rule.align == "end") == is_rtl and "left" or "right") end
	if rule.fill then out[#out + 1] = "background-color: " .. css_color(rule.fill) end
	if rule.line then out[#out + 1] = "border: 1px solid " .. css_color(rule.line) end
	local shadows = rule.shadows
	if shadows then
		local all = {}
		--: is(all, List(String))
		for i = #shadows, 1, -1 do
			local s = shadows[i]
			if s then all[#all + 1] = ("%s%gpx %gpx %gpx %gpx %s"):format(s.inside and "inset " or "", s.x * em, s.y * em, s.blur * em, (s.spread or 0) * em, css_color(s.color)) end
		end
		out[#out + 1] = "box-shadow: " .. (#all > 0 and table.concat(all, ", ") or "none")
	end
	return table.concat(out, "; ")
end

local SELECTORS = { heading = ":is(h1, h2, h3, h4, h5, h6)", text = "p", picture = "img", link = "a" }
--: is(SELECTORS, Map(String, String))
for i = 1, 6 do SELECTORS[("heading_%d"):format(i)] = ("h%d"):format(i) end

-- What ui.styles takes away from browsers for a page.
local RESET = [[
body, h1, h2, h3, h4, h5, h6, p, pre { margin: 0; padding: 0; }
h1, h2, h3, h4, h5, h6 { font-size: 1em; }
h1, h2, h3, h4, h5, h6, p, pre { white-space: pre-wrap; overflow-wrap: break-word; }
h1, h2, h3, h4, h5, h6, p, pre { unicode-bidi: plaintext; }
a { color: inherit; }
summary > p { display: inline; }
]]

function M.new(person, ui_state, path, open, get_picture, get_code_ranges)
	--: is(person, elements.Person); is(ui_state, keeping.Kept); is(path, String); is(open, Function({ String }, {})); is(get_picture, Function({ String }, { paints.Image })); is(get_code_ranges, Optional(markup.GetCodeRanges))
	--: returns(View)
	-- The weight is part of the name, as the program's own lists have one each.
	local lists = page_fonts.of_lists(function(families)
		local letters, weight = (families[1] or ""):match("^(%a*)(%d+)$")
		local lettered = person.lettered
		local own = letters == "fixed" and lettered and lettered(16, "fixed") or nil
		return (own or person.style(16, tonumber(weight) or 400)).fonts
	end)
	local held = {}
	--: is(held, Map(String, paints.Image))
	local viewing = viewings.new({ fonts = { of = function(families, weight, is_italic)
		local letters = families[1] == "fixed" and "fixed" or ""
		-- Only the regular letters of code are known to be there; the list makes bold ones of them.
		if letters == "fixed" then return lists.of({ "fixed400" }, weight, is_italic) end
		-- Without fonts of other weights, the list has bold letters of its own.
		if not person.has_weights then return lists.of({ "400" }, weight, is_italic) end
		return lists.of({ ("%d"):format(weight) }, 400, is_italic)
	end }, math_families = {}, get_document_style = function() error("a formatted text has the look of its page", 0) end, is_dark = function() return person.dark or false end,
		colored = function() return nil end, get_image = function(name) return held[name] end, is_clear = true, follow = open })
	local function screen()
		--: returns(parts.Screen)
		return { w = 0, h = 0, density = 1 }
	end
	local part = parts.new(viewing, { name = function() return "" end, ui_state = ui_state, scroll_position_key = path, screen = screen, ring = 0, reveal_piece = function(key, is_start)
		ui_state:state():bring_into_view(path .. "/pieces/" .. key, is_start)
	end })
	local self = setmetatable({ person = person, path = path, get_picture = get_picture, get_code_ranges = get_code_ranges, viewing = viewing, part = part, held = held, codes = {}, nodes = {}, content_blocks = nil, sheet = "", worn = "" }, View)
	--: is(self.content_blocks, Optional(List(documents.Block))); is(self.codes, List(KnownCode)); is(self.nodes, List(markup.HtmlNode))
	return self
end

-- Which kinds of parts, whose rules can have a color, an element is.
local PART_KINDS = { ul = { "text_list" }, ol = { "text_list" }, li = { "text_list_item" }, blockquote = { "text_quote" }, pre = { "text_code_block" }, table = { "text_table" }, td = { "text_cell" }, th = { "text_cell", "text_heading_cell" } }
--: is(PART_KINDS, Map(String, List(String)))
local NOTES = { "text_notes" }
--: is(NOTES, List(String))

-- The same elements as in a page. classes: which class each link has, in their order. ink: the color of the text, and get_rule(kind) what changes it for a part. What is colored in code says which of the
-- default colors fits there.
local function create_tree(nodes, classes, ink, get_rule)
	--: is(nodes, List(markup.HtmlNode)); is(classes, List(String)); is(ink, Number); is(get_rule, Function({ String }, { Optional(looks.Rule) }))
	--: returns(tree.Page)
	local root, body, count = tree.element("html", {}, -1), tree.element("body", {}, -1), 0
	tree.append_child(root, tree.element("head", {}, -1))
	tree.append_child(root, body)
	local function add(into, all, around)
		--: is(into, tree.Element); is(all, List(markup.HtmlNode)); is(around, Number)
		--: returns()
		for _, node in ipairs(all) do
			if node.discriminator == "words" then tree.append_child(into, tree.text(node.text)) else
				local attributes = {}
				--: is(attributes, Map(String, String))
				for _, one in ipairs(node.attributes) do attributes[one[1]] = one[2] end
				if node.tag == "a" then
					count = count + 1
					attributes["data-link"], attributes.class = ("%d"):format(count), classes[count]
				end
				if attributes["data-syntax"] then attributes["data-on"] = code_colors.is_light(around) and "dark" or "light" end
				local inside = around
				for _, kind in ipairs(attributes.role == "doc-endnotes" and NOTES or PART_KINDS[node.tag] or {}) do
					local rule = get_rule(kind)
					local color = rule and rule.color
					if color and color ~= looks.INK and color ~= looks.NONE then inside = color.value end
				end
				local own = tree.element(node.tag, attributes, -1)
				tree.append_child(into, own)
				add(own, node.children, inside)
			end
		end
	end
	add(body, nodes, ink)
	return { root = root, quirks = "no" }
end

function View:update(content_blocks, ink, em, gap_rem, get_rule)
	--: is(content_blocks, List(documents.Block)); is(ink, dresses.Ink); is(em, Number); is(gap_rem, Optional(Number))
	--: is(get_rule, Function({ String, Optional(String) }, { Optional(looks.Rule) }))
	--: returns()
	-- The ring around a link with the focus
	self.part.options.ring = ink.color.value
	local person, held, color, get_code_ranges = self.person, self.held, ink.color.value, self.get_code_ranges
	local is_other = self.content_blocks ~= content_blocks
	if not is_other then
		for name, image in pairs(held) do is_other = self.get_picture(name) ~= image or is_other end
		for _, one in ipairs(self.codes) do is_other = get_code_ranges ~= nil and get_code_ranges(one.code_block) ~= one.known_ranges or is_other end
	end
	if is_other then
		self.codes = {}
		for name in pairs(held) do held[name] = nil end
	end
	local nodes = not is_other and self.nodes or markup.formatted_text_nodes(content_blocks, "", function(name, label, title)
		held[name] = self.get_picture(name)
		local own = { { "src", name }, { "alt", label } }
		--: is(own, List(markup.Attribute))
		if title then own[#own + 1] = { "title", title } end
		return { discriminator = "element", tag = "img", attributes = own, children = {} }
	end, function(code)
		local ranges = get_code_ranges and get_code_ranges(code)
		local one = { code_block = code, known_ranges = ranges }
		--: is(one, KnownCode)
		self.codes[#self.codes + 1] = one
		return ranges
	end)
	self.nodes = nodes
	local lettered = person.lettered
	local text_px, code = person.style(16).size, lettered and lettered(16, "fixed") or nil
	local code_px = code and code.size or text_px
	local is_rtl = person.rtl
	local faint = looks.hex(0x59 * 2 ^ 24 + color % 2 ^ 24)
	local halo = ink.halo
	local css = { ("html { font-size: %gpx; }"):format(em), RESET,
		("body { font: %d %gpx plain; color: %s; text-align: %s; direction: %s; %s }"):format(ink.weight, ink.size * text_px, looks.hex(color), ink.align == "center" and "center" or (ink.align == "end") == is_rtl and "left" or "right", is_rtl and "rtl" or "ltr",
			halo and halo_css(halo.width_em, looks.hex(halo.color)) or ""),
		formatted.format_sheet("body", faint, ("font: 400 %gem fixed; tab-size: 4;"):format(code_px / text_px)) }
	--: is(css, List(String))
	for _, one in ipairs(code_colors.syntax_defaults) do
		local selector = formatted.get_selector(one.syntax_kind)
		css[#css + 1] = ('body :where(%s[data-on="light"]) { color: %s; }'):format(selector, looks.hex(one.on_light))
		css[#css + 1] = ('body :where(%s[data-on="dark"]) { color: %s; }'):format(selector, looks.hex(one.on_dark))
	end
	if gap_rem then css[#css + 1] = ("body > * + * { margin-top: %gpx; }"):format(gap_rem * em) end
	for _, kinds in ipairs({ formatted.SHARED, formatted.PARTS }) do
		for _, kind in ipairs(kinds) do
			local rule = get_rule(kind, nil)
			if rule then
				local selector = SELECTORS[kind] or ":is(" .. formatted.get_selector(kind) .. ")"
				css[#css + 1] = "body " .. selector .. " { " .. declarations(rule, em, (kind == "text_code" or kind == "text_code_block") and code_px or text_px, is_rtl) .. " }"
				local layout = rule.layout
				local gap = layout and layout.discriminator == "down" and formatted.CONTAINERS[kind] and (layout.gap_rem or 0) or nil
				if gap then css[#css + 1] = ("body %s > * + * { margin-top: %gpx; }"):format(selector, gap * em) end
			end
		end
	end
	local sheet = table.concat(css, "\n")
	local function wear(classes, worn)
		--: is(classes, List(String)); is(worn, String)
		--: returns()
		self.sheet, self.worn, self.content_blocks = sheet, worn, content_blocks
		local source = { discriminator = "tree", create_tree = function() return create_tree(nodes, classes, color, function(kind) return get_rule(kind, nil) end) end, tree_sheet = sheet .. worn }
		--: is(source, viewings.Source)
		self.viewing:set_source(source, true)
	end
	if is_other or self.sheet ~= sheet then wear({}, "") end
	-- Links can look different while somebody points at them. Where they are is known only once they are laid out, whatever the width.
	local classes, seen, rules = {}, {}, {}
	--: is(classes, List(String)); is(seen, Map(String, String)); is(rules, List(String))
	if not get_rule("link", nil) then return end
	for _, key in ipairs(self.viewing:keys()) do
		local piece = self.viewing:get_block_layout(key)
		for i, lead in ipairs(piece and piece.leads or {}) do
			local number = tonumber(lead.element.attributes["data-link"] or "")
			local rule = number and get_rule("link", ("%s/pieces/%s/link %d"):format(self.path, key, i))
			if number and rule then
				local own = declarations(rule, em, text_px, is_rtl)
				local class = seen[own]
				if not class then
					class = ("link-%d"):format(#rules + 1)
					seen[own], rules[#rules + 1] = class, "\nbody a." .. class .. " { " .. own .. " }"
				end
				classes[number] = class
			end
		end
	end
	if #rules > 1 or self.worn ~= "" then
		local worn = table.concat(rules) .. "/* " .. table.concat(classes, " ") .. " */"
		if worn ~= self.worn then wear(classes, worn) end
	end
end

M.View = View

return M
