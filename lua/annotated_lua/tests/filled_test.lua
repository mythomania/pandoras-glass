-- filled_test.lua: programs that change a table after it was put somewhere, and good ones that look like it. See filled.lua.
-- What else is wrong with them doesn't count: they are short, so most don't say their types.
local outside = ...
local run = require("annotated_lua.tests.runner")(outside)
local parse = require("annotated_lua.syntax").parse

local HEAD = "--: Line = { text = String, at = Number }\n--: Page = { lines = List(Line), first = Optional(Line) }\n"
	.. "local lines, page, sure = {}, { lines = {}, first = nil }, true --: is(lines, List(Line)); is(page, Page); is(sure, Boolean)\n"
-- { name, how many changes come too late, source }
local cases = {
	-- What it is put into ----------------------------------------------------------------------------------------------
	{ "a field", 1, "local l = {} page.lines = l l[1] = { text = '', at = 1 }" },
	{ "a list", 1, "local l = { text = '', at = 1 } lines[1] = l l.at = 2" },
	{ "table.insert", 1, "local l = { text = '', at = 1 } table.insert(lines, l) l.at = 2" },
	{ "table.insert by another name", 1, "local insert = table.insert local l = { text = '', at = 1 } insert(lines, 1, l) l.at = 2" },
	{ "a table that is written out", 1, "local l = {} local p = { lines = l, first = nil } l[1] = { text = '', at = 1 } p.first = nil --: is(p, Page)" },
	{ "a map", 1, "local m, l = {}, { text = '', at = 1 } m[sure and 'a' or 'b'] = l l.at = 2" },
	{ "one of two values", 1, "local l = { text = '', at = 1 } page.first = sure and l or nil l.at = 2" },
	{ "with a default", 1, "local l = nil --: is(l, Optional(Line))\nlocal m = l ?? { text = '', at = 1 } page.first = m m.at = 2" },
	{ "an instance", 1, "local C = {} C.__index = C\nfunction C.new() local c = setmetatable({ n = 1 }, C) local all = { c } c.n = 2 return all end\nreturn C" },
	-- What changes it ----------------------------------------------------------------------------------------------------
	{ "table.sort", 1, "local l = { 2, 1 } local p = { l = l } table.sort(l) return p" },
	{ "table.remove", 1, "local l = { 2, 1 } local p = { l = l } table.remove(l) return p" },
	{ "a part of it", 1, "local p = { lines = {}, first = { text = '', at = 1 } } --: is(p, Page)\nlocal all = { p } p.lines[1] = nil return all" },
	{ "+=", 1, "local l = { text = '', at = 1 } page.first = l l.at += 2" },
	{ "a function in it", 1, "local M = {} local all = { m = M } function M.f() return 1 end return all" },
	{ "only read", 0, "local l = { text = '', at = 1 } page.first = l return l.at" },
	{ "before", 0, "local l = {} l[1] = { text = '', at = 1 } page.lines = l" },
	{ "through what it is in", 0, "local l = {} page.lines = l page.lines[1] = { text = '', at = 1 }" },
	{ "through a name for where it is", 0, "local l = {} page.lines = l local m = page.lines m[1] = { text = '', at = 1 }" },
	{ "the table that it was put into", 0, "local l = { text = '', at = 1 } local p = { lines = {}, first = nil } p.first = l p.lines[1] = l return p" },
	{ "into two places at once", 0, "local l = { text = '', at = 1 } lines[1], page.first = l, l" },
	{ "changed by the same assignment", 0, "local l = { text = '', at = 1 } page.first, l.at = l, 2" },
	{ "returned", 0, "local l = { 1 } l[2] = 2 return l" },
	{ "from a parameter", 0, "local function f(l)\n\t--: is(l, Line)\n\t--: returns()\n\tlines[1] = l l.at = 2\nend" },
	-- Second names ------------------------------------------------------------------------------------------------------
	{ "a second name changes it", 1, "local l = { text = '', at = 1 } local m = l page.first = l m.at = 2" },
	{ "a second name was put", 1, "local l = { text = '', at = 1 } local m = l page.first = m l.at = 2" },
	{ "a second name from a branch", 1, "local l, m = { text = '', at = 1 }, { text = '', at = 1 } if sure then m = l end page.first = m l.at = 2" },
	{ "the other of two", 0, "local l, m = { text = '', at = 1 }, { text = '', at = 1 } page.first = m l.at = 2" },
	{ "two from a branch, one table", 1, "local l, m = { text = '', at = 1 }, { text = '', at = 1 } if sure then local n = { text = '', at = 1 } l, m = n, n end\npage.first = m l.at = 2" },
	{ "one that may be either, put through the other", 1, "local l, m = { text = '', at = 1 }, { text = '', at = 1 } local n = sure ? l : m page.first = l n.at = 2" },
	{ "the one that it isn't", 0, "local l, m = { text = '', at = 1 }, { text = '', at = 1 } local n = sure ? l : m page.first = l m.at = 2 return n" },
	-- Another table with the same name --------------------------------------------------------------------------------
	{ "a new table", 0, "local l = { text = '', at = 1 } page.first = l l = { text = '', at = 1 } l.at = 2" },
	{ "a new one on one path", 1, "local l = { text = '', at = 1 } page.first = l if sure then l = { text = '', at = 1 } end l.at = 2" },
	{ "a new one on the path where it was put", 0, "local l = { text = '', at = 1 } if sure then page.first = l l = { text = '', at = 1 } end l.at = 2" },
	{ "a new one from a function", 0, "local l = { text = '', at = 1 } --: is(l, Line)\nlocal function next_() l = { text = '', at = 1 } end page.first = l next_() l.at = 2" },
	-- Paths ---------------------------------------------------------------------------------------------------------------
	{ "put on one path", 1, "local l = { text = '', at = 1 } if sure then page.first = l end l.at = 2" },
	{ "put on the other path", 0, "local l = { text = '', at = 1 } if sure then page.first = l else l.at = 2 end" },
	{ "put on a path that ends", 0, "local l = { text = '', at = 1 } if sure then page.first = l return l end l.at = 2" },
	{ "a ? b : c", 0, "local l = { 1 } return sure ? { l } : { { table.remove(l) ?? 1 } }" },
	{ "else if", 1, "local l = { text = '', at = 1 } if lines[1] then l.at = 1 elseif lines[2] then page.first = l elseif sure then l.at = 2 end l.at = 3" },
	{ "a path that can't be taken", 1, "local is_new, l = sure, { text = '', at = 1 } if is_new then lines[1] = l end if not is_new then l.at = 2 end" },
	-- Loops ---------------------------------------------------------------------------------------------------------------
	{ "a new one in each round", 0, "for i = 1, 3 do local l = { text = '', at = 1 } l.at = i lines[i] = l end" },
	{ "one for all rounds", 1, "local l = { text = '', at = 1 } for i = 1, 3 do l.at = i lines[i] = l end" },
	{ "put before the loop", 1, "local l = { text = '', at = 1 } page.first = l for i = 1, 3 do l.at = i end" },
	{ "put in the loop, changed after", 1, "local l = { text = '', at = 1 } for i = 1, 3 do lines[i] = l end l.at = 1" },
	{ "a new one when it was put", 0, "local l = { text = '', at = 0 } for i = 1, 9 do if i % 3 == 0 then lines[i] = l l = { text = '', at = 0 } end l.at = i end lines[1] = l" },
	{ "nil when it was put", 0, "local l --: is(l, Optional(Line))\nfor i = 1, 9 do if not l then l = { text = '', at = 0 } end l.at = i if i % 3 == 0 then lines[i] = l l = nil end end" },
	{ "the last one", 1, "local last --: is(last, Optional(Line))\nfor i = 1, 9 do if last then last.at = i end local l = { text = '', at = 0 } lines[i] = l last = l end" },
	{ "the last one, put after the loop", 0, "local last = { text = '', at = 1 } for i = 1, 3 do local l = { text = '', at = 0 } last = l last.at = i end lines[1] = last" },
	{ "put, and the loop ends", 0, "local l = { text = '', at = 1 } for i = 1, 3 do l.at = i if sure then lines[i] = l break end end" },
	{ "put, the loop ends, and it is changed", 1, "local l = { text = '', at = 1 } for i = 1, 3 do if sure then lines[i] = l break end end l.at = 2" },
	{ "put before continue", 1, "local l = { text = '', at = 1 } for i = 1, 3 do l.at = i if sure then lines[i] = l continue end end" },
	{ "a chain of names over rounds", 1, "local a, b, c = { text = '', at = 1 }, { text = '', at = 1 }, { text = '', at = 1 }\nfor i = 1, 9 do c.at = i lines[i] = a c = b b = a a = { text = '', at = 1 } end" },
	{ "put through a name of the last round", 1, "local a, b = { text = '', at = 1 }, { text = '', at = 1 } for i = 1, 3 do lines[i] = b b = a end a.at = 1" },
	{ "put in the next round, and another name has it", 1, "local a, b --: is(a, Optional(Line)); is(b, Optional(Line))\nfor i = 1, 9 do if a and i > 3 then lines[i] = a a = nil end if b then b.at = i end local l = { text = '', at = 1 } a = l if sure then b = l end end" },
	{ "what a function gets isn't what it returns", 0, "local r = { n = 1 } local function f(x) return { text = '', at = x.n } end --: is(r, R)\n--: R = { n = Number }\nlocal last for i = 1, 3 do local l = f(r) if last then lines[i] = last end last = l r.n = i end" },
	{ "in an inner loop", 1, "for i = 1, 3 do local l = { text = '', at = 1 } for j = 1, 3 do l.at = j lines[j] = l end end" },
	{ "a loop in a loop, each time a new one", 0, "local l = { text = '', at = 1 } for i = 1, 3 do l = { text = '', at = 1 } for j = 1, 3 do l.at = j end lines[i] = l end" },
	{ "repeat", 1, "local l = { text = '', at = 1 } repeat l.at += 1 lines[1] = l until l.at > 3" },
	{ "repeat makes a new one", 0, "local l = { text = '', at = 1 } lines[1] = l repeat l = { text = '', at = 1 } until sure l.at = 2" },
	{ "while true", 0, "local l = { text = '', at = 1 } lines[1] = l while true do l = { text = '', at = 1 } if sure then break end end l.at = 2" },
	{ "put after the loop's continue", 0, "local l = { text = '', at = 1 } for i = 1, 3 do l.at = i do continue end lines[1] = l end" },
	-- Where it can be in the code ------------------------------------------------------------------------------------
	{ "in brackets", 1, "local l = { text = '', at = 1 } page.first = (l) l.at = 2" },
	{ "sorted in brackets", 1, "local l = { 2, 1 } page.lines = l table.sort((l))" },
	{ "what another function than setmetatable returns", 0, "local function f(l)\n\t--: is(l, Line)\n\t--: returns(Line)\n\treturn { text = l.text, at = 1 }\nend\nlocal m = f({ text = '', at = 1 }) page.first = m m.at = 2" },
	{ "a condition and a table", 1, "local l = #lines > 0 and { text = '', at = 1 } if l then page.first = l l.at = 2 end" },
	{ "put before a break in a round after it", 1, "local l = { text = '', at = 1 } while true do if sure then break end lines[1] = l end l.at = 2" },
	{ "through names of rounds of an inner loop", 1, "local a = { text = '', at = 1 } for i = 1, 3 do\nlocal b, c --: is(b, Optional(Line)); is(c, Optional(Line))\nfor j = 1, 3 do c = b b = a end if c then c.at = i end lines[i] = a end" },
	{ "in the step of a loop", 1, "local l = { 1 } for i = 1, 3, #{ l } do sure = i > 2 end l[1] = 2" },
	{ "in the target of +=", 1, "local l, t = { 1 }, { 1 } t[#{ l }] += 1 l[1] = 2 return t" },
	{ "nil or a table", 1, "local n = nil --: is(n, Optional(Line))\nlocal l = n or { text = '', at = 1 } page.first = l l.at = 2" },
	{ "a table or another", 1, "local a = { text = '', at = 1 } local l = a or { text = '', at = 2 } page.first = a l.at = 2" },
	{ "one of two, the second", 1, "local a, b = { text = '', at = 1 }, { text = '', at = 1 } local l = sure ? a : b page.first = b l.at = 2" },
	{ "one of two, both new", 1, "local l = sure ? { text = '', at = 1 } : { text = '', at = 1 } page.first = l l.at = 2" },
	{ "only one of two is new", 1, "local n = page.first local l = sure ? n : { text = '', at = 1 } lines[1] = l if l then l.at = 2 end" },
	{ "only the first of two is new", 1, "local n = page.first local l = sure ? { text = '', at = 1 } : n lines[1] = l if l then l.at = 2 end" },
	{ "neither is new", 0, "local n = page.first local l = sure ? n : lines[1] lines[2] = l if l then l.at = 2 end" },
	{ "table.move into it", 1, "local l, m = {}, { 1 } local p = { l = l } table.move(m, 1, 1, 1, l) return p" },
	{ "table.move out of it", 0, "local l, m = {}, { 1 } local p = { m = m } table.move(m, 1, 1, 1, l) return p" },
	{ "table.move within it", 1, "local m = { 1 } local p = { m = m } table.move(m, 1, 1, 2) return p" },
	{ "table.concat", 0, "local m = { 'a' } local p = { m = m } return table.concat(m), p" },
	{ "insert of another table", 0, "local M = {} function M.insert(a, b) return a, b end local l = { 1 } local p = { l = l } M.insert(l, 2) return p" },
	{ "table.insert into itself", 0, "local l = {} table.insert(l, l) l[2] = l return l" },
	{ "in an assigned value", 1, "local all, l = nil, { 1 } all = { { l } } l[1] = 2 return all" },
	{ "in a condition", 1, "local l = { 1 } if #{ l } > 0 then sure = false end l[1] = 2" },
	{ "in the condition of a loop", 1, "local l = { 1 } while #{ l } > 3 do sure = false end l[1] = 2" },
	{ "in the condition of repeat", 1, "local l = { 1 } repeat sure = false until #{ l } > 0 l[1] = 2" },
	{ "in repeat, by a local of its body", 1, "repeat local l = { 1 } lines[1] = nil page.lines = l until table.remove(l) == nil" },
	{ "where a loop starts", 1, "local l = { 1 } for i = #{ l }, 3 do sure = i > 2 end l[1] = 2" },
	{ "where a loop ends", 1, "local l = { 1 } for i = 1, #{ l } do sure = i > 2 end l[1] = 2" },
	{ "in what a loop goes over", 1, "local l = { 1 } for _, one in ipairs({ l }) do sure = one == l end l[1] = 2" },
	{ "in what is returned", 1, "local l = { 1, 2 } page.lines = l return table.remove(l)" },
	{ "in a ? b : c", 2, "local l, m = { 1 }, { 1 } local n = #{ l } > 0 ? #{ m } : 1 l[1] = 2 m[1] = 2 return n" },
	{ "in c of a ? b : c", 1, "local m = { 1 } local n = sure ? 1 : #{ m } m[1] = 2 return n" },
	{ "in +=", 1, "local l, n = { 1 }, 1 n += #{ l } l[1] = 2 return n" },
	{ "in an index", 1, "local l, t = { 1 }, {} t[#{ l }] = 1 l[1] = 2 return t" },
	{ "in an argument", 1, "local l = { 1 } print(#{ l }) l[1] = 2" },
	{ "in a block", 1, "local l = { 1 } do page.lines = l end l[1] = 2" },
	{ "in a function that is a value", 1, "page = { lines = {}, first = (function() local l = { text = '', at = 1 } lines[1] = l l.at = 2 return l end)() }" },
	{ "two locals that change places", 1, "local a, b = { text = '', at = 1 }, { text = '', at = 1 } a, b = b, a page.first = b a.at = 1 b.at = 2" },
	{ "one change in two rounds is told once", 1, "local l = { 1 } page.lines = l for i = 1, 3 do for j = 1, 3 do l[1] = i + j end end" },
	{ "changed in an inner loop, put in the outer one", 1, "local l = { 1 } for i = 1, 3 do for j = 1, 3 do l[1] = j end page.lines = l end" },
	{ "no longer near", 0, "local l = { text = '', at = 1 } local m = l m = { text = '', at = 1 } page.first = m l.at = 2" },
	-- Functions inside --------------------------------------------------------------------------------------------------
	{ "a function inside has its own", 1, "local function f() local l = { text = '', at = 1 } page.first = l l.at = 2 end f()" },
	-- Not covered: docs/types.md
	{ "changed in a function inside", 0, "local l = { text = '', at = 1 } page.first = l local function f() l.at = 2 end f()" },
	{ "handed to a function that changes it", 0, "local function add(l)\n\t--: is(l, Line)\n\t--: returns()\n\tl.at = 2\nend\nlocal l = { text = '', at = 1 } page.first = l add(l)" },
	{ "a part with a name of its own", 0, "local l = {} local p = { lines = l, first = nil } --: is(p, Page)\nlocal m = p.lines local all = { p } m[1] = { text = '', at = 1 } return all" },
}

local failures = 0
for _, case in ipairs(cases) do
	local source = HEAD .. case[3]
	local outcome = run({ main = source }, true)
	local late = 0
	for _, one in ipairs(outcome.errors) do
		late = late + (one.message:find("is changed after", 1, true) and 1 or 0)
	end
	if outcome.broken or not parse(source) or late ~= case[2] then
		failures = failures + 1
		outside.print(("%s: expected %d, but %d\n%s"):format(case[1], case[2], late, outcome.broken or outcome.text or ""))
	end
end
outside.print(("%d programs that fill tables, %d failures"):format(#cases, failures))
return failures == 0
