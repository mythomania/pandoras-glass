-- The kinds that people declared for the names of properties (search.property_type), kept in a store (object_store.store): each as a thing of its own with the type as it's
-- written, so that the store has every earlier declaration of a name (docs/store.md).
--
--   kinds_in_store({ store }) -> Kinds. store: a object_store.store Store
--   Kinds:
--     of(name) -> the Kind that is declared for this name; nil: none, and its values are texts. text_of(name) -> the same as it's written
--     names() -> the names that have one, sorted
--     declare(name, text, ended): from now on. text: a type as search.property_type reads it; nil: the name has none any more. ended(why): nil once it's kept
--   What is set already stays as it is: a value that isn't of a kind declared later is still the text that it was.
local property_kind = require("search.property_type")
local stores = require("object_store.store")

--: Options = {
--:   store = stores.Store,
--: }
--: PropertyTypeStore = {
--:   find_property_type = Function({ String }, { Optional(property_kind.PropertyType) }),
--:   find_property_type_text = Function({ String }, { Optional(String) }),
--:   names = Function({}, { List(String) }),
--:   declare = Function({ String, Optional(String), Function({ Optional(String) }, {}) }, {}),
--: }

local KIND, ALL = "property kind", "property kinds"

return function(o)
	--: is(o, Options)
	local store = o.store
	-- The names of all that are declared, with a line break after each: one thing to read instead of a search for each list that is opened.
	local all = store.named(ALL)
	local things, read = {}, {} --: is(things, Map(String, stores.StoredObject)); is(read, Map(String, property_kind.PropertyType))
	local function thing_of(name)
		--: is(name, String)
		--: returns(stores.StoredObject)
		local own = things[name] or store.named(KIND .. "\0" .. name)
		things[name] = own
		return own
	end
	local function text_of(name)
		--: is(name, String)
		--: returns(Optional(String))
		local text = thing_of(name).text("type")
		return text ~= "" and text or nil
	end
	local function names()
		--: returns(List(String))
		local out = {} --: is(out, List(String))
		for name in (all.text("names") or ""):gmatch("[^\n]+") do if text_of(name) then out[#out + 1] = name end end
		table.sort(out)
		return out
	end
	local own = { find_property_type = function(name)
		local text = text_of(name)
		if not text then return nil end
		local kind = read[text] or property_kind.read(text)
		if kind then read[text] = kind end
		return kind
	end, find_property_type_text = text_of, names = names, declare = function(name, text, ended)
		if name == "" or name:find("\n", 1, true) then return ended("a property's name is one line") end
		local kind, why = nil, nil --: is(kind, Optional(property_kind.PropertyType)); is(why, Optional(String))
		if text then kind, why = property_kind.read(text) end
		if text and not kind then return ended(why or "not a type") end
		local written = kind and property_kind.write(kind) or nil
		local now, is_there = names(), false
		for _, one in ipairs(now) do is_there = is_there or one == name end
		if written and not is_there then now[#now + 1] = name end
		local thing = thing_of(name)
		if not store.change({ written and "Declare the kind of a property" or "Remove the kind of a property" }, function()
			thing.set("kind", KIND)
			thing.set("about", name)
			thing.set("type", written)
			all.set("names", table.concat(now, "\n"))
		end, function(trouble) ended(trouble) end) then ended(nil) end
	end } --: is(own, PropertyTypeStore)
	return own
end
