-- What a control means to the user, and the input that it receives. This is independent of appearance, position, fonts and drawing, so it's
-- the same in windows, pages and tests.
local scroll_bars = require("ui.bar")
local text_fields = require("ui.text_field")
local data_exchange = require("window.data_exchange")
local windows = require("window.window")

local M = {}

-- "mixed": it stands for several values that differ.
--: CheckedState = OneOf("true", "false", "mixed")
-- The phases of a gesture that changes several controls (set_stroke_phase in ui.persistent_state).
--: StrokePhase = OneOf("started", "finished", "canceled")

--: Box = { x = Number, y = Number, width = Number, height = Number }

-- item_delta: by how many items this key moves in the view that receives it. Only the layout knows that. nil: it doesn't move.
-- compute_item_delta_from(active_item_key): the same for another active item, after pending changes were applied.
-- time_ms: when the key was pressed. This can be earlier than now. Only differences are meaningful, and the clock can restart at 0.
--: Key = {
--:   item_delta = Optional(Number), compute_item_delta_from = Optional(Function({ Optional(String) }, { Optional(Number) })), key_name = Optional(String),
--:   text = Optional(String), is_shift_pressed = Boolean, is_ctrl_pressed = Boolean, is_alt_pressed = Boolean, is_super_pressed = Boolean, is_repeat = Boolean, time_ms = Number,
--: }
--: is_data_type(Key)
-- x, y: relative to the element. device: "mouse", "touch", "pen", "keyboard", or "reader" for a screen reader.
--: PressEvent = { x = Number, y = Number, element_width = Number, element_height = Number, press_count = Number, is_shift_pressed = Boolean, is_ctrl_pressed = Boolean, device = String }

-- element_x, element_y: relative to the element. open_overlay_boxes: the boxes of everything that is open above the UI, in the same
-- coordinates as x and y. was_over_element: the pointer was already over the element before it moved.
--: PointerPosition = { x = Number, y = Number, element_x = Number, element_y = Number, open_overlay_boxes = List(Box), was_over_element = Boolean }

-- A drag that started on an element. x, y: can be outside of the element. is_ctrl_pressed: when the button was pressed.
-- A drag that can't end, as when the popup that it's in closes, is canceled: on_drag_cancel() is called instead of on_drag with is_end.
--: DragEvent = { x = Number, y = Number, element_width = Number, element_height = Number, is_start = Boolean, is_end = Boolean, is_ctrl_pressed = Boolean, device = String }

-- A raw pointer event, for elements that handle input themselves, such as a terminal. x, y: relative to the element, and outside of it if
-- the button was pressed there and the pointer has left.
-- button: "left", "middle" or "right". nil for the wheel and for movements without a button. scroll_dx, scroll_dy: how far the wheel would
-- scroll, otherwise 0. press_count: the number of consecutive presses including this one.
--: PointerInputType = OneOf("press", "release", "move", "wheel")
--: PointerInput = {
--:   discriminator = PointerInputType, button = Optional(String), x = Number, y = Number, element_width = Number, element_height = Number, scroll_dx = Number, scroll_dy = Number,
--:   press_count = Number, is_shift_pressed = Boolean, is_ctrl_pressed = Boolean, device = String,
--: }

-- The selection of a view, for screen readers. list_selected_keys: in the order of the view.
local ItemSelection = {} --: is_interface(ItemSelection)
ItemSelection.is_multiple = {} --: is_interface_field(ItemSelection.is_multiple, Boolean)
function ItemSelection.list_selected_keys()
	--: returns(List(String))
end
function ItemSelection.set_selected_keys(keys)
	--: is(keys, List(String))
	--: returns()
end

-- The position of a row in a tree. depth: counted from 1. sibling_index: the index among its siblings.
--: TreePosition = { depth = Number, sibling_index = Number, sibling_count = Number }

-- The cells of a table that draws them itself, for screen readers. Rows are identified by keys and numbered from 1 in the whole table. Most
-- of them aren't loaded.
-- count_rows: returns nil if the number isn't known. find_row_index, find_row_key: return nil if the row isn't loaded. get_active_cell:
-- returns the key of the row and the index of the column. find_cell_at(x, y): returns the same for a position relative to the table.
--: CellDescription = { name = String, is_selected = Boolean, box = Optional(Box) }
local TableCells = {} --: is_interface(TableCells)
function TableCells.count_rows()
	--: returns(Optional(Number))
end
function TableCells.find_row_index(row_key)
	--: is(row_key, String)
	--: returns(Optional(Number))
end
function TableCells.find_row_key(row_index)
	--: is(row_index, Number)
	--: returns(Optional(String))
