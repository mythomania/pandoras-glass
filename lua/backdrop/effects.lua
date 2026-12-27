-- What is done to what lies behind a surface: a list of effects, applied one after another. Without drawing: that's in backdrop.behind.
--
--   effects.KINDS, effects.kind(id). effects.SURFACES: which surfaces have a list of their own
--   effects.usual(): what windows have if the settings don't say
--   effects.KIND: one effect, for data.declared
--   effects.is_blurred(list): whether so much is blurred that letters are easier to read over it
--   effects.asks_blur(list): whether a desktop is to blur it
--   effects.css(list) -> CSS's backdrop-filter
--   effects.noise(list) -> how strong its noise is, for a page, which draws that itself
--   effects.key(list) -> a text that is the same for lists that do the same
local blur = require("backdrop.kinds.blur")
local color = require("backdrop.kinds.color")
local noise = require("backdrop.kinds.noise")
local fisheye = require("lens.kinds.fisheye")
local glass = require("lens.kinds.glass")
local gravity = require("lens.kinds.gravity")
local magnifier = require("lens.kinds.magnifier")
local declared = require("data.declared")
local json = require("web.json")
local kinds = require("backdrop.kind")
local lenses = require("lens.lens")
local types = require("net.types")

--: local Json = json.Json
--: local Effect = kinds.Effect
--: local Kind = kinds.Kind

local M = {}

M.SURFACES = { "window", "finder", "menu", "marking", "panel" } --: is(M.SURFACES, List(String))
-- A blur with a smaller radius leaves the shapes behind letters as distracting as they were (logical pixels).
local BLURRED = 4

-- backdrop.behind stretches a lens over the box.
local function of_lens(lens)
	--: is(lens, lenses.Kind)
	local amount = lens.amount
	local kind = { id = lens.id, label = lens.label, methods = nil, values = { { name = "amount", least = amount.least, most = amount.most, first = amount.first, is_whole = false, about = lens.label .. ": how strong it is." } },
		reach = function(_) return math.huge end, lens = lens, draw = nil, css = nil } --: is(kind, Kind)
	return kind
end
--: is_function(of_lens, { lenses.Kind }, { Kind })

