-- The metadata of an image file, whatever format it has. docs/metadata.md has the design.
--
--   reading({ memory, open (linux.system's open_picture), chunk (draw.png_chunk's), flattened }) -> Reading. open: nil where pictures can't be decoded: then `read` finds nothing in the pixels
--     flattened: a image.flattened_reading, for files that hold a flattened image and say about themselves what their own program wrote; nil: those aren't read
--   read(bytes, told): told(Read). The image is only decoded if it can have metadata in its pixels
--   properties: a files.file_search ReadProperties: what images can be found by. It never decodes an image, so metadata hidden in the pixels isn't included, and it only reads the parts of the file that contain metadata
--   json(read) -> what is shown of it, for the view of data files. Names are in the order in which they're meant to be read
--   Read: container: nil if the format isn't known here. found: metadata.found's. hidden: metadata.stealth's. sections, contents: metadata.interpreting's
local byte_functions = require("image.metadata.bytes")
local containers = require("image.metadata.containers")
local entries = require("image.metadata.entries")
local file_finding = require("files.file_search")
local files = require("files.file")
local flattened = require("image.flattened")
local flattened_reading = require("image.flattened_reading")
local metadata_blocks = require("image.metadata.metadata_blocks")
local read_metadata_segments = require("image.metadata.metadata_segments")
local interpreting = require("image.metadata.interpreting")
local file_categories = require("files.file_categories")
local memories = require("bind.memory")
local pictures = require("image.image")
local property = require("search.property")
local results = require("results")
local video_source = require("video.video_source")
local stealth_pnginfo = require("image.metadata.stealth_pnginfo")

local M = {}

--: ImageMetadata = { container = Optional(containers.MetadataContainer), found_metadata = metadata_blocks.FoundMetadata, pixel_metadata = Optional(stealth_pnginfo.PixelMetadata), sections = List(entries.MetadataEntry), content_labels = List(String) }
--: ImageMetadataReaderOptions = { memory = memories.Memory, open = Optional(Function({ video_source.MediaSource, pictures.ImageOpenedCallback }, { pictures.Request })), create_png_chunk = Function({ String, String }, { String }), flattened_image_reader = Optional(flattened_reading.FlattenedImageReader) }
--: MetadataReader = { property_reader = file_finding.ReadProperties, read_metadata = Function({ String, Function({ ImageMetadata }, {}) }, {}) }

-- Has to change when `properties` returns something else for the same file.
local VERSION = "image metadata 4"

function M.json(read)
	--: is(read, ImageMetadata)
	--: returns(String)
	return entries.serialize_entries(read.sections)
end

