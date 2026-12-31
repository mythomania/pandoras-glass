-- The elements that describe a UI, as plain data: four kinds, and parts, which are created when needed. docs/ui.md, "Elements".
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

-- The user's preferences.
--   style(size, weight): a text style, scaled by the user's text size. weight: 400 if nil; any other is an error unless has_weights is true.
--   lettered(size, letters): the same in another font: "fixed" for monospace, or a family name. nil if unavailable.
--   em: the length that looks are measured in: the height of normal text without the factor of the user's fonts. nil: that of style(16).
--   rtl: right-to-left. dark: prefers dark colors. still: prefers reduced motion. no_hover: no pointer that can hover. Nothing detects these last three yet.
--: UserPreferences = {
--:   em_px = Optional(Number), get_text_style = Function({ Number, Optional(Number) }, { text_layouts.TextStyle }),
--:   find_text_style_in_font = Optional(Function({ Number, String }, { Optional(text_layouts.TextStyle) })), has_font_weights = Optional(Boolean), is_right_to_left = Boolean,
--:   prefers_dark_colors = Optional(Boolean), prefers_reduced_motion = Optional(Boolean), has_no_hover = Optional(Boolean),
--: }

-- An arrangement asks children for their widths, measures them in the available room and places them.
-- over, under: how far a view can scroll beyond its first and last item. x: the horizontal position (place.At); horizontally scrolling arrangements store it there, others get nil.
--: AvailableSpace = {
--:   horizontal_scroll_position = Optional(Number), width = Number, height = Optional(Number), is_right_to_left = Boolean, max_overscroll_before = Optional(Number), max_overscroll_after = Optional(Number),
--: }
-- content(): for a view with `ends`, the height of its content if that is less than its own. least(): the group's guaranteed width (Group.least), if any, and its width when empty.
--: LayoutChild = {
--:   measure_intrinsic_widths = Method({}, { Number, Number }), get_min_and_empty_width = Method({}, { Optional(Number), Number }),
--:   get_content_height = Method({}, { Optional(Number) }), measure = Method({ Number, Optional(Number) }, { Number, Number }),
--:   set_position = Method({ Number, Number }, {}),
--: }
-- Children by number. Views create them on request.
--: LayoutChildren = { count = Number, get_child = Function({ Number }, { LayoutChild }) }
--: LayoutManager = {
--:   measure_intrinsic_widths = Function({ LayoutChildren }, { Number, Number }),
--:   place_children = Function({ LayoutChildren, AvailableSpace }, { Number, Number }),
--: }

-- fill(items, room, index, offset): places the visible items, and returns the first of them and its offset. An offset of math.huge means the end.
-- lead, tail: space before the first and after the last item. by(key, room, seen, index, count): computes Key.by. seen: how many items are visible. index: the active item, or 0.
--: ScrollingLayout = {
--:   leading_space_px = Optional(Number), trailing_space_px = Optional(Number),
--:   place_visible_items = Function({ LayoutChildren, AvailableSpace, Number, Number }, { Number, Number }),
--:   find_item_delta_for_key = Function({ String, AvailableSpace, Number, Number, Number }, { Optional(Number) }),
--: }

-- The state of the nearest enclosing element with `is`, for drawings. focused: also for the active item of a focused view. by_key: focused with Tab.
-- seen, scale: only for `parted` drawings: the visible area, and device pixels per logical pixel.
--: DrawingStatus = {
--:   visible_box = Optional(controls.Box), pixels_per_unit = Optional(Number), is_focused = Boolean, is_focused_by_keyboard = Boolean,
--:   is_hovered = Boolean, is_pressed = Boolean,
--: }

