-- Parts that styles are made of. Each is a style itself, and none has to use any of them.
local s = require("formatting.style")

local M = {}

local at, gap, depth, first, tie, when = s.at, s.gap, s.depth, s.first, s.tie, s.when

M.BLOCKS = "body orelse statements"
M.OPERATORS = "and or && || .. + - * / % ^ == ~= != < > <= >= ?? & | ~ << >> ~>>"
local COMMENTS = "comment long_comment"
local BLOCKS, OPERATORS = M.BLOCKS, M.OPERATORS
-- What opens and what ends a block.
local OPENERS, ENDERS = ") do repeat then else", "end until else clauses"
local WITH_BLOCKS = "Function While GenericFor NumericFor Do Repeat Clause If"

-- One space, or none, where nothing else is said.
M.usual_spaces = first({
	gap(at("_", "_", ", ;"), "none"), gap(at("_", ", ;", "_"), "space"),
	gap(at("Call MethodCall Index Paren Label", "_", "_"), "none"),
	gap(at("Item", "[", "key"), "none"), gap(at("Item", "key", "]"), "none"), gap(at("Item", "_", "_"), "space"),
	gap(at("Function", "||", "->"), "space"), gap(at("Function", "| params ...", "->"), "space"), gap(at("Function", "->", "do body"), "space"),
	gap(at("Function", "| ( function", "| params ... ( )"), "none"), gap(at("Function", "params ...", "| )"), "none"), gap(at("FunctionDecl LocalFunction", "_", "func"), "none"),
	gap(at("Unary", "not", "operand"), "space"), gap(at("Unary", "# - ~ !", "operand"), "none"),
	gap(at("Table", "{", "}"), "none"), gap(at("Table", "_", "_"), "space"),
	gap(at("Binary Ternary Local LocalFunction FunctionDecl Assign CompoundAssign Return Goto Clause If While Repeat Do GenericFor NumericFor Function", "_", "_"), "space"),
	gap(at("Annotation", "annotation", "_"), "space"), gap(at("Annotation", "_", "_"), "space"),
	gap(at("Chunk", "byte_order_mark", "_"), "none"), gap(at("Chunk", "_", "end_of_source"), "line"), gap(at("Chunk", "first_line line_directive", "_"), "line"),
})

-- Only their author knows what a comment is about, so it stays on its line or on its own.
M.comments_stay = first({ gap(at("_", "_", COMMENTS), "keep"), gap(at("_", COMMENTS, "_"), "keep") })

-- An annotation too, but what comes after it begins a line in any case.
M.annotations_stay = when(s.next_is("Annotation"), gap(at("_", "_", BLOCKS), "keep"))

-- A line that begins inside of something is a step deeper than the line where that begins.
M.steps = first({
	depth(at("Chunk Annotation", "_", "_"), "same"),
	depth(at("_", "_", "end until else elseif clauses then do } ) ] -> |"), "same"),
	depth(at("Clause", "if elseif", "_"), "same"),
	depth(at("_", "_", "_"), "deeper"),
})

-- Of a statement with its branches and of a table with its items, all gaps are decided together.
M.parts = first({
	s.run(at("If", "clauses", "Clause"), "joined"), s.run(at("Table", "items", "Item"), "joined"),
	-- `a .. b .. c` is read from the right.
	when(s.same_operator(), s.run(at("Binary", "left right", "Binary"), "joined")),
	s.run(at("_", "_", "_"), "apart"),
})

-- A block on lines of its own, unless `flat` holds.
function M.blocks(flat)
	--: is(flat, s.Condition)
	return first({
		-- An empty one
		gap(at("Function While GenericFor NumericFor Do Repeat Clause If", OPENERS, "end until else"), "space"),
		tie({
			when(flat, first({ gap(at(WITH_BLOCKS, OPENERS, BLOCKS), "space"), gap(at(WITH_BLOCKS, BLOCKS .. " clauses", ENDERS), "space") })),
			gap(at(WITH_BLOCKS, OPENERS, BLOCKS), "line"), gap(at(WITH_BLOCKS, BLOCKS .. " clauses", ENDERS), "line"),
		}),
	})
end
--: is_function(M.blocks, { s.Condition }, { s.Style })

