-- What a web page contains, for programs that aren't browsers: text, links, forms, feeds and structured data.
local structured_data = require("pages.structured_data")
local results = require("results")

--: local Running = results.Operation
-- url: the absolute URL. relation: the `rel` attribute in lowercase.
local Link = {} --: is_interface(Link)
Link.text = {} --: is_interface_field(Link.text, String)
Link.url = {} --: is_interface_field(Link.url, String)
Link.relation = {} --: is_interface_field(Link.relation, String)
function Link.load_target_page(on_link_load_target_page_result)
	--: is(on_link_load_target_page_result, results.ResultCallback(Page))
	--: returns(Running)
end
--: FormFieldChoice = { text = String, value = String }
-- "choice": a select element or a group of radio buttons.
--: FieldType = OneOf("text", "choice", "checkbox", "password", "file")
-- name: what the page calls it, which doesn't have to be understandable. label: the text beside it, or "".
-- value: the initial value. For "checkbox", what is submitted if it's checked.
-- allows_multiple_values: more than one of the choices can be selected.
-- is_preselected: the checkbox is checked, or one of the choices is selected, without an answer.
--: PageFormField = { discriminator = FieldType, name = String, label = String, value = String, choices = List(FormFieldChoice), allows_multiple_values = Boolean, is_required = Boolean, is_preselected = Boolean }
-- What the user enters in a field of the same form. values: { field.value } or {} for a "checkbox".
--: Answer = { field = PageFormField, values = List(results.Content(String)) }
-- submit(answers, callback): fills in the form, submits it, and calls back with the page that follows. Fields without an answer keep their
-- initial value. Fails if an answer isn't for a field of this form or isn't one of its choices. Submitting can have any effect, such as
-- placing an order.
local Form = {} --: is_interface(Form)
Form.name = {} --: is_interface_field(Form.name, String)
Form.fields = {} --: is_interface_field(Form.fields, List(PageFormField))
Form.submit_button_label = {} --: is_interface_field(Form.submit_button_label, String)
function Form.submit(form_answers, on_form_submit_result)
	--: is(form_answers, List(Answer))
	--: is(on_form_submit_result, results.ResultCallback(Page))
	--: returns(Running)
end
--: FeedLink = { title = String, url = String }
-- A page at the time when it was loaded.
-- url: where the page is after all redirects. text: the visible text. language: the `lang` attribute, or "".
-- links: in the order of the page. feeds: the page's news feeds. structured_data_items: see pages.structured_data.
--: Page = { url = String, title = String, language = String, text = results.Content(String), links = List(Link), forms = List(Form), feeds = List(FeedLink), structured_data_items = List(structured_data.StructuredDataItem) }
-- load_page(url, callback): loads the page at an absolute URL, such as "https://example.org/", which can come from the user or from a page.
local PageLoader = {} --: is_interface(PageLoader)
function PageLoader.load_page(page_address, on_page_loader_load_page_result)
	--: is(page_address, String)
	--: is(on_page_loader_load_page_result, results.ResultCallback(Page))
	--: returns(Running)
end

local page_interface_function_effects = {
	[Link.load_target_page] = { changes_nothing_observable = true },
	[PageLoader.load_page] = { changes_nothing_observable = true },
}
--: is(page_interface_function_effects, Map(InterfaceMember, results.InterfaceFunctionEffects))

return { Link = Link, Form = Form, PageLoader = PageLoader, page_interface_function_effects = page_interface_function_effects }
