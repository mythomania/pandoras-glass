-- provided(outside) -> { globals, modules }, as names.lua wants it: what exists inside, and what section 3 of
-- docs/types.md puts in place of functions that it refuses, which only the tests have so far: see library.lua.
return function(outside)
	local globals = { attempt = true, weak_map = true, caretaker = true, membrane = true, texts = true, finally = true }
	for name, value in pairs(outside.names.globals) do
		globals[name] = value
	end
	return { globals = globals, modules = outside.names.modules }
end
