-- Replaces the destinations of all links or images in a document, including those in footnotes, for example the path of a file by the URL of its
-- page. If the given function returns nil, the link or the image is removed, but not its text.
--
-- This supports the built-in kinds of blocks and marks. For others, write the same functions with documents.document_block_mapping.
local document_block_mapping = require("documents.document_block_mapping")
--: local documents = require("documents.document")

local M = {}

local function keep_document_block(block)
	--: is(block, documents.DocumentBlockWithDestination(D))
	--: returns(documents.DocumentBlockWithDestination(D))
	return block
end

-- The type of the result contains the new type of the destinations, so passing unresolved links to a function that takes resolved ones is a
-- type error. get_link_destination gets the link from `blocks`, so the caller can find it by its identity, as in Document.link_targets.
function M.resolve_link_destinations(blocks, get_link_destination)
	--: is(blocks, List(documents.DocumentBlockWithDestination(D))); is(get_link_destination, Function({ documents.LinkMarkWithDestination(D) }, { Optional(D2) }))
	--: returns(List(documents.DocumentBlockWithDestination(D2)))
	return document_block_mapping.replace_document_blocks_and_inline_marks(blocks, keep_document_block, function(mark)
		--: is(mark, documents.BuiltInInlineMark(D, documents.DocumentBlockWithDestination(D2)))
		--: returns(Optional(documents.InlineMarkWithDestination(D2)))
		if mark.discriminator ~= "link" then return mark end
		local link_destination = get_link_destination(mark)
		if link_destination == nil then return nil end
		return { discriminator = "link", start_byte = mark.start_byte, end_byte = mark.end_byte, destination = link_destination, title = mark.title }
	end)
end

function M.resolve_image_destinations(blocks, get_image_destination)
	--: is(blocks, List(documents.DocumentBlockWithDestination(D))); is(get_image_destination, Function({ documents.ImageMark }, { Optional(String) }))
	--: returns(List(documents.DocumentBlockWithDestination(D)))
	return document_block_mapping.replace_document_blocks_and_inline_marks(blocks, keep_document_block, function(mark)
		--: is(mark, documents.InlineMarkWithDestination(D))
		--: returns(Optional(documents.InlineMarkWithDestination(D)))
		if mark.discriminator ~= "image" then return mark end
		local image_destination = get_image_destination(mark)
		if not image_destination then return nil end
		return { discriminator = "image", start_byte = mark.start_byte, end_byte = mark.end_byte, destination = image_destination, title = mark.title, html_width = mark.html_width, html_height = mark.html_height }
	end)
end

return M
