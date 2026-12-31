-- From lua/documents/syntax.lua. Made by lua/watching_from_annotations/write_wrappers.lua: don't change it here.
local syntax = require("documents.syntax")
local results = require("results")
local call_observer = require("call_observer")

--: Place = OneOf("Node.name", "Problem.message", "SyntaxReader.read")
--: Node = { node_type = syntax.What, called = String, from_byte = Number, to_byte = Number, name = Optional(call_observer.ObservedContent), is_wrong = Boolean, nodes = List(Node) }
--: Problem = { from_byte = Number, to_byte = Number, message = call_observer.ObservedContent }
--: Syntax = { tree = Node, problems = List(Problem) }
--: Call = { does = "syntax.SyntaxReader.read", on = syntax.SyntaxReader, given = call_observer.ObservedContent, result = Optional(results.Result(Syntax)) }
--: Watcher = { began = call_observer.CallStartedCallback(Call), keeps_content = Optional(Function({ Place }, { Boolean })) }
--: Visitor = { SyntaxReader = Optional(Function({ syntax.SyntaxReader }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- By wrapper, the original object, which unwrap() returns.
local SyntaxReader_originals = weak_map() --: is(SyntaxReader_originals, Map(syntax.SyntaxReader, syntax.SyntaxReader))

local function keeps(watcher, place)
	--: is(watcher, Watcher)
	--: is(place, Place)
	--: returns(Boolean)
	local keeps_content = watcher.keeps_content
	return keeps_content ~= nil and keeps_content(place)
end

function kinds.What(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(syntax.What, syntax.What))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.What(value)
	--: is(value, syntax.What)
	--: returns(String)
	return call_observer.quote_text(value)
end

function kinds.Node(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(syntax.Node, Node))
	local function create_observed_value(value)
		--: is(value, syntax.Node)
		--: returns(Node)
		local own = { node_type = value.node_type, called = value.called, from_byte = value.from_byte, to_byte = value.to_byte, name = call_observer.create_optional_wrapper(call_observer.create_content_wrapper(keeps(watcher, "Node.name"))).create_observed_value(value.name), is_wrong = value.is_wrong, nodes = call_observer.create_list_wrapper(kinds.Node(watcher)).create_observed_value(value.nodes) } --: is(own, Node)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.Node(value)
	--: is(value, Node)
	--: returns(String)
	return call_observer.format_record("Node", call_observer.format_field("node_type", texts.What(value.node_type)) .. call_observer.format_field("called", call_observer.quote_text(value.called)) .. call_observer.format_field("from_byte", call_observer.text_from_number(value.from_byte)) .. call_observer.format_field("to_byte", call_observer.text_from_number(value.to_byte)) .. call_observer.format_field("name", call_observer.create_optional_formatter(call_observer.text_from_content)(value.name)) .. call_observer.format_field("is_wrong", call_observer.text_from_boolean(value.is_wrong)) .. call_observer.format_field("nodes", call_observer.create_list_formatter(texts.Node)(value.nodes)))
end

function kinds.Problem(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(syntax.Problem, Problem))
	local function create_observed_value(value)
		--: is(value, syntax.Problem)
		--: returns(Problem)
		local own = { from_byte = value.from_byte, to_byte = value.to_byte, message = call_observer.create_content_wrapper(keeps(watcher, "Problem.message")).create_observed_value(value.message) } --: is(own, Problem)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.Problem(value)
	--: is(value, Problem)
	--: returns(String)
	return call_observer.format_record("Problem", call_observer.format_field("from_byte", call_observer.text_from_number(value.from_byte)) .. call_observer.format_field("to_byte", call_observer.text_from_number(value.to_byte)) .. call_observer.format_field("message", call_observer.text_from_content(value.message)))
end

function kinds.Syntax(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(syntax.Syntax, Syntax))
	local function create_observed_value(value)
		--: is(value, syntax.Syntax)
		--: returns(Syntax)
		local own = { tree = kinds.Node(watcher).create_observed_value(value.tree), problems = call_observer.create_list_wrapper(kinds.Problem(watcher)).create_observed_value(value.problems) } --: is(own, Syntax)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.Syntax(value)
	--: is(value, Syntax)
	--: returns(String)
	return call_observer.format_record("Syntax", call_observer.format_field("tree", texts.Node(value.tree)) .. call_observer.format_field("problems", call_observer.create_list_formatter(texts.Problem)(value.problems)))
end

function kinds.SyntaxReader(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(syntax.SyntaxReader, syntax.SyntaxReader))
	local function unwrap(value)
		--: is(value, syntax.SyntaxReader)
		--: returns(syntax.SyntaxReader)
		return SyntaxReader_originals[value] or value
	end
	local function wrap(value)
		--: is(value, syntax.SyntaxReader)
		--: returns(syntax.SyntaxReader)
		local own_read = value.read
		local kept = {} --: is(kept, List(syntax.SyntaxReader))
		local function on() return kept[1] or value end
		local wrapped = {
			language_name = value.language_name,
			read = function(given, told)
			local given_noted = call_observer.create_content_wrapper(keeps(watcher, "SyntaxReader.read")).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_read(call_observer.create_content_wrapper(keeps(watcher, "SyntaxReader.read")).unwrap(given), own_told) end, kinds.Syntax(watcher), watcher.began, function(result)
				local call = { does = "syntax.SyntaxReader.read", on = on(), given = given_noted, result = result } --: is(call, Call)
				return call
			end)(told)
		end,
		} --: is(wrapped, syntax.SyntaxReader)
		kept[1] = wrapped
		SyntaxReader_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.SyntaxReader(value)
	--: is(value, syntax.SyntaxReader)
	--: returns(String)
	return call_observer.format_record("SyntaxReader", call_observer.format_field("language_name", call_observer.quote_text(value.language_name)))
end
function walks.SyntaxReader(value, visitor)
	--: is(value, syntax.SyntaxReader)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.SyntaxReader
	if take then take(value) end
end

function M.SyntaxReader(value, watcher)
	--: is(value, syntax.SyntaxReader)
	--: is(watcher, Watcher)
	--: returns(syntax.SyntaxReader)
	return kinds.SyntaxReader(watcher).wrap(value)
end

function M.visit(call, visitor)
	--: is(call, Call)
	--: is(visitor, Visitor)
	--: returns()
	walks.SyntaxReader(call.on, visitor)
end

function M.to_text(call)
	--: is(call, Call)
	--: returns(String)
	return texts.SyntaxReader(call.on) .. ": read(" .. call_observer.text_from_content(call.given) .. ")" .. call_observer.create_result_formatter(texts.Syntax)(call.result)
end

-- For the wrapper modules of interfaces that use these types.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
