-- The windows that people closed, so that they can be opened again as they were. Windows that end with the program aren't here: those come back at the start.
--
--   recently_closed.new({ saved, unix_time }) -> Closed. saved: an earlier out(), or nil
--     add(entry): a window was closed. state: the window's out(), as a start gets it. as: the Way that was asked for, if it was one
--     all() -> the entries, the last closed one first
--     take(entry): it's open again. returned(at): the thing there was opened by itself, with the state that its last closed window left, so that one is back
--     moved(after): after(at) -> the thing's new address and name, or nil if it hasn't moved. forget(is_gone): is_gone(at): the thing there was permanently deleted
--     out() -> JSON
--   At most MOST windows are kept, for DAYS at most. The unsaved changes in them don't depend on that (everything.written).
--   recently_closed.since(entry, now) -> when it was closed, in words
local json = require("web.json")
local values = require("web.values")

local M = {}

--: local Json = json.Json
--: Entry = { at = String, name = String, as = Optional(String), closed_at = Number, state = Json }
-- For the action that opens the last closed one again.
--: Last = { name = String, run = Function({}, {}) }
--: Options = { saved = Optional(Json), unix_time = Function({}, { Number }) }
--: Closed = { add = Function({ { at = String, name = String, as = Optional(String), state = Json } }, {}), all = Function({}, { List(Entry) }), take = Function({ Entry }, {}), returned = Function({ String }, {}), moved = Function({ Function({ String }, { Optional(String), Optional(String) }) }, {}), forget = Function({ Function({ String }, { Boolean }) }, {}), out = Function({}, { Json }) }

-- As browsers have it, and as long as everything.written keeps the state of a closed view.
local MOST, DAYS = 25, 60

function M.new(o)
	--: is(o, Options)
	-- The last closed one is the last.
	local entries = {} --: is(entries, List(Entry))
	local function is_old(one)
		--: is(one, Entry)
		return o.unix_time() - one.closed_at > DAYS * 86400
	end
	--: is_function(is_old, { Entry }, { Boolean })
	attempt(function()
		for _, one in ipairs(values.items(o.saved)) do
			attempt(function()
				local fields = values.fields(one)
				local state, by = fields.state, fields.as
				local as = nil --: is(as, Optional(String))
				if type(by) == "string" then as = by end
				if state == nil then return true end
				local entry = { at = values.text(fields.at), name = values.text(fields.name), as = as, closed_at = values.number(fields.closed_at), state = state } --: is(entry, Entry)
				if not is_old(entry) then entries[#entries + 1] = entry end
				return true
			end)
		end
		return true
	end)
	local function drop(is_it)
		--: is(is_it, Function({ Entry }, { Boolean }))
		for i = #entries, 1, -1 do
			local one = entries[i]
			if one and is_it(one) then table.remove(entries, i) end
		end
	end
	--: is_function(drop, { Function({ Entry }, { Boolean }) }, {})
	local own = { add = function(one)
		drop(is_old)
		entries[#entries + 1] = { at = one.at, name = one.name, as = one.as, closed_at = o.unix_time(), state = one.state }
		if #entries > MOST then table.remove(entries, 1) end
	end, all = function()
		local out = {} --: is(out, List(Entry))
		for i = #entries, 1, -1 do
			local one = entries[i]
			if one and not is_old(one) then out[#out + 1] = one end
		end
		return out
	end, take = function(entry) drop(function(one) return one == entry end) end, returned = function(at)
		for i = #entries, 1, -1 do
			local one = entries[i]
			if one and one.at == at and not one.as then
				table.remove(entries, i)
				return
			end
		end
	end, moved = function(after)
		for _, one in ipairs(entries) do
			local now, name = after(one.at)
			if now then one.at, one.name = now, name or one.name end
		end
	end, forget = function(is_gone) drop(function(one) return is_gone(one.at) end) end, out = function()
		local items = {} --: is(items, List(Json))
		for i, one in ipairs(entries) do
			local fields = { at = one.at, name = one.name, closed_at = one.closed_at, state = one.state } --: is(fields, Map(String, Json))
			if one.as then fields.as = one.as end
			items[i] = { is = "object", fields = fields }
		end
		return { is = "list", items = items }
	end } --: is(own, Closed)
	return own
end

function M.since(entry, now)
	--: is(entry, Entry); is(now, Number)
	local minutes = math.max(0, math.floor((now - entry.closed_at) / 60))
	if minutes < 1 then return "just now" end
	if minutes < 60 then return minutes .. " min ago" end
	local hours = math.floor(minutes / 60)
	if hours < 48 then return hours .. " h ago" end
	return math.floor(hours / 24) .. " days ago"
end
--: is_function(M.since, { Entry, Number }, { String })

return M
