-- Shows UIs in windows: turns a window's events into those of ui.input, and draws when something is different.
--
--   window.new(system, reader, heard_copy) -> windows; system: what linux.system gives. reader: ui.atspi's, or nil. heard_copy(offered): called for whatever is copied in any of the windows, for a clipboard history; nil: nobody wants to know
--   windows:open(options, where) -> opened, or nil and why there is none; also while they run. options: as below. where: window.window_role' Where; nil: an ordinary window
--   windows:problem_with(where) -> why no window can be there on this desktop, or nil
--   opened.put(where) -> whether it can, and why not: from now on it's there, with all it shows and what was done in it
--   opened.set_title(title): what it's called from now on, also in the frame
--   opened.close(): as if the person did; opened.copy(offered): to the clipboard, from there
--   opened.copied(hear): hear(what is on the clipboard, or nil), once this window has the keyboard, as Wayland doesn't tell it otherwise. Not at all if it doesn't get it soon
--   windows:copy(text): to the clipboard, from the window that is being used
--   windows:when_used(fn): calls fn(win) once, before the next key or press in any of the windows is handled. Compositors only let a window set the clipboard in answer to one
--   windows:clear_clipboard(): afterwards it's empty
--   windows:run(): until the person has closed the last of them. windows:is_open(): whether there is one
--   windows:close_all(): each as if the person did. The program ends with it, so none can be opened afterwards: what was still being prepared would keep it running
--   windows:insides() -> what somebody adds to a window has of each of them
local bit = require("bit")
local backdrop_renderer = require("backdrop.backdrop_renderer")
local window_fade = require("ui.window_fade")
local atspi = require("ui.atspi")
local change_tracking = require("object_store.change_tracking")
local controls = require("ui.control")
local text_editor = require("text.editor")
local elements = require("ui.elements")
local text_fields = require("ui.text_field")
local input_handlers = require("ui.input")
local persistent_state = require("ui.persistent_state")
local style_sheets = require("ui.style_sheets")
local saved_positions = require("window.saved_position")
local window_roles = require("window.window_role")
local menu_popups = require("ui.menu_popup")
local popups = require("window.popup")
local regions = require("draw.region")
local display_lists = require("draw.display_list")
local data_exchange = require("window.data_exchange")
local text_input = require("window.text_input")
local page_description = require("ui.page_description")
local element_tree = require("ui.element_tree")
local text_field_renderer = require("ui.text_field_renderer")
local windows = require("window.window")


local band, bor, lshift, rshift = bit.band, bit.bor, bit.lshift, bit.rshift
local ceil, floor, huge, max, min = math.ceil, math.floor, math.huge, math.max, math.min

local M = {}

