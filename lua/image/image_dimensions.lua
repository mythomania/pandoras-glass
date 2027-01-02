-- Finds the dimensions of an image without decoding it.
--: local containers = require("image.metadata.containers")
local metadata_blocks = require("image.metadata.metadata_blocks")
local tiff_structure = require("image.metadata.tiff")

local M = {}

-- How many bytes of a file to read for this. Most formats have the size at the beginning.
M.DIMENSION_READ_BYTES = 2 ^ 16

-- Returns a function that returns the displayed width and height, if the first bytes of a file contain them.
-- metadata_containers: The supported formats, from image.metadata.containers.
function M.create_displayed_dimensions_finder(metadata_containers)
	--: is(metadata_containers, List(containers.MetadataContainer))
	--: returns(Function({ String }, { Optional(Number), Optional(Number) }))
	return function(first_bytes)
		--: is(first_bytes, String)
		--: returns(Optional(Number), Optional(Number))
		local found_metadata = metadata_blocks.create_found_metadata("")
		for _, container in ipairs(metadata_containers) do
			if container.has_signature(first_bytes:sub(1, 64)) then
				pcall(function() container.read_metadata(first_bytes, found_metadata) end)
				break
			end
		end
		local width, height = found_metadata.width, found_metadata.height
		if not (width and height and width > 0 and height > 0) then return nil, nil end
		for _, block in ipairs(found_metadata.blocks) do
			if block.block_type == "exif" then
				local worked, orientation = pcall(function()
					local tiff = tiff_structure.parse_tiff(block.bytes, false)
					local tag = tiff_structure.find_tag(tiff, "Image", tiff_structure.ORIENTATION_TAG)
					return tag and tiff_structure.read_numbers(tiff, tag)[1] or 1
				end)
				if worked and orientation > 4 and orientation <= 8 then return height, width end
				break
			end
		end
		return width, height
	end
end

return M
