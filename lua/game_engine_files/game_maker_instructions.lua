-- Decodes the instructions of the virtual machine of GameMaker. There is no specification: this follows UndertaleModTool (UndertaleModLib/Models/UndertaleCode.cs).
--
-- An instruction is a 32-bit word with the operation in its highest byte, and sometimes an operand.
local game_maker_data = require("game_engine_files.game_maker_data")
local little_endian_numbers = require("game_engine_files.little_endian_numbers")

local M = {}

-- find_reference_names(offset): The names of the variable and the function that the instruction at this offset uses.
-- find_string_by_index(index): From 0.
--: InstructionsSource = { instruction_bytes = String, has_old_operation_numbers = Boolean, find_string_by_index = Function({ Number }, { Optional(String) }), find_reference_names = Function({ Number }, { Optional(String), Optional(String) }) }
--: is_data_type(InstructionsSource)

-- The largest scripts of large games have about 100,000.
M.MAX_INSTRUCTIONS_PER_CODE_ENTRY = 2 ^ 19

--: InstructionOperandKind = OneOf("types", "jump", "pop", "push", "call", "extended")
--: InstructionOperation = { instruction_operation_name = String, operand_kind = InstructionOperandKind }
local OPERATIONS = {
	[0x07] = { instruction_operation_name = "conv", operand_kind = "types" }, [0x08] = { instruction_operation_name = "mul", operand_kind = "types" }, [0x09] = { instruction_operation_name = "div", operand_kind = "types" }, [0x0A] = { instruction_operation_name = "rem", operand_kind = "types" },
	[0x0B] = { instruction_operation_name = "mod", operand_kind = "types" }, [0x0C] = { instruction_operation_name = "add", operand_kind = "types" }, [0x0D] = { instruction_operation_name = "sub", operand_kind = "types" }, [0x0E] = { instruction_operation_name = "and", operand_kind = "types" },
	[0x0F] = { instruction_operation_name = "or", operand_kind = "types" }, [0x10] = { instruction_operation_name = "xor", operand_kind = "types" }, [0x11] = { instruction_operation_name = "neg", operand_kind = "types" }, [0x12] = { instruction_operation_name = "not", operand_kind = "types" },
	[0x13] = { instruction_operation_name = "shl", operand_kind = "types" }, [0x14] = { instruction_operation_name = "shr", operand_kind = "types" }, [0x15] = { instruction_operation_name = "cmp", operand_kind = "types" }, [0x45] = { instruction_operation_name = "pop", operand_kind = "pop" },
	[0x84] = { instruction_operation_name = "pushi", operand_kind = "push" }, [0x86] = { instruction_operation_name = "dup", operand_kind = "types" }, [0x99] = { instruction_operation_name = "callv", operand_kind = "types" }, [0x9C] = { instruction_operation_name = "ret", operand_kind = "types" },
	[0x9D] = { instruction_operation_name = "exit", operand_kind = "types" }, [0x9E] = { instruction_operation_name = "popz", operand_kind = "types" }, [0xB6] = { instruction_operation_name = "b", operand_kind = "jump" }, [0xB7] = { instruction_operation_name = "bt", operand_kind = "jump" },
	[0xB8] = { instruction_operation_name = "bf", operand_kind = "jump" }, [0xBA] = { instruction_operation_name = "pushenv", operand_kind = "jump" }, [0xBB] = { instruction_operation_name = "popenv", operand_kind = "jump" }, [0xC0] = { instruction_operation_name = "push", operand_kind = "push" },
	[0xC1] = { instruction_operation_name = "pushloc", operand_kind = "push" }, [0xC2] = { instruction_operation_name = "pushglb", operand_kind = "push" }, [0xC3] = { instruction_operation_name = "pushbltn", operand_kind = "push" }, [0xD9] = { instruction_operation_name = "call", operand_kind = "call" },
	[0xFF] = { instruction_operation_name = "break", operand_kind = "extended" },
} --: is(OPERATIONS, Map(Number, InstructionOperation))
-- Up to version 14 of the code format. The comparisons, 0x11 to 0x16, were separate operations.
local NEW_BY_OLD_NUMBER = {
	[0x03] = 0x07, [0x04] = 0x08, [0x05] = 0x09, [0x06] = 0x0A, [0x07] = 0x0B, [0x08] = 0x0C, [0x09] = 0x0D, [0x0A] = 0x0E, [0x0B] = 0x0F, [0x0C] = 0x10, [0x0D] = 0x11, [0x0E] = 0x12, [0x0F] = 0x13, [0x10] = 0x14,
	[0x11] = 0x15, [0x12] = 0x15, [0x13] = 0x15, [0x14] = 0x15, [0x15] = 0x15, [0x16] = 0x15, [0x41] = 0x45, [0x82] = 0x86, [0x9D] = 0x9C, [0x9E] = 0x9D, [0x9F] = 0x9E, [0xB7] = 0xB6, [0xB8] = 0xB7, [0xB9] = 0xB8, [0xBB] = 0xBA, [0xBC] = 0xBB, [0xC0] = 0xC0, [0xDA] = 0xD9, [0xFF] = 0xFF,
} --: is(NEW_BY_OLD_NUMBER, Map(Number, Number))
local VALUE_TYPES = { [0] = "double", [1] = "float", [2] = "int32", [3] = "int64", [4] = "boolean", [5] = "variable", [6] = "string", [7] = "instance", [8] = "delete", [9] = "undefined", [10] = "uint32", [15] = "int16" } --: is(VALUE_TYPES, Map(Number, String))
-- By the highest five bits of the operand.
local VARIABLE_REFERENCE_KINDS = { [0x00] = "array", [0x10] = "array for push", [0x80] = "stack top", [0x90] = "array for pop", [0xA0] = "normal", [0xE0] = "instance" } --: is(VARIABLE_REFERENCE_KINDS, Map(Number, String))
-- Without a target: it ends the loop of a "with" statement that is left early.
local POPENV_WITHOUT_TARGET = 0xF00000

