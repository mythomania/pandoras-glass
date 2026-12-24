-- Checks a program, runs what passes in LuaJIT and its translation in the interpreter, and compares what they did.
--
-- both(outside, typecheck?) -> run. typecheck: to use instead of typecheck.lua, as is outside.typecheck, by which
--   mistakes_test.lua gives other tests a broken one
-- run(sources, find?) -> outcome. sources: { [name] = source }, with "main"; they require each other by name
--   passed; errors: those of typecheck.lua; text: the first of them as "line: message"
--   difference: how LuaJIT and the interpreter disagree. crash: LuaJIT used a value as the wrong kind
--   failed: the error that both ended with. skipped: why nothing was compared
local interpret = require("tests.interpret")
local library = require("tests.library")
local names = require("names")
local source_file = require("source_file")

local STEPS = 200000

local annotation_names = {}
for name in ("is extends is_function inline_for_typechecking Function Optional String Number Boolean Map List OneOf Method Distinct")
	:gmatch("%S+") do
	annotation_names[name] = true
end

-- What LuaJIT says when a value is of the wrong kind.
local function is_crash(message)
	message = tostring(message)
	-- What a format makes of its arguments is up to the text of the format, so it is no question of types.
	if message:find("bad argument #%d+ to 'format'") then
		return false
	end
	for _, pattern in ipairs({ "attempt to ", "bad argument.*expected, got", "bad argument.*value expected", "index is nil",
		"invalid replacement value" }) do
		if message:find(pattern) then
			return true
		end
	end
	return false
end

local function without_place(message)
	return (tostring(message):gsub("^[%w_./]+:%d+: ", ""))
end

-- How a value of LuaJIT is not what stands for a value of the core of that type, or nothing.
local function difference(wanted, value, found, path, seen)
	local kind = wanted.kind
	if kind == "Optional" then
		if value == interpret.NONE then
			return found ~= nil and path .. ": expected nil, got " .. tostring(found) or nil
		end
		return difference(wanted.of, value.some, found, path, seen)
	elseif kind == "Number" or kind == "String" or kind == "Boolean" then
		if kind == "String" and type(found) == "string" then
			-- What `tostring` gives for a table has its address.
			value, found = value:gsub(": 0x%x+", ""), found:gsub(": 0x%x+", "")
		end
		if value ~= found and (value == value or found == found) then
			return path .. ": expected " .. tostring(value) .. ", got " .. type(found) .. " " .. tostring(found)
		end
		return nil
	elseif kind == "Function" then
		return type(found) ~= "function" and path .. ": expected a function, got " .. type(found) or nil
	elseif type(found) ~= "table" then
		return path .. ": expected a table, got " .. type(found) .. " " .. tostring(found)
	elseif kind == "OneOf" then
		return difference(value.case, value.record, found, path, seen)
	end
	local identity = kind == "Map" and value or value.id
	if seen[identity] or seen[found] then
		return seen[identity] ~= found and path .. ": another table" or nil
	end
	seen[identity], seen[found] = found, true
	if kind == "Map" then
		local count = 0
		for _, entry in ipairs(value.map) do
			if entry.value ~= nil then
				count = count + 1
				local key = entry.key
				if type(key) ~= "table" then
					local problem = difference(wanted.value, entry.value, found[key], path .. "[" .. tostring(key) .. "]", seen)
					if problem then
						return problem
					end
				end
			end
		end
		for _ in pairs(found) do
			count = count - 1
		end
		return count ~= 0 and path .. ": " .. -count .. " more keys than expected" or nil
	end
	for _, key in ipairs(wanted.keys) do
		local part, problem = wanted.parts[key], nil
		local at = path .. "." .. key
		if part.how == "tag" then
			problem = found[key] ~= part.value and at .. ": another tag" or nil
		elseif part.how == "method" then
			problem = type(found[key]) ~= "function" and at .. ": no method" or nil
		else
			problem = difference(part.type, value.parts[key].value, found[key], at, seen)
		end
		if problem then
			return problem
		end
	end
	return nil