M.KINDS = { blur.kind, color.kind, noise.kind } --: is(M.KINDS, List(Kind))
for _, lens in ipairs({ glass.kind, fisheye.kind, magnifier.kind, gravity.kind }) do M.KINDS[#M.KINDS + 1] = of_lens(lens) end

local KINDS = M.KINDS
local function kind_of(id)
	--: is(id, String)
	for _, one in ipairs(KINDS) do if one.id == id then return one end end
	return nil
end
--: is_function(kind_of, { String }, { Optional(Kind) })
M.kind = kind_of

function M.usual()
	local usual = { kind = "blur", method = nil, values = {} } --: is(usual, Effect)
	return { usual }
end
--: is_function(M.usual, {}, { List(Effect) })

local function read_one(value, wrong)
	--: is(value, Json); is(wrong, Function({ String }, {}))
	local fields = type(value) == "table" and value.is == "object" and value.fields or nil
	local id = fields and fields.kind
	local kind = type(id) == "string" and kind_of(id) or nil
	if not fields or not kind then
		wrong(type(id) == "string" and "unknown kind “" .. id .. "”" or "each effect must be an object with a kind")
		return nil
	end
	local out, known = { kind = kind.id, method = nil, values = {} }, { kind = true } --: is(out, Effect); is(known, Set(String))
	for _, one in ipairs(kind.values) do
		local given = fields[one.name]
		known[one.name] = true
		if type(given) == "number" and given >= one.least and given <= one.most and (not one.is_whole or given % 1 == 0) then out.values[one.name] = given
		elseif given ~= nil then wrong(("%s of %s must be a %snumber from %s to %s"):format(one.name, kind.id, one.is_whole and "whole " or "", one.least, one.most)) end
	end
	local methods, method = kind.methods, fields.method
	if methods and method ~= nil then
		known.method = true
		for _, one in ipairs(methods) do if one == method then out.method = one end end
		if not out.method then wrong("method of " .. kind.id .. " must be " .. table.concat(methods, ", ")) end
	end
	for name in pairs(fields) do if not known[name] then wrong(("%s has no “%s”"):format(kind.id, name)) end end
	return out
end
--: is_function(read_one, { Json, Function({ String }, {}) }, { Optional(Effect) })

local function write_one(one)
	--: is(one, Effect)
	local fields, method = { kind = one.kind }, one.method --: is(fields, Map(String, Json))
	if method then fields.method = method end
	for name, value in pairs(one.values) do fields[name] = value end
	return { is = "object", fields = fields }
end
--: is_function(write_one, { Effect }, { Json })

-- One type for all kinds.
local function type_of_all()
	local ids, methods, values, by_name = {}, {}, {}, {} --: is(ids, List(String)); is(methods, List(String)); is(values, List(types.Field)); is(by_name, Map(String, Number))
	for i, kind in ipairs(KINDS) do
		ids[i] = kind.id
		for _, one in ipairs(kind.methods or {}) do methods[#methods + 1] = one end
		for _, one in ipairs(kind.values) do
			local at = by_name[one.name]
			local before = at and values[at]
			local old = before and before.type
			if before and old and old.is == "number" then
				-- Several kinds have a value of this name.
				before.type = { is = "number", is_whole = one.is_whole, least = math.min(old.least or one.least, one.least), most = math.max(old.most or one.most, one.most) }
				before.about = "Strength of noise and lenses. Not set: the usual one of the effect."
			else
				values[#values + 1] = { name = one.name, type = { is = "number", is_whole = one.is_whole, least = one.least, most = one.most }, is_required = false, about = one.about }
				by_name[one.name] = #values
			end
		end
	end
	local fields = { { name = "kind", type = { is = "text", choices = ids }, is_required = false, about = "Type of effect." },
		{ name = "method", type = { is = "text", choices = methods }, is_required = false, about = "Blur: how it's calculated. gaussian: smooth. dual: faster for a large radius." } } --: is(fields, List(types.Field))
	for _, one in ipairs(values) do fields[#fields + 1] = one end
	return { is = "record", fields = fields }
end
--: is_function(type_of_all, {}, { types.Type })
M.KIND = { type = type_of_all(), read = read_one, write = write_one } --: is(M.KIND, declared.Kind(Effect))

local function radius_of(one)
	--: is(one, Effect)
	return one.kind == "blur" and (one.values.radius or 16) or 0
end
--: is_function(radius_of, { Effect }, { Number })

function M.is_blurred(list)
	--: is(list, List(Effect))
	for _, one in ipairs(list) do if radius_of(one) >= BLURRED then return true end end
	return false
end
--: is_function(M.is_blurred, { List(Effect) }, { Boolean })

function M.asks_blur(list)
	--: is(list, List(Effect))
	for _, one in ipairs(list) do if radius_of(one) > 0 then return true end end
	return false
end
--: is_function(M.asks_blur, { List(Effect) }, { Boolean })

function M.css(list)
	--: is(list, List(Effect))
	local out = {} --: is(out, List(String))
	for _, one in ipairs(list) do
		local kind = M.kind(one.kind)
		local css = kind and kind.css
		if css then out[#out + 1] = css(one) end
	end
	return #out > 0 and table.concat(out, " ") or "none"
end
--: is_function(M.css, { List(Effect) }, { String })

function M.noise(list)
	--: is(list, List(Effect))
	local sum = 0
	for _, one in ipairs(list) do if one.kind == "noise" then sum = sum + (one.values.amount or noise.USUAL) end end
	return math.min(1, sum)
end
--: is_function(M.noise, { List(Effect) }, { Number })

function M.key(list)
	--: is(list, List(Effect))
	local out = {} --: is(out, List(String))
	for _, one in ipairs(list) do
		out[#out + 1] = one.kind .. " " .. (one.method or "")
		local kind = M.kind(one.kind)
		for _, value in ipairs(kind and kind.values or {}) do out[#out + 1] = tostring(one.values[value.name] or "") end
	end
	return table.concat(out, " ")
end
--: is_function(M.key, { List(Effect) }, { String })

return M
