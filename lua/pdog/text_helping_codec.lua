-- From lua/pdog/text_helping.lua. Made by lua/web/codecs_from_annotations/write_codecs.lua: don't change it here.
local codec = require("web.codec")
local text_helping = require("pdog.text_helping")
local json = require("web.json")
local json_validation = require("web.json_validation")
local weak_maps = require("web.weak_map")

-- Changes when the types change, so that cached responses of other types aren't decoded.
local TYPES_HASH = "ac22cb56"
local M = {}
-- On the computer, the object of each registered object. In the page, the address of each object.
local TextHelping_by_registered_object = weak_maps.create() --: is(TextHelping_by_registered_object, weak_maps.WeakTable(codec.RegisteredObject, text_helping.TextHelping))
local TextHelping_addresses = weak_maps.create() --: is(TextHelping_addresses, weak_maps.WeakTable(text_helping.TextHelping, String))

function M.Kind(_)
	--: is(_, codec.Endpoint)
	--: returns(codec.JsonCodec(text_helping.Kind))
	local function write(value)
		--: is(value, text_helping.Kind)
		--: returns(json.Json)
		return value
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(text_helping.Kind)
		local text = json_validation.expect_text(value)
		if text == "mistake" then return "mistake" end
		if text == "doubt" then return "doubt" end
		if text == "hint" then return "hint" end
		return json_validation.reject("Kind")
	end
	local function key_from_value(_)
		--: is(_, text_helping.Kind)
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.NewText(_)
	--: is(_, codec.Endpoint)
	--: returns(codec.JsonCodec(text_helping.NewText))
	local function write(value, path)
		--: is(value, text_helping.NewText)
		--: is(path, String)
		--: returns(json.Json)
		return codec.create_json_object_without_null_fields({ { json_field_name = "name", json_field_value = codec.text.write(value.name, path .. "/name") }, { json_field_name = "text", json_field_value = codec.content.write(value.text, path .. "/text") } })
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(text_helping.NewText)
		local fields = json_validation.expect_fields(value)
		return { name = codec.text.read(fields.name), text = codec.content.read(fields.text) }
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.Place(_)
	--: is(_, codec.Endpoint)
	--: returns(codec.JsonCodec(text_helping.Place))
	local function write(value, path)
		--: is(value, text_helping.Place)
		--: is(path, String)
		--: returns(json.Json)
		return codec.create_json_object_without_null_fields({ { json_field_name = "name", json_field_value = codec.text.write(value.name, path .. "/name") }, { json_field_name = "text", json_field_value = codec.content.write(value.text, path .. "/text") }, { json_field_name = "at_byte", json_field_value = codec.number.write(value.at_byte, path .. "/at_byte") } })
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(text_helping.Place)
		local fields = json_validation.expect_fields(value)
		return { name = codec.text.read(fields.name), text = codec.content.read(fields.text), at_byte = codec.number.read(fields.at_byte) }
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.Change(_)
	--: is(_, codec.Endpoint)
	--: returns(codec.JsonCodec(text_helping.Change))
	local function write(value, path)
		--: is(value, text_helping.Change)
		--: is(path, String)
		--: returns(json.Json)
		return codec.create_json_object_without_null_fields({ { json_field_name = "from_byte", json_field_value = codec.number.write(value.from_byte, path .. "/from_byte") }, { json_field_name = "to_byte", json_field_value = codec.number.write(value.to_byte, path .. "/to_byte") }, { json_field_name = "text", json_field_value = codec.content.write(value.text, path .. "/text") } })
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(text_helping.Change)
		local fields = json_validation.expect_fields(value)
		return { from_byte = codec.number.read(fields.from_byte), to_byte = codec.number.read(fields.to_byte), text = codec.content.read(fields.text) }
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.Run(_)
	--: is(_, codec.Endpoint)
	--: returns(codec.JsonCodec(text_helping.Run))
	local function write(value, path)
		--: is(value, text_helping.Run)
		--: is(path, String)
		--: returns(json.Json)
		return codec.create_json_object_without_null_fields({ { json_field_name = "text", json_field_value = codec.content.write(value.text, path .. "/text") }, { json_field_name = "how", json_field_value = codec.text.write(value.how, path .. "/how") } })
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(text_helping.Run)
		local fields = json_validation.expect_fields(value)
		return { text = codec.content.read(fields.text), how = codec.text.read(fields.how) }
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.Part(endpoint)
	--: is(endpoint, codec.Endpoint)
	--: returns(codec.JsonCodec(text_helping.Part))
	local function write(value, path)
		--: is(value, text_helping.Part)
		--: is(path, String)
		--: returns(json.Json)
		return codec.create_json_object_without_null_fields({ { json_field_name = "kind", json_field_value = codec.text.write(value.kind, path .. "/kind") }, { json_field_name = "depth", json_field_value = codec.number.write(value.depth, path .. "/depth") }, { json_field_name = "sign", json_field_value = codec.content.write(value.sign, path .. "/sign") }, { json_field_name = "runs", json_field_value = codec.list(M.Run(endpoint), endpoint).write(value.runs, path .. "/runs") } })
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(text_helping.Part)
		local fields = json_validation.expect_fields(value)
		return { kind = codec.text.read(fields.kind), depth = codec.number.read(fields.depth), sign = codec.content.read(fields.sign), runs = codec.list(M.Run(endpoint), endpoint).read(fields.runs) }
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.Choice(endpoint)
	--: is(endpoint, codec.Endpoint)
	--: returns(codec.JsonCodec(text_helping.Choice))
	local function write(value, path)
		--: is(value, text_helping.Choice)
		--: is(path, String)
		--: returns(json.Json)
		return codec.create_json_object_without_null_fields({ { json_field_name = "label", json_field_value = codec.content.write(value.label, path .. "/label") }, { json_field_name = "about", json_field_value = codec.list(M.Part(endpoint), endpoint).write(value.about, path .. "/about") }, { json_field_name = "changes", json_field_value = codec.list(M.Change(endpoint), endpoint).write(value.changes, path .. "/changes") } })
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(text_helping.Choice)
		local fields = json_validation.expect_fields(value)
		return { label = codec.content.read(fields.label), about = codec.list(M.Part(endpoint), endpoint).read(fields.about), changes = codec.list(M.Change(endpoint), endpoint).read(fields.changes) }
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.Problem(endpoint)
	--: is(endpoint, codec.Endpoint)
	--: returns(codec.JsonCodec(text_helping.Problem))
	local function write(value, path)
		--: is(value, text_helping.Problem)
		--: is(path, String)
		--: returns(json.Json)
		return codec.create_json_object_without_null_fields({ { json_field_name = "from_byte", json_field_value = codec.number.write(value.from_byte, path .. "/from_byte") }, { json_field_name = "to_byte", json_field_value = codec.number.write(value.to_byte, path .. "/to_byte") }, { json_field_name = "kind", json_field_value = M.Kind(endpoint).write(value.kind, path .. "/kind") }, { json_field_name = "message", json_field_value = codec.content.write(value.message, path .. "/message") } })
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(text_helping.Problem)
		local fields = json_validation.expect_fields(value)
		return { from_byte = codec.number.read(fields.from_byte), to_byte = codec.number.read(fields.to_byte), kind = M.Kind(endpoint).read(fields.kind), message = codec.content.read(fields.message) }
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.Problems(endpoint)
	--: is(endpoint, codec.Endpoint)
	--: returns(codec.JsonCodec(text_helping.Problems))
	local function write(value, path)
		--: is(value, text_helping.Problems)
		--: is(path, String)
		--: returns(json.Json)
		return codec.create_json_object_without_null_fields({ { json_field_name = "problems", json_field_value = codec.list(M.Problem(endpoint), endpoint).write(value.problems, path .. "/problems") } })
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(text_helping.Problems)
		local fields = json_validation.expect_fields(value)
		return { problems = codec.list(M.Problem(endpoint), endpoint).read(fields.problems) }
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.Choices(endpoint)
	--: is(endpoint, codec.Endpoint)
	--: returns(codec.JsonCodec(text_helping.Choices))
	local function write(value, path)
		--: is(value, text_helping.Choices)
		--: is(path, String)
		--: returns(json.Json)
		return codec.create_json_object_without_null_fields({ { json_field_name = "choices", json_field_value = codec.list(M.Choice(endpoint), endpoint).write(value.choices, path .. "/choices") } })
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(text_helping.Choices)
		local fields = json_validation.expect_fields(value)
		return { choices = codec.list(M.Choice(endpoint), endpoint).read(fields.choices) }
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.Explanation(endpoint)
	--: is(endpoint, codec.Endpoint)
	--: returns(codec.JsonCodec(text_helping.Explanation))
	local function write(value, path)
		--: is(value, text_helping.Explanation)
		--: is(path, String)
		--: returns(json.Json)
		return codec.create_json_object_without_null_fields({ { json_field_name = "about", json_field_value = codec.list(M.Part(endpoint), endpoint).write(value.about, path .. "/about") } })
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(text_helping.Explanation)
		local fields = json_validation.expect_fields(value)
		return { about = codec.list(M.Part(endpoint), endpoint).read(fields.about) }
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.TextHelping(endpoint)
	--: is(endpoint, codec.Endpoint)
	--: returns(codec.JsonCodec(text_helping.TextHelping))
	local function write(value, path)
		--: is(value, text_helping.TextHelping)
		--: is(path, String)
		--: returns(json.Json)
		local address = TextHelping_addresses.get(value)
		if address then return codec.create_json_reference(address, {  }) end
		local remote_methods = {} --: is(remote_methods, Map(String, codec.RemoteMethod))
		local list_problems_function = value.list_problems
		remote_methods["list_problems"] = { side_effects = "reads", call = function(json_value, result_path, callback)
			local argument = M.NewText(endpoint).read(json_value)
			return codec.serve_call(function(on_result) return list_problems_function(argument, on_result) end, M.Problems(endpoint), result_path, callback)
		end }
		local list_fixes_function = value.list_fixes
		remote_methods["list_fixes"] = { side_effects = "reads", call = function(json_value, result_path, callback)
			local argument = M.Place(endpoint).read(json_value)
			return codec.serve_call(function(on_result) return list_fixes_function(argument, on_result) end, M.Choices(endpoint), result_path, callback)
		end }
		local complete_function = value.complete
		remote_methods["complete"] = { side_effects = "reads", call = function(json_value, result_path, callback)
			local argument = M.Place(endpoint).read(json_value)
			return codec.serve_call(function(on_result) return complete_function(argument, on_result) end, M.Choices(endpoint), result_path, callback)
		end }
		local explain_function = value.explain
		remote_methods["explain"] = { side_effects = "reads", call = function(json_value, result_path, callback)
			local argument = M.Place(endpoint).read(json_value)
			return codec.serve_call(function(on_result) return explain_function(argument, on_result) end, M.Explanation(endpoint), result_path, callback)
		end }
		local registered_object = endpoint.register_object(path, "pdog.text_helping.TextHelping", codec.create_json_object_without_null_fields({  }), remote_methods)
		TextHelping_by_registered_object.set(registered_object, value)
		return registered_object.object_json_value
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(text_helping.TextHelping)
		local fields = json_validation.expect_fields(value)
		local address = json_validation.expect_text(fields.at)
		if json_validation.is_null_or_missing(fields.can) then
			local registered_object = endpoint.find_object(address)
			return registered_object and TextHelping_by_registered_object.get(registered_object) or json_validation.reject("TextHelping")
		end
		local remote_object = {
			list_problems = function(argument, callback) return codec.call_remote_method(endpoint, address, "list_problems", "reads", M.NewText(endpoint).write(argument, ""), M.Problems(endpoint), callback) end,
			list_fixes = function(argument, callback) return codec.call_remote_method(endpoint, address, "list_fixes", "reads", M.Place(endpoint).write(argument, ""), M.Choices(endpoint), callback) end,
			complete = function(argument, callback) return codec.call_remote_method(endpoint, address, "complete", "reads", M.Place(endpoint).write(argument, ""), M.Choices(endpoint), callback) end,
			explain = function(argument, callback) return codec.call_remote_method(endpoint, address, "explain", "reads", M.Place(endpoint).write(argument, ""), M.Explanation(endpoint), callback) end,
		} --: is(remote_object, text_helping.TextHelping)
		TextHelping_addresses.set(remote_object, address)
		return remote_object
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

return M
