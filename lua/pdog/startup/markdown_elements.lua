-- Chooses the converters that turn short Markdown texts into elements, such as the explanations in help popups.
local document_block_converters = require("documents.document_block_converters")
local document_content_kinds = require("documents.document_content_kinds")
local document_conversion = require("documents.document_conversion")
local elements = require("ui.elements")
local markdown_elements = require("ui.markdown_elements")
local short_markdown = require("documents.short_markdown")

local M = {}

function M.create_markdown_elements(markdown, options)
	--: is(markdown, String); is(options, markdown_elements.MarkdownElementsOptions)
	--: returns(List(elements.Element))
	local text_byte_budget = { remaining_bytes = options.max_bytes } --: is(text_byte_budget, markdown_elements.TextByteBudget)
	local block_converters = markdown_elements.create_element_block_converters(options, text_byte_budget, function(mark)
		return document_block_converters.convert_inline_mark(mark, markdown_elements.mark_highlight_name_converters, nil)
	end)
	return document_conversion.convert_document_blocks(short_markdown.parse_blocks(markdown), {
		document_content_kinds = document_content_kinds.built_in,
		convert_block = function(block, context)
			if text_byte_budget.remaining_bytes <= 0 then return {} end
			return document_block_converters.convert_document_block(block, block_converters, context)
		end,
		-- The block converters turn marks into highlighted ranges of a single text element, so they never have a text with marks converted.
		create_marked_text_handler = function() error("help popups show marks as highlighted ranges", 0) end,
		-- Footnotes aren't shown, because the text is short.
		convert_footnotes = function() return {} end,
	})
end

return M
