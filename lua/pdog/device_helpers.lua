-- The LanguageAssistants for texts of other devices (pdog.helping_texts).
--
--   device_helpers(tools, { settings, list, kept }) -> get_assistant. Those are data.schemas' options
--
-- What a text says is the device's, so it decides neither what is read on this computer nor what is downloaded: of the schemas, only the list that ships and those that were already downloaded from the
-- internet are used. The user's own choices for files aren't, as they can name files here.
local helping = require("data.completion")
local languages = require("data.languages")
local named_schema = require("data.named_schema")
local results = require("results")
local schema_settings = require("data.schema_settings")
local schemas = require("data.schemas")

--: Options = { settings = Function({}, { schema_settings.Settings }), list = Function({}, { Optional(String) }), kept = Function({ String }, { Optional(String) }) }
--: is_data_type(Options)

return function(tools, o)
	--: is(tools, results.EventLoop); is(o, Options)
	local known_of, without = nil, nil --: is(known_of, Optional(schema_settings.Settings)); is(without, Optional(schema_settings.Settings))
	local known = schemas.new({ settings = function()
		local now = o.settings()
		local own = without
		if not own or known_of ~= now then
			own = { disabled_formats = now.disabled_formats, files = {} } --: is(own, schema_settings.Settings)
			known_of, without = now, own
		end
		return own
	end, is_downloaded_automatically = function(_) return false end, list = o.list, home_folder_path = "", read_local = function(_) return nil, "it's on this computer" end, read_cached_schema = o.kept,
		write_cached_schema = function(_, _) return "Schemas aren't downloaded here." end, fetch = function(_, _, _, told) told(nil, "schemas aren't downloaded here", nil) end })
	return function(name)
		--: is(name, String)
		local format = languages.find_format_by_file_name(name)
		if not format then return nil end
		return helping.new({ event_loop = tools, description = function(_, doc)
			local begins, named = named_schema(format.language, doc)
			return known.find_schema(format.id, "/" .. name, begins, named).description
		end })
	end
end
