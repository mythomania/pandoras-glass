-- What lua_library.lua can't say of the library functions, as no signature could: what the checker does itself where they are called.
return {
	-- ends: it never returns.
	-- asserts: after it, its first argument passes as a condition. What a call says of the code behind it has no notation.
	-- makes_instance: it makes an instance of its second argument, a class, which is a type that the call makes.
	-- counts: it fails if fewer arguments are passed, although nil would do. Of the others, that follows from a parameter that takes `Top` or a letter.
	-- is_exact: further arguments aren't ignored: a call that gives more than one value makes LuaJIT fail or do something else.
	-- gives: only so many results are surely there. The rest is missing rather than nil, which counts where they are handed on, as in `tostring(("").byte(""))`.
	-- pattern, format: its second or its first argument is one. What is written there says what the call takes and gives, see patterns.lua.
	facts = {
		error = { ends = true },
		assert = { asserts = true, counts = 1 },
		setmetatable = { makes_instance = true },
		next = { gives = 1 },
		["table.concat"] = { is_exact = true },
		["table.insert"] = { is_exact = true },
		["table.remove"] = { gives = 0 },
		attempt = { gives = 1 },
		["string.byte"] = { gives = 0 },
		["string.find"] = { pattern = "find", gives = 1 },
		["string.match"] = { pattern = "match", gives = 1 },
		["string.gmatch"] = { pattern = "gmatch" },
		["string.gsub"] = { pattern = "gsub" },
		["string.format"] = { format = true },
	},
	instead = { pcall = "'attempt'", xpcall = "'attempt'", rawget = "'t[k]'", rawset = "'t[k] = v'", rawequal = "'=='",
		select = "a list" },
}
