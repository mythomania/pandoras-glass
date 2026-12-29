-- moments_test.lua <part> <parts> [show]: ways to test a place and use it afterwards, when code that runs in between
-- sets it to nil, for each kind of place and each way to run that code; every so many of them. LuaJIT decides which go
-- wrong: it copies some operands before that code runs and reads others again. What crashes has to be refused. show:
-- prints what is refused although it runs, as some of it can't be told apart from what crashes
local outside = ...
local run = require("annotated_lua.tests.runner")(outside)

local HEAD = [[
--: Box = { n = Number, f = Function({ Optional(Number) }, { Number }), t = Map(Number, Number), next = Optional(Box), v = Optional(Number), g = Optional(Function({ Number }, { Number })) }
--: Holder = { x = Optional(Box), y = Optional(Number), h = Optional(Function({ Number }, { Number })) }
local function id(n) return n end
local function box(next) --: is(next, Optional(Box))
	local made = { n = 1, f = function(n) return n or 1 end, t = { 1, 2 }, next = next, v = 1, g = function(n) return n end } --: is(made, Box)
	return made
end
local Class = {}
Class.__index = Class
function Class.new(n) --: is(n, Number)
	return setmetatable({ n = n }, Class)
end
function Class:m(n) --: is(n, Number)
	return self.n + n
end
local other, number, sum = box(nil), 3, 0
]]

