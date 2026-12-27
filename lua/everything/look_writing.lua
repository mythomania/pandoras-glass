-- The appearance settings as JSON, as everything.look_layers reads them.
--
--   writing.partial(one) -> the fields of a Partial, without what it doesn't set. writing.object(fields) -> Json
local choices = require("text.font_choice")
local effects = require("backdrop.effects")
local json = require("web.json")
local layered = require("everything.look_layers")
local looks = require("ui.looks")

local M = {}

--: local Json = json.Json
--: local Partial = layered.Partial

local function object(fields)
	--: is(fields, Map(String, Json))
	return { is = "object", fields = fields }
end
--: is_function(object, { Map(String, Json) }, { Json })

local function font_json(one)
	--: is(one, Optional(choices.Choice))
	if not one then return nil end
	local fields = {} --: is(fields, Map(String, Json))
	fields.family, fields.size, fields.weight = one.family, one.size, one.weight
	local fallback = one.fallback
	if fallback then
		local items = {} --: is(items, List(Json))
		for i, name in ipairs(fallback) do items[i] = name end
		fields.fallback = { is = "list", items = items }
	end
	for name, all in pairs({ features = one.features, axes = one.axes }) do
		local own = {} --: is(own, Map(String, Json))
		for tag, value in pairs(all) do own[tag] = value end
		if next(own) then fields[name] = object(own) end
	end
	return object(fields)
end
--: is_function(font_json, { Optional(choices.Choice) }, { Optional(Json) })

local function partial_json(one)
	--: is(one, Partial)
	local fields, colors = {}, {} --: is(fields, Map(String, Json)); is(colors, Map(String, Json))
	for name, color in pairs(one.colors) do colors[name] = looks.hex(color % 2 ^ 24 + 0xff000000) end
	if next(colors) then fields.colors = object(colors) end
	local function put(name, all)
		--: is(name, String); is(all, Map(String, Number))
		local out = {} --: is(out, Map(String, Json))
		for key, number in pairs(all) do out[key] = number end
		if next(out) then fields[name] = object(out) end
	end
	local clear = one.opacity
	if clear.window and clear.window == clear.finder and clear.window == clear.menu and not clear.marking and not clear.small and not clear.line then fields.opacity = clear.window else put("opacity", clear) end
	put("contrast", one.contrast)
	put("crop", one.crop)
	local model = {} --: is(model, Map(String, Json))
	for key, number in pairs(one.model) do
		if key == "open_at_first_file_camera" then model[key] = number == 1 else model[key] = number end
	end
	if next(model) then fields.model = object(model) end
	for name, number in pairs(one.sizes) do fields[name] = number end
	fields.font, fields.code_font = font_json(one.font), font_json(one.code_font)
	local backdrop, surfaces = one.backdrop, {} --: is(surfaces, Map(String, Json))
	for name, list in pairs(backdrop) do if name == "" then fields.backdrop = effects.write(list) else surfaces[name] = effects.write(list) end end
	if next(surfaces) then fields.backdrop = object(surfaces) end
	fields.behind, fields.blur, fields.through = one.behind, one.blur, one.through
	-- What is empty says something here: no filter, where the type has one.
	local function put_words(name, words)
		--: is(name, String); is(words, Optional(Map(String, String)))
		if not words then return end
		local all = {} --: is(all, Map(String, Json))
		for key, word in pairs(words) do all[key] = word end
		fields[name] = object(all)
	end
	put_words("sort", one.sort)
	put_words("filter", one.filter)
	put_words("layout", one.layout)
	for name, all in pairs({ help = one.help, editor = one.editor, controls = one.controls }) do
		local out = {} --: is(out, Map(String, Json))
		for key, so in pairs(all) do out[key] = so end
		if next(out) then fields[name] = object(out) end
	end
	return fields
end
--: is_function(partial_json, { Partial }, { Map(String, Json) })

M.object, M.partial = object, partial_json

return M
