-- compiler_test.lua [--print | --made]: whether the compiler says what it should of what it refuses, by written.lua, whether it compiles after doing what the help says, and makes of the
-- pieces of Lua in made.txt what stands there behind them. --print: prints each message. --made: prints made.txt with what
-- comes now, to be looked at and put in its place.
local outside = ...
local checker = require("annotated_lua.checker")
local compile = require("annotated_lua.javascript.compile")
local refusals = require("annotated_lua.javascript.refusals")
local show_all = require("annotated_lua.errors").show_all
local written = require("annotated_lua.javascript.tests.written")

local repository = require("pdog.conventions")
local TEXTS, UTF8, BROWSER = "lua/unicode/text_operations.lua", "lua/unicode/utf8.lua", "lua/web/browser.lua"
-- What a page has in the place of TEXTS, which the compiler holds to it.
local TEXTS_BY_HAND = "page/unicode/text_operations.js"
local kept = { [TEXTS] = outside.read(TEXTS), [TEXTS_BY_HAND] = outside.read(TEXTS_BY_HAND), [UTF8] = outside.read(UTF8), [BROWSER] = outside.read(BROWSER) }
local failures, count = {}, 0
local function expect(is_good, text)
	count = count + 1
	if not is_good then
		failures[#failures + 1] = text
	end
end

-- Which message it was.
local given = {}
for name, make in pairs(refusals) do
	refusals[name] = function(...)
		local message, help = make(...)
		given[message] = name
		return message, help
	end
end

local function run(source, other)
	local function read(path)
		return kept[path] or path == "lua/one.lua" and source or path == "lua/two.lua" and other or nil
	end
	local known = { "lua/one.lua", "lua/two.lua", TEXTS, UTF8, BROWSER }
	local outputs, problems = compile({ paths = { "lua/one.lua" }, known = known, replaced = { [TEXTS] = TEXTS_BY_HAND },
		repository = repository, read = read, new_check = function()
			return checker(repository, outside.names, known, read, true)
		end })
	return outputs, problems, read
end

local function module(code)
	return code:find("return M\n$") and code or code:find("^local M") and code or (written.frame:gsub("%%s", function() return code end))
end

local is_seen = {}
for _, one in ipairs(written.refused) do
	local name, code, place = unpack(one, 1, 3)
	local source = module(code)
	local _, problems, read = run(source, one[4])
	local problem = problems[1]
	is_seen[name] = true
	-- What the checker has to refuse, as the JavaScript would be wrong.
	local by_checker = name == "the checker" and problem and not given[problem.message]
	expect(by_checker or problem and given[problem.message] == name, name .. ": expected for\n" .. code .. "\n  got " .. show_all(problems, read))
	if not one.fixed then
		expect(false, name .. ": has no 'fixed'")
	else
		local made, left, read_fixed = run(module(one.fixed), one.fixed_other or one[4])
		expect(#left == 0 and #made > 0, name .. ": what its help says doesn't help:\n" .. one.fixed .. "\n" .. show_all(left, read_fixed))
	end
	if problem and given[problem.message] == name then
		expect(not place or source:sub(problem.from, problem.to) == place, name .. ": points at '" .. source:sub(problem.from, problem.to)
			.. "', not at '" .. tostring(place) .. "'")
		if outside.arguments[1] == "--print" then
			outside.print("[" .. name .. "] " .. show_all({ problem }, read) .. "\n")
		end
	end
end
for name in pairs(refusals) do
	expect(is_seen[name] or name == "inner", "no example of " .. name)
end

-- "== Lua" is the body of the function f of the frame, "== Module" a whole file.
local printed = {}
local sections = outside.read("data/tests/annotated_lua/javascript/made.txt"):gsub("== (%u%a*)\n", "\0%1\0")
for kind, code, wanted in sections:gmatch("%z(%u%a*)%z([^%z]*)%zJavaScript%z([^%z]*)") do
	local outputs, problems, read = run(kind == "Module" and code or module(code:sub(1, -2)))
	local made = #problems > 0 and show_all(problems, read) or "nothing"
	for _, one in ipairs(outputs) do
		if one.name == "one.js" and #problems == 0 then
			made = kind == "Module" and one.text:gsub("//# sourceMappingURL.*", "")
				or one.text:match("export function f%(.-%) {\n(.-\n)}\n"):gsub("^\t", ""):gsub("\n\t", "\n")
		end
	end
	expect(made == wanted, "of\n" .. code .. "comes\n" .. made .. "and not\n" .. wanted)
	printed[#printed + 1] = "== " .. kind .. "\n" .. code .. "== JavaScript\n" .. made
end
if outside.arguments[1] == "--made" then
	outside.print((table.concat(printed):gsub("\n$", "")))
	return true
end

if #failures > 0 then
	table.sort(failures)
	outside.print_error(table.concat(failures, "\n\n"))
end
outside.print(("%d of %d good"):format(count - #failures, count))
return #failures == 0
