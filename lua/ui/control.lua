-- What a control is to the user, and the input that it receives. Independent of appearance, position, fonts and drawing, so it's the same in a window, in a page and in tests.
local scroll_bars = require("ui.bar")
local text_fields = require("ui.text_field")
local data_exchange = require("window.data_exchange")

local M = {}

-- The phases of a gesture that changes several things (ui.persistent_state's set_stroke_phase).
--: StrokePhase = OneOf("started", "finished", "canceled")

--: Box = { x = Number, y = Number, width = Number, height = Number }

-- by: how many items this key moves in the view that receives it, if any; only the arrangement knows. by_then(active): the same, computed from another active item once pending
-- changes are applied. again: a key repeat. time: when it was pressed, in ms. It can be earlier than now, only differences are meaningful, and the clock can restart at 0.
--: Key = {
--:   item_delta = Optional(Number), compute_item_delta_from = Optional(Function({ Optional(String) }, { Optional(Number) })), key_name = Optional(String),
--:   text = Optional(String), is_shift_pressed = Boolean, is_ctrl_pressed = Boolean, is_alt_pressed = Boolean, is_super_pressed = Boolean, is_repeat = Boolean, time_ms = Number,
--: }
-- x, y: in the element's coordinates. device: "mouse", "touch", "pen", "keyboard", or "reader" for a screen reader.
--: PressEvent = { x = Number, y = Number, element_width = Number, element_height = Number, press_count = Number, is_shift_pressed = Boolean, is_ctrl_pressed = Boolean, device = String }

-- The pointer, and the boxes of everything open above the UI, in the same coordinates. in_x, in_y: the pointer in the element's coordinates. there: it was already over the element before it moved.
--: PointerPosition = { x = Number, y = Number, element_x = Number, element_y = Number, open_overlay_boxes = List(Box), was_over_element = Boolean }

-- A pointer held down on an element. ctrl: whether Ctrl was held when it was pressed. start: it was just pressed. ends: it's being released. x, y: can be outside the element.
--: DragEvent = { x = Number, y = Number, element_width = Number, element_height = Number, is_start = Boolean, is_end = Boolean, is_ctrl_pressed = Boolean, device = String }

-- Raw pointer input for an element with input handling of its own, such as a terminal. x, y: in the element's coordinates, also outside it while a button is held. button: "left",
-- "middle" or "right"; nil for wheels and for moves without a button. dx, dy: the distance that a wheel would scroll, else 0. count: consecutive presses including this one.
--: PointerInputType = OneOf("press", "release", "move", "wheel")
--: PointerInput = {
--:   discriminator = PointerInputType, button = Optional(String), x = Number, y = Number, element_width = Number, element_height = Number, scroll_dx = Number, scroll_dy = Number,
--:   press_count = Number, is_shift_pressed = Boolean, is_ctrl_pressed = Boolean, device = String,
--: }

-- The selection of a view, for screen readers. many: multiple selection is possible. keys(): in the order of the view.
--: ItemSelection = { is_multiple = Boolean, list_selected_keys = Function({}, { List(String) }), set_selected_keys = Function({ List(String) }, {}) }

-- The position of a row in a tree: depth from 1, and index among its siblings.
--: TreePosition = { depth = Number, sibling_index = Number, sibling_count = Number }

-- The cells of a table that draws them itself, for screen readers. Rows are numbered from 1 in the whole table and identified by key; most aren't loaded. count_rows(): nil if unknown.
-- row(key), key_at(row): nil if that row isn't loaded. active(): row and column. at(x, y): the cell there, in the table's coordinates.
--: CellDescription = { name = String, is_selected = Boolean, box = Optional(Box) }
--: TableCells = {
--:   count_rows = Function({}, { Optional(Number) }), find_row_index = Function({ String }, { Optional(Number) }),
--:   find_row_key = Function({ Number }, { Optional(String) }), describe_cell = Function({ String, Number }, { Optional(CellDescription) }),
--:   get_active_cell = Function({}, { Optional(String), Optional(Number) }),
--:   find_cell_at = Function({ Number, Number }, { Optional(String), Optional(Number) }),
--: }

-- What an element is to the user, and the input that it accepts.
--   role: an ARIA role. checked: "true", "false" or "mixed". choice: the selection of the items inside. columns: the headings of a table. cells: for a table that draws its own.
--   expanded: whether what it opens is open. popup: the role of that. modal: blocks everything else while it exists. level: for rows of a treegrid.
--   active: the key of the item inside that represents the focus. It's scrolled into view when active or asked changes, and with reveals also in a new view.
--   cursor: a shape as named in window.cursor_theme; nil: the default.
--   cursor_at(x, y): the shape at this point of the element, for one with controls in it that aren't elements, such as a text with folded lines. nil there: as without it
--   scale(): logical pixels for each unit of what it shows, such as a pixel of an image; nil: that has no size of its own.
--   focusable: a Tab stop. asks: it requests the focus now. focused(got, by_key): it gained or lost the focus, by_key: through Tab. stays: pressing it doesn't move the focus, for
--     controls that act on the focused element.
--   key(e): returns whether it handled the key. keeps(e): whether this key goes to `key` before it's used for copying, pasting, menus or Tab. Ctrl+Tab still leaves the element, so
--     that the focus can't get trapped.
--   copy(cut): the text to copy, or nil. offers(cut), takes(given): instead of copy and paste, where the clipboard has more than text. context: a menu was requested by the right button, the menu key or Shift+F10.
--   entered(at), left(): the pointer moved over it or left it.
--   set(so): of one with a press that holds a yes or no (checked is "true" or "false"): makes it that. Only called when it's the other one, so a function that switches it will do. With it, a press
--     that is dragged on over others like it gives them the value that the press gives this one: ui.input, "Painting a value"
--   drag: used instead of press; if both exist, drag begins once the pointer has moved a little. can_drag(): whether dragging is possible now; only together with press.
--   point(p): receives raw pointer input first and returns whether it handled it. After a handled press, it gets everything until that button is released.
--   zoom(dy, x, y): a wheel with Ctrl, or a pinch, that would have scrolled down by dy. The point x, y must stay in place.
--   pan(dx, dy): moves what it shows by this much, along with the pointer, for one that isn't a view; can_pan(): whether that would do something now.
--   frame: of a view: a drag from between its items draws a frame, which chooses what it touches. frame.begins(how) -> whether it does; how: "", "ctrl+" or "shift+". frame.chosen(keys, is_start): the items
--     touched so far; is_start: before the first of them. frame.fill, frame.line: its colors; frame.halo: of a second line inside the first one, where what is behind can have any color. frame.in_items: the items reach across the view, so the frame also begins in one of them, beside what it shows (tree.has_at)
--   bar: a wheel over it scrolls the view of that bar. scrolls: scroll keys scroll the view of that bar, which is inside it. across: a horizontal scroll bar.
--   inner: what is drawn in it without elements, for screen readers only; they are its children. Inner: key: identity among them. is: with a press if it can be pressed. box: where it is in the
--     element, or nil if it isn't visible.
--   says: announced to screen readers when it changes, whoever has the focus.
--: InnerBox = { x = Number, y = Number, width = Number, height = Number }
--: InnerControl = { key = String, control = ControlProperties, box = Optional(InnerBox) }
--: SelectionFrame = {
--:   can_start_in_items = Optional(Boolean), on_cancel = Optional(Function({}, {})), should_start = Function({ String }, { Boolean }),
--:   on_keys_changed = Function({ List(String), Boolean }, {}), fill_color = Number, line_color = Number, inner_line_color = Optional(Number),
--: }
--: ControlProperties = {
--:   set_checked = Optional(Function({ Boolean }, {})), selection_frame = Optional(SelectionFrame), pan_by = Optional(Function({ Number, Number }, {})),
--:   can_pan = Optional(Function({}, { Boolean })), get_pixels_per_unit = Optional(Function({}, { Optional(Number) })), announcement = Optional(String),
--:   list_inner_controls = Optional(Function({}, { List(InnerControl) })), on_pointer_input = Optional(Function({ PointerInput }, { Boolean })),
--:   should_capture_key = Optional(Function({ Key }, { Boolean })), cursor_shape = Optional(String),
--:   find_cursor_shape_at = Optional(Function({ Number, Number }, { Optional(String) })), zoom_at = Optional(Function({ Number, Number, Number }, {})),
--:   is_horizontal = Optional(Boolean), role = String, name = Optional(String), tree_position = Optional(TreePosition), table_cells = Optional(TableCells),
--:   value_text = Optional(String), is_selected = Optional(Boolean), checked_state = Optional(String), is_disabled = Optional(Boolean),
--:   item_selection = Optional(ItemSelection), column_names = Optional(List(String)), is_expanded = Optional(Boolean), popup_role = Optional(String),
--:   is_modal = Optional(Boolean), active_item_key = Optional(String), scroll_request_id = Optional(Number), is_focusable = Optional(Boolean),
--:   is_focus_requested = Optional(Boolean), should_reveal_active_item = Optional(Boolean), should_preserve_focus = Optional(Boolean),
--:   press = Optional(Function({ PressEvent }, {})), open_context_menu = Optional(Function({ PressEvent }, {})),
--:   on_pointer_enter = Optional(Function({ PointerPosition }, {})), on_pointer_leave = Optional(Function({}, {})), on_drag = Optional(Function({ DragEvent }, {})),
--:   can_drag = Optional(Function({}, { Boolean })), wheel_scroll_bar = Optional(scroll_bars.ScrollBarState), key_scroll_bar = Optional(scroll_bars.ScrollBarState),
--:   on_key = Optional(Function({ Key }, { Boolean })), get_copied_text = Optional(Function({ Boolean }, { Optional(String) })),
--:   paste_text = Optional(Function({ String }, {})), create_data_source = Optional(Function({ Boolean }, { Optional(data_exchange.DataSource) })),
--:   paste_data_offer = Optional(Function({ data_exchange.DataOffer }, {})), text_field = Optional(text_fields.Field),
--:   on_focus_change = Optional(Function({ Boolean, Boolean }, {})),
--: }

-- The items of a view, ordered and identified by key.
--   key_at(index): nil if the item exists but isn't loaded. This call should start loading it, and once loaded the source must notify through what count or key_at reads.
--   index_of(key) -> index, exists. If it doesn't exist: the index of the item that took its place, up to count + 1. nil: not known yet; the source notifies as with key_at.
--   stays(key): asked once after the order has changed, with the item whose position in the view was going to be kept: the item to keep instead, because `key` itself has moved, or nil for `key`; and whether to
--     start at the first item instead
--   is_far: not everything is loaded, so callers shouldn't request more than they show. name(key): for type-ahead, without creating the element. letters(key): the family of fonts its name is written in; nil: that of everything else.
--: ItemSource = {
--:   count_items = Function({}, { Number }), find_key_at = Function({ Number }, { Optional(String) }),
--:   find_index_of = Function({ String }, { Optional(Number), Boolean }), get_name = Function({ String }, { String }),
--:   get_font_family = Optional(Function({ String }, { Optional(String) })), is_partially_loaded = Optional(Boolean),
--:   find_scroll_anchor = Optional(Function({ String }, { Optional(String), Boolean })),
--: }

return M
