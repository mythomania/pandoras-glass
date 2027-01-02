-- Which emoji each shortcode stands for, as data/emoji_shortcodes has it: on each line an emoji and its shortcodes, without colons, separated by spaces. Lines that start with "#"
-- are comments. writing.from_emojibase writes it.
local M = {}

-- sorted_emoji_shortcodes: in the order of their bytes.
--: EmojiShortcodeList = { emoji_by_shortcode = Map(String, String), sorted_emoji_shortcodes = List(String) }
-- load_emoji_shortcode_list: reads the list when it's first needed.
--: EmojiShortcodeListDependency = { load_emoji_shortcode_list = Function({}, { EmojiShortcodeList }) }
--: is_data_type(EmojiShortcodeListDependency)

function M.parse_emoji_shortcode_list(file_text)
	--: is(file_text, String)
	--: returns(EmojiShortcodeList)
	local emoji_by_shortcode, sorted_emoji_shortcodes = {}, {} --: is(emoji_by_shortcode, Map(String, String)); is(sorted_emoji_shortcodes, List(String))
	for line in file_text:gmatch("[^\n]+") do
		if line:sub(1, 1) == "#" then continue end
		local emoji, names = line:match("^(%S+) (.+)$")
		if not emoji or not names then continue end
		for emoji_shortcode in names:gmatch("%S+") do
			emoji_by_shortcode[emoji_shortcode] = emoji
			sorted_emoji_shortcodes[#sorted_emoji_shortcodes + 1] = emoji_shortcode
		end
	end
	table.sort(sorted_emoji_shortcodes)
	return { emoji_by_shortcode = emoji_by_shortcode, sorted_emoji_shortcodes = sorted_emoji_shortcodes }
end

-- A shortcode's opening colon doesn't follow a letter, a digit or a colon, so that "key:value:" or an IPv6 address stays as it is.
function M.can_emoji_shortcode_follow_text(text_before_colon)
	--: is(text_before_colon, String)
	--: returns(Boolean)
	return not text_before_colon:find("[%w:]$")
end

return M
