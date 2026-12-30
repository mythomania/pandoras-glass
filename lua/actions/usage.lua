-- How much a person uses each action, by context, with recent use outweighing old. From ~/git/interact, packages/actions, which has the reasons.
--
--   usage.new(state, changed) -> Usage. state: plain data that is kept, {} at first; changed(): it's to be kept
--     use(contexts, id, weight): counts it in each; weight: nil for 1. score(contexts, id): its share of use in the first context, from 0 to 1, drawn toward that in the next by how little the
--     first has seen
--   contexts: from the most specific to the most general, such as this thing, its type and everywhere
local M = {}

--: ActionUsage = { weight = Number, last_use_clock = Number }
--: Context = { clock = Number, usage_by_action_id = Map(String, ActionUsage) }
--: State = Map(String, Context)
--: Usage = { record_use = Function({ List(String), String, Optional(Number) }, {}), score = Function({ List(String), String }, { Number }) }

-- After so many uses in a context an old one weighs half; so many a context has to see before its own count outweighs the next one's.
local HALF_LIFE, STRENGTH = 50, 2

function M.new(state, changed)
	--: is(state, State)
	--: is(changed, Function({}, {}))
	--: returns(Usage)
	local function weight_in(context, id)
		--: is(context, Optional(Context))
		--: is(id, String)
		--: returns(Number)
		local use = context and context.usage_by_action_id[id]
		if not context or not use then return 0 end
		return use.weight * 2 ^ ((use.last_use_clock - context.clock) / HALF_LIFE)
	end
	return {
		record_use = function(contexts, id, weight)
			for _, name in ipairs(contexts) do
				local context = state[name] or { clock = 0, usage_by_action_id = {} }
				--: is(context, Context)
				local before = weight_in(context, id)
				context.clock = context.clock + 1
				local now = { last_use_clock = context.clock, weight = before * 2 ^ (-1 / HALF_LIFE) + (weight or 1) } --: is(now, ActionUsage)
				context.usage_by_action_id[id] = now
				state[name] = context
			end
			changed()
		end,
		score = function(contexts, id)
			local estimate = 0
			for i = #contexts, 1, -1 do
				local context, total = state[contexts[i] or ""], 0
				for each in pairs(context and context.usage_by_action_id or {}) do total = total + weight_in(context, each) end
				estimate = (weight_in(context, id) + STRENGTH * estimate) / (total + STRENGTH)
			end
			return estimate
		end,
	}
end

return M
