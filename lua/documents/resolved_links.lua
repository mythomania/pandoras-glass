-- Replaces what links lead to, everywhere in a text and in its notes: say, the path of a file by the address of the page that is made of it.
--
-- The type of the result says what links lead to now. So a function that takes AddressedBlock(PageAddress) can't be handed a text whose links are still as somebody wrote them: the checker refuses it.
-- This is for blocks without any other kinds. Who has some puts the same together with theirs, of documents.block_mapping.
local block_mapping = require("documents.block_mapping")
local documents = require("documents.document")

local M = {}

local function resolve_block(block, get_address)
	--: is(block, documents.AddressedBlock(A)); is(get_address, Function({ documents.LinkOf(A) }, { A2 }))
	--: returns(documents.AddressedBlock(A2))
	local function resolve_inner_block(inner_block)
		--: is(inner_block, documents.AddressedBlock(A))
		--: returns(documents.AddressedBlock(A2))
		return resolve_block(inner_block, get_address)
	end
	local function resolve_mark(mark)
		--: is(mark, documents.AddressedMark(A))
		--: returns(documents.AddressedMark(A2))
		return block_mapping.map_mark(mark, get_address, resolve_inner_block)
	end
	return block_mapping.map_block(block, resolve_inner_block, resolve_mark)
end

function M.resolve_links(blocks, get_address)
	--: is(blocks, List(documents.AddressedBlock(A))); is(get_address, Function({ documents.LinkOf(A) }, { A2 }))
	--: returns(List(documents.AddressedBlock(A2)))
	local resolved_blocks = {}
	--: is(resolved_blocks, List(documents.AddressedBlock(A2)))
	for _, block in ipairs(blocks) do resolved_blocks[#resolved_blocks + 1] = resolve_block(block, get_address) end
	return resolved_blocks
end

return M
