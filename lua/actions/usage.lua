-- How much a person uses each action, by context, with recent use outweighing old. From ~/git/interact, packages/actions, which has the reasons.
--
--   usage.new(state, changed) -> Usage. state: plain data that is kept, {} at first; changed(): it's to be kept
--     use(contexts, id, weight): counts it in each; weight: nil for 1. score(contexts, id): its share of use in the first context, from 0 to 1, drawn toward that in the next by how little the
--     first has seen
--   contexts: from the most specific to the most general, such as this thing, its type and everywhere
local M = {}

--: ActionUsage = { weight = Number, last_use_clock = Number }
--: ContextUsage = { clock = Number, usage_by_action_id = Map(String, ActionUsage) }
--: UsageByContext = Map(String, ContextUsage)
--: UsageTracker = { record_use = Function({ List(String), String, Optional(Number) }, {}), estimate_usage_share = Function({ List(String), String }, { Number }) }

-- After so many uses in a context an old one weighs half; so many a context has to see before its own count outweighs the next one's.
local HALF_LIFE_USES, PRIOR_STRENGTH = 50, 2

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
