-- The state of a text field for an input method, and the updates from the input method. See FocusedTextField and WindowEvent in
-- window.window.
local display_lists = require("draw.display_list")
local input_methods = require("input.input_method")

-- As FocusedTextField in window.window, but caret_rect is in logical pixels from the top left corner of the window.
--: TextInputState = { text = String, cursor_byte = Number, anchor_byte = Number, caret_rect = display_lists.LogicalRect, is_multiline = Optional(Boolean), purpose = Optional(OneOf("normal", "password")) }
-- An update from an input method. Apply it in this order:
-- 1. Remove the current preedit text.
-- 2. surrounding_deletion: Delete this many bytes before and after the selection.
-- 3. committed_text: Replace the selection with this text.
-- 4. preedit: Show this preedit text; nil: none.
--: InputMethodEvent = { discriminator = "ime", preedit = Optional(input_methods.InputMethodPreedit), committed_text = Optional(String), surrounding_deletion = Optional(input_methods.SurroundingDeletion) }
--: extends(InputMethodEvent, input_methods.InputMethodUpdate)

return {}
