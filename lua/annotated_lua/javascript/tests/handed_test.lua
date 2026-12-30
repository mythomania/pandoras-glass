-- handed_test.lua: whether handed.lua refuses what can't be handed to a page, and says where that is and why. What can be
-- handed is tried across a line by tests/by_hand/line_test.lua.
local outside = ...
local checker = require("annotated_lua.checker")
local compile = require("annotated_lua.javascript.compile")
local repository = require("pdog.conventions")

local in_lua = require("annotated_lua.javascript.tests.in_lua")

local WAITS = '{ discriminator = "waiting" }'
-- { type of songs.f, what the message has to contain, other types before it, is_checker }; no message: it can be handed out.
-- is_checker: such a type is refused anywhere
local CASES = {
	{ "Function({ String }, { Got })", nil, "Got = OneOf({ discriminator = \"here\", n = Number }, " .. WAITS .. ")" },
	{ "Function({ String }, {})" },
	{ "Function({ String, Function({ Ended }, {}) }, {})", nil, 'Ended = OneOf({ discriminator = "done" }, { discriminator = "refused", why = String }, { discriminator = "unknown" })' },
	{ "Function({ Function({ Number }, {}) }, {})" },
	{ "Function({}, { Number })", "has no case" },
	{ "Function({}, { Got })", "has no case", "Got = OneOf({ discriminator = \"here\" }, { discriminator = \"gone\" })" },
	{ "Function({}, { Got, Number })", "only return one value", "Got = OneOf({ discriminator = \"here\" }, " .. WAITS .. ")" },
	{ "Function({ Function({ Number }, {}) }, { Number })", "with a callback" },
	{ "Function({ Function({ Number, Number }, {}) }, {})", "exactly one value" },
	{ "Function({ Function({ Number }, { Number }) }, {})", "exactly one value" },
	{ "Function({ Function({ Number }, {}), String }, {})", "contains a function" },
	{ "Function({ Song }, {})", "contains a function", "Song = { play = Function({}, {}) }" },
	{ "Function({ { id = String } }, {})", "no name of its own" },
	{ "Function({ List(Optional(String)) }, {})", "contain nil" },
	{ "Function({ Map(Boolean, String) }, {})", "map keys" },
	{ "Function({ Set(Boolean) }, {})", "a set can only" },
	{ "Function({ OneOf(List(String), Song) }, {})", "from the other table", "Song = { id = String }" },
	{ "Function({ OneOf(List(String), Map(String, Number)) }, {})", "more than one List", "", true },
	{ "Function({ OneOf(A, B) }, {})", "cannot be told apart", "A = { a = String }\n--: B = { b = String }", true },
	{ "Function({ Outer }, {})", "no name of its own", "Outer = { inner = { id = String } }" },
	{ "Function({ Function({ { id = String } }, {}) }, {})", "no name of its own" },
	{ "Function({ List({ id = String }) }, {})", "no name of its own" },
	{ "Function({ Outer }, {})", nil, "Outer = { discriminator = OneOf(\"a\", \"b\"), n = Optional(Number), inside = List(Outer) }" },
	{ "Function({ Point }, {})", "tuple", "Point = { Number, Number }" },
	{ "Function({ String }, { Got(Song) })", nil, "Song = { id = String }\n--: function Got(T) return OneOf({ discriminator = \"here\", of = Many(T) }, "
		.. WAITS .. ") end\n--: function Many(T) return { all = List(T), next = Optional(Many(T)) } end" },
	{ "Function({ Many(Function({}, {})) }, {})", "contains a function", "function Many(T) return { all = List(T) } end" },
	{ "String", "neither a function nor a record" },
}

