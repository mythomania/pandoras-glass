-- Turns blocks and marks into something else, with one function for each kind.
--
-- These two only choose the function. What it gives (R) can be anything, such as an element of a page or of a window, or a text. What it gets beside the block or mark (C) is up to whoever puts the
-- functions together: mostly how the blocks and the text inside are converted. The checker refuses converters that lack a kind.
local documents = require("documents.document")

local M = {}

-- A: what a link leads to, B: the blocks inside of a block, K: the marks of a text. All three can be of whoever calls this, so a function can be handed blocks with kinds of their own:
--   if block.discriminator == "chart" then return convert_chart(block, context) else return block_conversion.convert_block(block, converters, context) end
--: function BlockConverters(B, K, C, R) return { convert_paragraph = Function({ documents.ParagraphOf(K), C }, { R }), convert_heading = Function({ documents.HeadingOf(K), C }, { R }), convert_code_block = Function({ documents.CodeOf(K), C }, { R }), convert_list = Function({ documents.ListBlockOf(B), C }, { R }), convert_quote = Function({ documents.QuoteOf(B), C }, { R }), convert_group = Function({ documents.GroupOf(B), C }, { R }), convert_table = Function({ documents.TableBlockOf(B), C }, { R }), convert_line = Function({ documents.Line, C }, { R }), convert_unknown_block = Function({ documents.Unknown, C }, { R }) } end
--: function MarkConverters(A, B, C, R) return { convert_look = Function({ documents.Look, C }, { R }), convert_inline_code = Function({ documents.InlineCode, C }, { R }), convert_link = Function({ documents.LinkOf(A), C }, { R }), convert_picture = Function({ documents.Picture, C }, { R }), convert_formula = Function({ documents.Formula, C }, { R }), convert_note = Function({ documents.NoteOf(B), C }, { R }), convert_citation = Function({ documents.Citation, C }, { R }), convert_insertion = Function({ documents.Insertion, C }, { R }), convert_deletion = Function({ documents.Deletion, C }, { R }), convert_comment = Function({ documents.Comment, C }, { R }), convert_tag = Function({ documents.Tag, C }, { R }), convert_embedded = Function({ documents.Embedded, C }, { R }), convert_substituted = Function({ documents.Substituted, C }, { R }), convert_unknown_mark = Function({ documents.UnknownMark, C }, { R }) } end

function M.convert_block(block, converters, context)
	--: is(block, documents.BuiltInBlock(B, K)); is(converters, BlockConverters(B, K, C, R)); is(context, C)
	--: returns(R)
	if block.discriminator == "paragraph" then return converters.convert_paragraph(block, context)
	elseif block.discriminator == "heading" then return converters.convert_heading(block, context)
	elseif block.discriminator == "code" then return converters.convert_code_block(block, context)
	elseif block.discriminator == "list" then return converters.convert_list(block, context)
	elseif block.discriminator == "quote" then return converters.convert_quote(block, context)
	elseif block.discriminator == "group" then return converters.convert_group(block, context)
	elseif block.discriminator == "table" then return converters.convert_table(block, context)
	elseif block.discriminator == "line" then return converters.convert_line(block, context)
	elseif block.discriminator == "unknown" then return converters.convert_unknown_block(block, context) end
end

function M.convert_mark(mark, converters, context)
	--: is(mark, documents.BuiltInMark(A, B)); is(converters, MarkConverters(A, B, C, R)); is(context, C)
	--: returns(R)
	if mark.discriminator == "look" then return converters.convert_look(mark, context)
	elseif mark.discriminator == "code" then return converters.convert_inline_code(mark, context)
	elseif mark.discriminator == "link" then return converters.convert_link(mark, context)
	elseif mark.discriminator == "picture" then return converters.convert_picture(mark, context)
	elseif mark.discriminator == "formula" then return converters.convert_formula(mark, context)
	elseif mark.discriminator == "note" then return converters.convert_note(mark, context)
	elseif mark.discriminator == "citation" then return converters.convert_citation(mark, context)
	elseif mark.discriminator == "insertion" then return converters.convert_insertion(mark, context)
	elseif mark.discriminator == "deletion" then return converters.convert_deletion(mark, context)
	elseif mark.discriminator == "comment" then return converters.convert_comment(mark, context)
	elseif mark.discriminator == "tag" then return converters.convert_tag(mark, context)
	elseif mark.discriminator == "embedded" then return converters.convert_embedded(mark, context)
	elseif mark.discriminator == "substituted" then return converters.convert_substituted(mark, context)
	elseif mark.discriminator == "unknown" then return converters.convert_unknown_mark(mark, context) end
end

return M
