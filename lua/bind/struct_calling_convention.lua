-- How C passes structs by value, expressed as numbers. LuaJIT can pass structs to C, but not to callbacks, and
-- doesn't compile calls with them. Based on the three calling conventions of the supported platforms:
--   x86_64: System V Application Binary Interface, AMD64 Architecture Processor Supplement, 3.2.3 "Parameter Passing"
--   aarch64: Procedure Call Standard for the Arm 64-bit Architecture, 6.8.2 "Parameter passing rules"
--   Windows, x86_64: https://learn.microsoft.com/en-us/cpp/build/x64-calling-convention, "Parameter passing"
--
-- passing.integer(record) -> the C type of a number that is passed exactly like this struct on all of them, or nil. Only for structs
--   of 1, 2, 4 or 8 bytes without a float: one general register, whose other bits are ignored
-- passing.pieces(platform) -> pieces, unused
--   pieces(type) -> a list of call_plan.lua's Pieces for the next parameter of a function, or nil and why not, and then where a larger
--     struct is: "stack", or "copy": the caller made a copy and passes its address. It counts registers, so it must be
--     called once for each parameter, in order, also for those that aren't structs
--   unused() -> after all parameters, the number of unused general registers, or nil if a parameter that isn't a struct is
--     on the stack
local make = require("bind.call_plan")
local platforms = require("bind.c_platform")
local expressions = require("bind.expressions")

local resolve = expressions.resolve

--: local Type = expressions.Type
--: local Record = expressions.Record
--: local Piece = make.Piece
--: Leaf = { offset = Number, size = Number, is_float = Boolean }

local passing = {}

