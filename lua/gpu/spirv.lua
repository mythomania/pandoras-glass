-- What a compiled shader says of itself, compared with gpu.interface. The
-- card's process asks before it hands one to the driver, so that the two sides
-- can't disagree.
--
--   wrong(code, stage, like) -> nil, or what is wrong with it. code: SPIR-V as a
--     String; stage: "vertex" or "fragment"; like: what it is compared with,
--     gpu.interface if nil:
--       bindings, constants, reals: as gpu.interface has them
--       between: what goes from the vertex stage to the fragment stage, by
--         location from 0: 0 for a whole number, or how many floats a vector has
--       built_ins: those that the fragment stage may read besides gl_FragCoord
--
-- https://registry.khronos.org/SPIR-V/specs/unified1/SPIRV.html, sections 2.3
-- and 3
local interface = require("gpu.interface")
local endless = require("gpu.loops")

-- Instructions
local CAPABILITY, EXTENSION, ENTRY, MODE, INT, FLOAT, VECTOR, IMAGE, STRUCT, POINTER, VARIABLE, DECORATE, DECORATE_MEMBER = 17, 10, 15, 16, 21, 22, 23, 25, 30, 32,
	59, 71, 72
-- Shader and ImageQuery, which are always there: https://docs.vulkan.org/spec/latest/appendices/spirvenv.html
local CAPABILITIES = { [1] = true, [50] = true }
local ALLOWED_MODES = { [7] = true } -- OriginUpperLeft
local ENTRIES = { vertex = 0, fragment = 4 }
-- Decorations
local BINDING, SET, OFFSET, NOT_WRITABLE, LOCATION, BUILT_IN = 33, 34, 35, 24, 30, 11
-- Storage classes: textures, what goes in and out, push constants, storage buffers, and what is only within
local TEXTURE, INPUT, OUTPUT, CONSTANT, STORAGE = 0, 1, 3, 9, 12
local WITHIN = { [6] = true, [7] = true }
local BUILT_INS = { vertex = { [0] = true, [1] = true, [3] = true, [4] = true, [42] = true, [43] = true }, fragment = { [15] = true } }

--: Variable = { id = Number, type = Number, storage = Number }
--: Type = { op = Number, words = List(Number) }
--: Like = { bindings = List(String), constants = List(String), reals = List(String), between = List(Number), built_ins = Set(Number) }

local M = {}

