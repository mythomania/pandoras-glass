-- How this repository is written. A style is a value: to change it, change a line here. formatting.style_components has the parts, and formatting.style says what they are made of.
local pieces = require("formatting.style_components")
local s = require("formatting.style")

local at, gap = s.position_pattern, s.gap
local WIDTH = 120

return s.first_match({
	pieces.comments_stay, pieces.annotations_stay,
	-- As many as fit on a line of `is(a, A); is(b, B)`. What declares a type has its own.
	s.when(s.all_of({ s.last_is("CallStatement"), s.next_is("CallStatement"), s.next_fits(WIDTH) }), gap(at("Annotation", "statements ;", "statements ;"), "space")),
	gap(at("Annotation", "statements ;", "statements ;"), "line"), s.spelling("annotation semicolons", "on one line"),
	-- A block goes on its own lines when it holds more than one statement or another block, or doesn't fit.
	pieces.blocks(s.all_of({ s.no(s.more_than(1, pieces.BLOCKS)), s.no(s.has_block()), s.fits(WIDTH) })),
	-- Empty lines between statements: those of the author. By a rule instead: pieces.blanks_around_long(WIDTH)
	pieces.author_blanks,
	-- The fields of a declared type that doesn't fit have a line each. All other tables have as many items on a line as fit.
	s.when(s.all_of({ s.in_annotation(), s.more_than(0, "key") }), pieces.listed_tables(WIDTH)), pieces.filled_tables(WIDTH),
	pieces.filled_lists(WIDTH), pieces.operators_lead(WIDTH), pieces.ternaries_lead(WIDTH),
	gap(at("Call MethodCall", "(", "args"), "none"),
	pieces.usual_spaces, pieces.indentation, pieces.line_break_groups,
	s.spelling("strings", "double"), s.spelling("long strings", "for escapes"), s.spelling("sole argument", "parentheses"), s.spelling("keys", "names"),
	s.spelling("semicolons", "needed"), s.spelling("table separators", ","), s.spelling("last separator", "on lines"), s.spelling("byte order mark", "none"),
	s.spelling("and", "and"), s.spelling("or", "or"), s.spelling("not", "not"), s.spelling("unequal", "~="),
	pieces.spelled_as_is,
})
