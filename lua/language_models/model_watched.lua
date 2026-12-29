-- From lua/language_models/model.lua. Made by lua/watching_from_annotations/write.lua: don't change it here.
local model = require("language_models.model")
local results = require("results")
local watching = require("watching")

--: Place = OneOf("Picture.content", "Question.instructions", "Text.text")
--: Text = { is = "text", text = watching.Content }
--: Picture = { is = "picture", content_type = String, content = watching.Content }
--: MessagePart = OneOf(Text, Picture)
--: Message = { by = model.Speaker, parts = List(MessagePart) }
--: Question = { instructions = watching.Content, messages = List(Message), most_tokens = Optional(Number) }
--: Piece = OneOf(Text, model.End)
--: Model_ask = { does = "model.Model.ask", on = model.Model, given = Question, part = Number, result = Optional(results.Result(watching.SomeOf(Piece))) }
--: Models_list_models = { does = "model.Models.list_models", on = model.Models, result = Optional(results.Result(List(model.Model))) }
--: Call = OneOf(Model_ask, Models_list_models)
--: Watcher = { began = watching.Began(Call), keeps_content = Optional(Function({ Place }, { Boolean })) }
--: Visitor = { Model = Optional(Function({ model.Model }, {})), Models = Optional(Function({ model.Models }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- What each wrapped one was, for when it's given back.
local Model_originals = weak_map() --: is(Model_originals, Map(model.Model, model.Model))
local Models_originals = weak_map() --: is(Models_originals, Map(model.Models, model.Models))

local function keeps(watcher, place)
	--: is(watcher, Watcher)
	--: is(place, Place)
	local keeps_content = watcher.keeps_content
	return keeps_content ~= nil and keeps_content(place)
end

function kinds.Text(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, model.Text)
		local own = { is = "text", text = watching.content(keeps(watcher, "Text.text")).note(value.text) } --: is(own, Text)
		return own
	end
	--: is_function(note, { model.Text }, { Text })
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
--: is_function(kinds.Text, { Watcher }, { watching.Kind(model.Text, Text) })
function texts.Text(value)
	--: is(value, Text)
	return watching.fields("Text", watching.field("text", watching.content_text(value.text)))
end

function kinds.Picture(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, model.Picture)
		local own = { is = "picture", content_type = value.content_type, content = watching.content(keeps(watcher, "Picture.content")).note(value.content) } --: is(own, Picture)
		return own
	end
	--: is_function(note, { model.Picture }, { Picture })
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
--: is_function(kinds.Picture, { Watcher }, { watching.Kind(model.Picture, Picture) })
function texts.Picture(value)
	--: is(value, Picture)
	return watching.fields("Picture", watching.field("content_type", watching.quoted(value.content_type)) .. watching.field("content", watching.content_text(value.content)))
end

function kinds.Speaker(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.Speaker, { Watcher }, { watching.Kind(model.Speaker, model.Speaker) })
function texts.Speaker(value)
	--: is(value, model.Speaker)
	return watching.quoted(value)
end

function kinds.MessagePart(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, model.MessagePart)
		if value.is == "text" then return kinds.Text(watcher).note(value)
		else return kinds.Picture(watcher).note(value) end
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
--: is_function(kinds.MessagePart, { Watcher }, { watching.Kind(model.MessagePart, MessagePart) })
function texts.MessagePart(value)
	--: is(value, MessagePart)
		if value.is == "text" then return texts.Text(value)
		else return texts.Picture(value) end
end

function kinds.Message(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, model.Message)
		local own = { by = value.by, parts = watching.list(kinds.MessagePart(watcher)).note(value.parts) } --: is(own, Message)
		return own
	end
	--: is_function(note, { model.Message }, { Message })
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
--: is_function(kinds.Message, { Watcher }, { watching.Kind(model.Message, Message) })
function texts.Message(value)
	--: is(value, Message)
	return watching.fields("Message", watching.field("by", texts.Speaker(value.by)) .. watching.field("parts", watching.list_text(texts.MessagePart)(value.parts)))
end

function kinds.Question(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, model.Question)
		local own = { instructions = watching.content(keeps(watcher, "Question.instructions")).note(value.instructions), messages = watching.list(kinds.Message(watcher)).note(value.messages), most_tokens = value.most_tokens } --: is(own, Question)
		return own
	end
	--: is_function(note, { model.Question }, { Question })
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
--: is_function(kinds.Question, { Watcher }, { watching.Kind(model.Question, Question) })
function texts.Question(value)
	--: is(value, Question)
	return watching.fields("Question", watching.field("instructions", watching.content_text(value.instructions)) .. watching.field("messages", watching.list_text(texts.Message)(value.messages)) .. watching.field("most_tokens", watching.optional_text(watching.number_text)(value.most_tokens)))
end

function kinds.Why(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.Why, { Watcher }, { watching.Kind(model.Why, model.Why) })
function texts.Why(value)
	--: is(value, model.Why)
	return watching.quoted(value)
end

function kinds.End(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.End, { Watcher }, { watching.Kind(model.End, model.End) })
function texts.End(value)
	--: is(value, model.End)
	return watching.fields("End", watching.field("why", texts.Why(value.why)))
end

function kinds.Piece(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, model.Piece)
		if value.is == "text" then return kinds.Text(watcher).note(value)
		else return kinds.End(watcher).note(value) end
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
--: is_function(kinds.Piece, { Watcher }, { watching.Kind(model.Piece, Piece) })
function texts.Piece(value)
	--: is(value, Piece)
		if value.is == "text" then return texts.Text(value)
		else return texts.End(value) end
end

function kinds.Model(watcher)
	--: is(watcher, Watcher)
	local function unwrap(value)
		--: is(value, model.Model)
		return Model_originals[value] or value
	end
	--: is_function(unwrap, { model.Model }, { model.Model })
	local function wrap(value)
		--: is(value, model.Model)
		local own_ask = value.ask
		local kept = {} --: is(kept, List(model.Model))
		local function on() return kept[1] or value end
		local wrapped = {
			name = value.name,
			ask = function(given, told)
			local given_noted = kinds.Question(watcher).note(given)
			return watching.listed(function(own_told) return own_ask(kinds.Question(watcher).unwrap(given), own_told) end, kinds.Piece(watcher), watcher.began, function(part, result)
				local call = { does = "model.Model.ask", on = on(), given = given_noted, part = part, result = result } --: is(call, Model_ask)
				return call
			end, 1)(told)
		end,
		} --: is(wrapped, model.Model)
		kept[1] = wrapped
		Model_originals[wrapped] = value
		return wrapped
	end
	--: is_function(wrap, { model.Model }, { model.Model })
	return { wrap = wrap, unwrap = unwrap, note = function(value) return value end }
end
--: is_function(kinds.Model, { Watcher }, { watching.Kind(model.Model, model.Model) })
function texts.Model(value)
	--: is(value, model.Model)
	return watching.fields("Model", watching.field("name", watching.quoted(value.name)))
end
function walks.Model(value, visitor)
	--: is(value, model.Model)
	--: is(visitor, Visitor)
	local take = visitor.Model
	if take then take(value) end
end

function kinds.Models(watcher)
	--: is(watcher, Watcher)
	local function unwrap(value)
		--: is(value, model.Models)
		return Models_originals[value] or value
	end
	--: is_function(unwrap, { model.Models }, { model.Models })
	local function wrap(value)
		--: is(value, model.Models)
		local own_list_models = value.list_models
		local kept = {} --: is(kept, List(model.Models))
		local function on() return kept[1] or value end
		local wrapped = {
			list_models = watching.called(own_list_models, watching.list(kinds.Model(watcher)), watcher.began, function(result)
				local call = { does = "model.Models.list_models", on = on(), result = result } --: is(call, Models_list_models)
				return call
			end),
		} --: is(wrapped, model.Models)
		kept[1] = wrapped
		Models_originals[wrapped] = value
		return wrapped
	end
	--: is_function(wrap, { model.Models }, { model.Models })
	return { wrap = wrap, unwrap = unwrap, note = function(value) return value end }
end
--: is_function(kinds.Models, { Watcher }, { watching.Kind(model.Models, model.Models) })
function texts.Models(_)
	--: is(_, model.Models)
	return "Models"
end
function walks.Models(value, visitor)
	--: is(value, model.Models)
	--: is(visitor, Visitor)
	local take = visitor.Models
	if take then take(value) end
end

function kinds.Answer(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.Answer, { Watcher }, { watching.Kind(model.Answer, model.Answer) })
function texts.Answer(value)
	--: is(value, model.Answer)
	return watching.fields("Answer", watching.field("text", watching.quoted(value.text)) .. watching.field("why", texts.Why(value.why)))
end

function M.Model(value, watcher)
	--: is(value, model.Model)
	--: is(watcher, Watcher)
	return kinds.Model(watcher).wrap(value)
end
--: is_function(M.Model, { model.Model, Watcher }, { model.Model })

function M.Models(value, watcher)
	--: is(value, model.Models)
	--: is(watcher, Watcher)
	return kinds.Models(watcher).wrap(value)
end
--: is_function(M.Models, { model.Models, Watcher }, { model.Models })

function M.visit(call, visitor)
	--: is(call, Call)
	--: is(visitor, Visitor)
	if call.does == "model.Model.ask" then
		walks.Model(call.on, visitor)
	else
		walks.Models(call.on, visitor)
		watching.walk_result(watching.walk_list(walks.Model))(call.result, visitor)
	end
end

function M.to_text(call)
	--: is(call, Call)
	if call.does == "model.Model.ask" then
		return texts.Model(call.on) .. ": ask(" .. texts.Question(call.given) .. ", part " .. call.part .. ")" .. watching.result_text(watching.some_text(texts.Piece))(call.result)
	else
		return texts.Models(call.on) .. ": list_models()" .. watching.result_text(watching.list_text(texts.Model))(call.result)
	end
end
--: is_function(M.to_text, { Call }, { String })

-- For the wrappers of interfaces that have these types in them.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
