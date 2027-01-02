-- Copies a block or a mark with other content: with other blocks, marks or link destinations. Code that changes one kind everywhere handles
-- that kind itself and calls these functions for the others, with itself as map_inner_block.
local documents = require("documents.document")

local M = {}

-- Items for which map_item returns nil are left out.
local function map_list(items, map_item)
	--: is(items, List(T)); is(map_item, Function({ T }, { Optional(T2) }))
	--: returns(List(T2))
	local mapped_items = {}
	--: is(mapped_items, List(T2))
	for _, item in ipairs(items) do mapped_items[#mapped_items + 1] = map_item(item) end
	return mapped_items
end

-- A mark for which map_inline_mark returns nil is removed, but not its text.
-- The result is a new table, so a Document's functions that take one of its blocks, such as those of a DocumentWriter, don't accept it.
function M.map_document_block(block, map_inner_block, map_inline_mark)
	--: is(block, documents.BuiltInDocumentBlock(B, K)); is(map_inner_block, Function({ B }, { B2 })); is(map_inline_mark, Function({ K }, { Optional(K2) }))
	--: returns(documents.BuiltInDocumentBlock(B2, K2))
	if block.discriminator == "paragraph" then return { discriminator = "paragraph", text = block.text, marks = map_list(block.marks, map_inline_mark) }
	elseif block.discriminator == "heading" then return { discriminator = "heading", text = block.text, marks = map_list(block.marks, map_inline_mark), level = block.level, name = block.name }
	elseif block.discriminator == "code" then return { discriminator = "code", text = block.text, marks = map_list(block.marks, map_inline_mark), language = block.language }
	elseif block.discriminator == "list" then
		local items = {}
		--: is(items, List(documents.ListItemWithBlocks(B2)))
		for _, item in ipairs(block.items) do items[#items + 1] = { blocks = map_list(item.blocks, map_inner_block), is_checked = item.is_checked } end
		return { discriminator = "list", items = items, is_ordered = block.is_ordered, first_item_number = block.first_item_number }
	elseif block.discriminator == "quote" then return { discriminator = "quote", blocks = map_list(block.blocks, map_inner_block) }
	elseif block.discriminator == "group" then return { discriminator = "group", group_role = block.group_role, blocks = map_list(block.blocks, map_inner_block) }
	elseif block.discriminator == "table" then
		local rows = {}
		--: is(rows, List(List(documents.DocumentTableCellWithBlocks(B2))))
		for _, row in ipairs(block.rows) do
			local cells = {}
			--: is(cells, List(documents.DocumentTableCellWithBlocks(B2)))
			for _, cell in ipairs(row) do cells[#cells + 1] = { blocks = map_list(cell.blocks, map_inner_block), is_header = cell.is_header, align = cell.align, column_span = cell.column_span, row_span = cell.row_span } end
			rows[#rows + 1] = cells
		end
		return { discriminator = "table", rows = rows }
	else return block end
end

function M.map_inline_mark(mark, get_link_destination, map_inner_block)
	--: is(mark, documents.BuiltInInlineMark(D, B)); is(get_link_destination, Function({ documents.LinkMarkWithDestination(D) }, { D2 })); is(map_inner_block, Function({ B }, { B2 }))
	--: returns(documents.BuiltInInlineMark(D2, B2))
	if mark.discriminator == "link" then return { discriminator = "link", start_byte = mark.start_byte, end_byte = mark.end_byte, destination = get_link_destination(mark), title = mark.title }
	elseif mark.discriminator == "footnote" then return { discriminator = "footnote", start_byte = mark.start_byte, end_byte = mark.end_byte, blocks = map_list(mark.blocks, map_inner_block) }
	else return mark end
end

-- Copies blocks with everything in them, including footnotes. Both functions get a block or a mark after its content was replaced. A mark for
-- which replace_inline_mark returns nil is removed, but not its text. All marks except footnotes are the tables from the original blocks.
-- This supports the built-in kinds. For others, write the same function with the two functions above.
function M.replace_document_blocks_and_inline_marks(blocks, replace_document_block, replace_inline_mark)
	--: is(blocks, List(documents.DocumentBlockWithDestination(D)))
	--: is(replace_document_block, Function({ documents.DocumentBlockWithDestination(D2) }, { documents.DocumentBlockWithDestination(D2) }))
	--: is(replace_inline_mark, Function({ documents.BuiltInInlineMark(D, documents.DocumentBlockWithDestination(D2)) }, { Optional(documents.InlineMarkWithDestination(D2)) }))
	--: returns(List(documents.DocumentBlockWithDestination(D2)))
	local function replace_inner_block(block)
		--: is(block, documents.DocumentBlockWithDestination(D))
		--: returns(documents.DocumentBlockWithDestination(D2))
		return replace_document_block(M.map_document_block(block, replace_inner_block, function(mark)
			--: is(mark, documents.InlineMarkWithDestination(D))
			--: returns(Optional(documents.InlineMarkWithDestination(D2)))
			if mark.discriminator == "footnote" then return replace_inline_mark({ discriminator = "footnote", start_byte = mark.start_byte, end_byte = mark.end_byte, blocks = map_list(mark.blocks, replace_inner_block) }) end
			return replace_inline_mark(mark)
		end))
	end
	return map_list(blocks, replace_inner_block)
end

return M
