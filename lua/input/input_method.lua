-- What input methods report to a text field, the same on every system. See window.text_input for the events of a window.

-- A part of the preedit text that is displayed in its own way. start_byte, end_byte: Byte offsets in the preedit text; the byte at end_byte
-- isn't part of it any more.
-- style: "underline", or "highlight" for the part that is being converted.
--: PreeditSegment = { start_byte = Number, end_byte = Number, style = String }
-- The text that the input method is composing. cursor_start_byte, cursor_end_byte: Byte offsets in it. They differ if the input method
-- marks a range; both are nil if the caret is hidden.
-- segments: Don't overlap, and are in the order of the text. nil: The text has no styles.
--: InputMethodPreedit = { text = String, cursor_start_byte = Optional(Number), cursor_end_byte = Optional(Number), segments = Optional(List(PreeditSegment)) }
-- How many bytes to delete before and after the selection.
--: SurroundingDeletion = { before_length_bytes = Number, after_length_bytes = Number }
-- Applied in this order: the previous preedit text is removed, the text around the selection is deleted, committed_text replaces the
-- selection, and the new preedit text is displayed.
-- preedit: The complete preedit text; nil: There is none any more.
--: InputMethodUpdate = { preedit = Optional(InputMethodPreedit), committed_text = Optional(String), surrounding_deletion = Optional(SurroundingDeletion) }

return {}
