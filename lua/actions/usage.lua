-- How much a person uses each action, by context, with recent use outweighing old. From ~/git/interact, packages/actions, which has the reasons.
--
--   usage.new(state, changed) -> Usage. state: plain data that is kept, {} at first; changed(): it's to be kept
--     use(contexts, id, weight): counts it in each; weight: nil for 1. score(contexts, id): its share of use in the first context, from 0 to 1, drawn toward that in the next by how little the
--     first has seen
--   contexts: from the most specific to the most general, such as this thing, its type and everywhere
local M = {}

--: Use = { weight = Number, at = Number }
--: Context = { clock = Number, uses = Map(String, Use) }
--: State = Map(String, Context)
--: Usage = { use = Function({ List(String), String, Optional(Number) }, {}), score = Function({ List(String), String }, { Number }) }

-- After so many uses in a context an old one weighs half; so many a context has to see before its own count outweighs the next one's.
local HALF_LIFE, STRENGTH = 50, 2

function M.new(state, changed)
	--: is(state, State)
	--: is(changed, Function({}, {}))
	local function weight_in(context, id)
		--: is(context, Optional(Context))
		--: is(id, String)
		local use = context and context.uses[id]
		if not context or not use then return 0 end
		return use.weight * 2 ^ ((use.at - context.clock) / HALF_LIFE)
	end
	--: is_function(weight_in, { Optional(Context), String }, { Number })
	return {
		use = function(contexts, id, weight)
			for _, name in ipairs(contexts) do
				local context = state[name] or { clock = 0, uses = {} }
				--: is(context, Context)
				state[name] = context
				local before = weight_in(context, id)
				context.clock = context.clock + 1
				local now = { at = context.clock, weight = before * 2 ^ (-1 / HALF_LIFE) + (weight or 1) } --: is(now, Use)
				context.uses[id] = now
			end
			changed()
		end,
		score = function(contexts, id)
			local estimate = 0
			for i = #contexts, 1, -1 do
				local context, total = state[contexts[i] or ""], 0
				for each in pairs(context and context.uses or {}) do total = total + weight_in(context, each) end
				estimate = (weight_in(context, id) + STRENGTH * estimate) / (total + STRENGTH)
			end
			return estimate
		end,
	}
end
--: is_function(M.new, { State, Function({}, {}) }, { Usage })

return M
