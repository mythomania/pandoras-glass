-- Keeping a thing beyond a run, and finding it again: whatever keeps one (a window that is to come back, the shelf, Back and Forward, a property in the store, a text that isn't
-- saved) asks for a key, keeps that and nothing else of where the thing is, and asks later where the thing with that key is. docs/kept.md
--
-- What a key is, and how the thing is found again, is each source's own, behind `Source`; nobody who keeps knows which sources there are.
--
--   keeping.new(sources) -> Keeping. sources: asked in this order; what none of them takes is kept by its address, which is its key
--   Keeping:
--     key(at) -> the key of the thing at this address, which is kept from now on. key_at(at) -> its key if it's kept already, or nil
--     at(key) -> the address where it is by now, as far as is known; of one that has no place any more, the key itself, where nothing is
--     name(key) -> what it was called last, if the source knows; is_missing(key): the source knows that nothing is where it was
--     look(key): the source looks whether it's still where it was, and where it went if not
--     follow(hear) -> stop(). hear(moves): the things with these keys are elsewhere now. from, to: addresses; to nil: it has no place any more
--     hold(keys): these are kept by something that lasts however long nobody asks for them
--     moved(from, to): this program gave what was at the address `from`, with all that is in it, the address `to`. Those who follow aren't told of these
--   Source: the same, each function returning nil (look: false) for what isn't its own
--   keeping.on_disk(kept, path_of, at_of) -> the Source of files and folders on this computer's disks (everything.kept_on_disk). path_of, at_of: everything.disk's
--   keeping.is_key(text): whether a source made it, so it's no address
local kept_on_disk = require("everything.kept_on_disk")
local thing = require("everything.thing")

local M = {}

--: Move = { key = String, from = String, to = Optional(String) }
--: Hear = Function({ List(Move) }, {})
--: Source = {
--:   key = Function({ String }, { Optional(String) }),
--:   key_at = Function({ String }, { Optional(String) }),
--:   at = Function({ String }, { Optional(String) }),
--:   name = Function({ String }, { Optional(String) }),
--:   is_missing = Function({ String }, { Boolean }),
--:   look = Function({ String }, { Boolean }),
--:   follow = Function({ Hear }, { Function({}, {}) }),
--:   moved = Function({ String, String }, {}),
--:   hold = Function({ List(String) }, {}),
--: }
--: Keeping = {
--:   key = Function({ String }, { String }),
--:   key_at = Function({ String }, { Optional(String) }),
--:   at = Function({ String }, { String }),
--:   name = Function({ String }, { Optional(String) }),
--:   is_missing = Function({ String }, { Boolean }),
--:   look = Function({ String }, {}),
--:   follow = Function({ Hear }, { Function({}, {}) }),
--:   moved = Function({ String, String }, {}),
--:   hold = Function({ List(String) }, {}),
--: }

function M.is_key(text)
	--: is(text, String)
	return text:sub(1, #kept_on_disk.PREFIX) == kept_on_disk.PREFIX
end
--: is_function(M.is_key, { String }, { Boolean })

function M.on_disk(kept, path_of, at_of)
	--: is(kept, kept_on_disk.Kept); is(path_of, Function({ String }, { Optional(String) })); is(at_of, Function({ String }, { String }))
	local own = { key = function(at)
		local path = path_of(thing.place(at))
		return path and kept.key_for(path) or nil
	end, key_at = function(at)
		local path = path_of(thing.place(at))
		return path and kept.key_at(path) or nil
	end, at = function(key)
		if not M.is_key(key) then return nil end
		local path = kept.path_of(key)
		return path and at_of(path) or key
	end, name = kept.name_of, is_missing = function(key) return M.is_key(key) and (kept.is_missing(key) or kept.path_of(key) == nil) end, look = function(key)
		if not M.is_key(key) then return false end
		kept.look(key)
		return true
	end, follow = function(hear)
		return kept.follow(function(moves)
			local all = {} --: is(all, List(Move))
			for i, one in ipairs(moves) do
				local to = one.to
				all[i] = { key = one.key, from = at_of(one.from), to = to and at_of(to) or nil }
			end
			hear(all)
		end)
	end, moved = function(from, to)
		local before, now = path_of(thing.place(from)), path_of(thing.place(to))
		if before and now then kept.moved(before, now) end
	end, hold = kept.hold } --: is(own, Source)
	return own
end
--: is_function(M.on_disk, { kept_on_disk.Kept, Function({ String }, { Optional(String) }), Function({ String }, { String }) }, { Source })

function M.new(sources)
	--: is(sources, List(Source))
	local own = { key = function(at)
		for _, one in ipairs(sources) do
			local key = one.key(at)
			if key then return key end
		end
		return thing.place(at)
	end, key_at = function(at)
		for _, one in ipairs(sources) do
			local key = one.key_at(at)
			if key then return key end
		end
		return nil
	end, at = function(key)
		for _, one in ipairs(sources) do
			local at = one.at(key)
			if at then return at end
		end
		return key
	end, name = function(key)
		for _, one in ipairs(sources) do
			local name = one.name(key)
			if name then return name end
		end
		return nil
	end, is_missing = function(key)
		for _, one in ipairs(sources) do if one.is_missing(key) then return true end end
		return false
	end, look = function(key)
		for _, one in ipairs(sources) do if one.look(key) then return end end
	end, follow = function(hear)
		local stops = {} --: is(stops, List(Function({}, {})))
		for i, one in ipairs(sources) do stops[i] = one.follow(hear) end
		return function() for _, stop in ipairs(stops) do stop() end end
	end, moved = function(from, to) for _, one in ipairs(sources) do one.moved(from, to) end end, hold = function(keys) for _, one in ipairs(sources) do one.hold(keys) end end } --: is(own, Keeping)
	return own
end
--: is_function(M.new, { List(Source) }, { Keeping })

return M
