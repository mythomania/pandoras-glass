-- From lua/pdog/text_helping.lua. Made by lua/web/carried_from_annotations/write_codecs.lua: don't change it here.
local carried = require("web.codec")
local text_helping = require("pdog.text_helping")
local json = require("web.json")
local values = require("web.argument_validation")
local weak = require("web.weak_map")

-- Another one if the types are others, so that nothing old is read as something new.
local VERSION = "a8e21c04"
local M = {}
-- What each thing is that was given out, by its Entry; and in the page, where each came from.
local TextHelping_of = weak.create() --: is(TextHelping_of, weak.WeakTable(carried.RegisteredObject, text_helping.TextHelping))
local TextHelping_at = weak.create() --: is(TextHelping_at, weak.WeakTable(text_helping.TextHelping, String))

function M.Kind(_)
	--: is(_, carried.Endpoint)
	--: returns(carried.JsonCodec(text_helping.Kind))
	local function write(value)
		--: is(value, text_helping.Kind)
		--: returns(String)
		return json.serialize_surrogateescape_text(value)
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(text_helping.Kind)
		local text = values.expect_text(value)
		if text == "mistake" then return "mistake" end
		if text == "doubt" then return "doubt" end
		if text == "hint" then return "hint" end
		return values.reject("Kind")
	end
	local function key(_)
		--: is(_, text_helping.Kind)
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

