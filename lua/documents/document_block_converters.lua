-- Calls the converter for the kind of a block or a mark. A set of converters has one function for each kind, so a missing one is a type error.
local documents = require("documents.document")

local M = {}

-- D is the type of a link's destination, B that of the blocks inside, K that of the marks, C that of the context, and R that of the result.
-- B and K can include kinds that a library user has added, which the user's code then converts itself:
--   if block.discriminator == "chart" then return convert_chart_block(block, context)
--   else return document_block_converters.convert_document_block(block, converters, context) end
--: function DocumentBlockConverters(B, K, C, R) return { convert_paragraph_block = Function({ documents.ParagraphBlockWithMarks(K), C }, { R }), convert_heading_block = Function({ documents.HeadingBlockWithMarks(K), C }, { R }), convert_code_block = Function({ documents.CodeBlockWithMarks(K), C }, { R }), convert_list_block = Function({ documents.ListBlockWithBlocks(B), C }, { R }), convert_quote_block = Function({ documents.QuoteBlockWithBlocks(B), C }, { R }), convert_group_block = Function({ documents.GroupBlockWithBlocks(B), C }, { R }), convert_table_block = Function({ documents.TableBlockWithBlocks(B), C }, { R }), convert_thematic_break_block = Function({ documents.ThematicBreakBlock, C }, { R }), convert_unknown_block = Function({ documents.UnknownBlock, C }, { R }) } end
--: function InlineMarkConverters(D, B, C, R) return { convert_style_mark = Function({ documents.StyleMark, C }, { R }), convert_code_mark = Function({ documents.CodeMark, C }, { R }), convert_link_mark = Function({ documents.LinkMarkWithDestination(D), C }, { R }), convert_image_mark = Function({ documents.ImageMark, C }, { R }), convert_formula_mark = Function({ documents.FormulaMark, C }, { R }), convert_footnote_mark = Function({ documents.FootnoteMarkWithBlocks(B), C }, { R }), convert_citation_mark = Function({ documents.CitationMark, C }, { R }), convert_insertion_mark = Function({ documents.InsertionMark, C }, { R }), convert_deletion_mark = Function({ documents.DeletionMark, C }, { R }), convert_comment_mark = Function({ documents.CommentMark, C }, { R }), convert_tag_mark = Function({ documents.TagMark, C }, { R }), convert_embed_mark = Function({ documents.EmbedMark, C }, { R }), convert_placeholder_mark = Function({ documents.PlaceholderMark, C }, { R }), convert_unknown_mark = Function({ documents.UnknownMark, C }, { R }) } end
--: is_data_type(DocumentBlockConverters); is_data_type(InlineMarkConverters)

function M.convert_document_block(block, converters, context)
	--: is(block, documents.BuiltInDocumentBlock(B, K)); is(converters, DocumentBlockConverters(B, K, C, R)); is(context, C)
	--: returns(R)
	if block.discriminator == "paragraph" then return converters.convert_paragraph_block(block, context)
	elseif block.discriminator == "heading" then return converters.convert_heading_block(block, context)
	elseif block.discriminator == "code" then return converters.convert_code_block(block, context)
	elseif block.discriminator == "list" then return converters.convert_list_block(block, context)
	elseif block.discriminator == "quote" then return converters.convert_quote_block(block, context)
	elseif block.discriminator == "group" then return converters.convert_group_block(block, context)
	elseif block.discriminator == "table" then return converters.convert_table_block(block, context)
	elseif block.discriminator == "thematic break" then return converters.convert_thematic_break_block(block, context)
	elseif block.discriminator == "unknown" then return converters.convert_unknown_block(block, context) end
end

function M.convert_inline_mark(mark, converters, context)
	--: is(mark, documents.BuiltInInlineMark(D, B)); is(converters, InlineMarkConverters(D, B, C, R)); is(context, C)
	--: returns(R)
	if mark.discriminator == "style" then return converters.convert_style_mark(mark, context)
	elseif mark.discriminator == "code" then return converters.convert_code_mark(mark, context)
	elseif mark.discriminator == "link" then return converters.convert_link_mark(mark, context)
	elseif mark.discriminator == "image" then return converters.convert_image_mark(mark, context)
	elseif mark.discriminator == "formula" then return converters.convert_formula_mark(mark, context)
	elseif mark.discriminator == "footnote" then return converters.convert_footnote_mark(mark, context)
	elseif mark.discriminator == "citation" then return converters.convert_citation_mark(mark, context)
	elseif mark.discriminator == "insertion" then return converters.convert_insertion_mark(mark, context)
	elseif mark.discriminator == "deletion" then return converters.convert_deletion_mark(mark, context)
	elseif mark.discriminator == "comment" then return converters.convert_comment_mark(mark, context)
	elseif mark.discriminator == "tag" then return converters.convert_tag_mark(mark, context)
	elseif mark.discriminator == "embed" then return converters.convert_embed_mark(mark, context)
	elseif mark.discriminator == "placeholder" then return converters.convert_placeholder_mark(mark, context)
	elseif mark.discriminator == "unknown" then return converters.convert_unknown_mark(mark, context) end
end

return M
