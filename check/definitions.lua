-- Definitions of functions in one block, which can use each other in any order. The body of one is only checked when
-- something uses it or at the end of the block, so it knows those further down; code that runs before one of them is there
-- finds that out by using it. Those that use each other in a circle are one group with one `let rec`, and get their
-- schemes together: the dependency analysis of the Haskell 98 report, 4.5.1, by Tarjan's algorithm.
--
-- definitions(state, types) -> { use }
--   use(definition) -> its type: the scheme, or inside of its own group the one type that it has there
--   definition = { block, level, walk, finish, complete }
--     block: a table for the block it is in, with `open` = {}: those that are checked, but whose group isn't yet
--     level: of the block. walk(inner) -> the type of the body, checked at the level above; inner: what it is inside
--     finish(scheme) -> what `use` gives from then on
--     complete(): it is done, with all that were checked since `walk` began
local deep = require("deep")

return function(state, types)
	-- Those being checked now, each because the one before it uses it. low: the first of its group in this list
	local stack = {}

	local check = deep(function(definition)
		local index, open = #stack + 1, definition.block.open
		definition.low = index
		definition.inner = types.var(definition.level + 1)
		stack[index] = definition
		definition.body = definition.walk(definition.inner)
		stack[index] = nil
		open[#open + 1] = definition
		local group, bodies = {}, {}
		for position = #open, 1, -1 do
			local one = open[position]
			if one.low >= index then
				if definition.low < index then
					one.low = definition.low
				else
					group[#group + 1], bodies[#bodies + 1] = one, one.body
					table.remove(open, position)
				end
			end
		end
		for position, scheme in ipairs(types.generalize(bodies, definition.level)) do
			group[position].scheme = scheme
		end
		for _, one in ipairs(group) do
			one.scheme = one.finish(one.scheme) or one.scheme
		end
		if definition.low == index then
			definition.complete()
		end
	end)

	local function use(definition)
		if not definition.low then
			check(definition)
		end
		if definition.scheme then
			return definition.scheme
		end
		for index = definition.low, #stack do
			if stack[index].block == definition.block then
				stack[index].low = math.min(stack[index].low, definition.low)
			else
				-- Only those of one block get their schemes together, so what the others share with it can't be generic.
				types.adjust(definition.inner, stack[index].level)
			end
		end
		return definition.inner
	end

	return { use = use }
end
