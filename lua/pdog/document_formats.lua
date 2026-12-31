-- The formats of documents that this program shows formatted, by the ids of documents.formats.
--
--   formats.readers(tools) -> their Readers, by id. tools: those of files.formats.zip
--   formats.pictures(document) -> the pictures in it
--   formats.beginning(document) -> a document of its first formats.MOST_BLOCKS blocks, for previews. Nothing of the rest is kept
local as_document = require("character_cards.markdown_from_card")
local cards = require("character_cards.card")
local chat_markdown = require("documents.chat_markdown")
local documents = require("documents.document")
local docx = require("documents.docx")
local epub = require("documents.epub")
local html = require("documents.html")
local markdown = require("documents.markdown")
local odt = require("documents.odt")
local org = require("documents.org")
local results = require("results")
local zips = require("files.formats.zip")

local M = {}

M.MOST_BLOCKS = 12

--: Reading = { reader = documents.DocumentReader, format = documents.DocumentFormat }

-- Of a PNG or JSON with a character card.
local function card_reader(inner)
	--: is(inner, documents.DocumentReader)
	--: returns(documents.DocumentReader)
	return { supported_formats = inner.supported_formats, read_document = function(original, told)
		--: is(original, documents.SerializedDocument); is(told, results.ResultCallback(results.WithDataLosses(documents.Document)))
		local card, why = cards.read(original.content)
		if not card then
			told(results.failed(why or "No character card."))
			return { cancel = function() end }
		end
		return inner.read_document({ content = as_document.markdown(card), format = original.format }, told)
	end }
end

function M.readers(tools)
	--: is(tools, zips.ZipFormatDependencies)
	--: returns(Map(String, Reading))
	local chat = chat_markdown.create_reader(tools)
	local out = { markdown = { reader = markdown.create_reader(tools, nil), format = markdown.FORMAT }, html = { reader = html.create_reader(tools), format = html.FORMAT }, org = { reader = org.create_reader(tools), format = org.FORMAT },
		docx = { reader = docx.create_reader(tools), format = docx.FORMAT }, epub = { reader = epub.create_reader(tools), format = epub.FORMAT },
		odt = { reader = odt.create_reader(tools), format = odt.FORMAT }, chat_markdown = { reader = chat, format = chat_markdown.FORMAT },
		character_card = { reader = card_reader(chat), format = chat_markdown.FORMAT } } --: is(out, Map(String, Reading))
	return out
end

-- The pictures that are in the document itself, by the address that it has for them; none for those that are text.
function M.pictures(document)
	--: is(document, documents.Document)
	--: returns(Map(String, documents.ImageMark))
	local out = {} --: is(out, Map(String, documents.ImageMark))
	if not document.read_embedded_image then return out end
	for _, block in ipairs(documents.list_text_blocks(document.blocks)) do for _, mark in ipairs(block.marks) do if mark.discriminator == "image" and not out[mark.destination] then out[mark.destination] = mark else end end end
	return out
end

function M.beginning(document)
	--: is(document, documents.Document)
	--: returns(documents.Document)
	local blocks = {} --: is(blocks, List(documents.DocumentBlock))
	for i = 1, math.min(M.MOST_BLOCKS, #document.blocks) do blocks[i] = document.blocks[i] end
	local own = { format = document.format, content = "", title = document.title, author_names = {}, blocks = blocks, create_changed_document = nil, suggest_changes = nil, read_embedded_image = nil, find_source_range = nil, link_targets = nil } --: is(own, documents.Document)
	return own
end

return M
