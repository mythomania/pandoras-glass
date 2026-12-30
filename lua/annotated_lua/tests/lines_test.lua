-- lines_test.lua <seed> <programs>: random functions that return in several ways, with a `returns` line for each, and functions that use what they give. Which values are possible at a place
-- is worked out here once more in the plainest way: as the list of all combinations. Where nothing assigns the locals, the checker has to accept exactly what never fails for any of
-- these; elsewhere, what it accepts may not fail when it runs.
local outside = ...
local run = require("annotated_lua.tests.runner")(outside)
local seed, count = tonumber(outside.arguments[1]), tonumber(outside.arguments[2])

-- What can be at a place: its type, a value, what `type` says of it, whether it is true, and how it is used as what it is
local KINDS = {
	Song = { value = "{ name = \"Tom\" }", type = "table", is_true = true, use = "%s.name:upper()" },
	Number = { value = "3", type = "number", is_true = true, use = "(%s + 1)" },
	String = { value = "(\"\" .. \"why\")", type = "string", is_true = true, use = "%s:upper()" },
	["\"x\""] = { value = "\"x\"", type = "string", is_true = true, use = "%s:upper()" },
	["\"y\""] = { value = "\"y\"", type = "string", is_true = true, use = "%s:upper()" },
	["false"] = { value = "false", type = "boolean", is_true = false },
	["true"] = { value = "true", type = "boolean", is_true = true },
	Nil = { value = "nil", type = "nil", is_true = false },
}
-- What can stand at a place of a line: how it is written, and the kinds that it allows
local WRITTEN = {
	{ "Song", { "Song" } }, { "Number", { "Number" } }, { "String", { "String" } }, { "Nil", { "Nil" } }, { "Nil", { "Nil" } }, { "\"x\"", { "\"x\"" } }, { "\"y\"", { "\"y\"" } },
	{ "Boolean", { "true", "false" } }, { "Optional(Song)", { "Song", "Nil" } }, { "Optional(Number)", { "Number", "Nil" } },
}

local function are_apart(one, other)
	for place, written in ipairs(one) do
		local is_apart = true
		for _, kind in ipairs(written[2]) do
			for _, there in ipairs(other[place][2]) do
				local is_same = kind == there or KINDS[kind].type == "string" and KINDS[there].type == "string" and (kind == "String" or there == "String")
				is_apart = is_apart and not is_same
			end
		end
		if is_apart then
			return true
		end
	end
	return false