-- Statements on lines of their own, with the author's empty lines, one at a time.
M.author_blanks = gap(at("_", BLOCKS .. " ;", BLOCKS .. " ;"), "line or blank")
-- Or none.
M.no_blanks = gap(at("_", BLOCKS .. " ;", BLOCKS .. " ;"), "line")
-- Or one around each function and other statement of the file that takes more than a line. An annotation belongs to what is before it.
function M.blanks_around_long(width)
	--: is(width, Number)
	return first({
		when(s.next_is("Annotation"), gap(at("_", BLOCKS .. " ;", BLOCKS .. " ;"), "line")),
		when(s.any({ s.next_spans(width), s.last_spans(width) }), s.blank(at("Chunk", BLOCKS .. " ;", BLOCKS .. " ;"), 1)),
		M.no_blanks,
	})
end
--: is_function(M.blanks_around_long, { Number }, { s.Style })

-- The items of a table on its line if they fit, or as many on each line as do. One that takes several lines has them for itself.
function M.filled_tables(width)
	--: is(width, Number)
	return tie({
		when(s.fits(width), first({ gap(at("Table", "{ , ;", "items"), "space"), gap(at("Table", "items , ;", "}"), "space") })),
		gap(at("Table", "{", "items"), "line"), gap(at("Table", "items , ;", "}"), "line"),
		when(s.all({ s.next_fits(width), s.no(s.next_spans(width)), s.no(s.last_spans(width)) }), gap(at("Table", ", ;", "items"), "space")), gap(at("Table", ", ;", "items"), "line"),
	})
end
--: is_function(M.filled_tables, { Number }, { s.Style })
-- Or each on its own.
function M.listed_tables(width)
	--: is(width, Number)
	return tie({
		when(s.fits(width), first({ gap(at("Table", "{ , ;", "items"), "space"), gap(at("Table", "items , ;", "}"), "space") })),
		gap(at("Table", "{ , ;", "items"), "line"), gap(at("Table", "items , ;", "}"), "line"),
	})
end
--: is_function(M.listed_tables, { Number }, { s.Style })

-- So many names stand on one line, however long what they are given is.
local FEW = 8
-- What is given to a call goes on, on the next line, where it doesn't fit; but a function or a table at the end that needs several lines anyway begins on the line of the call.
function M.filled_lists(width)
	--: is(width, Number)
	local where = at("Call MethodCall Return Local Assign GenericFor", ",", "args values names targets vars")
	return tie({ when(s.no(s.more_than(FEW, "names targets vars")), gap(at("Local Assign GenericFor", ",", "names targets vars"), "space")), when(s.any({ s.first_line_fits(width), s.next_fits(width), s.all({ s.ends_with("Function Table"), s.last_opens(width), s.next_spans(width) }) }), gap(where, "space")), gap(where, "line") })
end
--: is_function(M.filled_lists, { Number }, { s.Style })

-- A line begins with the operator. All of a run do, or none.
function M.operators_lead(width)
	--: is(width, Number)
	return tie({ when(s.any({ s.first_line_fits(width), s.all({ s.ends_with("Function Table"), s.last_opens(width) }) }), gap(at("Binary", "left", OPERATORS), "space")), gap(at("Binary", "left", OPERATORS), "line") })
end
--: is_function(M.operators_lead, { Number }, { s.Style })

function M.ternaries_lead(width)
	--: is(width, Number)
	return tie({ when(s.fits(width), gap(at("Ternary", "test yes", "? :"), "space")), gap(at("Ternary", "test yes", "? :"), "line") })
end
--: is_function(M.ternaries_lead, { Number }, { s.Style })

-- What only changes how a thing is written stays as it is.
M.spelled_as_is = first({
	s.spelling("and", "keep"), s.spelling("or", "keep"), s.spelling("not", "keep"), s.spelling("unequal", "keep"), s.spelling("compound assignment", "="), s.spelling("semicolons", "keep"), s.spelling("annotation semicolons", "keep"),
	s.spelling("table separators", "keep"), s.spelling("last separator", "keep"), s.spelling("strings", "keep"), s.spelling("long strings", "keep"), s.spelling("numbers", "keep"), s.spelling("sole argument", "keep"),
	s.spelling("keys", "keep"), s.spelling("short functions", "keep"), s.spelling("lone parameter", "keep"), s.spelling("no parameters", "keep"), s.spelling("ends of comments", "trimmed"),
	s.spelling("byte order mark", "keep"), s.spelling("line end", "line feed"), s.spelling("indentation", "tab"), s.spelling("annotation indentation", "4 spaces"), s.spelling("tab width", "4"),
})

return M
