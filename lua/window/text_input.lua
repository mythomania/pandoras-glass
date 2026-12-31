-- The state of a text field for an input method, and the updates from the input method. See FocusedTextField and WindowEvent in
-- window.window.
local display_lists = require("draw.display_list")
local input_methods = require("input.input_method")

-- As FocusedTextField in window.window, but caret_rect is in logical pixels from the top left corner of the window.
--: TextInputState = { text = String, cursor_byte = Number, anchor_byte = Number, caret_rect = display_lists.LogicalRect, multiline = Optional(Boolean), purpose = Optional(OneOf("normal", "password")) }
-- An update from an input method. Apply it in this order:
-- 1. Remove the current preedit text.
-- 2. delete = { before, after }: Delete this many bytes before and after the selection.
-- 3. commit: Replace the selection with this text.
-- 4. preedit = { text, cursor_begin, cursor_end, segments }: Show this preedit text; nil: none. The cursor positions are byte offsets in
--   text; nil: no caret. Each segment is { start, finish, style }, with the style "underline", or "highlight" for the part that is being
--   converted.
--: InputMethodEvent = { discriminator = "ime", preedit = Optional(input_methods.Preedit), commit = Optional(String), delete = Optional(input_methods.Deletion) }

return {}