-- X: a Box or nil, Y: a Number or nil, H: a function or nil. E: runs the code in between and gives a number
local FORMS = {
	-- After `?.`
	"X?.n = E", "X?.[E]= 1", "X?.t = { E }", "X?.t[E] = 1", "X?.t[1] = E", "X?.next?.n = E", "X?.next.n = E", "X?.n += E", "X?.t[E] += 1",
	"X?.n = 1 + E", "X?.n = (E)", "X?.n = id(E)", "X?.n = E > 1 and 1 or 2", "X?.n = number > 1 ? E : 2", "X?.n = number ?? E",
	"X?.n = (function() return E end)()", "X?.f(E)", "X?.f?.(E)", "X?.g?.(E)", "H?.(E)", "X?.next?.f(E)", "X?.next = box(X)", "sum = X?.t[E] ?? 1",
	"sum = X?.t?.[E] ?? 1", "sum = (X?.n ?? 1) + E", "sum = E + (X?.n ?? 1)", "sum = X?.f(E) ?? 1", "sum = (X?.next?.t[E]) ?? 1", "if X?.n == E then sum = X.n end",
	"X?.n = X?.f(E) ?? 1", "X?.n = X?.t[E] ?? 1", "X?.f(X?.f(E) ?? 1)", "(X)?.n = E", "X?.n = E sum = X?.n ?? 0",
	"M?.t[E] = 1", "T?.[E] = 1", "T?.[1] = E", "sum = T?.[E] ?? 1", "T?.[E] += 1", "sum = T?.[1] ?? E", "T?.[T?.[E] ?? 1] = 1",
	"I?.n = E", "I?.:m(E)", "sum = I?.:m(E) ?? 1", "if I then I:m(E) end", "if I then sum = I:m(E) + I:m(1) end",
	-- After a test
	"if X then X.n = E end", "if X then X.t[E] = 1 end", "if T then T[E] = 1 end", "if T then T[1] = E end", "if T then sum = T[E] ?? 1 end", "if T then sum = T[1] ?? E end",
	"if X then X.f(E) end", "if X then X.n += E end", "if T then T[E] += 1 end", "if X then sum = X.n + E end", "if X then sum = E + X.n end",
	"if X then X.next = box(nil) sum = E end", "if X then (X).n = E end", "if X then other = { n = X.n, f = X.f, t = { X.n, E, X.n } } end",
	"if X then X.n, sum = E, 1 end", "if X then sum, X.n = E, 1 end", "if X then sum, X.n = 1, E end", "if X then X.n, X.t[E] = 1, 1 end", "if X then X.t[E], X.n = 1, 1 end",
	"if X then X.n, X = E, X end", "if X then X, X.n = X, E end", "if X then X.n, X = E, nil end", "if X then X.n, X = 1, nil end", "if X then X.n, other.t[E], X = 1, 1, other end", "if X then X.n, X, other.t[E] = 1, other, 1 end",
	"if X then X, X.n, X = other, E, other end", "if X then X.n, X, other.t[E], X = 1, other, 1, other end", "if Y then other.t[Y], Y = E, 1 end", "if Y then other.t[Y], other.t[E], Y = 1, 1, 1 end",
	"if X then X.t[E], X = 1, other end", "if X then X.n, other.n, X = 1, E, other end", "if T then T[1], T[E], T = 1, 1, { 1 } end", "if X then X, X.n = nil, 1 end", "if T then T[1], T = E, nil end",
	"if Y then sum = Y + E end", "if Y then sum = E + Y end", "if Y then sum = Y - 1 + E end", "if Y then sum = 1 - Y + E end", "if Y then sum = (Y) * E end", "if Y then sum = -Y + E end",
	"if Y then sum = 2 ^ Y ^ E end", "if Y then sum = Y & E end", "if Y then sum = Y % E end", "if Y then sum = #(Y .. E) end", "if Y then sum = #(Y .. 'a' .. E) end", "if Y then sum = #('a' .. Y .. E) end",
	"if Y then if Y < E then sum = 1 end end", "if Y then if E < Y then sum = 1 end end", "if Y then if Y >= E then sum = 1 end end", "if Y then sum = Y < E and Y or 1 end",
	"if Y then Y += E end", "if Y then sum += Y + E end", "if Y then id(Y, E) end", "if Y then other.f(Y + E) end", "if Y then sum = ('%d %d'):format(Y, E):len() end",
	"if Y then other.t[Y] = E end", "if Y then other.t[Y + E] = 1 end", "if Y then other.t[Y] += E end", "if Y then local t = { [Y] = E } sum = #t end", "if Y then local t = { Y, E } sum = #t + (t[1] ?? 0) end",
	"if Y then for i = Y, E do sum = i end end", "if Y then for i = 1, Y, E do sum = i end end", "if Y then local a, b = Y, E sum = a + b end", "if Y then sum, number = Y, E end",
	"if H then sum = H(E) end", "if H then H(H(E)) end", "if H then sum = H(1) + E end",
	"sum = (Y ?? 1) + E", "sum = (Y or 1) + E", "sum = (Y and Y or 1) + E", "sum = (Y ? Y : 1) + E", "sum = (Y ?? 1) < E and 1 or 2", "sum = #((Y ?? 1) .. E)",
	"if not Y then Y = 1 end sum = Y + E", "Y = Y or 1 sum = Y + E", "if not X then X = other end X.n = E", "local a = X or other a.n = E", "(X or other).n = E", "(X ?? other).n = E",
	"if X and E > 0 then sum = X.n end", "if X and X.n < E then sum = X.n end", "if X and (E > 9 or X.n > 0) then sum = X.n end", "if not X or E > 9 or X.n > 9 then sum = 1 end",
	"if Y and Y < E and Y > 0 then sum = Y end", "sum = X and E + X.n or 1", "sum = X and X.n + E or 1", "sum = X ? E + X.n : 1", "sum = Y and Y + E or 1",
	"assert(X, E).n = 1", "assert(X).n = E", "assert(X, E) X.n = 1", "sum = assert(Y) + E", "sum = assert(Y, E) + 1", "sum = assert(Y, E) + Y",
	"while X do X.n = E break end", "while Y do sum = Y + E break end", "repeat if not X then break end X.n = E until X.n > 0", "for i = 1, 2 do if X then X.n = E end end",
	"if X == nil then return end X.n = E", "if type(Y) == 'number' then sum = Y + E end", "if X ~= nil then for i = 1, E do X.n = i end end", "if X then for _ = 1, E do end X.n = 1 end",
	"if X then local v = E X.n = v end", "if X then local k = X k.n = E end", "if X then X.next = X X.next.n = E end", "if X and X.v then X.v += E end", "if X and X.v then sum = X.v + E end",
	"if X and X.v then sum = E + X.v end", "if X and X.next then X.next.n = E end", "if X and X.next then X.next.t[E] = 1 end", "if X and X.g then X.g(E) end",
	-- Functions that are made in between, and run later or never
	"if X then X.f = function(n) return E end end", "X?.f = function(n) return E end", "if X then local later = function() X.n = 1 end sum = E later() end",
	"if X then local later = function() X?.n = E end later() end", "if Y then local later = function() sum = Y + 1 end later() end",
	-- With values that the library runs through
	"if T then for k in pairs(T) do T[k] = E end end", "if T then for i, v in ipairs(T) do sum = v + E break end end", "if T then table.insert(L, E) end",
	"if T then sum = #T + E end", "X?.n = tonumber('1') ?? 2", "if X then X.n = tonumber('1') ?? 2 end", "X?.n = math.floor(1.5)", "X?.n = #('a'):rep(3)", "if Y then sum = Y + math.floor(1.5) end",
}

