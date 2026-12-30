-- Which action is in which slot of a marking menu: set by hand at first, then by use, one slot at a time and seldom, as directions are learned. From ~/git/interact, packages/actions
-- (adaptiveSlots), which has the reasons.
--
--   slots.new({ count, usage, state, changed }) -> Slots. state: plain data that is kept, {} at first; changed(): it's to be kept
--     arrange(contexts, available, initial) -> by slot, from 1 on: the action there, or nil. The slots are those of the first context. One that can't be done now leaves its slot empty.
--       initial: by slot: what a context begins with. If that is another than it was, it holds again, unless the person has placed something in that context
--       is_apart(id), an option: this one only gets a slot by place(). group(id), an option: of those with the same group, one slot is enough: one that can be done takes the slot of one that can't
--     place(context, id, slot): where the person wants it; it stays there, and what was there gets its old slot
local usages = require("actions.usage")

local M = {}

-- began: the initial slots that these come from, as text; nil: from before that was kept.
--: Own = { ids = Map(Number, String), user_placed_action_ids = Set(String), serialized_initial_slots = Optional(String) }
--: State = Map(String, Own)
--: Options = { is_manual_placement_only = Function({ String }, { Boolean }), group = Function({ String }, { Optional(String) }), count = Number, usage = usages.Usage, state = State, on_slots_changed = Function({}, {}) }
--: Slots = { arrange = Function({ List(String), List(String), Map(Number, String) }, { Map(Number, String) }), place_action = Function({ String, String, Number }, {}) }

-- So many times as much one is used before it takes another's slot; with so many uses' weight those set by hand begin.
local RATIO, PRIOR = 2, 5

function M.new(o)
	--: is(o, Options)
	--: returns(Slots)
	local count, usage, state = o.count, o.usage, o.state
	local function own_of(context, initial)
		--: is(context, String)
		--: is(initial, Map(Number, String))
		--: returns(Own)
		local own, said = state[context], {} --: is(said, List(String))
		for slot = 1, count do said[slot] = initial[slot] or "" end
		local began = table.concat(said, " ")
		if own and own.serialized_initial_slots == began then return own end
		if own and next(own.user_placed_action_ids) then
			own.serialized_initial_slots = began
			o.on_slots_changed()
			return own
		end
		local new = { ids = {}, user_placed_action_ids = {}, serialized_initial_slots = began } --: is(new, Own)
		for slot = 1, count do
			local id = initial[slot]
			if id then
				new.ids[slot] = id
				if not own then usage.record_use({ context }, id, PRIOR) end
			end
		end
		state[context] = new
		o.on_slots_changed()
		return new
	end
	return {
		arrange = function(contexts, available, initial)
			local context, out = contexts[1], {}
			--: is(out, Map(Number, String))
			if not context then return out end
			local own, there, offered, waiting = own_of(context, initial), {}, {}, {}
			--: is(there, Set(String)); is(offered, Set(String)); is(waiting, List(String))
			local has_slot = {} --: is(has_slot, Set(String))
			for slot = 1, count do
				local id = own.ids[slot]
				local group = id and o.group(id)
				there[id or ""] = true
				if group then has_slot[group] = true end
			end
			for _, id in ipairs(available) do
				offered[id] = true
				local group = o.group(id)
				if not there[id] and not o.is_manual_placement_only(id) and not (group and has_slot[group]) then
					waiting[#waiting + 1] = id
					if group then has_slot[group] = true end
				end
			end
			local place = {} --: is(place, Map(String, Number))
			for i, id in ipairs(waiting) do place[id] = i end
			table.sort(waiting, function(a, b)
				local one, other = usage.score(contexts, a), usage.score(contexts, b)
				if one ~= other then return one > other end
				return (place[a] or 0) < (place[b] or 0)
			end)
			local is_other = false
			for slot = 1, count do
				if not own.ids[slot] and waiting[1] then own.ids[slot], is_other = table.remove(waiting, 1), true end
			end
			for _, best in ipairs(waiting) do
				local weakest, least = nil, math.huge
				--: is(weakest, Optional(Number)); is(least, Number)
				for slot = 1, count do
					local id = own.ids[slot]
					local score = id and not own.user_placed_action_ids[id] and usage.score(contexts, id) or math.huge
					if score < least then weakest, least = slot, score end
				end
				if not weakest or usage.score(contexts, best) <= RATIO * least then break end
				own.ids[weakest], is_other = best, true
			end
			if is_other then o.on_slots_changed() end
			for slot = 1, count do
				local id = own.ids[slot]
				if id and offered[id] then out[slot], offered[id] = id, nil end
			end
			for slot = 1, count do
				local id = own.ids[slot]
				local group = id and not out[slot] and o.group(id)
				if not group then continue end
				for _, other in ipairs(available) do
					if offered[other] and o.group(other) == group then
						out[slot], offered[other] = other, nil
						break
					end
				end
			end
			return out
		end,
		place_action = function(context, id, slot)
			local own, from = state[context], nil
			--: is(from, Optional(Number))
			if not own then return end
			local group = o.group(id)
			for i = 1, count do
				local there = own.ids[i]
				if group and there and o.group(there) == group then from = i end
			end
			for i = 1, count do if own.ids[i] == id then from = i end end
			if from then own.ids[from] = own.ids[slot] end
			own.ids[slot], own.user_placed_action_ids[id] = id, true
			o.on_slots_changed()
		end,
	}
end

return M
