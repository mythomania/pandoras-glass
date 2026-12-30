-- functions_test.lua <seed> <programs>: random declared function types, some of which extend others, and one use of one as
-- another or as a function without a name, with what they give used as their type says. Some return in several ways, and some take or give named Strings and Numbers. The checker has to accept exactly those that the rules in docs/types.md allow, as
-- worked out here once more in the plainest way.
local outside = ...
local run = require("annotated_lua.tests.runner")(outside)
local seed, count = tonumber(outside.arguments[1]), tonumber(outside.arguments[2])

local HEAD = "--: Animal = { name = String }\n--: Dog = { name = String, age = Number }\n--: extends(Dog, Animal)\n"
	.. "--: Name = String; SongName = Name; Moment = Number\n--: extends(SongName, Name); extends(Name, String)\n"
	.. "local name = \"a\" --: is(name, Name)\nlocal song_name = \"a\" --: is(song_name, SongName)\nlocal now = 1 --: is(now, Moment)\n"
-- What each can be used as, besides itself
local ABOVE = { Dog = { Animal = true }, Name = { String = true }, SongName = { Name = true, String = true }, Moment = {} }
local PLAIN = { "Number", "String", "Animal", "Dog", "Name", "SongName", "Moment" }
local VALUES = { Name = "name", SongName = "song_name", Moment = "now", Number = "1", String = "\"a\"", Animal = "{ name = \"Tom\" }", Dog = "{ name = \"Rex\", age = 3 }" }

-- A type: { is = one of PLAIN | "Optional" (of) | "Named" (a declared one)
-- | "Nil" | "Function" (params, lines) }. lines: the lists of results, one for each way to return, all as long; or none. A declared one: { name, func, parents }
local function text_of(type)
	if type.is == "Optional" then
		return "Optional(" .. text_of(type.of) .. ")"
	elseif type.is == "Named" then
		return type.named.name
	elseif type.is ~= "Function" then
		return type.is
	end
	local params = {}
	for index, param in ipairs(type.params) do
		params[index] = text_of(param)
	end
	local lines = {}
	for index, line in ipairs(type.lines) do
		local texts = {}
		for place, result in ipairs(line) do
			texts[place] = text_of(result)
		end
		lines[index] = "{ " .. table.concat(texts, ", ") .. " }"
	end
	return ("Function({ %s }, %s)"):format(table.concat(params, ", "), lines[1] and table.concat(lines, ", ") or "{}")
end

local function descends(named, from)
	if named == from then
		return true
	end
	for _, parent in ipairs(named.parents) do
		if descends(parent, from) then
			return true
		end
	end
	return false
end

local function fits(a, b)
	if b.is == "Optional" then
		return fits(a.is == "Optional" and a.of or a, b.of)
	elseif b.is == "Named" then
		return a.is == "Named" and descends(a.named, b.named)
	elseif b.is ~= "Function" then
		return a.is == b.is or ABOVE[a.is] ~= nil and ABOVE[a.is][b.is] == true
	end
	a = a.is == "Named" and a.named.func or a
	if a.is ~= "Function" or #a.params > #b.params or b.lines[1] and #(a.lines[1] or {}) ~= #b.lines[1] then
		return false
	end
	for index, param in ipairs(a.params) do
		if not fits(b.params[index], param) then
			return false
		end
	end
	-- Each way in which the one returns has to be one of the other.
	for _, line in ipairs(b.lines[1] and a.lines or {}) do
		local is_there = false
		for _, wanted in ipairs(b.lines) do
			local does_fit = true
			for place, result in ipairs(line) do
				does_fit = does_fit and fits(result, wanted[place])
			end
			is_there = is_there or does_fit
		end
		if not is_there then
			return false
		end
	end
	return true
end

