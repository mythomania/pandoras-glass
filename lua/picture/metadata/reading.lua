-- The metadata of an image file, whatever format it has. docs/metadata.md has the design.
--
--   reading({ memory, open (linux.system's open_picture), chunk (draw.png_chunk's), flattened }) -> Reading. open: nil where pictures can't be decoded: then `read` finds nothing in the pixels
--     flattened: a picture.flattened_reading, for files that hold a flattened image and say about themselves what their own program wrote; nil: those aren't read
--   read(bytes, told): told(Read). The image is only decoded if it can have metadata in its pixels
--   properties: a files.finding ReadProperties: what images can be found by. It never decodes an image, so metadata hidden in the pixels isn't included, and it only reads the parts of the file that contain metadata
--   json(read) -> what is shown of it, for the view of data files. Names are in the order in which they're meant to be read
--   Read: container: nil if the format isn't known here. found: metadata.found's. hidden: metadata.stealth's. sections, contents: metadata.interpreting's
local bytes_ = require("picture.metadata.bytes")
local containers = require("picture.metadata.containers")
local entries = require("picture.metadata.entries")
local file_finding = require("files.finding")
local files = require("files.file")
local flattened = require("picture.flattened")
local flattened_reading = require("picture.flattened_reading")
local founds = require("picture.metadata.found")
local in_parts = require("picture.metadata.in_parts")
local interpreting = require("picture.metadata.interpreting")
local kinds = require("files.kinds")
local memories = require("bind.memory")
local pictures = require("picture.picture")
local property = require("finding.property")
local results = require("results")
local sources = require("film.source")
local stealth = require("picture.metadata.stealth")

local M = {}

--: Read = { container = Optional(containers.Container), found = founds.Found, hidden = Optional(stealth.Hidden), sections = List(entries.Entry), contents = List(String) }
--: Options = { memory = memories.Memory, open = Optional(Function({ sources.From, pictures.Opened }, { pictures.Request })), chunk = Function({ String, String }, { String }), flattened = Optional(flattened_reading.Reading) }
--: Reading = { properties = file_finding.ReadProperties, read = Function({ String, Function({ Read }, {}) }, {}) }

-- Has to change when `properties` returns something else for the same file.
local VERSION = "image metadata 4"

function M.json(read)
	--: is(read, Read)
	return entries.write(read.sections)
end
--: is_function(M.json, { Read }, { String })

function M.new(o)
	--: is(o, Options)
	local inflate = bytes_.inflater(o.memory)
	local all = containers(inflate, o.chunk)
	local function found_in(s)
		--: is(s, String)
		local container = nil --: is(container, Optional(containers.Container))
		for _, one in ipairs(all) do if not container and one.is(s:sub(1, 64)) then container = one end end
		local found = founds.new(container and container.label or "Unknown")
		local known = container
		if not known then founds.fail(found, "File", "metadata of this format isn't supported") else
			founds.attempt_part(found, "File", function() known.read(s, found) end)
		end
		return container, found
	end
	--: is_function(found_in, { String }, { Optional(containers.Container), founds.Found })
	-- Of a file with a flattened image: what its format says, then what every file has. size: of the file, in bytes.
	local function interpret_packed(read_, why, size)
		--: is(read_, Optional(flattened_reading.Found)); is(why, Optional(String)); is(size, Number)
		local found = founds.new(read_ and read_.format.label or "Unknown")
		if not read_ then founds.fail(found, "File", why or "it can't be read") end
		local facts = read_ and read_.facts
		for _, problem in ipairs(facts and facts.problems or {}) do founds.fail(found, found.format, problem) end
		found.width, found.height = facts and facts.width, facts and facts.height
		local meaning = interpreting.interpret(found, nil, size)
		local sections = {} --: is(sections, List(entries.Entry))
		for _, one in ipairs(facts and facts.sections or {}) do sections[#sections + 1] = one end
		for _, one in ipairs(meaning.sections) do sections[#sections + 1] = one end
		for _, one in ipairs(facts and facts.properties or {}) do meaning.properties[#meaning.properties + 1] = one end
		return found, sections, meaning.properties
	end
	--: is_function(interpret_packed, { Optional(flattened_reading.Found), Optional(String), Number }, { founds.Found, List(entries.Entry), List(property.Property) })
	local function read(s, told)
		--: is(s, String); is(told, Function({ Read }, {}))
		local packed = o.flattened
		if packed and packed.begins(s:sub(1, 4096)) then
			packed.read_facts_of(s, function(read_, why)
				local found, sections = interpret_packed(read_, why, #s)
				told({ container = nil, found = found, hidden = nil, sections = sections, contents = {} })
			end)
			return
		end
		local container, found = found_in(s)
		local function finish(hidden)
			--: is(hidden, Optional(stealth.Hidden))
			local meaning = interpreting.interpret(found, hidden, #s)
			told({ container = container, found = found, hidden = hidden, sections = meaning.sections, contents = meaning.contents })
		end
		--: is_function(finish, { Optional(stealth.Hidden) }, {})
		-- More bits are rounded when the image is decoded, and no known program writes metadata there.
		local open = o.open
		if not open or not found.is_lossless or (found.bits or 8) > 8 then return finish(nil) end
		open({ bytes = s }, function(picture, why)
			if not picture then
				founds.fail(found, "Metadata in the pixels", why or "the image can't be decoded")
				return finish(nil)
			end
			stealth.read(picture, inflate, function(hidden, trouble)
				picture:close()
				if trouble then founds.fail(found, "Metadata in the pixels", trouble) end
				finish(hidden)
			end)
		end)
	end
	local function read_properties(file, name, told)
		--: is(file, files.File); is(name, Optional(String)); is(told, results.Told(Optional(List(property.Property))))
		if name and kinds.of(name) ~= "image" then
			told(results.done(nil))
			return { stop = function() end }
		end
		local packed = o.flattened
		local function read_packed(with)
			--: is(with, flattened_reading.Reading)
			return with.read_facts(file, function(read_, why)
				local _, _, all = interpret_packed(read_, why, file.size_bytes or 0)
				told(results.done(read_ and all or nil))
			end)
		end
		--: is_function(read_packed, { flattened_reading.Reading }, { results.Running })
		-- By its name, or without one by how it begins: a search reads each image, and one more read of each would be felt.
		if packed and name and flattened.has_ending(name) then return read_packed(packed) end
		local steps = results.steps()
		steps.now(in_parts(file, function(part)
			-- Without metadata, the file can still be found by its name.
			if part.is == "failed" then return told(results.done(nil)) end
			if part.is ~= "done" then return told(part) end
			local s = part.value
			if s and packed and packed.begins(s:sub(1, 4096)) then return steps.now(read_packed(packed)) end
			local all = s and attempt(function()
				local _, found = found_in(s)
				return interpreting.interpret(found, nil, #s).properties
			end)
			told(results.done(all or nil))
		end))
		return steps.running
	end
	--: is(read_properties, file_finding.ReadPropertiesOf)
	local new = { read = read, properties = { version = VERSION, read = read_properties } } --: is(new, Reading)
	return new
end
--: is_function(M.new, { Options }, { Reading })

return M
