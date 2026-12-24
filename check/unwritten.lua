-- The one place where the translation asks for something that isn't written and doesn't follow directly. Section 5 of
-- docs/types.md will answer here; until then everything asked is an error.
--
-- unwritten(find?) -> ask. find(role, node, file) -> an answer, or nil if there is none:
--   "function"    node: a Function. { params = type[], type_params? = Parameter[] }, with the types of core.lua
--   "parameter"   node: the Id of a parameter. Its type
--   "table"       node: a Table. The type it is made as: a record, a OneOf or a Map
--   "joined"      node: where paths meet, or a name that is assigned. The one type for the values that arrive
--   "value"       node: an expression whose value nothing is known about, and that is used. Its type
-- ask(role, node, file, message, report) -> the answer; or nil, after report(node, message) if there is a message
return function(find)
	return function(role, node, file, message, report)
		local answer = find and find(role, node, file)
		if not answer and message then
			report(node, message)
		end
		return answer
	end
end
