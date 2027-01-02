-- The formats of documents that this program shows formatted, by the ids of documents.formats.
--
--   formats.pictures(document) -> the pictures in it
--   formats.beginning(document) -> a document of its first formats.MOST_BLOCKS blocks, for previews. Nothing of the rest is kept
local document_page_converters = require("pages.document_page_converter")
local documents = require("documents.document")

local M = {}

M.MOST_BLOCKS = 12

--: DocumentReaderWithFormat = { reader_for_document_format = documents.DocumentReader, document_format = documents.DocumentFormat }
-- What code that shows documents is handed. document_readers_by_format_id: by the ids of documents.formats.
--: DocumentDisplayDependencies = {
--:   document_readers_by_format_id = Map(String, DocumentReaderWithFormat), document_page_converter = document_page_converters.DocumentPageConverter,
--: }
--: is_data_type(DocumentDisplayDependencies); extends(DocumentDisplayDependencies, document_page_converters.DocumentPageConverterDependency)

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
