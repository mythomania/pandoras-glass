-- Parts for styles. Each is a style itself, and all are optional.
local s = require("formatting.style")

local M = {}

local at, gap, depth, first, tie, when = s.position_pattern, s.gap, s.depth, s.first_match, s.tie, s.when

M.BLOCKS = "body orelse statements"
M.OPERATORS = "and or && || .. + - * / % ^ == ~= != < > <= >= ?? & | ~ << >> ~>>"
local COMMENTS = "comment long_comment"
local BLOCKS, OPERATORS = M.BLOCKS, M.OPERATORS
-- The tokens and fields that open and end a block.
local OPENERS, ENDERS = ") do repeat then else", "end until else clauses"
local WITH_BLOCKS = "Function While GenericFor NumericFor Do Repeat Clause If"

-- Spaces between tokens where no other rule applies.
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

-- Only the author knows what a comment refers to, so it stays on its line or on a line of its own.
M.comments_stay = first({ gap(at("_", "_", COMMENTS), "keep"), gap(at("_", COMMENTS, "_"), "keep") })

-- The same for annotations. What follows them always begins a line.
M.annotations_stay = when(s.next_is("Annotation"), gap(at("_", "_", BLOCKS), "keep"))

-- Indents a line that begins within a node one step deeper than the line where the node begins.
M.indentation = first({
	depth(at("Chunk Annotation", "_", "_"), "same"),
	depth(at("_", "_", "end until else elseif clauses then do } ) ] -> |"), "same"),
	depth(at("Clause", "if elseif", "_"), "same"),
	depth(at("_", "_", "_"), "deeper"),
})

-- Decides all gaps of an if statement with its branches together, and those of a table with its items.
M.line_break_groups = first({
	s.run(at("If", "clauses", "Clause"), "joined"), s.run(at("Table", "items", "Item"), "joined"),
	-- `a .. b .. c` is right-associative.
	when(s.same_operator(), s.run(at("Binary", "left right", "Binary"), "joined")),
	s.run(at("_", "_", "_"), "apart"),
})

-- Puts a block on lines of its own, unless the condition `flat` holds.
function M.blocks(flat)
	--: is(flat, s.Condition)
	--: returns(s.Style)
	return first({
		-- An empty block.
		gap(at("Function While GenericFor NumericFor Do Repeat Clause If", OPENERS, "end until else"), "space"),
		tie({
			when(flat, first({ gap(at(WITH_BLOCKS, OPENERS, BLOCKS), "space"), gap(at(WITH_BLOCKS, BLOCKS .. " clauses", ENDERS), "space") })),
			gap(at(WITH_BLOCKS, OPENERS, BLOCKS), "line"), gap(at(WITH_BLOCKS, BLOCKS .. " clauses", ENDERS), "line"),
		}),
	})
end

-- Puts each statement on its own line, and keeps single empty lines of the author.
M.author_blanks = gap(at("_", BLOCKS .. " ;", BLOCKS .. " ;"), "line or blank")
-- Puts each statement on its own line, without empty lines.
M.no_blanks = gap(at("_", BLOCKS .. " ;", BLOCKS .. " ;"), "line")
-- Puts an empty line around each statement of the file that takes more than one line. An annotation belongs to what is before it.
function M.blanks_around_long(width)
	--: is(width, Number)
	--: returns(s.Style)
	return first({
		when(s.next_is("Annotation"), gap(at("_", BLOCKS .. " ;", BLOCKS .. " ;"), "line")),
		when(s.any_of({ s.next_spans(width), s.last_spans(width) }), s.blank(at("Chunk", BLOCKS .. " ;", BLOCKS .. " ;"), 1)),
		M.no_blanks,
	})
end

-- Puts the items of a table on its line if they fit, and otherwise fills lines with them. An item that takes several lines gets lines of
-- its own.
function M.filled_tables(width)
	--: is(width, Number)
	--: returns(s.Style)
	return tie({
		when(s.fits(width), first({ gap(at("Table", "{ , ;", "items"), "space"), gap(at("Table", "items , ;", "}"), "space") })),
		gap(at("Table", "{", "items"), "line"), gap(at("Table", "items , ;", "}"), "line"),
		when(s.all_of({ s.next_fits(width), s.not_(s.next_spans(width)), s.not_(s.last_spans(width)) }), gap(at("Table", ", ;", "items"), "space")), gap(at("Table", ", ;", "items"), "line"),
	})
end
-- Puts the items of a table on its line if they fit, and otherwise each on its own line.
function M.listed_tables(width)
	--: is(width, Number)
	--: returns(s.Style)
	return tie({
		when(s.fits(width), first({ gap(at("Table", "{ , ;", "items"), "space"), gap(at("Table", "items , ;", "}"), "space") })),
		gap(at("Table", "{ , ;", "items"), "line"), gap(at("Table", "items , ;", "}"), "line"),
	})
end

-- Up to this number of names stay on one line, however long their values are.
local FEW = 8
-- Continues lists of arguments, values and names on the next line where they don't fit. A function or a table at the end that needs several
-- lines anyway begins on the line of the call.
function M.filled_lists(width)
	--: is(width, Number)
	--: returns(s.Style)
	local where = at("Call MethodCall Return Local Assign GenericFor", ",", "args values names targets vars")
	return tie({ when(s.not_(s.more_than(FEW, "names targets vars")), gap(at("Local Assign GenericFor", ",", "names targets vars"), "space")), when(s.any_of({ s.first_line_fits(width), s.next_fits(width), s.all_of({ s.ends_with("Function Table"), s.last_opens(width), s.next_spans(width) }) }), gap(where, "space")), gap(where, "line") })
end

-- Breaks lines before binary operators: before all of a run of the same operator, or before none.
function M.operators_lead(width)
	--: is(width, Number)
	--: returns(s.Style)
	return tie({ when(s.any_of({ s.first_line_fits(width), s.all_of({ s.ends_with("Function Table"), s.last_opens(width) }) }), gap(at("Binary", "left", OPERATORS), "space")), gap(at("Binary", "left", OPERATORS), "line") })
end

function M.ternaries_lead(width)
	--: is(width, Number)
	--: returns(s.Style)
	return tie({ when(s.fits(width), gap(at("Ternary", "test yes", "? :"), "space")), gap(at("Ternary", "test yes", "? :"), "line") })
end

-- Answers all choices of formatting.spelling, with "keep" for those that are a matter of taste.
M.spelled_as_is = first({
	s.spelling("and", "keep"), s.spelling("or", "keep"), s.spelling("not", "keep"), s.spelling("unequal", "keep"), s.spelling("compound assignment", "="), s.spelling("semicolons", "keep"), s.spelling("annotation semicolons", "keep"),
	s.spelling("table separators", "keep"), s.spelling("last separator", "keep"), s.spelling("strings", "keep"), s.spelling("long strings", "keep"), s.spelling("numbers", "keep"), s.spelling("sole argument", "keep"),
	s.spelling("keys", "keep"), s.spelling("short functions", "keep"), s.spelling("lone parameter", "keep"), s.spelling("no parameters", "keep"), s.spelling("ends of comments", "trimmed"),
	s.spelling("byte order mark", "keep"), s.spelling("line end", "line feed"), s.spelling("indentation", "tab"), s.spelling("annotation indentation", "4 spaces"), s.spelling("tab width", "4"),
})

return M
