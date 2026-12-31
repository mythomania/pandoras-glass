-- What is looked for in texts and replaced (text.find_and_replace), and which files are left out (files.gitignore).
local handed = require("pdog_tests.handed")
local ignoring = require("files.gitignore")
local matching = require("text.find_and_replace")
local support = ... or error("lua/pdog_tests/run.lua runs this", 0)
--: is(support, handed.Support)
local eq = support.eq
local T = {}

-- how: some of "case", "word" and "pattern"
local function replaced(sought, how, content, by)
	--: is(sought, String); is(how, Set(String)); is(content, String); is(by, String)
	--: returns(String)
	local one, why = matching.create_matcher({ text = sought, is_case_sensitive = how.case == true, is_whole_word = how.word == true, is_regular_expression = how.pattern == true })
	assert(one, why or "")
	local out, at = {}, 0
	for _, match in ipairs((one.find(content, 100))) do
		out[#out + 1], out[#out + 2] = content:sub(at + 1, match.start_byte), one.replace_match(content, match, by)
		at = match.end_byte
	end
	return table.concat(out) .. content:sub(at + 1)
end

function T.replacing()
	eq(replaced("sun", {}, "Sun sun sunny", "$1"), "$1 $1 $1ny")
	eq(replaced("sun", { case = true, word = true }, "Sun sun sunny", "moon"), "Sun moon sunny")
	eq(replaced("a.b", {}, "a.b axb", "c"), "c axb")
	eq(replaced("é", { word = true }, "É été", "x"), "x été")
	eq(replaced("(\\w+) (\\w+)", { pattern = true }, "one two", "$2, $1$$ $& $9 $12\\n"), "two, one$ one two $9 one2\n")
	eq(replaced("x*", { pattern = true }, "axxb", "-"), "a-b")
end

function T.as_git_does()
	local rules = ignoring.parse("# no\n*.o\n!keep.o\n/build/\nsrc/*.gen\n**/tmp\ndocs/**\na/**/z\n\\#x\n[!a-c]q\ncache/\n")
	local function says(path, is_folder) return ignoring.match_path(rules, path, is_folder or false) end
	eq(says("x/y.o"), true) eq(says("keep.o"), false) eq(says("a.c"), nil)
	eq(says("build", true), true) eq(says("build"), nil) eq(says("x/build", true), nil)
	eq(says("src/a.gen"), true) eq(says("src/b/a.gen"), nil)
	eq(says("tmp"), true) eq(says("a/b/tmp"), true)
	eq(says("docs", true), nil) eq(says("docs/a/b"), true)
	eq(says("a/z"), true) eq(says("a/b/c/z"), true) eq(says("a/b/c"), nil)
	eq(says("#x"), true) eq(says("dq"), true) eq(says("aq"), nil)
	eq(says("x/cache", true), true) eq(says("cache"), nil)
end

function T.as_typed()
	local rules = ignoring.parse_comma_separated("*.{lua,md}, docs/, ./top.txt")
	eq(ignoring.is_path_or_ancestor_matched(rules, "a/b.lua", false), true) eq(ignoring.is_path_or_ancestor_matched(rules, "a/b.c", false), false)
	eq(ignoring.is_path_or_ancestor_matched(rules, "x/docs/a.c", false), true) eq(ignoring.is_path_or_ancestor_matched(rules, "docs", false), false)
	eq(ignoring.is_path_or_ancestor_matched(rules, "top.txt", false), true) eq(ignoring.is_path_or_ancestor_matched(rules, "a/top.txt", false), false)
	-- Many wildcards and a long name.
	eq(ignoring.match_path(ignoring.parse(("*a"):rep(60) .. "b"), ("a"):rep(5000), false), nil)
end

return T