function M.create_metadata_reader(o)
	--: is(o, ImageMetadataReaderOptions)
	--: returns(MetadataReader)
	local inflate = byte_functions.create_inflate_function(o.memory)
	local known_containers = containers(inflate, o.create_png_chunk)
	local function read_container_metadata(s)
		--: is(s, String)
		--: returns(Optional(containers.MetadataContainer), metadata_blocks.FoundMetadata)
		local container = nil --: is(container, Optional(containers.MetadataContainer))
		for _, candidate in ipairs(known_containers) do if not container and candidate.has_signature(s:sub(1, 64)) then container = candidate end end
		local found_metadata = metadata_blocks.create_found_metadata(container and container.format_label or "Unknown")
		local known_container = container
		if not known_container then metadata_blocks.add_problem(found_metadata, "File", "metadata of this format isn't supported") else
			metadata_blocks.attempt_part(found_metadata, "File", function() known_container.read_metadata(s, found_metadata) end)
		end
		return container, found_metadata
	end
	-- Of a file with a flattened image: what its format says, then what every file has. size: of the file, in bytes.
	local function interpret_flattened_file(flattened_file, error_message, byte_count)
		--: is(flattened_file, Optional(flattened_reading.FlattenedImageFacts)); is(error_message, Optional(String)); is(byte_count, Number)
		--: returns(metadata_blocks.FoundMetadata, List(entries.MetadataEntry), List(property.Property))
		local found_metadata = metadata_blocks.create_found_metadata(flattened_file and flattened_file.format.label or "Unknown")
		if not flattened_file then metadata_blocks.add_problem(found_metadata, "File", error_message or "it can't be read") end
		local facts = flattened_file and flattened_file.facts
		for _, problem in ipairs(facts and facts.problems or {}) do metadata_blocks.add_problem(found_metadata, found_metadata.format_name, problem) end
		found_metadata.width, found_metadata.height = facts and facts.width, facts and facts.height
		local interpretation = interpreting.interpret(found_metadata, nil, byte_count)
		local sections = {} --: is(sections, List(entries.MetadataEntry))
		for _, entry in ipairs(facts and facts.sections or {}) do sections[#sections + 1] = entry end
		for _, section in ipairs(interpretation.sections) do sections[#sections + 1] = section end
		for _, flattened_property in ipairs(facts and facts.properties or {}) do interpretation.properties[#interpretation.properties + 1] = flattened_property end
		return found_metadata, sections, interpretation.properties
	end
	local function read_metadata(s, callback)
		--: is(s, String); is(callback, Function({ ImageMetadata }, {}))
		--: returns()
		local flattened_reader = o.flattened_image_reader
		if flattened_reader and flattened_reader.can_extract_from(s:sub(1, 4096)) then
			flattened_reader.read_facts_from_bytes(s, function(flattened_file, error_message)
				local found_metadata, sections = interpret_flattened_file(flattened_file, error_message, #s)
				callback({ container = nil, found_metadata = found_metadata, pixel_metadata = nil, sections = sections, content_labels = {} })
			end)
			return
		end
		local container, found_metadata = read_container_metadata(s)
		local function finish(pixel_metadata)
			--: is(pixel_metadata, Optional(stealth_pnginfo.PixelMetadata))
			--: returns()
			local interpretation = interpreting.interpret(found_metadata, pixel_metadata, #s)
			callback({ container = container, found_metadata = found_metadata, pixel_metadata = pixel_metadata, sections = interpretation.sections, content_labels = interpretation.content_labels })
		end
		-- More bits are rounded when the image is decoded, and no known program writes metadata there.
		local open = o.open
		if not open or not found_metadata.is_lossless or (found_metadata.bits_per_channel or 8) > 8 then return finish(nil) end
		open({ bytes = s }, function(picture, error_message)
			if not picture then
				metadata_blocks.add_problem(found_metadata, "Metadata in the pixels", error_message or "the image can't be decoded")
				return finish(nil)
			end
			stealth_pnginfo.read_pixel_metadata(picture, inflate, function(pixel_metadata, read_error)
				picture:close()
				if read_error then metadata_blocks.add_problem(found_metadata, "Metadata in the pixels", read_error) end
				finish(pixel_metadata)
			end)
		end)
	end
	local function read_properties(file, name, callback)
		--: is(file, files.File); is(name, Optional(String)); is(callback, results.ResultCallback(Optional(List(property.Property))))
		if name and file_categories.category_id_from_file_name(name) ~= "image" then
			callback(results.success(nil))
			return { cancel = function() end }
		end
		local flattened_reader = o.flattened_image_reader
		local function read_flattened_properties(reader)
			--: is(reader, flattened_reading.FlattenedImageReader)
			--: returns(results.Operation)
			return reader.read_facts(file, function(flattened_file, error_message)
				local _, _, properties = interpret_flattened_file(flattened_file, error_message, file.size_bytes or 0)
				callback(results.success(flattened_file and properties or nil))
			end)
		end
		-- By its name, or without one by how it begins: a search reads each image, and one more read of each would be felt.
		if flattened_reader and name and flattened.has_flattened_image_extension(name) then return read_flattened_properties(flattened_reader) end
		local operation_sequence = results.create_operation_sequence()
		operation_sequence.set_current_operation(read_metadata_segments(file, function(segments_result)
			-- Without metadata, the file can still be found by its name.
			if segments_result.discriminator == "failed" then return callback(results.success(nil)) end
			if segments_result.discriminator ~= "done" then return callback(segments_result) end
			local s = segments_result.value
			if s and flattened_reader and flattened_reader.can_extract_from(s:sub(1, 4096)) then return operation_sequence.set_current_operation(read_flattened_properties(flattened_reader)) end
			if not s then return callback(results.success(nil)) end
			local worked, properties = pcall(function()
				local _, found_metadata = read_container_metadata(s)
				return interpreting.interpret(found_metadata, nil, #s).properties
			end)
			callback(results.success(worked and properties or nil))
		end))
		return operation_sequence.operation
	end
	--: is(read_properties, file_finding.ReadPropertiesOf)
	local metadata_reader = { read_metadata = read_metadata, property_reader = { version = VERSION, read = read_properties } } --: is(metadata_reader, MetadataReader)
	return metadata_reader
end

return M
