-- fields_test.lua <seed> <programs> [show]: random programs that test fields and use them, while tables that have several
-- names are changed: directly, by functions, in loops and in conditions. One that is accepted must run without a crash.
local outside = ...
local run = require("annotated_lua.tests.runner")(outside)
local seed, count = tonumber(outside.arguments[1]), tonumber(outside.arguments[2])

local HEAD = [[
local M = {}
--: Node = { name = String, next = Optional(Node), other = Optional(Node) }
local function clear(n) --: is(n, Node)
	n.next = nil
	return true
end
local function relink(n, to) --: is(n, Node); is(to, Node)
	if n.next then n.next.next = nil end
	n.next = to
	return true
end
function M.f(a, b, c, map, list, key, start, size, counts) --: is(a, Node); is(b, Node); is(c, Node)
	--: is(map, Map(String, Node)); is(list, List(Node)); is(key, String); is(start, Optional(Node))
	--: is(size, Optional(Number)); is(counts, Optional(Map(Number, Number)))
	local shared = start
	local function drop() shared = nil start = nil a.next = nil size = nil counts = nil return true end
	local function fill() shared = b map[key] = c return true end
	local function sink(text) --: is(text, String)
		return #text > 0
	end
	local function text_after() drop() return "t" end
	local function node_after() drop() return b end
	local function number_after() drop() return 1 end
]]
local TAIL = [[
	return sink(a.name) and drop() and fill()
end
local a, b, c = nil, nil, nil
]]

local function program(random)
	local lines, tested, depth = {}, {}, 1
	local function pick(list)
		return list[random(#list)]
	end
	local function add(text)
		lines[#lines + 1] = ("\t"):rep(depth) .. text
	end
	local function local_name()
		return pick({ "a", "b", "c" })
	end
	-- A place that can be nil.
	local function place()
		if #tested > 0 and random(3) > 1 then
			return pick(tested)
		end
		local root = local_name()
		return pick({ root .. ".next", root .. ".next", root .. ".other", "map[key]", "map.x", "list[1]", "shared", "start",
			root .. ".next.next" })
	end
	local function use(of)
		return pick({ "sink(" .. of .. ".name)", "sink(" .. of .. ".name:upper())", "#" .. of .. ".name > 1" })
	end
	-- Something that may change what was tested.
	local function change()
		local name, other = local_name(), local_name()
		return pick({ name .. ".next = nil", name .. ".next = " .. other, name .. ".other = " .. other, name .. " = " .. other,
			name .. ".name = \"n\"", "map[key] = nil", "map.x = nil", "map[key] = " .. name, "list[1] = nil", "table.remove(list)",
			"table.insert(list, " .. name .. ")", "clear(" .. name .. ")", "relink(" .. name .. ", " .. other .. ")", "drop()", "fill()",
			"key = \"y\"", "shared = nil", "shared = " .. name, name .. ".next, " .. other .. ".next = nil, " .. name,
			"local text = tostring(key):gsub(\"x\", function() drop() return \"\" end)", "table.sort(list, function() return drop() end)",
			"local size = math.max(1, #list)" })
	end
	-- Something is tested, and used after something else ran in the middle of the same statement.
	local function between(of)
		return pick({ of .. "?.name = text_after()", of .. "?.next = node_after()", of .. "?.name = text_after() .. " .. "\"a\"",
			of .. "?.next?.name = text_after()", "if " .. of .. " then " .. of .. ".name = text_after() end",
			"local _ = " .. of .. "?.name:sub(number_after())", "if " .. of .. " then local _ = " .. of .. ".name .. text_after() end",
			"counts?.[number_after()] = 1", "counts?.[1] = number_after()", "counts?.[1] += number_after()", "local _ = counts?.[number_after()]",
			"if counts then counts[number_after()] = 1 end", "if size then local _ = size + number_after() end",
			"if size then local _ = number_after() + size end", "if size then local _ = { [size] = number_after() } end",
			"if size then local _ = size .. text_after() end", "if size and size < number_after() then drop() end",
			"if counts then counts[1], key = number_after(), \"x\" end", "if start then start.name, start = text_after(), " .. local_name() .. " end" })
	end
	local block
	local function statement()
		local kind, of = random(14), place()
		if kind <= 3 then
			add("if " .. of .. pick({ "", "", " ~= nil", " and drop()", " and fill()", " and " .. use(of) }) .. " then")
			tested[#tested + 1] = of
			block()
			tested[#tested] = nil
			add("end")
		elseif kind == 4 then
			add("if not " .. of .. " then " .. pick({ "return", of .. " = " .. local_name(), "drop() return" }) .. " end")
			tested[#tested + 1] = of
		elseif kind == 5 then
			add(pick({ "for i = 1, 2 do", "for _, n in ipairs(list) do", "for k in pairs(map) do" }))
			block()
			if random(3) == 1 then
				add("\tif sink(key) then " .. pick({ change() .. " break", change() .. " continue", "break" }) .. " end")
			end
			add("end")
		elseif kind == 6 then
			add("local seen" .. #lines .. " = " .. of .. " and " .. use(of) .. " or " .. pick({ "drop()", "fill()", "false" }))
		elseif kind <= 9 and #tested > 0 then
			add("local got" .. #lines .. " = " .. use(pick(tested)))
		elseif kind <= 11 then
			add(between(of))
		else
			add(change())
		end
	end
	function block()
		depth = depth + 1
		for _ = 1, random(3) do
			if depth < 5 then
				statement()
			end
		end
		if #tested > 0 then
			add("local at_end" .. #lines .. " = " .. use(pick(tested)))
		end
		depth = depth - 1
	end
	for _ = 1, random(4) + 1 do
		statement()
	end
	return HEAD .. table.concat(lines, "\n") .. "\n" .. TAIL
end

-- Calls it with tables that have one another in all ways, so that the names stand for the same ones often.
local function with_calls(source, random)
	local calls = {}
	for index = 1, 8 do
		local names = { "a", "b", "c" }
		local function any()
			return names[random(3)]
		end
		calls[index] = ([[
do
	local a = { name = "a" } --: is(a, Node)
	local b = { name = "b" } --: is(b, Node)
	local c = { name = "c" } --: is(c, Node)
	a.next, b.next, c.next = %s, %s, %s
	a.other, b.other = %s, %s
	M.f(%s, %s, %s, { x = %s, y = %s }, { %s, %s }, "x", %s, 1, { 1 })
end
]]):format(any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any())
	end
	return source:gsub("local a, b, c = nil, nil, nil\n$", "") .. table.concat(calls) .. "return M\n"
end

local accepted, crashed, failures = 0, 0, 0
for number = seed, seed + count - 1 do
	local random = outside.random(number)
	local source = with_calls(program(random), random)
	local outcome = run({ main = source })
	local is_accepted = #outcome.errors == 0
	accepted = accepted + (is_accepted and 1 or 0)
	crashed = crashed + (outcome.crash and 1 or 0)
	if outcome.broken or is_accepted and outcome.crash then
		failures = failures + 1
		outside.print("FAIL " .. number .. ": " .. (outcome.broken or outcome.crash) .. "\n" .. source)
	end
	if outside.arguments[3] == "show" then
		outside.print(source .. "\n" .. (outcome.broken or outcome.text or "") .. "\n" .. tostring(outcome.failed))
	end
end
outside.print(("%d programs, %d accepted, %d crash, %d failures"):format(count, accepted, crashed, failures))
return failures == 0
