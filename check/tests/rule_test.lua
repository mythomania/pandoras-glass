-- rule_test.lua <seed> <programs>: whether each record gets the name that the rule in section 5 of docs/types.md gives.
--
-- Makes random record types, and functions whose parameters get records, read fields of them, and hand them on. What
-- the rule gives for each parameter is computed here a second time, from the same description and not from the program,
-- the slow and plain way: everything is looked at again after each decision, and what waits for what is a full matrix.
--
-- types: { name, keys = { [key] = "Number" | "Optional" | name of a type | { tag } }, parents = { name } } or
--   { name, cases = { name } }
-- place: { ins = place[], outs = place[], uses = { [key] = true }, written?, literal? = { [key] = true | { tag } },
--   owner?, key? }: owner and key: it is what this field of owner has. goes: { place, key }[]: fields that it goes to
local outside = ...
local both = require("tests.both")(outside)

local seed, count = tonumber(outside.arguments[1]), tonumber(outside.arguments[2])
local KEYS = { "a", "b", "c", "d", "e" }
local FAILED = {}

local function converts(a, b, by_name)
	if a == b then
		return true
	end
	for _, case in ipairs(a.cases or {}) do
		if not converts(by_name[case], b, by_name) then
			return false
		end
	end
	if a.cases then
		return true
	end
	for _, name in ipairs({ unpack(b.cases or {}) }) do
		if converts(a, by_name[name], by_name) then
			return true
		end
	end
	for _, name in ipairs(a.parents) do
		if converts(by_name[name], b, by_name) then
			return true
		end
	end
	return false
end

-- The program ---------------------------------------------------------------------------------------------------------

