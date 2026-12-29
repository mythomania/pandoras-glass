-- From lua/pages/facts.lua. Made by lua/watching_from_annotations/write.lua: don't change it here.
local facts = require("pages.facts")
local results = require("results")
local watching = require("watching")

--: Watcher = {  }

local kinds, texts, walks, M = {}, {}, {}, {}
-- What each wrapped one was, for when it's given back.

function kinds.SaidText(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.SaidText, { Watcher }, { watching.Kind(facts.SaidText, facts.SaidText) })
function texts.SaidText(value)
	--: is(value, facts.SaidText)
	return watching.fields("SaidText", watching.field("name", watching.quoted(value.name)) .. watching.field("text", watching.quoted(value.text)))
end

function kinds.SaidThing(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.SaidThing, { Watcher }, { watching.Kind(facts.SaidThing, facts.SaidThing) })
function texts.SaidThing(value)
	--: is(value, facts.SaidThing)
	return watching.fields("SaidThing", watching.field("name", watching.quoted(value.name)) .. watching.field("thing", texts.Fact(value.thing)))
end

function kinds.Said(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.Said, { Watcher }, { watching.Kind(facts.Said, facts.Said) })
function texts.Said(value)
	--: is(value, facts.Said)
		if value.is == "text" then return texts.SaidText(value)
		else return texts.SaidThing(value) end
end

function kinds.Fact(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.Fact, { Watcher }, { watching.Kind(facts.Fact, facts.Fact) })
function texts.Fact(value)
	--: is(value, facts.Fact)
	return watching.fields("Fact", watching.field("kinds", watching.list_text(watching.quoted)(value.kinds)) .. watching.field("properties", watching.list_text(texts.Said)(value.properties)))
end

-- For the wrappers of interfaces that have these types in them.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
