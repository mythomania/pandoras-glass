-- The interface for showing a formatted text (ui.page_description.FormattedTextElement) in a window, for ui.window_renderer.
local documents = require("documents.document")
--: local elements = require("ui.elements")
local persistent_state = require("ui.persistent_state")
local pixel_images = require("draw.pixel_image")
local search = require("ui.search")
local style_sheets = require("ui.style_sheets")
--: local window_styles = require("ui.window_styles")

local M = {}

-- Gets a kind of ui.formatted_text_styles, and the path of a link in ui.interaction_state, or nil for the rule without the pointer over the
-- part. Returns nil if the style sheet has no rule for the kind. The rule has no conditional styles.
--: GetPartStyleRule = Function({ String, Optional(String) }, { Optional(style_sheets.StyleRule) })

local FormattedTextView = {} --: is_interface(FormattedTextView)

-- Called each time the page is described. block_gap_rem: the space between the blocks, or nil for the default.
function FormattedTextView.update_formatted_text(content_blocks, inherited_text_style, rem_px, block_gap_rem, get_part_style_rule)
	--: is(content_blocks, List(documents.DocumentBlock)); is(inherited_text_style, window_styles.InheritedTextStyle); is(rem_px, Number); is(block_gap_rem, Optional(Number)); is(get_part_style_rule, GetPartStyleRule)
	--: returns()
end
-- The element is as high as its content. The view around it scrolls.
function FormattedTextView.create_formatted_text_element(element_key)
	--: is(element_key, String)
	--: returns(elements.Element)
end
function FormattedTextView.get_searchable_formatted_text()
	--: returns(Optional(search.SearchableContent))
end

-- What a view needs to know about its place in a window. formatted_text_path: the path of its element in window_ui_state.
--: FormattedTextPlacement = {
--:   window_user_preferences = elements.UserPreferences, window_ui_state = persistent_state.UiState, formatted_text_path = String,
--:   open_link_url = Function({ String }, {}), get_picture_by_name = Function({ String }, { pixel_images.PixelImage }),
--: }
--: is_data_type(FormattedTextPlacement)
--: CreateFormattedTextView = Function({ FormattedTextPlacement }, { FormattedTextView })
-- For options of constructors that create windows.
--: FormattedTextViewDependency = { formatted_text_view_constructor = CreateFormattedTextView }
--: is_data_type(FormattedTextViewDependency)

M.FormattedTextView = FormattedTextView

return M
