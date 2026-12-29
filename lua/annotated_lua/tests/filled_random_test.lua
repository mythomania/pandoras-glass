-- filled_random_test.lua <seed> <programs> [show]: random programs that put tables somewhere and change them, through several names, in branches and
-- loops. Each runs often, by a random way, and notes which change comes after its table was put somewhere. One for which filled.lua reports
-- nothing must not have any; of several, it may leave some out.
-- What it reports and no run shows is only counted: it may take a way that no run took, or one that no run can take.
-- show: prints those programs
local outside = ...
local run = require("annotated_lua.tests.runner")(outside)
local seed, count, shows = tonumber(outside.arguments[1]), tonumber(outside.arguments[2]), outside.arguments[3] == "show"
local RUNS = 300

-- -> what the checker reads and what runs, line by line the same
local function program(random)
	local checked, running, depth, budget = {}, {}, 0, 5 + random(12)
	local fresh = 0
	local function line(source, other)
		checked[#checked + 1], running[#running + 1] = source, other or source
	end
	local function pick(list) return list[random(#list)] end
	local statements
	-- names: the locals in scope. in_loop: 2 where `break` and `continue` can stand, 1 for `break` alone
	local function statement(names, in_loop)
		local way, a, b = random(22), pick(names), pick(names)
		budget = budget - 1
		if way <= 5 then
			line(("%s.n = 1"):format(a), ("change(%s, %d)"):format(a, #checked + 1))
		elseif way <= 8 then
			line(("all[#all + 1] = %s"):format(a), ("put(%s)"):format(a))
		elseif way <= 10 then
			line(("%s = { n = 0 }"):format(a))
		elseif way <= 13 then
			line(("%s = %s"):format(a, b))
		elseif way == 14 then
			line(("%s, %s = %s, %s"):format(a, b, b, a))
		elseif way == 15 then
			line(("%s = any() ? %s : %s"):format(a, b, pick(names)))
		elseif way == 16 then
			fresh = fresh + 1
			local name = "l" .. fresh
			line(random(2) == 1 and ("local %s = { n = 0 }"):format(name) or ("local %s = %s"):format(name, a))
			names[#names + 1] = name
		elseif depth > 3 then
			line("any()")
		else
			depth = depth + 1
			-- In a `repeat`, `continue` can't pass a local of the body.
			local function body(is_loop, is_repeat)
				local inner = { unpack(names) }
				statements(inner, is_loop and (is_repeat and 1 or 2) or in_loop, 1 + random(4))
				if (in_loop or is_loop) and random(4) == 1 then
					line(random(3) == 1 and (is_loop and not is_repeat or not is_loop and in_loop == 2) and "continue" or "break")
				elseif random(12) == 1 then
					line("return")
				end
			end
			if way <= 19 then
				line("if any() then")
				body(false)
				if random(3) == 1 then
					line("elseif any() then")
					body(false)
				end
				if random(2) == 1 then
					line("else")
					body(false)
				end
				line("end")
			elseif way == 20 then
				line("repeat")
				body(true, true)
				line("until any()")
			else
				line(random(3) == 1 and "while true do" or random(2) == 1 and "while any() do" or "for _ = 1, few() do")
				body(true)
				line("end")
			end
			depth = depth - 1
		end
	end
	function statements(names, in_loop, most)
		for _ = 1, most do
			if budget > 0 then statement(names, in_loop) end
		end
	end
	line("local all, any, few = {}, ...", "local change, put, any, few = ...")
	line("local a, b, c = { n = 0 }, { n = 0 }, { n = 0 }")
	while budget > 0 do statement({ "a", "b", "c" }, false) end
	return table.concat(checked, "\n") .. "\n", table.concat(running, "\n") .. "\n"
end

local failures, reported, unseen = 0, 0, 0
for index = 0, count - 1 do
	local random = outside.random(seed + index)
	local source, running = program(random)
	local outcome = run({ main = source }, true)
	local said, late = {}, {}
	for _, one in ipairs(outcome.errors) do
		if one.message:find("is changed after", 1, true) then
			local _, before = source:sub(1, one.from):gsub("\n", "")
			said[before + 1] = true
		end
	end
	local compiled = outside.load_text(running, "running", {})
	for _ = 1, RUNS do
		local was_put, steps = {}, 0
		-- What ends one without an end is no failure.
		outside.limited(20, function()
			compiled(function(t, at) if was_put[t] then late[at] = true end end, function(t) was_put[t] = true end, function()
				steps = steps + 1
				if steps > 60 then error("endless") end
				return random(2) == 1
			end, function() return random(4) - 1 end)
		end)
	end
	local missed, only_said = {}, {}
	for at in pairs(late) do if not said[at] then missed[#missed + 1] = at end end
	for at in pairs(said) do
		reported = reported + 1
		if not late[at] then only_said[#only_said + 1] = at end
	end
	unseen = unseen + #only_said
	if #missed > 0 and not next(said) or outcome.broken then
		failures = failures + 1
		outside.print(("seed %d: %s\n%s"):format(seed + index, outcome.broken or "missed in line " .. table.concat(missed, ", "), source))
	elseif shows and #only_said > 0 then
		outside.print(("seed %d: only said for line %s\n%s"):format(seed + index, table.concat(only_said, ", "), source))
	end
end
outside.print(("%d programs that change tables: %d changes too late, %d of them in no run, %d failures"):format(count, reported, unseen, failures))
return failures == 0
