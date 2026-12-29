-- Whether two sources are the same program for LuaJIT: evidence that rewriting one into the other changed nothing.
-- It is read off the bytecode without debug information, which has no names of locals, no lines and no comments.
--
-- same_of(compile) -> { compare }. compile: of starting.lua
-- compare(before, after, renames?) -> verdict, detail
--   "identical": the bytecode is the same bytes
--   "renamed": the same, but that strings differ where a field or a global is named or a string is loaded or compared,
--     and in the keys of table constructors: there each is the same in both or renames[the one before] is the one
--     after. This does not show that all uses of a field were renamed together: that takes the type checker.
--   "different", and where they first differ, as text
--   nil, and the message of LuaJIT for the source that it does not read, or what of the bytecode is not understood
--
-- The format of the bytecode is that of LuaJIT 2.1's lj_bcdump.h, version 2.
local byte = string.byte
local sub = string.sub

-- The number at `at`, in groups of 7 bits with the lowest first, and the place after it.
local function read_number(code, at)
	local value = 0
	local scale = 1
	while true do
		local group = byte(code, at)
		at = at + 1
		if group < 128 then
			return value + group * scale, at
		end
		value = value + (group - 128) * scale
		scale = scale * 128
	end
end

local function skip_numbers(code, at, count)
	for _ = 1, count do
		while byte(code, at) >= 128 do
			at = at + 1
		end
		at = at + 1
	end
	return at
end

-- The item of a table constructor at `at`: its bytes, with what kind of value it is first, and the place after it.
local function read_item(code, at)
	local kind, after = read_number(code, at)
	if kind >= 5 then
		after = after + kind - 5
	elseif kind >= 3 then
		after = skip_numbers(code, after, kind - 2)
	end
	return sub(code, at, after - 1), after
end

-- A constant table: { array = its bytes, keys, values = { [key] = value } }, keys and values as read_item gives them,
-- and the place after it.
local function read_table(code, at)
	local array_size
	local hash_size
	array_size, at = read_number(code, at)
	hash_size, at = read_number(code, at)
	local from = at
	for _ = 1, array_size do
		at = select(2, read_item(code, at))
	end
	local constant = { array = sub(code, from, at - 1), keys = {}, values = {} }
	for index = 1, hash_size do
		local key
		local value
		key, at = read_item(code, at)
		value, at = read_item(code, at)
		constant.keys[index] = key
		constant.values[key] = value
	end
	return constant, at
end

local CHILD = 0
local TABLE = 1
local STRING = 5
-- How many numbers the other kinds of constants are: a 64 bit integer, signed or not, and a complex number.
local NUMBERS = { [2] = 2, [3] = 2, [4] = 4 }

