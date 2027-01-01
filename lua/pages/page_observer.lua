-- From lua/pages/page.lua. Made by lua/watching_from_annotations/write_wrappers.lua: don't change it here.
local page = require("pages.page")
local results = require("results")
local call_observer = require("call_observer")
local structured_data = require("pages.structured_data")
local structured_data_observer = require("pages.structured_data_observer")

--: Place = OneOf("Answer.values", "Page.text")
--: Answer = { field = page.PageFormField, values = List(call_observer.ObservedContent) }
--: Page = { url = String, title = String, language = String, text = call_observer.ObservedContent, links = List(page.Link), forms = List(page.Form), feeds = List(page.FeedLink), structured_data_items = List(structured_data.StructuredDataItem) }
--: Link_load_target_page = { does = "page.Link.load_target_page", on = page.Link, result = Optional(results.Result(Page)) }
--: Form_submit = { does = "page.Form.submit", on = page.Form, given = List(Answer), result = Optional(results.Result(Page)) }
--: PageLoader_load_page = { does = "page.PageLoader.load_page", on = page.PageLoader, given = String, result = Optional(results.Result(Page)) }
--: Call = OneOf(Link_load_target_page, Form_submit, PageLoader_load_page)
--: Watcher = { began = call_observer.CallStartedCallback(Call), keeps_content = Optional(Function({ Place }, { Boolean })) }
--: Visitor = { Link = Optional(Function({ page.Link }, {})), Form = Optional(Function({ page.Form }, {})), PageLoader = Optional(Function({ page.PageLoader }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- By wrapper, the original object, which unwrap() returns.
local Link_originals = weak_map() --: is(Link_originals, Map(page.Link, page.Link))
local Form_originals = weak_map() --: is(Form_originals, Map(page.Form, page.Form))
local PageLoader_originals = weak_map() --: is(PageLoader_originals, Map(page.PageLoader, page.PageLoader))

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
		local own_load_target_page = value.load_target_page
		local kept = {} --: is(kept, List(page.Link))
		local function on() return kept[1] or value end
		local wrapped = {
			text = value.text,
			url = value.url,
			relation = value.relation,
			load_target_page = call_observer.wrap_async_function(own_load_target_page, kinds.Page(watcher), watcher.began, function(result)
				local call = { does = "page.Link.load_target_page", on = on(), result = result } --: is(call, Link_load_target_page)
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
	return call_observer.format_record("Link", call_observer.format_field("text", call_observer.quote_text(value.text)) .. call_observer.format_field("url", call_observer.quote_text(value.url)) .. call_observer.format_field("relation", call_observer.quote_text(value.relation)))
end
function walks.Link(value, visitor)
	--: is(value, page.Link)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.Link
	if take then take(value) end
end

function kinds.FormFieldChoice(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(page.FormFieldChoice, page.FormFieldChoice))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.FormFieldChoice(value)
	--: is(value, page.FormFieldChoice)
	--: returns(String)
	return call_observer.format_record("FormFieldChoice", call_observer.format_field("text", call_observer.quote_text(value.text)) .. call_observer.format_field("value", call_observer.quote_text(value.value)))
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

function kinds.PageFormField(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(page.PageFormField, page.PageFormField))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.PageFormField(value)
	--: is(value, page.PageFormField)
	--: returns(String)
	return call_observer.format_record("PageFormField", call_observer.format_field("discriminator", texts.FieldType(value.discriminator)) .. call_observer.format_field("name", call_observer.quote_text(value.name)) .. call_observer.format_field("label", call_observer.quote_text(value.label)) .. call_observer.format_field("value", call_observer.quote_text(value.value)) .. call_observer.format_field("choices", call_observer.create_list_formatter(texts.FormFieldChoice)(value.choices)) .. call_observer.format_field("allows_multiple_values", call_observer.text_from_boolean(value.allows_multiple_values)) .. call_observer.format_field("is_required", call_observer.text_from_boolean(value.is_required)) .. call_observer.format_field("is_preselected", call_observer.text_from_boolean(value.is_preselected)))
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
	return call_observer.format_record("Answer", call_observer.format_field("field", texts.PageFormField(value.field)) .. call_observer.format_field("values", call_observer.create_list_formatter(call_observer.text_from_content)(value.values)))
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
			submit_button_label = value.submit_button_label,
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
	return call_observer.format_record("Form", call_observer.format_field("name", call_observer.quote_text(value.name)) .. call_observer.format_field("fields", call_observer.create_list_formatter(texts.PageFormField)(value.fields)) .. call_observer.format_field("submit_button_label", call_observer.quote_text(value.submit_button_label)))
end
function walks.Form(value, visitor)
	--: is(value, page.Form)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.Form
	if take then take(value) end
end

function kinds.FeedLink(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(page.FeedLink, page.FeedLink))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.FeedLink(value)
	--: is(value, page.FeedLink)
	--: returns(String)
	return call_observer.format_record("FeedLink", call_observer.format_field("title", call_observer.quote_text(value.title)) .. call_observer.format_field("url", call_observer.quote_text(value.url)))
end

function kinds.Page(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(page.Page, Page))
	local function create_observed_value(value)
		--: is(value, page.Page)
		--: returns(Page)
		local own = { url = value.url, title = value.title, language = value.language, text = call_observer.create_content_wrapper(keeps(watcher, "Page.text")).create_observed_value(value.text), links = value.links, forms = value.forms, feeds = value.feeds, structured_data_items = value.structured_data_items } --: is(own, Page)
		return own
	end
	local function unwrap(value)
		--: is(value, page.Page)
		--: returns(page.Page)
		return { url = value.url, title = value.title, language = value.language, text = value.text, links = call_observer.create_list_wrapper(kinds.Link(watcher)).unwrap(value.links), forms = call_observer.create_list_wrapper(kinds.Form(watcher)).unwrap(value.forms), feeds = value.feeds, structured_data_items = value.structured_data_items }
	end
	local function wrap(value)
		--: is(value, page.Page)
		--: returns(page.Page)
		return {
			url = value.url,
			title = value.title,
			language = value.language,
			text = value.text,
			links = call_observer.create_list_wrapper(kinds.Link(watcher)).wrap(value.links),
			forms = call_observer.create_list_wrapper(kinds.Form(watcher)).wrap(value.forms),
			feeds = value.feeds,
			structured_data_items = value.structured_data_items,
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.Page(value)
	--: is(value, Page)
	--: returns(String)
	return call_observer.format_record("Page", call_observer.format_field("url", call_observer.quote_text(value.url)) .. call_observer.format_field("title", call_observer.quote_text(value.title)) .. call_observer.format_field("language", call_observer.quote_text(value.language)) .. call_observer.format_field("text", call_observer.text_from_content(value.text)) .. call_observer.format_field("links", call_observer.create_list_formatter(texts.Link)(value.links)) .. call_observer.format_field("forms", call_observer.create_list_formatter(texts.Form)(value.forms)) .. call_observer.format_field("feeds", call_observer.create_list_formatter(texts.FeedLink)(value.feeds)) .. call_observer.format_field("structured_data_items", call_observer.create_list_formatter(structured_data_observer.texts.StructuredDataItem)(value.structured_data_items)))
end
function walks.Page(value, visitor)
	--: is(value, Page)
	--: is(visitor, Visitor)
	--: returns()
	call_observer.walk_list(walks.Link)(value.links, visitor)
	call_observer.walk_list(walks.Form)(value.forms, visitor)
end

function kinds.PageLoader(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(page.PageLoader, page.PageLoader))
	local function unwrap(value)
		--: is(value, page.PageLoader)
		--: returns(page.PageLoader)
		return PageLoader_originals[value] or value
	end
	local function wrap(value)
		--: is(value, page.PageLoader)
		--: returns(page.PageLoader)
		local own_load_page = value.load_page
		local kept = {} --: is(kept, List(page.PageLoader))
		local function on() return kept[1] or value end
		local wrapped = {
			load_page = function(given, told)
			local given_noted = call_observer.text_wrapper.create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_load_page(call_observer.text_wrapper.unwrap(given), own_told) end, kinds.Page(watcher), watcher.began, function(result)
				local call = { does = "page.PageLoader.load_page", on = on(), given = given_noted, result = result } --: is(call, PageLoader_load_page)
				return call
			end)(told)
		end,
		} --: is(wrapped, page.PageLoader)
		kept[1] = wrapped
		PageLoader_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.PageLoader(_)
	--: is(_, page.PageLoader)
	--: returns(String)
	return "PageLoader"
end
function walks.PageLoader(value, visitor)
	--: is(value, page.PageLoader)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.PageLoader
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

function M.PageLoader(value, watcher)
	--: is(value, page.PageLoader)
	--: is(watcher, Watcher)
	--: returns(page.PageLoader)
	return kinds.PageLoader(watcher).wrap(value)
end

function M.visit(call, visitor)
	--: is(call, Call)
	--: is(visitor, Visitor)
	--: returns()
	if call.does == "page.Link.load_target_page" then
		walks.Link(call.on, visitor)
		call_observer.walk_result(walks.Page)(call.result, visitor)
	elseif call.does == "page.Form.submit" then
		walks.Form(call.on, visitor)
		call_observer.walk_result(walks.Page)(call.result, visitor)
	else
		walks.PageLoader(call.on, visitor)
		call_observer.walk_result(walks.Page)(call.result, visitor)
	end
end

function M.to_text(call)
	--: is(call, Call)
	--: returns(String)
	if call.does == "page.Link.load_target_page" then
		return texts.Link(call.on) .. ": load_target_page()" .. call_observer.create_result_formatter(texts.Page)(call.result)
	elseif call.does == "page.Form.submit" then
		return texts.Form(call.on) .. ": submit(" .. call_observer.create_list_formatter(texts.Answer)(call.given) .. ")" .. call_observer.create_result_formatter(texts.Page)(call.result)
	else
		return texts.PageLoader(call.on) .. ": load_page(" .. call_observer.quote_text(call.given) .. ")" .. call_observer.create_result_formatter(texts.Page)(call.result)
	end
end

-- For the wrapper modules of interfaces that use these types.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
