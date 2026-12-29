-- generated_test.lua <seed> <programs>: compares the parser with LuaJIT on generated programs, that are short and use
-- few names, so that the rules on names and on what may follow what come into play, and on generated literals.
local outside = ...
local compare = require("annotated_lua.tests.compare")(outside)
local random = outside.random(tonumber(outside.arguments[1]))
local count = tonumber(outside.arguments[2])

local function pick(list)
	return list[random(#list)]
end
local names = { "a", "b", "c", "self", "goto", "continue", "const" }
local function name()
	return names[random(random(2) == 1 and 3 or #names)]
end
local expression, block, statement

-- `depth` bounds how deep the rest may be.
local function list(make, depth)
	local texts = {}
	for index = 1, random(3) == 1 and random(3) or 1 do
		texts[index] = make(depth)
	end
	return table.concat(texts, ", ")
end
local function parameters()
	return pick({ "", name(), name() .. ", " .. name(), "...", name() .. ", ..." })
end
local function arguments(depth)
	return pick({ "()", "'s'", "{}", "[[s]]", "\n(1)", "(" .. list(expression, depth - 1) .. ")" })
end
local function suffixes(depth)
	local text = ""
	for _ = 1, random(0, 3) do
		text = text .. pick({ "", "", "?.", " ?" }) .. pick({
			"." .. name(), "[" .. expression(depth - 1) .. "]", ":" .. name() .. pick({ "", "", "?." }) .. arguments(depth),
			arguments(depth), name(),
		})
	end
	return text
end
local operators = {
	"+", "-", "*", "/", "%", "^", "..", "==", "~=", "!=", "<", "<=", ">", ">=", "and", "or", "&&", "||", "??", "&", "|",
	"~", "<<", ">>", "~>>", " ? a : ", "?", ":",
}
function expression(depth)
	local choice = depth <= 0 and random(3) or random(13)
	if choice == 1 then
		return name()
	elseif choice == 2 then
		return pick({ "1", "'s'", "nil", "true", "...", "{}", "0x1p1", "2i", ".5" })
	elseif choice == 3 then
		return name() .. (depth > 0 and suffixes(depth) or "")
	elseif choice <= 6 then
		return expression(depth - 1) .. " " .. pick(operators) .. " " .. expression(depth - 1)
	elseif choice == 7 then
		return pick({ "-", "- ", "not ", "!", "~", "#" }) .. expression(depth - 1)
	elseif choice == 8 then
		return expression(depth - 1) .. " ? " .. expression(depth - 1) .. " : " .. expression(depth - 1)
	elseif choice == 9 then
		return "(" .. expression(depth - 1) .. ")" .. suffixes(depth)
	elseif choice == 10 then
		return pick({ name(), "|" .. parameters() .. "|", "||" }) .. " -> "
			.. pick({ expression(depth - 1), "do " .. block(depth - 1) .. " end" })
	elseif choice == 11 then
		return "function(" .. parameters() .. ") " .. block(depth - 1) .. " end"
	end
	return "{" .. pick({ "", name() .. " = ", "[" .. expression(depth - 1) .. "] = " }) .. expression(depth - 1)
		.. pick({ "", ",", ";", ", " .. name() .. arguments(depth), "\n" .. arguments(depth) }) .. "}"
end
local function target(depth)
	return pick({ name(), name(), name() .. "." .. name(), name() .. suffixes(depth) })
end
function statement(depth)
	local choice = depth <= 0 and random(9) or random(18)
	if choice == 1 then
		return pick({ "local ", "const " }) .. list(name, 0) .. pick({ "", " = " .. list(expression, depth - 1) })
	elseif choice == 2 then
		return list(target, depth) .. " = " .. list(expression, depth - 1)
	elseif choice == 3 then
		return target(depth) .. pick({ " ", "", "\n" })
			.. pick({ "+=", "-=", "..=", "~=", "&=", "|=", "<<=", "~>>=", "^=", "+==", "+ =", "!=", "??=" }) .. " "
			.. expression(depth - 1)
	elseif choice == 4 then
		return name() .. suffixes(depth) .. arguments(depth)
	elseif choice == 5 then
		return "goto " .. name()
	elseif choice == 6 then
		return "::" .. name() .. "::"
	elseif choice == 7 then
		return pick({ "break", "continue", "return", "return " .. list(expression, depth - 1), ";" })
	elseif choice == 8 then
		return pick({ "#1", "\n#1\n", "\n# 2 'x'\n", "\n#2 \"x\"\n", "\n", ";", "(" .. name() .. ")" .. arguments(depth) })
	elseif choice == 9 then
		return "if " .. name() .. " then " .. pick({ "goto " .. name(), "break", "continue", "return" }) .. " end"
	elseif choice == 10 then
		return "if " .. expression(depth - 1) .. " then " .. block(depth - 1) .. " elseif a then else "
			.. block(depth - 1) .. " end"
	elseif choice == 11 then
		return "while " .. expression(depth - 1) .. " do " .. block(depth - 1) .. " end"
	elseif choice <= 13 then
		return "repeat " .. block(depth - 1) .. " until " .. expression(depth - 1)
	elseif choice == 14 then
		return "for " .. name() .. " = 1, " .. list(expression, depth - 1) .. " do " .. block(depth - 1) .. " end"
	elseif choice == 15 then
		return "for " .. list(name, 0) .. " in " .. list(expression, depth - 1) .. " do " .. block(depth - 1) .. " end"
	elseif choice == 16 then
		return "function " .. name() .. pick({ "", "." .. name(), ":" .. name(), "." .. name() .. ":" .. name() }) .. "("
			.. parameters() .. ") " .. block(depth - 1) .. " end"
	elseif choice == 17 then
		return pick({ "local", "const" }) .. " function " .. name() .. "(" .. parameters() .. ") " .. block(depth - 1)
			.. " end"
	end
	return "do " .. block(depth - 1) .. " end"
end
function block(depth)
	local texts = {}
	for index = 1, random(0, 4) do
		texts[index] = statement(depth)
	end
	return table.concat(texts, pick({ " ", "\n", "; " }))
end

local function run(what, make)
	local valid, failures = 0, compare.failures
	for _ = 1, count do
		local source = make()
		local accepted, chunk = compare.verdict(what, source, "")
		if accepted then
			valid = valid + 1
			compare.code(what, source, chunk, "")
		end
	end
	outside.print(("%d generated %ss, %d of them valid, %d failures"):format(count, what, valid, compare.failures - failures))
end
run("program", function()
	return block(random(0, 3))
end)

local function text_of(pieces, most)
	local texts = {}
	for index = 1, random(most) do
		texts[index] = pick(pieces)
	end
	return table.concat(texts)
end
local number_pieces = { "0", "1", "9", "00", "18446744073709551615", "ffffffffffffffff", ".", ".", "_", "e", "E", "p", "P",
	"x", "X", "b", "B", "0x", "0b", "+", "-", "u", "U", "l", "L", "ll", "LL", "ULL", "i", "I", "a", "f", "e1048575",
	"e1048576", "p1048576", "e-01048575", ("1"):rep(63), "\200" }
run("number", function()
	return "x=" .. pick({ "0", "1", ".5", "0x", "0b", ".0" }) .. text_of(number_pieces, 5)
end)
local string_pieces = { "\\", "\\", "\n", "\r", "x", "u", "{", "}", "z", "0", "4", "2", "9", "25", "a", "n", "f", " ", "\t",
	"'", '"', "\\u{", "\\x4", "\\z", "10ffff", "110000", "d7ff", "d800", "dfff", "\\\n", "\0", "\200" }
run("string", function()
	local quote = pick({ "'", '"' })
	return "x=" .. quote .. text_of(string_pieces, 7) .. quote
end)
local bracket_pieces = { "[", "]", "=", "[=[", "]=]", "[[", "]]", "\n", "\r", "a", "--", "--[[", "--[=[", " " }
run("bracket", function()
	return pick({ "x=", "--", "x=[[", "x=[=[" }) .. text_of(bracket_pieces, 7) .. pick({ "", "]]", "]=]", "\nx=1" })
end)
local directive_pieces = { "#", "#", " ", "\t", "\n", "\n", "\r", "1", "2", "214748338", "214748339", '"f"', '"\\z\n"', '"',
	"f", "\nf", "\n(g)()", "\n#1\n(g)()", "\n#2\n(g)()", "--[[\n]]", "--c\n", "#!x", "\239\187\191", "'\\\n'" }
run("directive", function()
	return pick({ "", "", "#!a\n", "\239\187\191", "f", "f\n", "\n" }) .. text_of(directive_pieces, 7)
end)
return compare.failures == 0