end
function TableCells.describe_cell(row_key, column_index)
	--: is(row_key, String); is(column_index, Number)
	--: returns(Optional(CellDescription))
end
function TableCells.get_active_cell()
	--: returns(Optional(String), Optional(Number))
end
function TableCells.find_cell_at(x, y)
	--: is(x, Number); is(y, Number)
	--: returns(Optional(String), Optional(Number))
end

-- An element that is drawn inside of another one without being an element of the UI, only for screen readers. control: with `press` if it
-- can be pressed. box: its position in the outer element, nil if it isn't visible.
--: InnerBox = { x = Number, y = Number, width = Number, height = Number }
--: InnerControl = { key = String, control = ControlProperties, box = Optional(InnerBox) }
-- For a view: dragging from an empty area draws a frame that selects the items it touches.
-- should_start(modifiers): returns whether a drag starts a frame. modifiers: "", "ctrl+" or "shift+". on_keys_changed(keys, is_start):
-- receives the touched items. is_start: the frame doesn't touch any yet.
-- inner_line_color: that of a second line inside of the first one, for views on any background.
-- can_start_in_items: the items are as wide as the view, so a frame can also start in an item, beside its content
-- (element_tree.has_content_at).
--: SelectionFrame = {
--:   can_start_in_items = Optional(Boolean), on_cancel = Optional(Function({}, {})), should_start = Function({ String }, { Boolean }),
--:   on_keys_changed = Function({ List(String), Boolean }, {}), fill_color = Number, line_color = Number, inner_line_color = Optional(Number),
--: }
--: is_data_type(SelectionFrame)
--: FocusChange = { is_focused = Boolean, is_by_keyboard = Boolean }
-- What an element means to the user, and the input that it accepts.
--
-- role: an ARIA role. checked_state: "true", "false" or "mixed". item_selection: that of the items inside. column_names: the headers of a
-- table. table_cells: for a table that draws its cells itself.
-- is_expanded: whether what it opens is open. popup_role: the role of what it opens. is_modal: blocks everything else as long as it exists.
-- tree_position: for the rows of a treegrid.
-- announcement: screen readers announce it when it changes, regardless of the focus.
-- list_inner_controls: what is drawn inside without elements. For screen readers, these are children of the element.
--
-- active_item_key: the item inside that has the focus. It's scrolled into view when it or scroll_request_id changes, and with
-- should_reveal_active_item also in a new view.
-- is_focusable: Tab stops here. is_focus_requested: it gets the focus now. on_focus_change: is_by_keyboard: the
-- focus was moved with Tab.
-- should_preserve_focus: a press doesn't move the focus, for controls that affect the focused element.
-- on_key: returns whether it handled the key. should_capture_key: returns whether on_key receives a key before it's used for copying,
-- pasting, menus or Tab. Ctrl+Tab always leaves the element, so that the focus can't get trapped.
--
-- cursor_shape: nil for the default. find_cursor_shape_at(x, y): returns the shape for a point, for
-- elements that contain other controls without elements, such as a text with folded lines. nil: cursor_shape.
-- on_pointer_enter, on_pointer_leave: the pointer has moved over the element or has left it.
-- set_checked(is_checked): changes checked_state, for an element with `press` that is on or off. It's only called if the value differs, so
-- a function that toggles it is sufficient. With it, the user can press the element and drag over similar ones to give them the same value
-- ("Painting a value" in ui.input).
-- on_drag: used instead of `press`. If both are set, the drag starts when the pointer has moved a little. can_drag: returns whether
-- dragging is possible at the moment. Only used together with `press`. is_draggable_while_disabled: dragging doesn't operate the control, but
-- moves it elsewhere.
-- on_pointer_input: receives raw pointer events before anything else, and returns whether it handled them. After a press that it handled,
-- it receives all events until this button is released.
-- open_context_menu: called for the right button, the menu key and Shift+F10.
--
-- get_copied_text(should_cut): returns the text to copy, or nil. create_data_source(should_cut), paste_data_offer: used instead of
-- get_copied_text and paste_text for elements that support other data than text.
--
-- zoom_at(dy, x, y): called for the wheel with Ctrl or a pinch gesture that would have scrolled down by dy. The point x, y must stay in
-- place. get_pixels_per_unit: returns the logical pixels per unit of the content, such as a pixel of an image. nil: the content has no size
-- of its own.
-- pan_by(dx, dy): moves the content by this distance, for elements that aren't views. can_pan: returns whether that would have an effect at
-- the moment.
-- wheel_scroll_bar: a wheel over the element scrolls the view of this scroll bar. key_scroll_bar: scrolling keys scroll the view of this
-- scroll bar, which is inside of the element. is_horizontal: the element is a horizontal scroll bar.
--: ControlProperties = {
--:   set_checked = Optional(Function({ Boolean }, {})), selection_frame = Optional(SelectionFrame), pan_by = Optional(Function({ Number, Number }, {})),
--:   can_pan = Optional(Function({}, { Boolean })), get_pixels_per_unit = Optional(Function({}, { Optional(Number) })), announcement = Optional(String),
--:   list_inner_controls = Optional(Function({}, { List(InnerControl) })), on_pointer_input = Optional(Function({ PointerInput }, { Boolean })),
--:   should_capture_key = Optional(Function({ Key }, { Boolean })), cursor_shape = Optional(windows.MouseCursorShape),
--:   find_cursor_shape_at = Optional(Function({ Number, Number }, { Optional(windows.MouseCursorShape) })), zoom_at = Optional(Function({ Number, Number, Number }, {})),
--:   is_horizontal = Optional(Boolean), role = String, name = Optional(String), tree_position = Optional(TreePosition), table_cells = Optional(TableCells),
--:   value_text = Optional(String), is_selected = Optional(Boolean), checked_state = Optional(CheckedState), is_disabled = Optional(Boolean),
--:   item_selection = Optional(ItemSelection), column_names = Optional(List(String)), is_expanded = Optional(Boolean), popup_role = Optional(String),
--:   is_modal = Optional(Boolean), active_item_key = Optional(String), scroll_request_id = Optional(Number), is_focusable = Optional(Boolean),
--:   is_focus_requested = Optional(Boolean), should_reveal_active_item = Optional(Boolean), should_preserve_focus = Optional(Boolean),
--:   press = Optional(Function({ PressEvent }, {})), open_context_menu = Optional(Function({ PressEvent }, {})),
--:   on_pointer_enter = Optional(Function({ PointerPosition }, {})), on_pointer_leave = Optional(Function({}, {})), on_drag = Optional(Function({ DragEvent }, {})),
--:   on_drag_cancel = Optional(Function({}, {})),
--:   can_drag = Optional(Function({}, { Boolean })), is_draggable_while_disabled = Optional(Boolean), wheel_scroll_bar = Optional(scroll_bars.ScrollBarState), key_scroll_bar = Optional(scroll_bars.ScrollBarState),
--:   on_key = Optional(Function({ Key }, { Boolean })), get_copied_text = Optional(Function({ Boolean }, { Optional(String) })),
--:   paste_text = Optional(Function({ String }, {})), create_data_source = Optional(Function({ Boolean }, { Optional(data_exchange.DataSource) })),
--:   paste_data_offer = Optional(Function({ data_exchange.DataOffer }, {})), text_field = Optional(text_fields.Field),
--:   on_focus_change = Optional(Function({ FocusChange }, {})),
--: }
--: is_data_type(ControlProperties)

