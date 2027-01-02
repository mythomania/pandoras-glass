-- The elements that describe a UI, as data. There are four kinds, and parts, whose elements are created on demand. See "Elements" in
-- docs/ui.md.
local item_queries = require("ui.item_queries")
local scroll_bars = require("ui.bar")
local syntax_highlighter = require("writing.syntax_highlighter")
local controls = require("ui.control")
local blend_modes = require("draw.blend")
local display_lists = require("draw.display_list")
local text_editors = require("text.editor")
local style_sheets = require("ui.style_sheets")
local text_layouts = require("text.layout")
local scroll_positions = require("ui.scroll_position")
local interaction_states = require("ui.interaction_state")
local timers = require("ui.timer")

local M = {}

-- The preferences of the user.
-- get_text_style(size, weight): returns a text style, scaled by the user's text size. weight: 400 by default. Any other raises an error
-- unless has_font_weights is true.
-- find_text_style_in_font(size, font): font: "fixed" for a monospace font, or a family name. Returns nil if the font isn't available.
-- em_px: the unit of lengths in style sheets: the size of normal text without the scale factor of the user's fonts. nil: that of
-- get_text_style(16).
-- prefers_dark_colors, has_no_hover: nothing detects these yet.
local UserPreferences = {} --: is_interface(UserPreferences)
UserPreferences.em_px = {} --: is_interface_field(UserPreferences.em_px, Optional(Number))
function UserPreferences.get_text_style(size, weight)
	--: is(size, Number); is(weight, Optional(Number))
	--: returns(text_layouts.TextStyle)
end
UserPreferences.find_text_style_in_font = {} --: is_interface_field(UserPreferences.find_text_style_in_font, Optional(Function({ Number, String }, { Optional(text_layouts.TextStyle) })))
UserPreferences.has_font_weights = {} --: is_interface_field(UserPreferences.has_font_weights, Optional(Boolean))
UserPreferences.is_right_to_left = {} --: is_interface_field(UserPreferences.is_right_to_left, Boolean)
UserPreferences.prefers_dark_colors = {} --: is_interface_field(UserPreferences.prefers_dark_colors, Optional(Boolean))
UserPreferences.prefers_reduced_motion = {} --: is_interface_field(UserPreferences.prefers_reduced_motion, Optional(Boolean))
UserPreferences.has_no_hover = {} --: is_interface_field(UserPreferences.has_no_hover, Optional(Boolean))

-- Layouts ask the children for their widths, measure them in the available space, and set their positions.
-- max_overscroll_before, max_overscroll_after: how far a view can scroll beyond its first and last item. horizontal_scroll_position: set
-- for layouts that scroll horizontally, which store their position there.
--: AvailableSpace = {
--:   horizontal_scroll_position = Optional(Number), width = Number, height = Optional(Number), is_right_to_left = Boolean, max_overscroll_before = Optional(Number), max_overscroll_after = Optional(Number),
--: }
-- get_content_height(): for a view with reports_content_height whose content is less high than the view, the height of the content.
-- get_min_and_empty_width(): GroupElement.min_width_px, and the width of the group without content.
--: LayoutChild = {
--:   measure_intrinsic_widths = Method({}, { Number, Number }), get_min_and_empty_width = Method({}, { Optional(Number), Number }),
--:   get_content_height = Method({}, { Optional(Number) }), measure = Method({ Number, Optional(Number) }, { Number, Number }),
--:   set_position = Method({ Number, Number }, {}),
--: }
-- Views create a child when it's requested.
local LayoutChildren = {} --: is_interface(LayoutChildren)
LayoutChildren.count = {} --: is_interface_field(LayoutChildren.count, Number)
function LayoutChildren.get_child(index)
	--: is(index, Number)
	--: returns(LayoutChild)
end
local LayoutManager = {} --: is_interface(LayoutManager)
function LayoutManager.measure_intrinsic_widths(children)
	--: is(children, LayoutChildren)
	--: returns(Number, Number)
end
function LayoutManager.place_children(children, available_space)
	--: is(children, LayoutChildren); is(available_space, AvailableSpace)
	--: returns(Number, Number)
end

