-- Replaces the destinations of all links in a document, including those in footnotes, for example the path of a file by the URL of its page.
--
-- The type of the result contains the new type of the destinations, so passing unresolved links to a function that takes resolved ones is a
-- type error. This supports the built-in kinds. For others, write the same function with documents.document_block_mapping.
local document_block_mapping = require("documents.document_block_mapping")
local documents = require("documents.document")

local M = {}

local function resolve_block(block, get_link_destination)
	--: is(block, documents.DocumentBlockWithDestination(D)); is(get_link_destination, Function({ documents.LinkMarkWithDestination(D) }, { D2 }))
	--: returns(documents.DocumentBlockWithDestination(D2))
	local function resolve_inner_block(inner_block)
		--: is(inner_block, documents.DocumentBlockWithDestination(D))
		--: returns(documents.DocumentBlockWithDestination(D2))
		return resolve_block(inner_block, get_link_destination)
	end
	local function resolve_mark(mark)
		--: is(mark, documents.InlineMarkWithDestination(D))
		--: returns(documents.InlineMarkWithDestination(D2))
		return document_block_mapping.map_inline_mark(mark, get_link_destination, resolve_inner_block)
	end
	return document_block_mapping.map_document_block(block, resolve_inner_block, resolve_mark)
end

function M.resolve_link_destinations(blocks, get_link_destination)
	--: is(blocks, List(documents.DocumentBlockWithDestination(D))); is(get_link_destination, Function({ documents.LinkMarkWithDestination(D) }, { D2 }))
	--: returns(List(documents.DocumentBlockWithDestination(D2)))
	local resolved_blocks = {}
	--: is(resolved_blocks, List(documents.DocumentBlockWithDestination(D2)))
	for _, block in ipairs(blocks) do resolved_blocks[#resolved_blocks + 1] = resolve_block(block, get_link_destination) end
	return resolved_blocks
end

return M
