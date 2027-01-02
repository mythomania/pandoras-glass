-- A canvas of a vault (boards.canvas) as something that links to notes: with the cards that show a file, and with links in the Markdown of its texts.
--
--   canvases.read(create_nested_markup_writer, html_serializer, tools, reader, content, parts) -> the board, and a document, a reading and links as a keeping.Read has them; or nil and why
--     The document only says what is written on it: change the board instead. The link of a card that shows a file has all of that card as its source, and "/path#part" as its address
--   canvases.is_card(written): whether this is such a card, and not a link in a text
--   canvases.card(written, path, part) -> the card, showing that. canvases.in_text(written, relink) -> a link in a text of JSON, after relink(written) -> written, or nil and why
local boards = require("boards.board")
local readers = require("boards.reader")
local documents = require("documents.document")
local json = require("web.json")
local json_places = require("boards.json_places")
local keepings = require("notes.notebook_backend")
local markdown = require("documents.markdown")
local noted = require("notes.markdown")
local results = require("results")
local schema = require("net.json_schema")
local source = require("documents.source_mapped_document")
local html_serializers = require("documents.html_serializer")
local nested_markup = require("documents.nested_markup")

local M = {}

M.FORMAT = { name = "canvas", file_extension = "canvas" } --: is(M.FORMAT, documents.DocumentFormat)

-- For each byte of the text that a string of JSON has, where it is in that; and past the last one.
local function sources(written)
	--: is(written, String)
	--: returns(List(Number))
	local all, at = {}, 2
	--: is(all, List(Number))
	while at < #written do
		local digits = written:match("^\\u(%x%x%x%x)", at)
		local size, count = 1, 1
		if digits then
			local code = tonumber(digits, 16) or 0
			local is_pair = code >= 0xD800 and code < 0xDC00
			size, count = is_pair and 12 or 6, is_pair and 4 or code >= 0x800 and 3 or code >= 0x80 and 2 or 1
		elseif written:sub(at, at) == "\\" then size = 2 end
		for _ = 1, count do all[#all + 1] = at - 1 end
		at = at + size
	end
	all[#all + 1] = at - 1
	return all
end

function M.read(create_nested_markup_writer, html_serializer, tools, reader, content, parts)
	--: is(create_nested_markup_writer, nested_markup.NestedMarkupWriterConstructor)
	--: is(html_serializer, html_serializers.HtmlSerializer)
	--: is(tools, results.EventLoop); is(reader, readers.BoardCodec); is(content, String); is(parts, markdown.MarkdownSyntax)
	--: returns(Optional(boards.File), Optional(documents.Document), Optional(source.ParsedDocument), Optional(List(keepings.RawLink)), Optional(String))
	local board, why = reader.read(content)
	local root = json_places.read(content)
	if not board or not root then return nil, nil, nil, nil, why end
	local blocks, links = {}, {}
	--: is(blocks, List(documents.DocumentBlock)); is(links, List(keepings.RawLink))
	for _, place in ipairs(root.fields.nodes and root.fields.nodes.items or {}) do
		local kind, text, file, label = place.fields.type, place.fields.text, place.fields.file, place.fields.label
		local is_a = kind and schema.text_from_json(kind.value) or ""
		if is_a == "text" and text then
			local document, reading = noted.open(create_nested_markup_writer, html_serializer, tools, schema.text_from_json(text.value) or "", parts)
			if not document or not reading then continue end
			for _, one in ipairs(document.blocks) do blocks[#blocks + 1] = one end
			local places = sources(content:sub(text.from_byte, text.to_byte))
			for _, one in ipairs(noted.links(document, reading)) do
				local from, to = places[one.from_source + 1], places[one.to_source + 1]
				if from and to then
					one.from_source, one.to_source = text.from_byte - 1 + from, text.from_byte - 1 + to
					links[#links + 1] = one
				end
			end
		elseif is_a == "file" and file then
			local path, part = schema.text_from_json(file.value) or "", place.fields.subpath
			local own = { discriminator = "paragraph", text = path, marks = {} } --: is(own, documents.ParagraphBlock)
			blocks[#blocks + 1] = own
			local address = "[[/" .. path:gsub("^/+", "") .. (part and schema.text_from_json(part.value) or "") .. "]]"
			links[#links + 1] = { block = own, from_byte = 0, to_byte = #path, property_name = nil, is_embedded = true, address = address, from_source = place.from_byte - 1, to_source = place.to_byte }
		elseif is_a == "group" and label then
			local own = { discriminator = "paragraph", text = schema.text_from_json(label.value) or "", marks = {} } --: is(own, documents.ParagraphBlock)
			blocks[#blocks + 1] = own
		else continue end
	end
	local document = { format = M.FORMAT, content = content, title = nil, author_names = {}, blocks = blocks, create_changed_document = nil, suggest_changes = nil, read_embedded_image = nil } --: is(document, documents.Document)
	local reading = source.create_parsed_document()
	reading.blocks = blocks
	return board, document, reading, links, nil
end

function M.is_card(written)
	--: is(written, String)
	--: returns(Boolean)
	return written:sub(1, 1) == "{"
end

function M.card(written, path, part)
	--: is(written, String); is(path, String); is(part, Optional(String))
	--: returns(Optional(String), Optional(String))
	local place, why = json_places.read(written)
	if not place then return nil, why end
	local changes, there = json_places.changes(written), place.fields.subpath
	changes.set(place, "file", path)
	if part then changes.set(place, "subpath", "#" .. part) elseif there then changes.set(place, "subpath", nil) end
	return changes.text(), nil
end

function M.in_text(written, relink)
	--: is(written, String); is(relink, Function({ String }, { Optional(String), Optional(String) }))
	--: returns(Optional(String), Optional(String))
	local text = json.parse('"' .. written .. '"')
	if type(text) ~= "string" then return nil, "this isn't a text" end
	local new, why = relink(text)
	if not new then return nil, why end
	return json.serialize(new):sub(2, -2), nil
end

return M
