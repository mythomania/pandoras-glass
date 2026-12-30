-- Metadata in TIFF files, where it's in tags beside those that describe the pixels.
--
--   read(bytes, found), without(bytes, way): as a Container (metadata.containers). NEEDED: the numbers of the tags that `without` keeps
local bytes = require("image.metadata.bytes")
local founds = require("image.metadata.metadata_blocks")
local tiffs = require("image.metadata.tiff")

local M = {}

-- What a reader needs for the pixels (TIFF 6.0, and the supplements for Adobe Photoshop and for JPEG), with pixel density and orientation.
local NEEDED = {} --: is(NEEDED, Set(Number))
for _, one in ipairs({ 254, 255, 256, 257, 258, 259, 262, 263, 264, 265, 266, 273, 274, 277, 278, 279, 280, 281, 282, 283, 284, 290, 291, 292, 293, 296, 297, 301, 317, 318, 319, 320, 321, 322, 323, 324, 325, 332, 334, 336, 338, 339, 340, 341, 342, 347,
	512, 513, 514, 515, 517, 518, 519, 520, 521, 529, 530, 531, 532, 34675 }) do NEEDED[one] = true end
M.NEEDED = NEEDED
local XMP, IPTC, PHOTOSHOP, PROFILE, LAYERS = 700, 33723, 34377, 34675, 37724

function M.read(s, found)
	--: is(s, String); is(found, founds.Found)
	--: returns()
	found.is_lossless = true
	founds.add_block(found, "exif", "EXIF", s)
	local tiff = tiffs.open(s, true)
	local function first(number)
		--: is(number, Number)
		--: returns(Optional(Number))
		local tag = tiffs.find_tag(tiff, "Image", number)
		return tag and tiffs.numbers(tiff, tag)[1] or nil
	end
	found.width, found.height, found.bits = first(256), first(257), first(258)
	-- Compressed as JPEG.
	local compression = first(259)
	if compression == 6 or compression == 7 then found.is_lossless = false end
	for _, list in ipairs(tiff.lists) do
		for _, tag in ipairs(list.tags) do
			founds.attempt_part(found, "Tag " .. tag.number, function()
				local kind = tag.number
				if kind == XMP then founds.add_block(found, "xmp", "XMP", bytes.read_byte_range(s, tag.at, tag.size))
				elseif kind == IPTC then founds.add_block(found, "iptc", "IPTC", bytes.read_byte_range(s, tag.at, tag.size))
				elseif kind == PHOTOSHOP then founds.resources(found, bytes.read_byte_range(s, tag.at, tag.size))
				elseif kind == LAYERS then founds.add_block(found, "other", "Photoshop layers", bytes.read_byte_range(s, tag.at, tag.size))
				elseif kind == PROFILE and list.name == "Image" then founds.add_block(found, "icc", "Color profile", bytes.read_byte_range(s, tag.at, tag.size)) end
			end)
		end
	end
end

function M.remove_metadata(s)
	--: is(s, String)
	--: returns(String)
	local tiff = tiffs.open(s, true)
	if tiff.problems[1] then error(tiff.problems[1], 0) end
	return bytes.patched(s, tiffs.create_removal_patches(tiff, function(_, tag) return not NEEDED[tag.number] end))
end

return M
