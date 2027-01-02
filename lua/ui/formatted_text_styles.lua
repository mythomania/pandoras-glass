-- The style rule kinds for the parts of a formatted text (ui.page_description.FormattedTextElement), and the default CSS of these parts.
-- ui.style_sheet_css includes the CSS in pages, and ui.formatted_text_view_implementation lays it out in windows with pages.document_view.
-- So it can only use CSS that pages.document_view supports (docs/pages.md).
local code_colors = require("ui.code_colors")
local style_sheets = require("ui.style_sheets")

local M = {}

-- In the order of the CSS. text_line: a thematic break. text_notes: the footnotes at the end.
M.PART_KINDS = { "text_list", "text_list_item", "text_quote", "text_code", "text_code_block", "text_table", "text_cell", "text_heading_cell", "text_notes", "text_line" }
--: is(M.PART_KINDS, List(String))
for _, kind in ipairs(code_colors.SYNTAX_STYLE_KINDS) do M.PART_KINDS[#M.PART_KINDS + 1] = kind end
local SELECTORS_BY_PART_KIND = { text_list = "ul, ol", text_list_item = "li", text_quote = "blockquote", text_code = ":not(pre) > code", text_code_block = "pre", text_table = "table", text_cell = "td, th", text_heading_cell = "th", text_notes = '[role="doc-endnotes"]', text_line = "hr" }
--: is(SELECTORS_BY_PART_KIND, Map(String, String))
for _, kind in ipairs(code_colors.SYNTAX_STYLE_KINDS) do SELECTORS_BY_PART_KIND[kind] = '[data-syntax="' .. kind .. '"]' end
-- The parts that contain blocks. The gap of their layout is the space between these blocks.
M.BLOCK_CONTAINER_KINDS = { formatted_text = true, text_list = true, text_list_item = true, text_quote = true, text_cell = true, text_heading_cell = true, text_notes = true }
--: is(M.BLOCK_CONTAINER_KINDS, Map(String, Boolean))
-- The kinds whose rules apply inside and outside of formatted texts.
M.SHARED_KINDS = { "heading", "heading_1", "heading_2", "heading_3", "heading_4", "heading_5", "heading_6", "text", "picture", "link" }
--: is(M.SHARED_KINDS, List(String))

function M.get_part_selector(kind)
	--: is(kind, String)
	--: returns(String)
	return SELECTORS_BY_PART_KIND[kind] or ""
end

-- Returns the CSS that applies unless a style rule says otherwise. container_selector: that of the element around the text. line_color: a CSS
-- color. monospace_declarations: the declarations for the font of code.
function M.create_default_part_css(container_selector, line_color, monospace_declarations)
	--: is(container_selector, String); is(line_color, String); is(monospace_declarations, String)
	--: returns(String)
	--: SelectorWithDeclarations = { String, String }
	local rules = {
		-- `:where` has no specificity, so the margins between blocks take precedence.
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
		{ "blockquote", "padding-inline-start: 1em; border-inline-start: 3px solid " .. line_color .. ";" },
		{ ":not(pre) > code", monospace_declarations },
		{ "pre", monospace_declarations .. " white-space: pre; overflow-x: auto;" },
		-- Browsers and lua/pages have their own default font for <code>.
		{ "pre > code", "font: inherit;" },
		{ "table", "display: table; border-collapse: collapse;" },
		{ "tbody", "display: table-row-group;" },
		{ "tr", "display: table-row;" },
		{ ":is(td, th)", "display: table-cell; padding: 0.3em 0.7em; border: 1px solid " .. line_color .. "; vertical-align: top; text-align: start;" },
		{ '[data-align="left"]', "text-align: left;" },
		{ '[data-align="center"]', "text-align: center;" },
		{ '[data-align="right"]', "text-align: right;" },
		{ "th", "font-weight: 700;" },
		{ "hr", "color: inherit; border-top: 1px solid " .. line_color .. ";" },
		{ "img", "display: inline; max-width: 100%; vertical-align: bottom;" },
		{ '[role="doc-endnotes"]', "padding-top: 1em; border-top: 1px solid " .. line_color .. "; font-size: 0.9em;" },
	}
	--: is(rules, List(SelectorWithDeclarations))
	local css_lines = {}
	--: is(css_lines, List(String))
	for i, rule in ipairs(rules) do css_lines[i] = container_selector .. " " .. rule[1] .. " { " .. rule[2] .. " }" end
	return table.concat(css_lines, "\n") .. "\n"
end

-- channel_factor: 65536 for red, 256 for green, 1 for blue.
local function get_color_channel(color, channel_factor)
	--: is(color, Number); is(channel_factor, Number)
	--: returns(Number)
	return math.floor(color / channel_factor) % 256
end

-- Returns the default colors of highlighted code for browsers. The CSS chooses between the two colors of a kind by the color of the text, as
-- code_colors.is_light_color does, because parts of a page can have different text colors. pages.document_view doesn't support such colors, so
-- ui.formatted_text_view_implementation chooses them itself.
function M.create_default_syntax_css(container_selector)
	--: is(container_selector, String)
	--: returns(String)
	local css_lines = {}
	--: is(css_lines, List(String))
	for i, syntax_style_default in ipairs(code_colors.SYNTAX_STYLE_DEFAULTS) do
		local channels = {}
		--: is(channels, List(String))
		for k, channel_factor in ipairs({ 65536, 256, 1 }) do
			local channel_on_light = get_color_channel(syntax_style_default.color_on_light_background, channel_factor)
			channels[k] = ("calc(%d + %d * clamp(0, r * 3 + g * 6 + b - 1280, 1))"):format(channel_on_light, get_color_channel(syntax_style_default.color_on_dark_background, channel_factor) - channel_on_light)
		end
		css_lines[i] = container_selector .. " " .. M.get_part_selector(syntax_style_default.syntax_style_kind) .. " { color: rgb(from currentcolor " .. table.concat(channels, " ") .. "); }"
	end
	return table.concat(css_lines, "\n") .. "\n"
end

local function list_style_declarations(rule)
	--: is(rule, style_sheets.StyleRule)
	--: returns(List(style_sheets.ConditionalStyle))
	local style_declarations = { style_sheets.get_declarations(rule) }
	--: is(style_declarations, List(style_sheets.ConditionalStyle))
	for _, conditional_style in ipairs(rule.conditional_styles or {}) do style_declarations[#style_declarations + 1] = conditional_style end
	return style_declarations
end

-- Highlighting can arrive after the code is shown, so it must not change the layout.
local function validate_syntax_rule(kind, rule)
	--: is(kind, String); is(rule, style_sheets.StyleRule)
	--: returns()
	for _, style in ipairs(list_style_declarations(rule)) do
		if style.layout or style.padding_inline_rem or style.padding_block_rem or style.padding_inline_start_rem or style.padding_inline_end_rem or style.padding_top_rem or style.padding_bottom_rem or style.min_width_rem or style.max_width_rem
			or style.min_height_rem or style.max_height_rem or style.font_size_rem or style.font_weight or style.text_halo or style.selected_text_background_color or style.selected_text_outline_color or style.text_align or style.background_color
			or style.border_color or style.corner_radius_rem or style.outline_color or style.background_layers or style.foreground_layers or style.shadows or style.opacity or style.rotation_degrees or style.scale or style.blend_mode or style.clip_shape then
			error(kind .. ": a style rule for highlighted code can only set text_color", 0)
		end
	end
end

local IS_SYNTAX_STYLE_KIND = {}
--: is(IS_SYNTAX_STYLE_KIND, Map(String, Boolean))
for _, kind in ipairs(code_colors.SYNTAX_STYLE_KINDS) do IS_SYNTAX_STYLE_KIND[kind] = true end

local function validate_part_rule(kind, rule)
	--: is(kind, String); is(rule, style_sheets.StyleRule)
	--: returns()
	if IS_SYNTAX_STYLE_KIND[kind] then return validate_syntax_rule(kind, rule) end
	for _, style in ipairs(list_style_declarations(rule)) do
		if style.background_layers or style.foreground_layers or style.opacity or style.rotation_degrees or style.scale or style.blend_mode or style.clip_shape then
			error(kind .. ": in a formatted text, style rules can't set background_layers, foreground_layers, opacity, rotation_degrees, scale, blend_mode or clip_shape", 0)
		end
		if style.max_height_rem and kind ~= "picture" then error(kind .. ": in a formatted text, only pictures can have a max_height_rem", 0) end
		local layout = style.layout
		if layout and M.BLOCK_CONTAINER_KINDS[kind] and layout.discriminator ~= "down" then error(kind .. ": in a formatted text, the layout can only be a column", 0) end
	end
end

-- Raises an error if a rule for a part of a formatted text uses a property that windows or pages don't support there.
function M.validate_formatted_text_rules(style_sheet)
	--: is(style_sheet, style_sheets.StyleSheet)
	--: returns()
	for _, kinds in ipairs({ M.PART_KINDS, M.SHARED_KINDS }) do
		for _, kind in ipairs(kinds) do
			local rule = style_sheet[kind]
			if rule then validate_part_rule(kind, rule) end
		end
	end
end

return M
