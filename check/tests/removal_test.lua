-- removal_test.lua <seed> <programs> [all]: random programs that pass with their types written, without some of them:
-- each alone in some programs, and all together. Then either the same types are found, or others that say less, or an
-- error asks for a type; and what the program does is still what the translation says. all: also prints how often what
-- happened.
--
-- A type that says less has a type parameter or any type where nothing needs a certain one, no Optional where nothing
-- can be missing, or another name for a record. Which name that is, is the question of rule_test.lua.
local outside = ...
local both = require("tests.both")(outside)
local core = require("core")
local programs = require("tests.programs")
local written = require("tests.written")

local seed, count = tonumber(outside.arguments[1]), tonumber(outside.arguments[2])
local EACH = 4
local ASKS = {
	" could be an? ", "^nothing says ", ", but no type with .* is declared$", " so it is no ", " a?n? ?.* doesn't have$",
	" seems to be ", " doesn't fit ", " and no type is for ", "^this function would have to give more results",
	"^this type would have to contain itself",
}

local function asks(message)
	for _, pattern in ipairs(ASKS) do
		if message:find(pattern) then
			return true
		end
	end
	return false
end

-- How a type that was found differs from the one that was there: marks what in `seen`, and returns whether that is fine.
local function compare(found, before, seen)
	if found.is_any or found.kind == "Optional" and found.of.name == "nil" or found.kind == "Unknown" then
		seen["any type"] = not before.is_any and before.kind ~= "Boolean" or nil
		return true
	elseif found.kind == "Parameter" then
		seen["type parameter"] = before.kind ~= "Parameter" or nil
		return true
	elseif before.kind == "Optional" and found.kind ~= "Optional" then
		seen["not Optional"] = true
		return compare(found, before.of, seen)
	elseif found.kind ~= before.kind then
		if found.kind == "Named" or found.kind == "OneOf" then
			seen[before.kind == "Map" and "a record instead of a Map" or "another name"] = true
			seen["a case"] = seen["a case"] or before.kind == "OneOf" or nil
			return before.kind == "Named" or before.kind == "OneOf" or before.kind == "Map"
		end
		return before.kind == "Unknown" or before.is_any or before.kind == "Parameter"
	elseif found.kind == "Optional" then
		return compare(found.of, before.of, seen)
	elseif found.kind == "Map" then
		return compare(found.key, before.key, seen) and compare(found.value, before.value, seen)
	elseif found.kind == "Function" then
		-- One that is only called, or that returns less than was written.
		if #found.params ~= #before.params or #found.results ~= #before.results then
			seen["another number of parameters or results"] = true
		end
		for _, field in ipairs({ "params", "results" }) do
			for index, one in ipairs(found[field]) do
				if before[field][index] and not compare(one, before[field][index], seen) then
					return false
				end
			end
		end
		return true
	elseif found.kind == "Named" or found.kind == "OneOf" then
		seen["another name"] = seen["another name"] or core.show(found) ~= core.show(before) or nil
	end
	return true
end

-- { [file, place and kind of node] = type }
local function by_place(program)
	local places = {}
	for path, types in pairs(program.types) do
		for node, found in pairs(types) do
			places[path .. " " .. (node.from or "") .. " " .. (node.type or "")] = found
		end
	end
	return places
end

local function is_one_of(sources, one)
	local name = sources[one.file]:sub(one.type_from, one.type_to):match("(E%d+)%)?$")
	return name ~= nil
end

-- Whether other types were found, and the error is the one that comes when those are written.
local function is_explained(sources, list, outcome)
	local names = {}
	for path, types in pairs(outcome.program.types) do
		for node, found in pairs(types) do
			for _, one in ipairs(node.name and list or {}) do
				if path == one.file .. ".lua" and node.name == one.target.name then
					names[#names + 1] = { one = one, found = found }
				end
			end
		end
	end
	for _, item in ipairs(names) do
		local one = item.one
		-- One case of a OneOf instead of it: the code for other cases, which can't run, reads fields of this one, and what
		-- doesn't fit there may be noticed elsewhere.
		local is_case = item.found.kind == "Named" and is_one_of(sources, one)
		local changed = written.with(sources, one, written.show(item.found, one.file, sources))
		for _, problem in ipairs(both(changed).errors) do
			if problem.message == outcome.errors[1].message or is_case and not asks(problem.message) then
				return true
			end
		end
	end
	if sources.m1 and (outcome.text:find(" may be nil", 1, true) or outcome.text:find(" is nil$")
		or outcome.text:find(" gets nothing$") or outcome.text:find(" only gets %d+ arguments?$")) then
		-- Whether another file passes `nil` is never found, by design.
		return true
	end
	if outcome.text:find("works for several types", 1, true) then
		-- Without its type, an entry of a definition table became generic.
		return true
	end
	-- A function whose results were written, though it doesn't give as many, or a parameter whose results were, though
	-- its calls use fewer. That it goes to a place with a written type isn't seen through a generic function.
	return outcome.text:find("' gives none", 1, true) ~= nil
		or outcome.text:find("gives? %d+ results?, but") ~= nil
		or outcome.text:find("Function%(.*, but .* is an? .*Function%(") ~= nil
end

local tries, same, asked, failures, kinds = 0, 0, 0, 0, {}
local random = outside.random(seed)

local function try(number, sources, list, before, results)
	tries = tries + 1
	local changed = written.without(sources, list)
	local outcome = both(changed)
	local problem
	if outcome.broken or outcome.difference then
		problem = outcome.text or outcome.difference
	elseif not outcome.passed then
		asked = asked + 1
		local has_asked = false
		for _, one in ipairs(outcome.errors) do
			has_asked = has_asked or asks(one.message)
		end
		if not has_asked and not is_explained(sources, list, outcome) then
			problem = outcome.text
		end
	else
		local seen, differs = {}, nil
		for place, found in pairs(by_place(outcome.program)) do
			if before[place] and not compare(found, before[place], seen) then
				differs = "at " .. place .. ": " .. core.show(found) .. " instead of " .. core.show(before[place])
			end
		end
		-- With one case of a OneOf instead of it, the code for other cases, which can't run, reads fields of this one.
		problem = not seen["a case"] and differs or nil
		for kind in pairs(seen) do
			kinds[kind] = (kinds[kind] or 0) + 1
		end
		same = same + (next(seen) and 0 or 1)
	end
	if problem then
		failures = failures + 1
		if failures <= 20 then
			local what = "all"
			if #list == 1 then
				what = list[1].file .. ": " .. sources[list[1].file]:sub(list[1].from, list[1].to)
			end
			outside.print("FAIL " .. number .. " without " .. what .. ": " .. problem)
		end
	end
	return results
end

for number = seed, seed + count - 1 do
	local sources = programs(outside.random(number))(0)
	local outcome = both(sources)
	if outcome.passed then
		local before, list = by_place(outcome.program), written.find(sources)
		try(number, sources, list, before)
		for _ = 1, math.min(EACH, #list) do
			try(number, sources, { list[random(#list)] }, before)
		end
	end
end
outside.print(("%d programs without some of their types: %d with the same, %d ask for one, %d failures"):format(tries, same,
	asked, failures))
if outside.arguments[3] then
	for kind, number in pairs(kinds) do
		outside.print("  " .. number .. " with " .. kind)
	end
end
return failures == 0
