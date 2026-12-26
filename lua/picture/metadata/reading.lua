-- The metadata of an image file, whatever format it has. docs/metadata.md has the design.
--
--   reading({ memory, open (linux.system's open_picture), chunk (draw.png_chunk's) }) -> Reading
--   read(bytes, told): told(Read). The image is only decoded if it can have metadata in its pixels
--   json(read) -> what is shown of it, for the view of data files. Names are in the order in which they're meant to be read
--   Read: container: nil if the format isn't known here. found: metadata.found's. hidden: metadata.stealth's. sections, contents: metadata.interpreting's
local bytes_ = require("picture.metadata.bytes")
local containers = require("picture.metadata.containers")
local entries = require("picture.metadata.entries")
local founds = require("picture.metadata.found")
local interpreting = require("picture.metadata.interpreting")
local memories = require("bind.memory")
local pictures = require("picture.picture")
local sources = require("film.source")
local stealth = require("picture.metadata.stealth")

local M = {}

--: Read = { container = Optional(containers.Container), found = founds.Found, hidden = Optional(stealth.Hidden), sections = List(entries.Entry), contents = List(String) }
--: Options = { memory = memories.Memory, open = Function({ sources.From, pictures.Opened }, { pictures.Request }), chunk = Function({ String, String }, { String }) }
--: Reading = { read = Function({ String, Function({ Read }, {}) }, {}) }

function M.json(read)
	--: is(read, Read)
	return entries.write(read.sections)
end
--: is_function(M.json, { Read }, { String })

function M.new(o)
	--: is(o, Options)
	local inflate = bytes_.inflater(o.memory)
	local all = containers(inflate, o.chunk)
	local function read(s, told)
		--: is(s, String); is(told, Function({ Read }, {}))
		local container = nil --: is(container, Optional(containers.Container))
		for _, one in ipairs(all) do if not container and one.is(s:sub(1, 64)) then container = one end end
		local found = founds.new(container and container.label or "Unknown")
		local known = container
		if not known then founds.fail(found, "File", "metadata of this format isn't supported") else
			founds.attempt_part(found, "File", function() known.read(s, found) end)
		end
		local function finish(hidden)
			--: is(hidden, Optional(stealth.Hidden))
			local meaning = interpreting.interpret(found, hidden, #s)
			told({ container = container, found = found, hidden = hidden, sections = meaning.sections, contents = meaning.contents })
		end
		--: is_function(finish, { Optional(stealth.Hidden) }, {})
		-- More bits are rounded when the image is decoded, and no known program writes metadata there.
		if not found.is_lossless or (found.bits or 8) > 8 then return finish(nil) end
		o.open({ bytes = s }, function(picture, why)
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
	local new = { read = read } --: is(new, Reading)
	return new
end
--: is_function(M.new, { Options }, { Reading })

return M