--: WindowSystem = {
--:   now_ms = Function({}, { Number }),
--:   open_window = Function({ windows.WindowOptions, Optional(window_roles.WindowRole) }, { Optional(windows.Window), Optional(String) }),
--:   find_window_role_error = Optional(Function({ window_roles.WindowRole }, { Optional(String) })),
--:   create_idle_garbage_collector = Optional(Function({ Boolean }, { Optional(Function({ Number }, { Boolean })) })),
--:   collect_garbage_for_ms = Optional(Function({ Number }, { Boolean })),
--: }
-- frame(program, close, title): the program with a title bar, for compositors that draw none. A press on an element there of the
--   role "title bar" moves the window.
-- edge(program, is_free, has_none): the program with what tells it from another window behind it (ui.window_border), for one that is bare; nil: it needs none. is_free: its corners are its own, as it touches
-- nothing; has_none: the desktop draws no edge around it. behind(can_blur, is_free): how round the corners are of what is to be blurred behind it; nil: nothing is
-- paused(): the person goes to another window: a good time to save. used(): something was done in it. closed(lost): the window is gone, by the person, or because the compositor is, for the reason `lost`. log: told what goes wrong.
-- size(w, h) -> how large it would like to be (logical pixels), nil for the usual. w, h: how much room there is on its screen, nil: nobody knows; asked again after each time that something changed, and it gets that size when
--   it's another one than before. Once somebody has resized it, or if it began with another size, it stays as it is, unless it has a shape. min_w, min_h: how small it can be.
-- first: how large it is to begin with, whatever size() says; w and h in logical pixels. session: as window.window's.
-- shape() -> how many times as wide as high it stays while somebody resizes it, or nil: any. What it gets where the desktop says how large it is, as when it fills the screen, can be another.
-- takes_keys: what is typed in the other windows before this one has the focus is meant for it.
-- bare: only what root draws, and what is behind the window elsewhere. floats: as window.window has it.
-- menu: what the right button and the menu key open, if nothing in it has a use for them, with its look; it can be larger than the window.
-- passing: what goes from here to other programs and comes from them.
--: WindowMenu = { style_sheet = style_sheets.StyleSheet, list_items = Function({}, { List(page_description.MenuItem) }) }
-- lifted(paths): what is to go along with the pointer, which was pressed on those (tree's paths, from the inside out), and the path of what it
--   is a picture of, "" for all; or nil.
-- under(paths, x, y): told where what is dragged is, before takes and take are asked, from the inside out.
-- copied(): what Ctrl+C copies where no text is selected, or nil. takes(given, is_dragged): as which type it would take that, or nil. Of what is dragged it's asked
--   again whenever that moves. over(is_over): something that it takes is held over it. take(given, x, y): it was dropped there, or pasted, then without a point, and given.done() is
--   to be called once it's read.
--: DataTransferCallbacks = {
--:   on_drag_moved = Optional(Function({ List(String), Number, Number }, {})),
--:   find_draggable_content = Function({ List(String) }, { Optional(data_exchange.DataSource), Optional(String) }),
--:   create_clipboard_data_source = Function({}, { Optional(data_exchange.DataSource) }),
--:   find_accepted_media_type = Function({ data_exchange.DataOffer, Boolean }, { Optional(String) }),
--:   on_drag_over_changed = Function({ Boolean }, {}),
--:   on_drop_or_paste = Function({ data_exchange.DataOffer, Optional(Number), Optional(Number) }, {}),
--: }
-- What somebody adds to a window from outside, such as a menu around the pointer, what stands beside the thing, or what the keys do.
-- Inside: what it has of the window. copy_text(which, text): to the "clipboard" or the "primary" selection, so that the clipboard history hears of it. at(x, y): the paths of what lies there, from the inside out, in logical pixels. box(is_it), boxes(is_it): where that lies; the outermost one, or all of them. field(): whether a text is being typed.
--   drawn(): how often the window was drawn by now. list(): what it shows, or nil before that
--   drag(offered, popup): as window.window's, with a small picture of the whole window. cursor(shape): the pointer's over the window, until it moves
-- With: event(e): each event before anybody else gets it; whether it was for it. after(e): each key and press that nobody else had a use for. show, is_drawn, next_ms: as those of ui.attached_popup.
--   field(): a field of its own that the keys go to, where its text starts, and in which popup
--   backs(): where popups lie over the window, and what is done to its content there
--   hide(): the window shows something else from now on, so nothing of this is to be seen until its show() is called again; nil: there is nothing
--   paste(given) -> whether something took it: as Ctrl+V, but with this instead of what is on the clipboard
--   wanted_cursor(): the pointer's, as this window would have it. send(e): as if the event had come from the desktop; what needs a press of the desktop's, such as moving the window, doesn't work with it
--   over(overlay): what lies over everything in the window, such as a lens; nil: nothing. One at a time. is_over(): whether there is one that uses the pointer
-- Overlay: uses_pointer. cursor(wanted) -> the pointer's, if the window would have it so. after(e): each key that nobody in the window had a use for; whether it had. event(e): each event before anybody else gets it -> the one that the window gets instead, or nil: none. wrap(list, changed) -> what is shown instead of the window's list, and where that is other than
--   before, in device pixels. is_stale(): whether it has to be drawn again although the list is the same
--: WindowOverlay = {
--:   uses_pointer = Boolean, on_unhandled_key = Function({ windows.KeyPressEvent }, { Boolean }),
--:   choose_cursor_shape = Function({ String }, { String }), filter_event = Function({ windows.WindowEvent }, { Optional(windows.WindowEvent) }),
--:   draw_over = Function({ display_lists.DisplayList, List(regions.PixelBounds) }, { display_lists.DisplayList, List(regions.PixelBounds) }),
--:   is_redraw_needed = Function({}, { Boolean }),
--: }
--: Box = { x = Number, y = Number, width = Number, height = Number }
--: DataSourceCallback = Function({ data_exchange.DataSource }, { data_exchange.DataSource })
--: PendingUseCallbacks = { callbacks = List(Function({ windows.Window }, {})) }
--   scale_at(x, y): Is.scale of what is at that point, in device pixels; nil: nothing there has one
--: WindowContext = {
--:   get_pixels_per_unit_at = Function({ Number, Number }, { Optional(Number) }), window = windows.Window, ui = element_tree.UI, input = input_handlers.Input,
--:   now_ms = Function({}, { Number }), list_element_paths_at = Function({ Number, Number }, { List(String) }),
--:   find_element_box = Function({ Function({ String }, { Boolean }) }, { Optional(Box) }),
--:   list_element_boxes = Function({ Function({ String }, { Boolean }) }, { List(Box) }), copy_text = Function({ String, String }, {}),
--:   set_cursor_shape = Function({ String }, {}), get_draw_count = Function({}, { Number }), get_display_list = Function({}, { Optional(display_lists.DisplayList) }),
--:   start_drag = Function({ data_exchange.DataSource, Optional(popups.Popup) }, { Boolean }), set_overlay = Function({ Optional(WindowOverlay) }, {}),
--:   has_pointer_overlay = Function({}, { Boolean }), paste_data_offer = Function({ data_exchange.DataOffer }, { Boolean }),
--:   get_cursor_shape = Function({}, { String }), dispatch_event = Function({ windows.WindowEvent }, {}),
--: }
-- holes(): where the content is fainter (ui.window_fade).
--: WindowExtension = {
--:   list_faded_areas = Optional(Function({}, { List(window_fade.FadedArea) })), hide = Optional(Function({}, {})),
--:   handle_event = Function({ windows.WindowEvent }, { Boolean }), on_unhandled_event = Function({ windows.WindowEvent }, {}),
--:   draw_if_changed = Function({}, {}), is_drawn = Function({}, { Boolean }), get_ms_until_next_event = Function({}, { Optional(Number) }),
--:   close = Function({}, {}), get_focused_text_field = Function({}, { Optional(text_fields.Field), Number, Number, Optional(popups.Popup) }),
--:   list_backdrop_areas = Optional(Function({}, { List(backdrop_renderer.BackdropArea) })),
--: }
--: InitialSize = { width = Number, height = Number }
--: UiWindowOptions = {
--:   receives_keys_before_focus = Optional(Boolean), create_extension = Optional(Function({ WindowContext }, { WindowExtension })),
--:   compute_size = Optional(Function({ Optional(Number), Optional(Number) }, { Number, Number })), initial_size = Optional(InitialSize),
--:   session = Optional(windows.WindowSession), get_aspect_ratio = Optional(Function({}, { Optional(Number) })), min_width = Optional(Number),
--:   min_height = Optional(Number), is_undecorated = Optional(Boolean),
--:   wrap_in_border = Optional(Function({ elements.Element, Boolean, Boolean }, { elements.Element })),
--:   get_blur_corner_radius_px = Optional(Function({ Boolean, Boolean }, { Optional(Number) })), prefers_floating = Optional(Boolean),
--:   menu = Optional(WindowMenu), data_transfer_callbacks = Optional(DataTransferCallbacks), title = String, person = elements.UserPreferences, ui_state = persistent_state.UiState,
--:   create_root_element = Function({ String }, { elements.Element }),
--:   wrap_in_frame = Function({ elements.Element, Function({}, {}), String }, { elements.Element }), on_focus_lost = Function({}, {}),
--:   on_events_handled = Optional(Function({}, {})), on_closed = Function({ Optional(String) }, {}), log = Function({ String }, {}),
--: }

-- How far a wheel step scrolls, logical pixels.
local WHEEL_STEP_PX = 108
-- How large what goes along with the pointer is at most, logical pixels.
local MAX_DRAG_PICTURE_SIZE_PX = 160
-- How near to its edge a window without borders of the compositor's is resized.
local RESIZE_EDGE_PX = 6
-- Two presses on the title bar are a double click if they are so close, in ms and logical pixels.
local DOUBLE_CLICK_INTERVAL_MS, DOUBLE_CLICK_DISTANCE_PX = 400, 8
-- For how long a window waits for the keyboard, such as after a menu, to see the clipboard.
local CLIPBOARD_FOCUS_TIMEOUT_MS = 1000
local BUTTONS = { "left", "middle", "right" }
--: is(BUTTONS, List(String))

-- The edge or corner at x, y, or nil.
local function find_resize_edge(x, y, w, h)
	--: is(x, Number)
	--: is(y, Number)
	--: is(w, Number)
	--: is(h, Number)
	--: returns(Optional(String))
	local edge = (y < RESIZE_EDGE_PX and "n" or y >= h - RESIZE_EDGE_PX and "s" or "") .. (x < RESIZE_EDGE_PX and "w" or x >= w - RESIZE_EDGE_PX and "e" or "")
	return edge ~= "" and edge or nil
end

-- What of a list lies in x, y, w, h, at most ALONG large.
local function create_drag_picture(list, x, y, w, h)
	--: is(list, display_lists.DisplayList)
	--: is(x, Number)
	--: is(y, Number)
	--: is(w, Number)
	--: is(h, Number)
	--: returns(Optional(windows.DragIcon))
	if w <= 0 or h <= 0 then return nil end
	local by = 1 / max(1, w / MAX_DRAG_PICTURE_SIZE_PX, h / MAX_DRAG_PICTURE_SIZE_PX)
	local small = display_lists.new()
	small:group(list, { clip_rect = { x = x, y = y, width = w, height = h }, transform = { a = by, b = 0, c = 0, d = by, e = -x * by, f = -y * by } })
	return { w = ceil(w * by), h = ceil(h * by), display_list = small }
end

-- The editor's own tables for what an input method says.
local function preedit_from_event(e)
	--: is(e, text_input.InputMethodEvent)
	--: returns(text_editor.Update)
	local composed, deleted, clauses = e.preedit, e.delete, {}
	--: is(clauses, List(text_editor.Clause))
	for _, part in ipairs(composed and composed.segments or {}) do
		clauses[#clauses + 1] = { start = part.start, finish = part.finish, style = part.style }
	end
	local update = { commit = e.commit, delete = deleted and { before_length = deleted.before_length_bytes, after_length = deleted.after_length_bytes },
		preedit = composed and { text = composed.text, cursor_begin = composed.cursor_begin, segments = clauses } }
	--: is(update, text_editor.Update)
	return update
end

-- And the window's own for where text is typed.
local function text_input_from_field(on)
	--: is(on, text_editor.Input)
	--: returns(windows.FocusedTextField)
	local r = on.rect
	return { text = on.text, cursor = on.cursor, anchor = on.anchor, rect = { x = r.x, y = r.y, w = r.w, h = r.h },
		multiline = on.multiline, purpose = on.purpose }
end

--: PendingClipboardRead = { callback = data_exchange.DataOfferCallback, deadline_ms = Number }
-- inside: what somebody adds to it from outside has of it. show(): draws if there is something to draw. handle(events). waits: whether it has nothing left to draw.
-- Stands: how the window stood when its content was replaced: x, y: where the pointer was in it, in device pixels; nil: not over it.
--: WindowInputState = { has_keyboard = Boolean, pointer_x = Optional(Number), pointer_y = Optional(Number) }
-- Native: what stays when a window gets another content. o: of what is in it now, for what the desktop tells about the window.
-- count: how many contents it holds, of which one is shown. is_closing: the desktop or the person closes the window, with all that is in it.
-- place: where the desktop last said it is; nil: it hasn't. opens_behind: what is opened in it now takes the place of a content that isn't shown, so nothing of the window is its.
--: SharedWindow = {
--:   opens_behind = Optional(Boolean),
--:   window = windows.Window,
--:   options = UiWindowOptions,
--:   input_state = WindowInputState,
--:   content_count = Number,
--:   is_closing = Boolean,
--:   placement = Optional(saved_positions.WindowPlacement),
--: }
--: NewWindowAwaitingFocus = { window_content = WindowContent, deadline_ms = Number }
-- behind: the other contents of the window, which aren't shown: each is what open_one gave for it. o: the options of the one that is shown.
-- rest(): something else is shown in its window from now on. wake(stands): it's shown again.
--: WindowContent = {
--:   hidden_contents = Optional(List(WindowContent)), options = UiWindowOptions, on_hidden = Function({}, {}), on_shown = Function({ WindowInputState }, {}), is_closed = Boolean,
--:   shared_window = SharedWindow, get_input_state = Function({}, { WindowInputState }), window_context = Optional(WindowContext), ui = element_tree.UI, window = windows.Window,
--:   read_clipboard = Function({ data_exchange.DataOfferCallback }, {}), draw_if_changed = Function({}, {}),
--:   handle_events = Function({ List(windows.WindowEvent), Function({ windows.WindowEvent }, { Boolean }) }, { Boolean }),
--:   can_wait_for_events = Function({}, { Boolean }), on_closed = Function({}, {}), close = Function({}, {}), set_title = Function({ String }, {}),
--:   get_ms_until_next_event = Function({}, { Optional(Number) }),
--: }
-- What whoever opened it has of it.
-- size(), forget(), go_to(): as window.window's own_size, forget and go_to. reshape(within, cannot): as its reshape. come_forward(): in front of the others, in the name of who last used one of these windows, as far as the desktop lets it. pass_on(): what comes forward because of what is going on now does so in the name of this one, also when it's closed first
-- add(options): something else is in the same window as well, and is what the window shows; what was shown stays, behind it. come(): the window shows this one of its contents. is_front(): whether it does. Closing one of several leaves the window open,
--   and when it was the one shown, another one is.
-- replace(options): something else is in the same window from now on, which takes the size that options.first or else options.size asks for if it holds nothing else. What was in it is closed (options.closed), and its Opened does nothing to the window any more. One that isn't shown is replaced where it is, and the window goes on showing what it shows. nil and why: the window was closed, or something else has replaced this already
--: WindowContentHandle = {
--:   add_content = Function({ UiWindowOptions }, { Optional(WindowContentHandle), Optional(String) }), show_content = Function({}, {}),
--:   is_content_shown = Function({}, { Boolean }),
--:   replace = Function({ UiWindowOptions }, { Optional(WindowContentHandle), Optional(String) }), close = Function({}, {}),
--:   switch_to_window = Function({}, {}), move_and_resize = Function({ windows.WindowRectCallback, Function({}, {}) }, {}),
--:   get_size = Function({}, { Number, Number }), discard_saved_position = Function({}, {}), request_activation = Function({}, {}),
--:   allow_next_window_activation = Function({}, {}), set_window_role = Function({ window_roles.WindowRole }, { Boolean, Optional(String) }),
--:   set_title = Function({ String }, {}), set_clipboard = Function({ data_exchange.DataSource }, {}),
--:   read_clipboard = Function({ data_exchange.DataOfferCallback }, {}),
--: }

-- The only way from here to the clipboard, so that all copies are heard of. Selected text ("primary") isn't.
local function set_data_source(win, heard, which, offered)
	--: is(win, windows.Window); is(heard, Optional(DataSourceCallback)); is(which, String); is(offered, data_exchange.DataSource)
	--: returns()
	win:set_data_source(which, heard and which == "clipboard" and heard(offered) or offered)
end

-- native: the window that it's to be in, or nil for a new one.
local function open_content(system, o, where, heard, uses, native)
	--: is(native, Optional(SharedWindow))
	--: is(uses, PendingUseCallbacks)
	--: is(heard, Optional(DataSourceCallback))
	--: is(system, WindowSystem)
	--: is(o, UiWindowOptions)
	--: is(where, Optional(window_roles.WindowRole))
	--: returns(Optional(WindowContent), Optional(String))
	local first_w, first_h = 720, 640
	--: is(first_w, Number)
	--: is(first_h, Number)
	-- What size() was last told that there's room for.
	local room_w, room_h = nil, nil --: is(room_w, Optional(Number)); is(room_h, Optional(Number))
	local size = o.compute_size
	-- The side that is pulled here, "" for a corner and for what the desktop does by itself.
	local pulled = ""
	local held = native
	local function fit(w, h)
		--: is(w, Number); is(h, Number)
		--: returns(Number, Number)
		-- The size is the window's, not that of one of several contents.
		if held and held.content_count > 1 then return w, h end
		local now = held and held.options or o
		local shape = now.get_aspect_ratio and now.get_aspect_ratio()
		if not shape then return w, h end
		if pulled == "e" or pulled == "w" then return w, max(1, floor(w / shape + 0.5)) end
		if pulled == "n" or pulled == "s" then return max(1, floor(h * shape + 0.5)), h end
		if w / h > shape then return max(1, floor(h * shape + 0.5)), h end
		return w, max(1, floor(w / shape + 0.5))
	end
	local session = o.session
	local opened, why = native and native.window, nil --: is(opened, Optional(windows.Window)); is(why, Optional(String))
	local is_behind = native ~= nil and native.opens_behind == true
	if native then
		if not is_behind then native.options = o end
		first_w, first_h = native.window:get_unconstrained_size()
	else opened, why = system.open_window({ title = o.title, width = first_w, height = first_h, min_width = o.min_width or 320, min_height = o.min_height or 240,
		compute_initial_size = size and function(w, h)
			first_w, first_h = size(w, h)
			room_w, room_h = w, h
			local first = o.initial_size
			if first then return first.width, first.height end
			return first_w, first_h
		end or nil, session = session and { initial_position = session.initial_position, desktop_session_id = session.desktop_session_id, saved_placement = session.saved_placement, on_session_id_received = function(id)
			local now = held and held.options.session or session
			now.on_session_id_received(id)
		end, on_placement_changed = function(place)
			local now = held and held.options.session or session
			if held then held.placement = place end
			now.on_placement_changed(place)
		end, on_placement_restored = function(workspace)
			local now = held and held.options.session or session
			now.on_placement_restored(workspace)
		end } or nil, constrain_size = o.get_aspect_ratio and fit or nil, is_undecorated_and_transparent = o.is_undecorated, prefers_floating = o.prefers_floating }, where) end
	if not opened then return nil, why end
	local win, open, frame, title = opened, true, change_tracking.new(), o.title
	--: is(win, windows.Window)
	local lasting = held or { window = win, options = o, input_state = { has_keyboard = false }, content_count = 0, is_closing = false, placement = nil --[=[ not heard yet ]=] } --: is(lasting, SharedWindow)
	-- The window was moved while it showed something else: the place is the window's.
	local function tell_place()
		--: returns()
		local place, to = lasting.placement, o.session
		if place and to then to.on_placement_changed(place) end
	end
	held = lasting
	lasting.content_count = lasting.content_count + 1
	if native and not is_behind then win:set_title(title) end
	local function close() open = false end
	-- Whether the window shows this one of its contents.
	local is_front = not is_behind
	-- Whether its corners are its own: not where it touches something, nor where the desktop draws what is around windows, and with that their corners.
	local function is_free()
		--: returns(Boolean)
		return win.uses_client_side_decorations and not win.is_size_determined_by_desktop
	end
	local function root(given)
		--: is(given, String)
		frame:read("")
		local edge = o.is_undecorated and o.wrap_in_border
		if edge then
			local program = elements.create_part("program", o.create_root_element)
			program.key = nil
			return edge(program, is_free(), win.uses_client_side_decorations)
		end
		if win.uses_client_side_decorations and not o.is_undecorated then
			local program = elements.create_part("program", o.create_root_element)
			program.key = nil
			return o.wrap_in_frame(program, close, title)
		end
		return o.create_root_element(given)
	end
	local passing = o.data_transfer_callbacks
	local with = nil --: is(with, Optional(WindowExtension))
	local ui = element_tree.new({ should_focus_first_element = true, person = o.person, ui_state = o.ui_state, create_root_element = root,
		width = win.w / win.scale, height = win.h / win.scale, scale = win.scale })
	-- over_is_new: it's another overlay than when the window was drawn last, or there is none any more
	local overlay, over_is_new = nil, false --: is(overlay, Optional(WindowOverlay)); is(over_is_new, Boolean)
	-- What was shown last, without the overlay
	local display_list = nil
	--: is(display_list, Optional(display_lists.DisplayList))
	local input = input_handlers.new(ui, system.now_ms, {
		set_text = function(which, text) set_data_source(win, heard, which, data_exchange.create_text_source(text)) end,
		read_text = function(which, fn) win:read_clipboard_text(which, fn) end,
		set_data_source = function(which, offered) set_data_source(win, heard, which, offered) end,
		get_data_offer = function(which) return win:get_data_offer(which) end,
	}, passing and function(what)
		--: is(what, input_handlers.DraggedContent)
		if what.text then return win:start_drag(data_exchange.create_text_source(what.text), nil) end
		local offered, path = passing.find_draggable_content(what.element_paths)
		if not offered then return false end
		local node = path and path ~= "" and ui.tree_state.nodes_by_path[path]
		local x, y, w, h = 0, 0, ui.width, ui.height
		if node then x, y, w, h = element_tree.compute_visible_box(node) end
		return win:start_drag(offered, display_list and create_drag_picture(display_list, x, y, w, h) or nil)
	end or nil)
	local function paths_at(x, y)
		--: is(x, Number)
		--: is(y, Number)
		--: returns(List(String))
		local paths = {} --: is(paths, List(String))
		for i, node in ipairs(input:list_nodes_at(x, y)) do paths[i] = node.path end
		return paths
	end
	local menu = nil
	--: is(menu, Optional(menu_popups.MenuPopup))
	local function close_menu()
		if menu then menu:close() end
		menu = nil
	end
	-- x, y: in device pixels.
	local function open_menu(x, y)
		--: is(x, Number)
		--: is(y, Number)
		--: returns()
		local asked = o.menu
		if not asked then return end
		close_menu()
		local problem
		menu, problem = menu_popups.open({ window = win, user_preferences = o.person, now_ms = system.now_ms, style_sheet = asked.style_sheet, accessible_name = title,
			list_items = asked.list_items, anchor_rect = { x = x, y = y, w = 1, h = 1 } })
		if problem then o.log(problem) end
	end
	-- What size() said last, and what it got for that.
	local wanted_w, wanted_h, given_w, given_h = first_w, first_h, first_w, first_h
	if native and size then
		room_w, room_h = win:get_available_size()
		wanted_w, wanted_h = size(room_w, room_h)
	end
	local has_keyboard, waiting = false, {} --: is(waiting, List(PendingClipboardRead))
	local function copied(callback)
		--: is(callback, data_exchange.DataOfferCallback)
		--: returns()
		if has_keyboard then return callback(win:get_data_offer("clipboard")) end
		local one = { callback = callback, deadline_ms = system.now_ms() + CLIPBOARD_FOCUS_TIMEOUT_MS } --: is(one, PendingClipboardRead)
		waiting[#waiting + 1] = one
	end
	-- Where the window is isn't known, only that a new one is usually put in the middle; and it grows to the right and down. So it only grows by itself as far as what began there stays on the screen.
	local function within_screen(wanted, room, first)
		--: is(wanted, Number); is(room, Optional(Number)); is(first, Number)
		--: returns(Number)
		return room and min(wanted, max(first, floor((room + first) / 2))) or wanted
	end
	local function resize()
		if not size or lasting.content_count > 1 then return end
		-- Only what is in it changes the size, not that it's on another screen.
		local w, h = size(room_w, room_h)
		if w == wanted_w and h == wanted_h then return end
		room_w, room_h = win:get_available_size()
		w, h = size(room_w, room_h)
		local asked_w, asked_h = w, h
		if not o.get_aspect_ratio then w, h = within_screen(w, room_w, first_w), within_screen(h, room_h, first_h) end
		local now_w, now_h = win:get_unconstrained_size()
		local is_followed = o.get_aspect_ratio ~= nil or math.abs(now_w - given_w) < 1 and math.abs(now_h - given_h) < 1
		-- Tiled, it stays as it is.
		if is_followed and win:resize(w, h) then ui:resize(win.w / win.scale, win.h / win.scale, win.scale) end
		wanted_w, wanted_h, given_w, given_h = asked_w, asked_h, w, h
	end
	-- Whether it was one of those that are about what the window is, and not about who has the focus in it.
	local function key_for_all(e)
		--: is(e, windows.KeyPressEvent)
		--: returns(Boolean)
		if not passing or e.alt or e.is_super_pressed or not (e.ctrl or e.shift) then return false end
		local field = input:get_focused_text_field()
		if e.ctrl and (e.key == "c" and not e.shift or e.key == "insert") then
			if field and field.edited_text:selected_text() then return false end
			local offered = passing.create_clipboard_data_source()
			if offered then set_data_source(win, heard, "clipboard", offered) end
			return offered ~= nil
		elseif e.ctrl and e.key == "v" or e.shift and not e.ctrl and e.key == "insert" then
			local given = win:get_data_offer("clipboard")
			if not given or field and data_exchange.find_text_type(given.types) or not passing.find_accepted_media_type(given, false) then return false end
			passing.on_drop_or_paste(given)
			return true
		end
		return false
	end
	local function dragged(e)
		--: is(e, windows.DataDragEvent)
		if not passing or e.popup then return e.drag_phase == "drop" and e.data_offer.finish_reading() end
		if e.drag_phase == "leave" then
			input:end_drag_over()
			return passing.on_drag_over_changed(false)
		end
		local x, y, under = e.x / win.scale, e.y / win.scale, passing.on_drag_moved
		if under then under(paths_at(x, y), x, y) end
		local as = passing.find_accepted_media_type(e.data_offer, true)
		-- A text takes texts, but not files, even if those have a name as text.
		local text = (not as or as == data_exchange.find_text_type(e.data_offer.types)) and input:drag_over(x, y, e.data_offer) or nil
		if text then
			passing.on_drag_over_changed(false)
			if e.drag_phase == "drop" then return input:drop_data_offer(x, y, e.data_offer) end
			return e.data_offer.accept_type(text)
		end
		input:end_drag_over()
		if e.drag_phase == "drop" then
			passing.on_drag_over_changed(false)
			if as then return passing.on_drop_or_paste(e.data_offer, x, y) end
			return e.data_offer.finish_reading()
		end
		e.data_offer.accept_type(as)
		passing.on_drag_over_changed(as ~= nil)
	end
	-- has_pointer: the pointer is in this window, and not in something beside it (ui.attached_popup), which then says the shape itself.
	local shape, has_pointer = "", false
	local pointer_x, pointer_y = 0, 0
	-- After a frame, as only then it is known where things are.
	local function show_cursor()
		if not has_pointer then return end
		local edge = (win.uses_client_side_decorations or win.needs_client_side_resize_edges) and not win.is_maximized and find_resize_edge(input.x, input.y, ui.width, ui.height)
		local wanted = edge and edge .. "_resize" or input:get_cursor_shape()
		local over = overlay
		if over then wanted = over.choose_cursor_shape(wanted) end
		if wanted ~= shape then
			shape = wanted
			win:set_cursor(shape)
		end
	end
	local title_pressed = nil --: is(title_pressed, Optional({ x = Number, y = Number, time = Number }))
	local function button(e)
		--: is(e, windows.PointerButtonEvent)
		--: returns()
		local x, y, name = e.x / win.scale, e.y / win.scale, BUTTONS[e.button]
		if not name then return end
		if (win.uses_client_side_decorations or win.needs_client_side_resize_edges) and e.is_pressed then
			local edge = name == "left" and not win.is_maximized and find_resize_edge(x, y, ui.width, ui.height)
			if edge then
				pulled = #edge == 1 and edge or ""
				return win:begin_resize(edge, o.get_aspect_ratio and o.get_aspect_ratio() or nil)
			end
			local under = input:list_nodes_at(x, y)[1]
			local is = under and under.element.control
			if is and is.role == "title bar" then
				local before = title_pressed
				title_pressed = nil
				if name == "right" then return win:show_window_menu(e.x, e.y) end
				if name ~= "left" then return end
				if before and (e.time_ms - before.time) % 2 ^ 32 < DOUBLE_CLICK_INTERVAL_MS and math.abs(x - before.x) + math.abs(y - before.y) < DOUBLE_CLICK_DISTANCE_PX then return win:toggle_maximized() end
				title_pressed = { x = x, y = y, time = e.time_ms }
				win:begin_move()
				return
			end
		end
		if e.is_pressed then
			local is_open = input:press_button(x, y, name, { device = "mouse", is_shift_pressed = e.shift, is_ctrl_pressed = e.ctrl, is_alt_pressed = e.alt, time_ms = e.time_ms })
			if name == "right" and not is_open then
				open_menu(e.x, e.y)
				if with then with.on_unhandled_event(e) end
			end
		else input:release_button(x, y, name) end
	end
	local function handle(e)
		--: is(e, windows.WindowEvent)
		--: returns()
		local over = overlay
		if over then
			local left = over.filter_event(e)
			if not left then return show_cursor() end
			e = left
		end
		-- Several events can come between two frames. Who has the focus is what the one before has led to, and not what was drawn last.
		local is_typed = e.discriminator == "key" or e.discriminator == "ime"
		local hearing = uses.callbacks
		local is_use = e.discriminator == "key" or e.discriminator == "pointer_button" and e.is_pressed
		if is_use and #hearing > 0 then
			uses.callbacks = {}
			for _, one in ipairs(hearing) do one(win) end
		end
		if is_typed then ui:update() end
		if e.discriminator == "pointer_button" then
			if e.is_pressed and not e.popup then input:hide_focus_indicator() end
		else
			-- Only a press says that somebody goes on with the pointer.
		end
		if with and with.handle_event(e) then return end
		if menu and menu:handle_event(e) then
			if menu and menu.is_closed then close_menu() end
		elseif e.discriminator == "close" then
			open, lasting.is_closing = false, true
		elseif e.discriminator == "drag" then
			dragged(e)
		elseif e.discriminator == "resize" then
			ui:resize(win.w / win.scale, win.h / win.scale, win.scale)
		elseif e.discriminator == "decoration" then
			frame:record_change("")
		elseif e.discriminator == "focus" then
			ui:set_active(e.is_window_focused)
			has_keyboard = e.is_window_focused
			if has_keyboard then
				local all = waiting
				waiting = {}
				for _, one in ipairs(all) do if system.now_ms() < one.deadline_ms then one.callback(win:get_data_offer("clipboard")) end end
			end
			if not e.is_window_focused then o.on_focus_lost() end
		elseif e.discriminator == "pointer_move" then
			-- While the desktop has the pointer for resizing, nothing of it comes here.
			pulled = ""
			has_pointer, pointer_x, pointer_y = true, e.x, e.y
			input:move_pointer(e.x / win.scale, e.y / win.scale)
			show_cursor()
		elseif e.discriminator == "pointer_leave" then
			has_pointer = false
			input:leave_window()
		elseif e.discriminator == "pointer_button" then
			button(e)
		elseif e.discriminator == "scroll" then
			local steps, across, pressed = e.steps_y, e.steps_x, win:get_pressed_modifiers()
			local shift, ctrl = pressed.shift, pressed.ctrl
			local dx, dy = across and across * WHEEL_STEP_PX or e.dx / win.scale, steps and steps * WHEEL_STEP_PX or e.dy / win.scale
			-- As in browsers.
			if shift and dx == 0 then dx, dy = dy, 0 end
			input:scroll_wheel(e.x / win.scale, e.y / win.scale, dy, dx, ctrl)
		elseif e.discriminator == "key" then
			local key = { key_name = e.key, text = e.text, is_shift_pressed = e.shift, is_ctrl_pressed = e.ctrl, is_alt_pressed = e.alt, is_super_pressed = e.is_super_pressed, is_repeat = e["repeat"] or false, time_ms = e.time_ms }
			--: is(key, controls.Key)
			if not input:does_focused_element_capture_key(key) and key_for_all(e) then return end
			local is_taken = input:press_key(key)
			if not is_taken and (e.key == "menu" or e.key == "f10" and e.shift) and not key.is_repeat then open_menu(win.w / 2, win.h / 2) end
			local above = overlay
			if not is_taken and not (above and above.on_unhandled_key(e)) and with then with.on_unhandled_event(e) end
		elseif e.discriminator == "ime" then
			local field = input:get_focused_text_field()
			if field then
				text_field_renderer.get_editor(field):ime(preedit_from_event(e))
				field:record_change()
			end
		else
			-- A frame can be drawn again, or a resize follows.
		end
	end
	local drawn, below, backs_are_new, fainter = 0, backdrop_renderer.new(), false, window_fade.new()
	local function is_stale()
		--: returns(Boolean)
		local over = overlay
		return ui.tree_state.is_redraw_needed or display_list ~= nil and (over_is_new or backs_are_new or over ~= nil and over.is_redraw_needed())
	end
	local function show()
		if menu and menu.is_closed then close_menu() end
		if menu then menu:draw_if_changed() end
		if with then with.draw_if_changed() end
		resize()
		ui:update()
		local shape = o.get_aspect_ratio
		if shape then win:set_aspect_ratio_lock(lasting.content_count == 1 and shape() ~= nil) end
		local behind = o.get_blur_corner_radius_px
		if behind then
			local round = behind(win.can_blur, is_free())
			-- It counts from the next drawing on.
			if win:set_background_blur(round and ui.width or nil, ui.height, round or 0) then ui.tree_state.is_redraw_needed = true end
		end
		local backs = with and with.list_backdrop_areas
		if backs and below:update_areas(backs()) then backs_are_new = true end
		local holes = with and with.list_faded_areas
		if holes and fainter:set_faded_areas(holes()) then backs_are_new = true end
		if is_stale() and win:can_draw_frame() then
			local list, changed = display_list, {}
			--: is(list, Optional(display_lists.DisplayList)); is(changed, List(regions.PixelBounds))
			if ui.tree_state.is_redraw_needed then
				local new, where = ui:create_frame()
				if new then list, changed = new, where end
			end
			if list then
				display_list = list
				local over = overlay
				if over_is_new then changed, over_is_new = { { 0, 0, win.w, win.h } }, false end
				if over then list, changed = over.draw_over(list, changed) end
				list, changed = below:wrap(list, changed, win.w / win.scale, win.h / win.scale, win.scale)
				list, changed = fainter:apply_to_display_list(list, changed, win.w / win.scale, win.h / win.scale, win.scale)
				backs_are_new = false
				win:present_frame(list, changed)
				drawn = drawn + 1
				-- Another element may lie under the pointer now.
				input:update_hover()
				show_cursor()
			end
		end
		for _, message in ipairs(ui:take_errors()) do o.log(message) end
		local field, x, y = input:get_focused_text_field()
		local popup = nil --: is(popup, Optional(popups.Popup))
		if with then
			local other_field, left, top, on = with.get_focused_text_field()
			if other_field then field, x, y, popup = other_field, left, top, on end
		end
		local told = field and field.edited_text.can_change and text_input_from_field(text_field_renderer.get_editor(field):text_input(x * win.scale, y * win.scale, win.scale)) or nil
		if told then told.popup = popup end
		-- A field that was just made has no place until it's drawn, and is told then.
		if not told or math.abs(told.rect.x) < math.huge and math.abs(told.rect.y) < math.huge then win:set_text_input(told) end
	end
	local shown = { options = o, on_hidden = function() end, on_shown = function() end, is_closed = false, shared_window = lasting, get_input_state = function() return { has_keyboard = has_keyboard, pointer_x = has_pointer and pointer_x or nil, pointer_y = has_pointer and pointer_y or nil } end, ui = ui, window = win, read_clipboard = copied, draw_if_changed = show, close = close, set_title = function(new)
			if new == title then return end
			title = new
			if is_front then win:set_title(new) end
			frame:record_change("")
		end, get_ms_until_next_event = function()
			local one, other = menu and menu:get_ms_until_next_event(), with and with.get_ms_until_next_event()
			return one and other and min(one, other) or one or other
		end, on_closed = function()
			close_menu()
			if with then with.close() end
			o.on_closed(win.disconnect_reason)
			ui:close()
		end,
		-- goes_on(e): somebody else has it.
		handle_events = function(events, goes_on)
			for _, e in ipairs(events) do if not goes_on(e) then handle(e) end end
			if #events > 0 and o.on_events_handled then o.on_events_handled() end
			return open
		end,
		-- What hovering changed is drawn with the next frame, which an event announces.
		can_wait_for_events = function() return not (is_stale() and win:can_draw_frame()) and (not menu or menu:is_drawn()) and (not with or with.is_drawn()) end }
	--: is(shown, WindowContent)
	local inside = { window = win, ui = ui, input = input, now_ms = system.now_ms, list_element_paths_at = paths_at, get_pixels_per_unit_at = function(x, y)
			for _, node in ipairs(input:list_nodes_at(x, y)) do
				local is = node.element.control
				if is and is.get_pixels_per_unit then return is.get_pixels_per_unit() end
			end
			return nil
		end, find_element_box = function(is_it)
			local best = nil --: is(best, Optional(String))
			for path in pairs(ui.tree_state.nodes_by_path) do if (not best or #path < #best) and is_it(path) then best = path end end
			local node = best and ui.tree_state.nodes_by_path[best]
			if not node then return nil end
			local x, y, w, h = element_tree.compute_visible_box(node)
			return { x = x, y = y, width = w, height = h }
		end, list_element_boxes = function(is_it)
			local boxes = {} --: is(boxes, List(Box))
			for path, node in pairs(ui.tree_state.nodes_by_path) do
				if not is_it(path) then continue end
				local x, y, w, h = element_tree.compute_visible_box(node)
				boxes[#boxes + 1] = { x = x, y = y, width = w, height = h }
			end
			return boxes
		end, copy_text = function(which, text) set_data_source(win, heard, which, data_exchange.create_text_source(text)) end, set_cursor_shape = function(wanted)
			if wanted == shape then return end
			shape = wanted
			win:set_cursor(wanted)
		end, get_draw_count = function() return drawn end, get_display_list = function() return display_list end, start_drag = function(offered, popup)
			return win:start_drag(offered, display_list and create_drag_picture(display_list, 0, 0, ui.width, ui.height) or nil, popup)
		end, set_overlay = function(new) overlay, over_is_new = new, true end, has_pointer_overlay = function() return overlay ~= nil and overlay.uses_pointer end, paste_data_offer = function(given)
			if input:paste_data_offer(given) then return true end
			if not passing or not passing.find_accepted_media_type(given, false) then return false end
			passing.on_drop_or_paste(given)
			return true
		end, get_cursor_shape = function() return shape end, dispatch_event = function(e)
			handle(e)
			if o.on_events_handled then o.on_events_handled() end
		end }
	--: is(inside, WindowContext)
	shown.window_context = inside
	local add = o.create_extension
	if add then with = add(inside) end
	local function stand(before)
		--: is(before, WindowInputState)
		--: returns()
		if before.has_keyboard then handle({ discriminator = "focus", is_window_focused = true }) end
		local x, y = before.pointer_x, before.pointer_y
		if x and y then handle({ discriminator = "pointer_move", x = x, y = y }) end
	end
	shown.on_hidden = function()
		if has_keyboard then handle({ discriminator = "focus", is_window_focused = false }) end
		if has_pointer then handle({ discriminator = "pointer_leave" }) end
		close_menu()
		local hide = with and with.hide
		if hide then hide() end
		is_front = false
	end
	shown.on_shown = function(before)
		is_front, lasting.options = true, o
		tell_place()
		win:set_title(title)
		-- The window may have another size by now, and shows something else.
		ui:resize(win.w / win.scale, win.h / win.scale, win.scale)
		ui.tree_state.is_redraw_needed, over_is_new, shape = true, true, ""
		stand(before)
	end
	if native and not is_behind then stand(native.input_state) end
	return shown, nil
end

-- For how long the desktop may take to give a new window the focus. If it never does, the keys go where they went before.
local NEW_WINDOW_FOCUS_TIMEOUT_MS = 1000
-- Memory is given back after so long without events. If there is no such pause for LONGEST_MS, for example while a film is playing, it's given back in steps of
-- at most STEP_MS between two frames instead.
local IDLE_COLLECTION_DELAY_MS, MAX_COLLECTION_INTERVAL_MS, COLLECTION_STEP_MS = 400, 10000, 3
-- How long after a window was closed its memory is given back once more.
local SECOND_COLLECTION_DELAY_MS = 2000

local Windows = {}
Windows.__index = Windows

function M.new(system, screen_reader, on_data_copied)
	--: is(system, WindowSystem)
	--: is(on_data_copied, Optional(DataSourceCallback))
	--: is(screen_reader, Optional(atspi.AtspiServer))
	--: returns(Windows)
	local all = {}
	--: is(all, List(WindowContent))
	local uses = { callbacks = {} } --: is(uses, PendingUseCallbacks)
	return setmetatable({ system = system, reader = screen_reader, on_data_copied = on_data_copied, pending_use_callbacks = uses, window_contents = all, last_used_window = nil, activation_token = nil, new_window_awaiting_focus = nil, are_all_closed = false }, Windows)
end

function Windows:find_window_role_error(window_role)
	--: is(window_role, window_roles.WindowRole)
	--: returns(Optional(String))
	local one = self.window_contents[1]
	if one then return one.window:find_role_error(window_role) end
	local problem = self.system.find_window_role_error
	if problem then return problem(window_role) end
	return window_role.discriminator == "pinned" and "here are only ordinary windows" or nil
end

-- What is shown in a window, apart from the window: so that something else can be shown there, and this again later.
local function copy_content(shown)
	--: is(shown, WindowContent)
	--: returns(WindowContent)
	return { options = shown.options, on_hidden = shown.on_hidden, on_shown = shown.on_shown, is_closed = false, shared_window = shown.shared_window, get_input_state = shown.get_input_state, window_context = shown.window_context, ui = shown.ui, window = shown.window, read_clipboard = shown.read_clipboard, draw_if_changed = shown.draw_if_changed, handle_events = shown.handle_events,
		can_wait_for_events = shown.can_wait_for_events, on_closed = shown.on_closed, close = shown.close, set_title = shown.set_title, get_ms_until_next_event = shown.get_ms_until_next_event }
end

-- From now on the window shows this content.
local function show_content(shown, new)
	--: is(shown, WindowContent); is(new, WindowContent)
	--: returns()
	shown.options, shown.on_hidden, shown.on_shown = new.options, new.on_hidden, new.on_shown
	shown.get_input_state, shown.window_context, shown.ui, shown.read_clipboard, shown.draw_if_changed, shown.handle_events = new.get_input_state, new.window_context, new.ui, new.read_clipboard, new.draw_if_changed, new.handle_events
	shown.can_wait_for_events, shown.on_closed, shown.close, shown.set_title, shown.get_ms_until_next_event = new.can_wait_for_events, new.on_closed, new.close, new.set_title, new.get_ms_until_next_event
end

-- What whoever opened it has of what is in a window now.
-- of: the content, if it isn't the one that the window shows now.
local function create_content_handle(self, shown, title, of)
	--: is(self, Windows); is(shown, WindowContent); is(title, String); is(of, Optional(WindowContent))
	--: returns(WindowContentHandle)
	local mine = of or shown
	local ui, content, win = mine.ui, mine.set_title, shown.window
	local function is_in()
		--: returns(Boolean)
		return shown.ui == ui
	end
	return { close = mine.close, switch_to_window = function() win:switch_to_window() end, move_and_resize = function(within, cannot)
		-- The size is the window's, not that of one of several contents.
		if is_in() and shown.shared_window.content_count == 1 then win:move_and_resize(within, cannot) else cannot() end
	end, get_size = function() return win:get_unconstrained_size() end, discard_saved_position = function() if is_in() then win:discard_saved_position() end end, request_activation = function()
		local from = self.last_used_window or win
		local token = self.activation_token
		if not token and from ~= win then token = from:create_activation_token() end
		if token then win:request_activation(token) end
	end, allow_next_window_activation = function() self.activation_token = win:create_activation_token() end, set_window_role = function(there) return win:set_window_role(there) end, set_title = function(new)
		if not is_in() then return end
		content(new)
		if self.reader then self.reader:set_window_title(ui, new) end
	end, set_clipboard = function(offered) set_data_source(win, self.on_data_copied, "clipboard", offered) end, read_clipboard = mine.read_clipboard, replace = function(o)
		if shown.is_closed then return nil, "the window was closed" end
		if not is_in() then
			-- Among those that aren't shown: the new one is there instead, and the window goes on showing what it shows.
			for i, one in ipairs(shown.hidden_contents or {}) do
				if one.ui == ui then
					local native = shown.shared_window
					native.opens_behind = true
					local new, error_message = open_content(self.system, o, nil, self.on_data_copied, self.pending_use_callbacks, native)
					native.opens_behind = nil
					if not new then return nil, error_message end
					new.on_hidden()
					local behind = shown.hidden_contents
					if behind then behind[i] = new end
					local reader = self.reader
					if reader then
						reader:remove_window(ui)
						reader:add_window(new.ui, o.title)
					end
					one.is_closed = true
					one.on_closed()
					native.content_count = native.content_count - 1
					self.has_freed = true
					return create_content_handle(self, shown, o.title, new), nil
				end
			end
			return nil, "something else is there by now"
		end
		shown.shared_window.input_state = shown.get_input_state()
		local closed = shown.on_closed
		local new, error_message = open_content(self.system, o, nil, self.on_data_copied, self.pending_use_callbacks, shown.shared_window)
		if not new then return nil, error_message end
		if self.reader then self.reader:remove_window(ui) end
		show_content(shown, new)
		if self.reader then self.reader:add_window(new.ui, o.title) end
		closed()
		shown.shared_window.content_count = shown.shared_window.content_count - 1
		-- Alone in the window, the new content gets the size that it asks for, as in a window of its own: options.first before options.size, as there.
		local size, first = o.compute_size, o.initial_size
		if (size or first) and shown.shared_window.content_count == 1 then
			local now_w, now_h = win:get_unconstrained_size()
			local w, h = now_w, now_h
			if first then w, h = first.width, first.height elseif size then w, h = size(win:get_available_size()) end
			if w ~= now_w or h ~= now_h then win:move_and_resize(function() return { x = 0, y = 0, w = w, h = h } end, function() end) end
		end
		self.has_freed = true
		return create_content_handle(self, shown, o.title, nil), nil
	end, add_content = function(o)
		if shown.is_closed then return nil, "the window was closed" end
		local stands = shown.get_input_state()
		shown.shared_window.input_state = stands
		local front = copy_content(shown)
		local new, error_message = open_content(self.system, o, nil, self.on_data_copied, self.pending_use_callbacks, shown.shared_window)
		if not new then
			shown.shared_window.options = front.options
			return nil, error_message
		end
		-- After the new one has taken the place, so that the window never stands without the keyboard.
		front.on_hidden()
		local behind = shown.hidden_contents or {}
		behind[#behind + 1] = front
		shown.hidden_contents = behind
		show_content(shown, new)
		-- The window was moved before this was in it: the place is the window's.
		local place, session = shown.shared_window.placement, o.session
		if place and session then session.on_placement_changed(place) end
		if self.reader then self.reader:add_window(new.ui, o.title) end
		return create_content_handle(self, shown, o.title, nil), nil
	end, is_content_shown = is_in, show_content = function()
		local behind = shown.hidden_contents
		if shown.is_closed or is_in() or not behind then return end
		for i, one in ipairs(behind) do
			if one.ui == ui then
				local stands, front = shown.get_input_state(), copy_content(shown)
				front.on_hidden()
				behind[i] = front
				show_content(shown, one)
				one.on_shown(stands)
				return
			end
		end
	end }
end

function Windows:open_window(options, window_role)
	--: is(options, UiWindowOptions)
	--: is(window_role, Optional(window_roles.WindowRole))
	--: returns(Optional(WindowContentHandle), Optional(String))
	if self.are_all_closed then return nil, "the app is ending" end
	local shown, error_message = open_content(self.system, options, window_role, self.on_data_copied, self.pending_use_callbacks, nil)
	if not shown then return nil, error_message end
	self.window_contents[#self.window_contents + 1] = shown
	if options.receives_keys_before_focus then self.new_window_awaiting_focus = { shown = shown, until_ms = self.system.now_ms() + NEW_WINDOW_FOCUS_TIMEOUT_MS } end
	if self.reader then self.reader:add_window(shown.ui, options.title) end
	return create_content_handle(self, shown, options.title, nil), nil
end

-- What comes forward now, before anything else is waited for, does so in the name of whoever got this token from the desktop, such as the program that started this one, and not in that of the window used last.
function Windows:set_activation_token(token)
	--: is(token, String)
	--: returns()
	self.activation_token = token
end

function Windows:copy_text(text)
	--: is(text, String)
	--: returns()
	local win = self.last_used_window
	if win then set_data_source(win, self.on_data_copied, "clipboard", data_exchange.create_text_source(text)) end
end

function Windows:run_at_next_use(callback)
	--: is(callback, Function({ windows.Window }, {}))
	--: returns()
	table.insert(self.pending_use_callbacks.callbacks, callback)
end

function Windows:clear_clipboard()
	local win = self.last_used_window
	if not win then return end
	-- Only its owner can take something away.
	win:set_data_source("clipboard", data_exchange.create_text_source(""))
	win:set_data_source("clipboard", nil)
end

-- Before the program writes down where its windows are, for the last time.
function Windows:report_window_placements()
	for _, one in ipairs(self.window_contents) do one.window:report_placement_change() end
end

function Windows:close_all()
	self.are_all_closed = true
	for _, one in ipairs(self.window_contents) do one.close() end
end

function Windows:list_window_contexts()
	--: returns(List(WindowContext))
	local list = {} --: is(list, List(WindowContext))
	for _, one in ipairs(self.window_contents) do
		local inside = one.window_context
		if inside then list[#list + 1] = inside end
	end
	return list
end

-- Whether an event of this window goes to the one that was opened last and has no focus yet.
local function redirect_key_to_new_window(self, shown, e)
	--: is(self, Windows)
	--: is(shown, WindowContent)
	--: is(e, windows.WindowEvent)
	--: returns(Boolean)
	local heir = self.new_window_awaiting_focus
	if not heir then return false end
	if heir.shown == shown then
		local has_focus = false
		if e.discriminator == "focus" then has_focus = e.is_window_focused else
			-- Only that ends it.
		end
		if has_focus then self.new_window_awaiting_focus = nil end
		return false
	end
	if e.discriminator ~= "key" then return false end
	local inside = heir.shown.window_context
	if not inside or self.system.now_ms() > heir.until_ms then
		self.new_window_awaiting_focus = nil
		return false
	end
	inside.dispatch_event(e)
	return true
end

-- Whether there is a window; run() goes on for one that was opened after it was over.
function Windows:has_open_windows()
	--: returns(Boolean)
	return #self.window_contents > 0
end

-- Something large isn't needed any more, as after closing a window: its memory is given back before the next wait.
function Windows:request_memory_release() self.has_freed = true end

function Windows:run()
	-- used_ms: when something last happened. clean_ms: when memory was last given back. is_clean: whether memory was given back since.
	-- again_ms: memory is given back a second time then, as what a closed window has begun only ends at its next turn, and keeps what it needs until then.
	-- giving: gives back memory, a step at each turn that has nothing else to do.
	local giving = nil --: is(giving, Optional(Function({ Number }, { Boolean })))
	local has_closed, used_ms, clean_ms, is_clean, again_ms = false, self.system.now_ms(), self.system.now_ms(), true, nil --: is(again_ms, Optional(Number))
	while #self.window_contents > 0 do
		local nexts, time = {}, self.system.now_ms()
		--: is(nexts, Map(Number, Number))
		for i, shown in ipairs(self.window_contents) do nexts[i] = shown.ui:run_due_timers(time) end
		-- What one of them changed, another may show.
		for _, shown in ipairs(self.window_contents) do shown.draw_if_changed() end
		if self.reader then self.reader:report_changes() end
		-- Waiting for one wakes up for the others too, but not for the times when they have something to do.
		local wait, now = -1, self.system.now_ms()
		for i, shown in ipairs(self.window_contents) do
			local at, next_ms = shown.window:get_next_poll_deadline_ms(), nexts[i]
			local other = shown.get_ms_until_next_event()
			if other then next_ms = min(next_ms or huge, other) end
			if not shown.can_wait_for_events() then wait = 0 elseif at or next_ms then
				local left = max(0, ceil(min(at and at - now or huge, next_ms or huge)))
				wait = wait < 0 and left or min(wait, left)
			end
		end
		local before_waiting = self.system.create_idle_garbage_collector
		if self.has_freed then self.has_freed, has_closed, is_clean = false, true, false end
		local collect_for = self.system.collect_garbage_for_ms
		if collect_for and not is_clean and now - clean_ms >= MAX_COLLECTION_INTERVAL_MS and now - used_ms < IDLE_COLLECTION_DELAY_MS and wait ~= 0 then
			-- At most half of the time that is left, so that what comes next isn't late.
			local before = now
			local is_through = collect_for(wait < 0 and COLLECTION_STEP_MS or min(COLLECTION_STEP_MS, wait / 2))
			now = self.system.now_ms()
			if is_through then clean_ms = now end
			if wait > 0 then wait = max(0, ceil(wait - (now - before))) end
		end
		-- That can take longer than a frame, so it's only done in a pause.
		local clean_at = again_ms
		if not is_clean then clean_at = used_ms + IDLE_COLLECTION_DELAY_MS end
		if wait ~= 0 and before_waiting and clean_at then
			local rest = max(0, ceil(clean_at - now))
			if rest == 0 then
				local is_again = again_ms ~= nil and now >= again_ms
				giving = before_waiting(has_closed or is_again)
				if has_closed then again_ms = now + SECOND_COLLECTION_DELAY_MS elseif is_again then again_ms = nil end
				has_closed, clean_ms, is_clean = false, now, true
			else wait = wait < 0 and rest or min(wait, rest) end
		end
		if giving and wait ~= 0 then
			if giving(COLLECTION_STEP_MS) then giving = nil else wait = 0 end
		end
		-- ipairs also comes to those that are opened meanwhile.
		local left = {}
		--: is(left, List(WindowContent))
		for i, shown in ipairs(self.window_contents) do
			self.last_used_window, self.activation_token = shown.window, nil
			local events = shown.window:poll(i == 1 and wait or 0)
			if #events > 0 then 
				used_ms = self.system.now_ms()
				if is_clean then clean_ms, is_clean = used_ms, false end
			end
			local handle, is_open = shown.handle_events, true
			is_open = handle(events, function(e)
				-- An event before this one has put something else into the window, which has the rest.
				local new = shown.handle_events ~= handle and shown.window_context
				if new then
					new.dispatch_event(e)
					return true
				end
				return redirect_key_to_new_window(self, shown, e)
			end)
			if shown.handle_events ~= handle then is_open = shown.handle_events({}, function() return true end) end
			local behind = shown.hidden_contents
			if behind then
				local is_closing = shown.shared_window.is_closing
				for k = #behind, 1, -1 do
					local one = behind[k]
					if one and (is_closing or not one.handle_events({}, function() return true end)) then
						table.remove(behind, k)
						if self.reader then self.reader:remove_window(one.ui) end
						one.is_closed = true
						one.on_closed()
						shown.shared_window.content_count = shown.shared_window.content_count - 1
						self.has_freed = true
					end
				end
				-- The one that was shown is closed, and the window goes on with another one.
				local next = not is_open and table.remove(behind)
				if next then
					local stands, closed = shown.get_input_state(), shown.on_closed
					if self.reader then self.reader:remove_window(shown.ui) end
					show_content(shown, next)
					closed()
					shown.shared_window.content_count = shown.shared_window.content_count - 1
					next.on_shown(stands)
					is_open, self.has_freed = true, true
				end
			end
			if is_open then
				left[#left + 1] = shown
			else
				local heir = self.new_window_awaiting_focus
				if heir and heir.shown == shown then self.new_window_awaiting_focus = nil end
				if self.reader then self.reader:remove_window(shown.ui) end
				shown.is_closed = true
				shown.on_closed()
				shown.window:close()
				-- Whoever is remembered keeps its whole view.
				self.last_used_window, has_closed, is_clean = nil, true, false
			end
		end
		self.window_contents = left
	end
end

M.Windows = Windows

return M
