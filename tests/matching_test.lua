-- What is looked for in texts and replaced (text.matching), and which files are left out (files.ignoring).
local ignoring = require("files.ignoring")
local matching = require("text.matching")
local support = ...
local eq = support.eq
local T = {}

local function replaced(sought, content, by)
	local one, why = matching.new({ text = sought.text, is_case = sought.is_case or false, is_word = sought.is_word or false, is_pattern = sought.is_pattern or false })
	assert(one, why)
	local out, at = {}, 0
	for _, match in ipairs((one.find(content, 100))) do
		out[#out + 1], out[#out + 2] = content:sub(at + 1, match.from), one.replaced(content, match, by)
		at = match.to
	end
	return table.concat(out) .. content:sub(at + 1)
end

function T.replacing()
	eq(replaced({ text = "sun" }, "Sun sun sunny", "$1"), "$1 $1 $1ny")
	eq(replaced({ text = "sun", is_case = true, is_word = true }, "Sun sun sunny", "moon"), "Sun moon sunny")
	eq(replaced({ text = "a.b" }, "a.b axb", "c"), "c axb")
	eq(replaced({ text = "é", is_word = true }, "É été", "x"), "x été")
	eq(replaced({ text = "(\\w+) (\\w+)", is_pattern = true }, "one two", "$2, $1$$ $& $9 $12\\n"), "two, one$ one two $9 one2\n")
	eq(replaced({ text = "x*", is_pattern = true }, "axxb", "-"), "a-b")
end

function T.conditions_and_the_most()
	local one = matching.new({ text = "two  Words", is_case = false, is_word = false, is_pattern = false })
	eq(#one.conditions, 2) eq(one.conditions[2].text, "Words")
	eq(#matching.new({ text = "a|b", is_case = false, is_word = false, is_pattern = true }).conditions, 0)
	local found, has_more = matching.new({ text = "a", is_case = false, is_word = false, is_pattern = false }).find("aaa", 2)
	eq(#found, 2) eq(has_more, true)
	eq((matching.new({ text = "(", is_case = false, is_word = false, is_pattern = true })), nil)
end

function T.as_git_does()
	local rules = ignoring.parse("# no\n*.o\n!keep.o\n/build/\nsrc/*.gen\n**/tmp\ndocs/**\na/**/z\n\\#x\n[!a-c]q\ncache/\n")
	local function says(path, is_folder) return ignoring.says(rules, path, is_folder or false) end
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
	local rules = ignoring.typed("*.{lua,md}, docs/, ./top.txt")
	eq(ignoring.is_in(rules, "a/b.lua", false), true) eq(ignoring.is_in(rules, "a/b.c", false), false)
	eq(ignoring.is_in(rules, "x/docs/a.c", false), true) eq(ignoring.is_in(rules, "docs", false), false)
	eq(ignoring.is_in(rules, "top.txt", false), true) eq(ignoring.is_in(rules, "a/top.txt", false), false)
	-- Many wildcards and a long name.
	eq(ignoring.says(ignoring.parse(("*a"):rep(60) .. "b"), ("a"):rep(5000), false), nil)
end

return T