-- place_visible_items(items, space, index, offset): places the visible items, starting with this item at this offset. An offset of
-- math.huge means the end. Returns the index and the offset of the first visible item.
-- find_item_delta_for_key(key, space, visible_count, index, count): returns by how many items a key moves, or nil. index: that of the
-- active item, or 0.
-- leading_space_px, trailing_space_px: the space before the first and after the last item.
local ScrollingLayout = {} --: is_interface(ScrollingLayout)
ScrollingLayout.leading_space_px = {} --: is_interface_field(ScrollingLayout.leading_space_px, Optional(Number))
ScrollingLayout.trailing_space_px = {} --: is_interface_field(ScrollingLayout.trailing_space_px, Optional(Number))
function ScrollingLayout.place_visible_items(items, available_space, first_index, first_offset)
	--: is(items, LayoutChildren); is(available_space, AvailableSpace); is(first_index, Number); is(first_offset, Number)
	--: returns(Number, Number)
end
function ScrollingLayout.find_item_delta_for_key(key_name, available_space, visible_count, active_index, item_count)
	--: is(key_name, String); is(available_space, AvailableSpace); is(visible_count, Number); is(active_index, Number); is(item_count, Number)
	--: returns(Optional(Number))
end

-- The state of the nearest enclosing element with a `control`, for drawings. is_focused: also true for the active item of a focused view.
-- visible_box, pixels_per_unit: only for drawings with needs_visible_box: the visible area, and device pixels per logical pixel.
--: DrawingStatus = {
--:   visible_box = Optional(controls.Box), pixels_per_unit = Optional(Number), is_focused = Boolean, is_focused_by_keyboard = Boolean,
--:   is_hovered = Boolean, is_pressed = Boolean,
--: }

-- For a group that is drawn above everything else, such as a menu that is described inside of its button. It takes up no space in the
-- surrounding layout, but keeps its place there for the focus, keys and order.
-- measure_and_place(child, anchor_box, space): anchor_box: the box of the nearest enclosing element with a `control`. space: that of the
-- whole UI.
-- on_outside_press: called when something outside was pressed. Returns whether the press should still have its usual effect.
-- If on_outside_press is set or the control is modal, nothing outside receives pointer events, and Tab stays inside. Keys that nothing
-- inside handles are never passed on to the enclosing elements.
--: OverlayPlacement = {
--:   measure_and_place = Function({ LayoutChild, controls.Box, AvailableSpace }, {}), on_outside_press = Optional(Function({}, { Boolean })),
--: }
--: is_data_type(OverlayPlacement)

