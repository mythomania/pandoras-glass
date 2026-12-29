-- modules.lua: next_program(random) -> { m, a, b, c }: random files by name. a, b and c use m, whose types are partly left
-- open. For what files make of each other, as in closing.lua
local MODULE = {
	"M.v = nil\nfunction M.use() return M.v and M.v + 1 end", "M.v = nil\nfunction M.use() return M.v and M.v < 3 end", "M.v = nil\nfunction M.use() return M.v and M.v < \"c\" end",
	"M.v = nil\nM.w = nil\nM.u = nil\nfunction M.use() return M.v and M.w and M.u and M.w < M.u and M.v < M.w and M.u + 1 end", "M.v = nil\nM.w = nil\nfunction M.use() return M.v and M.w and M.v < M.w end",
	"local function either(x) --: is(x, OneOf(String, Number))\n\treturn x\nend\nM.v = nil\nfunction M.use() return M.v and either(M.v) end",
	"local function either(x) --: is(x, OneOf(String, Number))\n\treturn x\nend\nM.v = nil\nfunction M.use() local v = M.v return v and tostring(either(v)) .. (v + 1) end",
	"M.v = nil\nfunction M.use() local v = M.v if type(v) == \"number\" then return v + 1 elseif v then return #v:upper() end return 0 end", "M.v = nil\nfunction M.use() if type(M.v) == \"number\" then return M.v + 1 end return 0 end",
	"local function sum(l) --: is(l, List(Number))\n\treturn #l\nend\nM.v = nil\nfunction M.use() return M.v and sum(M.v) end", "local function has(l) --: is(l, Map(String, Number))\n\treturn l.a\nend\nM.v = nil\nfunction M.use() return M.v and has(M.v) end",
	"local function call(g) --: is(g, Function({ Number }, { Number }))\n\treturn g(1)\nend\nM.v = nil\nfunction M.use() return M.v and call(M.v) end", "M.v = nil\nfunction M.use() return M.v and M.v(1) end",
	"local function letter(s) --: is(s, OneOf(\"a\", \"b\"))\n\treturn s\nend\nM.v = nil\nfunction M.use() return M.v and letter(M.v) end", "local is = false\nM.v = is\nfunction M.use() return M.v and 1 end", "M.v = nil\nfunction M.use() return tostring(M.v) end",
	"M.v = false\nfunction M.use() if type(M.v) == \"boolean\" then return 1 end return 0 end", "local held = {} --: is(held, Map(Number, Boolean))\nM.v = nil\nfunction M.use() if M.v then held[M.v] = true end end",
	"--: Song = { name = String }\nlocal function named(s) --: is(s, Song)\n\treturn s.name\nend\nM.v = nil\nfunction M.use() return M.v and named(M.v) end\nfunction M.song() local s = { name = \"a\" } --: is(s, Song)\n\treturn s\nend",
	"--: Animal = { name = String }\n--: Dog = { name = String }\n--: extends(Dog, Animal)\nlocal function f(a) --: is(a, Animal)\n\treturn a.name\nend\nlocal function g(d) --: is(d, Dog)\n\treturn d.name\nend\nM.v = nil\nfunction M.use() local v = M.v return v and f(v) .. g(v) end\nfunction M.song() local a = { name = \"a\" } --: is(a, Animal)\n\treturn a\nend\nfunction M.dog() local d = { name = \"a\" } --: is(d, Dog)\n\treturn d\nend",
	"local E = {}\nE.__index = E\nfunction E:get() return self.n end\nfunction M.make(n) return setmetatable({ n = n }, E) end\nlocal function f(e) --: is(e, E)\n\treturn e:get()\nend\nM.v = nil\nfunction M.use() return M.v and f(M.v) end\nM.made = M.make(1)",
	"local a, b = nil, nil\nfunction M.first_of(x) a = x end\nfunction M.move() b = a end\nfunction M.second() return b end", "local a = nil\nfunction M.keep(x) a = x end\nfunction M.more() return a and a + 1 end", "local a = nil\nfunction M.keep(x) a = x end\nfunction M.kept() return { value = a, list = { a } } end",
	"M.deep = { inner = { v = nil, list = {} } }\nfunction M.dig() return M.deep.inner.v end\nfunction M.push(x) M.deep.inner.list[#M.deep.inner.list + 1] = x end", "local seen = {}\nfunction M.each_seen(f) for k, v in pairs(seen) do f(k, v) end end\nfunction M.see(k, v) seen[k] = v end",
	"local handlers = {}\nfunction M.on_event(f) handlers[#handlers + 1] = f end\nfunction M.fire(x) for _, f in ipairs(handlers) do f(x) end end", "local own = { name = nil }\nfunction M.table() return own end\nfunction M.name_of() return own.name end", "function M.maker() local v = nil return { set = function(x) v = x end, get = function() return v end } end\nM.one_made = M.maker()",
	"M.by_number = {}\nfunction M.store(i, x) M.by_number[i] = x end\nM.store(1, \"a\")", "M.by_name = {}\nfunction M.name_it(k, x) M.by_name[k] = x end\nM.name_it(\"a\", 1)", "local late = nil\nfunction M.run_late() if late then late(1) end end\nfunction M.set_late(f) late = f end",
	"local stack = {}\nfunction M.push_on(x) table.insert(stack, x) end\nfunction M.pop() return table.remove(stack) end\nfunction M.sorted() table.sort(stack) end", "M.compare = nil\nfunction M.sort(l) --: is(l, List(Number))\n\tif M.compare then table.sort(l, M.compare) end\nend",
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
	"local many = nil\nfunction M.set_many(f) many = f end\nfunction M.many() if many then return many() end return nil end\nlocal _, second = M.many()\nM.second_of = second",
	"M.reply = nil\nfunction M.ask(x) if M.reply then local _, b = M.reply(x) return b end return nil end\nfunction M.asked(x) if M.reply then return M.reply(x) end return nil end",
	"M.lib = string.upper\nfunction M.set_lib(f) M.lib = f end\nfunction M.get_lib() return M.lib end", "M.to_number = tonumber\nfunction M.set_to_number(f) M.to_number = f end", "local adds = nil\nadds = table.insert\nfunction M.set_adds(f) adds = f end\nfunction M.adds() return adds end",
	"--: Tree = OneOf(String, List(Tree))\nlocal function walk(t) --: is(t, Tree)\n\treturn #t\nend\nM.tree = nil\nfunction M.grow() return M.tree and walk(M.tree) end", "--: Id = OneOf(String, Number)\nlocal function id(x) --: is(x, Id)\n\treturn x\nend\nM.id = nil\nM.low = nil\nfunction M.under() local v, w = M.id, M.low return v and w and id(v) and v < w end",
	"M.rest = function(x, ...) local _, b = ... return b or x end\nM.all = function(...) return ... end",
}
local VALUES = { "1", "2", '"a"', "true", "false", "{}", "{ 1 }", "{ name = \"a\" }", "nil", "|x| -> x", "|x| -> 1", "function() end", "m", "tostring" }
local DO = {
	"m.v = %s", "m.v = %s m.use()", "m.w = %s", "m.u = %s", "m.v = m.song()", "m.v = m.dog()", "m.v = m.make(%s)", "m.first_of(%s)", "m.move()", "m.keep(%s)", "m.deep.inner.v = %s", "m.deep.inner = %s", "m.deep.inner.list[1] = %s", "m.push(%s)", "m.see(%s, %s)",
	"m.on_event(%s)", "m.fire(%s)", "m.table().name = %s", "m.table()[1] = %s", "m.maker().set(%s)", "m.one_made.set(%s)", "m.one_made.get = %s", "m.store(1, %s)", "m.store(%s, \"a\")", "m.name_it(\"a\", %s)", "m.by_number[2] = %s", "m.by_name.b = %s",
	"m.set_late(%s)", "m.push_on(%s)", "m.compare = %s", "m.kept().value = %s", "m.kept().list[2] = %s", "m.made.n = %s", "m.sort({ 1 })", "local n = m.by_number --: is(n, Map(Number, String))", "local n = m.by_number --: is(n, List(String))", "local n = m.by_name --: is(n, Map(String, Number))",
	"m.put(%s)", "m.count(%s)", "m.add(%s)", "m.set(%s)", "m.last = %s", "m.on = %s", "m.name = %s", "m.size = %s", "m.list[1] = %s", "m.list[#m.list + 1] = %s",
	"table.insert(m.list, %s)", "m.map.a = %s", "m.map[\"b\" .. \"c\"] = %s", "m.map[1] = %s", "m.items[1] = %s", "m.items[3] = %s", "table.insert(m.items, %s)",
	"m.record.a = %s", "m.record.c = %s", "m.record[\"a\" .. \"b\"] = %s", "m.handler = %s", "m.change = %s", "m.tools.id = %s", "m.shared:set(%s)", "m.shared.value = %s", "m.shared.other = %s",
	"m.shared.new = %s", "m.counter:more(%s)", "m.counter.sum = %s", "m.counter.top = %s", "m.text(%s)", "m.fresh = %s", "m.hold(\"k\", %s)", "m.hold(%s, 1)", "m.list = %s", "m.map = %s", "m.shared = %s",
	"function m.first() return %s end", "local list = m.list list[2] = %s", "local s = m.shared s.value = %s",
	"m.set_many(%s)", "m.set_many(function() return %s, %s end)", "m.set_many(function() return %s end)", "m.reply = %s", "m.reply = function(x) return x, %s end", "m.reply = function() return %s, %s, %s end",
	"m.lib = %s", "m.set_lib(%s)", "m.lib = string.lower", "m.set_lib(string.rep)", "m.to_number = %s", "m.to_number = function(x) end", "m.set_to_number(%s)", "m.set_to_number(function(a, b) end)", "m.set_adds(%s)", "m.set_adds(table.remove)", "m.set_adds(function(l, x) l[1] = x end)",
	"m.tree = %s", "m.tree = { \"a\", { \"b\" } }", "m.id = %s", "m.low = %s", "m.rest = %s", "m.all = %s",
}
local READ = {
	"m.v", "m.w", "m.use()", "m.second()", "m.more()", "m.kept().value", "m.kept().list[1]", "m.dig()", "m.deep.inner.list[1]", "m.deep.inner.v", "m.table().name", "m.table()", "m.name_of()", "m.maker().get()", "m.one_made.get()", "m.one_made", "m.by_number[1]", "#m.by_number",
	"m.by_name.a", "m.by_name[%s]", "m.pop()", "m.compare", "m.make(%s):get()", "m.make(%s)", "m.made.n", "m.made:get()", "m.song()", "m.song().name", "m.list", "m.map", "m.items", "m.record", "m.tools", "m.counter",
	"m.first()", "m.one()", "m.total()", "m.get()", "m.last", "m.on", "m.name", "m.size", "m.list[1]", "m.length()", "m.map.a", "m.map[1]", "m.has(%s)", "m.items[1]", "m.items[3]",
	"m.record.a", "m.record.c", "m.run(%s)", "m.change(%s)", "m.tools.id(%s)", "m.tools.less(%s, %s)", "m.memo(%s, |k| -> %s)", "m.shared:get()", "m.shared.value", "m.shared.other", "m.shared.new",
	"m.new(%s):get()", "m.new(%s).value", "m.counter.sum", "m.counter.top", "m.top(%s)", "m.texts()[1]", "m.pass(%s)", "m.both.pass(%s, %s)", "m.held(\"k\")", "m.fresh", "m.handler",
	"m.tools.less", "m.change", "m.shared",
	"m.many()", "nil local _, x = m.many()", "m.second_of", "m.ask(%s)", "nil local _, x = m.asked(%s)", "m.reply", "m.lib(\"a\")", "m.lib", "m.get_lib()(\"a\")", "m.to_number(%s)", "tostring(m.to_number(%s))", "m.adds()", "m.tree", "m.grow()", "m.id", "m.under()",
	"m.rest(%s, %s)", "nil local _, x = m.all(%s, %s)", "m.all(%s)",
}
local USE = {
	"local y = x + 1", "local y = x:upper()", "local y = x .. \"\"", "local y = x(1)", "local y = x.name", "for _, z in ipairs(x) do local y = z + 1 end", "for k in pairs(x) do local y = k:upper() end",
	"local y = x == 1", "local y = x < 2", "local y = x --: is(y, String)", "local y = x --: is(y, List(Number))", "x.name = 1", "local y = x(1) + 1", "if x == true then local y = 1 end",
}

return function(random)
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
	local pieces, has = {}, {}
	for _ = 1, random(1, 3) do
		local piece, is_new = pick(MODULE), true
		for name in piece:gmatch("%f[%w]M%.(%w+)") do
			is_new = is_new and not has[name]
		end
		for name in (is_new and piece or ""):gmatch("%f[%w]M%.(%w+)") do
			has[name] = true
		end
		pieces[#pieces + 1] = is_new and piece or nil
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
	return sources
end