-- How the places are declared. NAME = its values as { type, value }
local PLACES = {
	["a parameter"] = { "local function run(X, Y, H, T, I, M, L)\n--: is(X, Optional(Box)); is(Y, Optional(Number)); is(H, Optional(Function({ Number }, { Number }))); is(T, Optional(Map(Number, Number)))\n"
		.. "--: is(I, Optional(Class)); is(M, Optional(Box)); is(L, List(Number))\n", "end" },
	["a parameter, by is_function"] = { "local function run(X, Y, H, T, I, M, L)\n", "end\n--: is_function(run, { Optional(Box), Optional(Number), Optional(Function({ Number }, { Number })), "
		.. "Optional(Map(Number, Number)), Optional(Class), Optional(Box), List(Number) }, {})" },
	["a local"] = { "local function run()\nlocal X = box(box(nil)) --: is(X, Optional(Box))\nlocal Y = 2 --: is(Y, Optional(Number))\nlocal H = id --: is(H, Optional(Function({ Number }, { Number })))\n"
		.. "local T = { 1, 2 } --: is(T, Optional(Map(Number, Number)))\nlocal I = Class.new(1) --: is(I, Optional(Class))\nlocal M, L = X, { 1 } --: is(L, List(Number)); is(M, Optional(Box))\n", "end" },
	["a local without a type"] = { "local function run(...)\nlocal X, Y, H, T, I = box(box(nil)), 2, function(n) return n + 0 end, { 1, 2 }, Class.new(1)\nlocal M, L = X, { 1 }\n", "end" },
	["an upvalue"] = { "local X, Y, H, T, I = box(box(nil)), 2, id, { 1, 2 }, Class.new(1)\nlocal M, L = X, { 1 }\n--: is(X, Optional(Box)); is(Y, Optional(Number)); is(H, Optional(Function({ Number }, { Number })))\n"
		.. "--: is(T, Optional(Map(Number, Number))); is(I, Optional(Class)); is(M, Optional(Box)); is(L, List(Number))\nlocal function run()\n", "end" },
	["a loop variable"] = { "local function run(XS, YS, HS, TS, IS, M, L)\n--: is(XS, List(Box)); is(YS, List(Number)); is(HS, List(Function({ Number }, { Number }))); is(TS, List(Map(Number, Number)))\n"
		.. "--: is(IS, List(Class)); is(M, Optional(Box)); is(L, List(Number))\nfor _, X in ipairs(XS) do for _, Y in ipairs(YS) do for _, H in ipairs(HS) do for _, T in ipairs(TS) do for _, I in ipairs(IS) do\n",
		"end end end end end end" },
	["a field"] = { "local function run(o, H, T, I, M, L)\n--: is(o, Holder); is(H, Optional(Function({ Number }, { Number }))); is(T, Optional(Map(Number, Number)))\n"
		.. "--: is(I, Optional(Class)); is(M, Optional(Box)); is(L, List(Number))\n", "end", { X = "o.x", Y = "o.y" } },
}
local CALLS = { ["a parameter"] = "run(box(box(nil)), 2, id, { 1, 2 }, Class.new(1), box(nil), { 1 })", ["a parameter, by is_function"] = "run(box(box(nil)), 2, id, { 1, 2 }, Class.new(1), box(nil), { 1 })",
	["a local"] = "run()", ["a local without a type"] = "run()", ["an upvalue"] = "run()", ["a loop variable"] = "run({ box(box(nil)) }, { 2 }, { id }, { { 1, 2 } }, { Class.new(1) }, box(nil), { 1 })",
	["a field"] = "run({ x = box(box(nil)), y = 2, h = id }, id, { 1, 2 }, Class.new(1), box(nil), { 1 })" }

