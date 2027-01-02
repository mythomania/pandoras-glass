-- How the windows of things (pdog.resource_window) are shown and reached: what a desktop and a web page do differently. pdog.desktop_presentation is the one for the desktop.
--
--   presentation.open(options) -> a Window, or nil and why there is none
--   presentation.open_palette(options) -> a PaletteWindow above the windows, or nil and why there is none
--     PaletteOptions: page, pictures, commands: ui.palette's. hear(key): asked before all else; true: it was for that. takes(given): whether something can be pasted or dropped there, as in ui.window's Passing; take(given)
--       closed(lost): it's gone; lost: why, if the desktop is
--     PaletteWindow: close(). copy(offered): to the clipboard; also works while one of its items runs. pass_on(): the next window can come to the front because of what was just pressed
--   presentation.preview_beside(beside) -> the Options for open with a preview of what is chosen in the window; nil: not supported
--     Beside: options: those without it. side: whether and how it's shown. things: of the View. window(): the window, once it's open. close(): something in the preview closes the window
--       actions(): what can be done with the chosen things, as the menu offers it for them, in its order. run(id): does one of those
--       open(thing, presentation, told): shows the thing in that presentation. told(is_open, why)
--   presentation.nest_in(inside) -> the Options for open with things nested in parts of the view, and nest(thing, told): what way.Around has as `nest`; nil: not supported
--     NestIn: options, person, window(), close(): as Beside's. open(thing, presentation, told): shows the thing in that presentation. told(is_open, why, focus): focus(): gives it the focus; nil: nothing in it takes it
--   presentation.REMEMBERED: the names of what it wants to have again after a new start (options.remembered), such as the position on the screen
--   Options: view: what is shown. page(): its content, with what the layout puts around it. seen(): how it looks at the moment. first: its size to begin with
--     controls(): what there is besides the content. Which side it's on, when it's visible, and which gesture does what is up to the presentation
--     around: what is around the content in the window: root(content) -> what is shown instead of the content. is_part(path): that element takes the pointer, where empty parts let it through
--     press(name, is_in_text, event) -> whether that was bound to something (ui.input_bindings' scope "thing"). name: of a key, or a control and a gesture, such as "handle:drag"
--     picks(paths) -> whether that click was the answer to a question, so that it does nothing else
--     remember(name, value): one of REMEMBERED is another now. restored(workspace): the desktop put the window there. used(): something was done in it: a good time to save
--     closed(is_lost): the window is gone, by the person or because the desktop is
--   Control: id: "name", "said", "typed", "handle" (for moving the window and for its menu), "copy_path", or "ask" (what another program asks about the thing: label: who asks,
--     lines: its question, buttons: the answers, none if nobody waits), or "loses" (that what is changed is gone when the computer starts anew). label, lines: its text. more: shown while it's pointed at
--     buttons(): a row of buttons (ui.buttons), whose actions `run` runs. is_cut: those that don't fit may be left out, because they are elsewhere too
--     is_kept: it stays visible wherever the pointer is
--     sign: the sign of its action (ui.icons), for a chooser: before what its button says
--     Other ones are settings of the content: chooser: ui.chooser's. Or controls for what goes on in it: toolbar: ui.toolbar's, and run(id): runs the action of a button. is_done: of "copy_path": it has just been copied
--     Of "typed": field, is_wide, done(text), nil if it was canceled. at: a box in the window that it belongs to
--     Of "tabs": tabs: the tabs of the window, of which it shows one, in their order. Tab: label. is_shown, is_unsaved. show(): the window shows it. close()
--   Window: open_menu(x, y, is_held, items, others, chosen): as ui.marking_menu has it; others: what else can be done, for menus with room for more than the slots. hide_controls() -> whether any were visible
--     open_chooser(id): shows the panel of that control, or closes it
--     at(x, y): the paths of what lies there, from the inside out. box(is_it): the box of the element with such a path. size() -> w, h. All in logical pixels
--     move(): from now on the pointer moves the window -> whether there is one. drag(offered, control) -> whether something is being dragged. control: the id of what was pressed, if it's one
--     clipboard(): what is in it, or nil
--     maximize(): fills the screen, or goes back to its size; nil: not here
--     add(options) -> a Window for something else in the same window, as another tab, which the window shows from now on; what was shown stays, behind it; nil: there are no tabs here
--     come(): the window shows this one of its tabs. is_front(): whether it does
--     A presentation may give each tab a window of the desktop instead and have the desktop show them as one (a compositor's groups): add, come and is_front mean the same there
--     tools: actions that only this presentation has
local bindings = require("ui.input_bindings")
local pixel_images = require("draw.pixel_image")
local rows = require("ui.buttons")
--: local folder_action_suggesters = require("actions.folder_action_suggester")
--: local window_control_rows = require("pdog.window_control_rows")
local choosers = require("ui.chooser")
local controls = require("ui.control")
local elements = require("ui.elements")
local fields = require("ui.text_field")
local json = require("web.json")
local keeping = require("ui.persistent_state")
local markings = require("ui.marking_menu")
local planes = require("ui.zoomable_plane")
local seens = require("pdog.theme")
local selections = require("window.data_exchange")
local thing = require("pdog.resource")
local things = require("ui.page_description")
local toolbars = require("ui.toolbar")
local way = require("pdog.viewer")
local window_states = require("pdog.window_states")

local M = {}

--: local Json = json.Json
--: local Box = controls.Box
--: Size = { width = Number, height = Number }
-- offer_ends: of a field that is only offered: it doesn't have the keyboard until ui.input_bindings' "begin rename" was run. Called for whatever else the user does.
--: Tab = {
--:   label = String,
--:   is_active = Boolean,
--:   is_unsaved = Boolean,
--:   activate = Function({}, {}),
--:   close = Function({}, {}),
--:   drag = Function({}, {}),
--: }
--: is_data_type(Tab)
-- What is dropped on the tab strip or on the other controls beside the window. takes(given) -> the type it's taken as, nil: it isn't. take(given, index): it was dropped, on the tab at that place of the strip; nil: elsewhere.
-- joins(given): it's something that can only go to the controls, a tab: they are shown while it's over the window
local DropBeside = {} --: is_interface(DropBeside)
function DropBeside.takes(data_offer)
	--: is(data_offer, selections.DataOffer)
	--: returns(Optional(String))
end
function DropBeside.joins(data_offer)
	--: is(data_offer, selections.DataOffer)
	--: returns(Boolean)
end
function DropBeside.take(data_offer, tab_index)
	--: is(data_offer, selections.DataOffer); is(tab_index, Optional(Number))
	--: returns()
end
-- A folder of the path at the name. show_linked_folder(open_destination): goes there (pdog.navigation's show_in_parent_folder). drag_linked_folder(control_id): drags it; control_id: of the pressed control
--: ParentFolderLink = { linked_folder_name = String, show_linked_folder = Function({ Optional(String) }, {}), drag_linked_folder = Function({ String }, {}) }
--: is_data_type(ParentFolderLink)
-- describe_action_buttons(): called for each drawing. Returns a function that describes the button of an action, or returns nil if there is no such action.
-- has_window_button_outside_control_rows(action_id): whether the window has a button for the action that isn't in these rows.
-- read_open_folder_address(): of the folder that what the window shows is in, nil if it's in none.
-- is_window_content_being_edited: an editing tool is chosen.
--: ControlRowsOfWindow = { window_control_rows = window_control_rows.WindowControlRows, describe_action_buttons = Function({}, { Function({ String }, { Optional(rows.ButtonDescription) }) }), show_control_row_error = Function({ String }, {}), has_window_button_outside_control_rows = Function({ String }, { Boolean }), read_open_folder_address = Function({}, { Optional(String) }), is_window_content_being_edited = Boolean }
--: is_data_type(ControlRowsOfWindow)
--: extends(ControlRowsOfWindow, folder_action_suggesters.OpenFolderAddressDependency)
--: Control = { control_rows_of_window = Optional(ControlRowsOfWindow), list_parent_folder_links = Optional(Function({}, { List(ParentFolderLink) })), sign = Optional(String), tabs = Optional(List(Tab)), offer_ends = Optional(Function({}, {})), is_cut = Optional(Boolean), buttons = Optional(Function({}, { List(rows.ButtonDescription) })), toolbar = Optional(toolbars.Toolbar), run = Optional(Function({ String }, {})), chooser = Optional(choosers.Chooser), is_done = Optional(Boolean), id = String, label = String, lines = List(String), more = Optional(String), about = Optional(String), is_kept = Boolean, at = Optional(Box), is_wide = Optional(Boolean), field = Optional(fields.Field), on_editing_finished = Optional(Function({ Optional(String) }, {})) }
--: is_data_type(Control)
-- at: where it was asked for; nil: where the pointer is
--: Tool = { id = String, run = Function({ Optional(Point) }, {}) }
--: is_data_type(Tool)
--: Point = { x = Number, y = Number }
-- What is dragged and dropped, as ui.window's Passing.
-- A point on a screen, as window.saved_position's: screen: the name of its connector. x, y: relative to it, in logical pixels.
--: Spot = { monitor_connector_name = String, x = Number, y = Number }
local Passing = {} --: is_interface(Passing)
Passing.on_drag_moved = {} --: is_interface_field(Passing.on_drag_moved, Optional(Function({ List(String), Number, Number }, {})))
function Passing.find_draggable_content(element_paths)
	--: is(element_paths, List(String))
	--: returns(Optional(selections.DataSource), Optional(String))
end
function Passing.copied()
	--: returns(Optional(selections.DataSource))
end
function Passing.find_accepted_media_type(data_offer, is_drop)
	--: is(data_offer, selections.DataOffer); is(is_drop, Boolean)
	--: returns(Optional(String))
end
function Passing.on_drag_over_changed(is_acceptable_data_over_window, is_any_data_over_window)
	--: is(is_acceptable_data_over_window, Boolean); is(is_any_data_over_window, Boolean)
	--: returns()
end
function Passing.on_drop_or_paste(data_offer, screen_spot)
	--: is(data_offer, selections.DataOffer); is(screen_spot, Optional(Spot))
	--: returns()
end
-- spot: where a new window should be.
local Around = {} --: is_interface(Around)
function Around.root(build_root_element)
	--: is(build_root_element, Function({ String }, { elements.Element }))
	--: returns(Function({ String }, { elements.Element }))
end
function Around.is_part(element_path)
	--: is(element_path, String)
	--: returns(Boolean)
end
--: WindowOptions = { window_closing_would_stop_playback_or_program = Optional(Function({}, { Boolean })), drop_beside = Optional(DropBeside), around = Optional(Around), spot = Optional(Spot), person = Optional(elements.UserPreferences), title = String, ui_state = keeping.UiState, view = way.View, initial_size = Optional(Size), page = Function({}, { things.Page }), get_theme = Function({}, { seens.Theme }), controls = Function({}, { List(Control) }), press = Function({ String, Boolean, bindings.CommandEvent }, { Boolean }), handle_pick_click = Function({ List(String) }, { Boolean }), hover = Optional(Function({ List(String) }, { Optional(way.Hovered) })),
--:   saved_presentation_state = Map(String, Json), remember = Function({ String, Json }, {}), restored = Function({ String }, {}), on_focused = Function({}, {}), move_refused = Function({}, {}), on_user_interaction = Function({}, {}), passing = Passing, on_closed = Function({ Boolean }, {}) }
--: is_data_type(WindowOptions)
--     replace(options): shows something else in the same window, which closes what was in it (options.closed); nil: not here
-- state(): pdog.window_states' State of the window, where windows have states.
local Window = {} --: is_interface(Window)
Window.state = {} --: is_interface_field(Window.state, Optional(Function({}, { window_states.State })))
Window.open_tab = {} --: is_interface_field(Window.open_tab, Optional(Function({ WindowOptions }, { Optional(Window), Optional(String) })))
Window.come = {} --: is_interface_field(Window.come, Optional(Function({}, {})))
Window.is_active_tab = {} --: is_interface_field(Window.is_active_tab, Optional(Function({}, { Boolean })))
Window.replace = {} --: is_interface_field(Window.replace, Optional(Function({ WindowOptions }, { Optional(Window), Optional(String) })))
function Window.open_chooser(chooser_id)
	--: is(chooser_id, String)
	--: returns()
end
function Window.close()
	--: returns()
end
function Window.forget()
	--: returns()
end
function Window.switch_to_window()
	--: returns()
end
function Window.request_activation()
	--: returns()
end
function Window.set_title(window_title)
	--: is(window_title, String)
	--: returns()
end
function Window.size()
	--: returns(Number, Number)
end
function Window.move_and_resize(compute_window_rect, on_move_failure)
	--: is(compute_window_rect, planes.WindowRectCallback); is(on_move_failure, Function({}, {}))
	--: returns()
end
function Window.copy(data_source)
	--: is(data_source, selections.DataSource)
	--: returns()
end
function Window.read_clipboard(on_clipboard_data_offer)
	--: is(on_clipboard_data_offer, selections.DataOfferCallback)
	--: returns()
end
function Window.clipboard()
	--: returns(Optional(selections.DataOffer))
end
function Window.list_element_paths_at(window_x, window_y)
	--: is(window_x, Number); is(window_y, Number)
	--: returns(List(String))
end
function Window.box(is_wanted_element_path)
	--: is(is_wanted_element_path, Function({ String }, { Boolean }))
	--: returns(Optional(Box))
end
function Window.open_menu(menu_x, menu_y, is_pointer_held, menu_items_by_direction, additional_menu_items, on_menu_item_chosen)
	--: is(menu_x, Number); is(menu_y, Number); is(is_pointer_held, Boolean); is(menu_items_by_direction, Map(Number, markings.MarkingMenuItem))
	--: is(additional_menu_items, List(markings.MarkingMenuItem)); is(on_menu_item_chosen, markings.ItemActionCallback)
	--: returns()
end
function Window.hide_controls()
	--: returns(Boolean)
end
Window.pan = {} --: is_interface_field(Window.pan, Optional(Function({ Boolean }, { Boolean })))
function Window.move()
	--: returns(Boolean)
end
Window.maximize = {} --: is_interface_field(Window.maximize, Optional(Function({}, {})))
function Window.drag(data_source, dragged_control_id)
	--: is(data_source, selections.DataSource); is(dragged_control_id, Optional(String))
	--: returns(Boolean)
end
Window.presentation_actions = {} --: is_interface_field(Window.presentation_actions, List(Tool))
--: PaletteOptions = { title = String, ui_state = keeping.UiState, page = Function({}, { things.Page }), pictures = Function({ String }, { Optional(pixel_images.PixelImage) }), commands = bindings.Commands, hear = Optional(Function({ controls.Key }, { Boolean })), get_theme = Function({}, { seens.Theme }), takes = Function({ selections.DataOffer }, { Optional(String) }), take = Function({ selections.DataOffer }, {}), on_closed = Function({ Optional(String) }, {}) }
--: is_data_type(PaletteOptions)
local PaletteWindow = {} --: is_interface(PaletteWindow)
function PaletteWindow.close()
	--: returns()
end
function PaletteWindow.set_clipboard(data_source)
	--: is(data_source, selections.DataSource)
	--: returns()
end
function PaletteWindow.allow_next_window_activation()
	--: returns()
end
-- An action that is offered for something: is_destructive: as shipped's Person says it.
--: Offer = {
--:   id = String,
--:   label = String,
--:   is_destructive = Boolean,
--: }
--: SidePreviewContext = { actions = Function({}, { List(Offer) }), run = Function({ String }, {}), main_window_options = WindowOptions, preview_panel = way.SidePreview, contained_items = way.Things, window = Function({}, { Optional(Window) }), person = elements.UserPreferences, close = Function({}, {}), open = Function({ thing.Resource, Presentation, Function({ Boolean, String }, {}) }, {}) }
--: is_data_type(SidePreviewContext)
--: NestIn = {
--:   options = WindowOptions,
--:   person = elements.UserPreferences,
--:   window = Function({}, { Optional(Window) }),
--:   close = Function({}, {}),
--:   open = Function({ thing.Resource, Presentation, Function({ Boolean, String, Optional(Function({}, {})) }, {}) }, {}),
--: }
--: is_data_type(NestIn)
--: Nester = Function({ thing.Resource, Function({ Boolean, String }, {}) }, { Optional(way.Nest) })
local PaletteOpener = {} --: is_interface(PaletteOpener)
function PaletteOpener.open_palette(palette_options)
	--: is(palette_options, PaletteOptions)
	--: returns(Optional(PaletteWindow), Optional(String))
end
local Presentation = {} --: is_interface(Presentation); extends(Presentation, PaletteOpener)
Presentation.nest_in = {} --: is_interface_field(Presentation.nest_in, Optional(Function({ NestIn }, { WindowOptions, Nester })))
Presentation.preview_beside = {} --: is_interface_field(Presentation.preview_beside, Optional(Function({ SidePreviewContext }, { WindowOptions })))
Presentation.REMEMBERED = {} --: is_interface_field(Presentation.REMEMBERED, List(String))
Presentation.open_palette = PaletteOpener.open_palette
function Presentation.open(window_options)
	--: is(window_options, WindowOptions)
	--: returns(Optional(Window), Optional(String))
end

M.DropBeside, M.Passing, M.Around, M.Window, M.PaletteWindow, M.PaletteOpener, M.Presentation = DropBeside, Passing, Around, Window, PaletteWindow, PaletteOpener, Presentation
return M
