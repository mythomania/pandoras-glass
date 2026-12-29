-- Random programs in which one value takes a long way from where it is made to where it is used, and nothing on the way
-- says what it is: so a type that gets lost anywhere shows. Between the steps stand things that have nothing to do with it.
--
-- routes(random) -> right, wrong, steps. The same program twice, as sources by name: at the end, `right` uses the value as
-- what it is, and has to pass; `wrong` uses it as something else, and has to be refused. steps: the names of the steps
local KINDS = {
	{ make = "1", right = "%s + 1", wrong = "%s:upper()" },
	{ make = "'a'", right = "%s:upper()", wrong = "%s + 1" },
	{ make = "{ x = 1 }", right = "%s.x + 1", wrong = "%s.x:upper()" },
	{ make = "function() return 1 end", right = "%s() + 1", wrong = "%s():upper()" },
	{ make = "{ 1, 2 }", right = "#%s + 1", wrong = "%s:upper()" },
	-- May be nil, so `right` tests it.
	{ make = "maybe(1)", right = "(%s or 0) + 1", wrong = "%s + 1" },
}

local circles = require("annotated_lua.tests.circles")

return function(random)
	local kind = KINDS[random(#KINDS)]
	local files, lines, count, steps = {}, {}, 0, {}
	local closing = {}
	-- The tables of functions here: `local M = {}`.
	local tables = {}

	local function name(prefix)
		count = count + 1
		return prefix .. count
	end
	local function add(...)
		lines[#lines + 1] = string.format(...)
	end
	-- A table that nothing has used yet, as all its functions have to be there by then.
	local function table_here()
		if #tables == 0 or random(3) == 1 then
			tables[#tables + 1] = name("M")
			add("local %s = {}", tables[#tables])
		end
		return tables[#tables]
	end
	local function table_there()
		local M = name("M")
		add("local %s = {}", M)
		return M
	end
	local function start_file()
		lines, closing, tables = {}, {}, {}
		add("local function id(x) return x end")
		add("local function longer(x) local y = id(x) return y end")
		add("local function maybe(x) if #'a' == 1 then return x end return nil end")
	end

	local noise = {
		function() add("function %s:%s() return self end", table_here(), name("m")) end,
		function() add("function %s:%s() end", table_here(), name("m")) end,
		function() add("do\n%s\nend", (circles(random, name, true))) end,
		function() add("function %s.%s(x) local y = x return y end", table_here(), name("f")) end,
		function() local M, m = table_there(), name("m") add("function %s:%s(x) return x end\n%s:%s(1)", M, m, M, m) end,
		function() add("id('b') longer(true) id(%s)", table_there()) end,
		function() add("for _, other in pairs(%s) do id(other) end", table_there()) end,
		function() add("local %s = %s", name("u"), table_there()) end,
		function() add("local %s = maybe('b')", name("u")) end,
		function()
			local C = name("C")
			add("local %s = {}\n%s.__index = %s\nfunction %s:me() return self end\nid(setmetatable({}, %s):me())", C, C, C, C, C)
		end,
	}

	-- Each gets the expression that has the value now, and returns the next one.
	local ways = {
		["a local"] = function(e) local v = name("v") add("local %s = %s", v, e) return v end,
		["a function"] = function(e) local f = name("f") add("local function %s() return %s end", f, e) return f .. "()" end,
		["a function with a local"] = function(e)
			local f = name("f")
			add("local function %s() local x = longer(%s) return x end", f, e)
			return f .. "()"
		end,
		["a definition"] = function(e)
			local M, f = table_here(), name("f")
			add("function %s.%s() local x = id(%s) return x end", M, f, e)
			return M .. "." .. f .. "()"
		end,
		["a definition by assignment"] = function(e)
			local M, f = table_here(), name("f")
			add("%s.%s = function() return %s end", M, f, e)
			return M .. "." .. f .. "()"
		end,
		["a method"] = function(e)
			local M, m = table_here(), name("m")
			add("function %s:%s() return longer(%s) end", M, m, e)
			return M .. ":" .. m .. "()"
		end,
		["a definition that hands it on"] = function(e)
			local M, f = table_here(), name("f")
			add("function %s.%s(x) local y = x return y end", M, f)
			return M .. "." .. f .. "(" .. e .. ")"
		end,
		["functions that use each other"] = function(e)
			local source, calls = circles(random, name)
			add("%s", source)
			return calls[random(#calls)]:format(e)
		end,
		["a generic function"] = function(e) return (random(2) == 1 and "id(" or "longer(") .. e .. ")" end,
		["a field in a literal"] = function(e) local t = name("t") add("local %s = { k = %s, other = 'b' }", t, e) return t .. ".k" end,
		["a field set later"] = function(e) local t = name("t") add("local %s = {}\n%s.k = %s", t, t, e) return t .. ".k" end,
		["a field set in both branches"] = function(e)
			local t = name("t")
			add("local %s = {}\nif #'a' == 1 then %s.k = %s else %s.k = %s end", t, t, e, t, e)
			return t .. ".k"
		end,
		["a field of a table that a function makes"] = function(e)
			local f = name("f")
			add("local function %s() local t = {} t.k = %s return t end", f, e)
			return f .. "().k"
		end,
		["a field of an instance"] = function(e)
			local C = name("C")
			-- What is kept in it has to be stated, if it has fields.
			local stated = kind.make == "{ x = 1 }" and "--: T" .. C .. " = { x = Number }\nlocal kept" .. C .. " = { x = 1 } --: is(kept" .. C
				.. ", T" .. C .. ")\n" or ""
			e = stated ~= "" and "kept" .. C or e
			add("%s", stated)
			add("local %s = {}\n%s.__index = %s\nlocal function new%s(x)%s\nreturn setmetatable({ k = x }, %s) end", C, C, C, C,
				stated ~= "" and " --: is(x, T" .. C .. ")" or kind.make == "'a'" and " --: is(x, String)" or "", C)
			add("function %s:get() return self.k end", C)
			return "new" .. C .. "(" .. e .. ")" .. (random(2) == 1 and ".k" or ":get()")
		end,
		["an element"] = function(e)
			local v = name("v")
			add("local i%s, l%s = 1, { %s }\nlocal %s = l%s[i%s]", v, v, e, v, v, v)
			if kind.make == "maybe(1)" then
				return v
			end
			add("if %s == nil then error('none') end", v)
			return v
		end,
		["a loop"] = function(e)
			local v, l = name("v"), name("l")
			add("local %s = {}\n%s[1] = %s", l, l, e)
			add("for _, %s in ipairs(%s) do", v, l)
			closing[#closing + 1] = "end"
			-- No element is nil.
			kind = kind.make == "maybe(1)" and KINDS[1] or kind
			return v
		end,
		["a closure"] = function(e)
			local f = name("f")
			add("local function %s(x) return function() return x end end", f)
			return f .. "(" .. e .. ")()"
		end,
		["a callback"] = function(e)
			local f = name("f")
			add("local function %s(x, use) return use(x) end", f)
			return f .. "(" .. e .. ", function(y) return y end)"
		end,
		["a second result"] = function(e)
			local f, v = name("f"), name("v")
			add("local function %s() return 'b', %s end\nlocal _, %s = %s()", f, e, v, f)
			return v
		end,
		["a branch"] = function(e)
			local v = name("v")
			add("local %s = %s\nif #'a' == 1 then %s = %s end", v, e, v, e)
			return v
		end,
		["a captured local"] = function(e)
			local v = name("v")
			add("local %s = %s\nlocal function set%s() %s = %s end\nset%s()", v, e, v, v, e, v)
			return v
		end,
		["and, or"] = function(e) local v = name("v") add("local %s = %s", v, e) return "(#'a' == 1 and " .. v .. " or " .. v .. ")" end,
		["another file"] = function(e)
			local M, f, file = table_here(), name("f"), name("file")
			add("function %s.%s() return %s end", M, f, e)
			if #closing > 0 then
				return M .. "." .. f .. "()"
			end
			if random(2) == 1 then
				noise[1]()
			end
			add("return %s", M)
			files[file] = table.concat(lines, "\n")
			start_file()
			add("local %s = require('%s')", M, file)
			return M .. "." .. f .. "()"
		end,
	}
	local names = {}
	for way in pairs(ways) do
		names[#names + 1] = way
	end
	table.sort(names)

	start_file()
	local e = kind.make
	-- Each use of a literal would make a new value.
	e = ways["a local"](e)
	for _ = 1, 1 + random(6) do
		local way = names[random(#names)]
		steps[#steps + 1] = way
		tables = {}
		e = ways[way](e)
		for _ = 1, random(4) - 1 do
			noise[random(#noise)]()
		end
	end
	local function finish(use)
		local sources = {}
		for file, source in pairs(files) do
			sources[file] = source
		end
		sources.main = table.concat(lines, "\n") .. "\nlocal used = " .. use:format(e) .. "\n" .. table.concat(closing, "\n")
		return sources
	end
	return finish(kind.right), finish(kind.wrong), steps
end