function M.NewText(_)
	--: is(_, carried.Endpoint)
	--: returns(carried.JsonCodec(text_helping.NewText))
	local function write(value, way)
		--: is(value, text_helping.NewText)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join_fields({ carried.serialize_field("name", carried.text.write(value.name, way .. "/name")), carried.serialize_field("text", carried.content.write(value.text, way .. "/text")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(text_helping.NewText)
		local f = values.expect_fields(value)
		return { name = carried.text.read(f.name), text = carried.content.read(f.text) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

function M.Place(_)
	--: is(_, carried.Endpoint)
	--: returns(carried.JsonCodec(text_helping.Place))
	local function write(value, way)
		--: is(value, text_helping.Place)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join_fields({ carried.serialize_field("name", carried.text.write(value.name, way .. "/name")), carried.serialize_field("text", carried.content.write(value.text, way .. "/text")), carried.serialize_field("at_byte", carried.number.write(value.at_byte, way .. "/at_byte")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(text_helping.Place)
		local f = values.expect_fields(value)
		return { name = carried.text.read(f.name), text = carried.content.read(f.text), at_byte = carried.number.read(f.at_byte) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

function M.Change(_)
	--: is(_, carried.Endpoint)
	--: returns(carried.JsonCodec(text_helping.Change))
	local function write(value, way)
		--: is(value, text_helping.Change)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join_fields({ carried.serialize_field("from_byte", carried.number.write(value.from_byte, way .. "/from_byte")), carried.serialize_field("to_byte", carried.number.write(value.to_byte, way .. "/to_byte")), carried.serialize_field("text", carried.content.write(value.text, way .. "/text")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(text_helping.Change)
		local f = values.expect_fields(value)
		return { from_byte = carried.number.read(f.from_byte), to_byte = carried.number.read(f.to_byte), text = carried.content.read(f.text) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

function M.Run(_)
	--: is(_, carried.Endpoint)
	--: returns(carried.JsonCodec(text_helping.Run))
	local function write(value, way)
		--: is(value, text_helping.Run)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join_fields({ carried.serialize_field("text", carried.content.write(value.text, way .. "/text")), carried.serialize_field("how", carried.text.write(value.how, way .. "/how")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(text_helping.Run)
		local f = values.expect_fields(value)
		return { text = carried.content.read(f.text), how = carried.text.read(f.how) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

function M.Part(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(text_helping.Part))
	local function write(value, way)
		--: is(value, text_helping.Part)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join_fields({ carried.serialize_field("kind", carried.text.write(value.kind, way .. "/kind")), carried.serialize_field("depth", carried.number.write(value.depth, way .. "/depth")), carried.serialize_field("sign", carried.content.write(value.sign, way .. "/sign")), carried.serialize_field("runs", carried.list(M.Run(side), side).write(value.runs, way .. "/runs")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(text_helping.Part)
		local f = values.expect_fields(value)
		return { kind = carried.text.read(f.kind), depth = carried.number.read(f.depth), sign = carried.content.read(f.sign), runs = carried.list(M.Run(side), side).read(f.runs) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

function M.Choice(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(text_helping.Choice))
	local function write(value, way)
		--: is(value, text_helping.Choice)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join_fields({ carried.serialize_field("label", carried.content.write(value.label, way .. "/label")), carried.serialize_field("about", carried.list(M.Part(side), side).write(value.about, way .. "/about")), carried.serialize_field("changes", carried.list(M.Change(side), side).write(value.changes, way .. "/changes")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(text_helping.Choice)
		local f = values.expect_fields(value)
		return { label = carried.content.read(f.label), about = carried.list(M.Part(side), side).read(f.about), changes = carried.list(M.Change(side), side).read(f.changes) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

function M.Problem(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(text_helping.Problem))
	local function write(value, way)
		--: is(value, text_helping.Problem)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join_fields({ carried.serialize_field("from_byte", carried.number.write(value.from_byte, way .. "/from_byte")), carried.serialize_field("to_byte", carried.number.write(value.to_byte, way .. "/to_byte")), carried.serialize_field("kind", M.Kind(side).write(value.kind, way .. "/kind")), carried.serialize_field("message", carried.content.write(value.message, way .. "/message")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(text_helping.Problem)
		local f = values.expect_fields(value)
		return { from_byte = carried.number.read(f.from_byte), to_byte = carried.number.read(f.to_byte), kind = M.Kind(side).read(f.kind), message = carried.content.read(f.message) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

function M.Problems(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(text_helping.Problems))
	local function write(value, way)
		--: is(value, text_helping.Problems)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join_fields({ carried.serialize_field("problems", carried.list(M.Problem(side), side).write(value.problems, way .. "/problems")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(text_helping.Problems)
		local f = values.expect_fields(value)
		return { problems = carried.list(M.Problem(side), side).read(f.problems) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

function M.Choices(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(text_helping.Choices))
	local function write(value, way)
		--: is(value, text_helping.Choices)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join_fields({ carried.serialize_field("choices", carried.list(M.Choice(side), side).write(value.choices, way .. "/choices")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(text_helping.Choices)
		local f = values.expect_fields(value)
		return { choices = carried.list(M.Choice(side), side).read(f.choices) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

function M.Explanation(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(text_helping.Explanation))
	local function write(value, way)
		--: is(value, text_helping.Explanation)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join_fields({ carried.serialize_field("about", carried.list(M.Part(side), side).write(value.about, way .. "/about")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(text_helping.Explanation)
		local f = values.expect_fields(value)
		return { about = carried.list(M.Part(side), side).read(f.about) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

function M.TextHelping(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(text_helping.TextHelping))
	local function write(value, way)
		--: is(value, text_helping.TextHelping)
		--: is(way, String)
		--: returns(String)
		local at = TextHelping_at.get(value)
		if at then return carried.serialize_reference(at, {  }) end
		local calls = {} --: is(calls, Map(String, carried.RemoteMethod))
		local own_list_problems = value.list_problems
		calls["list_problems"] = { side_effects = "reads", call = function(given, own_way, hear)
			local own_given = M.NewText(side).read(given)
			return carried.serve_call(function(told) return own_list_problems(own_given, told) end, M.Problems(side), own_way, hear)
		end }
		local own_list_fixes = value.list_fixes
		calls["list_fixes"] = { side_effects = "reads", call = function(given, own_way, hear)
			local own_given = M.Place(side).read(given)
			return carried.serve_call(function(told) return own_list_fixes(own_given, told) end, M.Choices(side), own_way, hear)
		end }
		local own_complete = value.complete
		calls["complete"] = { side_effects = "reads", call = function(given, own_way, hear)
			local own_given = M.Place(side).read(given)
			return carried.serve_call(function(told) return own_complete(own_given, told) end, M.Choices(side), own_way, hear)
		end }
		local own_explain = value.explain
		calls["explain"] = { side_effects = "reads", call = function(given, own_way, hear)
			local own_given = M.Place(side).read(given)
			return carried.serve_call(function(told) return own_explain(own_given, told) end, M.Explanation(side), own_way, hear)
		end }
		local entry = side.register_object(way, "pdog.text_helping.TextHelping", carried.join_fields({  }), calls)
		TextHelping_of.set(entry, value)
		return entry.object_json
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(text_helping.TextHelping)
		local f = values.expect_fields(value)
		local at = values.expect_text(f.at)
		if values.is_null_or_missing(f.can) then
			local entry = side.find_object(at)
			return entry and TextHelping_of.get(entry) or values.reject("TextHelping")
		end
		local own = {
			list_problems = function(given, told) return carried.call_remote_method(side, at, "list_problems", "reads", M.NewText(side).write(given, ""), M.Problems(side), told) end,
			list_fixes = function(given, told) return carried.call_remote_method(side, at, "list_fixes", "reads", M.Place(side).write(given, ""), M.Choices(side), told) end,
			complete = function(given, told) return carried.call_remote_method(side, at, "complete", "reads", M.Place(side).write(given, ""), M.Choices(side), told) end,
			explain = function(given, told) return carried.call_remote_method(side, at, "explain", "reads", M.Place(side).write(given, ""), M.Explanation(side), told) end,
		} --: is(own, text_helping.TextHelping)
		TextHelping_at.set(own, at)
		return own
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

return M
