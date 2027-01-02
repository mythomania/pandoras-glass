-- The interface for writing the blocks and marks of documents (documents.document) as HTML. Other formats use it for what they can't express.
local documents = require("documents.document")
local nested_markup = require("documents.nested_markup")

local HtmlSerializer = {} --: is_interface(HtmlSerializer)
-- Footnotes are numbered from first_footnote_number.
function HtmlSerializer.serialize_document_blocks_as_html(blocks, report_data_loss, first_footnote_number)
	--: is(blocks, List(documents.DocumentBlock)); is(report_data_loss, nested_markup.DataLossCallback); is(first_footnote_number, Number)
	--: returns(String)
end
-- Returns the markup around the text of a mark, or nil if HTML has none. Footnotes aren't supported here, because their text goes elsewhere.
function HtmlSerializer.serialize_inline_mark_as_html(mark, marked_text, report_data_loss)
	--: is(mark, documents.InlineMark); is(marked_text, String); is(report_data_loss, nested_markup.DataLossCallback)
	--: returns(Optional(nested_markup.MarkMarkup))
end

-- For options of constructors that use the serializer.
--: HtmlSerializerDependency = { html_serializer = HtmlSerializer }
--: is_data_type(HtmlSerializerDependency)

return { HtmlSerializer = HtmlSerializer }
