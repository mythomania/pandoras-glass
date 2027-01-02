-- Machine code with SSE2 for an analyzed operation. Four records are handled at once, one in each 32-bit lane.
--
-- The function that is generated:
--   int32_t search(const uint8_t *records, int32_t record_count, const int32_t *arguments)
-- in the calling convention of System V or of Windows x64. record_count isn't negative. It reads
-- records[0 .. record_count * bytes_per_record - 1] and arguments[0 .. number of arguments - 1], and writes only into its own
-- stack frame. No address or loop count depends on the content of the records or on the arguments' values, which is what makes
-- it memory-safe whatever is in them.
--
-- Registers, the same in both conventions, as all of them may be overwritten: r10 the next record, r11d the records that are
-- left, rax the arguments. xmm0 to xmm2 for single steps (xmm0 also the four records as loaded), xmm3 the smallest value of
-- each lane, xmm4 its record's index, xmm5 the indexes of the current records, xmm6 to xmm15 for the expression's values.

local bit = require("bit")
local x86_64_assemblers = require("vector_operations.x86_64_assembler")
--: local vector_operation_analysis = require("vector_operations.vector_operation_analysis")

--: CallingConvention = OneOf("system_v", "windows_x64")

local RAX, RCX, RDX, RSP, RSI, RDI, R8, R10, R11 = 0, 1, 2, 4, 6, 7, 8, 10, 11
local PACKED_RECORDS, SCRATCH, SECOND_SCRATCH = 0, 1, 2
local BEST_VALUE, BEST_INDEX, CURRENT_INDEX = 3, 4, 5
local FIRST_VALUE_REGISTER, LAST_VALUE_REGISTER = 6, 15
local LANE_COUNT = 4
local GREATEST_INT32 = 2 ^ 31 - 1

-- 16-byte slots of the stack frame.
local RECORD_BUFFER, COUNT_SLOT, GREATEST_SLOT, BYTE_MASK_SLOT, LOW_HALF_MASK_SLOT, FOUR_SLOT, BEST_VALUE_SLOT, BEST_INDEX_SLOT = 0, 1, 2, 3, 4, 5, 6, 7
local FIRST_SAVED_REGISTER_SLOT, FIRST_FREE_SLOT = 8, 18

local sse2_record_search_code = {}

local function is_within_int16(instruction)
	--: is(instruction, vector_operation_analysis.ValueInstruction)
	--: returns(Boolean)
	return instruction.least_possible_value >= -32768 and instruction.greatest_possible_value <= 32767
end

-- The number of bits that multiplying by this value shifts to the left, or nil.
local function shift_for_factor(instruction)
	--: is(instruction, vector_operation_analysis.ValueInstruction)
	--: returns(Optional(Number))
	if instruction.computed_by ~= "constant" then return nil end
	for shift_count = 0, 30 do
		if instruction.immediate_number == 2 ^ shift_count then return shift_count end
	end
	return nil
end

