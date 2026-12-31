-- The metadata of an image file, whatever format it has. docs/metadata.md has the design.
--
--   reading({ memory, open (linux.system's open_picture), chunk (draw.png_chunk's), flattened }) -> Reading. open: nil where pictures can't be decoded: then `read` finds nothing in the pixels
--     flattened: a image.flattened_reading, for files that hold a flattened image and say about themselves what their own program wrote; nil: those aren't read
--   read(bytes, told): told(Read). The image is only decoded if it can have metadata in its pixels
--   properties: a files.file_search ReadProperties: what images can be found by. It never decodes an image, so metadata hidden in the pixels isn't included, and it only reads the parts of the file that contain metadata
--   json(read) -> what is shown of it, for the view of data files. Names are in the order in which they're meant to be read
--   Read: container: nil if the format isn't known here. found: metadata.found's. hidden: metadata.stealth's. sections, contents: metadata.interpreting's
local bytes_ = require("image.metadata.bytes")
local containers = require("image.metadata.containers")
local entries = require("image.metadata.entries")
local file_finding = require("files.file_search")
local files = require("files.file")
local flattened = require("image.flattened")
local flattened_reading = require("image.flattened_reading")
local founds = require("image.metadata.metadata_blocks")
local in_parts = require("image.metadata.metadata_segments")
local interpreting = require("image.metadata.interpreting")
local kinds = require("files.file_categories")
local memories = require("bind.memory")
local pictures = require("image.image")
local property = require("search.property")
local results = require("results")
local sources = require("video.video_source")
local stealth = require("image.metadata.stealth_pnginfo")

local M = {}

--: Read = { container = Optional(containers.Container), found = founds.Found, hidden = Optional(stealth.Hidden), sections = List(entries.Entry), contents = List(String) }
--: Options = { memory = memories.Memory, open = Optional(Function({ sources.MediaSource, pictures.ImageOpenedCallback }, { pictures.Request })), chunk = Function({ String, String }, { String }), flattened = Optional(flattened_reading.Reading) }
--: MetadataReader = { properties = file_finding.ReadProperties, read = Function({ String, Function({ Read }, {}) }, {}) }

-- Has to change when `properties` returns something else for the same file.
local VERSION = "image metadata 4"

function M.json(read)
	--: is(read, Read)
	--: returns(String)
	return entries.write(read.sections)
end

function M.new(o)
	--: is(o, Options)
	--: returns(MetadataReader)
	local inflate = bytes_.inflater(o.memory)
	local all = containers(inflate, o.chunk)
	local function found_in(s)
		--: is(s, String)
		--: returns(Optional(containers.Container), founds.Found)
		local container = nil --: is(container, Optional(containers.Container))
		for _, one in ipairs(all) do if not container and one.is(s:sub(1, 64)) then container = one end end
		local found = founds.new(container and container.label or "Unknown")
		local known = container
		if not known then founds.fail(found, "File", "metadata of this format isn't supported") else
			founds.attempt_part(found, "File", function() known.read(s, found) end)
		end
		return container, found
	end
	-- Of a file with a flattened image: what its format says, then what every file has. size: of the file, in bytes.
	local function interpret_packed(read_, error_message, size)
		--: is(read_, Optional(flattened_reading.Found)); is(error_message, Optional(String)); is(size, Number)
		--: returns(founds.Found, List(entries.Entry), List(property.Property))
		local found = founds.new(read_ and read_.format.label or "Unknown")
		if not read_ then founds.fail(found, "File", error_message or "it can't be read") end
		local facts = read_ and read_.facts
		for _, problem in ipairs(facts and facts.problems or {}) do founds.fail(found, found.format, problem) end
		found.width, found.height = facts and facts.width, facts and facts.height
		local meaning = interpreting.interpret(found, nil, size)
		local sections = {} --: is(sections, List(entries.Entry))
		for _, entry in ipairs(facts and facts.sections or {}) do sections[#sections + 1] = entry end
		for _, section in ipairs(meaning.sections) do sections[#sections + 1] = section end
		for _, one in ipairs(facts and facts.properties or {}) do meaning.properties[#meaning.properties + 1] = one end
		return found, sections, meaning.properties
	end
	local function read(s, callback)
		--: is(s, String); is(callback, Function({ Read }, {}))
		--: returns()
		local packed = o.flattened
		if packed and packed.can_extract_from(s:sub(1, 4096)) then
			packed.read_facts_of(s, function(read_, error_message)
				local found, sections = interpret_packed(read_, error_message, #s)
				callback({ container = nil, found = found, hidden = nil, sections = sections, contents = {} })
			end)
			return
		end
		local container, found = found_in(s)
		local function finish(hidden)
			--: is(hidden, Optional(stealth.Hidden))
			--: returns()
			local meaning = interpreting.interpret(found, hidden, #s)
			callback({ container = container, found = found, hidden = hidden, sections = meaning.sections, contents = meaning.contents })
		end
		-- More bits are rounded when the image is decoded, and no known program writes metadata there.
		local open = o.open
		if not open or not found.is_lossless or (found.bits or 8) > 8 then return finish(nil) end
		open({ bytes = s }, function(picture, error_message)
			if not picture then
				founds.fail(found, "Metadata in the pixels", error_message or "the image can't be decoded")
				return finish(nil)
			end
			stealth.read(picture, inflate, function(hidden, trouble)
				picture:close()
				if trouble then founds.fail(found, "Metadata in the pixels", trouble) end
				finish(hidden)
			end)
		end)
	end
	local function read_properties(file, name, callback)
		--: is(file, files.File); is(name, Optional(String)); is(callback, results.ResultCallback(Optional(List(property.Property))))
		if name and kinds.category_id_from_file_name(name) ~= "image" then
			callback(results.success(nil))
			return { cancel = function() end }
		end
		local packed = o.flattened
		local function read_packed(with)
			--: is(with, flattened_reading.Reading)
			--: returns(results.Operation)
			return with.read_facts(file, function(read_, error_message)
				local _, _, all = interpret_packed(read_, error_message, file.size_bytes or 0)
				callback(results.success(read_ and all or nil))
			end)
		end
		-- By its name, or without one by how it begins: a search reads each image, and one more read of each would be felt.
		if packed and name and flattened.has_ending(name) then return read_packed(packed) end
		local steps = results.create_operation_sequence()
		steps.set_current_operation(in_parts(file, function(part)
			-- Without metadata, the file can still be found by its name.
			if part.discriminator == "failed" then return callback(results.success(nil)) end
			if part.discriminator ~= "done" then return callback(part) end
			local s = part.value
			if s and packed and packed.can_extract_from(s:sub(1, 4096)) then return steps.set_current_operation(read_packed(packed)) end
			if not s then return callback(results.success(nil)) end
			local worked, all = pcall(function()
				local _, found = found_in(s)
				return interpreting.interpret(found, nil, #s).properties
			end)
			callback(results.success(worked and all or nil))
		end))
		return steps.operation
	end
	--: is(read_properties, file_finding.ReadPropertiesOf)
	local new = { read = read, properties = { version = VERSION, read = read_properties } } --: is(new, MetadataReader)
	return new
end

return M
