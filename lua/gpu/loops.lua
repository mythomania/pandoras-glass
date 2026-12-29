-- Whether a compiled shader ends whatever it is given, which Vulkan demands
-- (VUID-vkCmdDraw-None-07288) and no driver checks. No program can say that
-- of all shaders, but this one says it of those whose loops all look like
--
--   for (int i = 0; i < 16; i++)
--
-- with numbers written into them, up to MOST, and refuses the others. They may
-- have `break` and `continue`, but nothing else may change i.
--
--   endless(words) -> nil, or why it might not end. words: those of the
--     SPIR-V, a List, from the first
--
-- What makes this enough: blocks come after those that they can only be
-- reached through, so whatever runs again has a branch to an earlier block.
-- https://registry.khronos.org/SPIR-V/specs/unified1/SPIRV.html, section 2.16
local MOST = 256

local CONSTANT, FUNCTION, FUNCTION_END, CALL, VARIABLE, LOAD, STORE, ADD, UNSIGNED_LESS, SIGNED_LESS = 43, 54, 56, 57, 59, 61, 62, 128, 176, 177
local LOOP, LABEL, BRANCH, BRANCH_IF, SWITCH = 246, 248, 249, 250, 251

--: Step = { op = Number, words = List(Number) }
-- place: which block of its function it is. loop: where the loop that begins with it goes on, and ends
--: Block = { id = Number, place = Number, steps = List(Step), to = List(Number), loop = Optional({ next = Number, after = Number }) }

-- The step in a block that gives this result.
local function giver(block, id, op)
	--: is(block, Block)
	--: is(id, Number)
	--: is(op, Number)
	for _, step in ipairs(block.steps) do
		if step.op == op and step.words[2] == id then return step end
	end
	return nil
end
--: is_function(giver, { Block, Number, Number }, { Optional(Step) })

-- Why a loop might not end, or nil. blocks: of its function, by id
local function unending(first, blocks, list, constants)
	--: is(first, Block)
	--: is(blocks, Map(Number, Block))
	--: is(list, List(Block))
	--: is(constants, Map(Number, Number))
	local loop = first.loop
	if not loop then return "it goes back without a loop" end
	local test, again, after = blocks[first.to[1] or 0], blocks[loop.next], blocks[loop.after]
	if #first.to ~= 1 or not test or not again or not after or after.place <= again.place then return "a loop has another shape" end
	-- The test, which every round begins with
	local last = test.steps[#test.steps]
	if not last or last.op ~= BRANCH_IF or last.words[3] ~= loop.after then return "a loop doesn't begin with its test" end
	local less = giver(test, last.words[1] or 0, UNSIGNED_LESS) or giver(test, last.words[1] or 0, SIGNED_LESS)
	local most = less and constants[less.words[4] or 0]
	local load = less and giver(test, less.words[3] or 0, LOAD)
	local counter = load and load.words[3]
	if not most or not counter or most > MOST then return "a loop has no fixed number of rounds" end
	-- Only the last block of a round goes back, and it counts.
	for _, block in ipairs(list) do
		for _, to in ipairs(block.to) do
			if to == first.id and block.place >= first.place and block ~= again then return "a loop goes back from elsewhere" end
		end
	end
	if #again.to ~= 1 or again.to[1] ~= first.id then return "a loop goes back only sometimes" end
	local starts, counts = 0, 0
	for _, block in ipairs(list) do
		for _, step in ipairs(block.steps) do
			if step.op == STORE and step.words[1] == counter then
				local value = step.words[2] or 0
				local sum = giver(block, value, ADD)
				local from, by = sum and giver(block, sum.words[3] or 0, LOAD), sum and constants[sum.words[4] or 0]
				if block == again and from and from.words[3] == counter and by and by >= 1 and by <= MOST then
					counts = counts + 1
				elseif block.place < first.place and constants[value] and constants[value] <= MOST then
					starts = starts + 1
				else
					return "something else changes what a loop counts"
				end
			elseif not (step.op == LOAD and step.words[3] == counter) and not (step.op == VARIABLE and step.words[2] == counter) then
				-- It could be changed through whatever gets it.
				for _, word in ipairs(step.words) do
					if word == counter then return "something else has what a loop counts" end
				end
			end
		end
	end
	-- The counter has to belong to this function: then it's seen here if anything changes it.
	local is_own = false
	for _, step in ipairs(list[1] and list[1].steps or {}) do is_own = is_own or step.op == VARIABLE and step.words[2] == counter end
	if starts ~= 1 or counts ~= 1 or not is_own then return "a loop doesn't count" end
	return nil
end
--: is_function(unending, { Block, Map(Number, Block), List(Block), Map(Number, Number) }, { Optional(String) })

return function(words)
	--: is(words, List(Number))
	local constants, calls = {}, {}
	--: is(constants, Map(Number, Number)); is(calls, Map(Number, List(Number)))
	local own, blocks, list, current = nil, {}, {}, nil
	--: is(own, Optional(List(Number))); is(blocks, Map(Number, Block)); is(list, List(Block)); is(current, Optional(Block))
	local at = 6
	while at <= #words do
		local head = words[at] or 0
		local op, length = head % 65536, math.floor(head / 65536)
		if length == 0 then return "it isn't whole" end
		local step = { op = op, words = {} }
		--: is(step, Step)
		for index = 1, length - 1 do step.words[index] = words[at + index] or 0 end
		local a, b, c = step.words[1] or 0, step.words[2] or 0, step.words[3] or 0
		if op == CONSTANT then
			constants[b] = c
		elseif op == FUNCTION then
			blocks, list, current = {}, {}, nil
			calls[b] = {}
			own = calls[b]
		elseif op == CALL and own then
			own[#own + 1] = c
		elseif op == LABEL then
			local block = { id = a, place = #list + 1, steps = {}, to = {}, loop = nil }
			--: is(block, Block)
			list[#list + 1], blocks[a] = block, block
			current = blocks[a]
		elseif op == FUNCTION_END then
			for _, block in ipairs(list) do
				for _, to in ipairs(block.to) do
					local target = blocks[to]
					if not target then return "it goes to where nothing is" end
					local why = target.place <= block.place and unending(target, blocks, list, constants)
					if why then return why end
				end
			end
			current = nil
		end
		if current and op ~= LABEL then
			current.steps[#current.steps + 1] = step
			if op == LOOP then
				current.loop = { next = b, after = a }
			elseif op == BRANCH then
				current.to = { a }
			elseif op == BRANCH_IF then
				current.to = { b, c }
			elseif op == SWITCH then
				current.to = { b }
				for index = 4, #step.words, 2 do current.to[#current.to + 1] = step.words[index] or 0 end
			end
		end
		at = at + length
	end
	-- A function that calls itself, also through others.
	local state = {}
	--: is(state, Map(Number, String))
	local function repeats(id)
		--: is(id, Number)
		if state[id] == "running" then return true end
		if state[id] then return false end
		state[id] = "running"
		for _, other in ipairs(calls[id] or {}) do
			if repeats(other) then return true end
		end
		state[id] = "done"
		return false
	end
	--: is_function(repeats, { Number }, { Boolean })
	for id in pairs(calls) do
		if repeats(id) then return "a function calls itself" end
	end
	return nil
end
