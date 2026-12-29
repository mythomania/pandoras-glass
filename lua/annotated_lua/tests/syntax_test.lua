-- syntax_test.lua: the cases that LuaJIT decides, the shape of the tree, annotations, tokens and errors.
local outside = ...
local syntax = require("annotated_lua.syntax")
local tree = require("annotated_lua.tests.tree")
local compare = require("annotated_lua.tests.compare")(outside)
local cases = require("annotated_lua.tests.cases")
local kind_names = syntax.kind_names

local tests = 0
local function expect(name, condition, message)
	tests = tests + 1
	if not condition then
		compare.report(name, tostring(message))
	end
end

-- A tree in one line: Type(field=..., ...), names and values bare, false and absent fields left out.
local shown_fields = { "level", "op", "name", "value", "suffix", "const", "method", "vararg", "arrow", "named", "safe",
	"safe_method" }
local function show(node)
	local parts, is_child = {}, {}
	for _, field in ipairs(syntax.children[node.type]) do
		is_child[field] = true
	end
	for _, field in ipairs(shown_fields) do
		if node[field] and not is_child[field] then
			parts[#parts + 1] = node[field] == true and field or tostring(node[field])
		end
	end
	for _, field in ipairs(syntax.children[node.type]) do
		local value = node[field]
		if value and value.type then
			parts[#parts + 1] = field .. "=" .. show(value)
		elseif value then
			local items = {}
			for index, item in ipairs(value) do
				items[index] = show(item)
			end
			parts[#parts + 1] = field .. "={" .. table.concat(items, " ") .. "}"
		end
	end
	return node.type .. "(" .. table.concat(parts, " ") .. ")"
end
local function show_statements(chunk)
	return show(chunk):match("^Chunk%(body={(.*)}%)$")
end

for _, case in ipairs(cases) do
	local accepted, chunk = compare.verdict(case[1], case[2], "")
	if accepted then
		compare.code(case[1], case[2], chunk, "")
	end
end
outside.print(#cases .. " cases, " .. compare.failures .. " failures")

-- More sources for LuaJIT to decide: what it reads ahead, what it counts, and its limits.
local function locals(count)
	local names = {}
	for index = 1, count do
		names[index] = "v" .. index
	end
	return "local " .. table.concat(names, ", ", 1, math.min(count, 100))
		.. (count > 100 and " local " .. table.concat(names, ", ", 101) or ""), names
end
local function upvalues(count)
	return locals(count) .. " function f() return function() return " .. table.concat(select(2, locals(count)), "+")
		.. " end end"
end
local function runs(head, piece, tail)
	local sources = {}
	for count = 190, 205 do
		sources[#sources + 1] = head .. piece:rep(count) .. (tail or ""):rep(count)
	end
	return sources
end
local more = {
	"x={f\n(g)}", "x={f.a\n(g)}", "goto\n(1)", "const\n(1)", "continue\n(1)", "f\n#1\n(g)()", "f\n#2\n(g)()",
	"#5\nf\n#5\n(g)()", "x = a ? b ? c : d:m() : e", "x = a ? y -> y:z() : 1", "x = a ? y -> do y:z() end : 1",
	"a, x -> 1 = 2", "repeat local x continue until x", "::a:: do goto a local x ::a:: f() end",
	"const self = 1 function a:b() end", "const self = 1 function a.b() end", "const x = function() local x end",
	"a?.b(), c = 1", "x+===1", "x\n+=1", "a.b\n,c=1,2", "#!x\n#12\n", "\n#99999999999\n", "x=~>1", "x~>>=1",
	"goto a local x ::a:: ; ::b:: ;", "goto a local x ::a:: do end", "for i = 1, 2 do goto a local x ::a:: end",
	"repeat goto a local x ::a:: until 1", "function f() goto a end ::a::", "::a:: function f() goto a end",
	"while 1 do local function f() continue end end", "x = 'a\\z", "x = '\\", "x = 1 --", "--", "", "\r", "\\", "\27LJ",
	"for i = 1, 2 do local a goto c do local b ::c:: end end", "do goto a end local x ::a::", "do goto a end local x ::a:: f()",
	"do local b goto a end local x ::a:: f()", "do local b goto a end ::a:: local x f()",
	"for i = 1, 2 do goto a end local x ::a:: f()", "repeat local b goto a until 1 local x ::a:: f()",
	"if a then local b do local c goto a end end local x ::a:: f()", "do local b goto a end do local x ::a:: f() end",
	"repeat do local a continue end local b until b", "repeat do local a continue end until b",
	"repeat while a do local a continue end local b until b", "while 1 do do local a continue end local b end",
	locals(195) .. " for i = 1, 2 do end", locals(196) .. " for i = 1, 2 do end", locals(197) .. " for i = 1, 2 do end",
	locals(196) .. " for i in 1, 2 do end", locals(195) .. " for i, j in 1, 2 do end", locals(200), locals(201),
	locals(199) .. " local function f() end", locals(200) .. " local function f() end",
	locals(200) .. " function f(a, b) local c end", "do " .. locals(200) .. " end " .. locals(200),
	upvalues(59), upvalues(60), upvalues(61), upvalues(62),
	locals(61) .. " function f(v1) return " .. table.concat(select(2, locals(61)), "+") .. " end",
}
for _, sources in ipairs({
	runs("x = ", "(", ")"), runs("x = ", "- "), runs("x = ", "- ", "1"), runs("x = 1", " .. 1"), runs("x = 1", " + 1"),
	runs("x = ", "a ? 1 : ") , runs("x = 1 ? ", "{", "}"), runs("", "do ", " end"), runs("", "::a::"),
	runs("", "if a then ", " end"), runs("a", ", a", " "), runs("x = ", "function() return ", " end"),
	runs("x = ", "y -> "), runs("x = ", "f(", ")"), runs("x = ", "{", "}"), runs("repeat ", "repeat ", " until 1"),
}) do
	for _, source in ipairs(sources) do
		more[#more + 1] = source
	end
end
for index = 190, 205 do
	local labels, targets = {}, {}
	for number = 1, index do
		labels[number], targets[number] = "::l" .. number .. "::", "a"
	end
	more[#more + 1] = table.concat(labels, " ")
	more[#more + 1] = "do " .. table.concat(labels, ";") .. " end"
	more[#more + 1] = table.concat(targets, ", ") .. " = 1"
end
for _, source in ipairs(more) do
	-- Their code is not compared: printed with parentheses, many are over LuaJIT's limits.
	compare.verdict("more", source, "")
end
-- Every operator before and after every other.
local operators = {
	"or", "||", "??", "and", "&&", "<", ">", "<=", ">=", "~=", "!=", "==", "|", "~", "&", "<<", ">>", "~>>", "..", "+",
	"-", "*", "/", "%", "^", "? a :",
}
local function compare_operators(source)
	local accepted, chunk = compare.verdict("operators", source, "")
	expect(source, accepted, "not accepted")
	if accepted then
		compare.code("operators", source, chunk, "")
	end
end
for _, one in ipairs(operators) do
	for _, other in ipairs(operators) do
		compare_operators(("x = a %s b %s c"):format(one, other))
	end
	for _, unary in ipairs({ "-", "not", "!", "#", "~" }) do
		compare_operators(("x = %s a %s b"):format(unary, one))
		compare_operators(("x = a %s %s b ^ c"):format(one, unary))
	end
end

outside.print(#more .. " more sources, " .. compare.failures .. " failures")

for source, shown in pairs({
	["a.b?.c[1] = 2"] = "Assign(targets={Chain(expr=Index(object=Index(named safe object=Index(named object=Name(a) "
		.. "key=String(b)) key=String(c)) key=Number(1)))} values={Number(2)})",
	["a?.:b?.(1)"] = "CallStatement(call=Chain(expr=MethodCall(safe safe_method object=Name(a) method=String(b) "
		.. "args={Number(1)})))",
	["(a?.b).c = 1"] = "Assign(targets={Index(named object=Paren(expr=Chain(expr=Index(named safe object=Name(a) "
		.. "key=String(b)))) key=String(c))} values={Number(1)})",
	["function a.b:c(d, ...) end"] = "FunctionDecl(method target=Index(named object=Index(named object=Name(a) "
		.. "key=String(b)) key=String(c)) func=Function(vararg params={Id(d)} body={}))",
	["const x = a -> !a"] = "Local(const names={Id(x)} values={Function(arrow params={Id(a)} "
		.. "body={Return(values={Unary(not operand=Name(a))})})})",
	["x ..= a ? b : c"] = "CompoundAssign(.. target=Name(x) value=Ternary(test=Name(a) yes=Name(b) no=Name(c)))",
	["x ~= 1"] = "CompoundAssign(~ target=Name(x) value=Number(1))",
	["x = {1, a = 2, [3] = 0x10ULL}"] = "Assign(targets={Name(x)} values={Table(items={Item(value=Number(1)) "
		.. "Item(named key=String(a) value=Number(2)) Item(key=Number(3) value=Number(16 ULL))})})",
	["x = a && b || c != d ?? e"] = "Assign(targets={Name(x)} values={Binary(?? left=Binary(or left=Binary(and "
		.. "left=Name(a) right=Name(b)) right=Binary(~= left=Name(c) right=Name(d))) right=Name(e))})",
	["while a do continue end"] = "While(test=Name(a) body={Continue()})",
}) do
	local chunk = syntax.parse(source)
	expect(source, chunk and show_statements(chunk) == shown, chunk and show_statements(chunk))
end

-- Annotations -------------------------------------------------------------------------------------------------------

-- { name, source, its tree, or false and part of the error }
local annotations = {
	{ "one line", "--: local x\nf()", "Annotation(1 statements={Local(names={Id(x)} values={})}) "
		.. "CallStatement(call=Call(callee=Name(f) args={}))" },
	{ "one stream", "--: f(\n--: a)", "Annotation(1 statements={CallStatement(call=Call(callee=Name(f) args={Name(a)}))})" },
	{ "nested", "--: function f(a)\n--:   --: g(\n--:   --: a)\n--:   h(a)\n--: end",
		"Annotation(1 statements={FunctionDecl(target=Name(f) func=Function(params={Id(a)} body={"
		.. "Annotation(2 statements={CallStatement(call=Call(callee=Name(g) args={Name(a)}))}) "
		.. "CallStatement(call=Call(callee=Name(h) args={Name(a)}))}))})" },
	{ "nested on one line", "--: --: --: break_()", "Annotation(1 statements={Annotation(2 statements={Annotation(3 "
		.. "statements={CallStatement(call=Call(callee=Name(break_) args={}))})})})" },
	{ "nested and trailing", "--: a() --: b()\n--: --: c()\n--: d()", "Annotation(1 statements={"
		.. "CallStatement(call=Call(callee=Name(a) args={})) Annotation(2 statements={"
		.. "CallStatement(call=Call(callee=Name(b) args={})) CallStatement(call=Call(callee=Name(c) args={}))}) "
		.. "CallStatement(call=Call(callee=Name(d) args={}))})" },
	{ "two annotations", "--: a()\n\n--: b()", "Annotation(1 statements={CallStatement(call=Call(callee=Name(a) args={}))}) "
		.. "Annotation(1 statements={CallStatement(call=Call(callee=Name(b) args={}))})" },
	{ "empty", "--:\n--:", "Annotation(1 statements={})" },
	{ "after a statement", "x = 1 --: a()\ny = 2", "Assign(targets={Name(x)} values={Number(1)}) "
		.. "Annotation(1 statements={CallStatement(call=Call(callee=Name(a) args={}))}) "
		.. "Assign(targets={Name(y)} values={Number(2)})" },
	{ "comment in an annotation", "--: a() -- --: b(\n--: c()", "Annotation(1 statements={"
		.. "CallStatement(call=Call(callee=Name(a) args={})) CallStatement(call=Call(callee=Name(c) args={}))})" },
	{ "string over lines", "--: x = [[\n--:a\n  --: b]]", "Annotation(1 statements={Assign(targets={Name(x)} "
		.. "values={String(a\n b)})})" },
	{ "escaped line end", "--: x = 'a\\\n--:b\\z\n--:  c'", "Annotation(1 statements={Assign(targets={Name(x)} "
		.. "values={String(a\nbc)})})" },
	{ "string in level 2", "--: --: x = [[a\n--: --:--: b]]", "Annotation(1 statements={Annotation(2 statements={"
		.. "Assign(targets={Name(x)} values={String(a\n--: b)})})})" },
	{ "long comment", "--: a() --[[ b(\n--: ]] c()", "Annotation(1 statements={"
		.. "CallStatement(call=Call(callee=Name(a) args={})) CallStatement(call=Call(callee=Name(c) args={}))})" },
	{ "carriage returns", "--: f(\r\n--: a)\r\n", "Annotation(1 statements={"
		.. "CallStatement(call=Call(callee=Name(f) args={Name(a)}))})" },

	{ "marker in a string", "x = '--: ('", "Assign(targets={Name(x)} values={String(--: ()})" },
	{ "marker in a long comment", "--[[\n--: (\n]]", "" },
	{ "marker in a comment", "-- --: (", "" },
	{ "not a marker", "-- : (\n---: (", "" },

	-- Each place where a statement can stand.
	{ "after then", "if a then --: b()\nend" }, { "before else", "if a then b() --: b()\nelse end" },
	{ "after else", "if a then else --: b()\nend" }, { "after do", "do --: b()\nend" },
	{ "after while do", "while a do --: b()\nend" }, { "after for do", "for i = 1, 2 do --: b()\nend" },
	{ "after for in do", "for i in a do --: b()\nend" }, { "after repeat", "repeat --: b()\nuntil a" },
	{ "before until", "repeat a() --: b()\nuntil a" }, { "after parameters", "function f() --: b()\nend" },
	{ "in a function in an expression", "x = f(function() --: b()\nend)" },
	{ "in a short function", "f = x -> do --: b()\nend" }, { "after a semicolon", "a(); --: b()\nc()" },
	{ "after a label", "::a:: --: b()\nc()" }, { "after a goto", "goto a --: b()\n::a::" },
	{ "after local", "local x --: b()\nlocal y" }, { "after return in a block", "do return end --: b()" },

	-- And where none can.
	{ "in an expression", "x = 1 + --: b()\n2", false, "middle" }, { "after =", "x = --: b()\n1", false, "middle" },
	{ "before =", "x --: b()\n= 1", false, "middle" }, { "before an operator", "x = a --: b()\n+ 1", false, "middle" },
	{ "before a suffix", "x = a --: b()\n.b", false, "middle" }, { "before the values", "local x --: b()\n= 1", false, "middle" },
	{ "before a comma", "f(a --: b()\n, c)", false, "middle" }, { "before the last )", "f(a --: b()\n)", false, "middle" },
	{ "in ()", "f( --: b()\n)", false, "middle" }, { "in a table", "x = {\n--: b()\na = 1}", false, "middle" },
	{ "before }", "x = {a = 1, --: b()\n}", false, "middle" }, { "in parameters", "function f(a, --: b()\nc) end", false, "middle" },
	{ "before parameters", "function f --: b()\n() end", false, "middle" }, { "before then", "if a --: b()\nthen end", false, "middle" },
	{ "before do", "while a --: b()\ndo end", false, "middle" }, { "after until", "repeat until --: b()\na", false, "middle" },
	{ "in a for", "for i = 1, --: b()\n2 do end", false, "middle" }, { "in a label", ":: --: b()\na::", false, "middle" },
	{ "in a goto", "goto --: b()\na ::a::", false, "middle" }, { "after ->", "f = x -> --: b()\n1", false, "middle" },
	{ "in ? :", "x = a ? --: b()\n1 : 2", false, "middle" }, { "between names", "local a, --: b()\nb", false, "middle" },
	{ "after local alone", "local --: b()\nx", false, "middle" }, { "in a return", "return --: b()\n1", false, "middle" },
	{ "after return", "return --: b()", false, "last statement" }, { "after return 1", "return 1 --: b()", false, "last statement" },
	{ "after return ;", "return 1; --: b()", false, "last statement" },
	{ "after return in a function", "function f() return a --: b()\nend", false, "last statement" },
	{ "after break", "while a do break --: b()\nend", false, "last statement" },
	{ "after continue", "while a do continue --: b()\nend", false, "last statement" },
	{ "in the middle in an annotation", "--: x = 1 + --: b()\n--: 2", false, "middle" },
	{ "after return in an annotation", "--: function f() return --: b()\n--: end", false, "last statement" },

	-- What is opened in an annotation ends in it, and nothing else does.
	{ "open call", "--: f(\ng()", false, "end of the annotation" }, { "open block", "--: do\nend", false, "end of the annotation" },
	{ "a blank line ends it", "--: f(\n\n--: a)", false, "end of the annotation" },
	{ "a comment line ends it", "--: f(\n-- c\n--: a)", false, "end of the annotation" },
	{ "closes a block outside", "do\n--: end", false, "near 'end'" }, { "else for an if outside", "if a then --: else\nend", false, "near 'else'" },
	{ "open in level 2", "--: --: do\n--: end", false, "end of the annotation" },
	{ "open string", "--: x = [[a\nb]]", false, "unfinished long string" }, { "open quote", "--: x = 'a\\\nb'", false, "unfinished string" },
	{ "open comment", "--: --[[ a\nb ]]", false, "unfinished long comment" },
	{ "closed in level 1", "--: --: x = [[a\n--: ]]", false, "unfinished long string" },
	{ "directive", "--: a()\n--:#12\n--: b()", false, "near '#'" },

	-- The names and labels of an annotation are in the scope it stands in.
	{ "... of the function", "function f(...) --: a(...)\nend" },
	{ "no ... in the function", "function f() --: a(...)\nend", false, "vararg" },
	{ "break of the loop", "while a do --: break\nend" }, { "no loop", "--: break", false, "no loop" },
	{ "goto a label outside", "::a::\n--: goto a" }, { "goto a later label outside", "--: goto a\nb()\n::a::" },
	{ "goto over a local outside", "--: goto a\nlocal b\n::a:: b()", false, "scope of local 'b'" },
	{ "goto an unknown label", "--: goto a", false, "undefined label" },
	{ "const outside", "const a = 1\n--: a = 2", false, "const variable 'a'" },
	{ "const in the annotation before", "--: const a = 1\n\n--: a = 2", false, "const variable 'a'" },
	{ "const in its function", "--: do const a = 1 end\n\n--: a = 2" },
	{ "local over the const of an annotation", "--: const a = 1\nlocal a = 2\n--: a = 3" },
	{ "return at the end of the block", "do a() --: return b\nend" },
	{ "return before a statement", "--: return b\na()", false, "near 'a'" },
	{ "return before an annotation", "--: return b\n\n--: a()", false, "last statement" },

	-- Code around an annotation follows LuaJIT, for which the annotation is not there.
	{ "( after an annotation", "f() --: a()\n(g)()", false, "ambiguous" },
	{ "( after a number", "x = 1 --: a()\n(g)()", "Assign(targets={Name(x)} values={Number(1)}) "
		.. "Annotation(1 statements={CallStatement(call=Call(callee=Name(a) args={}))}) "
		.. "CallStatement(call=Call(callee=Paren(expr=Name(g)) args={}))" },
	{ "label at the end of a block", "do goto a local b ::a:: --: c()\nend" },
	{ "goto over the local of an annotation", "goto a\n--: local b\n::a:: b()" },
	{ "const of an annotation", "--: const a = 1\na = 2 local a = 3" },
	{ "label of an annotation", "--: ::a::\n::a::" }, { "goto the label of an annotation", "--: ::a::\ngoto a", false, "undefined label" },
	{ "goto a later label of an annotation", "goto a\n--: ::a::\nb()", false, "undefined label" },
}
for _, case in ipairs(annotations) do
	local name, source, shown, message = case[1], case[2], case[3], case[4]
	local chunk, problem = syntax.parse(source)
	if shown == false then
		expect(name, not chunk and problem.message:find(message, 1, true), problem and problem.message or "accepted")
	else
		expect(name, chunk and outside.compile(source), problem and problem.message)
		if chunk then
			local sound, difference = pcall(tree.check, chunk, source, outside.evaluate)
			expect(name, sound, difference)
			expect(name, not shown or show_statements(chunk) == shown, show_statements(chunk))
			compare.code(name, source, chunk)
		end
	end
end

-- The same code with a plain comment in place of the annotation: { source with "@" for the marker, whether it reads
-- with "--:", whether with "--" }.
for _, case in ipairs({
	{ "x = 1 + @ f()\n2", false, true }, { "return 1 @ f()", false, true }, { "@ f(\ng()", false, true },
	{ "@ f(\n@ 1)", true, true }, { "f(a, @ b\nc)", false, true }, { "do\n@ end", false, false }, { "do\n@ end\nend", false, true },
	{ "x = { @ 1,\n2 }", false, true }, { "f() @ g()\n(h)()", false, false }, { "@ goto a\nlocal b ::a:: f()", false, true },
	{ "@ x = '", false, true }, { "@ x = [[\n@ ]]", true, true }, { "@ f() end", false, true },
}) do
	for index, marker in ipairs({ "--:", "--" }) do
		local source = case[1]:gsub("@", marker)
		expect(source, (syntax.parse(source) ~= nil) == case[index + 1], "read otherwise")
		expect(source, (outside.compile(source) ~= nil) == case[3], "LuaJIT reads it otherwise")
	end
end

-- The range of an annotation, and that of a name in one.
do
	local source = "f() --: local ab\n  --: --: cd()  \n"
	local annotation = syntax.parse(source).body[2]
	expect("range", source:sub(annotation.from, annotation.to) == "--: local ab\n  --: --: cd()  ")
	local id = annotation.statements[1].names[1]
	expect("range", source:sub(id.from, id.to) == "ab")
end

-- Nesting costs time in proportion to the source.
for _, depth in ipairs({ 1000, 100000 }) do
	local chunk = syntax.parse(("--: "):rep(depth) .. "f()")
	local found, node = 0, chunk and chunk.body[1]
	while node and node.type == "Annotation" do
		found, node = found + 1, node.statements[1]
	end
	expect("depth", found == depth, found .. " levels of " .. depth)
end
local function seconds(source)
	outside.collectgarbage()
	local start = outside.clock()
	assert(syntax.parse(source))
	return outside.clock() - start
end
do
	local line = "f(a, b, c) g(a, b, c) h(a, b, c) f(a, b, c) g(a, b, c) h(a, b, c) f(a, b, c) g(a, b, c) h(a, b, c)\n"
	local function nested(depth)
		return ((("--: "):rep(depth)) .. line):rep(20000)
	end
	seconds(nested(1))
	local one, eight = seconds(nested(1)), seconds(nested(8))
	expect("time", eight < one * 4, ("%.0f ms at level 1, %.0f ms at level 8"):format(one * 1000, eight * 1000))
end

-- Tokens ------------------------------------------------------------------------------------------------------------
do
	local source = "\239\187\191#!x\n\n# 3 \"x\"\nf() -- c\n--[[c]] --: g()\n --: --: h()\n"
	local chunk = assert(syntax.parse(source))
	local shown = {}
	for index = 1, #chunk.kinds do
		shown[index] = kind_names[chunk.kinds[index]] .. "<" .. source:sub(chunk.ends[index - 1] + 1, chunk.ends[index]) .. ">"
	end
	shown = table.concat(shown, "")
	local wanted = "byte_order_mark<\239\187\191>first_line<#!x\n>whitespace<\n>line_directive<# 3 \"x\"\n>name<f>(<(>)<)>"
		.. "whitespace< >comment<-- c>whitespace<\n>long_comment<--[[c]]>whitespace< >annotation<--:>whitespace< >name<g>(<(>)<)>"
		.. "whitespace<\n >annotation_line<--:>whitespace< >annotation<--:>whitespace< >name<h>(<(>)<)>"
		.. "annotation_end<>annotation_end<>whitespace<\n>end_of_source<>"
	expect("tokens", shown == wanted, shown)
end

-- Errors ------------------------------------------------------------------------------------------------------------
for source, wanted in pairs({
	["f("] = "expression expected near the end of the source at 3-2",
	["if a then\nx = 1\n"] = "'end' expected to close 'if' near the end of the source at 17-16, opened at 1-2",
	["f(1\nx)"] = "')' expected to close '(' near 'x' at 5-5, opened at 2-2",
	["local 1"] = "<name> expected near '1' at 7-7",
	["x = 1x"] = "malformed number at 5-6",
	["x = 'a\\qb'"] = "invalid escape sequence at 7-7",
	["x y"] = "'=' expected near 'y' at 3-3",
	["for a b"] = "'=' or 'in' expected near 'b' at 7-7",
	["goto ab"] = "undefined label 'ab' at 6-7",
	["end"] = "the end of the source expected near 'end' at 1-3",
	["--: x = 1 +"] = "expression expected near the end of the annotation at 12-11",
}) do
	local chunk, problem = syntax.parse(source)
	local shown = problem and problem.message .. " at " .. problem.from .. "-" .. problem.to
		.. (problem.places and ", opened at " .. problem.places[1].from .. "-" .. problem.places[1].to or "")
	expect(source, not chunk and shown == wanted, shown)
end

-- A parse leaves nothing behind for the next one, also after an error.
do
	local first = show(syntax.parse("const a = 1 function f() return a end"))
	syntax.parse("const a = 1 do repeat --: ::b:: function f(...) goto b")
	expect("state", show(syntax.parse("const a = 1 function f() return a end")) == first)
	expect("state", syntax.parse("a = 1 ::b::"))
end

outside.print(tests .. " tests, " .. compare.failures .. " failures")
return compare.failures == 0
