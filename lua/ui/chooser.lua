-- A compact control for settings with a few choices each, such as how a list is sorted and what it's filtered by: a button that says what is set, and a panel with the choices. It doesn't know
-- what is being sorted. A Way offers them as View.choosers, and the presentation decides where they are.
--
--   chooser.button(chooser, options), chooser.panel(chooser, options) -> elements. Options: person, colors (ui.marking's), open(): the button was pressed; close(): the panel's is done
--   Chooser: id, label: as of an action, such as "sort", "Sort"
--     says(): what is set now, such as "Size ↓" or "12 of 340 · images"; nil: nothing
--     is_kept(): the button is visible even when the pointer is elsewhere, because otherwise something about the content would be misleading, such as files missing
--     clear: sets it back to nothing; nil: that isn't possible now
--     field: text that is part of the setting. Its owner hears changes through ui.kept
--     groups(): the choices now. pick(id): one of them was pressed
--   Group: is: "one": exactly one choice is set. "any": any number. "do": actions. most: how many are shown before the rest needs typing in the field
local arranges = require("ui.arrange")
local behaviors = require("ui.behaviors")
local controls = require("ui.control")
local elements = require("ui.elements")
local fields = require("ui.field")
local markings = require("ui.marking")
local marks = require("ui.marks")
local typing = require("ui.typing")

local M = {}

--: Choice = { id = String, label = String, note = Optional(String), is_on = Boolean }
--: Group = { label = String, is = OneOf("one", "any", "do"), choices = List(Choice) }
--: Chooser = { id = String, label = String, says = Function({}, { Optional(String) }), is_kept = Function({}, { Boolean }), clear = Optional(Function({}, {})), field = Optional(fields.Field), groups = Function({}, { List(Group) }), pick = Function({ String }, {}) }
--: Options = { person = elements.Person, colors = markings.Colors, open = Function({}, {}), close = Function({}, {}) }
return M