-- How the code in between gets to run: what is written before, and E.
local CHANGES = {
	["a function"] = { "local function drop() CLEAR return 2 end\n", "drop()" },
	["a function in a table"] = { "local t = { drop = function() CLEAR return 2 end }\n", "t.drop()" },
	["what the library calls"] = { "local function drop() CLEAR return 'b' end\n", "#('a'):gsub('a', drop)" },
	["attempt"] = { "local function drop() CLEAR return 2 end\n", "(attempt(drop) ?? 1)" },
	["pieces of another"] = { "local go = in_pieces(function(pause) pause() CLEAR end)\ngo()\n", "(go() and 1 or 2)" },
	["pause"] = { "local go = in_pieces(function(pause)\n", "(function() pause() return 2 end)()", "end)\nif not go() then CLEAR go() end" },
}

local function sorted(map)
	local keys = {}
	for key in pairs(map) do
		keys[#keys + 1] = key
	end
	table.sort(keys)
	return keys
end

local part, parts = tonumber(outside.arguments[1]), tonumber(outside.arguments[2])
local number, count, accepted, failures = 0, 0, 0, 0
for _, place in ipairs(sorted(PLACES)) do
	for _, change in ipairs(sorted(CHANGES)) do
		for _, form in ipairs(FORMS) do
			local before, close, names = unpack(PLACES[place], 1, 3)
			names = names or {}
			local start, e, finish = unpack(CHANGES[change], 1, 3)
			local used = {}
			for name in form:gmatch("%f[%w]([XYHTI])%f[%W]") do
				used[names[name] or name] = true
			end
			local clear = {}
			for _, name in ipairs(sorted(used)) do
				clear[#clear + 1] = name .. " = nil"
			end
			clear = table.concat(clear, " ")
			local function filled(text)
				return (text:gsub("%f[%w]([XY])%f[%W]", names))
			end
			local source = HEAD .. before .. start:gsub("CLEAR", clear) .. "do " .. filled(form):gsub("%f[%w]E%f[%W]", function() return e end) .. " end\n"
				.. (finish and finish:gsub("CLEAR", clear) .. "\n" or "") .. close .. "\n" .. CALLS[place] .. "\n"
			number = number + 1
			local outcome = number % parts == part and run({ main = source }) or { errors = { "left out" }, failed = true }
			count = count + (outcome.failed ~= true and 1 or 0)
			local is_accepted = not outcome.broken and #outcome.errors == 0
			accepted = accepted + (is_accepted and 1 or 0)
			if outcome.broken or is_accepted and outcome.crash then
				failures = failures + 1
				outside.print(("FAIL %s, %s: %s\n%s"):format(place, change, form, outcome.broken or outcome.crash))
			elseif outside.arguments[3] == "show" and not is_accepted and not outcome.failed then
				outside.print(("refused %s, %s: %s\n%s"):format(place, change, form, outcome.text))
			end
		end
	end
end
outside.print(("%d programs, %d accepted, %d failures"):format(count, accepted, failures))
return failures == 0
