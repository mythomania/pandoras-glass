-- The formats of documents that this program shows formatted, by the ids of documents.formats.
--
--   formats.readers(tools) -> their Readers, by id. tools: those of files.formats.zip
--   formats.pictures(document) -> the pictures in it
--   formats.beginning(document) -> a document of its first formats.MOST_BLOCKS blocks, for previews. Nothing of the rest is kept
local chat_markdown = require("documents.chat_markdown")
local documents = require("documents.document")
local docx = require("documents.docx")
local epub = require("documents.epub")
local html = require("documents.html")
local markdown = require("documents.markdown")
local odt = require("documents.odt")
local org = require("documents.org")
local zips = require("files.formats.zip")

local M = {}

M.MOST_BLOCKS = 12

--: Reading = { reader = documents.Reader, format = documents.Format }

function M.readers(tools)
	--: is(tools, zips.Tools)
	local out = { markdown = { reader = markdown.reader(tools, nil), format = markdown.FORMAT }, html = { reader = html.reader(tools), format = html.FORMAT }, org = { reader = org.reader(tools), format = org.FORMAT },
		docx = { reader = docx.reader(tools), format = docx.FORMAT }, epub = { reader = epub.reader(tools), format = epub.FORMAT },
		odt = { reader = odt.reader(tools), format = odt.FORMAT }, chat_markdown = { reader = chat_markdown.reader(tools), format = chat_markdown.FORMAT } } --: is(out, Map(String, Reading))
	return out
end
--: is_function(M.readers, { zips.Tools }, { Map(String, Reading) })

-- The pictures that are in the document itself, by the address that it has for them; none for those that are text.
function M.pictures(document)
	--: is(document, documents.Document)
	local out = {} --: is(out, Map(String, documents.Picture))
	if not document.read_picture then return out end
	for _, block in ipairs(documents.texts(document.blocks)) do for _, mark in ipairs(block.marks) do if mark.is == "picture" and not out[mark.address] then out[mark.address] = mark else end end end
	return out
end
--: is_function(M.pictures, { documents.Document }, { Map(String, documents.Picture) })

function M.beginning(document)
	--: is(document, documents.Document)
	local blocks = {} --: is(blocks, List(documents.Block))
	for i = 1, math.min(M.MOST_BLOCKS, #document.blocks) do blocks[i] = document.blocks[i] end
	local own = { format = document.format, content = "", title = document.title, author_names = {}, blocks = blocks, change = nil, suggest = nil, read_picture = nil, find_in_source = nil, leads_to = nil } --: is(own, documents.Document)
	return own
end
--: is_function(M.beginning, { documents.Document }, { documents.Document })

return M
