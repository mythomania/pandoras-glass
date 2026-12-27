-- Which locals that stand for a required file are only used to read fields of what it returns, so that the file that
-- requires it depends on those fields alone: see kept.lua.
--
-- uses(chunk, names) -> { [call of require] = keys }. names: the result of check/names.lua. keys: the sorted keys that are
--   read, for a call that is the one value of `local name = require(...)` outside annotations, if every use of that name
--   is the object of an Index with a key written as a string, which is neither assigned to nor defined as a function.
--   Any other use can hand on or change the whole value, so such a call has no entry.
local children = require("syntax").children
local deep = require("deep")

return function(chunk, names)
	local declarations, required = names.declarations, {}
	for _, one in ipairs(names.requires) do
		required[one.call] = true
	end
	-- keys[declaration] = { [key] = true }, or false once it is used in another way; calls[declaration]: its `require`
	local keys, calls = {}, {}

	-- visit(node, above, is_target): above: the node that has it. is_target: `above` assigns to it or defines it
	local function walk_all(visit)
		local walk
		walk = deep(function(node, above, is_target, in_annotation)
			local kind = node.type
			visit(node, above, is_target, in_annotation)
			in_annotation = in_annotation or kind == "Annotation"
			for _, field in ipairs(children[kind]) do
				local value = node[field]
				local targets = kind == "Assign" and field == "targets"
					or (kind == "CompoundAssign" or kind == "FunctionDecl") and field == "target"
				if value and value.type then
					-- What an Index is for counts for the name that it is read of.
					walk(value, node, targets or kind == "Index" and field == "object" and is_target, in_annotation)
				elseif value then
					for index = 1, #value do
						walk(value[index], node, targets, in_annotation)
					end
				end
			end
		end)
		walk(chunk, nil, false, false)
	end

	-- The locals first: an annotation can stand before the local that it names.
	walk_all(function(node, _, _, in_annotation)
		if node.type == "Local" and not in_annotation and #node.names == 1 and #node.values == 1 and required[node.values[1]] then
			keys[node.names[1]], calls[node.names[1]] = {}, node.values[1]
		end
	end)
	walk_all(function(node, above, is_target)
		local declaration = node.type == "Name" and declarations[node]
		if keys[declaration] then
			local is_read = above.type == "Index" and above.object == node and above.key.type == "String"
				and not above.safe and not is_target
			if is_read then
				keys[declaration][above.key.value] = true
			else
				keys[declaration] = false
			end
		end
	end)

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
