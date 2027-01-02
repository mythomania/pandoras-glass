-- Replaces an emoji shortcode with its emoji when its closing colon is typed (writing.typed_text_replacer).
local emoji_shortcode_lists = require("writing.emoji_shortcode_list")
local typed_text_replacers = require("writing.typed_text_replacer")

local M = {}

function M.create_emoji_shortcode_replacer(dependencies)
	--: is(dependencies, emoji_shortcode_lists.EmojiShortcodeListDependency)
	--: returns(typed_text_replacers.TypedTextReplacer)
	return {
		propose_typed_text_replacement = function(line_text_before_caret)
			local text_before_colon, emoji_shortcode = line_text_before_caret:match("^(.*):([%w_+%-]+):$")
			if not text_before_colon or not emoji_shortcode or not emoji_shortcode_lists.can_emoji_shortcode_follow_text(text_before_colon) then return nil, nil end
			local emoji = dependencies.load_emoji_shortcode_list().emoji_by_shortcode[emoji_shortcode:lower()]
			if not emoji then return nil, nil end
			return { replaced_byte_count_before_caret = #emoji_shortcode + 2, replacement_for_typed_text = emoji }, nil
		end,
	}
end

return M
