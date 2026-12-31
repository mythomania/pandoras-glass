-- From lua/documents/syntax.lua. Made by lua/watching_from_annotations/write_wrappers.lua: don't change it here.
local syntax = require("documents.syntax")
local results = require("results")
local call_observer = require("call_observer")

--: Place = OneOf("MarkupSyntaxError.message", "SyntaxNode.name", "SyntaxReader.parse")
--: SyntaxNode = { node_type = syntax.SyntaxNodeType, grammar_name = String, start_byte = Number, end_byte = Number, name = Optional(call_observer.ObservedContent), has_error = Boolean, child_nodes = List(SyntaxNode) }
--: MarkupSyntaxError = { start_byte = Number, end_byte = Number, message = call_observer.ObservedContent }
--: SyntaxTree = { root_node = SyntaxNode, syntax_errors = List(MarkupSyntaxError) }
--: Call = { does = "syntax.SyntaxReader.parse", on = syntax.SyntaxReader, given = call_observer.ObservedContent, result = Optional(results.Result(SyntaxTree)) }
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

function kinds.SyntaxNodeType(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(syntax.SyntaxNodeType, syntax.SyntaxNodeType))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.SyntaxNodeType(value)
	--: is(value, syntax.SyntaxNodeType)
	--: returns(String)
	return call_observer.quote_text(value)
end

function kinds.SyntaxNode(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(syntax.SyntaxNode, SyntaxNode))
	local function create_observed_value(value)
		--: is(value, syntax.SyntaxNode)
		--: returns(SyntaxNode)
		local own = { node_type = value.node_type, grammar_name = value.grammar_name, start_byte = value.start_byte, end_byte = value.end_byte, name = call_observer.create_optional_wrapper(call_observer.create_content_wrapper(keeps(watcher, "SyntaxNode.name"))).create_observed_value(value.name), has_error = value.has_error, child_nodes = call_observer.create_list_wrapper(kinds.SyntaxNode(watcher)).create_observed_value(value.child_nodes) } --: is(own, SyntaxNode)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.SyntaxNode(value)
	--: is(value, SyntaxNode)
	--: returns(String)
	return call_observer.format_record("SyntaxNode", call_observer.format_field("node_type", texts.SyntaxNodeType(value.node_type)) .. call_observer.format_field("grammar_name", call_observer.quote_text(value.grammar_name)) .. call_observer.format_field("start_byte", call_observer.text_from_number(value.start_byte)) .. call_observer.format_field("end_byte", call_observer.text_from_number(value.end_byte)) .. call_observer.format_field("name", call_observer.create_optional_formatter(call_observer.text_from_content)(value.name)) .. call_observer.format_field("has_error", call_observer.text_from_boolean(value.has_error)) .. call_observer.format_field("child_nodes", call_observer.create_list_formatter(texts.SyntaxNode)(value.child_nodes)))
end

function kinds.MarkupSyntaxError(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(syntax.MarkupSyntaxError, MarkupSyntaxError))
	local function create_observed_value(value)
		--: is(value, syntax.MarkupSyntaxError)
		--: returns(MarkupSyntaxError)
		local own = { start_byte = value.start_byte, end_byte = value.end_byte, message = call_observer.create_content_wrapper(keeps(watcher, "MarkupSyntaxError.message")).create_observed_value(value.message) } --: is(own, MarkupSyntaxError)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.MarkupSyntaxError(value)
	--: is(value, MarkupSyntaxError)
	--: returns(String)
	return call_observer.format_record("MarkupSyntaxError", call_observer.format_field("start_byte", call_observer.text_from_number(value.start_byte)) .. call_observer.format_field("end_byte", call_observer.text_from_number(value.end_byte)) .. call_observer.format_field("message", call_observer.text_from_content(value.message)))
end

function kinds.SyntaxTree(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(syntax.SyntaxTree, SyntaxTree))
	local function create_observed_value(value)
		--: is(value, syntax.SyntaxTree)
		--: returns(SyntaxTree)
		local own = { root_node = kinds.SyntaxNode(watcher).create_observed_value(value.root_node), syntax_errors = call_observer.create_list_wrapper(kinds.MarkupSyntaxError(watcher)).create_observed_value(value.syntax_errors) } --: is(own, SyntaxTree)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.SyntaxTree(value)
	--: is(value, SyntaxTree)
	--: returns(String)
	return call_observer.format_record("SyntaxTree", call_observer.format_field("root_node", texts.SyntaxNode(value.root_node)) .. call_observer.format_field("syntax_errors", call_observer.create_list_formatter(texts.MarkupSyntaxError)(value.syntax_errors)))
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
		local own_parse = value.parse
		local kept = {} --: is(kept, List(syntax.SyntaxReader))
		local function on() return kept[1] or value end
		local wrapped = {
			language_name = value.language_name,
			parse = function(given, told)
			local given_noted = call_observer.create_content_wrapper(keeps(watcher, "SyntaxReader.parse")).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_parse(call_observer.create_content_wrapper(keeps(watcher, "SyntaxReader.parse")).unwrap(given), own_told) end, kinds.SyntaxTree(watcher), watcher.began, function(result)
				local call = { does = "syntax.SyntaxReader.parse", on = on(), given = given_noted, result = result } --: is(call, Call)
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
	return texts.SyntaxReader(call.on) .. ": parse(" .. call_observer.text_from_content(call.given) .. ")" .. call_observer.create_result_formatter(texts.SyntaxTree)(call.result)
end

-- For the wrapper modules of interfaces that use these types.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
