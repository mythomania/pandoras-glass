-- Converts the state in ui.persistent_state to JSON, for programs that save it until the next start.
--
--   kept_json.write(saved) -> Json. kept_json.read(json) -> the valid parts of it, for ui.persistent_state; anything else is left out
local choices = require("ui.choice")
local edits = require("text.edit")
local fields = require("ui.text_field")
local json = require("web.json")
local keeping = require("ui.persistent_state")
local places = require("ui.scroll_position")
local planes = require("ui.zoomable_plane")
local values = require("web.json_validation")

local M = {}

--: local Json = json.Json
--: Fields = Map(String, Json)

local function object(own)
	--: is(own, Fields)
	--: returns(Json)
	return { discriminator = "object", fields = own }
end
local function list(items)
	--: is(items, List(Json))
	--: returns(Json)
	return { discriminator = "list", items = items }
end
local function texts(all)
	--: is(all, List(String))
	--: returns(Json)
	local out = {} --: is(out, List(Json))
	for i, one in ipairs(all) do out[i] = one end
	return list(out)
end

local function text_or_nil(value)
	--: is(value, Optional(Json))
	--: returns(Optional(String))
	return type(value) == "string" and value or nil
end
local function number_or_nil(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Number))
	return type(value) == "number" and value or nil
end
local function read_texts(value)
	--: is(value, Optional(Json))
	--: returns(List(String))
	local out = {} --: is(out, List(String))
	for i, one in ipairs(values.expect_items(value)) do out[i] = values.expect_text(one) end
	return out
end

