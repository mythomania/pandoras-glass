-- What is done to what lies behind a surface: a list of effects, applied one after another. Without drawing: that's in backdrop.backdrop_renderer.
--
--   effects.KINDS, effects.kind(id). effects.SURFACES: which surfaces have a list of their own
--   effects.usual(): what windows have if the settings don't say
--   effects.KIND: one effect, for data.declared
--   effects.is_blurred(list): whether so much is blurred that letters are easier to read over it
--   effects.asks_blur(list): whether a desktop is to blur it
--   effects.css(list) -> CSS's backdrop-filter
--   effects.noise(list) -> how strong its noise is, for a page, which draws that itself
--   effects.key(list) -> a text that is the same for lists that do the same
local blur = require("backdrop.effect_types.blur")
local color = require("backdrop.effect_types.color")
local noise = require("backdrop.effect_types.noise")
local fisheye = require("lens.lens_types.fisheye")
local glass = require("lens.lens_types.glass")
local gravity = require("lens.lens_types.gravity")
local magnifier = require("lens.lens_types.magnifier")
local declared = require("data.declared")
local json = require("web.json")
local kinds = require("backdrop.effect_interface")
local lenses = require("lens.lens")
local types = require("net.service_types")

--: local Json = json.Json
--: local Effect = kinds.Effect
--: local Kind = kinds.Kind

local M = {}

M.SURFACES = { "window", "finder", "menu", "marking", "panel" } --: is(M.SURFACES, List(String))
-- A blur with a smaller radius leaves the shapes behind letters as distracting as they were (logical pixels).
local BLURRED = 4

-- backdrop.backdrop_renderer stretches a lens over the box.
local function of_lens(lens)
	--: is(lens, lenses.LensType)
	--: returns(Kind)
	local amount = lens.amount_range
	local kind = { id = lens.id, label = lens.label, methods = nil, values = { { name = "amount", least = amount.min_amount, most = amount.max_amount, first = amount.default_amount, is_whole = false, about = lens.label .. ": strength." } },
		reach = function(_) return math.huge end, lens = lens, draw = nil, css = nil } --: is(kind, Kind)
	return kind
end

M.KINDS = { blur.effect_type, color.effect_type, noise.effect_type } --: is(M.KINDS, List(Kind))
for _, lens in ipairs({ glass.lens_type, fisheye.lens_type, magnifier.lens_type, gravity.lens_type }) do M.KINDS[#M.KINDS + 1] = of_lens(lens) end

local KINDS = M.KINDS
local function kind_of(id)
	--: is(id, String)
	--: returns(Optional(Kind))
	for _, one in ipairs(KINDS) do if one.id == id then return one end end
	return nil
end
M.find_effect_type = kind_of

function M.get_default_effects()
	--: returns(List(Effect))
	local usual = { kind = "blur", method = nil, values = {} } --: is(usual, Effect)
	return { usual }
end

local function read_one(value, wrong)
	--: is(value, Json); is(wrong, Function({ String }, {}))
	--: returns(Optional(Effect))
	local fields = type(value) == "table" and value.discriminator == "object" and value.fields or nil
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

local function write_one(one)
	--: is(one, Effect)
	--: returns(Json)
	local fields, method = { kind = one.kind }, one.method --: is(fields, Map(String, Json))
	if method then fields.method = method end
	for name, value in pairs(one.values) do fields[name] = value end
	return { discriminator = "object", fields = fields }
end

-- One type for all kinds.
local function type_of_all()
	--: returns(types.DataType)
	local ids, methods, values, by_name = {}, {}, {}, {} --: is(ids, List(String)); is(methods, List(String)); is(values, List(types.Field)); is(by_name, Map(String, Number))
	for i, kind in ipairs(KINDS) do
		ids[i] = kind.id
		for _, one in ipairs(kind.methods or {}) do methods[#methods + 1] = one end
		for _, one in ipairs(kind.values) do
			local at = by_name[one.name]
			local before = at and values[at]
			local old = before and before.data_type
			if before and old and old.discriminator == "number" then
				-- Several kinds have a value of this name.
				before.data_type = { discriminator = "number", is_integer = one.is_whole, min_value = math.min(old.min_value or one.least, one.least), max_value = math.max(old.max_value or one.most, one.most) }
				before.description = "Strength of noise and lenses. Default: the effect's own."
			else
				values[#values + 1] = { name = one.name, data_type = { discriminator = "number", is_integer = one.is_whole, min_value = one.least, max_value = one.most }, is_required = false, description = one.about }
				by_name[one.name] = #values
			end
		end
	end
	local fields = { { name = "kind", data_type = { discriminator = "text", choices = ids }, is_required = false, description = "Type of effect." },
		{ name = "method", data_type = { discriminator = "text", choices = methods }, is_required = false, description = "Blur algorithm. gaussian: smooth. dual: faster for a large radius." } } --: is(fields, List(types.Field))
	for _, one in ipairs(values) do fields[#fields + 1] = one end
	return { discriminator = "record", fields = fields }
end
M.KIND = { data_type = type_of_all(), read = read_one, write = write_one } --: is(M.KIND, declared.ValueType(Effect))

local function radius_of(one)
	--: is(one, Effect)
	--: returns(Number)
	return one.kind == "blur" and (one.values.radius or 16) or 0
end

function M.is_blurred(list)
	--: is(list, List(Effect))
	--: returns(Boolean)
	for _, one in ipairs(list) do if radius_of(one) >= BLURRED then return true end end
	return false
end

function M.asks_blur(list)
	--: is(list, List(Effect))
	--: returns(Boolean)
	for _, one in ipairs(list) do if radius_of(one) > 0 then return true end end
	return false
end

function M.css(list)
	--: is(list, List(Effect))
	--: returns(String)
	local out = {} --: is(out, List(String))
	for _, one in ipairs(list) do
		local kind = M.find_effect_type(one.kind)
		local css = kind and kind.css
		if css then out[#out + 1] = css(one) end
	end
	return #out > 0 and table.concat(out, " ") or "none"
end

function M.noise(list)
	--: is(list, List(Effect))
	--: returns(Number)
	local sum = 0
	for _, one in ipairs(list) do if one.kind == "noise" then sum = sum + (one.values.amount or noise.USUAL) end end
	return math.min(1, sum)
end

function M.key(list)
	--: is(list, List(Effect))
	--: returns(String)
	local out = {} --: is(out, List(String))
	for _, one in ipairs(list) do
		out[#out + 1] = one.kind .. " " .. (one.method or "")
		local kind = M.find_effect_type(one.kind)
		for _, value in ipairs(kind and kind.values or {}) do out[#out + 1] = tostring(one.values[value.name] or "") end
	end
	return table.concat(out, " ")
end

return M
