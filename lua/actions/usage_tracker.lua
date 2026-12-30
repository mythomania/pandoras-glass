-- Estimates how much the user uses each action in a context. Recent uses count more. Based on ~/git/interact, packages/actions, which gives
-- the reasons.
local M = {}

--: ActionUsage = { weight = Number, last_use_clock = Number }
--: ContextUsage = { clock = Number, usage_by_action_id = Map(String, ActionUsage) }
--: UsageByContext = Map(String, ContextUsage)
-- contexts: From the most specific to the most general, such as this object, its type, and everything.
-- record_use(contexts, id, weight): Counts a use in each context. weight: Default 1.
-- estimate_usage_share(contexts, id): Returns the action's share of the uses in the first context, from 0 to 1. The fewer uses that context
--   has, the more the result depends on the share in the next one.
--: UsageTracker = { record_use = Function({ List(String), String, Optional(Number) }, {}), estimate_usage_share = Function({ List(String), String }, { Number }) }

-- HALF_LIFE_USES: After this many uses in a context, an earlier use counts half.
-- PRIOR_STRENGTH: The share in the next context counts as much as this many uses.
local HALF_LIFE_USES, PRIOR_STRENGTH = 50, 2

-- usage_by_context: The saved state, initially {}. It's modified in place. on_changed(): Called when it has to be saved.
function M.create_usage_tracker(usage_by_context, on_changed)
	--: is(usage_by_context, UsageByContext)
	--: is(on_changed, Function({}, {}))
	--: returns(UsageTracker)
	local function get_decayed_weight(context, id)
		--: is(context, Optional(ContextUsage))
		--: is(id, String)
		--: returns(Number)
		local action_usage = context and context.usage_by_action_id[id]
		if not context or not action_usage then return 0 end
		return action_usage.weight * 2 ^ ((action_usage.last_use_clock - context.clock) / HALF_LIFE_USES)
	end
	return {
		record_use = function(contexts, id, weight)
			for _, context_name in ipairs(contexts) do
				local context = usage_by_context[context_name] or { clock = 0, usage_by_action_id = {} }
				--: is(context, ContextUsage)
				local previous_weight = get_decayed_weight(context, id)
				context.clock = context.clock + 1
				local updated_usage = { last_use_clock = context.clock, weight = previous_weight * 2 ^ (-1 / HALF_LIFE_USES) + (weight or 1) } --: is(updated_usage, ActionUsage)
				context.usage_by_action_id[id] = updated_usage
				usage_by_context[context_name] = context
			end
			on_changed()
		end,
		estimate_usage_share = function(contexts, id)
			local usage_share = 0
			for index = #contexts, 1, -1 do
				local context, total_weight = usage_by_context[contexts[index] or ""], 0
				for other_id in pairs(context and context.usage_by_action_id or {}) do total_weight = total_weight + get_decayed_weight(context, other_id) end
				usage_share = (get_decayed_weight(context, id) + PRIOR_STRENGTH * usage_share) / (total_weight + PRIOR_STRENGTH)
			end
			return usage_share
		end,
	}
end

return M
