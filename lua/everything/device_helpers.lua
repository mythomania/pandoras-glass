-- The Helpers for texts of other devices (everything.helping_texts).
--
--   device_helpers(tools, { settings, list, kept }) -> helper_of. Those are data.schemas' options
--
-- What a text says is the device's, so it decides neither what is read on this computer nor what is downloaded: of the schemas, only the list that ships and those that were already downloaded from the
-- internet are used. The user's own choices for files aren't, as they can name files here.
local helping = require("data.helping")
local languages = require("data.languages")
local named_schema = require("data.named_schema")
local results = require("results")
local schema_settings = require("data.schema_settings")
local schemas = require("data.schemas")

--: Options = { settings = Function({}, { schema_settings.Settings }), list = Function({}, { Optional(String) }), kept = Function({ String }, { Optional(String) }) }

return function(tools, o)
	--: is(tools, results.Tools); is(o, Options)
	local known_of, without = nil, nil --: is(known_of, Optional(schema_settings.Settings)); is(without, Optional(schema_settings.Settings))
	local known = schemas.new({ settings = function()
		local now = o.settings()
		local own = without
		if not own or known_of ~= now then
			own = { is_on = now.is_on, off = now.off, files = {} } --: is(own, schema_settings.Settings)
			known_of, without = now, own
		end
		return own
	end, may = function(_) return false end, list = o.list, home = "", read_local = function(_) return nil, "it's on this computer" end, kept = o.kept,
		keep = function(_, _) return "Schemas aren't downloaded here." end, fetch = function(_, _, _, told) told(nil, "schemas aren't downloaded here", nil) end })
	return function(name)
		--: is(name, String)
		local format = languages.of(name)
		if not format then return nil end
		return helping.new({ tools = tools, description = function(_, doc)
			local begins, named = named_schema(format.language, doc)
			return known.find(format.id, "/" .. name, begins, named).description
		end })
	end
end