-- Returns nil and the reason if something isn't a known instruction.
function M.decode_instructions(source, pause)
	--: is(source, InstructionsSource); is(pause, Function({}, {}))
	--: returns(Optional(List(game_maker_data.GameMakerInstruction)), String)
	local instruction_bytes, offset = source.instruction_bytes, 0
	local instructions = {} --: is(instructions, List(game_maker_data.GameMakerInstruction))
	while offset < #instruction_bytes do
		if #instructions >= M.MAX_INSTRUCTIONS_PER_CODE_ENTRY then return nil, "the code has too many instructions" end
		if #instructions % 1024 == 1023 then pause() end
		local word = little_endian_numbers.decode_little_endian_uint32(instruction_bytes, offset + 1)
		local operation_byte, type_byte, low_half = math.floor(word / 2 ^ 24), math.floor(word / 65536) % 256, word % 65536
		local operation = OPERATIONS[source.has_old_operation_numbers and NEW_BY_OLD_NUMBER[operation_byte] or not source.has_old_operation_numbers and operation_byte or -1]
		if not operation then return nil, ("the code has an unknown instruction at byte %.0f"):format(offset) end
		local signed_low_half = low_half < 32768 and low_half or low_half - 65536
		local operand_kind = operation.operand_kind
		local first_type, second_type = VALUE_TYPES[type_byte % 16], VALUE_TYPES[math.floor(type_byte / 16)]
		local operand_bytes = 0
		if operand_kind == "call" then operand_bytes = 4
		elseif operand_kind == "pop" then operand_bytes = first_type == "int16" and 0 or 4
		elseif operand_kind == "push" then operand_bytes = (first_type == "double" or first_type == "int64") and 8 or first_type == "int16" and 0 or 4
		elseif operand_kind == "extended" then operand_bytes = first_type == "int32" and 4 or 0 end
		if operand_kind == "push" and first_type ~= "double" and first_type ~= "int64" and first_type ~= "int32" and first_type ~= "variable" and first_type ~= "string" and first_type ~= "int16" then
			return nil, ("the code has an unknown instruction at byte %.0f"):format(offset)
		end
		if offset + 4 + operand_bytes > #instruction_bytes then return nil, "the code ends in an instruction" end
		local operand = operand_bytes > 0 and little_endian_numbers.decode_little_endian_uint32(instruction_bytes, offset + 5) or 0
		local signed_operand = operand < 2 ^ 31 and operand or operand - 2 ^ 32

		local pushed_value, variable_name, function_name, variable_scope, reference_kind, jump_target, operation_number, extended_operand = nil, nil, nil, nil, nil, nil, nil, nil
		--: is(pushed_value, Optional(OneOf(String, Number))); is(variable_name, Optional(String)); is(function_name, Optional(String)); is(variable_scope, Optional(Number))
		--: is(reference_kind, Optional(String)); is(jump_target, Optional(Number)); is(operation_number, Optional(Number)); is(extended_operand, Optional(Number))
		if operand_bytes == 4 and first_type ~= "string" then variable_name, function_name = source.find_reference_names(offset) end
		if operand_kind == "jump" then
			local distance = word % 2 ^ 24
			if distance ~= POPENV_WITHOUT_TARGET or operation.instruction_operation_name ~= "popenv" then
				-- 23 bits with a sign, and 24 in the old format.
				if source.has_old_operation_numbers then distance = distance < 2 ^ 23 and distance or distance - 2 ^ 24
				else distance = (distance + 2 ^ 22) % 2 ^ 23 - 2 ^ 22 end
				jump_target = offset + distance * 4
			end
			first_type, second_type = nil, nil
		elseif operand_kind == "types" then
			if operation.instruction_operation_name == "cmp" then operation_number = source.has_old_operation_numbers and operation_byte - 0x10 or math.floor(low_half / 256)
			elseif operation.instruction_operation_name == "dup" or operation.instruction_operation_name == "callv" then operation_number = low_half end
		elseif operand_kind == "pop" then
			variable_scope = signed_low_half
			if operand_bytes > 0 then reference_kind = VARIABLE_REFERENCE_KINDS[math.floor(operand / 2 ^ 27) * 8] end
		elseif operand_kind == "call" then operation_number = low_half
		elseif operand_kind == "extended" then
			operation_number = signed_low_half
			if operand_bytes > 0 then extended_operand = signed_operand end
		elseif first_type == "double" then pushed_value = little_endian_numbers.decode_little_endian_float64(instruction_bytes, offset + 5)
		elseif first_type == "int64" then pushed_value = little_endian_numbers.decode_little_endian_int64_digits(instruction_bytes, offset + 5, true)
		elseif first_type == "int32" then
			if not variable_name and not function_name then pushed_value = signed_operand end
		elseif first_type == "int16" then pushed_value = signed_low_half
		elseif first_type == "string" then
			local text = source.find_string_by_index(operand)
			if not text then return nil, ("the code uses a text that the file doesn't have, at byte %.0f"):format(offset) end
			pushed_value = text
		else variable_scope, reference_kind = signed_low_half, VARIABLE_REFERENCE_KINDS[math.floor(operand / 2 ^ 27) * 8] end
		instructions[#instructions + 1] = {
			instruction_offset = offset, instruction_operation = operation.instruction_operation_name, first_value_type = first_type, second_value_type = operand_kind ~= "push" and operand_kind ~= "extended" and second_type or nil, pushed_value = pushed_value, referenced_variable_name = variable_name,
			referenced_function_name = function_name, variable_scope = variable_scope, variable_reference_kind = reference_kind, jump_target_offset = jump_target, operation_number = operation_number, extended_operand = extended_operand,
		}
		offset = offset + 4 + operand_bytes
	end
	return instructions, ""
end

return M
