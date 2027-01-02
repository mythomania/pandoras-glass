-- All that helps with the text of an open file: the checkers (pdog.startup.text_checkers), what knows its language (pdog.startup.code_help), and for prose emoji shortcodes (pdog.startup.emoji_shortcodes).
--
--   text_assistance(check_text, help_with_code, emoji_shortcode_implementations, event_loop) -> help(around, field), for pdog.viewers.text.
--     check_text, help_with_code: what text_checkers and code_help give; nil where the system doesn't say which programs it has
local emoji_shortcodes = require("pdog.startup.emoji_shortcodes")
local fields = require("ui.text_field")
local results = require("results")
local text_help = require("pdog.text_help")
local typed_text_replacers = require("writing.typed_text_replacer")
local typed_text_suggesters = require("writing.typed_text_suggester")
local way = require("pdog.viewer")

return function(check_text, help_with_code, emoji_shortcode_implementations, event_loop)
	--: is(check_text, Optional(Function({ way.ViewerContext, fields.Field }, {}))); is(help_with_code, Optional(Function({ way.ViewerContext, fields.Field }, {})))
	--: is(emoji_shortcode_implementations, emoji_shortcodes.EmojiShortcodeImplementations); is(event_loop, results.EventLoop)
	local no_typed_text_replacers = {} --: is(no_typed_text_replacers, List(typed_text_replacers.TypedTextReplacer))
	return function(around, field)
		--: is(around, way.ViewerContext); is(field, fields.Field)
		if check_text then check_text(around, field) end
		if help_with_code then help_with_code(around, field) end
		if around.is_derived then return end
		-- In the order in which they're asked.
		local typed_text_replacers_of_field = { emoji_shortcode_implementations.create_emoji_shortcode_replacer() } --: is(typed_text_replacers_of_field, List(typed_text_replacers.TypedTextReplacer))
		local typed_text_suggesters_of_field = { emoji_shortcode_implementations.create_emoji_shortcode_suggester() } --: is(typed_text_suggesters_of_field, List(typed_text_suggesters.TypedTextSuggester))
		local function get_typing_help_settings() return around.get_theme("text", around.resource).help end
		field:set_typed_text_assistance({ list_typed_text_replacers = function()
			if get_typing_help_settings().replace_text_while_typing then return typed_text_replacers_of_field end
			return no_typed_text_replacers
		end, typed_text_suggesters = typed_text_suggesters_of_field, is_typed_text_assistance_wanted = function()
			local typing_help_settings = get_typing_help_settings()
			return typing_help_settings.replace_text_while_typing or typing_help_settings.completion
		end, now_ms = event_loop.now_ms, schedule = event_loop.schedule })
		if not field.code_options then text_help(around, event_loop, field, "text"):set_typed_text_suggestion_source(function(caret) return field:list_typed_text_suggestions(caret) end) end
	end
end
