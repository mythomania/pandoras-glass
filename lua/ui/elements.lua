-- The elements that describe a UI, as plain data: four kinds, and parts, which are created when needed. docs/ui.md, "Elements".
local asking = require("ui.item_queries")
local bars = require("ui.bar")
local colorer = require("writing.syntax_highlighter")
local controls = require("ui.control")
local blends = require("draw.blend")
local display = require("draw.display_list")
local editor = require("text.editor")
local looks = require("ui.style_sheets")
local layouts = require("text.layout")
local place = require("ui.scroll_position")
local states = require("ui.interaction_state")
local timers = require("ui.timer")

local M = {}

-- The user's preferences.
--   style(size, weight): a text style, scaled by the user's text size. weight: 400 if nil; any other is an error unless has_weights is true.
--   lettered(size, letters): the same in another font: "fixed" for monospace, or a family name. nil if unavailable.
--   em: the length that looks are measured in: the height of normal text without the factor of the user's fonts. nil: that of style(16).
--   rtl: right-to-left. dark: prefers dark colors. still: prefers reduced motion. no_hover: no pointer that can hover. Nothing detects these last three yet.
--: Person = {
--:   em = Optional(Number), style = Function({ Number, Optional(Number) }, { layouts.TextStyle }),
--:   lettered = Optional(Function({ Number, String }, { Optional(layouts.TextStyle) })), has_weights = Optional(Boolean), rtl = Boolean,
--:   dark = Optional(Boolean), prefers_reduced_motion = Optional(Boolean), no_hover = Optional(Boolean),
--: }

-- An arrangement asks children for their widths, measures them in the available room and places them.
-- over, under: how far a view can scroll beyond its first and last item. x: the horizontal position (place.At); horizontally scrolling arrangements store it there, others get nil.
--: AvailableSpace = {
--:   x = Optional(Number), w = Number, h = Optional(Number), rtl = Boolean, over = Optional(Number), under = Optional(Number),
--: }
-- content(): for a view with `ends`, the height of its content if that is less than its own. least(): the group's guaranteed width (Group.least), if any, and its width when empty.
--: Child = {
--:   measure_intrinsic_widths = Method({}, { Number, Number }), get_min_and_empty_width = Method({}, { Optional(Number), Number }),
--:   content = Method({}, { Optional(Number) }), measure = Method({ Number, Optional(Number) }, { Number, Number }),
--:   set_position = Method({ Number, Number }, {}),
--: }
-- Children by number. Views create them on request.
--: Items = { count = Number, get_child = Function({ Number }, { Child }) }
--: LayoutManager = {
--:   measure_intrinsic_widths = Function({ Items }, { Number, Number }),
--:   place_children = Function({ Items, AvailableSpace }, { Number, Number }),
--: }

-- fill(items, room, index, offset): places the visible items, and returns the first of them and its offset. An offset of math.huge means the end.
-- lead, tail: space before the first and after the last item. by(key, room, seen, index, count): computes Key.by. seen: how many items are visible. index: the active item, or 0.
--: ScrollingLayout = {
--:   leading_space_px = Optional(Number), tail = Optional(Number),
--:   fill = Function({ Items, AvailableSpace, Number, Number }, { Number, Number }),
--:   find_item_delta_for_key = Function({ String, AvailableSpace, Number, Number, Number }, { Optional(Number) }),
--: }

-- The state of the nearest enclosing element with `is`, for drawings. focused: also for the active item of a focused view. by_key: focused with Tab.
-- seen, scale: only for `parted` drawings: the visible area, and device pixels per logical pixel.
--: Status = {
--:   visible_box = Optional(controls.Box), scale = Optional(Number), focused = Boolean, is_focused_by_keyboard = Boolean,
--:   hovered = Boolean, pressed = Boolean,
--: }

