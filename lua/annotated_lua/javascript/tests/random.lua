-- random(roll, count) -> { head, functions, tail }: a random module in typed Lua, made so that the two languages would
-- differ if the compiler were careless: 0, "", nil and false, remainders, lists from 1, values that are set and used at
-- the same time, letters outside of ASCII. roll(n): a whole number from 1 to n. Each function is a text, so that one that
-- the compiler refuses can be left out.
local HEAD = [==[
-- Made by lua/annotated_lua/javascript/tests/random.lua.
local texts = require("unicode.text_operations")

local M = {}
--: Rec = { n = Optional(Number), s = Optional(String), b = Boolean, next = Optional(Rec) }
--: Circle = { kind = "circle", r = Number }
--: Text = { kind = "text", s = String }
--: Nothing = { kind = "nothing" }
--: Shape = OneOf(Circle, Text, Nothing)

local Counter = {}
Counter.__index = Counter

local function counter(start, name)
	--: is(start, Optional(Number))
	--: is(name, String)
	local seen = {}
	--: is(seen, List(Number))
	local self = setmetatable({ count = start or 0, name = name, seen = seen, last = nil }, Counter)
	if start then self:add(1) end
	return self
end

local function note(self, n)
	--: is(self, Counter)
	--: is(n, Number)
	self.seen[#self.seen + 1], self.last = n, n
	if #self.seen > 3 then table.remove(self.seen, 1) end
end

function Counter:add(n)
	--: is(n, Number)
	self.count = (self.count + n) % 1009
	note(self, self.count)
	return self.count
end

function Counter:tell()
	local parts = { self.name }
	for _, n in ipairs(self.seen) do parts[#parts + 1] = ("%d"):format(n) end
	parts[#parts + 1] = self.last and ("%d"):format(self.last) or "none"
	return table.concat(parts, "/")
end

local function copy(list)
	--: is(list, List(Number))
	local new = {}
	--: is(new, List(Number))
	-- Loops go over this while the list grows, so without an end it doubles each time.
	for i = 1, math.min(#list, 8) do new[#new + 1] = list[i] or 0 end
	return new
end

local function shown(shape)
	--: is(shape, Shape)
	if shape.kind == "circle" then return ("%d"):format(shape.r)
	elseif shape.kind == "text" then return shape.s
	else return "nothing" end
end

local function down(n, sum, list)
	--: is(n, Number)
	--: is(sum, Number)
	--: is(list, List(Number))
	--: returns(Number)
	if n <= 0 then return sum end
	return down(n - 1, (sum + n + (list[n] or 0)) % 1009, list)
end

local function show(line, l, w, m, set, r, c)
	--: is(line, Function({ String }, {}))
	--: is(l, List(Number))
	--: is(w, List(String))
	--: is(m, Map(String, Number))
	--: is(set, Set(String))
	--: is(r, Rec)
	--: is(c, Counter)
	local keys = {}
	--: is(keys, List(String))
	for key, value in pairs(m) do keys[#keys + 1] = key .. "=" .. ("%d"):format(value) end
	table.sort(keys)
	local inside = {}
	--: is(inside, List(String))
	for key in pairs(set) do inside[#inside + 1] = key end
	table.sort(inside)
	local parts = {}
	--: is(parts, List(String))
	for i, one in ipairs(l) do parts[i] = ("%d"):format(one) end
	line(table.concat({ table.concat(parts, ","), table.concat(w, ","), table.concat(keys, ","), table.concat(inside, ","),
		r.n and "n" .. ("%d"):format(r.n) or "-", r.s or "-", r.b and "yes" or "no", r.next and (r.next.s or "?") or "alone",
		c:tell() }, "|"))
end
]==]

local WORDS = { '""', '"a"', '"b"', '"ab"', '"é"', '"😀"', '"！"', '"0"', '" "' }

return function(roll, count)
	local vars, lines, depth, names, loops, written

	local function pick(...)
		return (select(roll(select("#", ...)), ...))
	end
	local function of(kind)
		local list = {}
		for _, one in ipairs(vars) do
			list[#list + 1] = one.kind == kind and one.name or nil
		end
		return #list > 0 and list[roll(#list)] or nil
	end
	local num, text, truth, maybe_num, maybe_text

	function num(d)
		if d <= 0 then
			return roll(3) > 1 and of("n") or pick("0", "1", "2", "-1", "7", "3")
		end
		return ({
			function() return "(" .. num(d - 1) .. " + " .. num(d - 1) .. ")" end,
			function() return "(" .. num(d - 1) .. " - " .. num(d - 1) .. ")" end,
			function() return num(0) .. " * " .. pick("2", "3", "-1") end,
			function() return num(d - 1) .. " % " .. pick("3", "-3", "7") end,
			function() return "(" .. maybe_num(d - 1) .. " or " .. num(d - 1) .. ")" end,
			function() return "(" .. truth(d - 1) .. " and " .. num(d - 1) .. " or " .. num(d - 1) .. ")" end,
			function() return "(" .. truth(0) .. " and " .. num(0) .. " or " .. truth(0) .. " and " .. num(0) .. " or " .. num(0) .. ")" end,
			function() return "#" .. pick(of("l"), of("w")) end,
			function() return pick("math.max", "math.min") .. "(" .. num(d - 1) .. ", " .. num(d - 1) .. ")" end,
			function() return "math.floor(" .. num(d - 1) .. " / " .. pick("2", "3", "-2") .. ")" end,
			function() return "math.abs(" .. num(d - 1) .. ")" end,
			function() return of("c") .. ":add(" .. num(d - 1) .. ")" end,
			function() return "down(" .. num(0) .. " % 9, " .. num(d - 1) .. ", " .. of("l") .. ")" end,
			function() return "select_one(" .. num(0) .. ", " .. num(d - 1) .. ")" end,
			function() return #written > 0 and written[roll(#written)] .. "(line, " .. num(0) .. ", " .. num(0) .. ")" or num(0) end,
		})[roll(15)]()
	end
	function maybe_num(d)
		return ({
			function() return of("l") .. "[" .. num(d) .. "]" end,
			function() return of("m") .. "[" .. text(0) .. "]" end,
			function() return of("r") .. ".n" end,
			function() return of("r") .. ".next and " .. of("r") .. ".next.n" end,
			function() return of("mn") or of("l") .. "[1]" end,
			function() return of("c") .. ".last" end,
		})[roll(6)]()
	end
	function text(d)
		if d <= 0 then
			return roll(3) > 1 and of("s") or WORDS[roll(#WORDS)]
		end
		return ({
			function() return text(d - 1) .. " .. " .. text(d - 1) end,
			function() return "(" .. maybe_text(d - 1) .. " or " .. text(d - 1) .. ")" end,
			function() return "(" .. truth(d - 1) .. " and " .. text(d - 1) .. " or " .. text(d - 1) .. ")" end,
			function() return '("%d"):format(' .. num(d - 1) .. ")" end,
			-- As -0 + 0 is 0. Which of 0 and -0 math.max gives isn't the same.
			function() return "((" .. num(d - 1) .. ") / " .. pick("1", "3", "8", "1e9", "1e-9") .. ' + 0 .. "")' end,
			function() return "tostring(" .. num(d - 1) .. " + 0)" end,
			function() return "tostring(" .. pick(maybe_text(d - 1), truth(d - 1)) .. ")" end,
			function() return '("%s-%02d"):format(' .. text(0) .. ", " .. num(0) .. " % 60)" end,
			function() return "texts.lowercase_ascii(" .. text(d - 1) .. ")" end,
			function() return "(" .. text(0) .. '):gsub("[ab]+", ' .. pick('"<%0>"', '"$"', '""') .. ")" end,
			function() return "table.concat(" .. of("w") .. ", " .. pick('""', '","') .. ")" end,
			function() return "shown(" .. pick('{ kind = "circle", r = ' .. num(0) .. " }", '{ kind = "text", s = ' .. text(0) .. " }", '{ kind = "nothing" }') .. ")" end,
		})[roll(12)]()
	end
	function maybe_text(d)
		return ({
			function() return of("r") .. ".s" end,
			function() return of("w") .. "[" .. num(d) .. "]" end,
			function() return of("ms") or of("r") .. ".s" end,
			function() return "(" .. text(0) .. '):match("' .. pick("^%a+", "%d+$", "^(%a)", "^a(.*)$", "[^%s]+") .. '")' end,
		})[roll(4)]()
	end
	function truth(d)
		if d <= 0 then
			return pick(num(0) .. " < " .. num(0), text(0) .. " == " .. text(0), of("r") .. ".b", of("b") or of("r") .. ".b",
				of("set") .. "[" .. text(0) .. "] == true")
		end
		return ({
			function() return "(" .. truth(d - 1) .. " and " .. truth(d - 1) .. ")" end,
			function() return "(" .. truth(d - 1) .. " or " .. truth(d - 1) .. ")" end,
			function() return "not (" .. maybe_num(d - 1) .. ")" end,
			function() return "not (" .. truth(d - 1) .. ")" end,
			function() return "(" .. maybe_num(d - 1) .. ") ~= nil" end,
			function() return "(" .. maybe_num(d - 1) .. ") == " .. num(d - 1) end,
			function() return "(" .. maybe_num(d - 1) .. " and " .. truth(d - 1) .. " or false)" end,
			function() return "not (" .. maybe_text(d - 1) .. ")" end,
			function() return text(d - 1) .. " " .. pick("<", "<=", ">", ">=") .. " " .. text(d - 1) end,
			function() return "(" .. maybe_text(d - 1) .. " and " .. maybe_text(d - 1) .. " and true or false)" end,
			function() return "(" .. truth(0) .. ") == (" .. truth(0) .. ")" end,
			function() return "texts.starts_with(" .. text(d - 1) .. ", " .. text(0) .. ")" end,
			function() return "next(" .. pick(of("m"), of("set")) .. ") == nil" end,
			function() return "(" .. text(0) .. '):find("' .. pick("%d", "^a", "b$", "[^%w]", ".") .. '") ~= nil' end,
		})[roll(14)]()
	end

	local function emit(line)
		lines[#lines + 1] = ("\t"):rep(depth) .. line
	end
	local function name()
		names = names + 1
		return "v" .. names
	end
	local function declare(kind)
		local one = name()
		vars[#vars + 1] = { kind = kind, name = one }
		return one
	end
	local statement
	-- some: what is known inside, { kind, name }[]
	local function block(count, some)
		local kept = vars
		vars = { unpack(vars) }
		for _, one in ipairs(some or {}) do
			vars[#vars + 1] = one
		end
		depth = depth + 1
		for _ = 1, count do
			statement()
		end
		depth = depth - 1
		vars = kept
	end
	local function loop(head, some, tail)
		if loops > 1 then
			return statement()
		end
		loops = loops + 1
		emit(head)
		block(roll(3), some)
		if roll(5) == 1 then
			emit("\tif " .. truth(0) .. " then break end")
		end
		emit(tail or "end")
		loops = loops - 1
	end
	local function plain(node)
		return node:find("^[%w_.]+$") ~= nil
	end

	local statements = {
		function()
			local value = num(2)
			emit("local " .. declare("n") .. " = " .. value)
		end,
		function()
			local value = text(2)
			emit("local " .. declare("s") .. " = " .. (value:find("gsub") and "(" .. value .. ")" or value))
		end,
		function()
			local value = maybe_num(1)
			emit("local " .. declare("mn") .. " = " .. value)
		end,
		function()
			local value = maybe_text(1)
			emit("local " .. declare("ms") .. " = " .. value)
		end,
		function()
			local value = truth(2)
			emit("local " .. declare("b") .. " = " .. value)
		end,
		function()
			local list = of("l")
			emit(list .. "[#" .. list .. " + 1] = " .. pick(num(2), maybe_num(1)))
		end,
		function() emit(of("m") .. "[" .. text(1) .. "] = " .. pick(num(1), num(1), "nil", maybe_num(1))) end,
		function() emit(of("set") .. "[" .. text(1) .. "] = " .. pick("true", "true", "nil", truth(1) .. " or nil")) end,
		function()
			emit("if " .. truth(2) .. " then")
			block(roll(2))
			for _ = 1, roll(3) - 1 do
				emit("elseif " .. pick(truth(1), maybe_num(1)) .. " then")
				block(roll(2))
			end
			if roll(2) == 1 then
				emit("else")
				block(roll(2))
			end
			emit("end")
		end,
		-- What is tested is there afterwards.
		function()
			local item = pick(of("r") .. ".n", of("l") .. "[" .. pick("1", "2") .. "]", of("m") .. '["a"]', of("r") .. ".next")
			if item:find('"a"', 1, true) then
				local one = name()
				emit("local " .. one .. " = " .. item)
				item = one
			end
			emit("if " .. item .. pick("", " ~= nil", " and " .. truth(0)) .. " then")
			depth = depth + 1
			if item:find("next$") then
				emit("line(" .. item .. ".s or " .. text(0) .. ")")
			else
				emit('line(("%d"):format(' .. item .. " + " .. num(0) .. "))")
			end
			depth = depth - 1
			emit("end")
		end,
		-- What is set is there afterwards, and may be set again in a branch or in the next round.
		function()
			local map = of("m")
			local item, other = map .. pick('["a"]', '["b"]'), map .. '["c"]'
			-- Most ways to read it are allowed, and one is refused after a test or an assignment. Then the function is left out.
			local function use()
				local one = name()
				emit(pick("x = " .. item .. " == nil and x + 1 or x", "if not " .. item .. " then x = x + 1 end", "if " .. item .. " == 5 then x = x + 2 end",
					"local " .. one .. " = " .. item .. " if " .. one .. " == nil then x = x + 3 end",
					"local " .. one .. " = " .. item .. " if " .. one .. " then x = (x + " .. one .. ") % 1009 end",
					roll(6) == 1 and "x = (x + " .. item .. ") % 1009" or "x = x + 1"))
			end
			local function set() emit(item .. " = " .. pick(num(1), "x + 1", "nil", item .. " and x or 3")) end
			local function change() emit("do local old = " .. item .. " or 1 " .. item .. " = old " .. pick("+ 1", "* 2 % 7") .. " end") end
			;({
				function() set() use() end,
				function() set() emit(other .. " = " .. num(0)) use() change() use() end,
				function()
					emit("if " .. item .. " then")
					emit("if " .. truth(0) .. " then") set() use() emit("else") use() change() emit("end")
					emit("end")
				end,
				function()
					emit("if " .. item .. " then")
					emit("for " .. name() .. " = 1, 3 do") pick(set, function() emit(item .. " = 5") end)() use() change() emit("end")
					emit("end")
				end,
				function()
					emit("for " .. name() .. " = 1, 3 do")
					emit("if (" .. item .. " or 0) > 2 then") change() emit("elseif " .. item .. " then") use() emit("else") set() emit("end")
					emit("end")
				end,
				function() emit("while (" .. item .. " or 0) > 1 do") emit(item .. " = (" .. item .. " or 0) - 7") emit("end") end,
			})[roll(6)]()
		end,
		function()
			local limit = pick("3", "4", "#" .. of("l"), num(0) .. " % 5")
			local start = pick("1", "0", "2")
			local one = name()
			loop("for " .. one .. " = " .. start .. ", " .. limit .. " do", { { kind = "n", name = one } })
		end,
		function()
			local one, list = name(), of("l")
			loop("for " .. one .. " = #" .. list .. ", 1, " .. pick("-1", "-2") .. " do", { { kind = "n", name = one }, { kind = "mn", name = list .. "[" .. one .. "]" } })
		end,
		function()
			local at, one = name(), name()
			loop("for " .. pick(at, "_") .. ", " .. one .. " in ipairs(copy(" .. of("l") .. ")) do", { { kind = "n", name = one } })
		end,
		function()
			local at, one, list = name(), name(), of("w")
			loop("for " .. at .. ", " .. one .. " in ipairs({ unpack(" .. list .. ") }) do", { { kind = "n", name = at }, { kind = "s", name = one } })
		end,
		function()
			local one = name()
			emit("local " .. one .. " = " .. num(0) .. " % 6")
			loop("while " .. one .. " > 0" .. pick("", " and " .. truth(1)) .. " do", { { kind = "n", name = one } }, "\t" .. one .. " = " .. one .. " - 1\n" .. ("\t"):rep(depth) .. "end")
		end,
		function()
			local one, inner = name(), name()
			emit("local " .. one .. " = 0")
			loop("repeat", { { kind = "n", name = one } }, "\tlocal " .. inner .. " = " .. num(0) .. "\n" .. ("\t"):rep(depth) .. "\t" .. one .. " = " .. one .. " + 1\n"
				.. ("\t"):rep(depth) .. "until " .. one .. " > 3 or " .. pick(inner, "x") .. " > 5")
		end,
		function()
			emit(of("r") .. ".n, " .. of("r") .. ".s = " .. pick(num(1), maybe_num(1), "nil") .. ", " .. pick(WORDS[roll(#WORDS)], "(" .. text(0) .. '):match("^%a+")', "nil"))
		end,
		-- In what order values are found and put in place.
		function()
			local c, r, w = of("c"), of("r"), of("w")
			local bump = name()
			emit("local function " .. bump .. "(n)")
			emit("\t--: is(n, Number)")
			emit("\tx = (x + n) % 1009")
			emit("\treturn x")
			emit("end")
			local values = { bump .. "(" .. num(0) .. ")", "x", c .. ":add(1)", c .. ".last or 0", r .. ".n or 1", "y", "#" .. w, "4", num(1) }
			local targets = { "x", "y", r .. ".n" }
			local some, all = {}, {}
			for index = 1, roll(2) + 1 do
				some[index], all[index] = table.remove(targets, roll(#targets)), values[roll(#values)]
			end
			if roll(3) == 1 then
				for index in ipairs(some) do some[index] = declare("n") end
				emit("local " .. table.concat(some, ", ") .. " = " .. table.concat(all, ", "))
			else
				emit(table.concat(some, ", ") .. " = " .. table.concat(all, ", "))
			end
			emit("x, y = x % 1009, y % 1009")
		end,
		function() emit("w[1], w[2] = w[2] or " .. text(0) .. ", " .. pick("w[1] or " .. text(0), text(0))) end,
		-- An end that changes on the way.
		function()
			local one, list = name(), of("w")
			loop("for " .. one .. " = 1, " .. pick("#" .. list, "x % 4", "#" .. list .. " + 1") .. " do", { { kind = "n", name = one }, { kind = "ms", name = list .. "[" .. one .. "]" } },
				"\t" .. pick("x = x + 1", list .. "[#" .. list .. " + 1] = \"\"", "table.remove(" .. list .. ")") .. "\n" .. ("\t"):rep(depth) .. "end")
		end,
		function() emit("x, y = " .. pick("y, x", "y, " .. num(1) .. " % 1009", num(1) .. " % 1009, x")) end,
		function() emit("x = (" .. num(2) .. ") % 1009") end,
		function() emit('line(("%d"):format(' .. num(2) .. "))") end,
		function() emit("line((" .. text(2) .. "))") end,
		function()
			local list = of("l")
			emit("if #" .. list .. " > 0 then table.remove(" .. list .. pick("", ", 1", ", #" .. list) .. ") end")
		end,
		function()
			local list = of("l")
			emit("if #" .. list .. " < 30 then table.insert(" .. list .. ", 1, " .. num(1) .. ") end")
		end,
		function() emit(of("r") .. ".b = " .. truth(2)) end,
		function() emit(of("r") .. ".next = " .. pick("{ n = " .. num(0) .. ", s = " .. pick("nil", WORDS[roll(#WORDS)]) .. ", b = false, next = nil }", "nil", of("r"))) end,
		function() emit("table.sort(" .. of("l") .. pick("", ", function(a, b) return a > b end", ", function(a, b) return a % 7 * 5000 + a < b % 7 * 5000 + b end") .. ")") end,
		function()
			local list = of("w")
			emit("if #" .. list .. " < 30 then " .. list .. "[#" .. list .. " + 1] = " .. WORDS[roll(#WORDS)] .. " end")
			emit("table.sort(" .. list .. ")")
		end,
		function()
			local f = name()
			emit("local function " .. f .. "(n)")
			emit("\t--: is(n, Number)")
			block(1, { { kind = "n", name = "n" } })
			emit("\tx = (x + n) % 1009")
			emit("\treturn x")
			emit("end")
			emit("line((\"%d\"):format(" .. f .. "(" .. num(0) .. ") + " .. f .. "(1)))")
		end,
		-- Functions that say nothing of what they take, so that only their callers know whether it can be nil.
		function()
			local f, v, l, r = name(), name(), of("l"), of("r")
			emit("local function " .. f .. "(" .. v .. ")")
			if roll(4) == 1 then emit("\tif " .. truth(0) .. " then " .. v .. " = " .. pick("nil", "4") .. " end") end
			if roll(4) == 1 then emit("\tlocal function set() " .. v .. " = " .. pick("nil", "4", maybe_num(0)) .. " end if " .. truth(0) .. " then set() end") end
			for _ = 1, roll(2) do
				emit("\t" .. pick(l .. "[#" .. l .. " + 1] = " .. v, of("m") .. "[" .. text(0) .. "] = " .. v, r .. ".n = " .. v,
					"if " .. v .. " then x = x + 1 end", "if " .. v .. " == nil then x = x + 2 end", "if not " .. v .. " then x = x + 3 end",
					"x = (" .. v .. " or 5) % 1009", r .. ".next = { n = " .. v .. ", s = nil, b = false, next = nil }"))
			end
			emit("\treturn " .. v)
			emit("end")
			for _ = 1, roll(3) do
				local given = f .. "(" .. pick(num(1), maybe_num(1), maybe_num(1), "nil") .. ")"
				if roll(3) == 1 then
					emit("local " .. declare("mn") .. " = " .. given)
				else
					local item = name()
					emit("local " .. item .. " = " .. given)
					emit(pick(l .. "[#" .. l .. " + 1] = ", l .. "[#" .. l .. " + 1] = ", of("m") .. '["b"] = ') .. item)
					if roll(6) == 1 then emit(l .. "[#" .. l .. " + 1] = " .. given .. " or 1") end
				end
			end
		end,
		function()
			local f, map, key, value = name(), name(), name(), name()
			emit("local function " .. f .. "(" .. table.concat({ map, key, value }, ", ") .. ") " .. map .. "[" .. key .. "] = " .. value .. " end")
			for _ = 1, 2 do
				emit(f .. "(" .. of("m") .. ", " .. pick('"a"', text(0)) .. ", " .. pick(num(1), maybe_num(1), "nil") .. ")")
			end
		end,
		-- Values that a call on their right changes, and lists that a call makes longer.
		function()
			local f, l, w = name(), of("l"), of("w")
			emit("local function " .. f .. "(n)")
			emit("\t--: is(n, Number)")
			emit("\t" .. pick("x = (x + n) % 1009", l .. "[#" .. l .. " + 1] = n", "y = (y + n) % 1009 " .. l .. "[#" .. l .. " + 1] = y"))
			emit("\treturn " .. pick("n", "x", "#" .. l))
			emit("end")
			local call = f .. "(" .. num(0) .. ")"
			emit(pick(l .. "[#" .. l .. " + 1] = " .. call, l .. "[#" .. l .. " + 1] = " .. call .. " + #" .. l, "x = (" .. call .. " + x) % 1009",
				"line((\"%d %d\"):format(x, " .. call .. "))", "x = (select_one(x, " .. call .. ") + y) % 1009", "line(x % 7 .. \" \" .. " .. call .. ")",
				"local " .. name() .. " = { x, " .. call .. ", y } line((\"%d\"):format(#" .. l .. "))", "table.insert(" .. l .. ", " .. call .. ")",
				"y, x = x, " .. call .. " % 1009", "x = (#" .. l .. " + " .. call .. ") % 1009", "x = ((x + 0) * 2 + " .. call .. ") % 1009",
				roll(8) == 1 and "x = (x + " .. call .. ") % 1009" or "y = (" .. call .. " - " .. call .. " * 2) % 1009",
				"if (" .. l .. "[1] or 0) < " .. call .. " then x = 1 end", w .. "[1] = (\"%d\"):format(" .. call .. ")", of("m") .. "[(\"%d\"):format(#" .. l .. ")] = " .. call))
		end,
		-- What another function changes, and may have made nil.
		function()
			local one, f = name(), name()
			emit("local " .. one .. " = " .. pick(num(1), maybe_num(1), "x"))
			emit("local function " .. f .. "() " .. one .. " = " .. pick("nil", maybe_num(0), num(1)) .. " end")
			emit("if " .. truth(1) .. " then " .. f .. "() end")
			vars[#vars + 1] = { kind = "mn", name = one }
			local l, m = of("l"), of("m")
			emit(pick(l .. "[#" .. l .. " + 1] = " .. one, m .. '["a"] = ' .. one, of("r") .. ".n = " .. one, "if " .. one .. " == nil then x = x + 1 end"))
		end,
		-- A field that is there before a loop and not always after it.
		function()
			local r, l, m = of("r"), of("l"), of("m")
			emit(r .. ".n = " .. pick("x", num(1)))
			local head = pick("for _ in ipairs(copy(" .. l .. ")) do", "for " .. name() .. " = 1, " .. num(0) .. " do", "for _ in ipairs({ unpack(w) }) do")
			loop(head, {}, "\t" .. pick("if " .. truth(0) .. " then " .. r .. ".n = nil end", r .. ".n = nil", r .. ".n = " .. maybe_num(0)) .. "\n" .. ("\t"):rep(depth) .. "end")
			emit(pick(l .. "[#" .. l .. " + 1] = " .. r .. ".n", m .. '["a"] = ' .. r .. ".n", "x = (" .. r .. ".n or x) % 1009"))
		end,
		function()
			local result, worked = name(), name()
			emit("local " .. worked .. ", " .. result .. " = pcall(function()")
			block(1)
			emit("\tif " .. truth(1) .. " then error(" .. text(1) .. ", 0) end")
			emit("\treturn " .. num(0))
			emit("end)")
			emit("if not " .. worked .. " then line(" .. result .. ") else line(\"good\" .. " .. result .. ") end")
		end,
		function()
			local word = name()
			loop("for " .. word .. " in (" .. text(1) .. '):gmatch("' .. pick("%a+", "%w", "[^,]+", "(%a)(%w*)") .. '") do', { { kind = "s", name = word } })
		end,
		function()
			local one, two = name(), name()
			emit("local " .. one .. ", " .. two .. " = both(" .. num(1) .. ", " .. text(1) .. ")")
			vars[#vars + 1], vars[#vars + 2] = { kind = "n", name = one }, { kind = "s", name = two }
		end,
	}
	function statement()
		statements[roll(#statements)]()
	end

	local functions = {}
	written = {}
	for index = 1, count do
		vars = { { kind = "n", name = "x" }, { kind = "n", name = "y" }, { kind = "l", name = "l" }, { kind = "w", name = "w" }, { kind = "m", name = "m" },
			{ kind = "set", name = "set" }, { kind = "r", name = "r" }, { kind = "c", name = "c" } }
		lines, depth, names, loops = {}, 1, 0, 0
		for _ = 1, 9 do
			statement()
		end
		local result = roll(2) == 1 and num(1) or "x + y"
		functions[index] = "function M.f" .. index .. [==[(line, x, y)
	--: is(line, Function({ String }, {}))
	--: is(x, Number)
	--: is(y, Number)
	local l, w, m, set = { 0, 3, x }, { "b", "" }, {}, {}
	--: is(l, List(Number))
	--: is(w, List(String))
	--: is(m, Map(String, Number))
	--: is(set, Set(String))
	local r = { n = nil, s = "", b = false, next = nil }
	--: is(r, Rec)
	local c = counter(]==] .. pick("nil", "x", "0") .. ', "c")\n' .. table.concat(lines, "\n") .. "\n\tshow(line, l, w, m, set, r, c)\n\treturn (" .. result
			.. ") % 1009\nend\n"
		-- Not each may call each, or a program would never end.
		if index <= 3 then
			written[#written + 1] = "M.f" .. index
		elseif index == 4 then
			written = {}
		end
	end
	return { head = HEAD .. [==[

local function select_one(which, other)
	--: is(which, Number)
	--: is(other, Number)
	if which == 1 then return other elseif which == 2 then return -other end
	return 0
end

local function both(n, s)
	--: is(n, Number)
	--: is(s, String)
	return n + 1, s .. "."
end

]==], functions = functions, tail = function(is_left_out)
			local calls = {}
			for index = 1, count do
				if not is_left_out[index] then
					calls[#calls + 1] = "\t\t\tline((\"" .. index .. ": %d\"):format(M.f" .. index .. "(line, x, y)))"
				end
			end
			return "function M.run(line)\n\t--: is(line, Function({ String }, {}))\n\tfor x = -1, 1 do\n\t\tfor y = 0, 2 do\n" .. table.concat(calls, "\n")
				.. "\n\t\tend\n\tend\nend\n\nreturn M\n"
		end }
end