local function write_selections(all)
	--: is(all, List(edits.Selection))
	--: returns(Json)
	local out = {} --: is(out, List(Json))
	for _, one in ipairs(all) do
		out[#out + 1] = one.anchor
		out[#out + 1] = one.caret
	end
	return list(out)
end
-- Whether what an edit needs can still be read.
local function is_there(edit)
	--: is(edit, edits.Edit)
	--: returns(Boolean)
	local function can(own)
		--: is(own, Optional(edits.TextSource))
		--: returns(Boolean)
		return not own or own.read_text_range(own.bytes - 1, own.bytes) ~= nil
	end
	for _, part in ipairs(edit.replacements) do if not can(part.removed_held) or not can(part.inserted_held) then return false end end
	return true
end
-- An edit: [kind, at, [pos, removed, inserted, of the next change, …], [anchor, caret, …] before, the same after]
-- held: gets the long texts that only undo needs, and there is the number of bytes in place of each. Without it, they are written like the others.
local function write_edits(all, held)
	--: is(all, List(edits.Edit)); is(held, Optional(List(edits.TextSource)))
	--: returns(Json)
	local out = {} --: is(out, List(Json))
	local function written(text, own)
		--: is(text, String); is(own, Optional(edits.TextSource))
		--: returns(Json)
		if not own then return text end
		if not held then return own.read_text_range(0, own.bytes) or "" end
		held[#held + 1] = own
		return own.bytes
	end
	-- Those before one that can't be undone or redone any more can't be either.
	local first = 1
	for i, one in ipairs(all) do if not is_there(one) then first = i + 1 end end
	for i = first, #all do
		local one = all[i]
		if not one then break end
		local parts = {} --: is(parts, List(Json))
		for _, part in ipairs(one.replacements) do
			parts[#parts + 1] = part.pos
			parts[#parts + 1] = written(part.removed, part.removed_held)
			parts[#parts + 1] = written(part.inserted, part.inserted_held)
		end
		out[#out + 1] = list({ one.edit_category, one.edited_at_ms, list(parts), write_selections(one.selections_before), write_selections(one.selections_after) })
	end
	return list(out)
end
M.write_edits = write_edits
local function read_selections(value)
	--: is(value, Optional(Json))
	--: returns(List(edits.Selection))
	local v, out = values.expect_items(value), {} --: is(out, List(edits.Selection))
	for i = 1, #v, 2 do out[#out + 1] = { anchor = values.expect_number(v[i]), caret = values.expect_number(v[i + 1]) } end
	if #out == 0 then error("an edit without a selection", 0) end
	return out
end
-- take(bytes): the next of the texts that write_edits put in `held`.
local function read_edits(value, take)
	--: is(value, Optional(Json)); is(take, Optional(Function({ Number }, { edits.TextSource })))
	--: returns(List(edits.Edit))
	local out = {} --: is(out, List(edits.Edit))
	local function read(one)
		--: is(one, Optional(Json))
		--: returns(String, Optional(edits.TextSource))
		if type(one) == "number" and take then return "", take(one) end
		return values.expect_text(one), nil
	end
	for _, one in ipairs(values.expect_items(value)) do
		local v = values.expect_items(one)
		if type(v[3]) == "string" then
			-- The format until December 2026, when an edit had a single change.
			out[#out + 1] = { edit_category = values.expect_text(v[1]), replacements = { { pos = values.expect_number(v[2]), removed = values.expect_text(v[3]), inserted = values.expect_text(v[4]) } },
				selections_before = { { anchor = values.expect_number(v[5]), caret = values.expect_number(v[6]) } }, selections_after = { { anchor = values.expect_number(v[7]), caret = values.expect_number(v[8]) } }, edited_at_ms = values.expect_number(v[9]) }
		else
			local p, parts = values.expect_items(v[3]), {} --: is(parts, List(edits.TextReplacement))
			for j = 1, #p, 3 do
				local removed, removed_held = read(p[j + 1])
				local inserted, inserted_held = read(p[j + 2])
				parts[#parts + 1] = { pos = values.expect_number(p[j]), removed = removed, inserted = inserted, removed_held = removed_held, inserted_held = inserted_held }
			end
			if #parts == 0 then error("an edit without a place", 0) end
			out[#out + 1] = { edit_category = values.expect_text(v[1]), replacements = parts, selections_before = read_selections(v[4]), selections_after = read_selections(v[5]), edited_at_ms = values.expect_number(v[2]) }
		end
	end
	return out
end
M.read_edits = read_edits

function M.write(saved)
	--: is(saved, keeping.SavedUiState)
	--: returns(Json)
	local by_choice, by_place, by_field, by_focus, by_plane = {}, {}, {}, {}, {}
	--: is(by_choice, Fields); is(by_place, Fields); is(by_field, Fields); is(by_focus, Fields); is(by_plane, Fields)
	for name, one in pairs(saved.list_selections) do
		local own, many, but = { keys = texts(one.selected_keys) }, one.many, one.but --: is(own, Fields)
		if one.active_key then own.active = one.active_key end
		if one.range_start_key then own.from = one.range_start_key end
		if many then own.many = object({ name = many.name, count = many.count }) end
		if but then own.but = texts(but) end
		by_choice[name] = object(own)
	end
	for name, one in pairs(saved.scroll_positions) do
		local own = { index = one.item_index, offset = one.item_offset_px } --: is(own, Fields)
		if one.item_key then own.key = one.item_key end
		if one.horizontal_offset_px then own.x = one.horizontal_offset_px end
		by_place[name] = object(own)
	end
	for name, one in pairs(saved.text_fields) do
		by_field[name] = object({ text = fields.get_version_text(one.content), anchor = one.anchor, caret = one.caret, affinity = one.affinity, done = write_edits(one.undo_stack), undone = write_edits(one.redo_stack) })
	end
	for name, one in pairs(saved.focus_by_scope) do by_focus[name] = object({ path = one.path, by_key = one.is_focused_by_keyboard }) end
	for name, one in pairs(saved.plane_views or {}) do
		local own = { scale = one.scale } --: is(own, Fields)
		if one.fits then own.fits = one.fits end
		by_plane[name] = object(own)
	end
	return object({ choices = object(by_choice), places = object(by_place), fields = object(by_field), focus = object(by_focus), planes = object(by_plane) })
end

-- Reads the entries that are valid.
local function each(value, name, read)
	--: is(value, Json)
	--: is(name, String)
	--: is(read, Function({ Fields }, { T }))
	--: returns(Map(String, T))
	local out = {} --: is(out, Map(String, T))
	pcall(function()
		for key, one in pairs(values.expect_fields(values.expect_fields(value)[name])) do
			local worked, own = pcall(function() return read(values.expect_fields(one)) end)
			if not worked then own = nil end
			if own ~= nil then out[key] = own end
		end
	end)
	return out
end

function M.read(value)
	--: is(value, Json)
	--: returns(keeping.SavedUiState)
	return {
		list_selections = each(value, "choices", function(own)
			local many, some = nil, nil --: is(many, Optional(choices.Many)); is(some, Optional(List(String)))
			if own.many ~= nil then
				local f = values.expect_fields(own.many)
				many = { name = values.expect_text(f.name), count = values.expect_number(f.count) }
			end
			if own.but ~= nil then some = read_texts(own.but) end
			local one = { selected_keys = read_texts(own.keys), many = many, but = some, active_key = text_or_nil(own.active), range_start_key = text_or_nil(own.from) } --: is(one, choices.SavedListSelection)
			return one
		end),
		scroll_positions = each(value, "places", function(own)
			local one = { item_key = text_or_nil(own.key), item_index = values.expect_number(own.index), item_offset_px = values.expect_number(own.offset), horizontal_offset_px = number_or_nil(own.x) } --: is(one, places.ScrollAnchor)
			return one
		end),
		text_fields = each(value, "fields", function(own)
			local one = { content = fields.version(values.expect_text(own.text)), anchor = values.expect_number(own.anchor), caret = values.expect_number(own.caret), affinity = values.expect_text(own.affinity), undo_stack = read_edits(own.done), redo_stack = read_edits(own.undone) }
			--: is(one, fields.SavedFieldState)
			return one
		end),
		focus_by_scope = each(value, "focus", function(own)
			local one = { path = values.expect_text(own.path), is_focused_by_keyboard = values.expect_boolean(own.by_key) } --: is(one, keeping.SavedFocus)
			return one
		end),
		plane_views = each(value, "planes", function(own)
			local one = { fits = text_or_nil(own.fits), scale = values.expect_number(own.scale) } --: is(one, planes.Saved)
			return one
		end),
	}
end

return M