end

return function(outside, typecheck)
	typecheck = typecheck or outside.typecheck or require("typecheck")
	local provided, inside = { globals = {}, modules = outside.names.modules }, { globals = {}, modules = outside.names.modules }
	for _, side in ipairs({ provided, inside }) do
		for name, value in pairs(outside.names.globals) do
			side.globals[name] = value
		end
		side.globals.attempt, side.globals.weak_map = true, true
	end

	return function(sources, find)
		local paths = {}
		for name in pairs(sources) do
			paths[#paths + 1] = name .. ".lua"
		end
		table.sort(paths)
		local check_names = names({ provided = provided, annotation_names = annotation_names,
			module_roots = { { "", "" } }, outside = {} }, inside, paths)
		local check = typecheck(check_names, function(path)
			return sources[path:sub(1, -5)]
		end, find)
		local ran, program, errors = pcall(check, "main.lua")
		if not ran then
			return { passed = false, broken = tostring(program), errors = {}, text = "the checker failed: " .. tostring(program) }
		end
		-- What places say is only looked at when they are printed.
		local printed, problem = pcall(source_file.show_all, errors, function(path)
			return sources[path:sub(1, -5)]
		end)
		if not printed then
			return { passed = false, broken = problem, errors = errors, text = "the errors can't be printed: " .. problem }
		end
		local outcome = { passed = #errors == 0, errors = errors, program = program }
		if #errors > 0 then
			local first = errors[1]
			outcome.text = source_file.place(sources[first.file:sub(1, -5)], first.from) .. ": " .. first.message
			for _, problem in ipairs(errors) do
				outcome.core = outcome.core or problem.core and problem.message
			end
			return outcome
		end

		local expected = interpret.run(program, STEPS)
		if expected.wrong then
			outcome.difference = "the core went wrong: " .. expected.wrong
		elseif expected.endless then
			outcome.skipped = "endless"
			return outcome
		end

		local loaded = {}
		local function load_file(name)
			local globals = library(function(message)
				outcome.crash = outcome.crash or is_crash(message) and message or nil
			end)
			function globals.require(required)
				if required == "bit" then
					return globals.bit
				end
				if loaded[required] == nil then
					local result = load_file(required)()
					loaded[required] = result == nil and true or result
				end
				return loaded[required]
			end
			return outside.load_text(sources[name], name, globals)
		end
		local function collect(good, ...)
			return good, { ... }, select("#", ...)
		end
		local good, results, count = collect(pcall(load_file("main")))
		if not good and is_crash(results[1]) then
			outcome.crash = outcome.crash or results[1]
		end
		if outcome.crash then
			outcome.difference = outcome.difference or "LuaJIT used a value as the wrong kind"
			return outcome
		elseif expected.undetermined then
			outcome.skipped = "undetermined"
			return outcome
		elseif outcome.difference then
			return outcome
		elseif good ~= (expected.failed == nil) then
			outcome.difference = good and "only the interpreter failed: " .. tostring(expected.failed)
				or "only LuaJIT failed: " .. tostring(results[1])
			return outcome
		elseif not good then
			outcome.failed = without_place(expected.failed)
			-- The names of library functions in their errors depend on how they are called.
			local both = { outcome.failed, without_place(results[1]) }
			for index, text in ipairs(both) do
				both[index] = text:gsub(" to '.-'", ""):gsub("argument #%-?%d+", "argument")
			end
			if both[1] ~= both[2] then
				outcome.difference = "expected the error " .. both[1] .. ", got " .. both[2]
			end
			return outcome
		elseif count > #program.results then
			outcome.difference = "expected " .. #program.results .. " results, got " .. count
			return outcome
		end
		local seen = {}
		for index, wanted in ipairs(program.results) do
			outcome.difference = outcome.difference
				or difference(wanted, expected.results[index], results[index], "result " .. index, seen)
		end
		outcome.results, outcome.types = expected.results, program.results
		return outcome
	end
end
