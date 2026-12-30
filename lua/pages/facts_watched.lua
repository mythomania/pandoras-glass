-- From lua/pages/facts.lua. Made by lua/watching_from_annotations/write.lua: don't change it here.
local facts = require("pages.facts")
local results = require("results")
local watching = require("watching")

--: Watcher = {  }

local kinds, texts, walks, M = {}, {}, {}, {}
-- What each wrapped one was, for when it's given back.

function kinds.SaidText(_)
	--: is(_, Watcher)
	--: returns(watching.ValueWrapper(facts.SaidText, facts.SaidText))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.SaidText(value)
	--: is(value, facts.SaidText)
	--: returns(String)
	return watching.fields("SaidText", watching.field("name", watching.quoted(value.name)) .. watching.field("text", watching.quoted(value.text)))
end

function kinds.SaidThing(_)
	--: is(_, Watcher)
	--: returns(watching.ValueWrapper(facts.SaidThing, facts.SaidThing))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.SaidThing(value)
	--: is(value, facts.SaidThing)
	--: returns(String)
	return watching.fields("SaidThing", watching.field("name", watching.quoted(value.name)) .. watching.field("nested_item", texts.StructuredDataItem(value.nested_item)))
end

function kinds.Said(_)
	--: is(_, Watcher)
	--: returns(watching.ValueWrapper(facts.Said, facts.Said))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Said(value)
	--: is(value, facts.Said)
	--: returns(String)
		if value.discriminator == "text" then return texts.SaidText(value)
		else return texts.SaidThing(value) end
end

function kinds.StructuredDataItem(_)
	--: is(_, Watcher)
	--: returns(watching.ValueWrapper(facts.StructuredDataItem, facts.StructuredDataItem))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.StructuredDataItem(value)
	--: is(value, facts.StructuredDataItem)
	--: returns(String)
	return watching.fields("StructuredDataItem", watching.field("kinds", watching.list_text(watching.quoted)(value.kinds)) .. watching.field("properties", watching.list_text(texts.Said)(value.properties)))
end

-- For the wrappers of interfaces that have these types in them.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