-- What a text field shows in addition to its text. Compared by identity.
-- should_wrap_lines: if false, long lines scroll horizontally. has_indentation_guides: vertical lines for the levels of indentation.
-- has_selection_match_highlights: mark other occurrences of the selected text.
-- is_cursor_position_visible, is_cursor_position_always_visible: show line and column, also without the pointer over the text. Only for
-- pages (page/edited.js), because windows show them beside their name.
--: TextFieldDisplayOptions = {
--:   should_wrap_lines = Boolean, has_indentation_guides = Boolean, has_visible_whitespace = Boolean, has_selection_match_highlights = Boolean, is_cursor_position_visible = Boolean,
--:   is_cursor_position_always_visible = Boolean,
--: }
-- key: identifies the element among its siblings. The scroll position and the focus are stored under it. Without a key, the position among
-- the siblings identifies the element, and nothing is stored.
-- highlighted_ranges: without an editor, ranges with another color from highlight_colors, or in bold or italic (ui.code_colors). They must
-- be sorted and not overlap.
-- editor: displays a text field, with selection and caret. A multiline field must be inside of a view. editor_revision: must change with
-- anything in the editor.
-- highlight_colors: by the names of the syntax highlighting. highlight_revision: must change with anything in the colors.
-- line_number_color: nil for no line numbers. selection_outline_color: nil for no line around selected text.
-- should_fill_width: use the full width, like a paragraph, instead of the width of the longest line. is_single_line: don't wrap the text,
-- and cut it off if it doesn't fit.
--: TextElement = {
--:   discriminator = "text", display_options = Optional(TextFieldDisplayOptions), key = Optional(String), control = Optional(controls.ControlProperties),
--:   text = String, highlighted_ranges = Optional(List(syntax_highlighter.HighlightedRange)), style = text_layouts.TextStyle, color = Number,
--:   editor = Optional(text_editors.TextEditor), editor_revision = Optional(Number), highlight_colors = Optional(Map(String, Number)), highlight_revision = Optional(Number),
--:   line_number_color = Optional(Number), selection_color = Optional(Number), selection_outline_color = Optional(Number), caret_color = Optional(Number),
--:   horizontal_scroll_bar = Optional(scroll_bars.ScrollBarState), should_fill_width = Optional(Boolean), is_single_line = Optional(Boolean), text_halo = Optional(display_lists.Halo),
--: }
-- Draws in a rectangle of this size. It's only called again if the function, the arguments, the size or the status have changed, so it must
-- not be a function that is created with the element.
--: DrawFunction = Function({ display_lists.DisplayList, Number, Number, List(Number), DrawingStatus }, {})
-- width, height: 0 for all available space.
-- needs_visible_box: the function receives the visible area in its status, and is called again when that changes.
-- background_corner_radius: the drawing is the background of the elements on it, a rectangle with this corner radius. In a popup,
-- backdrop.backdrop_renderer changes what is behind it.
--: DrawingElement = {
--:   discriminator = "drawing", key = Optional(String), control = Optional(controls.ControlProperties), draw = DrawFunction, draw_arguments = List(Number),
--:   width = Number, height = Number, needs_visible_box = Optional(Boolean), background_corner_radius = Optional(Number),
--: }
--: is_data_type(DrawingElement)
-- Drawn behind a group at the position and size of the window, but only visible where the group is.
--: GroupBackdrop = { draw = DrawFunction, draw_arguments = List(Number) }
--: is_data_type(GroupBackdrop)
-- Draws the group as one picture with these effects, as in ui.style_sheets, but with lengths in logical pixels. The layout doesn't change,
-- so the picture can overlap its siblings.
--: GroupEffects = {
--:   backdrop = Optional(GroupBackdrop), opacity = Optional(Number), rotation_radians = Optional(Number), scale = Optional(Number),
--:   blend_mode = Optional(blend_modes.BlendMode), clip_shape = Optional(style_sheets.ClipShape),
--: }
-- Clips the content to the box of the group without its border, with rounded corners. Drawings that are direct children aren't clipped.
--: ClipBorder = { border_width_px = Number, corner_radius_px = Number }
-- should_block_key_propagation: a key that nothing inside handles isn't passed on to the enclosing elements, but only to the shortcuts of
-- the window.
-- is_merged_with_inner_control: the group counts as the same element as the one inside with a `control`: a press anywhere in the group is
-- for it, and drawings in the group receive its status.
-- is_hover_tracked: ui.interaction_state tracks whether the pointer is over the group, although it has no `control`.
-- has_initial_focus: when a window opens and no element has or requests the focus, the first focusable element in this group gets it.
-- is_drawn_last: draw it above all others. empty_width_px: its width without content.
--: GroupElement = {
--:   should_block_key_propagation = Optional(Boolean), discriminator = "group", key = Optional(String), control = Optional(controls.ControlProperties),
--:   children = List(Element), layout_manager = LayoutManager, overlay = Optional(OverlayPlacement), is_merged_with_inner_control = Optional(Boolean),
--:   is_hover_tracked = Optional(Boolean), min_width_px = Optional(Number), empty_width_px = Optional(Number), clip_border = Optional(ClipBorder), effects = Optional(GroupEffects),
--:   is_drawn_last = Optional(Boolean), has_initial_focus = Optional(Boolean),
--: }
-- scroll_position: from ui.persistent_state, for views that share one. nil: the view has its own. scroll_bar_state: receives the visible
-- range. create_placeholder(index): receives the index as text, and returns the element for an item that isn't loaded yet.
-- should_fit_content: as high as the content, up to the available height, and as wide as the preferred width of the first item.
-- reports_content_height: has the height that it's given, and reports that of its content (LayoutChild.get_content_height), so that the
-- enclosing layout is updated when it changes.
-- anchored_style_sheet: something above the view can change its height. The visible content then stays in the same place of the window, so
-- that the user doesn't press something else by accident. This requires that the root or a part with is_page_root was created again, and
-- that neither this style sheet nor the size of the window has changed. Otherwise, only the style above has changed, for example because of
-- the pointer, and the content moves along as in a page.
-- single_element: the content of a view from create_single_element_view().
--: ViewElement = {
--:   discriminator = "view", single_element = Optional(Element), should_fit_content = Optional(Boolean), reports_content_height = Optional(Boolean),
--:   anchored_style_sheet = Optional(style_sheets.StyleSheet), key = Optional(String), control = Optional(controls.ControlProperties),
--:   scroll_position = Optional(scroll_positions.ScrollPosition), scroll_bar_state = Optional(scroll_bars.ScrollBarState), create_placeholder = Optional(Function({ String }, { Element })),
--:   item_source = controls.ItemSource, create_item_element = Function({ String }, { Element }), scrolling_layout = ScrollingLayout,
--: }
--: is_data_type(ViewElement)
-- The state of a UI that is embedded in a part. The names of its state start at the part, as if it was the root of a window
-- (ui.persistent_state). Another embedded UI needs another key.
-- is_quiet: nothing inside can request the focus, unless the focus is already inside. Only the user can move it there.
-- part_path: the path of the part while it exists, set by ui.element_tree.
--: NestedUiContext = {
--:   set_stroke_phase = Optional(Function({ controls.StrokePhase }, {})), part_path = Optional(String), is_quiet = Boolean,
--:   get_scroll_position = Function({ String }, { scroll_positions.ScrollPosition }), discard_state = Function({ String }, {}), interaction_state = interaction_states.InteractionState, timer_queue = timers.TimerQueue,
--:   item_query_queue = item_queries.ItemQueryQueue,
--: }
--: is_data_type(NestedUiContext)
-- create_element(argument): only called again if the function or the argument has changed, or something that it has read.
--: PartElement = {
--:   nested_ui_context = Optional(NestedUiContext), discriminator = "part", is_page_root = Optional(Boolean), key = Optional(String),
--:   control = Optional(controls.ControlProperties), create_element = Function({ String }, { Element }), argument = String,
--: }
--: Element = OneOf(TextElement, DrawingElement, GroupElement, ViewElement, PartElement)

