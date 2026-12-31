-- Regular expressions (text.regular_expression).
local handed = require("pdog_tests.handed")
local pattern = require("text.regular_expression")
local support = ... or error("lua/pdog_tests/run.lua runs this", 0)
--: is(support, handed.Support)
local eq = support.eq
local T = {}

-- All matches, as texts of the original, separated by "|".
local function all(source, text, ignores_case)
	local one, why = pattern.new(source, ignores_case or false)
	assert(one, why or "")
	local seen, out, at = pattern.prepare_search_text(text, ignores_case or false), {}, 0
	while at <= #text do
		local match = one.find(seen, at)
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
	local match = assert((assert((pattern.new("(\\w+)=(\\d+)|(x)", false))).find("a b=12", 0)))
	local name, number = assert(match.groups[1]), assert(match.groups[2])
	eq(match.start_byte, 2) eq(name.end_byte, 3) eq(number.start_byte, 4) eq(match.groups[3] == nil, true)
	-- What a branch saved that led nowhere isn't there afterwards.
	eq(assert((assert((pattern.new("(?:(a)b|ac)", false))).find("ac", 0))).groups[1] == nil, true)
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
	eq(assert((assert((pattern.new("(a*)*", false))).find("aab", 0))).end_byte, 2)
end

return T
