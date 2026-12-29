-- Which locals that stand for a required file are only used to read fields of what it returns, so that the file that
-- requires it depends on those fields alone: see kept.lua.
--
-- uses(chunk, names) -> { [call of require] = keys }. names: the result of lua/annotated_lua/names.lua. keys: the sorted keys that are
--   read, for a call that is the one value of `local name = require(...)` outside annotations, if every use of that name
--   is the object of an Index with a key written as a string, which is neither assigned to nor defined as a function.
--   Any other use can hand on or change the whole value, so such a call has no entry.
local children = require("annotated_lua.syntax").children

return function(chunk, names)
	local declarations, required = names.declarations, {}
	for _, one in ipairs(names.requires) do
		required[one.call] = true
	end
	-- keys[declaration] = { [key] = true }, or false once it is used in another way; calls[declaration]: its `require`
	local keys, calls = {}, {}

	-- early[declaration]: the uses in annotations that stand before the local that they name: the key that each reads,
	-- or false for another use. All other uses of a local come after it.
	local early = {}
	local function use(declaration, key)
		if key and keys[declaration] then
			keys[declaration][key] = true
		else
			keys[declaration] = false
		end
	end
	-- Those still to visit, the last first: each node with the node that has it, whether that one assigns to it or
	-- defines it, and whether it is in an annotation. A node is visited before those that stand behind it.
	local nodes, aboves, are_targets, in_annotations, top = { chunk }, {}, { false }, { false }, 1
	while top > 0 do
		local node, above, is_target, in_annotation = nodes[top], aboves[top], are_targets[top], in_annotations[top]
		nodes[top], aboves[top] = nil, nil
		top = top - 1
		local kind = node.type
		if kind == "Local" then
			local name = node.names[1]
			if not in_annotation and #node.names == 1 and #node.values == 1 and required[node.values[1]] then
				keys[name], calls[name] = {}, node.values[1]
				for _, key in ipairs(early[name] or {}) do
					use(name, key)
				end
			end
		elseif kind == "Name" then
			local declaration = declarations[node]
			if declaration and (keys[declaration] ~= nil or in_annotation) then
				local key = above.type == "Index" and above.object == node and above.key.type == "String" and not above.safe
					and not is_target and above.key.value
				if keys[declaration] ~= nil then
					use(declaration, key)
				else
					local list = early[declaration] or {}
					early[declaration], list[#list + 1] = list, key or false
				end
			end
		end
		in_annotation = in_annotation or kind == "Annotation"
		local fields = children[kind]
		for at = #fields, 1, -1 do
			local field = fields[at]
			local value = node[field]
			local targets = kind == "Assign" and field == "targets"
				or (kind == "CompoundAssign" or kind == "FunctionDecl") and field == "target"
			if value and value.type then
				top = top + 1
				-- What an Index is for counts for the name that it is read of.
				nodes[top], aboves[top], are_targets[top], in_annotations[top] = value, node,
					targets or kind == "Index" and field == "object" and is_target or false, in_annotation
			elseif value then
				for index = #value, 1, -1 do
					top = top + 1
					nodes[top], aboves[top], are_targets[top], in_annotations[top] = value[index], node, targets or false, in_annotation
				end
			end
		end
	end

	local found = {}
	for declaration, read in pairs(keys) do
		if read then
			local list = {}
			for key in pairs(read) do
				list[#list + 1] = key
			end
			table.sort(list)
			found[calls[declaration]] = list
		end
	end
	return found
end
