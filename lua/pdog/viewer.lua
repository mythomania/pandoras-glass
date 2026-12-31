-- A Way shows one kind of thing, such as text or pictures. It doesn't know the layout around it, or the shortcuts and gestures that run actions.
--
--   Way:
--     id
--     shows: the type it supports (web.type_descriptions). For a file in a folder, the type of the file itself
--     open(around, told): told(view), or told(nil) if it can't show this thing, such as a file that isn't a picture. Then the next Way is tried
--     small(begins, read, side, told, of): a preview for lists, at most `side` device pixels large. told(small), or told(nil). After told(small) it may tell a better one of the same thing, any number of times, which then takes its place. begins: the first BEGINS bytes. of: the file, for Ways that read it in another way. nil: there are no previews
--     keeps_small(begins, name): whether the pictures of its previews are kept on the disk, in the app's own cache folder (docs/questions.md, "Thumbnails on the disk"). Only for ones that show the content alone, whatever the settings are. nil: never
--     asked: for a Way that shows something about a thing instead of the thing itself, such as its metadata. It only opens when the user asks for it, with the action that has its id, in a separate window
--       fits(name, shown_by, at): whether this is offered for a thing with this name and address that the Way `shown_by` shows, or nil. title(name): the window's title
--   View:
--     page(): the content
--     find_in_files(text): only of a folder: starts to search in its files, for this if it isn't nil
--     size(w, h): the preferred size in logical pixels. w, h: the available space, nil if unknown
--     shape(): the aspect ratio (width / height) at any size; nil: any
--     out(): the state to restore after a restart, passed as around.saved
--     is_shared: other windows of the thing have the same changes, as they show the same (pdog.open_text). Otherwise each window has its own
--     unsaved(): whether there are changes that aren't in the thing yet. Only actions write them, usually `save`. Until then they're kept, even if the window is closed
--     closing(): called before the window closes, to finish writes that don't need to be requested
--     close(told): the view is no longer shown. told() is called when it has finished writing
--     actions(): the actions that are specific to this kind of thing and available now
--     ask: provides a parameter of an action directly on the thing, such as an area of a picture
--     again(data): restores a change from Change.kept, after a restart
--     tools: editing tools, the first one is the default; nil: it's read-only, or always editable, like a text
--     things: only for views that contain other things. at(paths): the one there. chosen(), choose(thing): the selection. came(names, told): the user has just added these, so they get selected once they exist; told() then, unless the user has selected something else since. over(paths or nil): something is dragged over it. held(held or nil): what is dragged over it, shown where it would be; its name can be another one than it gets. renamed(from, to). hover(paths): what is shown beside the pointer while it rests there; nil: nothing. steps(): the pdog.neighbor_navigation through them as they are shown now, which goes along with what is opened from there; nil: none
--     is_place: it shows what is in the thing as a folder is shown, so the thing is gone through like one: what is opened from it goes on in the same window (pdog.navigation)
--     history: only for views with their own undo, such as texts. can(is_forth), step(is_forth) -> whether it was done, text: what the next step back is called
--       steps() -> all its steps that are done, the oldest first, and all that are undone, the one that Redo does next last. nil: it can't list them
--     behind(): the background for transparent parts, as in pdog.appearance; nil: the thing isn't transparent
--     mode(): how it fills its window (ui.object_fit), if that can be changed now; nil: it can't
--     is_shaped(): it currently has its own shape, so its window has no rounded corners
--     takes(w, h): the area that reacts to the pointer, in a space of w by h logical pixels. The rest is passed to whatever is behind the window. nil: everywhere. {}: where something is drawn
--       Only for views that know better, or cheaper, than way.taken
--     documents(name): the content of a `document` element of the page (ui.window_renderer)
--     point(box_of, x, y): a menu is about to open at this position in the window, so actions should apply to what is there. box_of(is_it): the box of the element with a matching path
--     label(id): a more specific label for one of its actions than the usual one, or nil
--     zoom(by): multiplies the scale; nil: resets it. No zoom: the size is fixed
--     is_paper: it has a plain background, so it needs an outline to stand out from what is behind it. Pictures don't. Such a view also shows text that has to stay readable over other
--       windows, unless the settings say otherwise (`stacking.needs_readable_background`)
--     readable(w, h): where in a window of that size, in logical pixels, it shows what has to stay readable; nil: everywhere. No view says it yet
--     toolbars(): controls for what goes on in it, such as playing (ui.toolbar). Their buttons run its actions
--     choosers(): settings that have a control of their own beside it, such as how it's sorted (ui.chooser). Each is an action, too, with its id
--     places(): the places inside it that the command palette can jump to
--     looked(): the thing may have been changed by others, so check again
--     shows_as(): of a view with other views (the actions with the slot group "view" in pdog.default_configuration): the id of the one that leads to what is shown now, which isn't offered meanwhile; nil: none does
--     default_of(id): of such an action, also the one that shows_as gives: the Default of its view; nil: no setting says whether files of this kind open so
--       Default: label: the kind of file, as in "Always open JSON files as…". is_now: by the settings, files of this kind open in this view. set(): they do from now on
--     hold(id, is_down, input) -> whether it has a use for it: the key of a held binding (ui.input_bindings) went down or came up, such as one that moves while it's held. Each that it took comes up again
--       input: the key is held for this pointer input, such as "content:space+drag", which the binding with this id has: while it's down, the view asks drag_of for that name instead of the one
--       without the key. When it comes up: whether a drag used it, as what the key does otherwise is only left out then
--     key_moved(kernel_number, is_down): a key went down or came up while the window has the keyboard and nothing over the view does, such as a menu, by the kernel_number of window.window's events. It does the
--       same as without this, unless uses_key says otherwise. kernel_number nil: all came up without the view being told, as the window lost the keyboard
--     uses_key(key, tells_moved) -> whether it uses this key, before it's asked what is bound to it. tells_moved: key_moved is told of keys here; false: the system can't
--     keep_still(is_still): a pointer button is down in it or a menu about it is open (true), or neither any more (false): what moves by itself, such as the rows of a list that
--       sorts itself again, stays where it is meanwhile. Whoever shows the view calls it, and only when the value is another one. It can be closed while it's true
--     says(): a message about how the view differs from the thing, such as that the file no longer exists, or nil
--     notes(): a line shown beside the name like says(), but which alone keeps it visible only if the second result is true
--     reload(told): reads everything again and keeps unsaved changes. told(nil) when done, or told(why). nil: there is nothing to read
--     text(): the field with its text, if it's shown as one now, for changes in several texts at once; nil: it isn't
--     go_to_text(): for a view that isn't showing its text now, but could: does so and gives the field, as from text(). nil: it can't, or always shows it
--     cancel() -> whether something was open in it that Escape closes, such as a search
--     given(): what is copied or dragged to other programs instead of the thing, if the view differs from it; nil: the thing
--     begins_editing: when it's opened for the first time, editing is on, with the first tool
--   Tool:
--     id: that of its action
--     says: instructions for the user
--     begin(), finish(): finish() keeps the changes
--     give_up() -> whether an operation in progress was canceled. Earlier changes are kept
--     press(key) -> whether the tool used this key (as in ui.input_bindings), before it means anything else in the window; nil: none
--     stays: undo doesn't end the tool, because each use of it is one step
--     yields_escape: Escape only ends it if nothing in the view has a use for that key, such as a search bar
local display_lists = require("draw.display_list")
local arranging = require("pdog.list_sorting")
local choosers = require("ui.chooser")
local color_choosers = require("ui.color_chooser")
local confirms = require("pdog.confirmation_dialog")
local controls = require("ui.control")
local fields = require("ui.text_field")
local looks = require("ui.style_sheets")
local pixel_images = require("draw.pixel_image")
local texts_at = require("pdog.file_texts")
local timers = require("ui.timer")
local described = require("web.type_descriptions")
local declared = require("data.declared")
local declared_settings = require("pdog.settings_schema")
local edits = require("text.edit")
local descriptions = require("data.description")

