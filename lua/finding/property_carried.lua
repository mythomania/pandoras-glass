-- From lua/finding/property.lua. Made by lua/web/carried_from_annotations/write.lua: don't change it here.
local carried = require("web.carried")
local property = require("finding.property")
local json = require("web.json")
local values = require("web.values")
local weak = require("web.weak")

-- Another one if the types are others, so that nothing old is read as something new.
local VERSION = "c4a748b7"
local M = {}
-- What each thing is that was given out, by its Entry; and in the page, where each came from.
local UnreadText_of = weak.create() --: is(UnreadText_of, weak.Weak(carried.Entry, property.UnreadText))
local UnreadText_at = weak.create() --: is(UnreadText_at, weak.Weak(property.UnreadText, String))

function M.Text(_)
	local function write(value, way)
		--: is(value, property.Text)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("is", "\"text\""), carried.field("name", carried.text.write(value.name, way .. "/name")), carried.field("text", carried.content.write(value.text, way .. "/text")) }) .. "}"
	end
	--: is_function(write, { property.Text, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { is = "text", name = carried.text.read(f.name), text = carried.content.read(f.text) }
	end
	--: is_function(read, { Optional(json.Json) }, { property.Text })
	local function key() return nil end
	--: is_function(key, { property.Text }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Text, { carried.Side }, { carried.Carried(property.Text) })

function M.UnreadText(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, property.UnreadText)
		--: is(way, String)
		local at = UnreadText_at.get(value)
		if at then return carried.reference(at, {  }) end
		local calls = {} --: is(calls, Map(String, carried.Callable))
		local own_read = value.read
		calls["read"] = { does = "reads", call = function(_, own_way, hear)
			return carried.give(own_read, carried.optional(carried.content), own_way, hear)
		end }
		local entry = side.add(way, "finding.property.UnreadText", carried.join({ carried.field("name", carried.text.write(value.name, way .. "/name")) }), calls)
		UnreadText_of.set(entry, value)
		return entry.text
	end
	--: is_function(write, { property.UnreadText, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		local at = values.text(f.at)
		if values.is_nil(f.can) then
			local entry = side.find(at)
			return entry and UnreadText_of.get(entry) or values.wrong("UnreadText")
		end
		local own = {
			name = carried.text.read(f.name),
			read = function(told) return carried.ask(side, at, "read", "reads", nil, carried.optional(carried.content), told) end,
		} --: is(own, property.UnreadText)
		UnreadText_at.set(own, at)
		return own
	end
	--: is_function(read, { Optional(json.Json) }, { property.UnreadText })
	local function key() return nil end
	--: is_function(key, { property.UnreadText }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.UnreadText, { carried.Side }, { carried.Carried(property.UnreadText) })

function M.OwnNumber(_)
	local function write(value, way)
		--: is(value, property.OwnNumber)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("is", "\"number\""), carried.field("name", carried.text.write(value.name, way .. "/name")), carried.field("number", carried.number.write(value.number, way .. "/number")) }) .. "}"
	end
	--: is_function(write, { property.OwnNumber, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { is = "number", name = carried.text.read(f.name), number = carried.number.read(f.number) }
	end
	--: is_function(read, { Optional(json.Json) }, { property.OwnNumber })
	local function key() return nil end
	--: is_function(key, { property.OwnNumber }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.OwnNumber, { carried.Side }, { carried.Carried(property.OwnNumber) })

function M.Time(_)
	local function write(value, way)
		--: is(value, property.Time)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("is", "\"time\""), carried.field("name", carried.text.write(value.name, way .. "/name")), carried.field("unix_seconds", carried.number.write(value.unix_seconds, way .. "/unix_seconds")) }) .. "}"
	end
	--: is_function(write, { property.Time, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { is = "time", name = carried.text.read(f.name), unix_seconds = carried.number.read(f.unix_seconds) }
	end
	--: is_function(read, { Optional(json.Json) }, { property.Time })
	local function key() return nil end
	--: is_function(key, { property.Time }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Time, { carried.Side }, { carried.Carried(property.Time) })

function M.YesOrNo(_)
	local function write(value, way)
		--: is(value, property.YesOrNo)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("is", "\"yes or no\""), carried.field("name", carried.text.write(value.name, way .. "/name")), carried.field("is_so", carried.boolean.write(value.is_so, way .. "/is_so")) }) .. "}"
	end
	--: is_function(write, { property.YesOrNo, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { is = "yes or no", name = carried.text.read(f.name), is_so = carried.boolean.read(f.is_so) }
	end
	--: is_function(read, { Optional(json.Json) }, { property.YesOrNo })
	local function key() return nil end
	--: is_function(key, { property.YesOrNo }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.YesOrNo, { carried.Side }, { carried.Carried(property.YesOrNo) })

function M.Property(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, property.Property)
		--: is(way, String)
		if value.is == "text" then return M.Text(side).write(value, way) end
		if value.is == "number" then return M.OwnNumber(side).write(value, way) end
		if value.is == "time" then return M.Time(side).write(value, way) end
		return M.YesOrNo(side).write(value, way)
	end
	--: is_function(write, { property.Property, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local which = values.text(values.fields(value).is)
		if which == "text" then return M.Text(side).read(value) end
		if which == "number" then return M.OwnNumber(side).read(value) end
		if which == "time" then return M.Time(side).read(value) end
		if which == "yes or no" then return M.YesOrNo(side).read(value) end
		return values.wrong("Property")
	end
	--: is_function(read, { Optional(json.Json) }, { property.Property })
	local function key(value)
		--: is(value, property.Property)
		if value.is == "text" then return M.Text(side).key(value) end
		if value.is == "number" then return M.OwnNumber(side).key(value) end
		if value.is == "time" then return M.Time(side).key(value) end
		return M.YesOrNo(side).key(value)
	end
	--: is_function(key, { property.Property }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Property, { carried.Side }, { carried.Carried(property.Property) })

function M.Has(_)
	local function write(value, way)
		--: is(value, property.Has)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("is", "\"has\""), carried.field("name", carried.text.write(value.name, way .. "/name")) }) .. "}"
	end
	--: is_function(write, { property.Has, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { is = "has", name = carried.text.read(f.name) }
	end
	--: is_function(read, { Optional(json.Json) }, { property.Has })
	local function key() return nil end
	--: is_function(key, { property.Has }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Has, { carried.Side }, { carried.Carried(property.Has) })

function M.TextHas(_)
	local function write(value, way)
		--: is(value, property.TextHas)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("is", "\"text has\""), carried.field("name", carried.optional(carried.text).write(value.name, way .. "/name")), carried.field("text", carried.content.write(value.text, way .. "/text")) }) .. "}"
	end
	--: is_function(write, { property.TextHas, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { is = "text has", name = carried.optional(carried.text).read(f.name), text = carried.content.read(f.text) }
	end
	--: is_function(read, { Optional(json.Json) }, { property.TextHas })
	local function key() return nil end
	--: is_function(key, { property.TextHas }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.TextHas, { carried.Side }, { carried.Carried(property.TextHas) })

function M.TextIs(_)
	local function write(value, way)
		--: is(value, property.TextIs)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("is", "\"text is\""), carried.field("name", carried.optional(carried.text).write(value.name, way .. "/name")), carried.field("text", carried.content.write(value.text, way .. "/text")) }) .. "}"
	end
	--: is_function(write, { property.TextIs, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { is = "text is", name = carried.optional(carried.text).read(f.name), text = carried.content.read(f.text) }
	end
	--: is_function(read, { Optional(json.Json) }, { property.TextIs })
	local function key() return nil end
	--: is_function(key, { property.TextIs }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.TextIs, { carried.Side }, { carried.Carried(property.TextIs) })

function M.NumberFromTo(_)
	local function write(value, way)
		--: is(value, property.NumberFromTo)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("is", "\"number from to\""), carried.field("name", carried.optional(carried.text).write(value.name, way .. "/name")), carried.field("from", carried.optional(carried.number).write(value.from, way .. "/from")), carried.field("to", carried.optional(carried.number).write(value.to, way .. "/to")) }) .. "}"
	end
	--: is_function(write, { property.NumberFromTo, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { is = "number from to", name = carried.optional(carried.text).read(f.name), from = carried.optional(carried.number).read(f.from), to = carried.optional(carried.number).read(f.to) }
	end
	--: is_function(read, { Optional(json.Json) }, { property.NumberFromTo })
	local function key() return nil end
	--: is_function(key, { property.NumberFromTo }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.NumberFromTo, { carried.Side }, { carried.Carried(property.NumberFromTo) })

function M.TimeFromBefore(_)
	local function write(value, way)
		--: is(value, property.TimeFromBefore)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("is", "\"time from before\""), carried.field("name", carried.optional(carried.text).write(value.name, way .. "/name")), carried.field("from_unix_seconds", carried.optional(carried.number).write(value.from_unix_seconds, way .. "/from_unix_seconds")), carried.field("before_unix_seconds", carried.optional(carried.number).write(value.before_unix_seconds, way .. "/before_unix_seconds")) }) .. "}"
	end
	--: is_function(write, { property.TimeFromBefore, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { is = "time from before", name = carried.optional(carried.text).read(f.name), from_unix_seconds = carried.optional(carried.number).read(f.from_unix_seconds), before_unix_seconds = carried.optional(carried.number).read(f.before_unix_seconds) }
	end
	--: is_function(read, { Optional(json.Json) }, { property.TimeFromBefore })
	local function key() return nil end
	--: is_function(key, { property.TimeFromBefore }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.TimeFromBefore, { carried.Side }, { carried.Carried(property.TimeFromBefore) })

function M.IsSo(_)
	local function write(value, way)
		--: is(value, property.IsSo)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("is", "\"is so\""), carried.field("name", carried.optional(carried.text).write(value.name, way .. "/name")), carried.field("is_so", carried.boolean.write(value.is_so, way .. "/is_so")) }) .. "}"
	end
	--: is_function(write, { property.IsSo, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { is = "is so", name = carried.optional(carried.text).read(f.name), is_so = carried.boolean.read(f.is_so) }
	end
	--: is_function(read, { Optional(json.Json) }, { property.IsSo })
	local function key() return nil end
	--: is_function(key, { property.IsSo }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.IsSo, { carried.Side }, { carried.Carried(property.IsSo) })

function M.Not(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, property.Not)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("is", "\"not\""), carried.field("condition", M.Condition(side).write(value.condition, way .. "/condition")) }) .. "}"
	end
	--: is_function(write, { property.Not, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { is = "not", condition = M.Condition(side).read(f.condition) }
	end
	--: is_function(read, { Optional(json.Json) }, { property.Not })
	local function key() return nil end
	--: is_function(key, { property.Not }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Not, { carried.Side }, { carried.Carried(property.Not) })

function M.AnyOf(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, property.AnyOf)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("is", "\"any of\""), carried.field("conditions", carried.list(M.Condition(side), side).write(value.conditions, way .. "/conditions")) }) .. "}"
	end
	--: is_function(write, { property.AnyOf, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { is = "any of", conditions = carried.list(M.Condition(side), side).read(f.conditions) }
	end
	--: is_function(read, { Optional(json.Json) }, { property.AnyOf })
	local function key() return nil end
	--: is_function(key, { property.AnyOf }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.AnyOf, { carried.Side }, { carried.Carried(property.AnyOf) })

function M.Condition(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, property.Condition)
		--: is(way, String)
		if value.is == "has" then return M.Has(side).write(value, way) end
		if value.is == "text has" then return M.TextHas(side).write(value, way) end
		if value.is == "text is" then return M.TextIs(side).write(value, way) end
		if value.is == "number from to" then return M.NumberFromTo(side).write(value, way) end
		if value.is == "time from before" then return M.TimeFromBefore(side).write(value, way) end
		if value.is == "is so" then return M.IsSo(side).write(value, way) end
		if value.is == "not" then return M.Not(side).write(value, way) end
		return M.AnyOf(side).write(value, way)
	end
	--: is_function(write, { property.Condition, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local which = values.text(values.fields(value).is)
		if which == "has" then return M.Has(side).read(value) end
		if which == "text has" then return M.TextHas(side).read(value) end
		if which == "text is" then return M.TextIs(side).read(value) end
		if which == "number from to" then return M.NumberFromTo(side).read(value) end
		if which == "time from before" then return M.TimeFromBefore(side).read(value) end
		if which == "is so" then return M.IsSo(side).read(value) end
		if which == "not" then return M.Not(side).read(value) end
		if which == "any of" then return M.AnyOf(side).read(value) end
		return values.wrong("Condition")
	end
	--: is_function(read, { Optional(json.Json) }, { property.Condition })
	local function key(value)
		--: is(value, property.Condition)
		if value.is == "has" then return M.Has(side).key(value) end
		if value.is == "text has" then return M.TextHas(side).key(value) end
		if value.is == "text is" then return M.TextIs(side).key(value) end
		if value.is == "number from to" then return M.NumberFromTo(side).key(value) end
		if value.is == "time from before" then return M.TimeFromBefore(side).key(value) end
		if value.is == "is so" then return M.IsSo(side).key(value) end
		if value.is == "not" then return M.Not(side).key(value) end
		return M.AnyOf(side).key(value)
	end
	--: is_function(key, { property.Condition }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Condition, { carried.Side }, { carried.Carried(property.Condition) })

return M