-- What the computer's side takes from a page, which can send anything: { type of f's parameter, taken, refused }, as JSON.
local READ = {
	{ 'OneOf("a", "b")', { '"a"', '"b"' }, { '"c"', '""', "1", "true", "null" } },
	{ 'OneOf("a", Number)', { '"a"', "1" }, { '"b"', "true" } },
	{ "List(String)", { "[]", '["a","b"]' }, { '"a"', "[1]", '{"x":"a"}', "[null]" } },
	{ "Map(String, Number)", { "[]", '[["a",1]]' }, { '["a",1]', '[["a","1"]]', '[["a"]]', '{"a":1}' } },
	{ "Set(Number)", { "[]", "[1,2]" }, { '["1"]', "1" } },
	{ "Optional(Boolean)", { "true", "false", "null" }, { "1", '"true"' } },
	{ 'OneOf({ discriminator = "x", n = Number }, { discriminator = "y" })', { '{"discriminator":"x","n":1}', '{"discriminator":"y"}' }, { '{"discriminator":"x"}', '{"discriminator":"y","n":1}', '{"discriminator":"z"}', '"x"', "{}" } },
}

local failures, count = {}, #CASES
-- source: of the file lua/one.lua, with the type Handed
local function compiled(source)
	local function read(path)
		return path == "lua/one.lua" and source or nil
	end
	return compile({ paths = {}, known = { "lua/one.lua" }, replaced = {}, repository = repository, read = read,
		handed = { path = "lua/one.lua", name = "Handed" }, new_check = function()
			return checker(repository, outside.names, { "lua/one.lua" }, read, true)
		end })
end
for _, case in ipairs(CASES) do
	local type, wanted, more = case[1], case[2], case[3]
	local source = "local M = {}\n" .. (more and more ~= "" and "--: " .. more .. "\n" or "") .. "--: Songs = { f = " .. type .. " }\n--: Handed = { songs = Songs }\nreturn M\n"
	local outputs, problems = compiled(source)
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
-- The computer's side for things, with f in it.
local json
local function made_of(source, f)
	local _, problems, _, module = compiled(source)
	if #problems > 0 or not module then
		error(problems[1] and problems[1].message or "nothing was made", 0)
	end
	local load = in_lua(outside, function(path)
		if path == "lua/handed.lua" then
			return module
		elseif path == "lua/one.lua" then
			return source
		end
		local worked, source_there = pcall(function() return outside.read(path) end)
		if not worked then source_there = nil end
		return source_there
	end)
	json = load("web.json")
	return load("handed")({ songs = { f = f } }).songs.f
end
for _, case in ipairs(READ) do
	local got, was_called
	local made = made_of("local M = {}\n--: Taken = " .. case[1] .. "\n--: Songs = { f = Function({ Taken }, {}) }\n--: Handed = { songs = Songs }\nreturn M\n",
		function(value) got, was_called = value, true end)
	for list = 2, 3 do
		for _, text in ipairs(case[list]) do
			local value = json.parse(text)
			count, got, was_called = count + 1, nil, false
			pcall(function() made.prepare({ value })() end)
			if was_called ~= (list == 2) or was_called and type(value) ~= "table" and got ~= value then
				failures[#failures + 1] = ("%s: %s is %s"):format(case[1], text, was_called and "taken" or "refused")
			end
		end
	end
end
-- Keys in order, as the computer sends a value only if its text is another one.
count = count + 1
local counted = made_of("local M = {}\n--: Got = OneOf({ discriminator = \"here\", by = Map(String, List(Number)), all = Set(Number) }, " .. WAITS .. ")\n--: Songs = { f = Function({}, { Got }) }\n--: Handed = { songs = Songs }\nreturn M\n",
	function() return { discriminator = "here", by = { b = { 1, 2 }, a = {}, c = { 3 } }, all = { [3] = true, [1] = true, [2] = true } } end)
local text = counted.prepare({})()
if text ~= '{"all":[1,2,3],"by":[["a",[]],["b",[1,2]],["c",[3]]],"discriminator":"here"}' then
	failures[#failures + 1] = "written as " .. tostring(text)
end
for _, failure in ipairs(failures) do
	outside.print_error(failure)
end
outside.print(("%d of %d good"):format(count - #failures, count))
return #failures == 0
