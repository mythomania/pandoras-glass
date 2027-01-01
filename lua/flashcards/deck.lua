-- Cards to learn by heart: a question, an answer, and when it's asked again, which is just before it would be forgotten. docs/notes.md has why this isn't about notes alone.
--
--   Deck: it can be used as a finding.Findable of Cards. name: for people
--     find(wanted, told): words are looked for in questions and answers. A card has the property "tag"
--     list_due(told): what is to be learned now, in the order in which whoever keeps them would ask. New ones, too, as many as they want in a day
--     add_card(card, told): Fails if there is one with this question, where that isn't possible twice. nil: none can be made here
--   Card: as it was when it was told. question, answer: blocks of a document, so also with formulas and pictures. The answer is without the question
--     comes_back_at_unix_seconds: nil: it was never asked. is_due
--     grade(how, told): how well it was known; tells the Card as it is then. It fails if somebody has changed or graded it since, so that it doesn't count twice
--       "forgotten": it comes back soon. "hard", "good", "easy": later and later. How much later is up to whoever keeps it
--     change(text, told): its Card with another question and answer. remove(told): the note of it goes, with the other cards that were made of that. nil: it isn't done here, but where it was written
--     read_note(told): the page that it's in, where it's a part of a note. nil: it isn't
local notebooks = require("notes.notebook")
local documents = require("documents.document")
local finding = require("search.searchable")
local property = require("search.property")
local results = require("results")

local M = {}

--: local Running = results.Operation
--: Grade = OneOf("forgotten", "hard", "good", "easy")
--: NewText = { question = List(documents.DocumentBlock), answer = List(documents.DocumentBlock) }
--: Card = { question = List(documents.DocumentBlock), answer = List(documents.DocumentBlock), properties = List(property.Property), comes_back_at_unix_seconds = Optional(Number), is_due = Boolean, is_same_as = Function({ Card }, { Boolean }), grade = results.Idempotent(Function({ Grade, results.ResultCallback(Card) }, { Running })), change = Optional(results.Idempotent(Function({ NewText, results.ResultCallback(Card) }, { Running }))), remove = Optional(results.Idempotent(results.Destructive(Function({ results.ResultCallback(results.NoValue) }, { Running })))), read_note = Optional(results.ReadOnly(Function({ results.ResultCallback(notebooks.Page) }, { Running }))) }
--: NewCard = { question = List(documents.DocumentBlock), answer = List(documents.DocumentBlock), properties = List(property.Property) }
--: Deck = { name = String, find_items = results.ReadOnly(Function({ List(property.Condition), results.ResultCallback(results.ListPage(Card)) }, { Running })), list_due = results.ReadOnly(Function({ results.ResultCallback(List(Card)) }, { Running })), add_flashcard = Optional(Function({ NewCard, results.ResultCallback(Card) }, { Running })) }
--: extends(Deck, finding.SearchableSource(Card))

return M