-- For a group drawn above everything else. It takes no space in the arrangement where it's described, but keeps its place there for focus, keys and order: a menu is described inside
-- its button.
--   put(child, around, room): measures and places it. around: the box of the nearest enclosing element with `is`. room: that of the whole UI.
--   away(): something outside was pressed. Returns whether that press still reaches what is there.
--   With away, or if modal, nothing outside receives pointer input, and Tab stays inside. Unhandled keys never go to enclosing elements.
--: OverlayPlacement = {
--:   measure_and_place = Function({ LayoutChild, controls.Box, AvailableSpace }, {}), on_outside_press = Optional(Function({}, { Boolean })),
--: }

-- key: identity among siblings; scroll position and focus are stored under it. Without a key, the position among siblings is used and nothing is stored.
-- editor: the text field to show, with selection and caret. A field of several lines needs a view around it (arrange.whole). stamp: must change with anything in the editor.
-- selection: what is behind selected text; selection_line: of a line around that, or nil for none.
-- colors: by the names that the editor's coloring uses. colored: must change with anything in colors. numbers: the color of the line numbers, or nil for none.
-- marks: without an editor: what has another color, by `colors`, or is bold or italic, by ui.code_colors' emphasis. In order, and not overlapping.
-- wide: takes the full available width, like a paragraph, instead of that of its longest line. whole: stays on one line, and is cut off if it doesn't fit.
-- What a field shows besides its text, and how. wraps: whether long lines are wrapped; otherwise they're scrolled sideways. guides: vertical lines for the levels of indentation.
-- spaces: spaces and tabs are visible. same: other places with the selected text are marked. place, place_stays: line and column are shown, and also without the pointer over the text; only for
-- pages (page/edited.js), as a window has them beside its name. Compared by identity.
--: TextFieldDisplayOptions = {
--:   should_wrap_lines = Boolean, has_indentation_guides = Boolean, has_visible_whitespace = Boolean, has_selection_match_highlights = Boolean, is_cursor_position_visible = Boolean,
--:   is_cursor_position_always_visible = Boolean,
--: }
--: TextElement = {
--:   discriminator = "text", display_options = Optional(TextFieldDisplayOptions), key = Optional(String), control = Optional(controls.ControlProperties),
--:   text = String, highlighted_ranges = Optional(List(syntax_highlighter.HighlightedRange)), style = text_layouts.TextStyle, color = Number,
--:   editor = Optional(text_editors.Editor), editor_revision = Optional(Number), highlight_colors = Optional(Map(String, Number)), highlight_revision = Optional(Number),
--:   line_number_color = Optional(Number), selection_color = Optional(Number), selection_outline_color = Optional(Number), caret_color = Optional(Number),
--:   horizontal_scroll_bar = Optional(scroll_bars.ScrollBarState), should_fill_width = Optional(Boolean), is_single_line = Optional(Boolean), text_halo = Optional(display_lists.Halo),
--: }
-- draw(list, w, h, args, status): called again only if draw, args, the size or the status changed, so draw must not be a function created in the part. w, h: 0 for all available space.
-- ground: it's the background of what stands on it, a rectangle with corners of that radius. In a popup, what lies behind it is changed as the look says (backdrop.backdrop_renderer).
-- parted: it gets the visible area and is called again when that changes.
--: DrawFunction = Function({ display_lists.DisplayList, Number, Number, List(Number), DrawingStatus }, {})
--: DrawingElement = {
--:   discriminator = "drawing", key = Optional(String), control = Optional(controls.ControlProperties), draw = DrawFunction, draw_arguments = List(Number),
--:   width = Number, height = Number, needs_visible_box = Optional(Boolean), background_corner_radius = Optional(Number),
--: }
-- one: treated as the same as the element inside that has `is`: presses anywhere in the group reach it, and drawings in the group get its status. felt: ui.interaction_state tracks whether the
-- pointer is over it, although it has no `is`.
-- clip: cuts off content at the group's box, minus a border on all sides and with rounded corners. Drawings that are direct children aren't clipped.
-- as: draws the group as one picture that is transparent, rotated (radians), scaled, blended or cut as in ui.style_sheets, with radii in logical pixels. Its layout doesn't change, and it can
-- overlap its neighbors.
-- under: drawn behind it at the size and position of the window, but only visible where the picture is.
--: GroupBackdrop = { draw = DrawFunction, draw_arguments = List(Number) }
-- ends_keys: a key that nothing in it handles isn't passed on to what is around it, only to what is bound for the whole window.
-- begins: when a window opens and nothing has or requests the focus, the first focusable element in here gets it. last: drawn above all others. bare: its width when empty, in logical pixels.
--: GroupEffects = {
--:   backdrop = Optional(GroupBackdrop), opacity = Optional(Number), rotation_radians = Optional(Number), scale = Optional(Number),
--:   blend_mode = Optional(blend_modes.BlendMode), clip_shape = Optional(style_sheets.ClipShape),
--: }
--: ClipBorder = { border_width_px = Number, corner_radius_px = Number }
--: GroupElement = {
--:   should_block_key_propagation = Optional(Boolean), discriminator = "group", key = Optional(String), control = Optional(controls.ControlProperties),
--:   children = List(Element), layout_manager = LayoutManager, overlay = Optional(OverlayPlacement), is_merged_with_inner_control = Optional(Boolean),
--:   is_hover_tracked = Optional(Boolean), min_width_px = Optional(Number), empty_width_px = Optional(Number), clip_border = Optional(ClipBorder), effects = Optional(GroupEffects),
--:   is_drawn_last = Optional(Boolean), has_initial_focus = Optional(Boolean),
--: }
-- place: the scroll position, from ui.persistent_state, for views that share one; otherwise it has its own. bar: receives the visible range. waiting(index): the placeholder for an item that isn't loaded.
-- grows: as high as its content, up to the available height, and as wide as its first item prefers.
-- ends: has the height that it's given, and reports the content's height through content(), so that its surroundings are arranged again when that changes.
-- holds: something above it can change its height. Visible content then stays at the same place in the window, so that the user doesn't press the wrong thing, provided that the root, or what makes a part with is_page, was
-- rebuilt and neither this sheet nor the window's size changed. Otherwise only the look above has changed, for example on hover, and it moves along, as in a page.
-- only: the content of a view with a single element (M.only).
--: ViewElement = {
--:   discriminator = "view", single_element = Optional(Element), should_fit_content = Optional(Boolean), reports_content_height = Optional(Boolean),
--:   anchored_style_sheet = Optional(style_sheets.StyleSheet), key = Optional(String), control = Optional(controls.ControlProperties),
--:   scroll_position = Optional(scroll_positions.ScrollPosition), scroll_bar_state = Optional(scroll_bars.ScrollBarState), create_placeholder = Optional(Function({ String }, { Element })),
--:   item_source = controls.ItemSource, create_item_element = Function({ String }, { Element }), scrolling_layout = ScrollingLayout,
--: }
-- make(given): called again only if make or given changed, or something that it read.
-- guest: what is in this part has a ui.persistent_state of its own, whose names begin at the part, as if it were the root of a window. Another guest needs another key. From ui.persistent_state's guest().
--   is_quiet: nothing in it gets the focus by asking for it, only through the user, or while the focus is in it.
--   at: the path of the part, while it exists; set by ui.element_tree.
--   stroke(how): as its ui.persistent_state's, for a stroke that is made in it.
--: NestedUiContext = {
--:   set_stroke_phase = Optional(Function({ controls.StrokePhase }, {})), part_path = Optional(String), is_quiet = Boolean,
--:   get_scroll_position = Function({ String }, { scroll_positions.ScrollPosition }), discard_state = Function({ String }, {}), interaction_state = interaction_states.InteractionState, timer_queue = timers.TimerQueue,
--:   item_query_queue = item_queries.ItemQueryQueue,
--: }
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

-- The source of a view with a single element.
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

return M