-- Something of the type, written out where that type is wanted.
local function value_of(type)
	if type.is == "Nil" then
		return "nil"
	end
	if type.is == "Optional" then
		return value_of(type.of)
	elseif VALUES[type.is] then
		return VALUES[type.is]
	end
	local func = type.is == "Named" and type.named.func or type
	local values = {}
	for place, result in ipairs(func.lines[#func.lines] or {}) do
		values[place] = value_of(result)
	end
	return "function() " .. (values[1] and "return " .. table.concat(values, ", ") or "") .. " end"
end

local NOTHING = { is = "Nil" }
local function program(random)
	local all, lines = {}, {}
	local some_lines
	local function a_type(depth)
		local kind = random(depth > 0 and 9 or 6)
		if kind <= 4 then
			return { is = PLAIN[random(#PLAIN)] }
		elseif kind == 5 and all[1] or kind == 6 and all[1] then
			return { is = "Named", named = all[random(#all)] }
		elseif kind == 7 then
			local of = a_type(depth - 1)
			return of.is == "Optional" and of or { is = "Optional", of = of }
		elseif kind >= 8 then
			local params = {}
			for index = 1, random(0, 2) do
				params[index] = a_type(depth - 1)
			end
			return { is = "Function", params = params, lines = some_lines(depth) }
		end
		return { is = "Dog" }
	end
	-- None, a list of one, or one or both of `{ A, Nil }` and `{ Nil, B }`, in any order
	function some_lines(depth)
		local way = random(6)
		if way <= 2 then
			return {}
		elseif way <= 4 then
			return { { a_type(depth - 1) } }
		end
		local first, second = a_type(depth - 1), a_type(depth - 1)
		first, second = { first.is == "Optional" and first.of or first, NOTHING }, { NOTHING, second.is == "Optional" and second.of or second }
		if random(2) == 1 then
			first, second = second, first
		end
		return { first, random(4) > 1 and second or nil }
	end
	-- The same with small changes, so that it often fits.
	local function like(func)
		local params = {}
		for index, param in ipairs(func.params) do
			params[index] = random(4) == 1 and a_type(1) or param
		end
		if random(4) == 1 then
			table.remove(params)
		end
		local own = {}
		for index, line in ipairs(func.lines) do
			own[index] = line
		end
		if random(4) == 1 then
			table.remove(own, random(#own))
		end
		return { is = "Function", params = params, lines = random(4) == 1 and some_lines(1) or own }
	end
	local is_right = true
	for index = 1, random(2, 6) do
		local old = all[1] and random(3) > 1 and all[random(#all)]
		local func = old and like(old.func)
		while not func or func.is ~= "Function" do
			func = a_type(2)
		end
		local one = { name = "F" .. index, func = func, parents = {} }
		all[index] = one
		lines[#lines + 1] = ("--: %s = %s"):format(one.name, text_of(func))
		if old and random(3) > 1 then
			-- One that doesn't fit is wrong, but rare, so that the use is what most programs are about.
			local does_fit = fits(func, old.func)
			if does_fit or random(12) == 1 then
				is_right = is_right and does_fit
				one.parents[1] = old
				lines[#lines + 1] = ("--: extends(%s, %s)"):format(one.name, old.name)
			end
		end
	end
	local given, wanted = { is = "Named", named = all[random(#all)] }, { is = "Named", named = all[random(#all)] }
	if random(3) == 1 then
		wanted = random(2) == 1 and wanted.named.func or like(given.named.func)
	elseif random(5) == 1 then
		given = given.named.func
	end
	local func = wanted.is == "Named" and wanted.named.func or wanted
	local args = {}
	for index, param in ipairs(func.params) do
		args[index] = value_of(param)
	end
	lines[#lines + 1] = ("local function use(f) --: is(f, %s)"):format(text_of(wanted))
	local call = ("f(%s)"):format(table.concat(args, ", "))
	if #func.lines == 2 then
		-- What the test of one says of the other
		local own = func.lines[1][1] ~= NOTHING and func.lines[1][1] or func.lines[2][1]
		local other = func.lines[1][2] ~= NOTHING and func.lines[1][2] or func.lines[2][2]
		lines[#lines + 1] = ("\tlocal value, why = %s\n\tif value == nil then\n\t\tlocal there = why --: is(there, %s)\n\telse\n\t\tlocal there = value --: is(there, %s)\n\tend\nend")
			:format(call, text_of(other), text_of(own))
	else
		lines[#lines + 1] = ("\t%s%s\nend"):format(func.lines[1] and "return " or "", call)
	end
	lines[#lines + 1] = ("local function given(f) --: is(f, %s)\n\tuse(f)\nend"):format(text_of(given))
	lines[#lines + 1] = ("given(%s)\nuse(%s)"):format(value_of(given), value_of(wanted))
	return HEAD .. table.concat(lines, "\n"), is_right and fits(given, wanted)
end

local failures, accepted = 0, 0
for index = 1, count do
	local source, is_right = program(outside.random(seed + index))
	local outcome = run({ main = source })
	local is_accepted = not outcome.broken and #outcome.errors == 0
	accepted = accepted + (is_accepted and 1 or 0)
	if is_accepted ~= is_right or is_accepted and outcome.crash or outcome.broken then
		failures = failures + 1
		if failures <= 5 then
			outside.print(("FAIL %d: should be %s\n%s\n%s"):format(seed + index, is_right and "accepted" or "refused", source,
				outcome.broken or outcome.crash or outcome.text or ""))
		end
	end
end
outside.print(("%d programs with declared functions, %d accepted, %d failures"):format(count, accepted, failures))
return failures == 0
