-- The state of a text field for an input method, and the input method's updates: window.window's set_text_input and "ime" event.
local input_methods = require("input.input_method")

-- rect: of the caret, in logical pixels from the window's top-left
--: TextInputState = { text = String, cursor = Number, anchor = Number, rect = input_methods.Rect, multiline = Optional(Boolean), purpose = Optional(String) }
--: InputMethodEvent = { discriminator = "ime", preedit = Optional(input_methods.Preedit), commit = Optional(String), delete = Optional(input_methods.Deletion) }

return {}
