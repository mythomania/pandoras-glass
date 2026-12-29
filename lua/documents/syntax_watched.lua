-- From lua/documents/syntax.lua. Made by lua/watching_from_annotations/write.lua: don't change it here.
local syntax = require("documents.syntax")
local results = require("results")
local watching = require("watching")

--: Place = OneOf("Node.name", "Problem.message", "SyntaxReader.read")
--: Node = { what = syntax.What, called = String, from_byte = Number, to_byte = Number, name = Optional(watching.Content), is_wrong = Boolean, nodes = List(Node) }
--: Problem = { from_byte = Number, to_byte = Number, message = watching.Content }
--: Syntax = { tree = Node, problems = List(Problem) }
--: Call = { does = "syntax.SyntaxReader.read", on = syntax.SyntaxReader, given = watching.Content, result = Optional(results.Result(Syntax)) }
--: Watcher = { began = watching.Began(Call), keeps_content = Optional(Function({ Place }, { Boolean })) }
--: Visitor = { SyntaxReader = Optional(Function({ syntax.SyntaxReader }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- What each wrapped one was, for when it's given back.
local SyntaxReader_originals = weak_map() --: is(SyntaxReader_originals, Map(syntax.SyntaxReader, syntax.SyntaxReader))

local function keeps(watcher, place)
	--: is(watcher, Watcher)
	--: is(place, Place)
	local keeps_content = watcher.keeps_content
	return keeps_content ~= nil and keeps_content(place)
end

function kinds.What(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.What, { Watcher }, { watching.Kind(syntax.What, syntax.What) })
function texts.What(value)
	--: is(value, syntax.What)
	return watching.quoted(value)
end

function kinds.Node(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, syntax.Node)
		local own = { what = value.what, called = value.called, from_byte = value.from_byte, to_byte = value.to_byte, name = watching.optional(watching.content(keeps(watcher, "Node.name"))).note(value.name), is_wrong = value.is_wrong, nodes = watching.list(kinds.Node(watcher)).note(value.nodes) } --: is(own, Node)
		return own
	end
	--: is_function(note, { syntax.Node }, { Node })
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
--: is_function(kinds.Node, { Watcher }, { watching.Kind(syntax.Node, Node) })
function texts.Node(value)
	--: is(value, Node)
	return watching.fields("Node", watching.field("what", texts.What(value.what)) .. watching.field("called", watching.quoted(value.called)) .. watching.field("from_byte", watching.number_text(value.from_byte)) .. watching.field("to_byte", watching.number_text(value.to_byte)) .. watching.field("name", watching.optional_text(watching.content_text)(value.name)) .. watching.field("is_wrong", watching.boolean_text(value.is_wrong)) .. watching.field("nodes", watching.list_text(texts.Node)(value.nodes)))
end

function kinds.Problem(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, syntax.Problem)
		local own = { from_byte = value.from_byte, to_byte = value.to_byte, message = watching.content(keeps(watcher, "Problem.message")).note(value.message) } --: is(own, Problem)
		return own
	end
	--: is_function(note, { syntax.Problem }, { Problem })
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
--: is_function(kinds.Problem, { Watcher }, { watching.Kind(syntax.Problem, Problem) })
function texts.Problem(value)
	--: is(value, Problem)
	return watching.fields("Problem", watching.field("from_byte", watching.number_text(value.from_byte)) .. watching.field("to_byte", watching.number_text(value.to_byte)) .. watching.field("message", watching.content_text(value.message)))
end

function kinds.Syntax(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, syntax.Syntax)
		local own = { tree = kinds.Node(watcher).note(value.tree), problems = watching.list(kinds.Problem(watcher)).note(value.problems) } --: is(own, Syntax)
		return own
	end
	--: is_function(note, { syntax.Syntax }, { Syntax })
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
--: is_function(kinds.Syntax, { Watcher }, { watching.Kind(syntax.Syntax, Syntax) })
function texts.Syntax(value)
	--: is(value, Syntax)
	return watching.fields("Syntax", watching.field("tree", texts.Node(value.tree)) .. watching.field("problems", watching.list_text(texts.Problem)(value.problems)))
end

function kinds.SyntaxReader(watcher)
	--: is(watcher, Watcher)
	local function unwrap(value)
		--: is(value, syntax.SyntaxReader)
		return SyntaxReader_originals[value] or value
	end
	--: is_function(unwrap, { syntax.SyntaxReader }, { syntax.SyntaxReader })
	local function wrap(value)
		--: is(value, syntax.SyntaxReader)
		local own_read = value.read
		local kept = {} --: is(kept, List(syntax.SyntaxReader))
		local function on() return kept[1] or value end
		local wrapped = {
			language_name = value.language_name,
			read = function(given, told)
			local given_noted = watching.content(keeps(watcher, "SyntaxReader.read")).note(given)
			return watching.called(function(own_told) return own_read(watching.content(keeps(watcher, "SyntaxReader.read")).unwrap(given), own_told) end, kinds.Syntax(watcher), watcher.began, function(result)
				local call = { does = "syntax.SyntaxReader.read", on = on(), given = given_noted, result = result } --: is(call, Call)
				return call
			end)(told)
		end,
		} --: is(wrapped, syntax.SyntaxReader)
		kept[1] = wrapped
		SyntaxReader_originals[wrapped] = value
		return wrapped
	end
	--: is_function(wrap, { syntax.SyntaxReader }, { syntax.SyntaxReader })
	return { wrap = wrap, unwrap = unwrap, note = function(value) return value end }
end
--: is_function(kinds.SyntaxReader, { Watcher }, { watching.Kind(syntax.SyntaxReader, syntax.SyntaxReader) })
function texts.SyntaxReader(value)
	--: is(value, syntax.SyntaxReader)
	return watching.fields("SyntaxReader", watching.field("language_name", watching.quoted(value.language_name)))
end
function walks.SyntaxReader(value, visitor)
	--: is(value, syntax.SyntaxReader)
	--: is(visitor, Visitor)
	local take = visitor.SyntaxReader
	if take then take(value) end
end

function M.SyntaxReader(value, watcher)
	--: is(value, syntax.SyntaxReader)
	--: is(watcher, Watcher)
	return kinds.SyntaxReader(watcher).wrap(value)
end
--: is_function(M.SyntaxReader, { syntax.SyntaxReader, Watcher }, { syntax.SyntaxReader })

function M.visit(call, visitor)
	--: is(call, Call)
	--: is(visitor, Visitor)
	walks.SyntaxReader(call.on, visitor)
end

function M.to_text(call)
	--: is(call, Call)
	return texts.SyntaxReader(call.on) .. ": read(" .. watching.content_text(call.given) .. ")" .. watching.result_text(texts.Syntax)(call.result)
end
--: is_function(M.to_text, { Call }, { String })

-- For the wrappers of interfaces that have these types in them.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
