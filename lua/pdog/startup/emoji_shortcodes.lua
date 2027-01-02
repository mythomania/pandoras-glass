-- Constructs what emoji shortcodes give a text field: a replacer (writing.typed_text_replacer) and a suggester (writing.typed_text_suggester).
--
--   emoji_shortcodes(file_system, memory_allocator, app_root_path) -> EmojiShortcodeImplementations
local file_systems = require("files.file_system")
local memories = require("bind.memory")
local emoji_shortcode_suggesters = require("writing.emoji_shortcode_suggester")
local failures = require("failures")
local emoji_shortcode_replacers = require("writing.emoji_shortcode_replacer")
local revocable_access = require("revocable_access")
local emoji_shortcode_lists = require("writing.emoji_shortcode_list")
local typed_text_replacers = require("writing.typed_text_replacer")
local typed_text_suggesters = require("writing.typed_text_suggester")

-- Both are called once for each text field that gets them.
--: EmojiShortcodeImplementations = {
--:   create_emoji_shortcode_replacer = Function({}, { typed_text_replacers.TypedTextReplacer }),
--:   create_emoji_shortcode_suggester = Function({}, { typed_text_suggesters.TypedTextSuggester }),
--: }

-- The list is far smaller than this once it's unpacked.
local MAX_UNPACKED_EMOJI_SHORTCODE_LIST_BYTE_COUNT = 2 ^ 21

return function(file_system, memory_allocator, app_root_path)
	--: is(file_system, file_systems.FileSystem); is(memory_allocator, memories.Memory); is(app_root_path, String)
	--: returns(EmojiShortcodeImplementations)
	local loaded_emoji_shortcode_list = nil --: is(loaded_emoji_shortcode_list, Optional(emoji_shortcode_lists.EmojiShortcodeList))
	local function load_emoji_shortcode_list()
		--: returns(emoji_shortcode_lists.EmojiShortcodeList)
		local known_emoji_shortcode_list = loaded_emoji_shortcode_list
		if known_emoji_shortcode_list then return known_emoji_shortcode_list end
		local packed_emoji_shortcode_file = file_system.read_file(app_root_path .. "/data/emoji_shortcodes/joypixels_emoji_shortcodes.txt.gz")
		local emoji_shortcode_list = emoji_shortcode_lists.parse_emoji_shortcode_list(packed_emoji_shortcode_file and require("inflate")(memory_allocator).decompress(packed_emoji_shortcode_file, MAX_UNPACKED_EMOJI_SHORTCODE_LIST_BYTE_COUNT) or "")
		loaded_emoji_shortcode_list = emoji_shortcode_list
		return emoji_shortcode_list
	end
	return {
		create_emoji_shortcode_replacer = function()
			local emoji_shortcode_replacer_access = revocable_access.create_revocable_access(failures.access_revoked)
			return revocable_access.wrap_constructor_with_revocable_proxy(emoji_shortcode_replacer_access, emoji_shortcode_replacers.create_emoji_shortcode_replacer)({ load_emoji_shortcode_list = load_emoji_shortcode_list })
		end,
		create_emoji_shortcode_suggester = function()
			local emoji_shortcode_suggester_access = revocable_access.create_revocable_access(failures.access_revoked)
			return revocable_access.wrap_constructor_with_revocable_proxy(emoji_shortcode_suggester_access, emoji_shortcode_suggesters.create_emoji_shortcode_suggester)({ load_emoji_shortcode_list = load_emoji_shortcode_list })
		end,
	}
end
