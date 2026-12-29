-- Whether two texts are the same program, for all that formatting may change.
--
--   comparing.difference(one, other, tokens) -> nil, or what differs, for people. Both read with what their nodes say
-- The same: the tree, with annotations, but not how a thing is written where the tree says that; and the comments, each in the same place among the nodes. The value of a number in the tree is only the double nearest
-- to it, so lua/annotated_lua/flat.lua gives the digits of the others. What the program does is LuaJIT's to say, by its bytecode: formatting.formatter asks that, too.
local programs = require("formatting.program")

local M = {}

-- Each comment, or other thing around the code, with how many nodes begin before it.
local function beside(program, tokens)
	--: is(program, programs.Program); is(tokens, Map(String, Number))
	local out, node = {}, 1 --: is(out, List(String))
	local is_beside = {} --: is(is_beside, Set(Number))
	for _, name in ipairs({ "comment", "long_comment", "line_directive", "first_line" }) do is_beside[tokens[name] or 0] = true end
	for t, kind in ipairs(program.kinds) do
		if is_beside[kind] then
			local from = (program.ends[t - 1] or 0) + 1
			while (program.node_from[node] or from) < from do node = node + 1 end
			out[#out + 1] = node .. " " .. program.source:sub(from, program.ends[t]):gsub("\r\n", "\n"):gsub("%s+$", "")
		end
	end
	return out
end
--: is_function(beside, { programs.Program, Map(String, Number) }, { List(String) })

local function line_of(program, node)
	--: is(program, programs.Program); is(node, Number)
	local _, lines = program.source:sub(1, program.node_from[node] or 1):gsub("\n", "")
	return lines + 1
end
--: is_function(line_of, { programs.Program, Number }, { Number })

function M.difference(one, other, tokens)
	--: is(one, programs.Program); is(other, programs.Program); is(tokens, Map(String, Number))
	for node = 1, math.max(#one.node_kind, #other.node_kind) do
		if one.node_kind[node] ~= other.node_kind[node] or one.node_parent[node] ~= other.node_parent[node] or one.node_field[node] ~= other.node_field[node] or one.node_said[node] ~= other.node_said[node] then
			return "the tree would be another one from line " .. line_of(one, math.min(node, #one.node_kind)) .. " on"
		end
	end
	local comments, others = beside(one, tokens), beside(other, tokens)
	for index = 1, math.max(#comments, #others) do
		if comments[index] ~= others[index] then return "a comment would be another one or elsewhere: " .. (comments[index] or others[index] or ""):gsub("^%d+ ", ""):sub(1, 60) end
	end
	return nil
end
--: is_function(M.difference, { programs.Program, programs.Program, Map(String, Number) }, { Optional(String) })

return M
