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
--: Box = { x = Number, y = Number, width = Number, height = Number }
--: extends(Box, controls.Box)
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
-- What is dropped on the tab strip or on the other controls beside the window. takes(given) -> the type it's taken as, nil: it isn't. take(given, index): it was dropped, on the tab at that place of the strip; nil: elsewhere.
-- joins(given): it's something that can only go to the controls, a tab: they are shown while it's over the window
--: DropBeside = {
--:   takes = Function({ selections.DataOffer }, { Optional(String) }),
--:   joins = Function({ selections.DataOffer }, { Boolean }),
--:   take = Function({ selections.DataOffer, Optional(Number) }, {}),
--: }
--: Control = { sign = Optional(String), tabs = Optional(List(Tab)), offer_ends = Optional(Function({}, {})), is_cut = Optional(Boolean), buttons = Optional(Function({}, { List(rows.ButtonDescription) })), toolbar = Optional(toolbars.Toolbar), run = Optional(Function({ String }, {})), chooser = Optional(choosers.Chooser), is_done = Optional(Boolean), id = String, label = String, lines = List(String), more = Optional(String), about = Optional(String), is_kept = Boolean, at = Optional(Box), is_wide = Optional(Boolean), field = Optional(fields.Field), on_editing_finished = Optional(Function({ Optional(String) }, {})) }
-- at: where it was asked for; nil: where the pointer is
--: Tool = { id = String, run = Function({ Optional(Point) }, {}) }
--: Point = { x = Number, y = Number }
-- What is dragged and dropped, as ui.window's Passing.
-- A point on a screen, as window.saved_position's: screen: the name of its connector. x, y: relative to it, in logical pixels.
--: Spot = { monitor_connector_name = String, x = Number, y = Number }
--: Passing = { on_drag_moved = Optional(Function({ List(String), Number, Number }, {})), find_draggable_content = Function({ List(String) }, { Optional(selections.DataSource), Optional(String) }), copied = Function({}, { Optional(selections.DataSource) }), find_accepted_media_type = Function({ selections.DataOffer, Boolean }, { Optional(String) }), on_drag_over_changed = Function({ Boolean }, {}), on_drop_or_paste = Function({ selections.DataOffer, Optional(Spot) }, {}) }
-- spot: where a new window should be.
--: Around = { root = Function({ Function({ String }, { elements.Element }) }, { Function({ String }, { elements.Element }) }), is_part = Function({ String }, { Boolean }) }
--: WindowOptions = { drop_beside = Optional(DropBeside), around = Optional(Around), spot = Optional(Spot), person = Optional(elements.UserPreferences), title = String, ui_state = keeping.UiState, view = way.View, initial_size = Optional(Size), page = Function({}, { things.Page }), get_theme = Function({}, { seens.Theme }), controls = Function({}, { List(Control) }), press = Function({ String, Boolean, bindings.CommandEvent }, { Boolean }), handle_pick_click = Function({ List(String) }, { Boolean }), hover = Optional(Function({ List(String) }, { Optional(way.Hovered) })),
--:   saved_presentation_state = Map(String, Json), remember = Function({ String, Json }, {}), restored = Function({ String }, {}), on_focused = Function({}, {}), move_refused = Function({}, {}), on_user_interaction = Function({}, {}), passing = Passing, on_closed = Function({ Boolean }, {}) }
--     replace(options): shows something else in the same window, which closes what was in it (options.closed); nil: not here
-- state(): pdog.window_states' State of the window, where windows have states.
--: Window = { state = Optional(Function({}, { window_states.State })), open_tab = Optional(Function({ WindowOptions }, { Optional(Window), Optional(String) })), come = Optional(Function({}, {})), is_active_tab = Optional(Function({}, { Boolean })), replace = Optional(Function({ WindowOptions }, { Optional(Window), Optional(String) })), open_chooser = Function({ String }, {}), close = Function({}, {}), forget = Function({}, {}), switch_to_window = Function({}, {}), request_activation = Function({}, {}), set_title = Function({ String }, {}), size = Function({}, { Number, Number }), move_and_resize = Function({ planes.WindowRectCallback, Function({}, {}) }, {}), copy = Function({ selections.DataSource }, {}), read_clipboard = Function({ selections.DataOfferCallback }, {}), clipboard = Function({}, { Optional(selections.DataOffer) }),
--:   list_element_paths_at = Function({ Number, Number }, { List(String) }), box = Function({ Function({ String }, { Boolean }) }, { Optional(Box) }), open_menu = Function({ Number, Number, Boolean, Map(Number, markings.MarkingMenuItem), List(markings.MarkingMenuItem), markings.ItemActionCallback }, {}), hide_controls = Function({}, { Boolean }), pan = Optional(Function({ Boolean }, { Boolean })), move = Function({}, { Boolean }), maximize = Optional(Function({}, {})), drag = Function({ selections.DataSource, Optional(String) }, { Boolean }), presentation_actions = List(Tool) }
--: PaletteOptions = { title = String, ui_state = keeping.UiState, page = Function({}, { things.Page }), pictures = Function({ String }, { Optional(pixel_images.PixelImage) }), commands = bindings.Commands, hear = Optional(Function({ controls.Key }, { Boolean })), get_theme = Function({}, { seens.Theme }), takes = Function({ selections.DataOffer }, { Optional(String) }), take = Function({ selections.DataOffer }, {}), on_closed = Function({ Optional(String) }, {}) }
--: PaletteWindow = { close = Function({}, {}), set_clipboard = Function({ selections.DataSource }, {}), allow_next_window_activation = Function({}, {}) }
-- An action that is offered for something: is_destructive: as shipped's Person says it.
--: Offer = {
--:   id = String,
--:   label = String,
--:   is_destructive = Boolean,
--: }
--: SidePreviewContext = { actions = Function({}, { List(Offer) }), run = Function({ String }, {}), main_window_options = WindowOptions, preview_panel = way.SidePreview, contained_items = way.Things, window = Function({}, { Optional(Window) }), person = elements.UserPreferences, close = Function({}, {}), open = Function({ thing.Resource, Presentation, Function({ Boolean, String }, {}) }, {}) }
--: NestIn = {
--:   options = WindowOptions,
--:   person = elements.UserPreferences,
--:   window = Function({}, { Optional(Window) }),
--:   close = Function({}, {}),
--:   open = Function({ thing.Resource, Presentation, Function({ Boolean, String, Optional(Function({}, {})) }, {}) }, {}),
--: }
--: Nester = Function({ thing.Resource, Function({ Boolean, String }, {}) }, { Optional(way.Nest) })
--: PaletteOpener = { open_palette = Function({ PaletteOptions }, { Optional(PaletteWindow), Optional(String) }) }
--: Presentation = { nest_in = Optional(Function({ NestIn }, { WindowOptions, Nester })), preview_beside = Optional(Function({ SidePreviewContext }, { WindowOptions })), REMEMBERED = List(String), open_palette = Function({ PaletteOptions }, { Optional(PaletteWindow), Optional(String) }), open = Function({ WindowOptions }, { Optional(Window), Optional(String) }) }
--: extends(Presentation, PaletteOpener)

return M
