-- Regular expressions (text.regular_expression).
local handed = require("pdog_tests.handed")
local pattern = require("text.regular_expression")
local support = ... or error("lua/pdog_tests/run.lua runs this", 0)
--: is(support, handed.Support)
local eq = support.eq
local T = {}

-- The first match from an offset on.
local function first(expression, text, start_byte)
	--: is(expression, pattern.RegularExpression); is(text, String); is(start_byte, Number)
	--: returns(Optional(pattern.Match))
	return (expression.search_text(text, function() return true end)(start_byte, math.huge))
end

-- All matches, as texts of the original, separated by "|".
local function all(source, text, ignores_case)
	local one, why = pattern.new(source, ignores_case or false)
	assert(one, why or "")
	local seen, out, at = pattern.prepare_search_text(text, ignores_case or false), {}, 0
	local find_next = one.search_text(seen, function() return true end)
	while at <= #text do
		local match = find_next(at, math.huge)
		if not match then break end
		out[#out + 1] = text:sub(match.start_byte + 1, match.end_byte)
		at = math.max(match.end_byte, match.start_byte + 1)
	end
	return table.concat(out, "|")
end

function T.what_it_finds()
	eq(all("a.c", "abc a\nc aéc"), "abc|aéc")
	eq(all("[a-c]+", "abcd cab"), "abc|cab")
	eq(all("[^a-c ]+", "abcd éx"), "d|éx")
	eq(all("\\d{2,3}", "1 12 1234"), "12|123")
	eq(all("\\w+", "naïve été_1, ok"), "naïve|été_1|ok")
	eq(all("\\bcat\\b", "cat concat cat."), "cat|cat")
	eq(all("^\\s*x$", "x\n  x\nxy\r\nx"), "x|  x|x")
	eq(all("a|ab|abc", "abc"), "a")
	eq(all("(?:ab)+", "ababa"), "ab" .. "ab")
	eq(all("<.+>", "<a><b>"), "<a><b>") eq(all("<.+?>", "<a><b>"), "<a>|<b>")
	eq(all("\\u00e9\\x41\\.", "éA. éAb"), "éA.")
	eq(all("[\\d.-]+", "a-1.5b"), "-1.5")
	eq(all("a{,2}", "a{,2}"), "a{,2}")
end

function T.capitals()
	eq(all("éCOLE", "École école ÉCOLE", true), "École|école|ÉCOLE")
	eq(all("[A-Z]+", "abC1", true), "abC") eq(all("[A-Z]+", "abC1"), "C")
	-- The same places, also where small letters would have another length.
	eq(#pattern.prepare_search_text("Straße İx ﬁ", true), #"Straße İx ﬁ")
	eq(all("σοφός", "ΣΟΦΌΣ σοφός", true), "ΣΟΦΌΣ|σοφός")
end

function T.groups()
	local match = assert(first(assert((pattern.new("(\\w+)=(\\d+)|(x)", false))), "a b=12", 0))
	local name, number = assert(match.groups[1]), assert(match.groups[2])
	eq(match.start_byte, 2) eq(name.end_byte, 3) eq(number.start_byte, 4) eq(match.groups[3] == nil, true)
	-- What a branch saved that led nowhere isn't there afterwards.
	eq(assert(first(assert((pattern.new("(?:(a)b|ac)", false))), "ac", 0)).groups[1] == nil, true)
	eq(assert((pattern.new("hel+o wor", false))).required_text, "o wor") eq(assert((pattern.new("a|b", false))).required_text, nil)
end

function T.what_is_wrong()
	for _, source in ipairs({ "(", ")", "[a", "*a", "a**", "a\\", "(?=a)", "(a)\\1", "[z-a]", "a{3,2}", "a{2000}", "((a{1000}){1000})" }) do
		local one, why = pattern.new(source, false)
		assert(not one and why and why ~= "", source)
	end
end

-- With backtracking alone these would take years.
function T.never_long()
	eq(all("(a*)*b", ("a"):rep(20000)), "") eq(all("(a|a)*b", ("a"):rep(20000)), "") eq(all("(x+x+)+y", ("x"):rep(20000)), "")
	eq(assert(first(assert((pattern.new("(a*)*", false))), "aab", 0)).end_byte, 2)
end

-- An attempt that takes too long is replaced with a pass from the end of the text. The matches and groups have to be the same.
function T.long_texts()
	--: returns()
	local letters = ("a"):rep(1100000)
	local match = assert(first(assert((pattern.new("a*b", false))), letters .. "b", 0))
	eq(match.start_byte, 0) eq(match.end_byte, 1100001)
	eq(first(assert((pattern.new("a*b|a*c", false))), letters, 0) == nil, true)
	match = assert(first(assert((pattern.new("(?:(x)|(a))*(b)", false))), letters .. "b", 0))
	local letter, last = assert(match.groups[2]), assert(match.groups[3])
	eq(match.groups[1] == nil, true) eq(letter.start_byte, 1099999) eq(letter.end_byte, 1100000) eq(last.start_byte, 1100000)
end

-- Repetitions that can match nothing, inside of each other: where the match ends depends on where the repetition is entered.
function T.nested_repetitions()
	--: returns()
	local letters = ("a"):rep(1100000)
	for _, source in ipairs({ "[bd].??(b*?)*", "[bd]((.??)*?)+", "[bd](b??.??)+", "[bd](b?c??)*", "[bd](c{0,2}b*?)*" }) do
		local text = "dbbcc dcbc dcbbc dbcbbc dcccbcb"
		eq(all("a*x|" .. source, letters .. text), all(source, text))
	end
end

-- Many matches, and many that aren't accepted, each of which reads up to the end of the text.
function T.many_matches()
	--: returns()
	local letters = ("a"):rep(100000)
	eq(all("a*b|a", letters), ("a|"):rep(99999) .. "a")
	local expression = assert((pattern.new("[a-z ]*[a-z]", false)))
	local asked_count = 0
	local find_next = expression.search_text(letters, function()
		asked_count = asked_count + 1
		return false
	end)
	eq(find_next(0, math.huge) == nil, true) eq(asked_count, 100000)
end

-- However little work a call may do, the search gets to its end, with the same result.
function T.in_steps()
	--: returns()
	local text = ("a"):rep(1100000) .. "b"
	local find_next = assert((pattern.new("a*b", false))).search_text(text, function() return true end)
	local match, offset, call_count = nil, 0, 0 --: is(match, Optional(pattern.Match)); is(offset, Optional(Number))
	while not match and offset do
		match, offset = find_next(offset, 1000)
		call_count = call_count + 1
	end
	eq(assert(match).start_byte, 0) eq(assert(match).end_byte, 1100001) eq(call_count > 1, true)
end

return T
