-- Replacing parts of a document: documents.link_destination_resolution and documents.heading_names, which use documents.document_block_mapping.
local heading_names = require("documents.heading_names")
local link_destination_resolution = require("documents.link_destination_resolution")
local unique_names = require("documents.unique_names")
local support = ...
local eq = support.eq
local T = {}

local function paragraph(text, marks) return { discriminator = "paragraph", text = text, marks = marks or {} } end
local function heading(text, marks) return { discriminator = "heading", text = text, marks = marks or {}, level = 1 } end
local function link(destination) return { discriminator = "link", start_byte = 0, end_byte = 1, destination = destination, title = "title" } end
local function image(destination) return { discriminator = "image", start_byte = 0, end_byte = 1, destination = destination, html_width = "50%" } end
local function footnote(blocks) return { discriminator = "footnote", start_byte = 1, end_byte = 1, blocks = blocks } end
-- One block of each kind that contains others, each with the blocks that create_blocks returns.
local function nest(create_blocks)
	return {
		{ discriminator = "quote", blocks = create_blocks() },
		{ discriminator = "group", group_role = "details", blocks = create_blocks() },
		{ discriminator = "list", items = { { blocks = create_blocks() } }, is_ordered = false, first_item_number = 1 },
		{ discriminator = "table", rows = { { { blocks = create_blocks(), is_header = false, column_span = 1, row_span = 1 } } } },
		paragraph("x", { footnote(create_blocks()) }),
	}
end
-- Returns the blocks that nest() put into each block.
local function list_nested_blocks(blocks) return { blocks[1].blocks[1], blocks[2].blocks[1], blocks[3].items[1].blocks[1], blocks[4].rows[1][1].blocks[1], blocks[5].marks[1].blocks[1] } end

function T.links_are_replaced_or_removed_everywhere()
	local original = nest(function() return { paragraph("ab", { link("a"), image("a"), link("gone") }) } end)
	local resolved = link_destination_resolution.resolve_link_destinations(original, function(mark) if mark.destination ~= "gone" then return mark.destination .. ".html" end end)
	local nested_blocks = list_nested_blocks(resolved)
	eq(#nested_blocks, 5)
	for _, block in ipairs(nested_blocks) do
		eq(block.text, "ab")
		eq(#block.marks, 2)
		eq(block.marks[1].destination, "a.html")
		eq(block.marks[1].title, "title")
		eq(block.marks[2].destination, "a", "an image isn't a link")
	end
	eq(list_nested_blocks(original)[1].marks[1].destination, "a", "the original stays")
end

function T.images_are_replaced_or_removed_everywhere()
	local resolved = link_destination_resolution.resolve_image_destinations(nest(function() return { heading("ab", { image("gone"), link("a"), image("a") }) } end), function(mark) return mark.destination ~= "gone" and "a.webp" or nil end)
	for _, block in ipairs(list_nested_blocks(resolved)) do
		eq(#block.marks, 2)
		eq(block.marks[1].destination, "a")
		eq(block.marks[2].destination, "a.webp")
		eq(block.marks[2].html_width, "50%")
	end
end

function T.the_caller_gets_the_original_link()
	local original_link, received_link = link("a"), nil
	link_destination_resolution.resolve_link_destinations({ { discriminator = "quote", blocks = { heading("x", { original_link }) } } }, function(mark) received_link = mark return "b" end)
	eq(received_link, original_link)
end

function T.headings_get_names_everywhere()
	local create_unique_name = unique_names.create_unique_name_generator()
	local named = heading_names.replace_heading_names(nest(function() return { heading("Part", { link("a") }) } end), function(block) return create_unique_name(block.text) end)
	for i, block in ipairs(list_nested_blocks(named)) do
		eq(block.name, i == 1 and "Part" or "Part-" .. i - 1)
		eq(block.marks[1].destination, "a")
	end
end

return T