-- The items of a view in order, identified by keys.
-- find_key_at(index): returns nil if the item exists but isn't loaded. The call should start loading it. After that, something that
-- count_items or find_key_at has read must change (object_store.change_tracking).
-- find_index_of(key): returns the index and whether the item exists. If it doesn't, the index is that of the item that took its place, up
-- to the number of items + 1. nil: not known yet, which changes as for find_key_at.
-- get_name(key): for type-ahead, without creating the element. get_font_family(key): the font of the name, nil for that of the other
-- elements.
-- is_partially_loaded: not all items are loaded, so nothing should request more of them than it displays.
-- find_scroll_anchor(key): called once after the order has changed, with the item whose position in the view would be kept. Returns the
-- item to keep instead, because this one has moved, or nil for this one, and whether to scroll to the first item instead.
local ItemSource = {} --: is_interface(ItemSource)
function ItemSource.count_items()
	--: returns(Number)
end
function ItemSource.find_key_at(index)
	--: is(index, Number)
	--: returns(Optional(String))
end
function ItemSource.find_index_of(key)
	--: is(key, String)
	--: returns(Optional(Number), Boolean)
end
function ItemSource.get_name(key)
	--: is(key, String)
	--: returns(String)
end
ItemSource.get_font_family = {} --: is_interface_field(ItemSource.get_font_family, Optional(Function({ String }, { Optional(String) })))
ItemSource.is_partially_loaded = {} --: is_interface_field(ItemSource.is_partially_loaded, Optional(Boolean))
ItemSource.find_scroll_anchor = {} --: is_interface_field(ItemSource.find_scroll_anchor, Optional(Function({ String }, { Optional(String), Boolean })))

M.ItemSelection = ItemSelection
M.TableCells = TableCells
M.ItemSource = ItemSource

return M
