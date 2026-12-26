-- Converts the state in ui.kept to JSON, for programs that save it until the next start.
--
--   kept_json.write(saved) -> Json. kept_json.read(json) -> the valid parts of it, for ui.kept; anything else is left out
local choices = require("ui.choice")
local edits = require("text.edit")
local fields = require("ui.field")
local json = require("web.json")
local keeping = require("ui.kept")
local places = require("ui.place")
local planes = require("ui.plane")
local values = require("web.values")

local M = {}

--: local Json = json.Json
--: Fields = Map(String, Json)

local function object(own)
	--: is(own, Fields)
	return { is = "object", fields = own }
end
--: is_function(object, { Fields }, { Json })
local function list(items)
	--: is(items, List(Json))
	return { is = "list", items = items }
end
--: is_function(list, { List(Json) }, { Json })
local function texts(all)
	--: is(all, List(String))
	local out = {} --: is(out, List(Json))
	for i, one in ipairs(all) do out[i] = one end
	return list(out)
end
--: is_function(texts, { List(String) }, { Json })

local function text_or_nil(value)
	--: is(value, Optional(Json))
	return type(value) == "string" and value or nil
end
--: is_function(text_or_nil, { Optional(Json) }, { Optional(String) })
local function number_or_nil(value)
	--: is(value, Optional(Json))
	return type(value) == "number" and value or nil
end
--: is_function(number_or_nil, { Optional(Json) }, { Optional(Number) })
local function read_texts(value)
	--: is(value, Optional(Json))
	local out = {} --: is(out, List(String))
	for i, one in ipairs(values.items(value)) do out[i] = values.text(one) end
	return out
end
--: is_function(read_texts, { Optional(Json) }, { List(String) })

