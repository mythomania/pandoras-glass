-- alone_test.lua <seed> <programs>: random files that use one module with types left open. What is wrong in a file may
-- not depend on which others are checked, or when (closing.lua); and what is accepted has to run together.
local outside = ...
local checker = require("checker")
local run = require("tests.runner")(outside)

local seed, count = tonumber(outside.arguments[1]), tonumber(outside.arguments[2])

local MODULE = {
	"local kept = {}\nfunction M.put(x) kept[#kept + 1] = x end\nfunction M.first() return kept[1] end",
	"local numbers = {}\nfunction M.count(x) numbers[#numbers + 1] = x end\nfunction M.one() return numbers[1] end\nfunction M.total() local sum = 0 for _, x in ipairs(numbers) do sum = sum + x end return sum end",
	"local all = {}\nfunction M.add(x) all[#all + 1] = x end\nfunction M.each(f) for _, x in ipairs(all) do f(x) end end",
	"M.last = nil\nfunction M.set(x) M.last = x end\nfunction M.get() return M.last end",
	"M.on = false\nM.name = \"\"\nM.size = 1", "M.list = {}\nfunction M.length() return #M.list end", "M.map = {}\nfunction M.has(k) return M.map[k] ~= nil end",
	"M.items = { 1, 2 }", "M.record = { a = 1, b = \"b\" }", "M.handler = nil\nfunction M.run(x) if M.handler then return M.handler(x) end return nil end",
	"M.change = function(x) return x end", "M.tools = { id = function(x) return x end, less = function(a, b) return a < b end }",
	"local cache = {}\nfunction M.memo(k, f) if not cache[k] then cache[k] = f(k) end return cache[k] end",
	"local C = {}\nC.__index = C\nfunction C:get() return self.value end\nfunction C:set(x) self.value = x end\nfunction M.new(x) return setmetatable({ value = x, other = nil }, C) end\nM.shared = M.new(nil)",
	"local D = {}\nD.__index = D\nfunction D:more(x) self.sum = self.sum + x end\nlocal d = setmetatable({ sum = 0, top = nil }, D)\nM.counter = d\nfunction M.top(x) if not d.top or x > d.top then d.top = x end return d.top end",
	"local texts = {} --: is(texts, List(String))\nfunction M.text(x) texts[#texts + 1] = x end\nfunction M.texts() return texts end",
	"local function pass(...) return ... end\nM.pass = pass\nM.both = { pass = function(...) return ... end }",
	"local held = weak_map()\nfunction M.hold(k, v) held[k] = v end\nfunction M.held(k) return held[k] end",
}
local VALUES = { "1", "2", '"a"', "true", "false", "{}", "{ 1 }", "{ name = \"a\" }", "nil", "|x| -> x", "|x| -> 1", "function() end", "m", "tostring" }
local DO = {
	"m.put(%s)", "m.count(%s)", "m.add(%s)", "m.set(%s)", "m.last = %s", "m.on = %s", "m.name = %s", "m.size = %s", "m.list[1] = %s", "m.list[#m.list + 1] = %s",
	"table.insert(m.list, %s)", "m.map.a = %s", "m.map[\"b\" .. \"c\"] = %s", "m.map[1] = %s", "m.items[1] = %s", "m.items[3] = %s", "table.insert(m.items, %s)",
	"m.record.a = %s", "m.record.c = %s", "m.record[\"a\" .. \"b\"] = %s", "m.handler = %s", "m.change = %s", "m.tools.id = %s", "m.shared:set(%s)", "m.shared.value = %s", "m.shared.other = %s",
	"m.shared.new = %s", "m.counter:more(%s)", "m.counter.sum = %s", "m.counter.top = %s", "m.text(%s)", "m.fresh = %s", "m.hold(\"k\", %s)", "m.hold(%s, 1)", "m.list = %s", "m.map = %s", "m.shared = %s",
	"function m.first() return %s end", "local list = m.list list[2] = %s", "local s = m.shared s.value = %s",
}
local READ = {
	"m.first()", "m.one()", "m.total()", "m.get()", "m.last", "m.on", "m.name", "m.size", "m.list[1]", "m.length()", "m.map.a", "m.map[1]", "m.has(%s)", "m.items[1]", "m.items[3]",
	"m.record.a", "m.record.c", "m.run(%s)", "m.change(%s)", "m.tools.id(%s)", "m.tools.less(%s, %s)", "m.memo(%s, |k| -> %s)", "m.shared:get()", "m.shared.value", "m.shared.other", "m.shared.new",
	"m.new(%s):get()", "m.new(%s).value", "m.counter.sum", "m.counter.top", "m.top(%s)", "m.texts()[1]", "m.pass(%s)", "m.both.pass(%s, %s)", "m.held(\"k\")", "m.fresh", "m.handler",
	"m.tools.less", "m.change", "m.shared",
}
local USE = {
	"local y = x + 1", "local y = x:upper()", "local y = x .. \"\"", "local y = x(1)", "local y = x.name", "for _, z in ipairs(x) do local y = z + 1 end", "for k in pairs(x) do local y = k:upper() end",
	"local y = x == 1", "local y = x < 2", "local y = x --: is(y, String)", "local y = x --: is(y, List(Number))", "x.name = 1", "local y = x(1) + 1", "if x == true then local y = 1 end",
}

local function files_errors(sources, order)
	local paths = {}
	for name in pairs(sources) do
		paths[#paths + 1] = name .. ".lua"
	end
	table.sort(paths)
	local check, found = checker({ provided = outside.names, annotation_names = require("repository").annotation_names,
		module_roots = { { "", "" } }, outside = {} }, outside.names, paths, function(path) return sources[path:sub(1, -5)] end), {}
	for _, name in ipairs(order) do
		check(name .. ".lua")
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
	local function pick(list)
		return list[random(#list)]
	end
	-- Mostly what the module has, so that not everything is refused.
	local function fitting(list, module)
		for _ = 1, 40 do
			local text = pick(list)
			local name = text:match("m%.(%w+)")
			if module:find("M%." .. name .. "%f[%W]") then
				return text
			end
		end
		return pick(list)
	end
	local function filled(text)
		return (text:gsub("%%s", function() return pick(VALUES) end))
	end
	local pieces = {}
	for index = 1, random(1, 3) do
		pieces[index] = pick(MODULE)
	end
	local sources = { m = "local M = {}\n" .. table.concat(pieces, "\n") .. "\nreturn M" }
	local names = { "a", "b", "c" }
	for _, name in ipairs(names) do
		local lines = { "local m = require(\"m\")" }
		for _ = 1, random(1, 3) do
			lines[#lines + 1] = random(2) == 1 and filled(fitting(DO, sources.m))
				or "do local x = " .. filled(fitting(READ, sources.m)) .. (random(3) > 1 and " if x then " or " do ") .. pick(USE) .. "\nend end"
		end
		sources[name] = table.concat(lines, "\n") .. "\nreturn 1"
	end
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
