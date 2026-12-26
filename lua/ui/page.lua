-- Writes a description (ui.things) and its look as a page: HTML and CSS as somebody would write them by hand. It is the same
-- that ui.shown shows in a window, and tests/page_test.lua compares where everything is.
--
--   page.html(page, options) -> the document, with the elements that ui.markup says. It needs no script to be read.
--   page.css(page, pictures) -> the style sheet of its look (ui.styles). page.BASE: what is the same for all pages, to be
--     loaded before that.
local markup = require("ui.markup")
local styles = require("ui.styles")
local things = require("ui.things")

local M = {}

M.BASE, M.css = styles.BASE, styles.css

--: local Piece = markup.Piece
--: local Attribute = markup.Attribute

-- rows: how many lines of a table to write; the page says how many there are. rtl: from right to left. styles: the
-- addresses of the style sheets, in order. others: those of further looks, which a script can put in place. scripts: of modules.
-- first: JSON for them, in a script element of that type. pictures: as for page.css. documents: as for ui.markup.
--: Options = { language = String, rtl = Boolean, rows = Number, styles = List(String), others = Optional(List(String)), first = Optional(String), scripts = Optional(List(String)), pictures = Optional(styles.Pictures), documents = Optional(Function({ String }, { String })) }

local ESCAPED = { ["&"] = "&amp;", ["<"] = "&lt;", [">"] = "&gt;", ['"'] = "&quot;" }
--: is(ESCAPED, Map(String, String))
local function escape(text) return (text:gsub("[&<>]", ESCAPED)) end
--: is_function(escape, { String }, { String })
local function quoted(text) return (text:gsub('[&"]', ESCAPED)) end
--: is_function(quoted, { String }, { String })

local function element(tag, attributes, children)
	--: is(tag, String)
	--: is(attributes, List(Attribute))
	--: is(children, List(Piece))
	return { kind = "element", tag = tag, attributes = attributes, children = children }
end
--: is_function(element, { String, List(Attribute), List(Piece) }, { Piece })

local VOID = { input = true, meta = true, link = true, img = true }
--: is(VOID, Map(String, Boolean))
-- Those whose children stand on lines of their own: room between them doesn't count there.
local BLOCK = { html = true, head = true, body = true, header = true, main = true, aside = true, table = true, thead = true, tbody = true, div = true, menu = true, search = true,
	fieldset = true, details = true, dialog = true, select = true, figure = true }
--: is(BLOCK, Map(String, Boolean))

-- ids: those that are written already.
local function write(piece, out, ids, indent)
	--: is(piece, Piece)
	--: is(out, List(String))
	--: is(ids, Map(String, Boolean))
	--: is(indent, Optional(String))
	if piece.kind == "words" then
		out[#out + 1] = escape(piece.text)
		return
	end
	if indent then out[#out + 1] = indent end
	out[#out + 1] = "<" .. piece.tag
	for _, a in ipairs(piece.attributes) do
		if a[1] == "id" then
			if ids[a[2]] then error("two things beside each other have the same key: " .. a[2], 0) end
			ids[a[2]] = true
		end
		-- An empty one means the same as none, but for these it isn't what one would expect.
		out[#out + 1] = a[2] == "" and a[1] ~= "alt" and a[1] ~= "value" and " " .. a[1] or (' %s="%s"'):format(a[1], quoted(a[2]))
	end
	out[#out + 1] = ">"
	-- Browsers leave out a line that ends right at the start of it.
	if piece.tag == "textarea" then out[#out + 1] = "\n" end
	if VOID[piece.tag] then return end
	local deep = indent and (BLOCK[piece.tag] or piece.tag == "li" and #piece.children > 1) and #piece.children > 0
	for _, child in ipairs(piece.children) do
		-- A browser reads what is in a script as it is, up to "</script" (HTML, section 13.2.5.4). In JSON, "<" is only in texts.
		if piece.tag == "script" and child.kind == "words" then out[#out + 1] = (child.text:gsub("<", "\\u003c"))
		else write(child, out, ids, deep and (indent or "") .. (piece.tag == "html" and "" or "\t") or nil) end
	end
	if deep and indent then out[#out + 1] = indent end
	out[#out + 1] = "</" .. piece.tag .. ">"
end
--: is_function(write, { Piece, List(String), Map(String, Boolean), Optional(String) }, {})

function M.html(page, o)
	--: is(page, things.Page)
	--: is(o, Options)
	local head = { element("meta", { { "charset", "utf-8" } }, {}), element("meta", { { "name", "viewport" }, { "content", "width=device-width" } }, {}),
		element("title", {}, { { kind = "words", text = page.title } }) }
	--: is(head, List(Piece))
	for _, address in ipairs(o.styles) do head[#head + 1] = element("link", { { "rel", "stylesheet" }, { "href", address } }, {}) end
	for _, address in ipairs(o.others or {}) do head[#head + 1] = element("link", { { "rel", "stylesheet" }, { "href", address }, { "media", "not all" } }, {}) end
	for _, address in ipairs(o.scripts or {}) do head[#head + 1] = element("script", { { "type", "module" }, { "src", address } }, {}) end
	if o.first then head[#head + 1] = element("script", { { "type", "application/json" } }, { { kind = "words", text = o.first } }) end
	local body, out = markup.page(page, { pictures = o.pictures, documents = o.documents, rows = function() return 1, o.rows end }), { "<!doctype html>" }
	--: is(out, List(String))
	local ids = {}
	--: is(ids, Map(String, Boolean))
	write(element("html", o.rtl and { { "lang", o.language }, { "dir", "rtl" } } or { { "lang", o.language } }, { element("head", {}, head), element("body", {}, body) }), out, ids, "\n")
	return table.concat(out) .. "\n"
end
--: is_function(M.html, { things.Page, Options }, { String })

return M
