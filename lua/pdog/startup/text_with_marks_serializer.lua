-- Chooses how texts with marks are written in HTML, Markdown, Org and the format of pandoc.
local document_content_kinds = require("documents.document_content_kinds")
local documents = require("documents.document")
local nested_markup = require("documents.nested_markup")
local nested_markup_writer = require("documents.nested_markup_writer")

local M = {}

function M.serialize_text_with_marks(text, marks, escape_text, create_mark_markup)
	return nested_markup.serialize_nested_marks(nested_markup_writer.create_nested_markup_writer, text, marks, document_content_kinds.get_built_in_marked_text_range, escape_text, create_mark_markup)
end
--: is(M.serialize_text_with_marks, nested_markup.TextWithMarksSerializer(documents.InlineMark))

return M
