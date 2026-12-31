-- The same blocks and marks with something else inside of them: other blocks, other marks, other addresses.
--
-- With these, a function for one kind is enough to change that everywhere: it leaves the others to map_block, which calls it again for what is inside of them. So a kind can also be replaced by one that a writer knows.
local documents = require("documents.document")

local M = {}

local function map_list(items, map_item)
	--: is(items, List(T)); is(map_item, Function({ T }, { T2 }))
	--: returns(List(T2))
	local mapped_items = {}
	--: is(mapped_items, List(T2))
	for _, item in ipairs(items) do mapped_items[#mapped_items + 1] = map_item(item) end
	return mapped_items
end

-- The blocks that come out are new ones: what belongs to a block of the source, such as a change of it, can't be asked about them.
function M.map_block(block, map_inner_block, map_mark)
	--: is(block, documents.BuiltInBlock(B, K)); is(map_inner_block, Function({ B }, { B2 })); is(map_mark, Function({ K }, { K2 }))
	--: returns(documents.BuiltInBlock(B2, K2))
	if block.discriminator == "paragraph" then return { discriminator = "paragraph", text = block.text, marks = map_list(block.marks, map_mark) }
	elseif block.discriminator == "heading" then return { discriminator = "heading", text = block.text, marks = map_list(block.marks, map_mark), level = block.level, name = block.name }
	elseif block.discriminator == "code" then return { discriminator = "code", text = block.text, marks = map_list(block.marks, map_mark), language = block.language }
	elseif block.discriminator == "list" then
		local items = {}
		--: is(items, List(documents.ItemOf(B2)))
		for _, item in ipairs(block.items) do items[#items + 1] = { blocks = map_list(item.blocks, map_inner_block), is_checked = item.is_checked } end
		return { discriminator = "list", items = items, is_numbered = block.is_numbered, first_number = block.first_number }
	elseif block.discriminator == "quote" then return { discriminator = "quote", blocks = map_list(block.blocks, map_inner_block) }
	elseif block.discriminator == "group" then return { discriminator = "group", group_role = block.group_role, blocks = map_list(block.blocks, map_inner_block) }
	elseif block.discriminator == "table" then
		local rows = {}
		--: is(rows, List(List(documents.CellOf(B2))))
		for _, row in ipairs(block.rows) do
			local cells = {}
			--: is(cells, List(documents.CellOf(B2)))
			for _, cell in ipairs(row) do cells[#cells + 1] = { blocks = map_list(cell.blocks, map_inner_block), is_heading = cell.is_heading, align = cell.align, columns = cell.columns, rows = cell.rows } end
			rows[#rows + 1] = cells
		end
		return { discriminator = "table", rows = rows }
	else return block end
end

function M.map_mark(mark, get_address, map_inner_block)
	--: is(mark, documents.BuiltInMark(A, B)); is(get_address, Function({ documents.LinkOf(A) }, { A2 })); is(map_inner_block, Function({ B }, { B2 }))
	--: returns(documents.BuiltInMark(A2, B2))
	if mark.discriminator == "link" then return { discriminator = "link", from_byte = mark.from_byte, to_byte = mark.to_byte, address = get_address(mark), title = mark.title }
	elseif mark.discriminator == "note" then return { discriminator = "note", from_byte = mark.from_byte, to_byte = mark.to_byte, blocks = map_list(mark.blocks, map_inner_block) }
	else return mark end
end

return M