-- The functions of a bytecode, in its order: { head, upvalues, count, code = the place of its first instruction,
-- constants, numbers }. constants[n]: what an operand n means: a string as read_item gives it, a table, a function,
-- or other bytes. numbers[n]: the bytes of the number constant n. Or nil and what is not understood.
local function read_functions(code)
	if sub(code, 1, 4) ~= "\27LJ\2" then
		return nil, "the bytecode is not of version 2"
	end
	local flags, at = read_number(code, 5)
	if flags % 2 == 1 then
		return nil, "the bytecode is of a machine that has the high byte first"
	end
	local functions = {}
	local pending = {}
	while true do
		local length
		length, at = read_number(code, at)
		if length == 0 then
			return functions
		end
		local after = at + length
		local one = { head = sub(code, at, at + 3), constants = {}, numbers = {} }
		local upvalues = byte(code, at + 3)
		local constants
		local numbers
		constants, at = read_number(code, at + 4)
		numbers, at = read_number(code, at)
		one.count, at = read_number(code, at)
		one.code = at
		at = at + 4 * one.count
		one.upvalues = sub(code, at, at + 2 * upvalues - 1)
		at = at + 2 * upvalues
		-- The constants are written from the last to the first, and each function that is one was read just before.
		for operand = constants - 1, 0, -1 do
			local kind
			local from = at
			kind, at = read_number(code, at)
			if kind == CHILD then
				one.constants[operand] = pending[#pending]
				pending[#pending] = nil
			elseif kind == TABLE then
				one.constants[operand], at = read_table(code, at)
			elseif kind >= STRING then
				at = at + kind - STRING
				one.constants[operand] = sub(code, from, at - 1)
			else
				at = skip_numbers(code, at, NUMBERS[kind])
				one.constants[operand] = sub(code, from, at - 1)
			end
		end
		for operand = 0, numbers - 1 do
			-- The lowest bit says that the number is no integer: then its high half follows.
			local from = at
			local is_double = byte(code, at) % 2 == 1
			at = skip_numbers(code, at, is_double and 2 or 1)
			one.numbers[operand] = sub(code, from, at - 1)
		end
		if at ~= after then
			return nil, "a function of the bytecode is not as long as it says"
		end
		functions[#functions + 1] = one
		pending[#pending + 1] = one
		one.number = #functions
	end
end

-- The item of a table constructor that the string of `item` becomes, or nil if it is no string or keeps its name.
local function rename(item, renames)
	local kind, at = read_number(item, 1)
	local name = kind >= STRING and renames[sub(item, at)]
	if not name then
		return nil
	end
	-- A string is written as its length + 5, as a number, and its bytes.
	local length = #name + STRING
	local groups = {}
	while length >= 128 do
		groups[#groups + 1] = string.char(length % 128 + 128)
		length = (length - length % 128) / 128
	end
	groups[#groups + 1] = string.char(length)
	return table.concat(groups) .. name
end

return function(compile)
	local function compare(before, after, renames)
		local one, one_kinds = compile(before, renames ~= nil)
		if not one then
			return nil, one_kinds
		end
		local other, other_kinds = compile(after, renames ~= nil)
		if not other then
			return nil, other_kinds
		elseif one == other then
			return "identical"
		elseif not renames then
			return "different", "the bytecode differs"
		end
		local functions
		local others
		local problem
		functions, problem = read_functions(one)
		if functions then
			others, problem = read_functions(other)
		end
		if not others then
			return nil, problem
		elseif #functions ~= #one_kinds or #others ~= #other_kinds then
			return nil, "the bytecode has other functions than LuaJIT tells of"
		end

		local function is_same_table(left, right)
			if left.array ~= right.array or #left.keys ~= #right.keys then
				return false
			end
			for _, key in ipairs(left.keys) do
				local renamed = rename(key, renames)
				local value = left.values[key]
				if right.values[key] ~= value and not (renamed and right.values[renamed] == value) then
					return false
				end
			end
			return true
		end

		-- What differs between two functions, or nil.
		local function difference(left, right)
			local kinds = one_kinds[left.number]
			local where = "function " .. left.number .. " of the one, " .. right.number .. " of the other: "
			if kinds ~= other_kinds[right.number] or left.head ~= right.head or left.upvalues ~= right.upvalues then
				return where .. "their instructions or what they take differ"
			elseif #kinds ~= left.count or #kinds ~= right.count then
				return where .. "the bytecode has other instructions than LuaJIT tells of"
			end
			for index = 1, left.count do
				local at = left.code + 4 * (index - 1)
				local other_at = right.code + 4 * (index - 1)
				local kind = sub(kinds, index, index)
				local low = kind:lower()
				if kind == "-" then
					if sub(one, at, at + 3) ~= sub(other, other_at, other_at + 3) then
						return where .. "instruction " .. index
					end
				else
					local operation, target, low_byte, high_byte = byte(one, at, at + 3)
					local other_operation, other_target, other_low, other_high = byte(other, other_at, other_at + 3)
					local operand = low_byte
					local other_operand = other_low
					if kind == low then
						operand = low_byte + 256 * high_byte
						other_operand = other_low + 256 * other_high
					elseif high_byte ~= other_high then
						return where .. "instruction " .. index
					end
					if operation ~= other_operation or target ~= other_target then
						return where .. "instruction " .. index
					end
					local constants = left.constants
					local other_constants = right.constants
					if low == "n" then
						constants = left.numbers
						other_constants = right.numbers
					end
					local constant = constants[operand]
					local other_constant = other_constants[other_operand]
					if constant == nil or other_constant == nil then
						return where .. "instruction " .. index .. " has a constant that the bytecode lacks"
					elseif low == "f" then
						local inner = difference(constant, other_constant)
						if inner then
							return inner
						end
					elseif low == "t" then
						if not is_same_table(constant, other_constant) then
							return where .. "the table of instruction " .. index
						end
					elseif constant ~= other_constant and not (low == "s" and rename(constant, renames) == other_constant) then
						return where .. "the constant of instruction " .. index
					end
				end
			end
			return nil
		end

		local found = difference(functions[#functions], others[#others])
		if found then
			return "different", found
		end
		return "renamed"
	end

	return { compare = compare }
end
