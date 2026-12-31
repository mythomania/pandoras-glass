-- From lua/pages/page.lua. Made by lua/watching_from_annotations/write_wrappers.lua: don't change it here.
local page = require("pages.page")
local results = require("results")
local call_observer = require("call_observer")
local structured_data = require("pages.structured_data")
local structured_data_observer = require("pages.structured_data_observer")

--: Place = OneOf("Answer.values", "Page.text")
--: Answer = { field = page.Field, values = List(call_observer.ObservedContent) }
--: Page = { address = String, title = String, language = String, text = call_observer.ObservedContent, links = List(page.Link), forms = List(page.Form), feeds = List(page.Feed), facts = List(structured_data.StructuredDataItem) }
--: Link_open = { does = "page.Link.open", on = page.Link, result = Optional(results.Result(Page)) }
--: Form_submit = { does = "page.Form.submit", on = page.Form, given = List(Answer), result = Optional(results.Result(Page)) }
--: Web_open = { does = "page.Web.open", on = page.Web, given = String, result = Optional(results.Result(Page)) }
--: Call = OneOf(Link_open, Form_submit, Web_open)
--: Watcher = { began = call_observer.CallStartedCallback(Call), keeps_content = Optional(Function({ Place }, { Boolean })) }
--: Visitor = { Link = Optional(Function({ page.Link }, {})), Form = Optional(Function({ page.Form }, {})), Web = Optional(Function({ page.Web }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- By wrapper, the original object, which unwrap() returns.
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

local function structured_data_watcher(watcher)
	--: is(watcher, Watcher)
	--: returns(structured_data_observer.Watcher)
	return {  }
end
local function kind_structured_data_StructuredDataItem(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(structured_data.StructuredDataItem, structured_data.StructuredDataItem))
	return structured_data_observer.kinds.StructuredDataItem(structured_data_watcher(watcher))
end

function kinds.Link(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(page.Link, page.Link))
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
			open = call_observer.wrap_async_function(own_open, kinds.Page(watcher), watcher.began, function(result)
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
	return call_observer.format_record("Link", call_observer.format_field("text", call_observer.quote_text(value.text)) .. call_observer.format_field("address", call_observer.quote_text(value.address)) .. call_observer.format_field("relation", call_observer.quote_text(value.relation)))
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
	--: returns(call_observer.ValueWrapper(page.Choice, page.Choice))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Choice(value)
	--: is(value, page.Choice)
	--: returns(String)
	return call_observer.format_record("Choice", call_observer.format_field("text", call_observer.quote_text(value.text)) .. call_observer.format_field("value", call_observer.quote_text(value.value)))
end

function kinds.FieldType(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(page.FieldType, page.FieldType))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.FieldType(value)
	--: is(value, page.FieldType)
	--: returns(String)
	return call_observer.quote_text(value)
end

function kinds.Field(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(page.Field, page.Field))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Field(value)
	--: is(value, page.Field)
	--: returns(String)
	return call_observer.format_record("Field", call_observer.format_field("discriminator", texts.FieldType(value.discriminator)) .. call_observer.format_field("name", call_observer.quote_text(value.name)) .. call_observer.format_field("label", call_observer.quote_text(value.label)) .. call_observer.format_field("value", call_observer.quote_text(value.value)) .. call_observer.format_field("choices", call_observer.create_list_formatter(texts.Choice)(value.choices)) .. call_observer.format_field("can_be_several", call_observer.text_from_boolean(value.can_be_several)) .. call_observer.format_field("is_required", call_observer.text_from_boolean(value.is_required)) .. call_observer.format_field("is_chosen", call_observer.text_from_boolean(value.is_chosen)))
end

function kinds.Answer(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(page.Answer, Answer))
	local function create_observed_value(value)
		--: is(value, page.Answer)
		--: returns(Answer)
		local own = { field = value.field, values = call_observer.create_list_wrapper(call_observer.create_content_wrapper(keeps(watcher, "Answer.values"))).create_observed_value(value.values) } --: is(own, Answer)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.Answer(value)
	--: is(value, Answer)
	--: returns(String)
	return call_observer.format_record("Answer", call_observer.format_field("field", texts.Field(value.field)) .. call_observer.format_field("values", call_observer.create_list_formatter(call_observer.text_from_content)(value.values)))
end

function kinds.Form(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(page.Form, page.Form))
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
			local given_noted = call_observer.create_list_wrapper(kinds.Answer(watcher)).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_submit(call_observer.create_list_wrapper(kinds.Answer(watcher)).unwrap(given), own_told) end, kinds.Page(watcher), watcher.began, function(result)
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
	return call_observer.format_record("Form", call_observer.format_field("name", call_observer.quote_text(value.name)) .. call_observer.format_field("fields", call_observer.create_list_formatter(texts.Field)(value.fields)) .. call_observer.format_field("button", call_observer.quote_text(value.button)))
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
	--: returns(call_observer.ValueWrapper(page.Feed, page.Feed))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Feed(value)
	--: is(value, page.Feed)
	--: returns(String)
	return call_observer.format_record("Feed", call_observer.format_field("title", call_observer.quote_text(value.title)) .. call_observer.format_field("address", call_observer.quote_text(value.address)))
end

function kinds.Page(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(page.Page, Page))
	local function create_observed_value(value)
		--: is(value, page.Page)
		--: returns(Page)
		local own = { address = value.address, title = value.title, language = value.language, text = call_observer.create_content_wrapper(keeps(watcher, "Page.text")).create_observed_value(value.text), links = value.links, forms = value.forms, feeds = value.feeds, facts = value.facts } --: is(own, Page)
		return own
	end
	local function unwrap(value)
		--: is(value, page.Page)
		--: returns(page.Page)
		return { address = value.address, title = value.title, language = value.language, text = value.text, links = call_observer.create_list_wrapper(kinds.Link(watcher)).unwrap(value.links), forms = call_observer.create_list_wrapper(kinds.Form(watcher)).unwrap(value.forms), feeds = value.feeds, facts = value.facts }
	end
	local function wrap(value)
		--: is(value, page.Page)
		--: returns(page.Page)
		return {
			address = value.address,
			title = value.title,
			language = value.language,
			text = value.text,
			links = call_observer.create_list_wrapper(kinds.Link(watcher)).wrap(value.links),
			forms = call_observer.create_list_wrapper(kinds.Form(watcher)).wrap(value.forms),
			feeds = value.feeds,
			facts = value.facts,
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.Page(value)
	--: is(value, Page)
	--: returns(String)
	return call_observer.format_record("Page", call_observer.format_field("address", call_observer.quote_text(value.address)) .. call_observer.format_field("title", call_observer.quote_text(value.title)) .. call_observer.format_field("language", call_observer.quote_text(value.language)) .. call_observer.format_field("text", call_observer.text_from_content(value.text)) .. call_observer.format_field("links", call_observer.create_list_formatter(texts.Link)(value.links)) .. call_observer.format_field("forms", call_observer.create_list_formatter(texts.Form)(value.forms)) .. call_observer.format_field("feeds", call_observer.create_list_formatter(texts.Feed)(value.feeds)) .. call_observer.format_field("facts", call_observer.create_list_formatter(structured_data_observer.texts.StructuredDataItem)(value.facts)))
end
function walks.Page(value, visitor)
	--: is(value, Page)
	--: is(visitor, Visitor)
	--: returns()
	call_observer.walk_list(walks.Link)(value.links, visitor)
	call_observer.walk_list(walks.Form)(value.forms, visitor)
end

function kinds.Web(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(page.Web, page.Web))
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
			local given_noted = call_observer.text_wrapper.create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_open(call_observer.text_wrapper.unwrap(given), own_told) end, kinds.Page(watcher), watcher.began, function(result)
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
		call_observer.walk_result(walks.Page)(call.result, visitor)
	elseif call.does == "page.Form.submit" then
		walks.Form(call.on, visitor)
		call_observer.walk_result(walks.Page)(call.result, visitor)
	else
		walks.Web(call.on, visitor)
		call_observer.walk_result(walks.Page)(call.result, visitor)
	end
end

function M.to_text(call)
	--: is(call, Call)
	--: returns(String)
	if call.does == "page.Link.open" then
		return texts.Link(call.on) .. ": open()" .. call_observer.create_result_formatter(texts.Page)(call.result)
	elseif call.does == "page.Form.submit" then
		return texts.Form(call.on) .. ": submit(" .. call_observer.create_list_formatter(texts.Answer)(call.given) .. ")" .. call_observer.create_result_formatter(texts.Page)(call.result)
	else
		return texts.Web(call.on) .. ": open(" .. call_observer.quote_text(call.given) .. ")" .. call_observer.create_result_formatter(texts.Page)(call.result)
	end
end

-- For the wrapper modules of interfaces that use these types.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
