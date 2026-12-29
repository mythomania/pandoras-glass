-- From lua/everything/text_helping.lua. Made by lua/web/carried_from_annotations/write.lua: don't change it here.
local carried = require("web.carried")
local text_helping = require("everything.text_helping")
local json = require("web.json")
local values = require("web.values")
local weak = require("web.weak")

-- Another one if the types are others, so that nothing old is read as something new.
local VERSION = "fae3bfe5"
local M = {}
-- What each thing is that was given out, by its Entry; and in the page, where each came from.
local TextHelping_of = weak.create() --: is(TextHelping_of, weak.Weak(carried.Entry, text_helping.TextHelping))
local TextHelping_at = weak.create() --: is(TextHelping_at, weak.Weak(text_helping.TextHelping, String))

function M.Kind(_)
	local function write(value)
		--: is(value, text_helping.Kind)
		return json.any_text(value)
	end
	--: is_function(write, { text_helping.Kind, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local text = values.text(value)
		if text == "mistake" then return "mistake" end
		if text == "doubt" then return "doubt" end
		if text == "hint" then return "hint" end
		return values.wrong("Kind")
	end
	--: is_function(read, { Optional(json.Json) }, { text_helping.Kind })
	local function key(_)
		return nil
	end
	--: is_function(key, { text_helping.Kind }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Kind, { carried.Side }, { carried.Carried(text_helping.Kind) })

function M.NewText(_)
	local function write(value, way)
		--: is(value, text_helping.NewText)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("name", carried.text.write(value.name, way .. "/name")), carried.field("text", carried.content.write(value.text, way .. "/text")) }) .. "}"
	end
	--: is_function(write, { text_helping.NewText, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { name = carried.text.read(f.name), text = carried.content.read(f.text) }
	end
	--: is_function(read, { Optional(json.Json) }, { text_helping.NewText })
	local function key() return nil end
	--: is_function(key, { text_helping.NewText }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.NewText, { carried.Side }, { carried.Carried(text_helping.NewText) })

function M.Place(_)
	local function write(value, way)
		--: is(value, text_helping.Place)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("name", carried.text.write(value.name, way .. "/name")), carried.field("text", carried.content.write(value.text, way .. "/text")), carried.field("at_byte", carried.number.write(value.at_byte, way .. "/at_byte")) }) .. "}"
	end
	--: is_function(write, { text_helping.Place, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { name = carried.text.read(f.name), text = carried.content.read(f.text), at_byte = carried.number.read(f.at_byte) }
	end
	--: is_function(read, { Optional(json.Json) }, { text_helping.Place })
	local function key() return nil end
	--: is_function(key, { text_helping.Place }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Place, { carried.Side }, { carried.Carried(text_helping.Place) })

function M.Change(_)
	local function write(value, way)
		--: is(value, text_helping.Change)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("from_byte", carried.number.write(value.from_byte, way .. "/from_byte")), carried.field("to_byte", carried.number.write(value.to_byte, way .. "/to_byte")), carried.field("text", carried.content.write(value.text, way .. "/text")) }) .. "}"
	end
	--: is_function(write, { text_helping.Change, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { from_byte = carried.number.read(f.from_byte), to_byte = carried.number.read(f.to_byte), text = carried.content.read(f.text) }
	end
	--: is_function(read, { Optional(json.Json) }, { text_helping.Change })
	local function key() return nil end
	--: is_function(key, { text_helping.Change }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Change, { carried.Side }, { carried.Carried(text_helping.Change) })

function M.Run(_)
	local function write(value, way)
		--: is(value, text_helping.Run)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("text", carried.content.write(value.text, way .. "/text")), carried.field("how", carried.text.write(value.how, way .. "/how")) }) .. "}"
	end
	--: is_function(write, { text_helping.Run, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { text = carried.content.read(f.text), how = carried.text.read(f.how) }
	end
	--: is_function(read, { Optional(json.Json) }, { text_helping.Run })
	local function key() return nil end
	--: is_function(key, { text_helping.Run }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Run, { carried.Side }, { carried.Carried(text_helping.Run) })

function M.Part(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, text_helping.Part)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("kind", carried.text.write(value.kind, way .. "/kind")), carried.field("depth", carried.number.write(value.depth, way .. "/depth")), carried.field("sign", carried.content.write(value.sign, way .. "/sign")), carried.field("runs", carried.list(M.Run(side), side).write(value.runs, way .. "/runs")) }) .. "}"
	end
	--: is_function(write, { text_helping.Part, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { kind = carried.text.read(f.kind), depth = carried.number.read(f.depth), sign = carried.content.read(f.sign), runs = carried.list(M.Run(side), side).read(f.runs) }
	end
	--: is_function(read, { Optional(json.Json) }, { text_helping.Part })
	local function key() return nil end
	--: is_function(key, { text_helping.Part }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Part, { carried.Side }, { carried.Carried(text_helping.Part) })

function M.Choice(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, text_helping.Choice)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("label", carried.content.write(value.label, way .. "/label")), carried.field("about", carried.list(M.Part(side), side).write(value.about, way .. "/about")), carried.field("changes", carried.list(M.Change(side), side).write(value.changes, way .. "/changes")) }) .. "}"
	end
	--: is_function(write, { text_helping.Choice, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { label = carried.content.read(f.label), about = carried.list(M.Part(side), side).read(f.about), changes = carried.list(M.Change(side), side).read(f.changes) }
	end
	--: is_function(read, { Optional(json.Json) }, { text_helping.Choice })
	local function key() return nil end
	--: is_function(key, { text_helping.Choice }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Choice, { carried.Side }, { carried.Carried(text_helping.Choice) })

function M.Problem(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, text_helping.Problem)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("from_byte", carried.number.write(value.from_byte, way .. "/from_byte")), carried.field("to_byte", carried.number.write(value.to_byte, way .. "/to_byte")), carried.field("kind", M.Kind(side).write(value.kind, way .. "/kind")), carried.field("message", carried.content.write(value.message, way .. "/message")) }) .. "}"
	end
	--: is_function(write, { text_helping.Problem, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { from_byte = carried.number.read(f.from_byte), to_byte = carried.number.read(f.to_byte), kind = M.Kind(side).read(f.kind), message = carried.content.read(f.message) }
	end
	--: is_function(read, { Optional(json.Json) }, { text_helping.Problem })
	local function key() return nil end
	--: is_function(key, { text_helping.Problem }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Problem, { carried.Side }, { carried.Carried(text_helping.Problem) })

function M.Problems(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, text_helping.Problems)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("problems", carried.list(M.Problem(side), side).write(value.problems, way .. "/problems")) }) .. "}"
	end
	--: is_function(write, { text_helping.Problems, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { problems = carried.list(M.Problem(side), side).read(f.problems) }
	end
	--: is_function(read, { Optional(json.Json) }, { text_helping.Problems })
	local function key() return nil end
	--: is_function(key, { text_helping.Problems }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Problems, { carried.Side }, { carried.Carried(text_helping.Problems) })

function M.Choices(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, text_helping.Choices)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("choices", carried.list(M.Choice(side), side).write(value.choices, way .. "/choices")) }) .. "}"
	end
	--: is_function(write, { text_helping.Choices, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { choices = carried.list(M.Choice(side), side).read(f.choices) }
	end
	--: is_function(read, { Optional(json.Json) }, { text_helping.Choices })
	local function key() return nil end
	--: is_function(key, { text_helping.Choices }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Choices, { carried.Side }, { carried.Carried(text_helping.Choices) })

function M.Explanation(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, text_helping.Explanation)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("about", carried.list(M.Part(side), side).write(value.about, way .. "/about")) }) .. "}"
	end
	--: is_function(write, { text_helping.Explanation, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { about = carried.list(M.Part(side), side).read(f.about) }
	end
	--: is_function(read, { Optional(json.Json) }, { text_helping.Explanation })
	local function key() return nil end
	--: is_function(key, { text_helping.Explanation }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Explanation, { carried.Side }, { carried.Carried(text_helping.Explanation) })

function M.TextHelping(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, text_helping.TextHelping)
		--: is(way, String)
		local at = TextHelping_at.get(value)
		if at then return carried.reference(at, {  }) end
		local calls = {} --: is(calls, Map(String, carried.Callable))
		local own_list_problems = value.list_problems
		calls["list_problems"] = { does = "reads", call = function(given, own_way, hear)
			local own_given = M.NewText(side).read(given)
			return carried.give(function(told) return own_list_problems(own_given, told) end, M.Problems(side), own_way, hear)
		end }
		local own_list_fixes = value.list_fixes
		calls["list_fixes"] = { does = "reads", call = function(given, own_way, hear)
			local own_given = M.Place(side).read(given)
			return carried.give(function(told) return own_list_fixes(own_given, told) end, M.Choices(side), own_way, hear)
		end }
		local own_complete = value.complete
		calls["complete"] = { does = "reads", call = function(given, own_way, hear)
			local own_given = M.Place(side).read(given)
			return carried.give(function(told) return own_complete(own_given, told) end, M.Choices(side), own_way, hear)
		end }
		local own_explain = value.explain
		calls["explain"] = { does = "reads", call = function(given, own_way, hear)
			local own_given = M.Place(side).read(given)
			return carried.give(function(told) return own_explain(own_given, told) end, M.Explanation(side), own_way, hear)
		end }
		local entry = side.add(way, "everything.text_helping.TextHelping", carried.join({  }), calls)
		TextHelping_of.set(entry, value)
		return entry.text
	end
	--: is_function(write, { text_helping.TextHelping, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		local at = values.text(f.at)
		if values.is_nil(f.can) then
			local entry = side.find(at)
			return entry and TextHelping_of.get(entry) or values.wrong("TextHelping")
		end
		local own = {
			list_problems = function(given, told) return carried.ask(side, at, "list_problems", "reads", M.NewText(side).write(given, ""), M.Problems(side), told) end,
			list_fixes = function(given, told) return carried.ask(side, at, "list_fixes", "reads", M.Place(side).write(given, ""), M.Choices(side), told) end,
			complete = function(given, told) return carried.ask(side, at, "complete", "reads", M.Place(side).write(given, ""), M.Choices(side), told) end,
			explain = function(given, told) return carried.ask(side, at, "explain", "reads", M.Place(side).write(given, ""), M.Explanation(side), told) end,
		} --: is(own, text_helping.TextHelping)
		TextHelping_at.set(own, at)
		return own
	end
	--: is_function(read, { Optional(json.Json) }, { text_helping.TextHelping })
	local function key() return nil end
	--: is_function(key, { text_helping.TextHelping }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.TextHelping, { carried.Side }, { carried.Carried(text_helping.TextHelping) })

return M