function sse2_record_search_code.assemble_smallest_value_record_search(analyzed_search, calling_convention)
	--: is(analyzed_search, vector_operation_analysis.AnalyzedRecordSearch); is(calling_convention, CallingConvention)
	--: returns(String)
	local assembler = x86_64_assemblers.create_x86_64_assembler()
	local instructions, bytes_per_record = analyzed_search.value_instructions, analyzed_search.bytes_per_record

	local slot_count = FIRST_FREE_SLOT
	local function take_new_stack_slot()
		--: returns(Number)
		slot_count = slot_count + 1
		return slot_count - 1
	end
	local function stack_slot_operand(slot, byte_offset)
		--: is(slot, Number); is(byte_offset, Optional(Number))
		--: returns(x86_64_assemblers.MemoryOperand)
		return { base_register = RSP, displacement = 16 * slot + (byte_offset or 0) }
	end

	-- Constants and arguments are broadcast to their slot once. Other values get a slot if they have to leave their register.
	local slots = {} --: is(slots, Map(Number, Number))
	for position, instruction in ipairs(instructions) do
		local computed_by = instruction.computed_by
		if computed_by == "constant" or computed_by == "argument" then slots[position] = take_new_stack_slot() end
	end

	-- Where each value is used, in the order in which the body computes them: record bytes first, as xmm0 is needed later.
	local computation_order = {} --: is(computation_order, List(Number))
	for position, instruction in ipairs(instructions) do
		if instruction.computed_by == "record_byte" then computation_order[#computation_order + 1] = position end
	end
	for position, instruction in ipairs(instructions) do
		local computed_by = instruction.computed_by
		if computed_by == "add" or computed_by == "subtract" or computed_by == "multiply" then computation_order[#computation_order + 1] = position end
	end
	local use_steps_of_value = {} --: is(use_steps_of_value, Map(Number, List(Number)))
	local function record_use_step(value, step)
		--: is(value, Number); is(step, Number)
		--: returns()
		local list = use_steps_of_value[value]
		if list then list[#list + 1] = step else use_steps_of_value[value] = { step } end
	end
	for step, position in ipairs(computation_order) do
		local instruction = instructions[position]
		-- A record byte has no operands: it's read from the loaded records.
		if instruction and instruction.computed_by ~= "record_byte" then
			record_use_step(instruction.left_value_position, step)
			record_use_step(instruction.right_value_position, step)
		end
	end
	-- The search itself reads the result after all steps.
	record_use_step(analyzed_search.compared_value_position, #computation_order + 1)

	local function find_next_use_step(value, step)
		--: is(value, Number); is(step, Number)
		--: returns(Number)
		for _, use in ipairs(use_steps_of_value[value] or {}) do
			if use > step then return use end
		end
		return 0
	end

	-- Stack slots and register allocation for one copy of the body.
	local function append_loop_body(is_partial)
		--: is(is_partial, Boolean)
		--: returns()
		local register_of = {} --: is(register_of, Map(Number, Number))
		local value_in = {} --: is(value_in, Map(Number, Number))

		local function register_or_slot_of_value(value)
			--: is(value, Number)
			--: returns(x86_64_assemblers.RegisterOrMemory)
			local register = register_of[value]
			if register then return register end
			local slot = assert(slots[value], "a value that is nowhere")
			return stack_slot_operand(slot)
		end
		-- A free register, or that of the value that is needed last, which moves to its slot.
		local function take_free_register(step, kept_one, kept_other)
			--: is(step, Number); is(kept_one, Optional(Number)); is(kept_other, Optional(Number))
			--: returns(Number)
			local victim, victim_register, victim_next = nil, nil, 0
			for register = FIRST_VALUE_REGISTER, LAST_VALUE_REGISTER do
				local value = value_in[register]
				if not value then return register end
				if value ~= kept_one and value ~= kept_other then
					local use = find_next_use_step(value, step - 1)
					if use > victim_next then victim, victim_register, victim_next = value, register, use end
				end
			end
			assert(victim and victim_register, "no register can be freed")
			slots[victim] = slots[victim] or take_new_stack_slot()
			assembler.append_movdqa_store(stack_slot_operand(assert(slots[victim])), victim_register)
			register_of[victim] = nil
			value_in[victim_register] = nil
			return victim_register
		end
		local function release_register_if_unused(value, step)
			--: is(value, Number); is(step, Number)
			--: returns()
			local register = register_of[value]
			if register and find_next_use_step(value, step) == 0 then
				register_of[value] = nil
				value_in[register] = nil
			end
		end
		local function assign_value_to_register(value, register)
			--: is(value, Number); is(register, Number)
			--: returns()
			register_of[value] = register
			value_in[register] = value
		end

		-- destination = left * right, where destination already holds left.
		local function append_multiplication(destination, left, right)
			--: is(destination, Number); is(left, Number); is(right, Number)
			--: returns()
			local one, other = assert(instructions[left]), assert(instructions[right])
			-- For a square, the right operand is the destination itself, whose register may have been the left operand's.
			local function right_register_or_slot()
				--: returns(x86_64_assemblers.RegisterOrMemory)
				if left == right then return destination end
				return register_or_slot_of_value(right)
			end
			if is_within_int16(one) and is_within_int16(other) then
				-- pmaddwd adds the products of the low and of the high 16 bits of each lane. A value that isn't negative has a high half
				-- of 0. Otherwise, one of the two high halves is cleared.
				if one.least_possible_value >= 0 or other.least_possible_value >= 0 then
					assembler.append_packed_instruction("pmaddwd", destination, right_register_or_slot())
				elseif left == right then
					assembler.append_packed_instruction("pand", destination, stack_slot_operand(LOW_HALF_MASK_SLOT))
					assembler.append_packed_instruction("pmaddwd", destination, destination)
				else
					assembler.append_packed_instruction("movdqa", SCRATCH, right_register_or_slot())
					assembler.append_packed_instruction("pand", SCRATCH, stack_slot_operand(LOW_HALF_MASK_SLOT))
					assembler.append_packed_instruction("pmaddwd", destination, SCRATCH)
				end
			else
				-- pmuludq multiplies lanes 0 and 2. The low 32 bits of the product are the same with and without sign.
				local source = right_register_or_slot()
				assembler.append_packed_instruction("movdqa", SCRATCH, destination)
				assembler.append_packed_instruction("pmuludq", SCRATCH, source)
				assembler.append_packed_instruction("movdqa", SECOND_SCRATCH, destination)
				assembler.append_shift_instruction("psrlq", SECOND_SCRATCH, 32)
				assembler.append_packed_instruction("movdqa", PACKED_RECORDS, source)
				assembler.append_shift_instruction("psrlq", PACKED_RECORDS, 32)
				assembler.append_packed_instruction("pmuludq", SECOND_SCRATCH, PACKED_RECORDS)
				assembler.append_pshufd(SCRATCH, SCRATCH, 0x08)
				assembler.append_pshufd(SECOND_SCRATCH, SECOND_SCRATCH, 0x08)
				assembler.append_packed_instruction("punpckldq", SCRATCH, SECOND_SCRATCH)
				assembler.append_packed_instruction("movdqa", destination, SCRATCH)
			end
		end

		for step, position in ipairs(computation_order) do
			local instruction = assert(instructions[position])
			if instruction.computed_by == "record_byte" then
				local register = take_free_register(step)
				assembler.append_packed_instruction("movdqa", register, PACKED_RECORDS)
				if instruction.immediate_number > 0 then assembler.append_shift_instruction("psrld", register, 8 * instruction.immediate_number) end
				if instruction.immediate_number < 3 then assembler.append_packed_instruction("pand", register, stack_slot_operand(BYTE_MASK_SLOT)) end
				assign_value_to_register(position, register)
			else
				-- Only arithmetic is left: constants and arguments are in their slots, and aren't in computation_order.
				local left, right = instruction.left_value_position, instruction.right_value_position
				local operator = instruction.computed_by
				local shift_count = nil
				if operator == "multiply" then
					shift_count = shift_for_factor(assert(instructions[right]))
					if not shift_count then
						shift_count = shift_for_factor(assert(instructions[left]))
						if shift_count then left, right = right, left end
					end
				end
				-- The destination first holds the left operand. Its register is taken over if it isn't needed after this.
				local destination = register_of[left]
				if destination and find_next_use_step(left, step) == 0 then
					register_of[left] = nil
				else
					destination = take_free_register(step, left, right)
					assembler.append_packed_instruction("movdqa", destination, register_or_slot_of_value(left))
				end
				value_in[destination] = position
				if shift_count then
					assembler.append_shift_instruction("pslld", destination, shift_count)
				elseif operator == "add" then
					assembler.append_packed_instruction("paddd", destination, left == right and destination or register_or_slot_of_value(right))
				elseif operator == "subtract" then
					assembler.append_packed_instruction("psubd", destination, left == right and destination or register_or_slot_of_value(right))
				else
					append_multiplication(destination, left, right)
				end
				register_of[position] = destination
				release_register_if_unused(right, step)
				release_register_if_unused(left, step)
			end
		end

		-- SCRATCH = the value of each lane, and the greatest number for lanes that have no record.
		local value = register_or_slot_of_value(analyzed_search.compared_value_position)
		if is_partial then
			assembler.append_packed_instruction("movdqa", SECOND_SCRATCH, stack_slot_operand(COUNT_SLOT))
			assembler.append_packed_instruction("pcmpgtd", SECOND_SCRATCH, CURRENT_INDEX)
			assembler.append_packed_instruction("movdqa", SCRATCH, SECOND_SCRATCH)
			assembler.append_packed_instruction("pand", SCRATCH, value)
			assembler.append_packed_instruction("pandn", SECOND_SCRATCH, stack_slot_operand(GREATEST_SLOT))
			assembler.append_packed_instruction("por", SCRATCH, SECOND_SCRATCH)
		else
			assembler.append_packed_instruction("movdqa", SCRATCH, value)
		end
		-- Lanes in which the value is smaller than the smallest so far take it and its index.
		assembler.append_packed_instruction("movdqa", SECOND_SCRATCH, BEST_VALUE)
		assembler.append_packed_instruction("pcmpgtd", SECOND_SCRATCH, SCRATCH)
		assembler.append_packed_instruction("pand", SCRATCH, SECOND_SCRATCH)
		assembler.append_packed_instruction("movdqa", PACKED_RECORDS, SECOND_SCRATCH)
		assembler.append_packed_instruction("pandn", PACKED_RECORDS, BEST_VALUE)
		assembler.append_packed_instruction("por", SCRATCH, PACKED_RECORDS)
		assembler.append_packed_instruction("movdqa", BEST_VALUE, SCRATCH)
		assembler.append_packed_instruction("movdqa", SCRATCH, CURRENT_INDEX)
		assembler.append_packed_instruction("pand", SCRATCH, SECOND_SCRATCH)
		assembler.append_packed_instruction("pandn", SECOND_SCRATCH, BEST_INDEX)
		assembler.append_packed_instruction("por", SCRATCH, SECOND_SCRATCH)
		assembler.append_packed_instruction("movdqa", BEST_INDEX, SCRATCH)
		assembler.append_packed_instruction("paddd", CURRENT_INDEX, stack_slot_operand(FOUR_SLOT))
	end

	-- Fills xmm0 with the next four records, each at the start of its lane.
	local function append_record_load(base_register, displacement)
		--: is(base_register, Number); is(displacement, Number)
		--: returns()
		local records = { base_register = base_register, displacement = displacement } --: is(records, x86_64_assemblers.MemoryOperand)
		if bytes_per_record == 4 then
			assembler.append_movdqu_load(PACKED_RECORDS, records)
		elseif bytes_per_record == 3 then
			assembler.append_movq_load(PACKED_RECORDS, records)
			assembler.append_movd_load(SCRATCH, { base_register = base_register, displacement = displacement + 8 })
			assembler.append_packed_instruction("punpcklqdq", PACKED_RECORDS, SCRATCH)
			-- The records start at bytes 0, 3, 6 and 9.
			assembler.append_packed_instruction("movdqa", SCRATCH, PACKED_RECORDS)
			assembler.append_shift_instruction("psrldq", SCRATCH, 3)
			assembler.append_packed_instruction("movdqa", SECOND_SCRATCH, PACKED_RECORDS)
			assembler.append_shift_instruction("psrldq", SECOND_SCRATCH, 6)
			assembler.append_packed_instruction("punpckldq", PACKED_RECORDS, SCRATCH)
			assembler.append_packed_instruction("movdqa", SCRATCH, SECOND_SCRATCH)
			assembler.append_shift_instruction("psrldq", SCRATCH, 3)
			assembler.append_packed_instruction("punpckldq", SECOND_SCRATCH, SCRATCH)
			assembler.append_packed_instruction("punpcklqdq", PACKED_RECORDS, SECOND_SCRATCH)
		else
			if bytes_per_record == 2 then assembler.append_movq_load(PACKED_RECORDS, records)
			else assembler.append_movd_load(PACKED_RECORDS, records) end
			assembler.append_packed_instruction("pxor", SCRATCH, SCRATCH)
			if bytes_per_record == 1 then assembler.append_packed_instruction("punpcklbw", PACKED_RECORDS, SCRATCH) end
			assembler.append_packed_instruction("punpcklwd", PACKED_RECORDS, SCRATCH)
		end
	end

	-- The frame's size is only known once the body has taken its slots, so the body is assembled with the prologue after it.
	assembler.append_jump("prologue")
	assembler.define_label("start")
	assembler.define_label("full_records")
	assembler.append_compare_int32_immediate(R11, LANE_COUNT)
	assembler.append_jump("partial_records", "less")
	append_record_load(R10, 0)
	append_loop_body(false)
	assembler.append_add_pointer_immediate(R10, LANE_COUNT * bytes_per_record)
	assembler.append_subtract_int32_immediate(R11, LANE_COUNT)
	assembler.append_jump("full_records")

	-- The last one to three records are copied, as reading four would go past the end of the memory.
	assembler.define_label("partial_records")
	assembler.append_test_int32(R11)
	assembler.append_jump("finish", "equal")
	assembler.append_packed_instruction("pxor", SCRATCH, SCRATCH)
	assembler.append_movdqa_store(stack_slot_operand(RECORD_BUFFER), SCRATCH)
	assembler.append_multiply_int32_immediate(R8, R11, bytes_per_record)
	assembler.append_clear_int32(RCX)
	assembler.define_label("copy_byte")
	assembler.append_load_byte_zero_extended(RDX, { base_register = R10, index_register = RCX, displacement = 0 })
	assembler.append_store_byte({ base_register = RSP, index_register = RCX, displacement = 16 * RECORD_BUFFER }, RDX)
	assembler.append_increment_int32(RCX)
	assembler.append_compare_int32(RCX, R8)
	assembler.append_jump("copy_byte", "less")
	append_record_load(RSP, 16 * RECORD_BUFFER)
	append_loop_body(true)

	-- The smallest of the four lanes, and of equal ones the smallest index, in ecx and eax.
	assembler.define_label("finish")
	assembler.append_movdqa_store(stack_slot_operand(BEST_VALUE_SLOT), BEST_VALUE)
	assembler.append_movdqa_store(stack_slot_operand(BEST_INDEX_SLOT), BEST_INDEX)
	assembler.append_load_int32(RCX, stack_slot_operand(BEST_VALUE_SLOT))
	assembler.append_load_int32(RAX, stack_slot_operand(BEST_INDEX_SLOT))
	for lane = 1, LANE_COUNT - 1 do
		local take, next_lane = "take_" .. lane, "next_" .. lane
		assembler.append_load_int32(RDX, stack_slot_operand(BEST_VALUE_SLOT, 4 * lane))
		assembler.append_load_int32(R8, stack_slot_operand(BEST_INDEX_SLOT, 4 * lane))
		assembler.append_compare_int32(RDX, RCX)
		assembler.append_jump(next_lane, "greater")
		assembler.append_jump(take, "less")
		assembler.append_compare_int32(R8, RAX)
		assembler.append_jump(next_lane, "greater_or_equal")
		assembler.define_label(take)
		assembler.append_move_int32(RCX, RDX)
		assembler.append_move_int32(RAX, R8)
		assembler.define_label(next_lane)
	end

	-- After the entry, rsp is 8 more than a multiple of 16. Slots have to be aligned to 16 bytes. The frame is at most 184 slots,
	-- less than a page, so Windows needs no stack probe.
	local frame_byte_count = 16 * slot_count + 8
	assert(frame_byte_count < 4096, "the stack frame is too large")
	if calling_convention == "windows_x64" then
		-- xmm6 to xmm15 have to be kept.
		for register = FIRST_VALUE_REGISTER, LAST_VALUE_REGISTER do
			assembler.append_packed_instruction("movdqa", register, stack_slot_operand(FIRST_SAVED_REGISTER_SLOT + register - FIRST_VALUE_REGISTER))
		end
	end
	assembler.append_add_pointer_immediate(RSP, frame_byte_count)
	assembler.append_return()

	assembler.define_label("prologue")
	assembler.append_subtract_pointer_immediate(RSP, frame_byte_count)
	if calling_convention == "windows_x64" then
		for register = FIRST_VALUE_REGISTER, LAST_VALUE_REGISTER do
			assembler.append_movdqa_store(stack_slot_operand(FIRST_SAVED_REGISTER_SLOT + register - FIRST_VALUE_REGISTER), register)
		end
		assembler.append_move_pointer(R10, RCX)
		assembler.append_move_int32(R11, RDX)
		assembler.append_move_pointer(RAX, R8)
	else
		assembler.append_move_pointer(R10, RDI)
		assembler.append_move_int32(R11, RSI)
		assembler.append_move_pointer(RAX, RDX)
	end

	local function broadcast_scratch_register_to_slot(slot)
		--: is(slot, Number)
		--: returns()
		assembler.append_pshufd(SCRATCH, SCRATCH, 0)
		assembler.append_movdqa_store(stack_slot_operand(slot), SCRATCH)
	end
	local function broadcast_constant_to_slot(slot, value)
		--: is(slot, Number); is(value, Number)
		--: returns()
		assembler.append_move_immediate(RCX, value)
		assembler.append_movd_load(SCRATCH, RCX)
		broadcast_scratch_register_to_slot(slot)
	end
	assembler.append_movd_load(SCRATCH, R11)
	broadcast_scratch_register_to_slot(COUNT_SLOT)
	broadcast_constant_to_slot(GREATEST_SLOT, GREATEST_INT32)
	broadcast_constant_to_slot(BYTE_MASK_SLOT, 0xFF)
	broadcast_constant_to_slot(LOW_HALF_MASK_SLOT, 0xFFFF)
	broadcast_constant_to_slot(FOUR_SLOT, LANE_COUNT)
	for position, instruction in ipairs(instructions) do
		local slot = slots[position]
		-- Computed values, which can have a slot as well, are computed in the loop.
		if slot and instruction.computed_by == "constant" then
			broadcast_constant_to_slot(slot, instruction.immediate_number)
		elseif slot and instruction.computed_by == "argument" then
			assembler.append_movd_load(SCRATCH, { base_register = RAX, displacement = 4 * (instruction.immediate_number - 1) })
			broadcast_scratch_register_to_slot(slot)
		end
	end
	for lane = 0, LANE_COUNT - 1 do assembler.append_move_immediate(stack_slot_operand(RECORD_BUFFER, 4 * lane), lane) end
	assembler.append_packed_instruction("movdqa", CURRENT_INDEX, stack_slot_operand(RECORD_BUFFER))
	assembler.append_packed_instruction("movdqa", BEST_VALUE, stack_slot_operand(GREATEST_SLOT))
	assembler.append_packed_instruction("pxor", BEST_INDEX, BEST_INDEX)
	assembler.append_jump("start")
	return assembler.resolve_jumps_and_get_machine_code()
end

return sse2_record_search_code