function M.create_part(key, create_element, argument)
	--: is(key, String)
	--: is(create_element, Function({ String }, { Element }))
	--: is(argument, Optional(String))
	--: returns(PartElement)
	return { discriminator = "part", key = key, create_element = create_element, argument = argument or "" }
end

-- The items of a view with a single element.
local SINGLE_ITEM_SOURCE = { count_items = function() return 1 end, find_key_at = function() return "all" end, find_index_of = function(key) return 1, key == "all" end,
	get_name = function() return "" end }
--: is(SINGLE_ITEM_SOURCE, controls.ItemSource)
local function create_empty_drawing()
	--: returns(Element)
	return { discriminator = "drawing", width = 0, height = 0, draw = function() end, draw_arguments = {} }
end

function M.create_single_element_view(element, scrolling_layout, scroll_bar_state, should_fit_content, anchored_style_sheet)
	--: is(anchored_style_sheet, Optional(style_sheets.StyleSheet))
	--: is(element, Element)
	--: is(scrolling_layout, ScrollingLayout)
	--: is(scroll_bar_state, scroll_bars.ScrollBarState)
	--: is(should_fit_content, Boolean)
	--: returns(Element)
	return { discriminator = "view", key = "all", single_element = element, item_source = SINGLE_ITEM_SOURCE, create_item_element = create_empty_drawing, scrolling_layout = scrolling_layout, scroll_bar_state = scroll_bar_state, should_fit_content = should_fit_content, anchored_style_sheet = anchored_style_sheet }
end

M.UserPreferences = UserPreferences
M.LayoutChildren = LayoutChildren
M.LayoutManager = LayoutManager
M.ScrollingLayout = ScrollingLayout

return M
