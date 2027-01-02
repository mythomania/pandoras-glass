-- lua/vector_operations: the plain Lua version and the vector version of an operation give the same results and raise the same
-- errors, the results are right, nothing outside of the records is read, and no memory is writable and executable.
local support = ...
local eq = support.eq

local integer_expressions = require("vector_operations.integer_expressions")
local closest_palette_color_search = require("image.closest_palette_color_search")
local bind = support.bind()
local memory = bind.memory
local plain, sse2 = support.vector_operation_compilers(bind.find_byte_memory_address)

-- The same numbers each run.
local state = 1
local function random(least, greatest)
	state = (state * 48271) % 2147483647
	return least + state % (greatest - least + 1)
end
local function random_text(byte_count, greatest_byte)
	local bytes = {}
	for i = 1, byte_count do bytes[i] = string.char(random(0, greatest_byte)) end
	return table.concat(bytes)
end

-- What the search has to return, written by hand.
local function closest_color_by_hand(palette, color_count, red, green, blue)
	local closest_index, closest_distance = 0, math.huge
	for k = 0, color_count - 1 do
		local r, g, b = red - palette:byte(3 * k + 1), green - palette:byte(3 * k + 2), blue - palette:byte(3 * k + 3)
		local distance = 2 * r * r + 4 * g * g + b * b
		if distance < closest_distance then closest_index, closest_distance = k, distance end
	end
	return closest_index
end

local function message_of(f, ...)
	local ok, why = pcall(f, ...)
	if ok then error("was let through", 2) end
	return (why:gsub("^.-:%d+: ", ""))
end

local T = {}

function T.closest_color_is_the_same_as_by_hand()
	local plain_find = plain.compile_smallest_value_record_search(closest_palette_color_search)
	local sse2_find = sse2 and sse2.compile_smallest_value_record_search(closest_palette_color_search)
	for color_count = 0, 256 do
		for trial = 1, 12 do
			-- Few different bytes make equal distances, where the first color has to be found.
			local greatest_byte = trial <= 4 and 1 or trial <= 6 and 3 or 255
			local text = random_text(3 * color_count, greatest_byte)
			local palette = memory.view(text)
			local red, green, blue = random(0, 255), random(0, 255), random(0, 255)
			if trial == 12 then red, green, blue = 255, 255, 255 end
			local expected = closest_color_by_hand(text, color_count, red, green, blue)
			eq(plain_find(palette, color_count, red, green, blue), expected, "plain, " .. color_count .. " colors")
			if sse2_find then eq(sse2_find(palette, color_count, red, green, blue), expected, "SSE2, " .. color_count .. " colors") end
		end
	end
end

