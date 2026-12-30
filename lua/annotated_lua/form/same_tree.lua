-- Whether two syntax trees are the same program except for renamed fields. For functions with more than 256 constants, where LuaJIT chooses other
-- instructions if a renamed field makes the number of different constants change, so that form/same.lua finds a difference that isn't one.
--
-- same_tree(before, after, renames) -> whether they are the same, except that renames[name before] is the name after:
--   in code, of a field that is written as a bare name (`a.b`, `{ b = 1 }`, `a:b()`); in annotations, of any name
local syntax = require("annotated_lua.syntax")

return function(before, after, renames)
	-- can_differ: this node is such a name
	local function is_same(first, second, can_differ, is_annotation)
		if first.type ~= second.type then return false end
		for _, field in ipairs(syntax.written[first.type]) do
			local value, other_value = first[field], second[field]
			if value ~= other_value then
				local is_name = field == "name" and is_annotation or field == "value" and first.type == "String" and can_differ
				if not is_name or renames[value] ~= other_value then return false end
			end
		end
		is_annotation = is_annotation or first.type == "Annotation"
		for _, field in ipairs(syntax.children[first.type]) do
			local child, other_child = first[field], second[field]
			if (child == nil) ~= (other_child == nil) then return false end
			if child and child.type then
				local is_field_name = field == "key" and first.named == true or field == "method"
				if not is_same(child, other_child, is_field_name, is_annotation) then return false end
			elseif child then
				if #child ~= #other_child then return false end
				for index = 1, #child do
					if not is_same(child[index], other_child[index], false, is_annotation) then return false end
				end
			end
		end
		return true
	end
	return is_same(before, after, false, false)
end
