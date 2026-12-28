-- Keepers that hold things by their keys (everything.keeping) and are asked by where the things are: each of these takes a keeper that knows nothing of places, and gives the
-- same keeper to those who ask with an address or a path. So what is kept stays with a thing that another program moved, and nobody tells the keeper of a move. docs/kept.md
--
--   kept_places.written(raw, keeping, at_of, path_of) -> an everything.written Written_ that is asked by path, or by address for what has no path (everything.program's key_of)
--   kept_places.visits(raw, keeping) -> an everything.visits Visits, asked and answering by address
--   kept_places.in_store(raw, keeping, hold) -> a finding.settable_in_store InStore, asked and answering by address. What `raw` has under an address that a source of
--     `keeping` takes is put under its key the first time everything is listed. hold(keys): these have properties, once they're known
local keepings = require("everything.keeping")
local settable = require("finding.settable")
local settable_in_store = require("finding.settable_in_store")
local visits = require("everything.visits")
local written = require("everything.written")

local M = {}

function M.written(raw, keeping, at_of, path_of)
	--: is(raw, written.Written_); is(keeping, keepings.Keeping); is(at_of, Function({ String }, { String })); is(path_of, Function({ String }, { Optional(String) }))
	local function key(place)
		--: is(place, String)
		return place:sub(1, 1) == "/" and keeping.key(at_of(place)) or place
	end
	--: is_function(key, { String }, { String })
	local function place(kept)
		--: is(kept, String)
		local at = keeping.at(kept)
		return path_of(at) or at
	end
	--: is_function(place, { String }, { String })
	-- What an earlier version kept by path.
	raw.moved(function(kept)
		local now = key(kept)
		return now ~= kept and now or nil
	end)
	-- Unsaved texts stay however long ago they were written.
	keeping.hold(raw.unsaved())
	local own = { stands = function(at, how, is_unsaved) raw.stands(key(at), how, is_unsaved) end, took = function(at) raw.took(key(at)) end, left = function(at, how, is_unsaved, is_wanted) raw.left(key(at), how, is_unsaved, is_wanted) end,
		forget = function(is_gone) raw.forget(function(kept) return is_gone(place(kept)) end) end, unsaved = function()
			local out = {} --: is(out, List(String))
			for i, kept in ipairs(raw.unsaved()) do out[i] = place(kept) end
			return out
		end, is_unsaved = function(at) return raw.is_unsaved(key(at)) end, texts = function(at) return raw.texts(key(at)) end, heard = function(at, name, how, edit, field) raw.heard(key(at), name, how, edit, field) end,
		adopt = function(at, name, saved) raw.adopt(key(at), name, saved) end, before = function(at) return raw.before(key(at)) end, closed = function(at, how, is_unsaved, is_wanted) raw.closed(key(at), how, is_unsaved, is_wanted) end,
		settle = raw.settle, moved = function(after)
			raw.moved(function(kept)
				local now = after(place(kept))
				return now and key(now) or nil
			end)
		end, out = raw.out } --: is(own, written.Written_)
	return own
end
--: is_function(M.written, { written.Written_, keepings.Keeping, Function({ String }, { String }), Function({ String }, { Optional(String) }) }, { written.Written_ })

function M.visits(raw, keeping)
	--: is(raw, visits.Visits); is(keeping, keepings.Keeping)
	local function kept(entry)
		--: is(entry, visits.Entry)
		local out = { at = keeping.key(entry.at), name = entry.name, view = entry.view, kept = entry.kept, steps = entry.steps, w = entry.w, h = entry.h, place = entry.place } --: is(out, visits.Entry)
		return out
	end
	--: is_function(kept, { visits.Entry }, { visits.Entry })
	local own = { left = function(entry) raw.left(kept(entry)) end, next = function(is_forth)
		local entry = raw.next(is_forth)
		if not entry then return nil end
		keeping.look(entry.at)
		local out = { at = keeping.at(entry.at), name = entry.name, view = entry.view, kept = entry.kept, steps = entry.steps, w = entry.w, h = entry.h, place = entry.place } --: is(out, visits.Entry)
		return out
	end, went = function(is_forth, entry) raw.went(is_forth, kept(entry)) end, drop = raw.drop, moved = function(after)
		raw.moved(function(key)
			local now, name = after(keeping.at(key))
			if now then return keeping.key(now), name end
			return nil, nil
		end)
	end, out = raw.out } --: is(own, visits.Visits)
	return own
end
--: is_function(M.visits, { visits.Visits, keepings.Keeping }, { visits.Visits })

function M.in_store(raw, keeping, hold)
	--: is(raw, settable_in_store.InStore); is(keeping, keepings.Keeping); is(hold, Function({ List(String) }, {}))
	-- For reading: nothing is kept anew by being asked about.
	local function known(at)
		--: is(at, String)
		return keeping.key_at(at) or at
	end
	--: is_function(known, { String }, { String })
	local own = { of = function(at)
		local out = { list = function(told) return raw.of(known(at)).list(told) end, set = function(property, told) return raw.of(keeping.key(at)).set(property, told) end,
			add_another = function(property, told) return raw.of(keeping.key(at)).add_another(property, told) end, remove = function(property, told) return raw.of(known(at)).remove(property, told) end } --: is(out, settable.Settable)
		return out
	end, list_all = function(told)
		raw.list_all(function(all)
			local moves, keys = {}, {} --: is(moves, List(settable_in_store.Move)); is(keys, List(String))
			for _, one in ipairs(all) do
				local key = keepings.is_key(one.key) and one.key or keeping.key(one.key)
				if key ~= one.key then moves[#moves + 1] = { from = one.key, to = key } end
				if keepings.is_key(key) then keys[#keys + 1] = key end
			end
			hold(keys)
			local function tell()
				local out = {} --: is(out, List(settable_in_store.Held))
				for i, one in ipairs(all) do out[i] = { key = keeping.at(keepings.is_key(one.key) and one.key or keeping.key(one.key)), properties = one.properties } end
				told(out)
			end
			--: is_function(tell, {}, {})
			if #moves == 0 then return tell() end
			raw.carry(moves, "Keep properties by what a thing is, not where it is", function() tell() end)
		end)
	end, held = function(at) return raw.held(known(at)) end, put_all = function(all, says, with, told)
		local out = {} --: is(out, List(settable_in_store.Held))
		for i, one in ipairs(all) do out[i] = { key = #one.properties > 0 and keeping.key(one.key) or known(one.key), properties = one.properties } end
		return raw.put_all(out, says, with, told)
	end, carry = function(moves, says, told)
		local out = {} --: is(out, List(settable_in_store.Move))
		for i, one in ipairs(moves) do out[i] = { from = known(one.from), to = keeping.key(one.to) } end
		return raw.carry(out, says, told)
	end, follow = function(hear)
		local stop = raw.follow(function(keys)
			local out = {} --: is(out, List(String))
			for i, key in ipairs(keys) do out[i] = keeping.at(key) end
			hear(out)
		end)
		-- A thing that is elsewhere has its properties there now, and where it was has none.
		local stop_moves = keeping.follow(function(moves)
			local out = {} --: is(out, List(String))
			for _, one in ipairs(moves) do
				out[#out + 1] = one.from
				out[#out + 1] = one.to
			end
			hear(out)
		end)
		return function()
			stop()
			stop_moves()
		end
	end, note_used = raw.note_used, recent = raw.recent } --: is(own, settable_in_store.InStore)
	return own
end
--: is_function(M.in_store, { settable_in_store.InStore, keepings.Keeping, Function({ List(String) }, {}) }, { settable_in_store.InStore })

return M