end
-- All combinations of kinds that a line allows
local function combinations(line)
	local list = { {} }
	for _, written in ipairs(line) do
		local longer = {}
		for _, before in ipairs(list) do
			for _, kind in ipairs(written[2]) do
				local own = { unpack(before) }
				own[#own + 1] = kind
				longer[#longer + 1] = own
			end
		end
		list = longer
	end
	return list
end

local function program(random)
	local function chance(share) return random() < share end
	local function pick(list) return list[random(#list)] end
	local places, lines = random(2, 3), {}
	for _ = 1, 20 do
		local line = {}
		for place = 1, places do
			line[place] = pick(WRITTEN)
		end
		local is_new = true
		for _, other in ipairs(lines) do
			is_new = is_new and are_apart(line, other)
		end
		if is_new and #lines < 4 then
			lines[#lines + 1] = line
		end
	end
	local possible, stated = {}, {}
	for index, line in ipairs(lines) do
		local texts = {}
		for place, written in ipairs(line) do
			texts[place] = written[1]
		end
		stated[index] = "\t--: returns(" .. table.concat(texts, ", ") .. ")"
		for _, one in ipairs(combinations(line)) do
			possible[#possible + 1] = one
		end
	end
	local function values(kinds)
		local texts = {}
		for place, kind in ipairs(kinds) do
			texts[place] = KINDS[kind].value
		end
		return table.concat(texts, ", ")
	end
	local signature = "\t--: is(way, Number)\n" .. table.concat(stated, "\n")
	local out = { "--: Song = { name = String }", "local function give(way)", signature }
	-- is_right: whether nothing in the program can fail. is_exact: whether that has to be what the checker says
	local is_right, is_exact = true, true
	for index = 1, #possible - 1 do
		out[#out + 1] = ("\tif way == %d then return %s end"):format(index, values(possible[index]))
	end
	out[#out + 1] = "\treturn " .. values(possible[#possible]) .. "\nend"
	if chance(0.25) then
		-- Something that none of the lines may allow
		local kinds, is_there = {}, false
		for place = 1, places do
			kinds[place] = pick(pick(WRITTEN)[2])
		end
		for _, one in ipairs(possible) do
			local is_same = true
			for place, kind in ipairs(one) do
				is_same = is_same and (kind == kinds[place] or kind == "String" and KINDS[kinds[place]].type == "string")
			end
			is_there = is_there or is_same
		end
		local given = values(kinds)
		if chance(0.4) then
			-- The right kind, but not what the line says of it
			local wrong = given:gsub("name = \"Tom\"", "name = 3")
			is_there, given = is_there and wrong == given, wrong
		end
		is_right = is_there
		-- A table that is written in a `return` gets the type of its place as it is made. One in a local needs an annotation for that.
		local before = ""
		if given:find("name = ", 1, true) and chance(0.5) then
			before = "\n\tlocal made = " .. given:match("{.-}")
			given, is_right = (given:gsub("{.-}", "made")), false
		end
		out[#out + 1] = "local function other()\n" .. table.concat(stated, "\n") .. before .. "\n\treturn " .. given .. "\nend\nother()"
	end
	local names = { "a", "b", "c", nil }
	names[places + 1] = nil
	local all, called = table.concat(names, ", ", 1, places), "give"
	-- Functions that hand on what they get
	for index = 1, random(0, 2) do
		local name, body = "hand" .. index, nil
		if chance(0.5) then
			body = "\treturn " .. called .. "(way)"
		else
			body = "\tlocal " .. all .. " = " .. called .. "(way)\n\treturn " .. all
		end
		out[#out + 1] = "local function " .. name .. "(way)\n" .. signature .. "\n" .. body .. "\nend"
		called = name
	end

	-- A test of one local: its text, and what of the possible ones passes it and what doesn't
	local function test(now)
		local place = random(places)
		local name, wanted, text, is_like = names[place], nil, nil, nil
		local way = random(5)
		if way <= 2 then
			text, is_like = name, function(kind) return KINDS[kind].is_true end
		elseif way == 3 then
			text, is_like = name .. " ~= nil", function(kind) return kind ~= "Nil" end
		elseif way == 4 then
			wanted = pick({ "string", "number", "table", "nil" })
			text, is_like = "type(" .. name .. ") == \"" .. wanted .. "\"", function(kind) return KINDS[kind].type == wanted end
		else
			text = name .. " == \"x\""
			-- The checker takes nothing from that, as with any other local.
			is_like = function() return nil end
		end
		local passed, failed = {}, {}
		for _, one in ipairs(now) do
			local does_pass = is_like(one[place])
			passed[#passed + 1] = does_pass ~= false and one or nil
			failed[#failed + 1] = does_pass ~= true and one or nil
		end
		if chance(0.3) then
			return "not (" .. text .. ")", failed, passed
		end
		return text, passed, failed
	end
	local steps = 0
	-- now: the possible combinations. -> those at the end, or nil if it always returns
	local function block(now, indent, depth)
		for _ = 1, random(1, 3) do
			steps = steps + 1
			local way = random(12)
			if way <= 5 or depth == 0 then
				local place = random(places)
				local kind = pick(now)[place]
				local use = KINDS[kind].use
				local does_fit = use ~= nil
				for _, one in ipairs(now) do
					does_fit = does_fit and KINDS[one[place]].type == KINDS[kind].type
				end
				if does_fit or use and chance(0.06) then
					is_right = is_right and does_fit
					out[#out + 1] = indent .. "log[#log + 1] = " .. use:format(names[place])
				end
			elseif way <= 9 then
				local text, passed, failed = test(now)
				-- What can't happen isn't checked, and what always does is refused as a test in some cases.
				if #passed > 0 and #failed > 0 then
					out[#out + 1] = indent .. "if " .. text .. " then"
					local after = block(passed, indent .. "\t", depth - 1)
					local is_end = after and chance(0.4)
					if is_end then
						out[#out + 1] = indent .. "\treturn"
						after = nil
					end
					local other = failed
					if not is_end and chance(0.4) then
						out[#out + 1] = indent .. "else"
						other = block(failed, indent .. "\t", depth - 1)
					end
					out[#out + 1] = indent .. "end"
					if not after then
						now = other
					elseif not other then
						now = after
					end
					if not now then
						return nil
					end
				end
			elseif way == 10 then
				-- Nothing is said of what is left of them together, only that it doesn't fail.
				is_exact = false
				out[#out + 1] = indent .. pick(names) .. " = " .. KINDS[pick(pick(WRITTEN)[2])].value
				now = possible
			elseif way == 11 then
				is_exact = false
				local text = test(possible)
				out[#out + 1] = indent .. "for _ = 1, 2 do\n" .. indent .. "\tif " .. text .. " then"
				block(now, indent .. "\t\t", 0)
				out[#out + 1] = indent .. "\tend\n" .. indent .. "\t" .. pick({ all .. " = " .. called .. "(way % 2 + 1)", pick(names) .. " = nil", "way = way + 1" }) .. "\n" .. indent .. "end"
				now = possible
			else
				is_exact = is_exact and chance(0.5)
				out[#out + 1] = indent .. "local function later()"
				if not is_exact then
					out[#out + 1] = indent .. "\t" .. pick(names) .. " = nil"
				end
				block(is_exact and now or possible, indent .. "\t", 0)
				out[#out + 1] = indent .. "end\n" .. indent .. "later()"
				now = is_exact and now or possible
			end
		end
		return now
	end
	table.insert(out, 2, "local log = {} --: is(log, List(OneOf(String, Number)))")
	out[#out + 1] = "local function use(way)\n\t--: is(way, Number); returns()\n\tlocal " .. all .. " = " .. called .. "(way)"
	block(possible, "\t", 3)
	out[#out + 1] = "end\nfor way = 1, " .. #possible .. " do use(way) end"
	return table.concat(out, "\n") .. "\n", is_right, is_exact, #lines
end

local failures, accepted, exact = 0, 0, 0
for number = seed, seed + count - 1 do
	local source, is_right, is_exact, ways = program(outside.random(number))
	if ways > 1 then
		local outcome = run({ main = source })
		local is_accepted = not outcome.broken and #outcome.errors == 0
		accepted, exact = accepted + (is_accepted and 1 or 0), exact + (is_exact and 1 or 0)
		if outcome.broken or is_accepted and outcome.crash or is_exact and is_accepted ~= is_right then
			failures = failures + 1
			if failures <= 5 then
				outside.print(("FAIL %d: %s\n%s\n%s"):format(number, is_exact and (is_right and "should be accepted" or "should be refused") or "crash", source,
					outcome.broken or outcome.text ~= "" and outcome.text or outcome.crash or ""))
			end
		end
	end
end
outside.print(("%d programs with several ways to return, %d accepted, %d of them judged exactly, %d failures"):format(count, accepted, exact, failures))
return failures == 0
