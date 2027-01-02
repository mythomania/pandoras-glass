-- Constructs what emoji shortcodes give a text field: a replacer (writing.typed_text_replacer) and a LanguageAssistant that suggests them (writing.language_assistant).
--
--   emoji_shortcodes(sys, root) -> EmojiShortcodeImplementations
local abilities = require("computer.platform_interface")
local emoji_shortcode_assistants = require("writing.emoji_shortcode_assistant")
local failures = require("failures")
local language_assistants = require("writing.language_assistant")
local emoji_shortcode_replacers = require("writing.emoji_shortcode_replacer")
local revocable_access = require("revocable_access")
local emoji_shortcode_lists = require("writing.emoji_shortcode_list")
local typed_text_replacers = require("writing.typed_text_replacer")

-- Both are called once for each text field that gets them.
--: EmojiShortcodeImplementations = {
--:   create_emoji_shortcode_replacer = Function({}, { typed_text_replacers.TypedTextReplacer }),
--:   create_emoji_shortcode_assistant = Function({ Function({ Number }, { Boolean }) }, { language_assistants.LanguageAssistant }),
--: }

-- The list is far smaller than this once it's unpacked.
local MAX_UNPACKED_EMOJI_SHORTCODE_LIST_BYTE_COUNT = 2 ^ 21

return function(sys, root)
	--: is(sys, abilities.Computer); is(root, String)
	--: returns(EmojiShortcodeImplementations)
	local loaded_emoji_shortcode_list = nil --: is(loaded_emoji_shortcode_list, Optional(emoji_shortcode_lists.EmojiShortcodeList))
	local function load_emoji_shortcode_list()
		--: returns(emoji_shortcode_lists.EmojiShortcodeList)
		local known_emoji_shortcode_list = loaded_emoji_shortcode_list
		if known_emoji_shortcode_list then return known_emoji_shortcode_list end
		local packed_emoji_shortcode_file = sys.files.read_file(root .. "/data/emoji_shortcodes/joypixels_emoji_shortcodes.txt.gz")
		local emoji_shortcode_list = emoji_shortcode_lists.parse_emoji_shortcode_list(packed_emoji_shortcode_file and require("inflate")(sys.memory).decompress(packed_emoji_shortcode_file, MAX_UNPACKED_EMOJI_SHORTCODE_LIST_BYTE_COUNT) or "")
		loaded_emoji_shortcode_list = emoji_shortcode_list
		return emoji_shortcode_list
	end
	return {
		create_emoji_shortcode_replacer = function()
			local emoji_shortcode_replacer_access = revocable_access.create_revocable_access(failures.access_revoked)
			return revocable_access.wrap_constructor_with_revocable_proxy(emoji_shortcode_replacer_access, emoji_shortcode_replacers.create_emoji_shortcode_replacer)({ load_emoji_shortcode_list = load_emoji_shortcode_list })
		end,
		-- No proxy: the functions of a LanguageAssistant can't answer that access is revoked.
		create_emoji_shortcode_assistant = function(is_byte_offset_in_source_code)
			return emoji_shortcode_assistants.create_emoji_shortcode_language_assistant({ now_ms = sys.now_ms, schedule = sys.schedule, load_emoji_shortcode_list = load_emoji_shortcode_list, is_byte_offset_in_source_code = is_byte_offset_in_source_code })
		end,
	}
end
