-- From lua/language_models/model.lua. Made by lua/watching_from_annotations/write_wrappers.lua: don't change it here.
local model = require("language_models.model")
local results = require("results")
local call_observer = require("call_observer")

--: Place = OneOf("Picture.content", "Question.instructions", "Text.text")
--: Text = { discriminator = "text", text = call_observer.ObservedContent }
--: Picture = { discriminator = "picture", content_type = String, content = call_observer.ObservedContent }
--: MessagePart = OneOf(Text, Picture)
--: Message = { by = model.Speaker, parts = List(MessagePart) }
--: Question = { instructions = call_observer.ObservedContent, messages = List(Message), most_tokens = Optional(Number) }
--: Piece = OneOf(Text, model.End)
--: Model_ask = { does = "model.Model.ask", on = model.Model, given = Question, part = Number, result = Optional(results.Result(call_observer.ObservedListPage(Piece))) }
--: Models_list_models = { does = "model.Models.list_models", on = model.Models, result = Optional(results.Result(List(model.Model))) }
--: Call = OneOf(Model_ask, Models_list_models)
--: Watcher = { began = call_observer.CallStartedCallback(Call), keeps_content = Optional(Function({ Place }, { Boolean })) }
--: Visitor = { Model = Optional(Function({ model.Model }, {})), Models = Optional(Function({ model.Models }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- By wrapper, the original object, which unwrap() returns.
local Model_originals = weak_map() --: is(Model_originals, Map(model.Model, model.Model))
local Models_originals = weak_map() --: is(Models_originals, Map(model.Models, model.Models))

local function keeps(watcher, place)
	--: is(watcher, Watcher)
	--: is(place, Place)
	--: returns(Boolean)
	local keeps_content = watcher.keeps_content
	return keeps_content ~= nil and keeps_content(place)
end

function kinds.Text(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(model.Text, Text))
	local function create_observed_value(value)
		--: is(value, model.Text)
		--: returns(Text)
		local own = { discriminator = "text", text = call_observer.create_content_wrapper(keeps(watcher, "Text.text")).create_observed_value(value.text) } --: is(own, Text)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.Text(value)
	--: is(value, Text)
	--: returns(String)
	return call_observer.format_record("Text", call_observer.format_field("text", call_observer.text_from_content(value.text)))
end

function kinds.Picture(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(model.Picture, Picture))
	local function create_observed_value(value)
		--: is(value, model.Picture)
		--: returns(Picture)
		local own = { discriminator = "picture", content_type = value.content_type, content = call_observer.create_content_wrapper(keeps(watcher, "Picture.content")).create_observed_value(value.content) } --: is(own, Picture)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.Picture(value)
	--: is(value, Picture)
	--: returns(String)
	return call_observer.format_record("Picture", call_observer.format_field("content_type", call_observer.quote_text(value.content_type)) .. call_observer.format_field("content", call_observer.text_from_content(value.content)))
end

function kinds.Speaker(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(model.Speaker, model.Speaker))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Speaker(value)
	--: is(value, model.Speaker)
	--: returns(String)
	return call_observer.quote_text(value)
end

function kinds.MessagePart(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(model.MessagePart, MessagePart))
	local function create_observed_value(value)
		--: is(value, model.MessagePart)
		--: returns(MessagePart)
		if value.discriminator == "text" then return kinds.Text(watcher).create_observed_value(value)
		else return kinds.Picture(watcher).create_observed_value(value) end
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.MessagePart(value)
	--: is(value, MessagePart)
	--: returns(String)
		if value.discriminator == "text" then return texts.Text(value)
		else return texts.Picture(value) end
end

function kinds.Message(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(model.Message, Message))
	local function create_observed_value(value)
		--: is(value, model.Message)
		--: returns(Message)
		local own = { by = value.by, parts = call_observer.create_list_wrapper(kinds.MessagePart(watcher)).create_observed_value(value.parts) } --: is(own, Message)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.Message(value)
	--: is(value, Message)
	--: returns(String)
	return call_observer.format_record("Message", call_observer.format_field("by", texts.Speaker(value.by)) .. call_observer.format_field("parts", call_observer.create_list_formatter(texts.MessagePart)(value.parts)))
end

function kinds.Question(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(model.Question, Question))
	local function create_observed_value(value)
		--: is(value, model.Question)
		--: returns(Question)
		local own = { instructions = call_observer.create_content_wrapper(keeps(watcher, "Question.instructions")).create_observed_value(value.instructions), messages = call_observer.create_list_wrapper(kinds.Message(watcher)).create_observed_value(value.messages), most_tokens = value.most_tokens } --: is(own, Question)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.Question(value)
	--: is(value, Question)
	--: returns(String)
	return call_observer.format_record("Question", call_observer.format_field("instructions", call_observer.text_from_content(value.instructions)) .. call_observer.format_field("messages", call_observer.create_list_formatter(texts.Message)(value.messages)) .. call_observer.format_field("most_tokens", call_observer.create_optional_formatter(call_observer.text_from_number)(value.most_tokens)))
end

function kinds.Why(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(model.Why, model.Why))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Why(value)
	--: is(value, model.Why)
	--: returns(String)
	return call_observer.quote_text(value)
end

function kinds.End(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(model.End, model.End))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.End(value)
	--: is(value, model.End)
	--: returns(String)
	return call_observer.format_record("End", call_observer.format_field("why", texts.Why(value.why)))
end

function kinds.Piece(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(model.Piece, Piece))
	local function create_observed_value(value)
		--: is(value, model.Piece)
		--: returns(Piece)
		if value.discriminator == "text" then return kinds.Text(watcher).create_observed_value(value)
		else return kinds.End(watcher).create_observed_value(value) end
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.Piece(value)
	--: is(value, Piece)
	--: returns(String)
		if value.discriminator == "text" then return texts.Text(value)
		else return texts.End(value) end
end

function kinds.Model(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(model.Model, model.Model))
	local function unwrap(value)
		--: is(value, model.Model)
		--: returns(model.Model)
		return Model_originals[value] or value
	end
	local function wrap(value)
		--: is(value, model.Model)
		--: returns(model.Model)
		local own_ask = value.ask
		local kept = {} --: is(kept, List(model.Model))
		local function on() return kept[1] or value end
		local wrapped = {
			name = value.name,
			ask = function(given, told)
			local given_noted = kinds.Question(watcher).create_observed_value(given)
			return call_observer.wrap_list_function(function(own_told) return own_ask(kinds.Question(watcher).unwrap(given), own_told) end, kinds.Piece(watcher), watcher.began, function(part, result)
				local call = { does = "model.Model.ask", on = on(), given = given_noted, part = part, result = result } --: is(call, Model_ask)
				return call
			end, 1)(told)
		end,
		} --: is(wrapped, model.Model)
		kept[1] = wrapped
		Model_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.Model(value)
	--: is(value, model.Model)
	--: returns(String)
	return call_observer.format_record("Model", call_observer.format_field("name", call_observer.quote_text(value.name)))
end
function walks.Model(value, visitor)
	--: is(value, model.Model)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.Model
	if take then take(value) end
end

function kinds.Models(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(model.Models, model.Models))
	local function unwrap(value)
		--: is(value, model.Models)
		--: returns(model.Models)
		return Models_originals[value] or value
	end
	local function wrap(value)
		--: is(value, model.Models)
		--: returns(model.Models)
		local own_list_models = value.list_models
		local kept = {} --: is(kept, List(model.Models))
		local function on() return kept[1] or value end
		local wrapped = {
			list_models = call_observer.wrap_async_function(own_list_models, call_observer.create_list_wrapper(kinds.Model(watcher)), watcher.began, function(result)
				local call = { does = "model.Models.list_models", on = on(), result = result } --: is(call, Models_list_models)
				return call
			end),
		} --: is(wrapped, model.Models)
		kept[1] = wrapped
		Models_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.Models(_)
	--: is(_, model.Models)
	--: returns(String)
	return "Models"
end
function walks.Models(value, visitor)
	--: is(value, model.Models)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.Models
	if take then take(value) end
end

function kinds.Answer(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(model.Answer, model.Answer))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Answer(value)
	--: is(value, model.Answer)
	--: returns(String)
	return call_observer.format_record("Answer", call_observer.format_field("text", call_observer.quote_text(value.text)) .. call_observer.format_field("why", texts.Why(value.why)))
end

function M.Model(value, watcher)
	--: is(value, model.Model)
	--: is(watcher, Watcher)
	--: returns(model.Model)
	return kinds.Model(watcher).wrap(value)
end

function M.Models(value, watcher)
	--: is(value, model.Models)
	--: is(watcher, Watcher)
	--: returns(model.Models)
	return kinds.Models(watcher).wrap(value)
end

function M.visit(call, visitor)
	--: is(call, Call)
	--: is(visitor, Visitor)
	--: returns()
	if call.does == "model.Model.ask" then
		walks.Model(call.on, visitor)
	else
		walks.Models(call.on, visitor)
		call_observer.walk_result(call_observer.walk_list(walks.Model))(call.result, visitor)
	end
end

function M.to_text(call)
	--: is(call, Call)
	--: returns(String)
	if call.does == "model.Model.ask" then
		return texts.Model(call.on) .. ": ask(" .. texts.Question(call.given) .. ", part " .. call.part .. ")" .. call_observer.create_result_formatter(call_observer.create_list_page_formatter(texts.Piece))(call.result)
	else
		return texts.Models(call.on) .. ": list_models()" .. call_observer.create_result_formatter(call_observer.create_list_formatter(texts.Model))(call.result)
	end
end

-- For the wrapper modules of interfaces that use these types.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
