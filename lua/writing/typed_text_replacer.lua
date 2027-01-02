-- Replaces text while a person types it, such as ":smile:" with the emoji. Emoji shortcodes (writing.emoji_shortcode_replacer) implement it.
--
-- What calls it decides where nothing is replaced, such as in code, and makes each replacement an undo step of its own, so that undo brings back what was typed.
local failures = require("failures")
local results = require("results")

local M = {}

--: TypedTextReplacerError = OneOf(failures.AccessRevoked)
-- replaced_byte_count_before_caret: how many bytes, which end at the caret, are replaced. replacement_for_typed_text: what is there instead.
--: TypedTextReplacement = { replaced_byte_count_before_caret = Number, replacement_for_typed_text = String }

local TypedTextReplacer = {} --: is_interface(TypedTextReplacer)
-- Called after each text that a person has typed, but not after a new line or a paste. line_text_before_caret: the caret's line up to the caret, with what was just typed at its
-- end. Of a long line it's only the end, at least 200 bytes, which can begin within a word. Returns nil if nothing is to be replaced.
function TypedTextReplacer.propose_typed_text_replacement(line_text_before_caret)
	--: is(line_text_before_caret, String)
	--: returns(Optional(TypedTextReplacement), Nil)
	--: returns(Nil, TypedTextReplacerError)
end

M.TypedTextReplacer = TypedTextReplacer
M.typed_text_replacer_function_effects = {
	[TypedTextReplacer.propose_typed_text_replacement] = { changes_nothing_observable = true },
}
--: is(M.typed_text_replacer_function_effects, Map(InterfaceMember, results.InterfaceFunctionEffects))

return M