function M.wrong(code, stage, like)
	--: is(code, String)
	--: is(stage, String)
	--: is(like, Optional(Like))
	local bindings, whole, real = like and like.bindings or interface.bindings, #(like and like.constants or interface.constants), #(like and like.reals or interface.reals)
	local between, built_ins = like and like.between or { 0 }, like and like.built_ins or {}
	--: is(between, List(Number)); is(built_ins, Set(Number))
	local function word(index)
		local a, b, c, d = code:byte(4 * index + 1, 4 * index + 4)
		return (a or 0) + (b or 0) * 256 + (c or 0) * 65536 + (d or 0) * 16777216
	end
	local size = #code / 4
	if size < 5 or size % 1 ~= 0 or word(0) ~= 0x07230203 then return "it's no SPIR-V" end
	if word(1) > 0x10300 then return "it's newer than SPIR-V 1.3, which Vulkan 1.1 has" end
	local words = {}
	--: is(words, List(Number))
	for index = 0, size - 1 do words[index + 1] = word(index) end
	local why = endless(words)
	if why then return "it might not end: " .. why end
	local types, variables, decorated, members, entries = {}, {}, {}, {}, 0
	--: is(types, Map(Number, Type))
	--: is(variables, List(Variable))
	--: is(decorated, Map(Number, Map(Number, Number)))
	--: is(members, Map(Number, Map(Number, Map(Number, Number))))
	local function decorations(map, id)
		--: is(map, Map(Number, Map(Number, Number)))
		local own = map[id]
		if not own then
			own = {}
			map[id] = own
		end
		return own
	end
	local at = 5
	while at < size do
		local first = word(at)
		local op, length = first % 65536, math.floor(first / 65536)
		if length == 0 or at + length > size then return "it isn't whole" end
		if op == CAPABILITY and not CAPABILITIES[word(at + 1)] then
			return "it needs the capability " .. word(at + 1)
		elseif op == EXTENSION then
			return "it needs an extension"
		elseif op == ENTRY then
			entries = entries + 1
			if word(at + 1) ~= ENTRIES[stage] or code:sub(4 * at + 13, 4 * at + 17) ~= "main\0" then return "it doesn't begin in main for this stage" end
		elseif op == MODE and not ALLOWED_MODES[word(at + 2)] then
			return "it has the execution mode " .. word(at + 2)
		elseif op == INT or op == FLOAT or op == VECTOR or op == IMAGE or op == STRUCT or op == POINTER then
			local words = {}
			--: is(words, List(Number))
			for index = 2, length - 1 do words[#words + 1] = word(at + index) end
			types[word(at + 1)] = { op = op, words = words }
			if (op == INT or op == FLOAT) and words[1] ~= 32 then return "it has numbers of another size than 32 bits" end
		elseif op == VARIABLE then
			variables[#variables + 1] = { type = word(at + 1), id = word(at + 2), storage = word(at + 3) }
		elseif op == DECORATE then
			decorations(decorated, word(at + 1))[word(at + 2)] = length > 3 and word(at + 3) or 0
		elseif op == DECORATE_MEMBER then
			local own = members[word(at + 1)]
			if not own then
				own = {}
				members[word(at + 1)] = own
			end
			decorations(own, word(at + 2))[word(at + 3)] = length > 4 and word(at + 4) or 0
		end
		at = at + length
	end
	if entries ~= 1 then return "it has " .. entries .. " entry points" end
	for _, variable in ipairs(variables) do
		local about = decorations(decorated, variable.id)
		local pointer = types[variable.type]
		local id = pointer and pointer.words[2] or 0
		local inner, own = types[id], members[id] or {}
		if variable.storage == STORAGE or variable.storage == TEXTURE then
			local binding = about[BINDING] or -1
			if about[SET] ~= 0 or not bindings[binding + 1] then return "it has a binding " .. binding .. " that isn't there" end
			if (binding == 0) ~= (variable.storage == STORAGE) then return "its binding " .. binding .. " is something else" end
			if binding == 0 then
				if not (own[0] and own[0][NOT_WRITABLE] or about[NOT_WRITABLE]) then return "it could write to the records" end
			elseif not inner or inner.op ~= IMAGE or inner.words[2] ~= 1 or inner.words[4] ~= 0 or inner.words[5] ~= 0 or inner.words[6] ~= 1 then
				return "its binding " .. binding .. " is no texture with two dimensions"
			end
		elseif variable.storage == CONSTANT then
			if not inner or inner.op ~= STRUCT or #inner.words ~= whole + real then return "it has other push constants" end
			for index, type in ipairs(inner.words) do
				local one, where = types[type], own[index - 1]
				if not one or one.op ~= (index <= whole and INT or FLOAT) or not where or where[OFFSET] ~= 4 * (index - 1) then return "its push constants lie elsewhere" end
			end
		elseif variable.storage == INPUT or variable.storage == OUTPUT then
			local from_vertex = (variable.storage == OUTPUT) == (stage == "vertex")
			local built_in = about[BUILT_IN]
			if built_in then
				if not (BUILT_INS[stage] or {})[built_in] and not (stage == "fragment" and built_ins[built_in]) then return "it uses the built-in " .. built_in end
			elseif own[0] and own[0][BUILT_IN] then
				-- The block with gl_Position, which may have more.
			elseif stage == "vertex" and not from_vertex or not about[LOCATION] or not (from_vertex and between[about[LOCATION] + 1] or about[LOCATION] == 0) then
				return "it takes or gives something at another location"
			elseif from_vertex and not inner then
				return "what goes from one stage to the next has no type"
			elseif from_vertex and inner and (between[about[LOCATION] + 1] == 0 and inner.op ~= INT
				or between[about[LOCATION] + 1] ~= 0 and (inner.op ~= VECTOR or inner.words[2] ~= between[about[LOCATION] + 1])) then
				return "what goes from one stage to the next is of another type"
			elseif not from_vertex and (not inner or inner.op ~= VECTOR or inner.words[2] ~= 4) then
				return "what comes out is no color"
			end
		elseif not WITHIN[variable.storage] then
			return "it has a variable of the storage class " .. variable.storage
		end
	end
	return nil
end
--: is_function(M.wrong, { String, String, Optional(Like) }, { Optional(String) })

return M
