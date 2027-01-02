-- Suggests emoji while a shortcode is typed (writing.language_assistant): after ":" and at least two characters of a shortcode. Finds no problems.
--
-- It takes changes as edits and keeps the text as a text.piece_tree, so neither a change nor a suggestion costs more in a longer text.
local language_assistants = require("writing.language_assistant")
local pieces = require("text.piece_tree")
local results = require("results")
local emoji_shortcode_lists = require("writing.emoji_shortcode_list")

local M = {}

local MIN_TYPED_EMOJI_SHORTCODE_BYTE_COUNT = 2

-- is_byte_offset_in_source_code(byte_offset): whether the text there is code, where nothing is suggested.
--: EmojiShortcodeAssistantDependencies = {
--:   is_byte_offset_in_source_code = Function({ Number }, { Boolean }), load_emoji_shortcode_list = Function({}, { emoji_shortcode_lists.EmojiShortcodeList }),
--:   now_ms = Function({}, { Number }), schedule = Function({ Function({}, {}), Optional(Number) }, {}),
--: }
--: is_data_type(EmojiShortcodeAssistantDependencies)
--: extends(EmojiShortcodeAssistantDependencies, emoji_shortcode_lists.EmojiShortcodeListDependency)
--: extends(EmojiShortcodeAssistantDependencies, results.EventLoop)

local function list_emoji_shortcode_completions(dependencies, relative_path, content, byte_offset)
	--: is(dependencies, EmojiShortcodeAssistantDependencies); is(relative_path, String); is(content, pieces.PieceTree); is(byte_offset, Number)
	--: returns(List(language_assistants.Completion))
	local completions = {} --: is(completions, List(language_assistants.Completion))
	local line_start = math.max(0, byte_offset - 200)
	local text_before_colon, typed_shortcode_start = pieces.get_text_range(content, line_start, byte_offset):match("^(.*):([%w_+%-]*)$")
	if not text_before_colon or not typed_shortcode_start or #typed_shortcode_start < MIN_TYPED_EMOJI_SHORTCODE_BYTE_COUNT or not emoji_shortcode_lists.can_emoji_shortcode_follow_text(text_before_colon) then return completions end
	local colon_byte_offset = byte_offset - #typed_shortcode_start - 1
	if dependencies.is_byte_offset_in_source_code(colon_byte_offset) then return completions end
	typed_shortcode_start = typed_shortcode_start:lower()
	local emoji_shortcode_list = dependencies.load_emoji_shortcode_list()
	local sorted_emoji_shortcodes = emoji_shortcode_list.sorted_emoji_shortcodes
	local low, high = 1, #sorted_emoji_shortcodes + 1
	while low < high do
		local middle = math.floor((low + high) / 2)
		if (sorted_emoji_shortcodes[middle] or "") < typed_shortcode_start then low = middle + 1 else high = middle end
	end
	-- One suggestion for each emoji, by the first of its shortcodes that fits. Skin tones only once they're asked for, as each would be there six times.
	local includes_skin_tone_shortcodes, is_emoji_suggested = typed_shortcode_start:find("_t") ~= nil, {} --: is(is_emoji_suggested, Set(String))
	local emoji_shortcode = sorted_emoji_shortcodes[low]
	while emoji_shortcode and emoji_shortcode:sub(1, #typed_shortcode_start) == typed_shortcode_start do
		local emoji = emoji_shortcode_list.emoji_by_shortcode[emoji_shortcode]
		if emoji and not is_emoji_suggested[emoji] and (includes_skin_tone_shortcodes or not emoji_shortcode:find("_tone%d")) then
			is_emoji_suggested[emoji] = true
			-- The label starts with what is typed, which the suggestions are filtered by while more is typed.
			completions[#completions + 1] = { label = ":" .. emoji_shortcode .. ": " .. emoji, explanation = nil, file_edits = { { relative_path = relative_path, start_byte = colon_byte_offset, end_byte = byte_offset, new_text = emoji } } }
		end
		low = low + 1
		emoji_shortcode = sorted_emoji_shortcodes[low]
	end
	return completions
end

function M.create_emoji_shortcode_language_assistant(dependencies)
	--: is(dependencies, EmojiShortcodeAssistantDependencies)
	--: returns(language_assistants.LanguageAssistant)
	local is_closed = false
	local function create_open_text(relative_path, content)
		--: is(relative_path, String); is(content, pieces.PieceTree)
		--: returns(language_assistants.OpenText)
		local is_outdated = false
		local function deliver_open_text_with_new_content(new_content, callback)
			--: is(new_content, pieces.PieceTree); is(callback, results.ResultCallback(language_assistants.OpenText))
			--: returns(results.Operation)
			is_outdated = true
			return results.deliver_later(dependencies, callback, results.success(create_open_text(relative_path, new_content)))
		end
		return { relative_path = relative_path, content = nil, list_problems = function(callback)
			return results.deliver_later(dependencies, callback, results.success({}))
		end, replace_content = function(new_content, callback)
			if is_outdated or is_closed then return results.deliver_later(dependencies, callback, results.failed("this text was changed or closed since")) end
			return deliver_open_text_with_new_content(pieces.from_text(new_content), callback)
		end, apply_text_edits = function(text_edits, callback)
			if is_outdated or is_closed then return results.deliver_later(dependencies, callback, results.failed("this text was changed or closed since")) end
			-- All refer to the content before the first, so the last one is applied first.
			local new_content = content
			for i = #text_edits, 1, -1 do
				local text_edit = text_edits[i]
				if text_edit then new_content = pieces.replace_text_range(new_content, text_edit.start_byte, text_edit.end_byte, text_edit.new_text) end
			end
			return deliver_open_text_with_new_content(new_content, callback)
		end, complete = function(byte_offset, callback)
			if is_outdated or is_closed then return results.deliver_later(dependencies, callback, results.failed("this text was changed or closed since")) end
			return results.deliver_later(dependencies, callback, results.success(list_emoji_shortcode_completions(dependencies, relative_path, content, byte_offset)))
		end, close = function(callback)
			is_outdated = true
			return results.deliver_later(dependencies, callback, results.success_without_value)
		end, find_definitions = nil, find_references = nil, explain = nil, rename = nil }
	end
	return { open = function(text_to_open, callback)
		if is_closed then return results.deliver_later(dependencies, callback, results.failed("it's closed")) end
		return results.deliver_later(dependencies, callback, results.success(create_open_text(text_to_open.relative_path, pieces.from_text(text_to_open.content))))
	end, close = function(callback)
		is_closed = true
		return results.deliver_later(dependencies, callback, results.success_without_value)
	end }
end

return M
