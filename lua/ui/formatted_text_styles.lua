-- How formatted texts (ui.page_description) look, in a window and in a page: the kinds of their parts for the rules of a look, and what holds as long as a look says nothing.
-- ui.styles puts it into the style sheet of a page, and ui.formatted_text_view lays it out in a window with lua/pages. So everything here is CSS that those know (docs/pages.md).
--
--   formatted.PARTS: the kinds of parts, in the order in which their rules are written. formatted.get_selector(kind): which elements of ui.markup these are
--   formatted.CONTAINERS, formatted.SHARED: the parts with blocks in them, and the kinds that are elsewhere in a UI, too
--   formatted.format_sheet(inside, faint, fixed) -> CSS of what holds as long as a look says nothing
--   formatted.format_syntax_sheet(inside) -> CSS of the colors of code as long as a look says nothing, for browsers. ui.formatted_text_view chooses them itself, since lua/pages doesn't know such colors
--   formatted.validate_sheet(sheet): an error if a part can't look so in both
local code_colors = require("ui.code_colors")
local looks = require("ui.style_sheets")

local M = {}

-- text_line: a line across. text_notes: the footnotes at the end. Those of ui.code_colors are for what is colored in code.
M.PARTS = { "text_list", "text_list_item", "text_quote", "text_code", "text_code_block", "text_table", "text_cell", "text_heading_cell", "text_notes", "text_line" }
--: is(M.PARTS, List(String))
for _, kind in ipairs(code_colors.SYNTAX_KINDS) do M.PARTS[#M.PARTS + 1] = kind end
local SELECTORS = { text_list = "ul, ol", text_list_item = "li", text_quote = "blockquote", text_code = ":not(pre) > code", text_code_block = "pre", text_table = "table", text_cell = "td, th", text_heading_cell = "th", text_notes = '[role="doc-endnotes"]', text_line = "hr" }
--: is(SELECTORS, Map(String, String))
for _, kind in ipairs(code_colors.SYNTAX_KINDS) do SELECTORS[kind] = '[data-syntax="' .. kind .. '"]' end
-- Those that have blocks in them, between which their arrangement says how much room there is.
M.CONTAINERS = { formatted_text = true, text_list = true, text_list_item = true, text_quote = true, text_cell = true, text_heading_cell = true, text_notes = true }
--: is(M.CONTAINERS, Map(String, Boolean))
-- Kinds that are also outside of formatted texts.
M.SHARED = { "heading", "heading_1", "heading_2", "heading_3", "heading_4", "heading_5", "heading_6", "text", "picture", "link" }
--: is(M.SHARED, List(String))

function M.get_selector(kind)
	--: is(kind, String)
	--: returns(String)
	return SELECTORS[kind] or ""
end

-- What holds for the parts as long as a look says nothing. inside: the element of the text. faint: the color of its lines. fixed: declarations of the font of code.
function M.format_sheet(inside, faint, fixed)
	--: is(inside, String); is(faint, String); is(fixed, String)
	--: returns(String)
	--: SelectorDefault = { String, String }
	local all = {
		-- `:where` counts for nothing, so that the room between blocks wins.
		{ ":where(ul, ol, blockquote, hr, th)", "margin: 0; padding: 0; border: 0;" },
		{ "> * + *", "margin-top: 1em;" },
		{ ":is(li, blockquote, td, th, details, div) > * + *", "margin-top: 0.5em;" },
		{ ":is(ul, ol) > * + *", "margin-top: 0.25em;" },
		{ ":is(h1, h2, h3, h4, h5, h6)", "font-weight: 700;" },
		{ "h1", "font-size: 1.8em;" },
		{ "h2", "font-size: 1.45em;" },
		{ "h3", "font-size: 1.2em;" },
		{ ":is(h5, h6)", "font-size: 0.9em;" },
		{ "a", "display: inline; text-decoration: underline;" },
		{ ":is(ul, ol)", "padding-inline-start: 1.75em;" },
		{ "li", "display: list-item;" },
		{ "li[data-checked]", "list-style-type: none;" },
		{ "input", "display: inline-block; vertical-align: middle; margin: 0; margin-inline-end: 0.5em;" },
		{ "blockquote", "padding-inline-start: 1em; border-inline-start: 3px solid " .. faint .. ";" },
		{ ":not(pre) > code", fixed },
		{ "pre", fixed .. " white-space: pre; overflow-x: auto;" },
		-- Browsers and lua/pages have a font of their own for it.
		{ "pre > code", "font: inherit;" },
		{ "table", "display: table; border-collapse: collapse;" },
		{ "tbody", "display: table-row-group;" },
		{ "tr", "display: table-row;" },
		{ ":is(td, th)", "display: table-cell; padding: 0.3em 0.7em; border: 1px solid " .. faint .. "; vertical-align: top; text-align: start;" },
		{ '[data-align="left"]', "text-align: left;" },
		{ '[data-align="center"]', "text-align: center;" },
		{ '[data-align="right"]', "text-align: right;" },
		{ "th", "font-weight: 700;" },
		{ "hr", "color: inherit; border-top: 1px solid " .. faint .. ";" },
		{ "img", "display: inline; max-width: 100%; vertical-align: bottom;" },
		{ '[role="doc-endnotes"]', "padding-top: 1em; border-top: 1px solid " .. faint .. "; font-size: 0.9em;" },
	}
	--: is(all, List(SelectorDefault))
	local out = {}
	--: is(out, List(String))
	for i, one in ipairs(all) do out[i] = inside .. " " .. one[1] .. " { " .. one[2] .. " }" end
	return table.concat(out, "\n") .. "\n"
end

local function channel(color, place)
	--: is(color, Number); is(place, Number)
	--: returns(Number)
	return math.floor(color / place) % 256
end

-- The default colors of code in a page. The text's color decides between the two of a kind, as code_colors.is_light does: a page can have another one in the dark, or in a part of it.
function M.format_syntax_sheet(inside)
	--: is(inside, String)
	--: returns(String)
	local out = {}
	--: is(out, List(String))
	for i, one in ipairs(code_colors.syntax_defaults) do
		local channels = {}
		--: is(channels, List(String))
		for k, place in ipairs({ 65536, 256, 1 }) do
			local on_light = channel(one.on_light, place)
			channels[k] = ("calc(%d + %d * clamp(0, r * 3 + g * 6 + b - 1280, 1))"):format(on_light, channel(one.on_dark, place) - on_light)
		end
		out[i] = inside .. " " .. M.get_selector(one.syntax_kind) .. " { color: rgb(from currentcolor " .. table.concat(channels, " ") .. "); }"
	end
	return table.concat(out, "\n") .. "\n"
end

-- Only colors, so that nothing moves when they arrive (ui.markup's get_code_ranges).
local function validate_syntax(kind, rule)
	--: is(kind, String); is(rule, looks.Rule)
	--: returns()
	local all = { looks.get_declarations(rule) }
	--: is(all, List(looks.ConditionalStyle))
	for _, w in ipairs(rule.conditional_styles or {}) do all[#all + 1] = w end
	for _, w in ipairs(all) do
		if w.layout or w.padding_inline_rem or w.padding_block_rem or w.padding_inline_start_rem or w.padding_inline_end_rem or w.top or w.bottom or w.min_width_rem or w.max_width_rem or w.min_height_rem or w.max_height_rem
			or w.size or w.weight or w.text_halo or w.selected or w.selected_line or w.align or w.fill or w.line or w.corner_radius_rem or w.ring or w.background_layers or w.front or w.shadows or w.solid or w.turned
			or w.scaled or w.blend or w.clip_shape then error(kind .. ": what is highlighted in code has only a color", 0) end
	end
end

local IS_SYNTAX = {}
--: is(IS_SYNTAX, Map(String, Boolean))
for _, kind in ipairs(code_colors.SYNTAX_KINDS) do IS_SYNTAX[kind] = true end

local function validate(kind, rule)
	--: is(kind, String); is(rule, looks.Rule)
	--: returns()
	if IS_SYNTAX[kind] then return validate_syntax(kind, rule) end
	local all = { looks.get_declarations(rule) }
	--: is(all, List(looks.ConditionalStyle))
	for _, w in ipairs(rule.conditional_styles or {}) do all[#all + 1] = w end
	for _, w in ipairs(all) do
		if w.background_layers or w.front or w.solid or w.turned or w.scaled or w.blend or w.clip_shape then
			error(kind .. ": in a formatted text there can only be a plain color behind something, and nothing can be in front of it, or be turned, scaled, blended, cut or let through", 0)
		end
		if w.max_height_rem and kind ~= "picture" then error(kind .. ": a formatted text is as high as what is in it", 0) end
		local layout = w.layout
		if layout and M.CONTAINERS[kind] and layout.discriminator ~= "down" then error(kind .. ": what is in a formatted text stands one below the other", 0) end
	end
end

function M.validate_sheet(sheet)
	--: is(sheet, looks.Sheet)
	--: returns()
	for _, kinds in ipairs({ M.PARTS, M.SHARED }) do
		for _, kind in ipairs(kinds) do
			local rule = sheet[kind]
			if rule then validate(kind, rule) end
		end
	end
end

return M
