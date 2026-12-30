-- From lua/pages/structured_data.lua. Made by lua/watching_from_annotations/write_wrappers.lua: don't change it here.
local structured_data = require("pages.structured_data")
local results = require("results")
local call_observer = require("call_observer")

--: Watcher = {  }

local kinds, texts, walks, M = {}, {}, {}, {}
-- What each wrapped one was, for when it's given back.

function kinds.SaidText(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(structured_data.SaidText, structured_data.SaidText))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.SaidText(value)
	--: is(value, structured_data.SaidText)
	--: returns(String)
	return call_observer.fields("SaidText", call_observer.field("name", call_observer.quoted(value.name)) .. call_observer.field("text", call_observer.quoted(value.text)))
end

function kinds.SaidThing(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(structured_data.SaidThing, structured_data.SaidThing))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.SaidThing(value)
	--: is(value, structured_data.SaidThing)
	--: returns(String)
	return call_observer.fields("SaidThing", call_observer.field("name", call_observer.quoted(value.name)) .. call_observer.field("nested_item", texts.StructuredDataItem(value.nested_item)))
end

function kinds.Said(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(structured_data.Said, structured_data.Said))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Said(value)
	--: is(value, structured_data.Said)
	--: returns(String)
		if value.discriminator == "text" then return texts.SaidText(value)
		else return texts.SaidThing(value) end
end

function kinds.StructuredDataItem(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(structured_data.StructuredDataItem, structured_data.StructuredDataItem))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.StructuredDataItem(value)
	--: is(value, structured_data.StructuredDataItem)
	--: returns(String)
	return call_observer.fields("StructuredDataItem", call_observer.field("kinds", call_observer.list_text(call_observer.quoted)(value.kinds)) .. call_observer.field("properties", call_observer.list_text(texts.Said)(value.properties)))
end

-- For the wrappers of interfaces that have these types in them.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
