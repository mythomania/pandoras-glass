-- Creates HTML and CSS from a page description (ui.page_description) and its style sheet, similar to handwritten code and readable without
-- scripts. ui.window_renderer displays the same description in a window.
local object_fit_css = require("ui.object_fit_css")
local markup = require("ui.markup")
local style_sheet_css = require("ui.style_sheet_css")
local page_description = require("ui.page_description")

local M = {}

M.BASE_CSS, M.create_css = style_sheet_css.BASE_CSS, style_sheet_css.create_css

--: local Piece = markup.HtmlNode
--: local Attribute = markup.Attribute

-- max_table_rows: the maximum number of rows per table. The page still contains the total number.
-- style_sheet_urls: in order. alternative_style_sheet_urls: other style sheets that a script can switch to. script_urls: those of modules.
-- initial_data_json: JSON for the scripts, written to a script element of this type.
-- get_picture_resource: as for create_css(). get_document_url, create_formatted_text_nodes: as in ui.markup.
--: HtmlPageOptions = {
--:   language = String, is_right_to_left = Boolean, max_table_rows = Number, style_sheet_urls = List(String), alternative_style_sheet_urls = Optional(List(String)),
--:   initial_data_json = Optional(String), script_urls = Optional(List(String)), get_picture_resource = Optional(object_fit_css.GetPictureResource),
--:   get_document_url = Optional(Function({ String }, { String })), create_formatted_text_nodes = Optional(markup.CreateFormattedTextNodes),
--: }
--: is_data_type(HtmlPageOptions)
--: extends(HtmlPageOptions, markup.FormattedTextPageOptions)

local function escape_text(text)
	--: is(text, String)
	--: returns(String)
	return (text:gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;"))
end
local function escape_attribute_value(text)
	--: is(text, String)
	--: returns(String)
	return (text:gsub("&", "&amp;"):gsub('"', "&quot;"))
end

local function create_element(tag, attributes, children)
	--: is(tag, String)
	--: is(attributes, List(Attribute))
	--: is(children, List(Piece))
	--: returns(Piece)
	return { discriminator = "element", tag = tag, attributes = attributes, children = children }
end

local VOID_TAGS = { input = true, meta = true, link = true, img = true, hr = true }
--: is(VOID_TAGS, Map(String, Boolean))
-- Elements whose children are written on separate lines. Whitespace between these has no effect.
local BLOCK_TAGS = { html = true, head = true, body = true, header = true, main = true, aside = true, table = true, thead = true, tbody = true, nav = true, div = true, menu = true, search = true,
	fieldset = true, details = true, dialog = true, select = true, figure = true, ul = true, ol = true, blockquote = true }
--: is(BLOCK_TAGS, Map(String, Boolean))

-- written_ids: the ids that were already used.
local function write_node(node, output_parts, written_ids, line_start)
	--: is(node, Piece)
	--: is(output_parts, List(String))
	--: is(written_ids, Map(String, Boolean))
	--: is(line_start, Optional(String))
	--: returns()
	if node.discriminator == "words" then
		output_parts[#output_parts + 1] = escape_text(node.text)
		return
	end
	if line_start then output_parts[#output_parts + 1] = line_start end
	output_parts[#output_parts + 1] = "<" .. node.tag
	for _, a in ipairs(node.attributes) do
		if a[1] == "id" then
			if written_ids[a[2]] then error("two things beside each other have the same key: " .. a[2], 0) end
			written_ids[a[2]] = true
		end
		-- An empty value is equivalent to no value, but for these attributes, omitting it would be confusing.
		output_parts[#output_parts + 1] = a[2] == "" and a[1] ~= "alt" and a[1] ~= "value" and " " .. a[1] or (' %s="%s"'):format(a[1], escape_attribute_value(a[2]))
	end
	output_parts[#output_parts + 1] = ">"
	-- Browsers ignore a newline at the start of a textarea.
	if node.tag == "textarea" then output_parts[#output_parts + 1] = "\n" end
	if VOID_TAGS[node.tag] then return end
	local deep = line_start and (BLOCK_TAGS[node.tag] or node.tag == "li" and #node.children > 1) and #node.children > 0
	for _, child in ipairs(node.children) do
		-- Browsers read the content of a script literally up to "</script" (HTML, section 13.2.5.4). In JSON, "<" only occurs in strings.
		if node.tag == "script" and child.discriminator == "words" then output_parts[#output_parts + 1] = (child.text:gsub("<", "\\u003c"))
		else write_node(child, output_parts, written_ids, deep and (line_start or "") .. (node.tag == "html" and "" or "\t") or nil) end
	end
	if deep and line_start then output_parts[#output_parts + 1] = line_start end
	output_parts[#output_parts + 1] = "</" .. node.tag .. ">"
end

function M.create_html(page, options)
	--: is(page, page_description.Page)
	--: is(options, HtmlPageOptions)
	--: returns(String)
	local head = { create_element("meta", { { "charset", "utf-8" } }, {}), create_element("meta", { { "name", "viewport" }, { "content", "width=device-width" } }, {}),
		create_element("title", {}, { { discriminator = "words", text = page.title } }) }
	--: is(head, List(Piece))
	for _, address in ipairs(options.style_sheet_urls) do head[#head + 1] = create_element("link", { { "rel", "stylesheet" }, { "href", address } }, {}) end
	for _, address in ipairs(options.alternative_style_sheet_urls or {}) do head[#head + 1] = create_element("link", { { "rel", "stylesheet" }, { "href", address }, { "media", "not all" } }, {}) end
	for _, address in ipairs(options.script_urls or {}) do head[#head + 1] = create_element("script", { { "type", "module" }, { "src", address } }, {}) end
	if options.initial_data_json then head[#head + 1] = create_element("script", { { "type", "application/json" } }, { { discriminator = "words", text = options.initial_data_json } }) end
	local body, parts = markup.create_body_nodes(page, { get_picture_resource = options.get_picture_resource, get_document_url = options.get_document_url, create_formatted_text_nodes = options.create_formatted_text_nodes, get_visible_rows = function() return 1, options.max_table_rows end }), { "<!doctype html>" }
	--: is(parts, List(String))
	local ids = {}
	--: is(ids, Map(String, Boolean))
	write_node(create_element("html", options.is_right_to_left and { { "lang", options.language }, { "dir", "rtl" } } or { { "lang", options.language } }, { create_element("head", {}, head), create_element("body", {}, body) }), parts, ids, "\n")
	return table.concat(parts) .. "\n"
end

return M
