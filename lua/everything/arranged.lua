-- Which of the things in a list are shown, and in which order, kept as they change: what changed is filed anew, the others aren't looked at. It draws nothing and knows no kind of thing.
--
--   arranged.new() -> Arranged
--   Contents: what there is, by key. keys: all of them, in no order. mark(key): another text once anything about it is different; nil: it isn't there
--   Filing: how it's shown. before: as things.ordered has it. filed_of(key): what it's ordered by. fits(key): whether the filter lets it through
--   Arranged:
--     show(contents, filing): another order or filter, or the first one: all of it is sorted, O(n log n)
--     came(contents): the same list, as it is now: every key is compared by its mark, and what differs is filed again, O(n + k log n) for k of them
--     changed(keys): the same for a list that says what changed: these are different, new or gone. O(k log n)
--     hold(key, filed): one more that is shown, though it isn't in the contents and whatever the filter says, such as what is dragged over it; nil: none
--     count(), key_at(index), has(key): of what is shown. total(): of what there is
--     index_of(key) -> its index and true; or, for one that isn't shown, where it was among those that still are, and false
--     stays(key) -> as ui.control's Source has it: after came or changed, for a key that is somewhere else now, the next one after its old place that didn't move; after show, nothing
--       stays in place
--   Each call costs O(log n) unless it says otherwise.
local ordered = require("things.ordered")

local M = {}

--: Contents = {
--:   keys = Function({}, { List(String) }),
--:   mark = Function({ String }, { Optional(String) }),
--: }
--: Filing = {
--:   before = ordered.Before,
--:   filed_of = Function({ String }, { ordered.Filed }),
--:   fits = Function({ String }, { Boolean }),
--: }
--: Arranged = {
--:   show = Function({ Contents, Filing }, {}),
--:   came = Function({ Contents }, {}),
--:   changed = Function({ List(String) }, {}),
--:   hold = Function({ Optional(String), Optional(ordered.Filed) }, {}),
--:   count = Function({}, { Number }),
--:   total = Function({}, { Number }),
--:   key_at = Function({ Number }, { Optional(String) }),
--:   has = Function({ String }, { Boolean }),
--:   index_of = Function({ String }, { Number, Boolean }),
--:   stays = Function({ String }, { Optional(String), Boolean }),
--: }

local NOTHING = { keys = function() return {} end, mark = function() return nil end } --: is(NOTHING, Contents)
local function never() return false end
--: is(never, ordered.Before)

function M.new()
	local contents, filing = NOTHING, nil --: is(contents, Contents); is(filing, Optional(Filing))
	local order = ordered.new(never)
	-- marks: of everything there is, as it was when it was last filed. total: how many those are.
	local marks, total = {}, 0 --: is(marks, Map(String, String)); is(total, Number)
	local held = nil --: is(held, Optional(String))
	-- Since the last came or changed: was: what those that are different were filed under, if they were shown. moved: those that are different.
	-- After show: spots: where those that aren't shown any more were among the others.
	local was, moved, spots, is_new = {}, {}, {}, true
	--: is(was, Map(String, ordered.Filed)); is(moved, Set(String)); is(spots, Map(String, Number))

	local function file(key)
		--: is(key, String)
		local now = filing
		if not now or key == held then return end
		local mark, old = contents.mark(key), order.filed(key)
		if old then was[key] = old end
		moved[key] = true
		if mark and not marks[key] then total = total + 1 elseif not mark and marks[key] then total = total - 1 end
		marks[key] = mark
		if mark and now.fits(key) then order.put(key, now.filed_of(key)) else order.take(key) end
	end
	--: is_function(file, { String }, {})
	local function begin()
		was, moved, spots, is_new = {}, {}, {}, false
	end

	local own = { show = function(new, how)
		local old, old_count = order, order.count()
		contents, filing, order = new, how, ordered.new(how.before)
		marks, total = {}, 0
		local keys = {} --: is(keys, List(String))
		for _, key in ipairs(new.keys()) do
			local mark = new.mark(key)
			if not mark or marks[key] or key == held then continue end
			marks[key], total = mark, total + 1
			if how.fits(key) then keys[#keys + 1] = key end
		end
		order.fill(keys, how.filed_of)
		local now_held, filed = held, held and old.filed(held)
		if now_held and filed then order.put(now_held, filed) end
		was, moved, spots, is_new = {}, {}, {}, true
		local next_ = order.count() + 1
		for i = old_count, 1, -1 do
			local key = old.key_at(i) or ""
			local now = order.index_of(key)
			if now then next_ = now else spots[key] = next_ end
		end
	end, came = function(new)
		begin()
		local before = contents
		contents = new
		local seen = {} --: is(seen, Set(String))
		for _, key in ipairs(new.keys()) do
			seen[key] = true
			if marks[key] ~= new.mark(key) then file(key) end
		end
		for _, key in ipairs(before.keys()) do if not seen[key] and marks[key] then file(key) end end
	end, changed = function(keys)
		begin()
		for _, key in ipairs(keys) do file(key) end
	end, hold = function(key, filed)
		local old = held
		if old then order.take(old) end
		held = key
		if key and filed then order.put(key, filed) end
	end, count = function() return order.count() end, total = function() return total end, key_at = function(index) return order.key_at(index) end, has = function(key) return order.filed(key) ~= nil end,
		index_of = function(key)
			local at = order.index_of(key)
			if at then return at, true end
			local filed = was[key]
			if filed then return order.place_of(filed, key), false end
			return math.min(spots[key] or 1, order.count() + 1), false
		end, stays = function(key)
			if is_new then return nil, true end
			local filed = was[key]
			if not filed or not marks[key] then return nil, false end
			local at = order.place_of(filed, key)
			while true do
				local next_ = order.key_at(at)
				if not next_ or not moved[next_] then return next_, false end
				at = at + 1
			end
		end } --: is(own, Arranged)
	return own
end
--: is_function(M.new, {}, { Arranged })

return M
