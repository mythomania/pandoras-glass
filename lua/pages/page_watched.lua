-- From lua/pages/page.lua. Made by lua/watching_from_annotations/write.lua: don't change it here.
local page = require("pages.page")
local results = require("results")
local watching = require("watching")
local facts = require("pages.facts")
local facts_watched = require("pages.facts_watched")

--: Place = OneOf("Answer.values", "Page.text")
--: Answer = { field = page.Field, values = List(watching.Content) }
--: Page = { address = String, title = String, language = String, text = watching.Content, links = List(page.Link), forms = List(page.Form), feeds = List(page.Feed), facts = List(facts.StructuredDataItem) }
--: Link_open = { does = "page.Link.open", on = page.Link, result = Optional(results.Result(Page)) }
--: Form_submit = { does = "page.Form.submit", on = page.Form, given = List(Answer), result = Optional(results.Result(Page)) }
--: Web_open = { does = "page.Web.open", on = page.Web, given = String, result = Optional(results.Result(Page)) }
--: Call = OneOf(Link_open, Form_submit, Web_open)
--: Watcher = { began = watching.CallStartedCallback(Call), keeps_content = Optional(Function({ Place }, { Boolean })) }
--: Visitor = { Link = Optional(Function({ page.Link }, {})), Form = Optional(Function({ page.Form }, {})), Web = Optional(Function({ page.Web }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- What each wrapped one was, for when it's given back.
local Link_originals = weak_map() --: is(Link_originals, Map(page.Link, page.Link))
local Form_originals = weak_map() --: is(Form_originals, Map(page.Form, page.Form))
local Web_originals = weak_map() --: is(Web_originals, Map(page.Web, page.Web))

local function keeps(watcher, place)
	--: is(watcher, Watcher)
	--: is(place, Place)
	--: returns(Boolean)
	local keeps_content = watcher.keeps_content
	return keeps_content ~= nil and keeps_content(place)
end

local function facts_watcher(watcher)
	--: is(watcher, Watcher)
	--: returns(facts_watched.Watcher)
	return {  }
end
local function kind_facts_StructuredDataItem(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(facts.StructuredDataItem, facts.StructuredDataItem))
	return facts_watched.kinds.StructuredDataItem(facts_watcher(watcher))
end

function kinds.Link(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(page.Link, page.Link))
	local function unwrap(value)
		--: is(value, page.Link)
		--: returns(page.Link)
		return Link_originals[value] or value
	end
	local function wrap(value)
		--: is(value, page.Link)
		--: returns(page.Link)
		local own_open = value.open
		local kept = {} --: is(kept, List(page.Link))
		local function on() return kept[1] or value end
		local wrapped = {
			text = value.text,
			address = value.address,
			relation = value.relation,
			open = watching.wrap_async_function(own_open, kinds.Page(watcher), watcher.began, function(result)
				local call = { does = "page.Link.open", on = on(), result = result } --: is(call, Link_open)
				return call
			end),
		} --: is(wrapped, page.Link)
		kept[1] = wrapped
		Link_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.Link(value)
	--: is(value, page.Link)
	--: returns(String)
	return watching.fields("Link", watching.field("text", watching.quoted(value.text)) .. watching.field("address", watching.quoted(value.address)) .. watching.field("relation", watching.quoted(value.relation)))
end
function walks.Link(value, visitor)
	--: is(value, page.Link)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.Link
	if take then take(value) end
end

function kinds.Choice(_)
	--: is(_, Watcher)
	--: returns(watching.ValueWrapper(page.Choice, page.Choice))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Choice(value)
	--: is(value, page.Choice)
	--: returns(String)
	return watching.fields("Choice", watching.field("text", watching.quoted(value.text)) .. watching.field("value", watching.quoted(value.value)))
end

function kinds.FieldType(_)
	--: is(_, Watcher)
	--: returns(watching.ValueWrapper(page.FieldType, page.FieldType))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.FieldType(value)
	--: is(value, page.FieldType)
	--: returns(String)
	return watching.quoted(value)
end

function kinds.Field(_)
	--: is(_, Watcher)
	--: returns(watching.ValueWrapper(page.Field, page.Field))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Field(value)
	--: is(value, page.Field)
	--: returns(String)
	return watching.fields("Field", watching.field("discriminator", texts.FieldType(value.discriminator)) .. watching.field("name", watching.quoted(value.name)) .. watching.field("label", watching.quoted(value.label)) .. watching.field("value", watching.quoted(value.value)) .. watching.field("choices", watching.list_text(texts.Choice)(value.choices)) .. watching.field("can_be_several", watching.boolean_text(value.can_be_several)) .. watching.field("is_required", watching.boolean_text(value.is_required)) .. watching.field("is_chosen", watching.boolean_text(value.is_chosen)))
end

function kinds.Answer(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(page.Answer, Answer))
	local function create_observed_value(value)
		--: is(value, page.Answer)
		--: returns(Answer)
		local own = { field = value.field, values = watching.list(watching.content(keeps(watcher, "Answer.values"))).create_observed_value(value.values) } --: is(own, Answer)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.Answer(value)
	--: is(value, Answer)
	--: returns(String)
	return watching.fields("Answer", watching.field("field", texts.Field(value.field)) .. watching.field("values", watching.list_text(watching.content_text)(value.values)))
end

function kinds.Form(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(page.Form, page.Form))
	local function unwrap(value)
		--: is(value, page.Form)
		--: returns(page.Form)
		return Form_originals[value] or value
	end
	local function wrap(value)
		--: is(value, page.Form)
		--: returns(page.Form)
		local own_submit = value.submit
		local kept = {} --: is(kept, List(page.Form))
		local function on() return kept[1] or value end
		local wrapped = {
			name = value.name,
			fields = value.fields,
			button = value.button,
			submit = function(given, told)
			local given_noted = watching.list(kinds.Answer(watcher)).create_observed_value(given)
			return watching.wrap_async_function(function(own_told) return own_submit(watching.list(kinds.Answer(watcher)).unwrap(given), own_told) end, kinds.Page(watcher), watcher.began, function(result)
				local call = { does = "page.Form.submit", on = on(), given = given_noted, result = result } --: is(call, Form_submit)
				return call
			end)(told)
		end,
		} --: is(wrapped, page.Form)
		kept[1] = wrapped
		Form_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.Form(value)
	--: is(value, page.Form)
	--: returns(String)
	return watching.fields("Form", watching.field("name", watching.quoted(value.name)) .. watching.field("fields", watching.list_text(texts.Field)(value.fields)) .. watching.field("button", watching.quoted(value.button)))
end
function walks.Form(value, visitor)
	--: is(value, page.Form)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.Form
	if take then take(value) end
end

function kinds.Feed(_)
	--: is(_, Watcher)
	--: returns(watching.ValueWrapper(page.Feed, page.Feed))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Feed(value)
	--: is(value, page.Feed)
	--: returns(String)
	return watching.fields("Feed", watching.field("title", watching.quoted(value.title)) .. watching.field("address", watching.quoted(value.address)))
end

function kinds.Page(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(page.Page, Page))
	local function create_observed_value(value)
		--: is(value, page.Page)
		--: returns(Page)
		local own = { address = value.address, title = value.title, language = value.language, text = watching.content(keeps(watcher, "Page.text")).create_observed_value(value.text), links = value.links, forms = value.forms, feeds = value.feeds, facts = value.facts } --: is(own, Page)
		return own
	end
	local function unwrap(value)
		--: is(value, page.Page)
		--: returns(page.Page)
		return { address = value.address, title = value.title, language = value.language, text = value.text, links = watching.list(kinds.Link(watcher)).unwrap(value.links), forms = watching.list(kinds.Form(watcher)).unwrap(value.forms), feeds = value.feeds, facts = value.facts }
	end
	local function wrap(value)
		--: is(value, page.Page)
		--: returns(page.Page)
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
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.Page(value)
	--: is(value, Page)
	--: returns(String)
	return watching.fields("Page", watching.field("address", watching.quoted(value.address)) .. watching.field("title", watching.quoted(value.title)) .. watching.field("language", watching.quoted(value.language)) .. watching.field("text", watching.content_text(value.text)) .. watching.field("links", watching.list_text(texts.Link)(value.links)) .. watching.field("forms", watching.list_text(texts.Form)(value.forms)) .. watching.field("feeds", watching.list_text(texts.Feed)(value.feeds)) .. watching.field("facts", watching.list_text(facts_watched.texts.StructuredDataItem)(value.facts)))
end
function walks.Page(value, visitor)
	--: is(value, Page)
	--: is(visitor, Visitor)
	--: returns()
	watching.walk_list(walks.Link)(value.links, visitor)
	watching.walk_list(walks.Form)(value.forms, visitor)
end

function kinds.Web(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(page.Web, page.Web))
	local function unwrap(value)
		--: is(value, page.Web)
		--: returns(page.Web)
		return Web_originals[value] or value
	end
	local function wrap(value)
		--: is(value, page.Web)
		--: returns(page.Web)
		local own_open = value.open
		local kept = {} --: is(kept, List(page.Web))
		local function on() return kept[1] or value end
		local wrapped = {
			open = function(given, told)
			local given_noted = watching.text.create_observed_value(given)
			return watching.wrap_async_function(function(own_told) return own_open(watching.text.unwrap(given), own_told) end, kinds.Page(watcher), watcher.began, function(result)
				local call = { does = "page.Web.open", on = on(), given = given_noted, result = result } --: is(call, Web_open)
				return call
			end)(told)
		end,
		} --: is(wrapped, page.Web)
		kept[1] = wrapped
		Web_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.Web(_)
	--: is(_, page.Web)
	--: returns(String)
	return "Web"
end
function walks.Web(value, visitor)
	--: is(value, page.Web)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.Web
	if take then take(value) end
end

function M.Link(value, watcher)
	--: is(value, page.Link)
	--: is(watcher, Watcher)
	--: returns(page.Link)
	return kinds.Link(watcher).wrap(value)
end

function M.Form(value, watcher)
	--: is(value, page.Form)
	--: is(watcher, Watcher)
	--: returns(page.Form)
	return kinds.Form(watcher).wrap(value)
end

function M.Web(value, watcher)
	--: is(value, page.Web)
	--: is(watcher, Watcher)
	--: returns(page.Web)
	return kinds.Web(watcher).wrap(value)
end

function M.visit(call, visitor)
	--: is(call, Call)
	--: is(visitor, Visitor)
	--: returns()
	if call.does == "page.Link.open" then
		walks.Link(call.on, visitor)
		watching.walk_result(walks.Page)(call.result, visitor)
	elseif call.does == "page.Form.submit" then
		walks.Form(call.on, visitor)
		watching.walk_result(walks.Page)(call.result, visitor)
	else
		walks.Web(call.on, visitor)
		watching.walk_result(walks.Page)(call.result, visitor)
	end
end

function M.to_text(call)
	--: is(call, Call)
	--: returns(String)
	if call.does == "page.Link.open" then
		return texts.Link(call.on) .. ": open()" .. watching.result_text(texts.Page)(call.result)
	elseif call.does == "page.Form.submit" then
		return texts.Form(call.on) .. ": submit(" .. watching.list_text(texts.Answer)(call.given) .. ")" .. watching.result_text(texts.Page)(call.result)
	else
		return texts.Web(call.on) .. ": open(" .. watching.quoted(call.given) .. ")" .. watching.result_text(texts.Page)(call.result)
	end
end

-- For the wrappers of interfaces that have these types in them.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
