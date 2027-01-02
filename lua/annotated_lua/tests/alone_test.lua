-- alone_test.lua <seed> <programs>: random files that use one module with types left open. What is wrong in a file may
-- not depend on which others are checked, or when (closing.lua); and what is accepted has to run together.
local outside = ...
local checker = require("annotated_lua.checker")
local run = require("annotated_lua.tests.runner")(outside)

local seed, count = tonumber(outside.arguments[1]), tonumber(outside.arguments[2])

local next_program = require("annotated_lua.tests.modules")
local USERS = { "a", "b", "c" }

local function files_errors(sources, order)
	local paths = {}
	for name in pairs(sources) do
		paths[#paths + 1] = name .. ".lua"
	end
	table.sort(paths)
	local check, found = checker({ provided = outside.names, annotation_names = require("pdog.conventions").annotation_names,
		module_roots = { { "", "" } }, unrestricted_files = {} }, outside.names, paths, function(path) return sources[path:sub(1, -5)] end), {}
	local ran, problem = pcall(function()
		for _, name in ipairs(order) do
			check(name .. ".lua")
		end
	end)
	if not ran then
		for _, path in ipairs(paths) do outside.print("-- " .. path .. "\n" .. sources[path:sub(1, -5)]) end
		error(problem, 0)
	end
	for _, one in ipairs(check.errors()) do
		local name = one.file:sub(1, -5)
		found[name] = (found[name] or "") .. "\n" .. one.from .. ": " .. one.message
	end
	return found
end

local failures, accepted = 0, 0
local function fail(number, why, sources)
	failures = failures + 1
	if failures <= 5 then
		outside.print("FAIL " .. number .. ": " .. why)
		for _, name in ipairs({ "m", "a", "b", "c" }) do
			outside.print("-- " .. name .. "\n" .. sources[name])
		end
	end
end
for number = seed, seed + count - 1 do
	local random = outside.random(number)
	local sources, names = next_program(random), USERS
	local first, last = files_errors(sources, { "a", "b", "c" }), files_errors(sources, { "c", "b", "a" })
	local has_error, module = false, files_errors(sources, { "m" }).m
	for _, name in ipairs(names) do
		local alone = files_errors(sources, { name })
		has_error = has_error or next(alone) ~= nil
		if alone.m ~= module then
			fail(number, "m gets an error from " .. name .. ":" .. tostring(alone.m), sources)
			break
		elseif alone[name] ~= first[name] or alone[name] ~= last[name] then
			fail(number, name .. " alone: " .. tostring(alone[name]) .. "\ntogether: " .. tostring(first[name]) .. "\nin the other order: "
				.. tostring(last[name]), sources)
			break
		end
	end
	-- What is accepted has to run: without the statements that aren't.
	local dropped = 0
	while has_error and not module do
		has_error = false
		for _, name in ipairs(names) do
			local found, at, lines = "\n" .. (files_errors(sources, { name })[name] or ""), 0, {}
			for line in (sources[name] .. "\n"):gmatch("(.-\n)") do
				local is_wrong = false
				for from in found:gmatch("\n(%d+): ") do
					is_wrong = is_wrong or tonumber(from) > at and tonumber(from) <= at + #line
				end
				lines[#lines + 1] = not is_wrong and line or line:find("^do local") and "do " or line:find("^end") and line or "\n"
				at = at + #line
				has_error, dropped = has_error or is_wrong, dropped + (is_wrong and 1 or 0)
			end
			sources[name] = table.concat(lines):gsub("\n$", "")
		end
		assert(dropped < 100, "the same statement stays wrong")
	end
	if not module then
		accepted = accepted + 1
		for _, order in ipairs({ "abc", "cba" }) do
			sources.main = order:gsub("%a", "require(\"%0\")\n")
			local outcome = run(sources)
			if outcome.broken or outcome.crash then
				fail(number, outcome.broken or outcome.crash, sources)
				break
			end
		end
	end
end
outside.print(("%d programs of files with one module: %d accepted, %d failures"):format(count, accepted, failures))
return failures == 0