-- WILD: how often something is there that doesn't fit
local function make(random, WILD)
	local types, by_name, places, lines, functions = {}, {}, {}, {}, {}
	local function chance(part)
		return random() < part
	end
	local function pick(list)
		return list[random(#list)]
	end

	local function add_type(made)
		types[#types + 1], by_name[made.name] = made, made
		return made
	end
	-- Fields that are records have an R that came before, so that a literal can be written for each type.
	local records = {}
	for index = 1, random(4) do
		local made = add_type({ name = "R" .. index, keys = {}, parents = {} })
		if index > 1 and chance(0.5) then
			local parent = pick(records)
			made.parents[1] = parent.name
			for key, kind in pairs(parent.keys) do
				made.keys[key] = kind
			end
		end
		for _, key in ipairs(KEYS) do
			if not made.keys[key] and chance(0.4) then
				made.keys[key] = chance(0.2) and "Optional" or "Number"
			end
		end
		if index > 1 and not made.keys.r and chance(0.4) then
			made.keys.r = pick(records).name
		end
		made.keys["own" .. index] = chance(0.3) and "Number" or nil
		if not next(made.keys) then
			made.keys.a = "Number"
		end
		records[index] = made
	end
	local cases = {}
	for index = 1, chance(0.5) and 1 + random(2) or 0 do
		local made = add_type({ name = "K" .. index, keys = { type = { "t" .. index } }, parents = {} })
		for _, key in ipairs(KEYS) do
			made.keys[key] = chance(0.5) and "Number" or nil
		end
		cases[index] = made.name
	end
	if #cases > 1 then
		add_type({ name = "E1", cases = { cases[1], cases[2] } })
		if #cases > 2 then
			add_type({ name = "E2", cases = cases })
		end
	end

	for _, one in ipairs(types) do
		if one.cases then
			lines[#lines + 1] = "--: " .. one.name .. " = OneOf(" .. table.concat(one.cases, ", ") .. ")"
		else
			local fields = {}
			for key, kind in pairs(one.keys) do
				fields[#fields + 1] = key .. " = " .. (type(kind) == "table" and ("%q"):format(kind[1])
					or kind == "Optional" and "Optional(Number)" or kind)
			end
			table.sort(fields)
			lines[#lines + 1] = "--: " .. one.name .. " = { " .. table.concat(fields, ", ") .. " }"
			for _, parent in ipairs(one.parents) do
				lines[#lines + 1] = "--: extends(" .. one.name .. ", " .. parent .. ")"
			end
		end
	end

	local function add_place(made)
		made.ins, made.outs, made.uses, made.goes = {}, {}, {}, {}
		places[#places + 1] = made
		return made
	end
	local function flow(from, to)
		from.outs[#from.outs + 1], to.ins[#to.ins + 1] = to, from
	end
	-- meant: a type that would do for a place, so that most programs make sense
	for index = 1, 2 + random(6) do
		functions[index] = { name = "f" .. index, body = {}, place = add_place({ label = "p" .. index, meant = pick(types) }) }
	end
	for index = 1, 1 + random(4) do
		local written = pick(types)
		functions[#functions + 1] = { name = "g" .. index, body = {},
			place = add_place({ label = "w" .. index, written = written.name, meant = written }) }
	end
	lines[#lines + 1] = "local M = {}"
	local function key_of(made)
		made = made.cases and by_name[pick(made.cases)] or made
		local keys = {}
		for key, kind in pairs(made.keys) do
			keys[#keys + 1] = type(kind) ~= "table" and key ~= "r" and key or nil
		end
		table.sort(keys)
		return #keys > 0 and not chance(WILD) and pick(keys) or pick(KEYS)
	end
	local function fits_meant(from, to)
		return from == to or converts(from, to, by_name)
	end

	-- A literal of a type, as text and as a place.
	local function literal(depth, like)
		like = like.cases and by_name[pick(like.cases)] or like
		local place, items = add_place({ literal = {} }), {}
		for key, kind in pairs(like.keys) do
			if kind ~= "Optional" and not chance(WILD) or chance(0.5) then
				items[#items + 1] = key
			end
		end
		if chance(WILD) then
			local key = pick(KEYS)
			items[#items + 1] = not like.keys[key] and key or nil
		end
		table.sort(items)
		for index, key in ipairs(items) do
			local kind = like.keys[key]
			place.literal[key] = type(kind) == "table" and kind or true
			if type(kind) == "table" then
				items[index] = key .. (" = %q"):format(kind[1])
			elseif key == "r" and depth > 0 then
				local inner, text = literal(depth - 1, by_name[kind])
				inner.goes[#inner.goes + 1] = { place, "r" }
				items[index] = "r = " .. text
			elseif key == "r" then
				-- No literal without its records.
				items[index], place.literal.r = "a2 = 1", nil
				place.literal.a2 = true
			else
				items[index] = key .. " = 1"
			end
		end
		return place, "{ " .. table.concat(items, ", ") .. " }"
	end

	for _, func in ipairs(functions) do
		local place, body = func.place, func.body
		local function use(from, name, depth)
			for _ = 1, random(3) - 1 do
				local key = key_of(from.meant)
				if not from.written then
					from.uses[key] = true
					body[#body + 1] = "local _ = " .. name .. "." .. key
				end
			end
			for _ = 1, random(3) - 1 do
				local to = pick(functions)
				if fits_meant(from.meant, to.place.meant) or chance(WILD) then
					flow(from, to.place)
					body[#body + 1] = "M." .. to.name .. "(" .. name .. ")"
				end
			end
			if depth > 0 and not from.written and from.meant.keys and from.meant.keys.r and chance(0.7) then
				from.uses.r = true
				local inner = add_place({ owner = from, key = "r", meant = by_name[from.meant.keys.r] })
				body[#body + 1] = "local q = " .. name .. ".r"
				use(inner, "q", depth - 1)
			end
		end
		use(place, place.label, 1)
	end
	-- Something has to say of each that it is a record, where it is used or where it goes to. Else it is generic.
	for _, func in ipairs(functions) do
		local seen, waiting, is_record = { [func.place] = true }, { func.place }, false
		while #waiting > 0 do
			local one = table.remove(waiting)
			is_record = is_record or one.written or next(one.uses)
			for _, other in ipairs(one.outs) do
				if not seen[other] then
					seen[other], waiting[#waiting + 1] = true, other
				end
			end
		end
		if not is_record then
			local key = key_of(func.place.meant)
			func.place.uses[key] = true
			func.body[#func.body + 1] = "local _ = " .. func.place.label .. "." .. key
		end
	end
	for _ = 1, random(4) do
		local to = pick(functions)
		local place, text = literal(2, chance(WILD) and pick(types) or to.place.meant)
		flow(place, to.place)
		to.calls = to.calls or {}
		lines[#lines + 1] = false
		to.calls[#to.calls + 1] = "M." .. to.name .. "(" .. text .. ")"
	end

	local text = {}
	for _, line in ipairs(lines) do
		text[#text + 1] = line or nil
	end
	for _, func in ipairs(functions) do
		text[#text + 1] = "function M." .. func.name .. "(" .. func.place.label .. ")"
			.. (func.place.written and " --: is(" .. func.place.label .. ", " .. func.place.written .. ")" or "")
		for _, line in ipairs(func.body) do
			text[#text + 1] = "\t" .. line
		end
		text[#text + 1] = "end"
	end
	text[#text + 1] = "function M.never()"
	for _, func in ipairs(functions) do
		for _, line in ipairs(func.calls or {}) do
			text[#text + 1] = "\t" .. line
		end
	end
	text[#text + 1] = "end"
	return table.concat(text, "\n") .. "\n", places, types, by_name
end

-- The rule ------------------------------------------------------------------------------------------------------------

-- What each place is by the rule: { [place] = name }, or nothing if one is an error.
local function by_rule(places, types, by_name)
	local function converts_to(a, b)
		return converts(by_name[a], by_name[b], by_name)
	end
	local has
	function has(name, key)
		for _, case in ipairs(by_name[name].cases or {}) do
			if not has(case, key) then
				return false
			end
		end
		return by_name[name].cases ~= nil or by_name[name].keys[key] ~= nil
	end

	-- Places that hand records to each other in a circle are one.
	local reaches = {}
	for _, one in ipairs(places) do
		reaches[one] = {}
		for _, to in ipairs(one.outs) do
			reaches[one][to] = true
		end
	end
	local function close(relation)
		for _, middle in ipairs(places) do
			for _, from in ipairs(places) do
				if relation[from][middle] then
					for to in pairs(relation[middle]) do
						relation[from][to] = true
					end
				end
			end
		end
	end
	-- A written place takes and gives what converts, so no circle goes through it.
	for _, one in ipairs(places) do
		if one.written then
			reaches[one] = {}
		end
	end
	close(reaches)

	local names = {}
	for _, one in ipairs(places) do
		names[one] = one.written
	end
	local function part(owner, key)
		local name = names[owner]
		if name == nil or name == FAILED then
			return name
		end
		local made = by_name[name]
		local kind = (made.cases and by_name[made.cases[1]] or made).keys[key]
		return by_name[kind] and kind or FAILED
	end

	-- All that is known about a place now, in both directions, through what isn't known.
	local function look(one)
		local facts = { from = {}, to = {}, beside = {}, uses = {}, literals = {}, failed = false, one = one }
		local function visit(place, seen, forward, names_found)
			for key in pairs(forward and place.uses or {}) do
				facts.uses[key] = true
			end
			for _, other in ipairs(forward and place.outs or place.ins) do
				if not seen[other] then
					seen[other] = true
					if names[other] == FAILED then
						facts.failed = true
					elseif names[other] then
						names_found[names[other]] = true
					else
						visit(other, seen, forward, names_found)
					end
				end
			end
			for _, goes in ipairs(forward and place.goes or {}) do
				local name = part(goes[1], goes[2])
				if name == FAILED then
					facts.failed = true
				elseif name then
					names_found[name] = true
				end
			end
		end
		visit(one, { [one] = true }, true, facts.to)
		visit(one, { [one] = true }, false, facts.from)
		for _, other in ipairs(places) do
			if other == one or reaches[one][other] and reaches[other][one] then
				facts.literals[#facts.literals + 1] = other.literal
			end
		end
		if one.literal then
			for _, to in ipairs(one.outs) do
				if not names[to] then
					visit(to, { [to] = true, [one] = true }, false, facts.beside)
				end
			end
		end
		return facts
	end

	local function fits(name, facts)
		for from in pairs(facts.from) do
			if not converts_to(from, name) then
				return false
			end
		end
		for to in pairs(facts.to) do
			if not converts_to(name, to) then
				return false
			end
		end
		for key in pairs(facts.uses) do
			if not has(name, key) then
				return false
			end
		end
		for _, literal in ipairs(facts.literals) do
			local made = by_name[name]
			if made.cases then
				return false
			end
			for key, value in pairs(literal) do
				local kind = made.keys[key]
				if not kind or type(kind) == "table" and (type(value) ~= "table" or kind[1] ~= value[1]) then
					return false
				end
			end
			for key, kind in pairs(made.keys) do
				if kind ~= "Optional" and not literal[key] then
					return false
				end
			end
		end
		return true
	end

	local function decide(one)
		if one.owner then
			return part(one.owner, one.key)
		end
		local facts = look(one)
		local said, any = {}, #facts.literals > 0 or next(facts.uses) or next(facts.from) or next(facts.to)
		for _, names_found in ipairs({ facts.from, facts.to, facts.beside }) do
			for name in pairs(names_found) do
				said[name] = true
				for _, case in ipairs(#facts.literals > 0 and names_found ~= facts.from and by_name[name].cases or {}) do
					said[case] = true
				end
			end
		end
		for name in pairs(said) do
			local least = fits(name, facts)
			for other in pairs(said) do
				least = least and (not fits(other, facts) or converts_to(name, other))
			end
			if least then
				return name
			end
		end
		for name in pairs(said) do
			if fits(name, facts) then
				return FAILED
			end
		end
		local only
		for _, made in ipairs(types) do
			if any and not facts.failed and fits(made.name, facts) then
				if only then
					return FAILED
				end
				only = made.name
			end
		end
		return only or FAILED
	end

	while true do
		local waits, open = {}, false
		local function is_same(one, other)
			return one == other or reaches[one][other] and reaches[other][one]
		end
		-- Those about which nothing is said but where they go. All are, until one turns out not to be.
		local blank, again = {}, nil
		for _, one in ipairs(places) do
			blank[one] = not names[one] and #one.outs > 0 or nil
		end
		repeat
			again = false
			for one in pairs(blank) do
				for _, other in ipairs(places) do
					if is_same(one, other) and blank[one] then
						local stays = not (next(other.uses) or other.literal or other.owner or other.goes[1])
						for _, from in ipairs(other.ins) do
							stays = stays and (is_same(one, from) or blank[from])
						end
						if not stays then
							blank[one], again = nil, true
						end
					end
				end
			end
		until not again
		for _, one in ipairs(places) do
			waits[one] = {}
			if not names[one] then
				open = true
				for _, from in ipairs(one.ins) do
					waits[one][from] = not names[from] and not blank[from] or nil
				end
				for _, to in ipairs(blank[one] and one.outs or {}) do
					waits[one][to] = not names[to] or nil
				end
				if one.owner then
					waits[one][one.owner] = waits[one][one.owner] or not names[one.owner] or nil
				end
				for _, goes in ipairs(one.goes) do
					waits[one][goes[1]] = waits[one][goes[1]] or not names[goes[1]] or nil
				end
				for _, to in ipairs(one.outs) do
					-- What goes to a field waits for its owner.
					if to.owner then
						waits[one][to.owner] = waits[one][to.owner] or not names[to.owner] or nil
					end
					for _, member in ipairs(one.literal and not names[to] and places or {}) do
						for _, beside in ipairs(is_same(member, to) and member.ins or {}) do
							if not is_same(beside, to) and not blank[beside] then
								waits[one][beside] = waits[one][beside] or not names[beside] or nil
							end
						end
					end
				end
			end
		end
		if not open then
			break
		end
		close(waits)
		local now = {}
		for _, one in ipairs(places) do
			local first, group = not names[one], { one }
			for other in pairs(waits[one]) do
				if not waits[other][one] then
					first = false
				elseif other ~= one then
					group[#group + 1] = other
				end
			end
			if first then
				local known = false
				for _, other in ipairs(group) do
					for _, from in ipairs(other.ins) do
						known = known or names[from] ~= nil and names[from] ~= FAILED
					end
				end
				local gets = false
				for _, from in ipairs(one.ins) do
					gets = gets or names[from] ~= nil and names[from] ~= FAILED
				end
				-- Of a circle, all are the same.
				for _, other in ipairs(group) do
					if reaches[one][other] and reaches[other][one] then
						for _, from in ipairs(other.ins) do
							gets = gets or names[from] ~= nil and names[from] ~= FAILED
						end
					end
				end
				if gets or not known then
					now[one] = decide(one)
				end
			end
		end
		for one, name in pairs(now) do
			names[one] = name
		end
	end
	-- Whether what is written goes together with that, apart from the rule.
	for _, one in ipairs(places) do
		local name = names[one]
		for key in pairs(name ~= FAILED and one.uses or {}) do
			names[one] = has(name, key) and names[one] or FAILED
		end
		for _, to in ipairs(name ~= FAILED and one.outs or {}) do
			if names[to] ~= FAILED and not converts_to(name, names[to]) then
				names[one] = FAILED
			end
		end
		for _, goes in ipairs(name ~= FAILED and one.goes or {}) do
			local wanted = part(goes[1], goes[2])
			if wanted ~= FAILED and not converts_to(name, wanted) then
				names[one] = FAILED
			end
		end
	end
	return names
end

local core = require("core")

-- How the parameters of a program differ from the rule. Those that have to do with an error may be anything.
local function compare(program, places, names)
	local found, wrong = {}, {}
	local again
	repeat
		again = false
		for _, place in ipairs(places) do
			local list = { place.owner, unpack(place.outs) }
			for _, goes in ipairs(place.goes) do
				list[#list + 1] = goes[1]
			end
			for index = 1, #place.outs + 1 + #place.goes do
				local other = list[index]
				if other and (names[place] == FAILED or wrong[place] or names[other] == FAILED or wrong[other])
					and not (wrong[place] and wrong[other]) then
					wrong[place], wrong[other], again = true, true, true
				end
			end
		end
	until not again
	for node, one in pairs(program.types["main.lua"]) do
		if node.type == "Function" and node.params[1] then
			found[node.params[1].name] = core.show(one.params[1])
		end
	end
	for _, place in ipairs(places) do
		local name = names[place]
		if place.label and not wrong[place] and name ~= FAILED and found[place.label]
			and name ~= found[place.label]:gsub("^OneOf%(K1, K2%)$", "E1"):gsub("^OneOf%(K1, K2, K3%)$", "E2") then
			return place.label .. " is " .. name .. " by the rule, not " .. found[place.label]
		end
	end
	return nil
end

local passes, refused, failures = 0, 0, 0
for number = seed, seed + count - 1 do
	local source, places, types, by_name = make(outside.random(number), number % 3 * 0.04)
	local outcome = both({ main = source })
	local names, problem, failed = by_rule(places, types, by_name), nil, false
	for _, place in ipairs(places) do
		failed = failed or names[place] == FAILED
	end
	if outcome.broken or outcome.difference then
		problem = outcome.text or outcome.difference
	elseif failed then
		refused = refused + 1
		problem = outcome.passed and "an error is missing" or compare(outcome.program, places, names)
	elseif not outcome.passed then
		problem = outcome.text
	else
		passes = passes + 1
		problem = compare(outcome.program, places, names)
	end
	if count == 1 then
		outside.print(source .. tostring(outcome.text))
		for _, place in ipairs(places) do
			outside.print("  " .. (place.label or place.literal and "literal" or "field") .. " "
				.. (names[place] == FAILED and "?" or tostring(names[place])))
		end
	end
	if problem then
		failures = failures + 1
		if failures <= 3 then
			outside.print("FAIL " .. number .. ": " .. problem)
		end
	end
end
outside.print(("%d programs of records: %d pass, %d are refused, %d failures"):format(count, passes, refused, failures))
return failures == 0