local elements = require("ui.elements")
local invoking = require("actions.action")
local json = require("web.json")
local listed = require("pdog.folder_snapshot")
local listing = require("search.item_list")
local stepping = require("pdog.neighbor_navigation")
local keeping = require("ui.persistent_state")
local palettes = require("ui.palette")
local planes = require("ui.zoomable_plane")
local reaching = require("pdog.resource_client")
local results = require("results")
local seens = require("pdog.theme")
local selections = require("window.data_exchange")
local shown = require("ui.window_renderer")
local thing = require("pdog.resource")
local things = require("ui.page_description")
local toolbars = require("ui.toolbar")

local tables = require("tables.table")
local controls = require("ui.control")

local M = {}

M.STOPPED = "It was stopped."

--: local Json = json.Json
-- A change that was made. text: such as "rename “sea”". back, forth: undo and redo. told(nil), or told(why) if it failed.
-- stop(): ends going back or forth early, if that takes a while; told(M.STOPPED) follows, unless it was finished anyway. The next back or forth in the same direction does the rest.
-- brought(is_forth): the items that are in folders because of the change, or because it was undone.
--: Brought = { folder_at = String, name = String }
-- offers_name: it added one new item, and nobody has chosen its name yet.
--: Change = { offers_name = Optional(Boolean), text = String, stop = Optional(Function({}, {})), brought = Optional(Function({ Boolean }, { List(Brought) })), kept = Optional(Function({}, { Json })), back = Function({ Function({ Optional(String) }, {}) }, {}), forth = Function({ Function({ Optional(String) }, {}) }, {}) }
-- is_shaped: it has transparent parts, and so its own shape. way: the Way that made it, once known.
-- table: the first rows, for ui.grid_view. drawn(options): draws it itself; text has the same without its look. size: of usual text, high: of all of it, logical pixels. seen(): how its Way looks.
--: Drawing = { person = elements.UserPreferences, size = Number, height_px = Number, get_theme = Function({}, { seens.Theme }) }
-- count: of a folder, how many items it has that aren't hidden.
--: Thumbnail = { count = Optional(Number), table = Optional(tables.Table), create_renderer = Optional(Function({ Drawing }, { shown.DocumentView })), picture = Optional(pixel_images.PixelImage), text = Optional(String), is_shaped = Optional(Boolean), way = Optional(String) }
--: ThumbnailRequest = { at = String, name = String, reach = reaching.ResourceClient, types = described.TypeDescriptions, viewed_part = thing.Resource }
-- What is dragged over a view, before it's there.
--: Held = { name = String, small = Thumbnail }
-- The item under the pointer, whose preview is known already and says more than the view shows of it.
--: Hovered = { key = String, small = Thumbnail }
-- One file for other programs. write tells its content.
--: Given = { name = String, type = String, write = Function({ Function({ Optional(String) }, {}) }, {}) }
-- What a View gets from its window:
--   frame: the window, for planes that resize it when zooming; nil: the view doesn't control the size
--   starts_still: it's shown in a part of another window, where nothing plays before the user has it play
--   goes_on: `saved` is of a view that was open until now, in a tab that moved to this window: what it was doing goes on, so a film that played plays
--   has_side_preview: a View with `side_preview` has it shown there
--   nest(thing, told) -> a Nest: opens the thing by its own Way in a part of this window (pdog.embedded_viewer), sharing what is unsaved and undone with its other windows. told(is_open, why not). nil: not possible here,
--     as in a page or in what is nested itself. Only after the view was shown
--     Nest: element(): what shows it, for the view to place; nil until it's open; whoever describes it is told when that changes. has_focus(): the focus is in it; read while something is described, that is described again
--       enter(): gives it the focus. close()
--   window_size() -> w, h: how large the window is now (logical pixels), 0 before it's open
--   make_room(w, h) -> give_back(): enlarges the window to at least this size (logical pixels), as far as the screen allows, also if the user has resized it. give_back() restores its size,
--     unless it was resized in the meantime
--   begins: the first BEGINS bytes of the file, to check whether the Way supports it. read: the whole content, read once for all Ways that are asked. read_again: the current content
--   version(): which version of the file was read or written last; nil: nobody knows. is_still(version, hear): whether the file is that one. Then it needn't be read again. knows(version): the file is this one by now, as another window of the program has read or written it
--   replace: writes new content, but only if the file still has the content that was last read or written
--   note(): saves the current out() immediately, even if the program ends right after
--   label(id), key(id): an action's label, and its shortcut as shown to the user, or nil. sign(id): the sign that it's known by (ui.icons), or nil. at(): the current address of the thing
--   is_draft: the thing has no place yet: it's kept with the program's state until somebody saves it somewhere (docs/capture.md)
--   is_derived: the content was made from the thing by a Way that passes it to this one. So it can't be edited, and the thing's address and name say nothing about it
--   format: of derived content, the id of its format (pdog.document_formats) where its name doesn't say it
--   render(names, text): of derived data, a text in it as a document: names lead to it (data.data_outline's names), text is its value. nil: it is shown as it is written
--     Rendered: content in the format with the id `format` (pdog.document_formats); summary: what stands for it while it is folded, such as "3,000 words"
--   follow(folder_at, name, hear): like pdog.folder_watcher, until the window closes
--   add(name, content, said): creates a file next to this one. content: as in pdog.undoable_actions. said: a message for the user about it, or nil. put_in_trash(content, told): as if the file had been deleted with this content; told(nil), or told(why)
--   small: a preview, nil until it's ready; whoever asks while drawing is notified. small_again: discards these previews
--   seen(id, thing): the look for the Way with this id
--   choose_among(title, items): lets the user pick one of these in a list that can be searched, whose `run` is then called; nil: not here
--   confirm(asked): asks the user before something that loses data (pdog.confirmation_dialog); nil: this can't be asked here
--   change_files: copy(thing, folder, told) and remove(path, told), as pdog.undoable_actions's: folder and path on the disk; remove moves it to the trash. nil: not possible here
--   did(change): registers a change for undo. edited(so): turns editing on or off, as if the user had done it
--   copy(offered): to the clipboard. copied(hear): the clipboard's content or nil, once the window has the keyboard focus
--   click(p): the content was clicked where nothing else takes it; runs what is bound to "content:click" or "content:double"
--   press(input) -> whether what is bound to this pointer input did something: "text:double" is a double click in a text that isn't being edited
--   refuse(why): the Way is for this kind of thing and can't show this one. Said in the window for as long as another Way shows it; then the Way tells nil
--   color_dialog: as in ui.color_chooser
--   kept_view(at) -> what the View of the thing there gave with `out` when it was last closed, or nil. keep_view(at, out): keeps that, as if such a View was closed now; nothing happens while a window shows it, or has left unsaved changes there. For a View that uses other things without opening them. nil: nothing is kept
--   tried_background(): a color that is only shown behind the transparent parts for now, instead of what the look has; nil: none
--   pick_color(got): lets the user pick a color from the screen (pdog.eyedropper). got(color): 0xAARRGGBB; not called if it's canceled; nil: not supported
--   drag_of(input): what a drag on the content is bound to: the id of the first binding for a pointer input such as "content:drag", "content:shift+drag", "content:middle+drag" or, with a key held (View.hold), "content:space+drag", or nil. The View does it. among: only these count, as each kind of thing has its own; nil: all
--   keep(): out() has changed. sized(): size() has changed
--   follow_link(address): somebody pressed a link in the thing. A web address opens in the browser, everything else is a file, seen from the thing. nil: nothing can be opened
--   view_setting(id): the entry of the setting `default_view` with this id, or nil if there is none; nil: settings can't be changed here
--   opens(press): whether this press opens the item it's on. link_to(thing): the address of a web page that shows it; nil: this isn't a web page
--   against: another file, whose text is the base that this one's is compared with for as long as the view is open. follow(told) -> stop(): told(bytes) once it's read and again when it changes; told(nil, why) if it can't be read
-- change_model(f): f(its settings for models) -> the Change of one. nil: nothing can be written here.
-- steps_in(folder_at, sort, filter): the pdog.neighbor_navigation through a folder that is shown so (pdog.folder_neighbors); nil: there is none here
-- arrange(kind, arranged): what the settings say of this list, whose kind has that id (pdog.list_types); what is nil in it stays. arrange_all(kind, what): what they say of that ("sort", "filter" or "layout") for this list holds for all lists of its kind from now on. nil: nothing can be written here. clock(): nil: nobody knows it
-- A file that the program itself uses, such as its settings. While a window shows it, the text in the window applies, even if it isn't saved yet.
--   description: the allowed content
--   problem(): why it can't be written, or nil
--   copied(from, to): the changed lines, for the clipboard, or nil if one of the texts can't be read; and the names of removed entries
--   open(shown) -> held: a change that wasn't written to the file yet, which the window takes over; nil: none
--     changed(): the text has changed. save(text, done): done(whether it was saved, why not)
--     close(is_handed): the window closes. is_handed: unsaved changes are to be written, now or later. -> whether that is taken care of
--: Shown = { text = Function({}, { String }), set = Function({ String }, {}) }
--: Applying = { held = Optional(String), changed = Function({}, {}), save = Function({ String, Function({ Boolean, String }, {}) }, {}), close = Function({ Boolean }, { Boolean }) }
--: Rendered = {
--:   content = String,
--:   format = String,
--:   summary = String,
--: }
--: Applied = { description = descriptions.Description, problem = Function({}, { Optional(String) }), copied = Function({ String, String }, { Optional(selections.DataSource), List(String) }), open = Function({ Shown }, { Applying }) }
-- measure(folder_at) -> a search.item_list Listing of what takes up the space below the folder there (disks.disk_usage's); nil, or no such function: it's measured through `list`
-- is_cut(thing): it was cut and hasn't been pasted yet. sample(names, listed, folder_at): a list that stands for many things (Many); nil: things are there anyway
--: Content = OneOf(String, Function({ String, String, Function({ Optional(String) }, {}) }, {}))
-- is_missing(thing): whether it's a link to something that isn't there; nil: that isn't known here
-- empty_text: what a folder shows when nothing is in it; nil: the usual
--: ChangeFiles = { copy = Function({ thing.Resource, String, Function({ Optional(Change), String }, {}) }, {}), remove = Function({ String, Function({ Optional(Change), String }, {}) }, {}) }
--: Nest = {
--:   element = Function({}, { Optional(elements.Element) }),
--:   has_focus = Function({}, { Boolean }),
--:   enter = Function({}, {}),
--:   close = Function({}, {}),
--: }
--: Against = { name = String, follow = Function({ Function({ Optional(String), String }, {}) }, { Function({}, {}) }) }
-- An entry of the setting `default_view`. value: what it has; nil: nothing was set. set(value): changes it; nil: takes the entry out of the settings, so that the usual view counts, also when that becomes another one
--: ViewSetting = {
--:   value = Optional(String),
--:   set = Function({ Optional(String) }, {}),
--: }
--: Default = {
--:   label = String,
--:   is_now = Boolean,
--:   set = Function({}, {}),
--: }
--: ViewerContext = {
--:   view_setting = Optional(Function({ String }, { Optional(ViewSetting) })),
--:   against = Optional(Against),
--:   knows = Optional(Function({ String }, {})),
--:   add_to = Optional(Function({ String, Content, String, Boolean, Function({ Boolean }, {}) }, {})),
--:   save_as = Optional(Function({ String, Content, String, Function({ Boolean }, {}), Function({}, {}) }, {})),
--:   is_draft = Boolean,
--:   is_missing = Optional(Function({ thing.Resource }, { Boolean })),
--:   empty_text = Optional(String),
--:   follow_link = Optional(Function({ String }, {})),
--:   color_dialog = Optional(color_choosers.ColorDialog), pick_color = Optional(color_choosers.ScreenColorPicker), tried_background = Function({}, { Optional(Number) }),
--:   ask_text = Optional(Function({ String, String, Optional(controls.Box), Function({ String }, {}) }, {})),
--:   kept_view = Optional(Function({ String }, { Optional(Json) })), keep_view = Optional(Function({ String, Json }, {})),
--:   confirm = Optional(Function({ confirms.Asked }, {})),
--:   choose_among = Optional(Function({ String, List(palettes.PaletteItem) }, {})),
--:   change_files = Optional(ChangeFiles),
--:   version = Optional(Function({}, { Optional(String) })),
--:   is_still = Optional(Function({ String, Function({ Boolean }, {}) }, {})),
--:   begin_edit = Optional(Function({}, {})),
--:   press = Optional(Function({ String }, { Boolean })),
--:   click = Function({ controls.PressEvent }, {}),
--:   drag_of = Function({ String, Optional(List(String)) }, { Optional(String) }),
--:   refuse = Function({ String }, {}),
--:   is_derived = Optional(Boolean),
--:   format = Optional(String),
--:   render = Optional(Function({ List(String), String }, { Optional(Rendered) })),
--:   timers = timers.TimerQueue,
--:   files = Optional(Files),
--:   list = Optional(Function({ String, Optional(listed.Listed), Function({ Optional(listed.Listed), String }, {}), Optional(Boolean) }, {})),
--:   measure = Optional(Function({ String }, { Optional(listing.Listing) })),
--:   is_cut = Optional(Function({ String }, { Boolean })),
--:   sample = Optional(Function({ List(String), listed.Listed, String }, { List(thing.Resource) })),
--:   arrange = Optional(Function({ String, arranging.Arranged }, {})),
--:   steps_in = Optional(Function({ String, Map(String, String), Map(String, String) }, { stepping.Stepping })),
--:   arrange_all = Optional(Function({ String, OneOf("sort", "filter", "layout") }, {})),
--:   change_model = Optional(Function({ Function({ declared_settings.Model }, { declared.Change }) }, {})),
--:   clock = Optional(Function({}, { arranging.Clock })),
--:   written = Optional(arranging.PropertyFormatter),
--:   opens = Function({ controls.PressEvent }, { Boolean }),
--:   link_to = Optional(Function({ thing.Resource }, { String })),
--:   frame = Optional(planes.ResizableWindow),
--:   has_side_preview = Optional(Boolean),
--:   nest = Optional(Function({ thing.Resource, Function({ Boolean, String }, {}) }, { Optional(Nest) })),
--:   starts_still = Optional(Boolean),
--:   goes_on = Optional(Boolean),
--:   window_size = Optional(Function({}, { Number, Number })),
--:   make_room = Optional(Function({ Number, Number }, { Function({}, {}) })),
--:   applied = Optional(Applied),
--:   resource = thing.Resource,
--:   viewed_part = thing.Resource,
--:   saved_state = Optional(Json),
--:   resource_client = reaching.ResourceClient,
--:   types = described.TypeDescriptions,
--:   person = elements.UserPreferences,
--:   kept = keeping.UiState,
--:   now_ms = Function({}, { Number }),
--:   log = Function({ String }, {}),
--:   show_message = Function({ String }, {}),
--:   begins = Function({ results.ResultCallback(String) }, {}),
--:   read = Function({ results.ResultCallback(String) }, {}),
--:   read_again = Function({ results.ResultCallback(String) }, {}),
--:   read_parts = Optional(Function({ Boolean, Function({ String, Boolean }, { Boolean }), results.ResultCallback(Boolean) }, {})),
--:   replace = Function({ String, results.ResultCallback(Boolean) }, {}),
--:   replace_parts = Optional(Function({ Function({}, { Optional(String), Optional(String) }), results.ResultCallback(Boolean) }, {})),
--:   note = Function({}, {}),
--:   label = Function({ String }, { String }),
--:   key = Function({ String }, { Optional(String) }),
--:   sign = Function({ String }, { Optional(String) }),
--:   get_address = Function({}, { String }),
--:   follow = Function({ String, Optional(String), Function({}, {}) }, {}),
--:   add = Function({ String, Content, Optional(String) }, {}),
--:   put_in_trash = Function({ String, Function({ Optional(String) }, {}) }, {}),
--:   get_theme = Function({ String, thing.Resource }, { seens.Theme }),
--:   small = Function({ thing.Resource }, { Optional(Thumbnail) }),
--:   small_again = Function({ List(thing.Resource) }, {}),
--:   did = Function({ Change }, {}),
--:   on_state_changed = Function({}, {}),
--:   copy = Function({ selections.DataSource }, {}),
--:   copied = Function({ selections.DataOfferCallback }, {}),
--:   edited = Function({ Boolean }, {}),
--:   run = Function({ String, List(thing.Resource) }, {}),
--: }
-- texts: those of several files at once (pdog.file_texts), and path: of the thing. open(path, place, told): opens this file in its own window, and shows the place if its View has a `text`; then told(the field with it). nil: it isn't on a disk that this program can reach
-- indexing: of this folder or any other; nil: not supported here. can_add(): it isn't indexed yet, and could be. add(): asks first if somebody has to agree. searched(): files were read to search in it; indexes it if somebody has set that. info(): how far the index is, in words, or nil without one. open(): the window with all
--   recheck(done): asks for all changes that the index doesn't know yet, and then calls done()
--: IndexInfo = { said = String, is_done = Boolean }
--: Indexing = { can_add = Function({}, { Boolean }), add = Function({}, {}), searched = Function({}, {}), info = Function({}, { Optional(IndexInfo) }), open = Function({}, {}), recheck = Function({ Function({}, {}) }, {}) }
--: Files = { indexing = Optional(Indexing), path = String, texts = texts_at.Texts, open = Function({ String, fields.QuotedTextRange, Optional(Function({ fields.Field }, {})) }, {}) }
-- Something that a folder's window shows in place of its items (pdog.finding_in_files). set_text(text): searches for this. ask(): it gets the keyboard. again(): the files or texts have changed
--: Searching = { set_text = Function({ String }, {}), page = Function({ looks.StyleSheet }, { things.Page }), out = Function({}, { Json }), actions = Function({}, { List(invoking.Action) }), ask = Function({}, {}), again = Function({}, {}), close = Function({}, {}) }
--: Tool = { yields_escape = Optional(Boolean), press = Optional(Function({ String }, { Boolean })), is_active_after_undo = Optional(Boolean), id = String, usage_hint = String, activate = Function({}, {}), finish = Function({}, {}), cancel_current_operation = Function({}, { Boolean }) }
-- A selection of very many things (pdog.large_selection): a List(Thing) with a few of them stands for it. of(list): nil: the list is all there is.
-- status(i): as in pdog.folder_snapshot, "": unknown. is_folder(i)
--: Many = { folder_at = String, status = Function({ Number }, { String }), is_folder = Function({ Number }, { Boolean }), count = Number, at = Function({ Number }, { String }), name = Function({ Number }, { String }), thing = Function({ Number }, { Optional(thing.Resource) }) }
--: Manys = { of = Function({ List(thing.Resource) }, { Optional(Many) }), whole = Function({ List(thing.Resource), Function({ List(thing.Resource) }, {}) }, { Function({}, {}) }) }
-- has(thing): it's one of the chosen ones.
--: Things = { steps = Optional(Function({}, { Optional(stepping.Stepping) })), has = Function({ thing.Resource }, { Boolean }), held = Optional(Function({ Optional(Held) }, {})), at = Function({ List(String) }, { Optional(thing.Resource) }), list_selected_resources = Function({}, { List(thing.Resource) }), choose = Function({ thing.Resource }, {}), came = Function({ List(String), Optional(Function({}, {})) }, {}), renamed = Function({ String, String }, {}), over = Function({ Optional(List(String)) }, {}), hover = Optional(Function({ List(String) }, { Optional(Hovered) })) }
-- A preview beside the thing, of what is chosen in it. wide(): in logical pixels; nil: it's hidden. set_wide(wide): the user has changed it.
-- several(): what the view says of the chosen things while they're more than one; nil: nothing, or the view never does. Whoever describes something with it is told when it's different.
--: SidePreview = {
--:   get_width_px = Function({}, { Optional(Number) }),
--:   set_wide = Function({ Number }, {}),
--:   several = Optional(Function({}, { Optional(Several) })),
--: }
-- count: how many are chosen. tiles(): a table of their previews, all of them, in the order of the view; look: the sheet that it's written for; pictures, documents: what its
-- names stand for, as ui.window_renderer's. summed(): what they have together (arranging.summed). read(keys): reads what is inside the things with these keys, for what that has as unread
--: Several = {
--:   count = Number,
--:   tiles = Function({}, { things.PageElement }),
--:   look = looks.StyleSheet,
--:   pictures = Function({ String }, { Optional(pixel_images.PixelImage) }),
--:   documents = Function({ String }, { shown.DocumentView }),
--:   summed = Function({}, { arranging.Summed }),
--:   read = Function({ List(String) }, {}),
--: }
-- of: what tells the step from every other one. text: what it did, as History.text names it.
--: OwnStep = {
--:   of = edits.Edit,
--:   text = String,
--: }
--: History = {
--:   can = Function({ Boolean }, { Boolean }),
--:   step = Function({ Boolean }, { Boolean }),
--:   text = String,
--:   steps = Optional(Function({}, { List(OwnStep), List(OwnStep) })),
--: }
-- rects(): the area that takes the pointer, in whole logical pixels.
-- says: a key that changes whenever rects would. is_part: instead, the boxes of the elements at these paths. If all are nil, the region is computed from what the window shows.
--: Takes = { is_part = Optional(Function({ String }, { Boolean })), says = Optional(String), rects = Optional(Function({}, { Optional(List(display_lists.LogicalRect)) })) }
-- A place inside the thing to jump to. key: stable. label: only its name. words: more search terms. note: its type, such as "Sheet"
--: Place = { key = String, label = String, words = Optional(String), note = String, go = Function({}, {}) }
-- about(): a line on what it is, such as the size of an image.
--: View = {
--:   is_shared = Optional(Boolean),
--:   begins_editing = Optional(Boolean),
--:   mode = Optional(Function({}, { Optional(String) })),
--:   go_to_text = Optional(Function({}, { fields.Field })),
--:   find_in_files = Optional(Function({ Optional(String) }, {})),
--:   about = Optional(Function({}, { Optional(String) })),
--:   toolbars = Optional(Function({}, { List(toolbars.Toolbar) })),
--:   text = Optional(Function({}, { Optional(fields.Field) })),
--:   cancel = Optional(Function({}, { Boolean })),
--:   choosers = Optional(Function({}, { List(choosers.Chooser) })),
--:   page = Function({}, { things.Page }),
--:   size = Function({ Optional(Number), Optional(Number) }, { Number, Number }),
--:   shape = Optional(Function({}, { Optional(Number) })),
--:   close = Function({ Function({}, {}) }, {}),
--:   closing = Optional(Function({}, {})),
--:   unsaved = Optional(Function({}, { Boolean })),
--:   serialize_state = Function({}, { Optional(Json) }),
--:   get_status_message = Optional(Function({}, { Optional(String) })),
--:   hold = Optional(Function({ String, Boolean, Optional(String) }, { Boolean })),
--:   set_automatic_movement_paused = Optional(Function({ Boolean }, {})),
--:   key_moved = Optional(Function({ Optional(Number), Boolean }, {})),
--:   uses_key = Optional(Function({ controls.Key, Boolean }, { Boolean })),
--:   notes = Optional(Function({}, { Optional(String), Boolean })),
--:   given = Optional(Function({}, { Optional(Given) })),
--:   find_large_image = Optional(Function({ String }, { Optional(shown.LargeImage) })),
--:   pictures = Optional(Function({ String }, { Optional(pixel_images.PixelImage) })),
--:   documents = Optional(Function({ String }, { shown.DocumentView })),
--:   point = Optional(Function({ Function({ Function({ String }, { Boolean }) }, { Optional(controls.Box) }), Number, Number }, {})),
--:   actions = Function({}, { List(invoking.Action) }),
--:   places = Optional(Function({}, { List(Place) })),
--:   ask = Optional(invoking.ArgumentRequestHandler),
--:   tools = Optional(List(Tool)),
--:   again = Optional(Function({ Json }, { Optional(Change) })),
--:   label = Optional(Function({ String }, { Optional(String) })),
--:   things = Optional(Things),
--:   is_place = Optional(Boolean),
--:   history = Optional(History),
--:   zoom = Optional(Function({ Optional(Number) }, {})),
--:   behind = Optional(Function({}, { String })),
--:   is_shaped = Optional(Function({}, { Boolean })),
--:   takes = Optional(Function({ Number, Number }, { Optional(Takes) })),
--:   check_for_changes = Function({}, {}),
--:   shows_as = Optional(Function({}, { Optional(String) })),
--:   default_of = Optional(Function({ String }, { Optional(Default) })),
--:   reload = Optional(Function({ Function({ Optional(String) }, {}) }, {})),
--:   is_paper = Optional(Boolean),
--:   readable = Optional(Function({ Number, Number }, { List({ x = Number, y = Number, w = Number, h = Number }) })),
--:   side_preview = Optional(SidePreview),
--: }
-- control: the id of the control beside the window that does the same (pdog.default_configuration, `beside`); nil: none.
--: AskedFor = { control = Optional(String), action = String, fits = Function({ String, Optional(String), String }, { Boolean }), title = Function({ String }, { String }) }
--: Viewer = { keeps_small = Optional(Function({ String, String }, { Boolean })), on_demand_options = Optional(AskedFor), id = String, supported_type_name = String, open = Function({ ViewerContext, Function({ Optional(View) }, {}) }, {}), create_thumbnail = Optional(Function({ String, Function({ results.ResultCallback(String) }, {}), Number, Function({ Optional(Thumbnail) }, {}), ThumbnailRequest }, {})) }

-- How many bytes are read to detect the type of a file.
M.BEGINS = 4096

function M.do_nothing() end

-- For `close` in views that never write anything.
function M.call_immediately(told)
	--: is(told, Function({}, {}))
	--: returns()
	told()
end

function M.no_actions()
	--: returns(List(invoking.Action))
	return {}
end

-- Where a window reacts to the pointer if clicks go through what is empty in it, for every kind of thing; as View's takes.
function M.get_input_region(view, seen, w, h)
	--: is(view, View); is(seen, seens.Theme); is(w, Number); is(h, Number)
	--: returns(Optional(Takes))
	local takes = view.takes
	if takes then return takes(w, h) end
	if view.is_paper and seen.window > 0 then return nil end
	return {}
end

return M
