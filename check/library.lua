-- The types of the library functions, in the notation of annotations. Lowercase names of one letter stand for any type
-- but nil, a different one for each use.
--   Rest(T), last in a list: any number of further ones     Top: anything, also nil     Ordered: numbers or strings
--   Reads(K, V): a table that is only read       Items(T): a list that is read and changed, but where nothing is removed
--   Iteration: what `pairs` hands to `for`, and nobody else has
--   Format: what no value is, as only the text of a literal format says what fits. patterns.lua reads that
-- A list of types: the one with as many parameters as there are arguments is meant.
-- Those that aren't here are refused: `pcall` and the like, whose results have no type that says enough.
-- A capture of a pattern is a String, or the Number that `()` gives. Which of them is only known of a literal pattern, see
-- patterns.lua; the types here are for the others. A format that isn't a literal can want anything, so there is none.
local CAPTURE = "OneOf(String, Number)"
local REPLACEMENT = "OneOf(String, Number, Reads(" .. CAPTURE .. ", " .. CAPTURE .. "), Function({ Rest(" .. CAPTURE
	.. ") }, { Optional(" .. CAPTURE .. ") }))"

return {
	types = {
		_VERSION = "String",
		assert = "Function({ Optional(a), Rest(b) }, { a, Rest(b) })",
		error = "Function({ Top, Optional(Number) }, {})",
		tostring = "Function({ Top }, { String })",
		type = "Function({ Top }, { String })",
		tonumber = { "Function({ Top }, { Optional(Number) })",
			"Function({ OneOf(String, Number), Optional(Number) }, { Optional(Number) })" },
		next = "Function({ Reads(a, b), Optional(a) }, { Optional(a), Optional(b) })",
		pairs = [[Function({ Reads(a, b) },
			{ Function({ Iteration, Optional(a) }, { Optional(a), Optional(b) }), Iteration, Optional(a) })]],
		ipairs = [[Function({ Reads(Number, b) },
			{ Function({ Iteration, Number }, { Optional(Number), Optional(b) }), Iteration, Number })]],
		-- The list can have gaps.
		unpack = "Function({ Reads(Number, a), Optional(Number), Optional(Number) }, { Rest(Optional(a)) })",
		setmetatable = "Function({ Top, Top }, { Top })",
		attempt = "Function({ Function({}, { a }) }, { Optional(a), Optional(String) })",
		weak_map = "Function({}, { Map(a, b) })",
		["string.byte"] = { "Function({ String }, { Optional(Number) })",
			"Function({ String, Optional(Number) }, { Optional(Number) })",
			"Function({ String, Optional(Number), Optional(Number) }, { Rest(Number) })" },
		["string.char"] = "Function({ Rest(Number) }, { String })",
		["string.find"] = [[Function({ String, String, Optional(Number), Optional(Boolean) },
			{ Optional(Number), Optional(Number), Rest(OneOf(String, Number)) })]],
		["string.format"] = "Function({ Format, Rest(Top) }, { String })",
		["string.gmatch"] = "Function({ String, String }, { Function({ Rest(Top) }, { Rest(" .. CAPTURE .. ") }) })",
		["string.gsub"] = "Function({ String, String, " .. REPLACEMENT .. ", Optional(Number) }, { String, Number })",
		["string.len"] = "Function({ String }, { Number })",
		["string.match"] = "Function({ String, String, Optional(Number) }, { Rest(" .. CAPTURE .. ") })",
		["string.rep"] = "Function({ String, Number, Optional(String) }, { String })",
		["string.sub"] = "Function({ String, Number, Optional(Number) }, { String })",
		-- It fails where it finds nil: at a gap, or if the range goes beyond the list.
		["table.concat"] = [[Function({ Reads(Number, OneOf(String, Number)), Optional(String), Optional(Number),
			Optional(Number) }, { String })]],
		["table.insert"] = { "Function({ Items(a), a }, {})", "Function({ Items(a), Number, a }, {})" },
		["table.move"] = "Function({ Items(a), Number, Number, Number, Optional(Items(a)) }, { Items(a) })",
		["table.remove"] = "Function({ List(a), Optional(Number) }, { Optional(a) })",
		["table.sort"] = { "Function({ Items(Ordered) }, {})", "Function({ Items(a), Function({ a, a }, { Top }) }, {})" },
		["math.huge"] = "Number",
		["math.pi"] = "Number",
		["math.frexp"] = "Function({ Number }, { Number, Number })",
		["math.modf"] = "Function({ Number }, { Number, Number })",
		["math.log"] = { "Function({ Number }, { Number })", "Function({ Number, Number }, { Number })" },
		["bit.tohex"] = { "Function({ Number }, { String })", "Function({ Number, Number }, { String })" },
	},
	-- Many of one type.
	groups = {
		["Function({ Number }, { Number })"] = [[math.abs math.acos math.asin math.atan math.ceil math.cos math.cosh math.deg
			math.exp math.floor math.log10 math.rad math.sin math.sinh math.sqrt math.tan math.tanh bit.bnot bit.bswap
			bit.tobit]],
		["Function({ Number, Number }, { Number })"] = [[math.atan2 math.fmod math.ldexp math.pow bit.arshift bit.lshift
			bit.rol bit.ror bit.rshift]],
		["Function({ Number, Rest(Number) }, { Number })"] = "math.max math.min bit.band bit.bor bit.bxor",
		["Function({ String }, { String })"] = "string.lower string.reverse string.upper",
	},
	-- What a type can't say.
	--   ends: it never returns. asserts: after it, its first argument passes as a condition. makes_instance: it makes an
	--     instance of its second argument, a class. counts: it fails if fewer than so many arguments are passed, also where
	--     nil would do. is_exact: further arguments aren't ignored. gives: only so many results are surely there.
	--     present_together: if the first is there, so are the others up to this one. runs: the argument that is a function
	--     which it may call. changes_items: it assigns items of a list. Any other leaves all tables as they are. pattern,
	--     format: its second or its first argument is one, see patterns.lua
	facts = {
		error = { ends = true },
		assert = { asserts = true, counts = 1 },
		setmetatable = { makes_instance = true },
		tostring = { counts = 1 },
		tonumber = { counts = 1 },
		next = { gives = 1, present_together = 2 },
		type = { counts = 1 },
		["table.concat"] = { is_exact = true },
		["table.insert"] = { counts = 2, is_exact = true, changes_items = true },
		["table.move"] = { changes_items = true },
		["table.remove"] = { changes_items = true, gives = 0 },
		["table.sort"] = { changes_items = true, runs = 2 },
		attempt = { runs = 1, gives = 1 },
		["string.byte"] = { gives = 0 },
		["string.find"] = { pattern = "find", gives = 1 },
		["string.match"] = { pattern = "match", gives = 1 },
		["string.gmatch"] = { pattern = "gmatch" },
		["string.gsub"] = { pattern = "gsub", runs = 3 },
		["string.format"] = { format = true },
	},
	instead = { pcall = "'attempt'", xpcall = "'attempt'", rawget = "'t[k]'", rawset = "'t[k] = v'", rawequal = "'=='",
		select = "a list" },
}