-- Lists the numbers and addresses that a type consists of. Returns whether all are known.
local function add_leaves(list, type, offset)
	--: is(list, List(Leaf)); is(type, Type); is(offset, Number)
	--: returns(Boolean)
	local target = resolve(type)
	local record, to = target.record, target.to
	if target.kind == "record" then
		if not record or not record.is_complete or record.is_packed or record.trouble then
			return false
		end
		for _, field in ipairs(record.fields) do
			if field.bits or not add_leaves(list, field.type, offset + field.offset) then
				return false
			end
		end
		return true
	elseif target.kind == "array" then
		local count = target.count
		-- A struct's size is in its declaration.
		local element = to and resolve(to)
		local size = element and (element.record and element.record.size or element.size) or 0
		if not to or not count or size == 0 then
			return false
		end
		for index = 0, count - 1 do
			if not add_leaves(list, to, offset + index * size) then
				return false
			end
		end
		return true
	end
	list[#list + 1] = { offset = offset, size = target.size, is_float = target.kind == "float" }
	return target.size > 0
end

local INTEGERS = { [1] = "uint8_t", [2] = "uint16_t", [4] = "uint32_t", [8] = "uint64_t" }
--: is(INTEGERS, Map(Number, String))

function passing.integer(record)
	--: is(record, Record)
	--: returns(Optional(String))
	local leaves = {}
	--: is(leaves, List(Leaf))
	local type = { kind = "record", size = record.size, unsigned = false, record = record, variadic = false, const = false }
	--: is(type, Type)
	if not add_leaves(leaves, type, 0) then
		return nil
	end
	for _, leaf in ipairs(leaves) do
		if leaf.is_float then
			return nil
		end
	end
	return INTEGERS[record.size]
end

-- A struct in general registers, 8 bytes in each.
local function in_words(size)
	--: is(size, Number)
	--: returns(Optional(List(Piece)))
	local list = {}
	--: is(list, List(Piece))
	for offset = 0, size - 1, 8 do
		local type = INTEGERS[math.min(size - offset, 8)]
		if not type then
			return nil
		end
		list[#list + 1] = { type = type, offset = offset }
	end
	return list
end

-- 3.2.3: "The size of each argument gets rounded up to eightbytes", each of which has a class of its own.
local function on_x86_64(leaves, size)
	--: is(leaves, List(Leaf)); is(size, Number)
	--: returns(Optional(List(Piece)))
	local list = in_words(size)
	for _, piece in ipairs(list or {}) do
		local is_float = true
		for _, leaf in ipairs(leaves) do
			if leaf.offset >= piece.offset and leaf.offset < piece.offset + 8 then
				is_float = is_float and leaf.is_float
			end
		end
		if is_float then
			piece.type = size - piece.offset == 4 and "float" or "double"
		end
	end
	return list
end

-- 5.9.5.1: a Homogeneous Floating-point Aggregate has up to four members, all of the same type.
local function is_homogeneous(leaves)
	--: is(leaves, List(Leaf))
	--: returns(Boolean)
	local first = leaves[1]
	local is_one = #leaves <= 4
	for _, leaf in ipairs(leaves) do
		is_one = is_one and leaf.is_float and first ~= nil and leaf.size == first.size
	end
	return is_one
end

-- 6.8.2, B.3 and C.2: a Homogeneous Floating-point Aggregate has one register for each of its members.
local function on_aarch64(leaves, size)
	--: is(leaves, List(Leaf)); is(size, Number)
	--: returns(Optional(List(Piece)))
	if not is_homogeneous(leaves) then
		return in_words(size)
	end
	local list = {}
	--: is(list, List(Piece))
	for index, leaf in ipairs(leaves) do
		list[index] = { type = leaf.size == 4 and "float" or "double", offset = leaf.offset }
	end
	return list
end

function passing.create_argument_classifier(platform_name)
	--: is(platform_name, String)
	local platform = platforms.get(platform_name)
	local architecture, is_windows = platform.architecture, platform.system == "windows"
	local general, floating = 0, 0
	-- On Windows, each of the first four parameters uses up one register, of either kind.
	local most = is_windows and 4 or architecture == "x86_64" and 6 or 8
	return function(type)
		--: is(type, Type)
		local target = resolve(type)
		local record = target.record
		if target.kind ~= "record" or not record then
			if target.kind == "float" and not is_windows then
				floating = floating + 1
			else
				general = general + 1
			end
			return {}, "", ""
		end
		local leaves = {}
		--: is(leaves, List(Leaf))
		if not add_leaves(leaves, type, 0) then
			return nil, "it isn't known how it's passed", ""
		end
		-- Windows: "Structs or unions of size 8, 16, 32, or 64 bits ... are passed as if they were integers of the same size. Structs or unions of other sizes
		-- are passed as a pointer to memory allocated by the caller."
		if is_windows then
			general = general + 1
			local type = INTEGERS[record.size]
			if not type then
				return {}, "", "copy"
			elseif general > most then
				return nil, "a struct for a callback that isn't in registers isn't supported", ""
			end
			local list = { { type = type, offset = 0 } }
			--: is(list, List(Piece))
			return list, "", ""
		end
		-- x86_64, 3.2.3: structs larger than 16 bytes have the class MEMORY, and are on the stack. aarch64, 6.8.2, B.4: they are "copied to
		-- memory allocated by the caller", and the address is passed, unless it's a Homogeneous Floating-point Aggregate.
		if record.size > 16 and architecture == "x86_64" then
			local on_stack = in_words(record.size)
			return on_stack, on_stack and "" or "a struct of " .. record.size .. " bytes for a callback isn't supported", "stack"
		elseif record.size > 16 and architecture == "aarch64" and not is_homogeneous(leaves) then
			general = general + 1
			return {}, "", "copy"
		end
		local list
		--: is(list, Optional(List(Piece)))
		if record.size <= 16 then
			list = architecture == "x86_64" and on_x86_64(leaves, record.size) or architecture == "aarch64"
				and on_aarch64(leaves, record.size) or nil
		end
		if not list then
			return nil, "a struct of " .. record.size .. " bytes for a callback isn't supported", ""
		end
		for _, piece in ipairs(list) do
			if piece.type == "float" or piece.type == "double" then
				floating = floating + 1
			else
				general = general + 1
			end
		end
		if general > most or floating > 8 then
			-- There aren't enough registers, so the whole struct is on the stack.
			return nil, "a struct for a callback that isn't in registers isn't supported", ""
		end
		return list, "", ""
	end, function()
		return general <= most and floating <= 8 and most - general or nil
	end
end

return passing
