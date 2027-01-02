-- The windows that people closed, so that they can be opened again as they were. Windows that end with the program aren't here: those come back at the start.
--
--   recently_closed.new({ saved, now_unix_seconds }) -> Closed. saved: an earlier out(), or nil
--     add(entry): a window was closed. state: the window's out(), as a start gets it. as: the Way that was asked for, if it was one
--     all() -> the entries, the last closed one first
--     take(entry): it's open again. returned(at): the thing there was opened by itself, with the state that its last closed window left, so that one is back
--     moved(after): after(at) -> the thing's new address and name, or nil if it hasn't moved. forget(is_gone): is_gone(at): the thing there was permanently deleted
--     out() -> JSON
--   At most MOST windows are kept, for DAYS at most. The unsaved changes in them don't depend on that (pdog.edited_texts).
--   recently_closed.since(entry, now) -> when it was closed, in words
local json = require("web.json")
local values = require("web.json_validation")

local M = {}

--: local Json = json.Json
--: Entry = { address = String, name = String, requested_viewer_id = Optional(String), closed_at = Number, state = Json }
-- For the action that opens the last closed one again.
--: ReopenClosedAction = { name = String, run = Function({}, {}) }
--: is_data_type(ReopenClosedAction)
--: Options = { saved_state = Optional(Json), now_unix_seconds = Function({}, { Number }) }
--: is_data_type(Options)
--: ClosedWindowHistory = { add_closed_window = Function({ { address = String, name = String, requested_viewer_id = Optional(String), state = Json } }, {}), list_entries = Function({}, { List(Entry) }), remove_entry = Function({ Entry }, {}), returned = Function({ String }, {}), update_moved_addresses = Function({ Function({ String }, { Optional(String), Optional(String) }) }, {}), forget = Function({ Function({ String }, { Boolean }) }, {}), serialize_state = Function({}, { Json }) }

-- As browsers have it, and as long as pdog.edited_texts keeps the state of a closed view.
local MOST, DAYS = 25, 60

function M.new(o)
	--: is(o, Options)
	--: returns(ClosedWindowHistory)
	-- The last closed one is the last.
	local entries = {} --: is(entries, List(Entry))
	local function is_old(one)
		--: is(one, Entry)
		--: returns(Boolean)
		return o.now_unix_seconds() - one.closed_at > DAYS * 86400
	end
	pcall(function()
		for _, one in ipairs(values.expect_items(o.saved_state)) do
			pcall(function()
				local fields = values.expect_fields(one)
				local state, by = fields.state, fields.as
				local as = nil --: is(as, Optional(String))
				if type(by) == "string" then as = by end
				if state == nil then return end
				local entry = { address = values.expect_text(fields.at), name = values.expect_text(fields.name), requested_viewer_id = as, closed_at = values.expect_number(fields.closed_at), state = state } --: is(entry, Entry)
				if not is_old(entry) then entries[#entries + 1] = entry end
			end)
		end
	end)
	local function drop(is_it)
		--: is(is_it, Function({ Entry }, { Boolean }))
		--: returns()
		for i = #entries, 1, -1 do
			local one = entries[i]
			if one and is_it(one) then table.remove(entries, i) end
		end
	end
	local own = { add_closed_window = function(one)
		drop(is_old)
		entries[#entries + 1] = { address = one.address, name = one.name, requested_viewer_id = one.requested_viewer_id, closed_at = o.now_unix_seconds(), state = one.state }
		if #entries > MOST then table.remove(entries, 1) end
	end, list_entries = function()
		local out = {} --: is(out, List(Entry))
		for i = #entries, 1, -1 do
			local one = entries[i]
			if one and not is_old(one) then out[#out + 1] = one end
		end
		return out
	end, remove_entry = function(entry) drop(function(one) return one == entry end) end, returned = function(at)
		for i = #entries, 1, -1 do
			local one = entries[i]
			if one and one.address == at and not one.requested_viewer_id then
				table.remove(entries, i)
				return
			end
		end
	end, update_moved_addresses = function(after)
		for _, one in ipairs(entries) do
			local now, name = after(one.address)
			if now then one.address, one.name = now, name or one.name end
		end
	end, forget = function(is_gone) drop(function(one) return is_gone(one.address) end) end, serialize_state = function()
		local items = {} --: is(items, List(Json))
		for i, one in ipairs(entries) do
			local fields = { at = one.address, name = one.name, closed_at = one.closed_at, state = one.state } --: is(fields, Map(String, Json))
			if one.requested_viewer_id then fields.as = one.requested_viewer_id end
			items[i] = { discriminator = "object", fields = fields }
		end
		return { discriminator = "list", items = items }
	end } --: is(own, ClosedWindowHistory)
	return own
end

function M.format_elapsed_time(entry, now)
	--: is(entry, Entry); is(now, Number)
	--: returns(String)
	local minutes = math.max(0, math.floor((now - entry.closed_at) / 60))
	if minutes < 1 then return "just now" end
	if minutes < 60 then return minutes .. " min ago" end
	local hours = math.floor(minutes / 60)
	if hours < 48 then return hours .. " h ago" end
	return math.floor(hours / 24) .. " days ago"
end

return M
