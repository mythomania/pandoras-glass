-- Writes a description (ui.page_description) and its look as a page: HTML and CSS as one would write them by hand. It's the same
-- description that ui.window_renderer shows in a window.
--
--   page.html(page, options) -> the document, with the elements from ui.markup. It's readable without scripts.
--   page.css(page, pictures) -> the style sheet of its look (ui.styles). page.BASE: the part that is the same for all pages, which has to be
--     loaded first.
local object_fit_css = require("ui.object_fit_css")
local markup = require("ui.markup")
local style_sheet_css = require("ui.styles")
local page_description = require("ui.page_description")

local M = {}

M.BASE_CSS, M.create_css = style_sheet_css.BASE_CSS, style_sheet_css.create_css

--: local Piece = markup.HtmlNode
--: local Attribute = markup.Attribute

-- rows: how many rows of a table to write; the page states the total. rtl: right-to-left. styles: the
-- addresses of the style sheets, in order. others: those of additional looks that a script can switch to. scripts: addresses of modules.
-- first: JSON for the scripts, in a script element of that type. pictures: as for page.css. documents: as for ui.markup.
--: HtmlPageOptions = {
--:   language = String, is_right_to_left = Boolean, max_table_rows = Number, style_sheet_urls = List(String), alternative_style_sheet_urls = Optional(List(String)),
--:   initial_data_json = Optional(String), script_urls = Optional(List(String)), get_picture_resource = Optional(object_fit_css.GetPictureResource),
--:   get_document_url = Optional(Function({ String }, { String })),
--: }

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

local VOID_TAGS = { input = true, meta = true, link = true, img = true }
--: is(VOID_TAGS, Map(String, Boolean))
-- Elements whose children are on separate lines. Whitespace between those has no effect.
local BLOCK_TAGS = { html = true, head = true, body = true, header = true, main = true, aside = true, table = true, thead = true, tbody = true, nav = true, div = true, menu = true, search = true,
	fieldset = true, details = true, dialog = true, select = true, figure = true }
--: is(BLOCK_TAGS, Map(String, Boolean))

-- ids: the ones already written.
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
		-- An empty value is equivalent to none, but for these attributes that would be confusing.
		output_parts[#output_parts + 1] = a[2] == "" and a[1] ~= "alt" and a[1] ~= "value" and " " .. a[1] or (' %s="%s"'):format(a[1], escape_attribute_value(a[2]))
	end
	output_parts[#output_parts + 1] = ">"
	-- Browsers drop a newline at the very start of a textarea.
	if node.tag == "textarea" then output_parts[#output_parts + 1] = "\n" end
	if VOID_TAGS[node.tag] then return end
	local deep = line_start and (BLOCK_TAGS[node.tag] or node.tag == "li" and #node.children > 1) and #node.children > 0
	for _, child in ipairs(node.children) do
		-- Browsers read the content of a script literally, up to "</script" (HTML, section 13.2.5.4). In JSON, "<" only occurs in strings.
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
	local body, parts = markup.create_body_nodes(page, { get_picture_resource = options.get_picture_resource, get_document_url = options.get_document_url, get_visible_rows = function() return 1, options.max_table_rows end }), { "<!doctype html>" }
	--: is(parts, List(String))
	local ids = {}
	--: is(ids, Map(String, Boolean))
	write_node(create_element("html", options.is_right_to_left and { { "lang", options.language }, { "dir", "rtl" } } or { { "lang", options.language } }, { create_element("head", {}, head), create_element("body", {}, body) }), parts, ids, "\n")
	return table.concat(parts) .. "\n"
end

return M