-- For a group drawn above everything else. It takes no space in the arrangement where it's described, but keeps its place there for focus, keys and order: a menu is described inside
-- its button.
--   put(child, around, room): measures and places it. around: the box of the nearest enclosing element with `is`. room: that of the whole UI.
--   away(): something outside was pressed. Returns whether that press still reaches what is there.
--   With away, or if modal, nothing outside receives pointer input, and Tab stays inside. Unhandled keys never go to enclosing elements.
--: Above = {
--:   measure_and_place = Function({ Child, controls.Box, AvailableSpace }, {}), on_outside_press = Optional(Function({}, { Boolean })),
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
--:   wraps = Boolean, guides = Boolean, spaces = Boolean, has_selection_match_highlights = Boolean, is_cursor_position_visible = Boolean,
--:   place_stays = Boolean,
--: }
--: Text = {
--:   discriminator = "text", shows = Optional(TextFieldDisplayOptions), key = Optional(String), is = Optional(controls.ControlProperties),
--:   text = String, marks = Optional(List(colorer.HighlightedRange)), style = layouts.TextStyle, color = Number,
--:   editor = Optional(editor.Editor), stamp = Optional(Number), colors = Optional(Map(String, Number)), colored = Optional(Number),
--:   numbers = Optional(Number), selection = Optional(Number), selection_line = Optional(Number), caret = Optional(Number),
--:   across = Optional(bars.ScrollBarState), wide = Optional(Boolean), is_single_line = Optional(Boolean), halo = Optional(display.Halo),
--: }
-- draw(list, w, h, args, status): called again only if draw, args, the size or the status changed, so draw must not be a function created in the part. w, h: 0 for all available space.
-- ground: it's the background of what stands on it, a rectangle with corners of that radius. In a popup, what lies behind it is changed as the look says (backdrop.backdrop_renderer).
-- parted: it gets the visible area and is called again when that changes.
--: Draw = Function({ display.DisplayList, Number, Number, List(Number), Status }, {})
--: Drawing = {
--:   discriminator = "drawing", key = Optional(String), is = Optional(controls.ControlProperties), draw = Draw, args = List(Number),
--:   w = Number, h = Number, parted = Optional(Boolean), background_corner_radius = Optional(Number),
--: }
-- one: treated as the same as the element inside that has `is`: presses anywhere in the group reach it, and drawings in the group get its status. felt: ui.interaction_state tracks whether the
-- pointer is over it, although it has no `is`.
-- clip: cuts off content at the group's box, minus a border on all sides and with rounded corners. Drawings that are direct children aren't clipped.
-- as: draws the group as one picture that is transparent, rotated (radians), scaled, blended or cut as in ui.style_sheets, with radii in logical pixels. Its layout doesn't change, and it can
-- overlap its neighbors.
-- under: drawn behind it at the size and position of the window, but only visible where the picture is.
--: Under = { draw = Draw, args = List(Number) }
-- ends_keys: a key that nothing in it handles isn't passed on to what is around it, only to what is bound for the whole window.
-- begins: when a window opens and nothing has or requests the focus, the first focusable element in here gets it. last: drawn above all others. bare: its width when empty, in logical pixels.
--: As = {
--:   under = Optional(Under), solid = Optional(Number), turned = Optional(Number), scaled = Optional(Number),
--:   blend = Optional(blends.BlendMode), cut = Optional(looks.Cut),
--: }
--: Clip = { border = Number, corner_radius = Number }
--: Group = {
--:   ends_keys = Optional(Boolean), discriminator = "group", key = Optional(String), is = Optional(controls.ControlProperties),
--:   children = List(Element), arrange = LayoutManager, overlay = Optional(Above), is_merged_with_inner_control = Optional(Boolean),
--:   felt = Optional(Boolean), least = Optional(Number), bare = Optional(Number), clip = Optional(Clip), as = Optional(As),
--:   last = Optional(Boolean), begins = Optional(Boolean),
--: }
-- place: the scroll position, from ui.persistent_state, for views that share one; otherwise it has its own. bar: receives the visible range. waiting(index): the placeholder for an item that isn't loaded.
-- grows: as high as its content, up to the available height, and as wide as its first item prefers.
-- ends: has the height that it's given, and reports the content's height through content(), so that its surroundings are arranged again when that changes.
-- holds: something above it can change its height. Visible content then stays at the same place in the window, so that the user doesn't press the wrong thing, provided that the root, or what makes a part with is_page, was
-- rebuilt and neither this sheet nor the window's size changed. Otherwise only the look above has changed, for example on hover, and it moves along, as in a page.
-- only: the content of a view with a single element (M.only).
--: View = {
--:   discriminator = "view", single_element = Optional(Element), grows = Optional(Boolean), ends = Optional(Boolean),
--:   holds = Optional(looks.Sheet), key = Optional(String), is = Optional(controls.ControlProperties),
--:   scroll_position = Optional(place.ScrollPosition), bar = Optional(bars.ScrollBarState), waiting = Optional(Function({ String }, { Element })),
--:   source = controls.Source, item = Function({ String }, { Element }), fill = ScrollingLayout,
--: }
-- make(given): called again only if make or given changed, or something that it read.
-- guest: what is in this part has a ui.persistent_state of its own, whose names begin at the part, as if it were the root of a window. Another guest needs another key. From ui.persistent_state's guest().
--   is_quiet: nothing in it gets the focus by asking for it, only through the user, or while the focus is in it.
--   at: the path of the part, while it exists; set by ui.element_tree.
--   stroke(how): as its ui.persistent_state's, for a stroke that is made in it.
--: NestedUiContext = {
--:   stroke = Optional(Function({ controls.StrokePhase }, {})), part_path = Optional(String), is_quiet = Boolean,
--:   place = Function({ String }, { place.ScrollPosition }), let_go = Function({ String }, {}), state = states.InteractionState, timers = timers.TimerQueue,
--:   asking = asking.ItemQueryQueue,
--: }
--: Part = {
--:   guest = Optional(NestedUiContext), discriminator = "part", is_page = Optional(Boolean), key = Optional(String),
--:   is = Optional(controls.ControlProperties), make = Function({ String }, { Element }), given = String,
--: }
--: Element = OneOf(Text, Drawing, Group, View, Part)

function M.create_part(key, make, given)
	--: is(key, String)
	--: is(make, Function({ String }, { Element }))
	--: is(given, Optional(String))
	--: returns(Part)
	return { discriminator = "part", key = key, make = make, given = given or "" }
end

-- The source of a view with a single element.
local ONE = { count = function() return 1 end, key_at = function() return "all" end, index_of = function(key) return 1, key == "all" end,
	name = function() return "" end }
--: is(ONE, controls.Source)
local function nothing()
	--: returns(Element)
	return { discriminator = "drawing", w = 0, h = 0, draw = function() end, args = {} }
end

function M.create_single_element_view(el, fill, bar, grows, holds)
	--: is(holds, Optional(looks.Sheet))
	--: is(el, Element)
	--: is(fill, ScrollingLayout)
	--: is(bar, bars.ScrollBarState)
	--: is(grows, Boolean)
	--: returns(Element)
	return { discriminator = "view", key = "all", single_element = el, source = ONE, item = nothing, fill = fill, bar = bar, grows = grows, holds = holds }
end

return M