local function write_selections(all)
	--: is(all, List(edits.Selection))
	local out = {} --: is(out, List(Json))
	for _, one in ipairs(all) do
		out[#out + 1] = one.anchor
		out[#out + 1] = one.caret
	end
	return list(out)
end
--: is_function(write_selections, { List(edits.Selection) }, { Json })
-- Whether what an edit needs can still be read.
local function is_there(edit)
	--: is(edit, edits.Edit)
	local function can(own)
		--: is(own, Optional(edits.Held))
		return not own or own.between(own.bytes - 1, own.bytes) ~= nil
	end
	--: is_function(can, { Optional(edits.Held) }, { Boolean })
	for _, part in ipairs(edit.parts) do if not can(part.removed_held) or not can(part.inserted_held) then return false end end
	return true
end
--: is_function(is_there, { edits.Edit }, { Boolean })
-- An edit: [kind, at, [pos, removed, inserted, of the next change, …], [anchor, caret, …] before, the same after]
-- held: gets the long texts that only undo needs, and there is the number of bytes in place of each. Without it, they are written like the others.
local function write_edits(all, held)
	--: is(all, List(edits.Edit)); is(held, Optional(List(edits.Held)))
	local out = {} --: is(out, List(Json))
	local function written(text, own)
		--: is(text, String); is(own, Optional(edits.Held))
		if not own then return text end
		if not held then return own.between(0, own.bytes) or "" end
		held[#held + 1] = own
		return own.bytes
	end
	--: is_function(written, { String, Optional(edits.Held) }, { Json })
	-- Those before one that can't be undone or redone any more can't be either.
	local first = 1
	for i, one in ipairs(all) do if not is_there(one) then first = i + 1 end end
	for i = first, #all do
		local one = all[i]
		if not one then break end
		local parts = {} --: is(parts, List(Json))
		for _, part in ipairs(one.parts) do
			parts[#parts + 1] = part.pos
			parts[#parts + 1] = written(part.removed, part.removed_held)
			parts[#parts + 1] = written(part.inserted, part.inserted_held)
		end
		out[#out + 1] = list({ one.kind, one.at, list(parts), write_selections(one.before), write_selections(one.after) })
	end
	return list(out)
end
--: is_function(write_edits, { List(edits.Edit), Optional(List(edits.Held)) }, { Json })
M.write_edits = write_edits
local function read_selections(value)
	--: is(value, Optional(Json))
	local v, out = values.items(value), {} --: is(out, List(edits.Selection))
	for i = 1, #v, 2 do out[#out + 1] = { anchor = values.number(v[i]), caret = values.number(v[i + 1]) } end
	if #out == 0 then error("an edit without a selection", 0) end
	return out
end
--: is_function(read_selections, { Optional(Json) }, { List(edits.Selection) })
-- take(bytes): the next of the texts that write_edits put in `held`.
local function read_edits(value, take)
	--: is(value, Optional(Json)); is(take, Optional(Function({ Number }, { edits.Held })))
	local out = {} --: is(out, List(edits.Edit))
	local function read(one)
		--: is(one, Optional(Json))
		if type(one) == "number" and take then return "", take(one) end
		return values.text(one), nil
	end
	--: is_function(read, { Optional(Json) }, { String, Optional(edits.Held) })
	for _, one in ipairs(values.items(value)) do
		local v = values.items(one)
		if type(v[3]) == "string" then
			-- The format until December 2026, when an edit had a single change.
			out[#out + 1] = { kind = values.text(v[1]), parts = { { pos = values.number(v[2]), removed = values.text(v[3]), inserted = values.text(v[4]) } },
				before = { { anchor = values.number(v[5]), caret = values.number(v[6]) } }, after = { { anchor = values.number(v[7]), caret = values.number(v[8]) } }, at = values.number(v[9]) }
		else
			local p, parts = values.items(v[3]), {} --: is(parts, List(edits.Part))
			for j = 1, #p, 3 do
				local removed, removed_held = read(p[j + 1])
				local inserted, inserted_held = read(p[j + 2])
				parts[#parts + 1] = { pos = values.number(p[j]), removed = removed, inserted = inserted, removed_held = removed_held, inserted_held = inserted_held }
			end
			if #parts == 0 then error("an edit without a place", 0) end
			out[#out + 1] = { kind = values.text(v[1]), parts = parts, before = read_selections(v[4]), after = read_selections(v[5]), at = values.number(v[2]) }
		end
	end
	return out
end
--: is_function(read_edits, { Optional(Json), Optional(Function({ Number }, { edits.Held })) }, { List(edits.Edit) })
M.read_edits = read_edits

function M.write(saved)
	--: is(saved, keeping.Saved)
	local by_choice, by_place, by_field, by_focus, by_plane = {}, {}, {}, {}, {}
	--: is(by_choice, Fields); is(by_place, Fields); is(by_field, Fields); is(by_focus, Fields); is(by_plane, Fields)
	for name, one in pairs(saved.choices) do
		local own, many, but = { keys = texts(one.keys) }, one.many, one.but --: is(own, Fields)
		if one.active then own.active = one.active end
		if one.from then own.from = one.from end
		if many then own.many = object({ name = many.name, count = many.count }) end
		if but then own.but = texts(but) end
		by_choice[name] = object(own)
	end
	for name, one in pairs(saved.places) do
		local own = { index = one.index, offset = one.offset } --: is(own, Fields)
		if one.key then own.key = one.key end
		if one.x then own.x = one.x end
		by_place[name] = object(own)
	end
	for name, one in pairs(saved.fields) do
		by_field[name] = object({ text = fields.text_of(one.content), anchor = one.anchor, caret = one.caret, affinity = one.affinity, done = write_edits(one.done), undone = write_edits(one.undone) })
	end
	for name, one in pairs(saved.focus) do by_focus[name] = object({ path = one.path, by_key = one.by_key }) end
	for name, one in pairs(saved.planes or {}) do
		local own = { scale = one.scale } --: is(own, Fields)
		if one.fits then own.fits = one.fits end
		by_plane[name] = object(own)
	end
	return object({ choices = object(by_choice), places = object(by_place), fields = object(by_field), focus = object(by_focus), planes = object(by_plane) })
end
--: is_function(M.write, { keeping.Saved }, { Json })

-- Reads the entries that are valid.
local function each(value, name, read)
	--: is(value, Json)
	--: is(name, String)
	--: is(read, Function({ Fields }, { T }))
	local out = {} --: is(out, Map(String, T))
	attempt(function()
		for key, one in pairs(values.fields(values.fields(value)[name])) do
			local own = attempt(function() return read(values.fields(one)) end)
			if own ~= nil then out[key] = own end
		end
		return true
	end)
	return out
end
--: is_function(each, { Json, String, Function({ Fields }, { T }) }, { Map(String, T) })

function M.read(value)
	--: is(value, Json)
	return {
		choices = each(value, "choices", function(own)
			local many, some = nil, nil --: is(many, Optional(choices.Many)); is(some, Optional(List(String)))
			if own.many ~= nil then
				local f = values.fields(own.many)
				many = { name = values.text(f.name), count = values.number(f.count) }
			end
			if own.but ~= nil then some = read_texts(own.but) end
			local one = { keys = read_texts(own.keys), many = many, but = some, active = text_or_nil(own.active), from = text_or_nil(own.from) } --: is(one, choices.Saved)
			return one
		end),
		places = each(value, "places", function(own)
			local one = { key = text_or_nil(own.key), index = values.number(own.index), offset = values.number(own.offset), x = number_or_nil(own.x) } --: is(one, places.At)
			return one
		end),
		fields = each(value, "fields", function(own)
			local one = { content = fields.version(values.text(own.text)), anchor = values.number(own.anchor), caret = values.number(own.caret), affinity = values.text(own.affinity), done = read_edits(own.done), undone = read_edits(own.undone) }
			--: is(one, fields.Saved)
			return one
		end),
		focus = each(value, "focus", function(own)
			local one = { path = values.text(own.path), by_key = values.boolean(own.by_key) } --: is(one, keeping.Focus)
			return one
		end),
		planes = each(value, "planes", function(own)
			local one = { fits = text_or_nil(own.fits), scale = values.number(own.scale) } --: is(one, planes.Saved)
			return one
		end),
	}
end
--: is_function(M.read, { Json }, { keeping.Saved })

return M
