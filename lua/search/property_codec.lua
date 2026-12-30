-- From lua/search/property.lua. Made by lua/web/carried_from_annotations/write_codecs.lua: don't change it here.
local carried = require("web.codec")
local property = require("search.property")
local json = require("web.json")
local values = require("web.argument_validation")
local weak = require("web.weak_map")

-- Another one if the types are others, so that nothing old is read as something new.
local VERSION = "76bfd570"
local M = {}
-- What each thing is that was given out, by its Entry; and in the page, where each came from.
local UnreadText_of = weak.create() --: is(UnreadText_of, weak.WeakTable(carried.RegisteredObject, property.UnreadText))
local UnreadText_at = weak.create() --: is(UnreadText_at, weak.WeakTable(property.UnreadText, String))

function M.Text(_)
	--: is(_, carried.Endpoint)
	--: returns(carried.JsonCodec(property.TextProperty))
	local function write(value, way)
		--: is(value, property.TextProperty)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join_fields({ carried.serialize_field("discriminator", "\"text\""), carried.serialize_field("name", carried.text.write(value.name, way .. "/name")), carried.serialize_field("text", carried.content.write(value.text, way .. "/text")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(property.TextProperty)
		local f = values.expect_fields(value)
		return { discriminator = "text", name = carried.text.read(f.name), text = carried.content.read(f.text) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

function M.UnreadText(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(property.UnreadText))
	local function write(value, way)
		--: is(value, property.UnreadText)
		--: is(way, String)
		--: returns(String)
		local at = UnreadText_at.get(value)
		if at then return carried.serialize_reference(at, {  }) end
		local calls = {} --: is(calls, Map(String, carried.RemoteMethod))
		local own_read = value.read
		calls["read"] = { side_effects = "reads", call = function(_, own_way, hear)
			return carried.serve_call(own_read, carried.optional(carried.content), own_way, hear)
		end }
		local entry = side.register_object(way, "search.property.UnreadText", carried.join_fields({ carried.serialize_field("name", carried.text.write(value.name, way .. "/name")) }), calls)
		UnreadText_of.set(entry, value)
		return entry.object_json
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(property.UnreadText)
		local f = values.expect_fields(value)
		local at = values.expect_text(f.at)
		if values.is_null_or_missing(f.can) then
			local entry = side.find_object(at)
			return entry and UnreadText_of.get(entry) or values.reject("UnreadText")
		end
		local own = {
			name = carried.text.read(f.name),
			read = function(told) return carried.call_remote_method(side, at, "read", "reads", nil, carried.optional(carried.content), told) end,
		} --: is(own, property.UnreadText)
		UnreadText_at.set(own, at)
		return own
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

function M.NumberProperty(_)
	--: is(_, carried.Endpoint)
	--: returns(carried.JsonCodec(property.NumberProperty))
	local function write(value, way)
		--: is(value, property.NumberProperty)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join_fields({ carried.serialize_field("discriminator", "\"number\""), carried.serialize_field("name", carried.text.write(value.name, way .. "/name")), carried.serialize_field("number", carried.number.write(value.number, way .. "/number")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(property.NumberProperty)
		local f = values.expect_fields(value)
		return { discriminator = "number", name = carried.text.read(f.name), number = carried.number.read(f.number) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

function M.Time(_)
	--: is(_, carried.Endpoint)
	--: returns(carried.JsonCodec(property.TimeProperty))
	local function write(value, way)
		--: is(value, property.TimeProperty)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join_fields({ carried.serialize_field("discriminator", "\"time\""), carried.serialize_field("name", carried.text.write(value.name, way .. "/name")), carried.serialize_field("unix_seconds", carried.number.write(value.unix_seconds, way .. "/unix_seconds")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(property.TimeProperty)
		local f = values.expect_fields(value)
		return { discriminator = "time", name = carried.text.read(f.name), unix_seconds = carried.number.read(f.unix_seconds) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

function M.YesOrNo(_)
	--: is(_, carried.Endpoint)
	--: returns(carried.JsonCodec(property.BooleanProperty))
	local function write(value, way)
		--: is(value, property.BooleanProperty)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join_fields({ carried.serialize_field("discriminator", "\"yes or no\""), carried.serialize_field("name", carried.text.write(value.name, way .. "/name")), carried.serialize_field("is_true", carried.boolean.write(value.is_true, way .. "/is_true")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(property.BooleanProperty)
		local f = values.expect_fields(value)
		return { discriminator = "yes or no", name = carried.text.read(f.name), is_true = carried.boolean.read(f.is_true) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

function M.Property(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(property.Property))
	local function write(value, way)
		--: is(value, property.Property)
		--: is(way, String)
		--: returns(String)
		if value.discriminator == "text" then return M.Text(side).write(value, way) end
		if value.discriminator == "number" then return M.NumberProperty(side).write(value, way) end
		if value.discriminator == "time" then return M.Time(side).write(value, way) end
		return M.YesOrNo(side).write(value, way)
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(property.Property)
		local which = values.expect_text(values.expect_fields(value).discriminator)
		if which == "text" then return M.Text(side).read(value) end
		if which == "number" then return M.NumberProperty(side).read(value) end
		if which == "time" then return M.Time(side).read(value) end
		if which == "yes or no" then return M.YesOrNo(side).read(value) end
		return values.reject("Property")
	end
	local function key(value)
		--: is(value, property.Property)
		--: returns(Optional(String))
		if value.discriminator == "text" then return M.Text(side).key_from_value(value) end
		if value.discriminator == "number" then return M.NumberProperty(side).key_from_value(value) end
		if value.discriminator == "time" then return M.Time(side).key_from_value(value) end
		return M.YesOrNo(side).key_from_value(value)
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

function M.Has(_)
	--: is(_, carried.Endpoint)
	--: returns(carried.JsonCodec(property.PropertyExists))
	local function write(value, way)
		--: is(value, property.PropertyExists)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join_fields({ carried.serialize_field("discriminator", "\"has\""), carried.serialize_field("name", carried.text.write(value.name, way .. "/name")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(property.PropertyExists)
		local f = values.expect_fields(value)
		return { discriminator = "has", name = carried.text.read(f.name) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

function M.TextContains(_)
	--: is(_, carried.Endpoint)
	--: returns(carried.JsonCodec(property.TextContains))
	local function write(value, way)
		--: is(value, property.TextContains)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join_fields({ carried.serialize_field("discriminator", "\"text has\""), carried.serialize_field("name", carried.optional(carried.text).write(value.name, way .. "/name")), carried.serialize_field("text", carried.content.write(value.text, way .. "/text")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(property.TextContains)
		local f = values.expect_fields(value)
		return { discriminator = "text has", name = carried.optional(carried.text).read(f.name), text = carried.content.read(f.text) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

function M.TextEquals(_)
	--: is(_, carried.Endpoint)
	--: returns(carried.JsonCodec(property.TextEquals))
	local function write(value, way)
		--: is(value, property.TextEquals)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join_fields({ carried.serialize_field("discriminator", "\"text is\""), carried.serialize_field("name", carried.optional(carried.text).write(value.name, way .. "/name")), carried.serialize_field("text", carried.content.write(value.text, way .. "/text")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(property.TextEquals)
		local f = values.expect_fields(value)
		return { discriminator = "text is", name = carried.optional(carried.text).read(f.name), text = carried.content.read(f.text) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

function M.NumberFromTo(_)
	--: is(_, carried.Endpoint)
	--: returns(carried.JsonCodec(property.NumberInRange))
	local function write(value, way)
		--: is(value, property.NumberInRange)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join_fields({ carried.serialize_field("discriminator", "\"number from to\""), carried.serialize_field("name", carried.optional(carried.text).write(value.name, way .. "/name")), carried.serialize_field("min_number", carried.optional(carried.number).write(value.min_number, way .. "/min_number")), carried.serialize_field("max_number", carried.optional(carried.number).write(value.max_number, way .. "/max_number")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(property.NumberInRange)
		local f = values.expect_fields(value)
		return { discriminator = "number from to", name = carried.optional(carried.text).read(f.name), min_number = carried.optional(carried.number).read(f.min_number), max_number = carried.optional(carried.number).read(f.max_number) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

function M.TimeFromBefore(_)
	--: is(_, carried.Endpoint)
	--: returns(carried.JsonCodec(property.TimeInRange))
	local function write(value, way)
		--: is(value, property.TimeInRange)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join_fields({ carried.serialize_field("discriminator", "\"time from before\""), carried.serialize_field("name", carried.optional(carried.text).write(value.name, way .. "/name")), carried.serialize_field("from_unix_seconds", carried.optional(carried.number).write(value.from_unix_seconds, way .. "/from_unix_seconds")), carried.serialize_field("before_unix_seconds", carried.optional(carried.number).write(value.before_unix_seconds, way .. "/before_unix_seconds")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(property.TimeInRange)
		local f = values.expect_fields(value)
		return { discriminator = "time from before", name = carried.optional(carried.text).read(f.name), from_unix_seconds = carried.optional(carried.number).read(f.from_unix_seconds), before_unix_seconds = carried.optional(carried.number).read(f.before_unix_seconds) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

function M.IsSo(_)
	--: is(_, carried.Endpoint)
	--: returns(carried.JsonCodec(property.BooleanEquals))
	local function write(value, way)
		--: is(value, property.BooleanEquals)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join_fields({ carried.serialize_field("discriminator", "\"is so\""), carried.serialize_field("name", carried.optional(carried.text).write(value.name, way .. "/name")), carried.serialize_field("is_true", carried.boolean.write(value.is_true, way .. "/is_true")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(property.BooleanEquals)
		local f = values.expect_fields(value)
		return { discriminator = "is so", name = carried.optional(carried.text).read(f.name), is_true = carried.boolean.read(f.is_true) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

function M.Not(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(property.Not))
	local function write(value, way)
		--: is(value, property.Not)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join_fields({ carried.serialize_field("discriminator", "\"not\""), carried.serialize_field("condition", M.Condition(side).write(value.condition, way .. "/condition")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(property.Not)
		local f = values.expect_fields(value)
		return { discriminator = "not", condition = M.Condition(side).read(f.condition) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

function M.AnyOf(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(property.AnyOf))
	local function write(value, way)
		--: is(value, property.AnyOf)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join_fields({ carried.serialize_field("discriminator", "\"any of\""), carried.serialize_field("conditions", carried.list(M.Condition(side), side).write(value.conditions, way .. "/conditions")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(property.AnyOf)
		local f = values.expect_fields(value)
		return { discriminator = "any of", conditions = carried.list(M.Condition(side), side).read(f.conditions) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

function M.Condition(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(property.Condition))
	local function write(value, way)
		--: is(value, property.Condition)
		--: is(way, String)
		--: returns(String)
		if value.discriminator == "has" then return M.Has(side).write(value, way) end
		if value.discriminator == "text has" then return M.TextContains(side).write(value, way) end
		if value.discriminator == "text is" then return M.TextEquals(side).write(value, way) end
		if value.discriminator == "number from to" then return M.NumberFromTo(side).write(value, way) end
		if value.discriminator == "time from before" then return M.TimeFromBefore(side).write(value, way) end
		if value.discriminator == "is so" then return M.IsSo(side).write(value, way) end
		if value.discriminator == "not" then return M.Not(side).write(value, way) end
		return M.AnyOf(side).write(value, way)
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(property.Condition)
		local which = values.expect_text(values.expect_fields(value).discriminator)
		if which == "has" then return M.Has(side).read(value) end
		if which == "text has" then return M.TextContains(side).read(value) end
		if which == "text is" then return M.TextEquals(side).read(value) end
		if which == "number from to" then return M.NumberFromTo(side).read(value) end
		if which == "time from before" then return M.TimeFromBefore(side).read(value) end
		if which == "is so" then return M.IsSo(side).read(value) end
		if which == "not" then return M.Not(side).read(value) end
		if which == "any of" then return M.AnyOf(side).read(value) end
		return values.reject("Condition")
	end
	local function key(value)
		--: is(value, property.Condition)
		--: returns(Optional(String))
		if value.discriminator == "has" then return M.Has(side).key_from_value(value) end
		if value.discriminator == "text has" then return M.TextContains(side).key_from_value(value) end
		if value.discriminator == "text is" then return M.TextEquals(side).key_from_value(value) end
		if value.discriminator == "number from to" then return M.NumberFromTo(side).key_from_value(value) end
		if value.discriminator == "time from before" then return M.TimeFromBefore(side).key_from_value(value) end
		if value.discriminator == "is so" then return M.IsSo(side).key_from_value(value) end
		if value.discriminator == "not" then return M.Not(side).key_from_value(value) end
		return M.AnyOf(side).key_from_value(value)
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

return M
