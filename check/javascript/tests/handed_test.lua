-- handed_test.lua: whether handed.lua refuses what can't be handed to a page, and says where that is and why. What can be
-- is tried with tests/page/things.lua, by tests/page/line_random.mjs.
local outside = ...
local checker = require("checker")
local compile = require("javascript.compile")
local repository = require("repository")

local WAITS = '{ is = "waiting" }'
-- { type of songs.f, what the message has to contain, other types before it, is_checker }; no message: it can be handed out.
-- is_checker: such a type is refused anywhere
local CASES = {
	{ "Function({ String }, { Got })", nil, "Got = OneOf({ is = \"here\", n = Number }, " .. WAITS .. ")" },
	{ "Function({ String }, {})" },
	{ "Function({ String, Function({ Ended }, {}) }, {})", nil, 'Ended = OneOf({ is = "done" }, { is = "refused", why = String }, { is = "unknown" })' },
	{ "Function({ Function({ Number }, {}) }, {})" },
	{ "Function({}, { Number })", "hasn't the case" },
	{ "Function({}, { Got })", "hasn't the case", "Got = OneOf({ is = \"here\" }, { is = \"gone\" })" },
	{ "Function({}, { Got, Number })", "several values", "Got = OneOf({ is = \"here\" }, " .. WAITS .. ")" },
	{ "Function({ Function({ Number }, {}) }, { Number })", "also takes a function" },
	{ "Function({ Function({ Number, Number }, {}) }, {})", "isn't exactly one value" },
	{ "Function({ Function({ Number }, { Number }) }, {})", "isn't exactly one value" },
	{ "Function({ Function({ Number }, {}), String }, {})", "a function" },
	{ "Function({ Song }, {})", "a function", "Song = { play = Function({}, {}) }" },
	{ "Function({ { id = String } }, {})", "without a name of its own" },
	{ "Function({ List(Optional(String)) }, {})", "nil in it" },
	{ "Function({ Map(Boolean, String) }, {})", "other keys" },
	{ "Function({ Set(Boolean) }, {})", "a set of something else" },
	{ "Function({ OneOf(List(String), Song) }, {})", "beside another table", "Song = { id = String }" },
	{ "Function({ OneOf(List(String), Map(String, Number)) }, {})", "more than one List", "", true },
	{ "Function({ OneOf(A, B) }, {})", "cannot be told apart", "A = { a = String }\n--: B = { b = String }", true },
	{ "Function({ Outer }, {})", "without a name of its own", "Outer = { inner = { id = String } }" },
	{ "Function({ Function({ { id = String } }, {}) }, {})", "without a name of its own" },
	{ "Function({ List({ id = String }) }, {})", "without a name of its own" },
	{ "Function({ Outer }, {})", nil, "Outer = { is = OneOf(\"a\", \"b\"), n = Optional(Number), inside = List(Outer) }" },
	{ "Function({ Point }, {})", "fixed places", "Point = { Number, Number }" },
	{ "String", "neither a function nor a record" },
}

local failures = {}
for _, case in ipairs(CASES) do
	local type, wanted, more = case[1], case[2], case[3]
	local source = "local M = {}\n" .. (more and more ~= "" and "--: " .. more .. "\n" or "") .. "--: Songs = { f = " .. type .. " }\n--: Handed = { songs = Songs }\nreturn M\n"
	local function read(path)
		return path == "lua/one.lua" and source or nil
	end
	local outputs, problems = compile({ paths = {}, known = { "lua/one.lua" }, replaced = {}, repository = repository, read = read,
		handed = { path = "lua/one.lua", name = "Handed" }, new_check = function()
			return checker(repository, outside.names, { "lua/one.lua" }, read, true)
		end })
	local said = {}
	for index, problem in ipairs(problems) do
		said[index] = problem.message .. (problem.help and " / " .. problem.help or "")
	end
	local all = table.concat(said, "; ")
	local is_good = #problems == 0
	if wanted then
		is_good = #problems == 1 and all:find(wanted, 1, true) and (case[4] or all:find("songs.f", 1, true))
	end
	if not is_good or outside.arguments[1] == "--print" then
		failures[#failures + 1] = type .. "\n  wanted: " .. (wanted or "nothing") .. "\n  got " .. #problems .. ": " .. all
	end
	if not wanted and is_good and (not outputs[1] or outputs[1].name ~= "handed.js") then
		failures[#failures + 1] = type .. ": there is no handed.js"
	end
end
for _, failure in ipairs(failures) do
	outside.print_error(failure)
end
outside.print(("%d of %d good"):format(#CASES - #failures, #CASES))
return #failures == 0
