-- From lua/search/property.lua. Made by lua/web/codecs_from_annotations/write_codecs.lua: don't change it here.
local codec = require("web.codec")
local property = require("search.property")
local json = require("web.json")
local json_validation = require("web.json_validation")
local weak_maps = require("web.weak_map")

-- Changes when the types change, so that cached responses of other types aren't decoded.
local TYPES_HASH = "12b560cf"
local M = {}
-- On the computer, the object of each registered object. In the page, the address of each object.
local UnreadText_by_registered_object = weak_maps.create() --: is(UnreadText_by_registered_object, weak_maps.WeakTable(codec.RegisteredObject, property.UnreadText))
local UnreadText_addresses = weak_maps.create() --: is(UnreadText_addresses, weak_maps.WeakTable(property.UnreadText, String))

function M.TextProperty(_)
	--: is(_, codec.Endpoint)
	--: returns(codec.JsonCodec(property.TextProperty))
	local function write(value, path)
		--: is(value, property.TextProperty)
		--: is(path, String)
		--: returns(json.Json)
		return codec.create_json_object_without_null_fields({ { json_field_name = "discriminator", json_field_value = "text" }, { json_field_name = "name", json_field_value = codec.text.write(value.name, path .. "/name") }, { json_field_name = "text", json_field_value = codec.content.write(value.text, path .. "/text") } })
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(property.TextProperty)
		local fields = json_validation.expect_fields(value)
		return { discriminator = "text", name = codec.text.read(fields.name), text = codec.content.read(fields.text) }
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.UnreadText(endpoint)
	--: is(endpoint, codec.Endpoint)
	--: returns(codec.JsonCodec(property.UnreadText))
	local function write(value, path)
		--: is(value, property.UnreadText)
		--: is(path, String)
		--: returns(json.Json)
		local address = UnreadText_addresses.get(value)
		if address then return codec.create_json_reference(address, {  }) end
		local remote_methods = {} --: is(remote_methods, Map(String, codec.RemoteMethod))
		local read_function = value.read
		remote_methods["read"] = { side_effects = "reads", call = function(_, result_path, callback)
			return codec.serve_call(read_function, codec.optional(codec.content), result_path, callback)
		end }
		local registered_object = endpoint.register_object(path, "search.property.UnreadText", codec.create_json_object_without_null_fields({ { json_field_name = "name", json_field_value = codec.text.write(value.name, path .. "/name") } }), remote_methods)
		UnreadText_by_registered_object.set(registered_object, value)
		return registered_object.object_json_value
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(property.UnreadText)
		local fields = json_validation.expect_fields(value)
		local address = json_validation.expect_text(fields.at)
		if json_validation.is_null_or_missing(fields.can) then
			local registered_object = endpoint.find_object(address)
			return registered_object and UnreadText_by_registered_object.get(registered_object) or json_validation.reject("UnreadText")
		end
		local remote_object = {
			name = codec.text.read(fields.name),
			read = function(callback) return codec.call_remote_method(endpoint, address, "read", "reads", nil, codec.optional(codec.content), callback) end,
		} --: is(remote_object, property.UnreadText)
		UnreadText_addresses.set(remote_object, address)
		return remote_object
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.NumberProperty(_)
	--: is(_, codec.Endpoint)
	--: returns(codec.JsonCodec(property.NumberProperty))
	local function write(value, path)
		--: is(value, property.NumberProperty)
		--: is(path, String)
		--: returns(json.Json)
		return codec.create_json_object_without_null_fields({ { json_field_name = "discriminator", json_field_value = "number" }, { json_field_name = "name", json_field_value = codec.text.write(value.name, path .. "/name") }, { json_field_name = "number", json_field_value = codec.number.write(value.number, path .. "/number") } })
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(property.NumberProperty)
		local fields = json_validation.expect_fields(value)
		return { discriminator = "number", name = codec.text.read(fields.name), number = codec.number.read(fields.number) }
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.TimeProperty(_)
	--: is(_, codec.Endpoint)
	--: returns(codec.JsonCodec(property.TimeProperty))
	local function write(value, path)
		--: is(value, property.TimeProperty)
		--: is(path, String)
		--: returns(json.Json)
		return codec.create_json_object_without_null_fields({ { json_field_name = "discriminator", json_field_value = "time" }, { json_field_name = "name", json_field_value = codec.text.write(value.name, path .. "/name") }, { json_field_name = "unix_seconds", json_field_value = codec.number.write(value.unix_seconds, path .. "/unix_seconds") } })
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(property.TimeProperty)
		local fields = json_validation.expect_fields(value)
		return { discriminator = "time", name = codec.text.read(fields.name), unix_seconds = codec.number.read(fields.unix_seconds) }
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.BooleanProperty(_)
	--: is(_, codec.Endpoint)
	--: returns(codec.JsonCodec(property.BooleanProperty))
	local function write(value, path)
		--: is(value, property.BooleanProperty)
		--: is(path, String)
		--: returns(json.Json)
		return codec.create_json_object_without_null_fields({ { json_field_name = "discriminator", json_field_value = "yes or no" }, { json_field_name = "name", json_field_value = codec.text.write(value.name, path .. "/name") }, { json_field_name = "is_true", json_field_value = codec.boolean.write(value.is_true, path .. "/is_true") } })
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(property.BooleanProperty)
		local fields = json_validation.expect_fields(value)
		return { discriminator = "yes or no", name = codec.text.read(fields.name), is_true = codec.boolean.read(fields.is_true) }
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.Property(endpoint)
	--: is(endpoint, codec.Endpoint)
	--: returns(codec.JsonCodec(property.Property))
	local function write(value, path)
		--: is(value, property.Property)
		--: is(path, String)
		--: returns(json.Json)
		if value.discriminator == "text" then return M.TextProperty(endpoint).write(value, path) end
		if value.discriminator == "number" then return M.NumberProperty(endpoint).write(value, path) end
		if value.discriminator == "time" then return M.TimeProperty(endpoint).write(value, path) end
		return M.BooleanProperty(endpoint).write(value, path)
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(property.Property)
		local discriminator = json_validation.expect_text(json_validation.expect_fields(value).discriminator)
		if discriminator == "text" then return M.TextProperty(endpoint).read(value) end
		if discriminator == "number" then return M.NumberProperty(endpoint).read(value) end
		if discriminator == "time" then return M.TimeProperty(endpoint).read(value) end
		if discriminator == "yes or no" then return M.BooleanProperty(endpoint).read(value) end
		return json_validation.reject("Property")
	end
	local function key_from_value(value)
		--: is(value, property.Property)
		--: returns(Optional(String))
		if value.discriminator == "text" then return M.TextProperty(endpoint).key_from_value(value) end
		if value.discriminator == "number" then return M.NumberProperty(endpoint).key_from_value(value) end
		if value.discriminator == "time" then return M.TimeProperty(endpoint).key_from_value(value) end
		return M.BooleanProperty(endpoint).key_from_value(value)
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.PropertyExists(_)
	--: is(_, codec.Endpoint)
	--: returns(codec.JsonCodec(property.PropertyExists))
	local function write(value, path)
		--: is(value, property.PropertyExists)
		--: is(path, String)
		--: returns(json.Json)
		return codec.create_json_object_without_null_fields({ { json_field_name = "discriminator", json_field_value = "has" }, { json_field_name = "name", json_field_value = codec.text.write(value.name, path .. "/name") } })
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(property.PropertyExists)
		local fields = json_validation.expect_fields(value)
		return { discriminator = "has", name = codec.text.read(fields.name) }
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.TextContains(_)
	--: is(_, codec.Endpoint)
	--: returns(codec.JsonCodec(property.TextContains))
	local function write(value, path)
		--: is(value, property.TextContains)
		--: is(path, String)
		--: returns(json.Json)
		return codec.create_json_object_without_null_fields({ { json_field_name = "discriminator", json_field_value = "text has" }, { json_field_name = "name", json_field_value = codec.optional(codec.text).write(value.name, path .. "/name") }, { json_field_name = "text", json_field_value = codec.content.write(value.text, path .. "/text") } })
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(property.TextContains)
		local fields = json_validation.expect_fields(value)
		return { discriminator = "text has", name = codec.optional(codec.text).read(fields.name), text = codec.content.read(fields.text) }
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.TextEquals(_)
	--: is(_, codec.Endpoint)
	--: returns(codec.JsonCodec(property.TextEquals))
	local function write(value, path)
		--: is(value, property.TextEquals)
		--: is(path, String)
		--: returns(json.Json)
		return codec.create_json_object_without_null_fields({ { json_field_name = "discriminator", json_field_value = "text is" }, { json_field_name = "name", json_field_value = codec.optional(codec.text).write(value.name, path .. "/name") }, { json_field_name = "text", json_field_value = codec.content.write(value.text, path .. "/text") } })
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(property.TextEquals)
		local fields = json_validation.expect_fields(value)
		return { discriminator = "text is", name = codec.optional(codec.text).read(fields.name), text = codec.content.read(fields.text) }
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.NumberInRange(_)
	--: is(_, codec.Endpoint)
	--: returns(codec.JsonCodec(property.NumberInRange))
	local function write(value, path)
		--: is(value, property.NumberInRange)
		--: is(path, String)
		--: returns(json.Json)
		return codec.create_json_object_without_null_fields({ { json_field_name = "discriminator", json_field_value = "number from to" }, { json_field_name = "name", json_field_value = codec.optional(codec.text).write(value.name, path .. "/name") }, { json_field_name = "min_number", json_field_value = codec.optional(codec.number).write(value.min_number, path .. "/min_number") }, { json_field_name = "max_number", json_field_value = codec.optional(codec.number).write(value.max_number, path .. "/max_number") } })
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(property.NumberInRange)
		local fields = json_validation.expect_fields(value)
		return { discriminator = "number from to", name = codec.optional(codec.text).read(fields.name), min_number = codec.optional(codec.number).read(fields.min_number), max_number = codec.optional(codec.number).read(fields.max_number) }
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.TimeInRange(_)
	--: is(_, codec.Endpoint)
	--: returns(codec.JsonCodec(property.TimeInRange))
	local function write(value, path)
		--: is(value, property.TimeInRange)
		--: is(path, String)
		--: returns(json.Json)
		return codec.create_json_object_without_null_fields({ { json_field_name = "discriminator", json_field_value = "time from before" }, { json_field_name = "name", json_field_value = codec.optional(codec.text).write(value.name, path .. "/name") }, { json_field_name = "from_unix_seconds", json_field_value = codec.optional(codec.number).write(value.from_unix_seconds, path .. "/from_unix_seconds") }, { json_field_name = "before_unix_seconds", json_field_value = codec.optional(codec.number).write(value.before_unix_seconds, path .. "/before_unix_seconds") } })
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(property.TimeInRange)
		local fields = json_validation.expect_fields(value)
		return { discriminator = "time from before", name = codec.optional(codec.text).read(fields.name), from_unix_seconds = codec.optional(codec.number).read(fields.from_unix_seconds), before_unix_seconds = codec.optional(codec.number).read(fields.before_unix_seconds) }
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.BooleanEquals(_)
	--: is(_, codec.Endpoint)
	--: returns(codec.JsonCodec(property.BooleanEquals))
	local function write(value, path)
		--: is(value, property.BooleanEquals)
		--: is(path, String)
		--: returns(json.Json)
		return codec.create_json_object_without_null_fields({ { json_field_name = "discriminator", json_field_value = "is so" }, { json_field_name = "name", json_field_value = codec.optional(codec.text).write(value.name, path .. "/name") }, { json_field_name = "is_true", json_field_value = codec.boolean.write(value.is_true, path .. "/is_true") } })
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(property.BooleanEquals)
		local fields = json_validation.expect_fields(value)
		return { discriminator = "is so", name = codec.optional(codec.text).read(fields.name), is_true = codec.boolean.read(fields.is_true) }
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.Not(endpoint)
	--: is(endpoint, codec.Endpoint)
	--: returns(codec.JsonCodec(property.Not))
	local function write(value, path)
		--: is(value, property.Not)
		--: is(path, String)
		--: returns(json.Json)
		return codec.create_json_object_without_null_fields({ { json_field_name = "discriminator", json_field_value = "not" }, { json_field_name = "condition", json_field_value = M.Condition(endpoint).write(value.condition, path .. "/condition") } })
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(property.Not)
		local fields = json_validation.expect_fields(value)
		return { discriminator = "not", condition = M.Condition(endpoint).read(fields.condition) }
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.AnyOf(endpoint)
	--: is(endpoint, codec.Endpoint)
	--: returns(codec.JsonCodec(property.AnyOf))
	local function write(value, path)
		--: is(value, property.AnyOf)
		--: is(path, String)
		--: returns(json.Json)
		return codec.create_json_object_without_null_fields({ { json_field_name = "discriminator", json_field_value = "any of" }, { json_field_name = "conditions", json_field_value = codec.list(M.Condition(endpoint), endpoint).write(value.conditions, path .. "/conditions") } })
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(property.AnyOf)
		local fields = json_validation.expect_fields(value)
		return { discriminator = "any of", conditions = codec.list(M.Condition(endpoint), endpoint).read(fields.conditions) }
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.Condition(endpoint)
	--: is(endpoint, codec.Endpoint)
	--: returns(codec.JsonCodec(property.Condition))
	local function write(value, path)
		--: is(value, property.Condition)
		--: is(path, String)
		--: returns(json.Json)
		if value.discriminator == "has" then return M.PropertyExists(endpoint).write(value, path) end
		if value.discriminator == "text has" then return M.TextContains(endpoint).write(value, path) end
		if value.discriminator == "text is" then return M.TextEquals(endpoint).write(value, path) end
		if value.discriminator == "number from to" then return M.NumberInRange(endpoint).write(value, path) end
		if value.discriminator == "time from before" then return M.TimeInRange(endpoint).write(value, path) end
		if value.discriminator == "is so" then return M.BooleanEquals(endpoint).write(value, path) end
		if value.discriminator == "not" then return M.Not(endpoint).write(value, path) end
		return M.AnyOf(endpoint).write(value, path)
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(property.Condition)
		local discriminator = json_validation.expect_text(json_validation.expect_fields(value).discriminator)
		if discriminator == "has" then return M.PropertyExists(endpoint).read(value) end
		if discriminator == "text has" then return M.TextContains(endpoint).read(value) end
		if discriminator == "text is" then return M.TextEquals(endpoint).read(value) end
		if discriminator == "number from to" then return M.NumberInRange(endpoint).read(value) end
		if discriminator == "time from before" then return M.TimeInRange(endpoint).read(value) end
		if discriminator == "is so" then return M.BooleanEquals(endpoint).read(value) end
		if discriminator == "not" then return M.Not(endpoint).read(value) end
		if discriminator == "any of" then return M.AnyOf(endpoint).read(value) end
		return json_validation.reject("Condition")
	end
	local function key_from_value(value)
		--: is(value, property.Condition)
		--: returns(Optional(String))
		if value.discriminator == "has" then return M.PropertyExists(endpoint).key_from_value(value) end
		if value.discriminator == "text has" then return M.TextContains(endpoint).key_from_value(value) end
		if value.discriminator == "text is" then return M.TextEquals(endpoint).key_from_value(value) end
		if value.discriminator == "number from to" then return M.NumberInRange(endpoint).key_from_value(value) end
		if value.discriminator == "time from before" then return M.TimeInRange(endpoint).key_from_value(value) end
		if value.discriminator == "is so" then return M.BooleanEquals(endpoint).key_from_value(value) end
		if value.discriminator == "not" then return M.Not(endpoint).key_from_value(value) end
		return M.AnyOf(endpoint).key_from_value(value)
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

return M
