-- Replaces what links lead to, everywhere in a text and in its notes: say, the path of a file by the address of the page that is made of it.
--
-- The type of the result says what links lead to now. So a function that takes AddressedBlock(PageAddress) can't be handed a text whose links are still as somebody wrote them: the checker refuses it.
local documents = require("documents.document")

local M = {}

local function resolve_marks(marks, get_address, resolve_blocks)
	--: is(marks, List(documents.AddressedMark(A))); is(get_address, Function({ documents.AddressedLink(A) }, { B })); is(resolve_blocks, Function({ List(documents.AddressedBlock(A)) }, { List(documents.AddressedBlock(B)) }))
	--: returns(List(documents.AddressedMark(B)))
	local resolved_marks = {}
	--: is(resolved_marks, List(documents.AddressedMark(B)))
	for _, mark in ipairs(marks) do
		if mark.discriminator == "link" then resolved_marks[#resolved_marks + 1] = { discriminator = "link", from_byte = mark.from_byte, to_byte = mark.to_byte, address = get_address(mark), title = mark.title }
		elseif mark.discriminator == "note" then resolved_marks[#resolved_marks + 1] = { discriminator = "note", from_byte = mark.from_byte, to_byte = mark.to_byte, blocks = resolve_blocks(mark.blocks) }
		else resolved_marks[#resolved_marks + 1] = mark end
	end
	return resolved_marks
end

-- The blocks that come out are new ones: what belongs to a block of the source, such as a change of it, can't be asked about them.
function M.resolve_links(blocks, get_address)
	--: is(blocks, List(documents.AddressedBlock(A))); is(get_address, Function({ documents.AddressedLink(A) }, { B }))
	--: returns(List(documents.AddressedBlock(B)))
	local function resolve_blocks(inner_blocks)
		--: is(inner_blocks, List(documents.AddressedBlock(A)))
		--: returns(List(documents.AddressedBlock(B)))
		return M.resolve_links(inner_blocks, get_address)
	end
	local resolved_blocks = {}
	--: is(resolved_blocks, List(documents.AddressedBlock(B)))
	for _, block in ipairs(blocks) do
		if block.discriminator == "paragraph" then resolved_blocks[#resolved_blocks + 1] = { discriminator = "paragraph", text = block.text, marks = resolve_marks(block.marks, get_address, resolve_blocks) }
		elseif block.discriminator == "heading" then resolved_blocks[#resolved_blocks + 1] = { discriminator = "heading", text = block.text, marks = resolve_marks(block.marks, get_address, resolve_blocks), level = block.level, name = block.name }
		elseif block.discriminator == "code" then resolved_blocks[#resolved_blocks + 1] = { discriminator = "code", text = block.text, marks = resolve_marks(block.marks, get_address, resolve_blocks), language = block.language }
		elseif block.discriminator == "list" then
			local items = {}
			--: is(items, List(documents.AddressedItem(B)))
			for item_index, item in ipairs(block.items) do items[item_index] = { blocks = resolve_blocks(item.blocks), is_checked = item.is_checked } end
			resolved_blocks[#resolved_blocks + 1] = { discriminator = "list", items = items, is_numbered = block.is_numbered, first_number = block.first_number }
		elseif block.discriminator == "quote" then resolved_blocks[#resolved_blocks + 1] = { discriminator = "quote", blocks = resolve_blocks(block.blocks) }
		elseif block.discriminator == "group" then resolved_blocks[#resolved_blocks + 1] = { discriminator = "group", group_role = block.group_role, blocks = resolve_blocks(block.blocks) }
		elseif block.discriminator == "table" then
			local rows = {}
			--: is(rows, List(List(documents.AddressedCell(B))))
			for row_index, row in ipairs(block.rows) do
				local cells = {}
				--: is(cells, List(documents.AddressedCell(B)))
				for cell_index, cell in ipairs(row) do cells[cell_index] = { blocks = resolve_blocks(cell.blocks), is_heading = cell.is_heading, align = cell.align, columns = cell.columns, rows = cell.rows } end
				rows[row_index] = cells
			end
			resolved_blocks[#resolved_blocks + 1] = { discriminator = "table", rows = rows }
		else resolved_blocks[#resolved_blocks + 1] = block end
	end
	return resolved_blocks
end

return M
