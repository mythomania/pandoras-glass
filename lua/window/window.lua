-- The interface of a window, implemented by lua/wayland and lua/windows.
--
--   Options:
--     title, width, height, min_width, min_height: in logical pixels; the minimum size is optional
--     touch: true: touches are reported as touch events. Otherwise some systems convert them to pointer events
--     bare: true: no title bar and border from the system, and transparent parts of the content show what is behind the window
--     floats: true: prefers to float above other windows. Some tiling desktops only do that for windows that can't be resized, so it may not be resizable until it's shown
--     session: for restoring the position in a later run of the program. All other state, such as the size, has to be saved by the program
--       id: the value that `began` received in the earlier run; nil: a new window. began(id): the value to save. Never called if the desktop doesn't support this
--       place: the last value that `moved` received; nil: a new window. spot: where a new window should be, if the desktop allows it. moved(place): the position has changed. restored(workspace): the window was moved to its place, on this workspace, if that isn't visible
--   where: window.places' Where; nil: an ordinary window
--
-- Fields:
--   w, h: the size in device pixels; scale: device pixels per logical pixel (a multiple of 1/120)
--   csd: true if the system draws no title bar and border, so the program has to draw them and support moving, resizing, maximizing, the system's menu and closing
--   constrained: whether the desktop determines the size, because the window is tiled, maximized or fullscreen
--   can_blur: whether the desktop can blur what is behind the window
--   maximized: whether it's maximized, by the user or by maximize()
--   where: its current window.places' Where
--   tag: its identifier in window.stands; nil: that doesn't know this window
--   is_waiting: whether it's pinned to a screen that doesn't exist at the moment. It's shown when the screen is connected, and ready() is false until then
--
-- Methods:
--   put(where) -> whether it's possible, and why not: changes the kind of place. The content has to be drawn again after a "resize". Its popups are closed, and it loses the keyboard, pointer and touches, unless it only changes how it's pinned
--   shift(left, top): for pinned windows: changes these gaps together with the next show()
--   popups_shown() -> its popups from back to front, in logical pixels: list: the content, with its top left corner relative to the window; box: the position without the margin; grab: as passed to open_popup
--   problem_with(where) -> why it can't be put there, or nil
--   poll(timeout_ms) -> events: waits for events for up to timeout_ms (-1: without limit). It can return an empty list early if other connections of the program received something, because that may have to be displayed
--   ready() -> whether a frame can be drawn now. The system determines the frame rate; a "frame" event is sent when this may have become true again
--   show(list, changed): displays the next frame; only when ready() is true. list (draw.list): the complete content, in logical pixels. If the window isn't bare, it has to cover all of it. changed: the parts that differ from the previous frame, as rectangles
--     { x0, y0, x1, y1 } in device pixels; after a resize, everything is drawn in any case. The system determines what draws it and when
--   room() -> the maximum size of an ordinary window on this screen that leaves some space free: w, h in logical pixels; nil if unknown
--   tell_place(): calls `moved` with the current position if it has changed. Waits for the desktop's answer, but only briefly
--   go_to(): switches to the window's workspace and gives it the keyboard focus. Only on desktops where `moved` is called; does nothing elsewhere
--   reshape(within, cannot): changes the size, and also the position if the desktop allows that. within(room) -> box, or nil to change nothing: can be called later. room: the available area on this screen. Both are in logical pixels
--     relative to the window's top left corner. If the desktop determines the position, that of the box is ignored. A "resize" follows. cannot(): called if the desktop determines the size, for example because the window is tiled
--   own_size() -> its size in logical pixels when it isn't maximized, fullscreen or tiled
--   forget(): the window won't be restored, so the desktop doesn't have to remember its position
--   blur(w, h, round) -> whether this is a change: blurs what is behind this part of the window, with this corner radius, from the next frame on. Logical pixels; nil: no blur
--   ask_to_show() -> a token that allows another window, of any program, to come to the front on behalf of the user's last action in this one, even after this one is closed; nil if not supported
--   come_forward(token): asks the desktop to bring the window to the front. It may only highlight it instead
--   resize(w, h) -> whether it was resized: false while the window is maximized, fullscreen or tiled. Logical pixels
--   set_title(title)
--   begin_move(), begin_resize(edge, shape): moves the window or its edge with the pointer, whose button was just pressed. edge: "n", "ne", "e", "se", "s", "sw", "w" or "nw". begin_move() -> whether the system handles the pointer from now on. If not, its events still
--     arrive here until the button is released, and the pressed element has to exist until then. shape: the aspect ratio (width / height) to keep, for systems that don't call `fit`
--   takes(rects): the area that receives the pointer, touches and drops; elsewhere, whatever is behind the window gets them. Whole logical pixels; nil: everywhere. Popups aren't affected
--   edgeless(whether): asks the system to draw no border, shadow or rounded corners around the window either. It only works once the window is shown, so call it again with each frame
--   keep_shape(whether): asks the system to keep the aspect ratio when it determines the size and doesn't call `fit`. Call it again with each frame
--   own_edges: the program should let the user resize the window at its edges although the system draws decorations, because these don't support it
--   maximize(whether)
--   show_menu(x, y): shows the system's window menu, as for a right-click on a title bar; the button was just pressed there. Does nothing if there is no such menu
--   set_cursor(shape): sets the pointer's shape over the window (window.shapes), and shows it if it was hidden
--   hide_cursor(): until the next set_cursor
--   set_text_input(state): the focused text field, for the input method, or nil if none has the focus, which removes any preedit text:
--     { text (all, or the part around the caret), cursor, anchor (byte offsets in text), rect = { x, y, w, h } (of the caret, in device pixels), multiline, purpose ("normal", the default, or "password"), popup (the one that contains it, nil for the window) }
--   set_clipboard(which, text): offers text as "clipboard" or "primary" (the selection that a middle click pastes; does nothing on systems without it) until another program replaces it; nil withdraws it
--   get_clipboard(which, fn): calls fn(text or nil) from within a poll
--   offer(which, offered): like set_clipboard, but for any content (window.selections' Offered). It stays available after the window is closed, as long as the program runs, so its write can be called later
--   given(which) -> the current content (window.selections' Given), or nil
--   drag(offered, icon, popup) -> whether it started: starts drag and drop with the pointer, whose button is still pressed, in that popup, or in the window if nil. No further events are sent for that button. icon: { w, h (logical pixels), list }, or nil
--   open_popup(place) -> popup, or nil and why: a surface above the window that can extend beyond it. place, in the window's device pixels:
--     rect: { x, y, w, h }: the anchor rectangle in the window
--     w, h: the preferred size
--     anchor: a point of rect: "center", "top", "bottom", "left", "right", "top_left", "top_right", "bottom_left" or "bottom_right"
--     gravity: the direction from that point in which the popup extends, with the same names. For example, a menu below a button has the anchor "bottom_left" and the gravity "bottom_right"
--     dx, dy: an additional offset to the right and down
--     adjust: what to do if there isn't enough space, in this order: "flip_x", "flip_y" (use the other side), "slide_x", "slide_y", "resize_x", "resize_y". Default: nothing
--     grab: true for menus: a press outside of the program closes it. It has to be opened in response to a button, key or touch, and belong to the window or to the newest popup with a grab
--     translucent: true if its content has transparent parts
--     margin: { top, right, bottom, left }: additional space around it for a shadow, which makes it translucent. rect, w and h don't include it, and presses there go to whatever is below
--   modifiers() -> shift, ctrl, alt, super: which are pressed
--   deadline() -> the latest time at which poll has to run again, in now_ms' time, for example for key repeat; or nil
--   close()
--
-- Popup:
--   w, h, scale, ready(), show(list, changed): as for the window. ready() is false until its first "resize", which sets its size including the margin
--   margin: { top, right, bottom, left }: the actual margin, in device pixels
--   position() -> x, y: of its top left corner relative to the window's, in the window's device pixels
--   blur(parts) -> whether this is a change: blurs what is behind these parts of it as far as they're beyond the window, from the next frame on, if the desktop can. Logical pixels, from its top left corner
--   open_popup(place): opens a popup that belongs to this one, with rect relative to it
--   move(place) -> whether it's supported: changes the position or size, which is reported by a "resize". grab can't be changed
--   close(): closes it and the popups that belong to it, without events for them
--   closed: whether it was closed, by close() or a "popup_done"
--
-- Events. Positions are device pixels from the top left corner of the window, or of the popup in the field popup, which all events in popups have. time: when it happened according to the system, in ms from an arbitrary start, wrapping around after 2^32:
--   { type = "resize", w, h }: everything has to be drawn again
--   { type = "scale", scale }: a resize follows
--   { type = "frame" }: ready() may have become true
--   { type = "close" }: the user asked to close the window, or the connection ended; then the window's `dead` is the reason. If the compositor restarts, the window reconnects instead: it loses the focus, its popups are closed, and "decoration", "scale" and "resize"
--     follow
--   { type = "decoration", csd }: csd, constrained or can_blur has changed
--   { type = "focus", focused }: the window gained or lost the keyboard focus
--   { type = "drag", what, given, x, y }: something is dragged over the window or a popup, by any program. what: "enter", "move", "leave" or "drop". given: as in window.selections: call take() after "enter" or "move", and done() once after "drop"
--   { type = "popup_done", popup }: the system closed the popup. Popups that belong to it are reported first
--   { type = "pointer_move", x, y, time (nil when the pointer only entered) }, { type = "pointer_leave" }
--   { type = "move_answered", is_moving }: after begin_move() with a button pressed on a popup. is_moving: the system has the pointer now, and the release of the button isn't reported; if not, it refuses to move the window
--   { type = "pointer_button", button (1 left, 2 middle, 3 right), down, x, y, time, shift, ctrl, alt, super (modifiers) }
--   { type = "scroll", x, y (the pointer), dx, dy (the distance, positive to the right and down), steps_x, steps_y (wheel steps, fractions for high-resolution wheels; nil if the device has none), source ("wheel", "finger", "continuous", "wheel_tilt" or nil),
--     stop_x, stop_y (true when touchpad scrolling in this direction ended), time }
--   { type = "touch_down", id, x, y, time, shift, ctrl, alt, super }: id identifies the finger until it's lifted, and can be reused afterwards
--   { type = "touch_move", id, x, y, time }: also outside of the window or popup where the touch started, which gets all of its events
--   { type = "touch_up", id, x, y, time, shift, ctrl, alt, super }
--   { type = "touch_cancel", id }: the system has taken over the touch, for example for a gesture, so it must have no effect. Simultaneous changes of several fingers are returned by the same poll
--   { type = "key", key, text, time, shift, ctrl, alt, super, repeat }: a key press, or a repeat (repeat true), whose time is when it was due. A key generated by an input method has the time of the last physical one
--     key: tab, enter, space, escape, backspace, delete, insert, left, right, up, down, page_up, page_down, home, end, menu, f1..f24 for keys that type no character (keypad keys have the names of their main keyboard equivalents). For others, the lowercase character without
--       modifiers in the active layout, or if that isn't ASCII, in the first layout where it is, so that shortcuts work in non-Latin layouts; nil if there is none
--     text: the typed UTF-8 text, after dead keys and compose sequences, or nil. While Ctrl is held, the text that the key types without it
--   { type = "ime", preedit, commit, delete }: an update from an input method. Apply it in this order: remove the current preedit text; delete = { before, after }: delete this many bytes before and after the selection; replace the selection with commit (text);
--     show preedit = { text, cursor_begin, cursor_end (byte offsets in text, nil: no caret), segments ({ start, finish, style ("underline", or "highlight" for the part being converted) }) }, or none if it's nil
local memory = require("bind.memory")
local lists = require("draw.list")
local input_methods = require("input.input_method")
local placed = require("window.placed")
local places = require("window.places")
local popups = require("window.popup")
local region = require("draw.region")
local selections = require("window.selections")
local text_input = require("window.text_input")

--: local Popup = popups.Popup
--: local Rect = popups.Rect
--: local Drawn = region.Rect
--: local Where = places.Where
--: local Offered = selections.Offered
--: local Given = selections.Given

--: Session = { spot = Optional(placed.Spot), id = Optional(String), began = Function({ String }, {}), place = Optional(placed.Place), moved = Function({ placed.Place }, {}), restored = Function({ Optional(String) }, {}) }
--: Options = { title = String, width = Number, height = Number, min_width = Optional(Number), min_height = Optional(Number), size = Optional(Function({ Optional(Number), Optional(Number) }, { Number, Number })), fit = Optional(Function({ Number, Number }, { Number, Number })), session = Optional(Session), touch = Optional(Boolean), bare = Optional(Boolean), floats = Optional(Boolean) }
--: Field = { text = String, cursor = Number, anchor = Number, rect = Rect, multiline = Optional(Boolean), purpose = Optional(String), popup = Optional(Popup) }
-- The image that is dragged with the pointer, in logical pixels.
--: Icon = { w = Number, h = Number, list = lists.DisplayList }
--: Dragged = { type = "drag", what = String, given = Given, x = Number, y = Number, popup = Optional(Popup) }

--: Down = { type = "touch_down", id = Number, x = Number, y = Number, time = Number, shift = Boolean, ctrl = Boolean, alt = Boolean, super = Boolean, popup = Optional(Popup) }
--: Up = { type = "touch_up", id = Number, x = Number, y = Number, time = Number, shift = Boolean, ctrl = Boolean, alt = Boolean, super = Boolean, popup = Optional(Popup) }
--: Move = { type = "touch_move", id = Number, x = Number, y = Number, time = Number, popup = Optional(Popup) }
--: Cancel = { type = "touch_cancel", id = Number, popup = Optional(Popup) }
--: Resize = { type = "resize", w = Number, h = Number, popup = Optional(Popup) }
--: Scale = { type = "scale", scale = Number, popup = Optional(Popup) }
--: Frame = { type = "frame", popup = Optional(Popup) }
--: PopupDone = { type = "popup_done", popup = Popup }
--: Close = { type = "close" }
--: Decoration = { type = "decoration", csd = Boolean }
--: Focus = { type = "focus", focused = Boolean }
-- origin: for pinned windows, the gaps when this event was sent, since shift() may have changed them. If stands.keeps_press is set, those at the time when the button was pressed.
--: Origin = { left = Number, top = Number }
--: PointerMove = { type = "pointer_move", origin = Optional(Origin), x = Number, y = Number, time = Optional(Number), popup = Optional(Popup) }
--: PointerLeave = { type = "pointer_leave", popup = Optional(Popup) }
--: MoveAnswered = { type = "move_answered", is_moving = Boolean, popup = Optional(Popup) }
--: PointerButton = { type = "pointer_button", button = Number, down = Boolean, x = Number, y = Number, time = Number, shift = Boolean, ctrl = Boolean, alt = Boolean, super = Boolean, popup = Optional(Popup) }
--: Scroll = { type = "scroll", x = Number, y = Number, dx = Number, dy = Number, steps_x = Optional(Number), steps_y = Optional(Number), source = Optional(String), stop_x = Optional(Boolean), stop_y = Optional(Boolean), time = Optional(Number), popup = Optional(Popup) }
--: Key = { type = "key", key = Optional(String), text = Optional(String), time = Number, shift = Boolean, ctrl = Boolean, alt = Boolean, super = Boolean, ["repeat"] = Optional(Boolean) }
--: Event = OneOf(Resize, Scale, Frame, Close, Decoration, Focus, PopupDone, Dragged, PointerMove, PointerLeave, MoveAnswered, PointerButton, Scroll, Down, Up, Move, Cancel, Key, text_input.Event)


--: PopupShown = { grab = Boolean, list = lists.DisplayList, x = Number, y = Number, box = Rect }
--: Within = Function({ Rect }, { Optional(Rect) })
--: Window = { reshape = Method({ Within, Function({}, {}) }, {}), tag = Optional(String), shift = Method({ Number, Number }, {}), popups_shown = Method({}, { List(PopupShown) }), go_to = Method({}, {}), tell_place = Method({}, {}), w = Number, h = Number, scale = Number, csd = Boolean, own_edges = Boolean, takes = Method({ Optional(List(Rect)) }, {}), edgeless = Method({ Boolean }, {}), keep_shape = Method({ Boolean }, {}), constrained = Boolean, can_blur = Boolean, maximized = Boolean, blur = Method({ Optional(Number), Number, Number }, { Boolean }), where = Where, is_waiting = Boolean, dead = Optional(String), put = Method({ Where }, { Boolean, Optional(String) }), problem_with = Method({ Where }, { Optional(String) }), poll = Method({ Number }, { List(Event) }), ready = Method({}, { Boolean }), show = Method({ lists.DisplayList, List(Drawn) }, {}), room = Method({}, { Optional(Number), Optional(Number) }), own_size = Method({}, { Number, Number }), forget = Method({}, {}), ask_to_show = Method({}, { Optional(String) }), come_forward = Method({ String }, {}), resize = Method({ Number, Number }, { Boolean }), set_title = Method({ String }, {}), begin_move = Method({}, { Boolean }), maximize = Method({ Boolean }, {}), show_menu = Method({ Number, Number }, {}), begin_resize = Method({ String, Optional(Number) }, {}), set_cursor = Method({ String }, {}), hide_cursor = Method({}, {}), set_text_input = Method({ Optional(Field) }, {}), set_clipboard = Method({ String, Optional(String) }, {}), get_clipboard = Method({ String, Function({ Optional(String) }, {}) }, {}), offer = Method({ String, Optional(Offered) }, {}), given = Method({ String }, { Optional(Given) }), modifiers = Method({}, { Boolean, Boolean, Boolean, Boolean }), deadline = Method({}, { Optional(Number) }), drag = Method({ Offered, Optional(Icon), Optional(Popup) }, { Boolean }), open_popup = Method({ popups.Place }, { Optional(Popup), Optional(String) }), close = Method({}, {}) }

return {}
