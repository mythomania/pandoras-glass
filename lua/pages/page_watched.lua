-- From lua/pages/page.lua. Made by lua/watching_from_annotations/write.lua: don't change it here.
local page = require("pages.page")
local results = require("results")
local watching = require("watching")
local facts = require("pages.facts")
local facts_watched = require("pages.facts_watched")

--: Place = OneOf("Answer.values", "Page.text")
--: Answer = { field = page.Field, values = List(watching.Content) }
--: Page = { address = String, title = String, language = String, text = watching.Content, links = List(page.Link), forms = List(page.Form), feeds = List(page.Feed), facts = List(facts.Fact) }
--: Link_open = { does = "page.Link.open", on = page.Link, result = Optional(results.Result(Page)) }
--: Form_send = { does = "page.Form.send", on = page.Form, given = List(Answer), result = Optional(results.Result(Page)) }
--: Web_open = { does = "page.Web.open", on = page.Web, given = String, result = Optional(results.Result(Page)) }
--: Call = OneOf(Link_open, Form_send, Web_open)
--: Watcher = { began = watching.Began(Call), keeps_content = Optional(Function({ Place }, { Boolean })) }
--: Visitor = { Link = Optional(Function({ page.Link }, {})), Form = Optional(Function({ page.Form }, {})), Web = Optional(Function({ page.Web }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- What each wrapped one was, for when it's given back.
local Link_originals = weak_map() --: is(Link_originals, Map(page.Link, page.Link))
local Form_originals = weak_map() --: is(Form_originals, Map(page.Form, page.Form))
local Web_originals = weak_map() --: is(Web_originals, Map(page.Web, page.Web))

local function keeps(watcher, place)
	--: is(watcher, Watcher)
	--: is(place, Place)
	local keeps_content = watcher.keeps_content
	return keeps_content ~= nil and keeps_content(place)
end

local function facts_watcher(watcher)
	--: is(watcher, Watcher)
	return {  }
end
--: is_function(facts_watcher, { Watcher }, { facts_watched.Watcher })
local function kind_facts_Fact(watcher)
	--: is(watcher, Watcher)
	return facts_watched.kinds.Fact(facts_watcher(watcher))
end

function kinds.Link(watcher)
	--: is(watcher, Watcher)
	local function unwrap(value)
		--: is(value, page.Link)
		return Link_originals[value] or value
	end
	--: is_function(unwrap, { page.Link }, { page.Link })
	local function wrap(value)
		--: is(value, page.Link)
		local own_open = value.open
		local kept = {} --: is(kept, List(page.Link))
		local function on() return kept[1] or value end
		local wrapped = {
			text = value.text,
			address = value.address,
			relation = value.relation,
			open = watching.called(own_open, kinds.Page(watcher), watcher.began, function(result)
				local call = { does = "page.Link.open", on = on(), result = result } --: is(call, Link_open)
				return call
			end),
		} --: is(wrapped, page.Link)
		kept[1] = wrapped
		Link_originals[wrapped] = value
		return wrapped
	end
	--: is_function(wrap, { page.Link }, { page.Link })
	return { wrap = wrap, unwrap = unwrap, note = function(value) return value end }
end
--: is_function(kinds.Link, { Watcher }, { watching.Kind(page.Link, page.Link) })
function texts.Link(value)
	--: is(value, page.Link)
	return watching.fields("Link", watching.field("text", watching.quoted(value.text)) .. watching.field("address", watching.quoted(value.address)) .. watching.field("relation", watching.quoted(value.relation)))
end
function walks.Link(value, visitor)
	--: is(value, page.Link)
	--: is(visitor, Visitor)
	local take = visitor.Link
	if take then take(value) end
end

function kinds.Choice(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.Choice, { Watcher }, { watching.Kind(page.Choice, page.Choice) })
function texts.Choice(value)
	--: is(value, page.Choice)
	return watching.fields("Choice", watching.field("text", watching.quoted(value.text)) .. watching.field("value", watching.quoted(value.value)))
end

function kinds.FieldType(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.FieldType, { Watcher }, { watching.Kind(page.FieldType, page.FieldType) })
function texts.FieldType(value)
	--: is(value, page.FieldType)
	return watching.quoted(value)
end

function kinds.Field(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.Field, { Watcher }, { watching.Kind(page.Field, page.Field) })
function texts.Field(value)
	--: is(value, page.Field)
	return watching.fields("Field", watching.field("is", texts.FieldType(value.is)) .. watching.field("name", watching.quoted(value.name)) .. watching.field("label", watching.quoted(value.label)) .. watching.field("value", watching.quoted(value.value)) .. watching.field("choices", watching.list_text(texts.Choice)(value.choices)) .. watching.field("can_be_several", watching.boolean_text(value.can_be_several)) .. watching.field("is_required", watching.boolean_text(value.is_required)) .. watching.field("is_chosen", watching.boolean_text(value.is_chosen)))
end

function kinds.Answer(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, page.Answer)
		local own = { field = value.field, values = watching.list(watching.content(keeps(watcher, "Answer.values"))).note(value.values) } --: is(own, Answer)
		return own
	end
	--: is_function(note, { page.Answer }, { Answer })
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
--: is_function(kinds.Answer, { Watcher }, { watching.Kind(page.Answer, Answer) })
function texts.Answer(value)
	--: is(value, Answer)
	return watching.fields("Answer", watching.field("field", texts.Field(value.field)) .. watching.field("values", watching.list_text(watching.content_text)(value.values)))
end

function kinds.Form(watcher)
	--: is(watcher, Watcher)
	local function unwrap(value)
		--: is(value, page.Form)
		return Form_originals[value] or value
	end
	--: is_function(unwrap, { page.Form }, { page.Form })
	local function wrap(value)
		--: is(value, page.Form)
		local own_send = value.send
		local kept = {} --: is(kept, List(page.Form))
		local function on() return kept[1] or value end
		local wrapped = {
			name = value.name,
			fields = value.fields,
			button = value.button,
			send = function(given, told)
			local given_noted = watching.list(kinds.Answer(watcher)).note(given)
			return watching.called(function(own_told) return own_send(watching.list(kinds.Answer(watcher)).unwrap(given), own_told) end, kinds.Page(watcher), watcher.began, function(result)
				local call = { does = "page.Form.send", on = on(), given = given_noted, result = result } --: is(call, Form_send)
				return call
			end)(told)
		end,
		} --: is(wrapped, page.Form)
		kept[1] = wrapped
		Form_originals[wrapped] = value
		return wrapped
	end
	--: is_function(wrap, { page.Form }, { page.Form })
	return { wrap = wrap, unwrap = unwrap, note = function(value) return value end }
end
--: is_function(kinds.Form, { Watcher }, { watching.Kind(page.Form, page.Form) })
function texts.Form(value)
	--: is(value, page.Form)
	return watching.fields("Form", watching.field("name", watching.quoted(value.name)) .. watching.field("fields", watching.list_text(texts.Field)(value.fields)) .. watching.field("button", watching.quoted(value.button)))
end
function walks.Form(value, visitor)
	--: is(value, page.Form)
	--: is(visitor, Visitor)
	local take = visitor.Form
	if take then take(value) end
end

function kinds.Feed(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.Feed, { Watcher }, { watching.Kind(page.Feed, page.Feed) })
function texts.Feed(value)
	--: is(value, page.Feed)
	return watching.fields("Feed", watching.field("title", watching.quoted(value.title)) .. watching.field("address", watching.quoted(value.address)))
end

function kinds.Page(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, page.Page)
		local own = { address = value.address, title = value.title, language = value.language, text = watching.content(keeps(watcher, "Page.text")).note(value.text), links = value.links, forms = value.forms, feeds = value.feeds, facts = value.facts } --: is(own, Page)
		return own
	end
	--: is_function(note, { page.Page }, { Page })
	local function unwrap(value)
		--: is(value, page.Page)
		return { address = value.address, title = value.title, language = value.language, text = value.text, links = watching.list(kinds.Link(watcher)).unwrap(value.links), forms = watching.list(kinds.Form(watcher)).unwrap(value.forms), feeds = value.feeds, facts = value.facts }
	end
	--: is_function(unwrap, { page.Page }, { page.Page })
	local function wrap(value)
		--: is(value, page.Page)
		return {
			address = value.address,
			title = value.title,
			language = value.language,
			text = value.text,
			links = watching.list(kinds.Link(watcher)).wrap(value.links),
			forms = watching.list(kinds.Form(watcher)).wrap(value.forms),
			feeds = value.feeds,
			facts = value.facts,
		}
	end
	--: is_function(wrap, { page.Page }, { page.Page })
	return { wrap = wrap, unwrap = unwrap, note = note }
end
--: is_function(kinds.Page, { Watcher }, { watching.Kind(page.Page, Page) })
function texts.Page(value)
	--: is(value, Page)
	return watching.fields("Page", watching.field("address", watching.quoted(value.address)) .. watching.field("title", watching.quoted(value.title)) .. watching.field("language", watching.quoted(value.language)) .. watching.field("text", watching.content_text(value.text)) .. watching.field("links", watching.list_text(texts.Link)(value.links)) .. watching.field("forms", watching.list_text(texts.Form)(value.forms)) .. watching.field("feeds", watching.list_text(texts.Feed)(value.feeds)) .. watching.field("facts", watching.list_text(facts_watched.texts.Fact)(value.facts)))
end
function walks.Page(value, visitor)
	--: is(value, Page)
	--: is(visitor, Visitor)
	watching.walk_list(walks.Link)(value.links, visitor)
	watching.walk_list(walks.Form)(value.forms, visitor)
end

function kinds.Web(watcher)
	--: is(watcher, Watcher)
	local function unwrap(value)
		--: is(value, page.Web)
		return Web_originals[value] or value
	end
	--: is_function(unwrap, { page.Web }, { page.Web })
	local function wrap(value)
		--: is(value, page.Web)
		local own_open = value.open
		local kept = {} --: is(kept, List(page.Web))
		local function on() return kept[1] or value end
		local wrapped = {
			open = function(given, told)
			local given_noted = watching.text.note(given)
			return watching.called(function(own_told) return own_open(watching.text.unwrap(given), own_told) end, kinds.Page(watcher), watcher.began, function(result)
				local call = { does = "page.Web.open", on = on(), given = given_noted, result = result } --: is(call, Web_open)
				return call
			end)(told)
		end,
		} --: is(wrapped, page.Web)
		kept[1] = wrapped
		Web_originals[wrapped] = value
		return wrapped
	end
	--: is_function(wrap, { page.Web }, { page.Web })
	return { wrap = wrap, unwrap = unwrap, note = function(value) return value end }
end
--: is_function(kinds.Web, { Watcher }, { watching.Kind(page.Web, page.Web) })
function texts.Web(_)
	--: is(_, page.Web)
	return "Web"
end
function walks.Web(value, visitor)
	--: is(value, page.Web)
	--: is(visitor, Visitor)
	local take = visitor.Web
	if take then take(value) end
end

function M.Link(value, watcher)
	--: is(value, page.Link)
	--: is(watcher, Watcher)
	return kinds.Link(watcher).wrap(value)
end
--: is_function(M.Link, { page.Link, Watcher }, { page.Link })

function M.Form(value, watcher)
	--: is(value, page.Form)
	--: is(watcher, Watcher)
	return kinds.Form(watcher).wrap(value)
end
--: is_function(M.Form, { page.Form, Watcher }, { page.Form })

function M.Web(value, watcher)
	--: is(value, page.Web)
	--: is(watcher, Watcher)
	return kinds.Web(watcher).wrap(value)
end
--: is_function(M.Web, { page.Web, Watcher }, { page.Web })

function M.visit(call, visitor)
	--: is(call, Call)
	--: is(visitor, Visitor)
	if call.does == "page.Link.open" then
		walks.Link(call.on, visitor)
		watching.walk_result(walks.Page)(call.result, visitor)
	elseif call.does == "page.Form.send" then
		walks.Form(call.on, visitor)
		watching.walk_result(walks.Page)(call.result, visitor)
	else
		walks.Web(call.on, visitor)
		watching.walk_result(walks.Page)(call.result, visitor)
	end
end

function M.to_text(call)
	--: is(call, Call)
	if call.does == "page.Link.open" then
		return texts.Link(call.on) .. ": open()" .. watching.result_text(texts.Page)(call.result)
	elseif call.does == "page.Form.send" then
		return texts.Form(call.on) .. ": send(" .. watching.list_text(texts.Answer)(call.given) .. ")" .. watching.result_text(texts.Page)(call.result)
	else
		return texts.Web(call.on) .. ": open(" .. watching.quoted(call.given) .. ")" .. watching.result_text(texts.Page)(call.result)
	end
end
--: is_function(M.to_text, { Call }, { String })

-- For the wrappers of interfaces that have these types in them.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
