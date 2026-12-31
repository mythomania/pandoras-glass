-- What is on a web page, for a program that isn't a browser.
--
--   Web: open(address, told): the page there, as text such as "https://example.org/", which somebody wrote or has read somewhere
--   Page: as it was when it was told
--     address: where it's from in the end. text: what somebody reads. language: as it says itself, or ""
--     links: in the order of the page. feeds: where its news are. Link.open(told)
--     forms: Form.send(answers, told): fills it in and sends it; tells the page that comes then. What isn't answered stays as the page has
--       it. It fails for what isn't one of its fields or choices. A form can do anything, also order something
--     facts: what it says for programs: schema.org's in JSON-LD and microdata, and OpenGraph's (pages.structured_data)
--   Field.discriminator: "text", "choice": one of choices (or several, if can_be_several), "yes or no": value is what is sent if it's yes;
--   "secret": a password; "file"
--     label: what is written beside it, or "". name: what the page calls it, which nobody has to understand
--     Answer.field: one of the form's own. Answer.values: a text each. Of a yes or no: { field.value } or {}
local facts = require("pages.structured_data")
local results = require("results")

--: local Running = results.Operation
--: Link = { text = String, address = String, relation = String, open = results.ReadOnly(Function({ results.ResultCallback(Page) }, { Running })) }
--: Choice = { text = String, value = String }
--: FieldType = OneOf("text", "choice", "yes or no", "secret", "file")
--: Field = { discriminator = FieldType, name = String, label = String, value = String, choices = List(Choice), can_be_several = Boolean, is_required = Boolean, is_chosen = Boolean }
--: Answer = { field = Field, values = List(results.Content(String)) }
--: Form = { name = String, fields = List(Field), button = String, submit = Function({ List(Answer), results.ResultCallback(Page) }, { Running }) }
--: Feed = { title = String, address = String }
--: Page = { address = String, title = String, language = String, text = results.Content(String), links = List(Link), forms = List(Form), feeds = List(Feed), facts = List(facts.StructuredDataItem) }
--: Web = { open = results.ReadOnly(Function({ String, results.ResultCallback(Page) }, { Running })) }

return {}
