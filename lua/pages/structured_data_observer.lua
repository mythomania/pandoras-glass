-- From lua/pages/structured_data.lua. Made by lua/watching_from_annotations/write_wrappers.lua: don't change it here.
local structured_data = require("pages.structured_data")
local results = require("results")
local call_observer = require("call_observer")

--: Watcher = {  }

local kinds, texts, walks, M = {}, {}, {}, {}
-- By wrapper, the original object, which unwrap() returns.

function kinds.StructuredDataText(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(structured_data.StructuredDataText, structured_data.StructuredDataText))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.StructuredDataText(value)
	--: is(value, structured_data.StructuredDataText)
	--: returns(String)
	return call_observer.format_record("StructuredDataText", call_observer.format_field("name", call_observer.quote_text(value.name)) .. call_observer.format_field("text", call_observer.quote_text(value.text)))
end

function kinds.NestedStructuredData(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(structured_data.NestedStructuredData, structured_data.NestedStructuredData))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.NestedStructuredData(value)
	--: is(value, structured_data.NestedStructuredData)
	--: returns(String)
	return call_observer.format_record("NestedStructuredData", call_observer.format_field("name", call_observer.quote_text(value.name)) .. call_observer.format_field("nested_item", texts.StructuredDataItem(value.nested_item)))
end

function kinds.StructuredDataProperty(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(structured_data.StructuredDataProperty, structured_data.StructuredDataProperty))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.StructuredDataProperty(value)
	--: is(value, structured_data.StructuredDataProperty)
	--: returns(String)
		if value.discriminator == "text" then return texts.StructuredDataText(value)
		else return texts.NestedStructuredData(value) end
end

function kinds.StructuredDataItem(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(structured_data.StructuredDataItem, structured_data.StructuredDataItem))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.StructuredDataItem(value)
	--: is(value, structured_data.StructuredDataItem)
	--: returns(String)
	return call_observer.format_record("StructuredDataItem", call_observer.format_field("item_types", call_observer.create_list_formatter(call_observer.quote_text)(value.item_types)) .. call_observer.format_field("properties", call_observer.create_list_formatter(texts.StructuredDataProperty)(value.properties)))
end

-- For the wrapper modules of interfaces that use these types.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