-- An expression of at most `depth` levels, with its range.
local function random_expression(arguments, record_byte_count, depth)
	local kind = depth == 0 and random(1, 3) or random(1, 8)
	if kind == 1 then
		local choices = { 0, 1, 2, 4, 8, 3, -1, -7, 255, 32767, 32768, -32768, -32769, 65535, 1000000 }
		local value = choices[random(1, #choices)]
		return integer_expressions.constant_integer(value), value, value
	elseif kind == 2 and #arguments > 0 then
		local argument = arguments[random(1, #arguments)]
		return argument, argument.argument_least_value, argument.argument_greatest_value
	elseif kind <= 3 then
		return integer_expressions.byte_of_record(random(0, record_byte_count - 1)), 0, 255
	end
	local left, left_least, left_greatest = random_expression(arguments, record_byte_count, depth - 1)
	local right, right_least, right_greatest = left, left_least, left_greatest
	-- Sometimes both operands are the same.
	if random(1, 5) > 1 then right, right_least, right_greatest = random_expression(arguments, record_byte_count, depth - 1) end
	local operator = ({ "add", "subtract", "multiply", "multiply", "multiply" })[random(1, 5)]
	local least, greatest
	if operator == "add" then least, greatest = left_least + right_least, left_greatest + right_greatest
	elseif operator == "subtract" then least, greatest = left_least - right_greatest, left_greatest - right_least
	else
		local a, b, c, d = left_least * right_least, left_least * right_greatest, left_greatest * right_least, left_greatest * right_greatest
		least, greatest = math.min(a, b, c, d), math.max(a, b, c, d)
	end
	-- What might not fit into 32 bits is left out.
	if least < -2 ^ 31 or greatest >= 2 ^ 31 - 1 then return left, left_least, left_greatest end
	return integer_expressions[operator](left, right), least, greatest
end

-- A sum with many values that are all needed at the end, more than there are registers.
local function expression_with_many_values(record_byte_count)
	local terms = {}
	for i = 1, 24 do
		local byte = integer_expressions.byte_of_record(i % record_byte_count)
		terms[i] = integer_expressions.multiply(integer_expressions.subtract(byte, integer_expressions.constant_integer(i * 7)), integer_expressions.constant_integer(i - 12))
	end
	-- Nested to the right, so that every term is computed before the first one is added.
	local sum = terms[24]
	for i = 23, 1, -1 do sum = integer_expressions.add(terms[i], sum) end
	return integer_expressions.multiply(sum, integer_expressions.subtract(sum, terms[3]))
end

local function random_search(number)
	local record_byte_count = random(1, 4)
	local arguments = {}
	for i = 1, random(0, 4) do
		local least = ({ 0, -255, -40000, 100 })[random(1, 4)]
		arguments[i] = integer_expressions.integer_argument(least, least + ({ 1, 255, 1000, 70000 })[random(1, 4)])
	end
	local record_value
	if number % 10 == 0 then record_value = expression_with_many_values(record_byte_count)
	else record_value = random_expression(arguments, record_byte_count, random(1, 7)) end
	return { searched_record_byte_count = record_byte_count, integer_arguments = arguments, compared_value_expression = record_value }
end

function T.random_operations_give_the_same_results_in_both_versions()
	if not sse2 then return end
	local compiled = 0
	for number = 1, 1500 do
		local record_search = random_search(number)
		local is_accepted, plain_find = pcall(plain.compile_smallest_value_record_search, record_search)
		if is_accepted then
			compiled = compiled + 1
			local sse2_find = sse2.compile_smallest_value_record_search(record_search)
			for trial = 1, 25 do
				local record_count = trial <= 10 and trial - 1 or random(0, 70)
				local records = memory.view(random_text(record_count * record_search.searched_record_byte_count, trial % 3 == 0 and 1 or 255))
				local values = {}
				for i, argument in ipairs(record_search.integer_arguments) do values[i] = random(argument.argument_least_value, argument.argument_greatest_value) end
				eq(sse2_find(records, record_count, unpack(values)), plain_find(records, record_count, unpack(values)), "operation " .. number .. ", " .. record_count .. " records")
			end
		end
	end
	assert(compiled > 1200, "only " .. compiled .. " operations were compiled")
end

function T.nothing_outside_of_the_records_is_read()
	local guarded = support.guarded_bytes()
	local guarded_plain, guarded_sse2 = support.vector_operation_compilers(guarded.find_byte_memory_address)
	for record_byte_count = 1, 4 do
		local argument = integer_expressions.integer_argument(0, 255)
		local value = integer_expressions.constant_integer(0)
		for offset = 0, record_byte_count - 1 do value = integer_expressions.add(value, integer_expressions.subtract(argument, integer_expressions.byte_of_record(offset))) end
		local record_search = { searched_record_byte_count = record_byte_count, integer_arguments = { argument }, compared_value_expression = integer_expressions.multiply(value, value) }
		local plain_find = guarded_plain.compile_smallest_value_record_search(record_search)
		local sse2_find = guarded_sse2 and guarded_sse2.compile_smallest_value_record_search(record_search)
		for record_count = 0, 40 do
			for _, is_at_end in ipairs({ true, false }) do
				local records = guarded.place(random_text(record_count * record_byte_count, 255), is_at_end)
				local wanted = random(0, 255)
				local expected = plain_find(records, record_count, wanted)
				if sse2_find then eq(sse2_find(records, record_count, wanted), expected) end
				-- One record more than there is in the memory is refused.
				message_of(plain_find, records, record_count + 1, wanted)
				if sse2_find then message_of(sse2_find, records, record_count + 1, wanted) end
			end
		end
	end
end

function T.wrong_calls_are_refused_the_same_way_by_both_versions()
	local plain_find = plain.compile_smallest_value_record_search(closest_palette_color_search)
	local sse2_find = sse2 and sse2.compile_smallest_value_record_search(closest_palette_color_search)
	local palette = memory.Bytes(12)
	local calls = {
		{ palette, 5, 0, 0, 0 }, { palette, -1, 0, 0, 0 }, { palette, 1.5, 0, 0, 0 }, { palette, 0 / 0, 0, 0, 0 }, { palette, math.huge, 0, 0, 0 },
		{ palette, "4", 0, 0, 0 }, { palette, 4, 256, 0, 0 }, { palette, 4, 0, -1, 0 }, { palette, 4, 0, 0, 0.5 }, { palette, 4, 0, 0, 0 / 0 },
		{ palette, 4, "0", 0, 0 }, { palette, 4, 0, 0 }, { "abc", 1, 0, 0, 0 }, { {}, 1, 0, 0, 0 }, { memory.Int16s(6), 1, 0, 0, 0 }, { false, 0, 0, 0, 0 },
	}
	for _, call in ipairs(calls) do
		local message = message_of(plain_find, unpack(call, 1, 5))
		if sse2_find then eq(message_of(sse2_find, unpack(call, 1, 5)), message) end
	end
	eq(plain_find(palette, 4, 0, 0, 0), 0)
	eq(plain_find(palette, -0, 0, 0, 0), 0)
end

function T.operations_that_could_differ_or_read_elsewhere_are_refused()
	local byte = integer_expressions.byte_of_record(0)
	local large = integer_expressions.constant_integer(2 ^ 24)
	local function refused(text, record_search)
		for _, compiler in ipairs({ plain, sse2 }) do
			local message = message_of(compiler.compile_smallest_value_record_search, record_search)
			assert(message:find(text, 1, true), "expected: " .. text .. ", got: " .. message)
		end
	end
	local function search_for(record_value, record_byte_count, arguments)
		return { searched_record_byte_count = record_byte_count or 3, integer_arguments = arguments or {}, compared_value_expression = record_value }
	end
	refused("might not fit into 32 bits", search_for(integer_expressions.multiply(byte, large)))
	refused("has to be below", search_for(integer_expressions.constant_integer(2 ^ 31 - 1)))
	refused("byte offset", search_for(integer_expressions.byte_of_record(3)))
	refused("byte offset", search_for(integer_expressions.byte_of_record(-1)))
	refused("byte offset", search_for(integer_expressions.byte_of_record(0.5)))
	refused("searched_record_byte_count", search_for(byte, 0))
	refused("searched_record_byte_count", search_for(byte, 5))
	refused("a constant", search_for(integer_expressions.constant_integer(0.5)))
	refused("isn't in integer_arguments", search_for(integer_expressions.integer_argument(0, 1)))
	local argument = integer_expressions.integer_argument(1, 0)
	refused("greatest value", search_for(argument, 3, { argument }))
end

function T.no_memory_is_writable_and_executable()
	if not sse2 then return end
	local find = sse2.compile_smallest_value_record_search(closest_palette_color_search)
	eq(find(memory.Bytes(3), 1, 0, 0, 0), 0)
	local executable = 0
	for line in support.read("/proc/self/maps"):gmatch("[^\n]+") do
		local permissions = line:match("^%S+ (%S+)")
		assert(not permissions:find("wx", 1, true), "writable and executable: " .. line)
		if permissions:find("x", 1, true) then executable = executable + 1 end
	end
	assert(executable > 0)
end

return T
