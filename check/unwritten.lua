-- The one place where the translation asks for something that isn't written and doesn't follow directly. Section 5 of
-- docs/types.md answers, which is find.lua; tests can answer instead.
--
-- unwritten(find) -> ask. find(role, node, file, key) -> an answer, or nil if there is none. In types, what may be
-- missing is only marked as far as the translation has found it. A type of kind "Unknown" is one that has an error.
--   "function"     node: a Function. { params = type[], results?, slots?, type_params? }, with the types of core.lua
--   "type_params"  key: a definition of locals.lua. The Parameters it is generic in
--   "type_args"    node: where something generic is used. The type for each of its Parameters, or false for any type
--   "parameter"    node: the Id of a parameter. Its type
--   "table"        node: a Table. The type it is made as: a record or a Map
--   "joined"       node: where paths meet; key: the declaration of a local, or "value". One type for what arrives
--   "kept"         one type for all that is put in one place. node, key: a class and a field; a captured local and
--                  "ref"; a loop and a local; a Function and the number of a result
--   "value"        node: an expression whose value nothing is known about, and that is used. Its type
-- ask(role, node, file, message, report, key) -> the answer; or nil, after report(node, message) if there is a message
return function(find)
	return function(role, node, file, message, report, key)
		local answer = find(role, node, file, key)
		if not answer and message then
			report(node, message)
		end
		return answer
	end
end
