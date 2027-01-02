-- What somebody has typed and not saved, kept in this browser until it's saved or discarded: also if the page is closed, the computer can't be reached, or the file is only opened again another day.
--
--   unsaved.new({ storage, share, log }) -> Unsaved. share: what the shared thing is called, as another link can lead to something else at the same address
--     keep(at, out, texts) -> whether the browser has kept it. out: that of its window. texts: by the names of the fields
--     find(at) -> { out, texts }, or nil. drop(at). move(at, to): the file is somewhere else now
local browsers = require("web.browser")
local json = require("web.json")

local M = {}

--: local Json = json.Json
--: Kept = { out = Json, texts = Map(String, String) }
--: Options = { storage = browsers.Storage, share = String, log = Function({ String }, {}) }
--: is_data_type(Options)
--: Unsaved = { keep = Function({ String, Json, Map(String, String) }, { Boolean }), drop = Function({ String }, {}), move = Function({ String, String }, {}), find = Function({ String }, { Optional(Kept) }) }

function M.new(o)
	--: is(o, Options)
	--: returns(Unsaved)
	local storage = o.storage
	local function key(at)
		--: is(at, String)
		--: returns(String)
		return "unsaved " .. o.share .. " " .. at
	end
	return { keep = function(at, out, texts)
		local fields = {} --: is(fields, Map(String, Json))
		for name, text in pairs(texts) do fields[name] = text end
		local value = { discriminator = "object", fields = { out = out, texts = { discriminator = "object", fields = fields } } } --: is(value, Json)
		local ok, why = pcall(function()
			storage.setItem(key(at), json.serialize_surrogateescape(value))
		end)
		if not ok then o.log("Can't keep what isn't saved. " .. why) end
		return ok == true
	end, drop = function(at) storage.removeItem(key(at)) end, move = function(at, to)
		local text = storage.getItem(key(at))
		if not text then return end
		storage.setItem(key(to), text)
		storage.removeItem(key(at))
	end, find = function(at)
		local value = json.parse(storage.getItem(key(at)) or "null")
		if type(value) ~= "table" or value.discriminator ~= "object" then return nil end
		local out, given, texts = value.fields.out, value.fields.texts, {} --: is(texts, Map(String, String))
		if out == nil or type(given) ~= "table" or given.discriminator ~= "object" then return nil end
		for name, text in pairs(given.fields) do if type(text) == "string" then texts[name] = text end end
		return { out = out, texts = texts }
	end }
end

return M
