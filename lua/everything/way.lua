-- A Way of showing a thing: a text as its text, a picture as the picture. It knows one kind of thing, and neither what is around it, nor how anything that can be done is called by hand.
--
--   Way: id. shows: the type of what it's for (web.described); of a file at a place, that is the file
--     open(around, told): told(view), or told(nil) if it isn't one that it can show, such as a file that isn't a picture; then the next Way is asked
--     small(begins, read, side, told, of): how it looks in a list, no larger than side (device pixels): told(small), or told(nil). begins: the first BEGINS bytes. of: which file it is, for a Way that only reads parts of it, or gets it in another way. nil: it has no such look
--   View: page(): what there is to see. size(w, h): how large that would like to be, in logical pixels. out(): what it wants to have again, as around.saved, after a new start
--     closing(): the window is about to go: what is written then without being asked is taken care of. unsaved(): whether what is seen has something that isn't in the thing yet. Nothing puts it there but an action, usually `save`; until then it's kept, also when the window is closed
--     close(told): it isn't seen any more. told() once it writes nothing more
--     actions(): what only this kind of thing can do, as it is now. ask: gets what an action needs where the thing itself is the place to say it, such as an area of a picture
--     again(data): the change that said this about itself in an earlier run of the program (Change.kept)
--     tools: what of it can be changed by hand while it's edited, the first one to begin with; nil: it's only looked at, or it's always edited, as a text is
--     things: for one that has others in it: at(paths): which of them is there, and chosen(), choose(thing); came(names): these have just been brought here by the person: they are chosen as soon as they are there; over(paths or nil): something is held over it; renamed(from, to): one is called otherwise now
--     history: for one that remembers what was done in it by itself, as a text does
--     behind(): what is seen where the thing lets something through, as of everything.look; nil: it doesn't. is_shaped(): it has a shape of its own now, so that its window has no corners
--     takes(w, h): where in its room, w by h logical pixels, the pointer finds something; what lies behind the window has it elsewhere. nil: everywhere
--     documents(name): what a document of the page is (ui.shown). point(box_of, x, y): a menu is wanted at that place of the window, so what is there is what its actions are about. box_of(is_it): the box of the element with such a path
--     label(id): what an action of its own is called now, where that says more than its usual label; nil: it doesn't
--     zoom(by): how large it's shown: more than 1 is larger; nil: as large as it is without. No zoom: it always has one size
--     is_paper: it's something on a plain ground, which needs a line to be told from another behind it; a picture ends where it ends
--     choosers(): settings that have a control of their own beside it, such as how it's sorted (ui.chooser). Each is an action, too, with its id
--     places(): where one can go within it; the palette finds them.
--     looked(): somebody else has perhaps changed it: it looks again. says(): how what is seen differs from the thing itself, such as that the file isn't there any more; nil: it doesn't. reload(told): it reads all of it again, whatever it knows, and what isn't in the thing yet stays; told(nil) once that is seen, or told(why); nil: there is nothing to read
--     shape(): how many times as wide as high it is, whatever size it's shown at; nil: any. size: w, h: how much room there is, nil: nobody knows
--     given(): what others get instead of the thing when it's copied or carried from here, as that is what is seen; nil: the thing
--   Tool: stays: taking back a step doesn't put it away, as each thing done with it is one. id: as an action's. says: what the hand does with it. begin(): it's in the hand now, and shows on the thing what can be had. finish(): it's put away, and what was done with it stays.
--     give_up() -> whether something was just being done that is as before now; what was done before that stays
local arranging = require("everything.arranging")
local choosers = require("ui.chooser")
local controls = require("ui.control")
local described = require("web.described")
local descriptions = require("data.description")
local elements = require("ui.elements")
local invoking = require("actions.invoking")
local json = require("web.json")
local keeping = require("ui.kept")
local layers = require("everything.look_layers")
local paints = require("draw.paint")
local planes = require("ui.plane")
local reaching = require("everything.reach")
local results = require("results")
local seens = require("everything.seen")
local selections = require("window.selections")
local shown = require("ui.shown")
local popups = require("window.popup")
local thing = require("everything.thing")
local things = require("ui.things")

local tables = require("tables.table")
local controls = require("ui.control")

local M = {}

--: local Json = json.Json
-- Something that was done. text: such as "rename “sea”". back, forth: take it back and do it again; told(nil), or told(why) if it couldn't be done.
-- brought(is_forth): what is in folders because it was done, or because it was taken back.
--: Brought = { folder_at = String, name = String }
--: Change = { text = String, brought = Optional(Function({ Boolean }, { List(Brought) })), kept = Optional(Function({}, { Json })), back = Function({ Function({ Optional(String) }, {}) }, {}), forth = Function({ Function({ Optional(String) }, {}) }, {}) }
-- is_shaped: one sees through parts of the picture, so that it has a shape of its own. way: whose it is, once it's known.
-- table: the first rows of one, to be drawn as ui.grid_shown does.
--: Small = { table = Optional(tables.Table), picture = Optional(paints.Image), text = Optional(String), is_shaped = Optional(Boolean), way = Optional(String) }
--: SmallOf = { at = String, name = String, reach = reaching.Reach, types = described.Types, part = thing.Thing }
-- For other programs: one file, with what write tells as its content.
--: Given = { name = String, type = String, write = Function({ Function({ Optional(String) }, {}) }, {}) }
-- frame: the window, for a plane that changes its size when it's zoomed. nil: its size isn't up to the view.
-- begins: the first BEGINS bytes of the file, to see whether it's one to be shown so, before all of it is read. read: the content of the file, which is read once for all that want it. read_again: as it is by now. replace: puts another content there, but only if it still is what was read or put there
-- last. note(): what out() says now counts from here on, even if the program ends the next moment. label(id): what an action is called. key(id): the key that runs it, as people write it, or nil. at(): the address of the thing as it is now. follow(folder_at, hear): as everything.following has it, of
-- all that is in that folder, for as long as the window is there. add(name, content): a new file beside this one. put_in_trash(content, told): this content, as if the file had been put there with it; told(nil), or told(why). small: nil until it's there; who asked while being drawn is told. small_again: these are looked at again. seen(id, thing): how the person wants that to look that the Way of that name shows. did(change): something was done, and can be taken
-- back. edited(so): it's edited from now on, or not any more, as if the person had said so. copy(offered): to the clipboard. copied(hear): what is there, or nil, once the window has the keyboard. keep(): out() is something else now. opens(press): whether that press on something in it opens that. link_to(thing): the address of a page with it; nil: this is no page. sized(): size() is
-- change_look(f): f changes what look.json says of this thing. look_for_folders(what): what it says of that ("sort" or "filter") holds for all folders from now on. nil: nothing can be written here. clock(): nil: nobody knows it
-- A file that the program itself goes by, such as its settings. While a window shows it, what is there holds, whether it's in the file or not.
--   description: what can be in it. problem(): why it can't be written, or nil. copied(from, to): the lines that say what was changed, for the clipboard, or nil if one can't be read, and the names of what isn't there any more
--   open(shown) -> held: what was to be written into the file already, and goes on there; nil: nothing. changed(): the text is another. save(text) -> whether it's in the file, and why not
--     close(is_handed): the window is closed; is_handed: what isn't in the file yet is written now, or later. -> whether that is taken care of
--: Shown = { text = Function({}, { String }), set = Function({ String }, {}) }
--: Applying = { held = Optional(String), changed = Function({}, {}), save = Function({ String }, { Boolean, String }), close = Function({ Boolean }, { Boolean }) }
--: Applied = { description = descriptions.Description, problem = Function({}, { Optional(String) }), copied = Function({ String, String }, { Optional(selections.Offered), List(String) }), open = Function({ Shown }, { Applying }) }
-- is_cut(thing): it was cut and hasn't been pasted yet
--: Around = { is_cut = Optional(Function({ Thing }, { Boolean })), change_look = Optional(Function({ Function({ layers.Partial }, {}) }, {})), look_for_folders = Optional(Function({ OneOf("sort", "filter") }, {})), clock = Optional(Function({}, { arranging.Clock })), opens = Function({ controls.Press }, { Boolean }), link_to = Optional(Function({ thing.Thing }, { String })), frame = Optional(planes.Frame), applied = Optional(Applied), thing = thing.Thing, part = thing.Thing, saved = Optional(Json), reach = reaching.Reach, types = described.Types, person = elements.Person, kept = keeping.Kept, now_ms = Function({}, { Number }), log = Function({ String }, {}), say = Function({ String }, {}), begins = Function({ results.Told(String) }, {}), read = Function({ results.Told(String) }, {}), read_again = Function({ results.Told(String) }, {}), replace = Function({ String, results.Told(Boolean) }, {}), note = Function({}, {}), label = Function({ String }, { String }), key = Function({ String }, { Optional(String) }), at = Function({}, { String }), follow = Function({ String, Optional(String), Function({}, {}) }, {}), add = Function({ String, String }, {}), put_in_trash = Function({ String, Function({ Optional(String) }, {}) }, {}), seen = Function({ String, thing.Thing }, { seens.Seen }), small = Function({ thing.Thing }, { Optional(Small) }), small_again = Function({ List(thing.Thing) }, {}), did = Function({ Change }, {}), keep = Function({}, {}), copy = Function({ selections.Offered }, {}), copied = Function({ selections.Hear }, {}), edited = Function({ Boolean }, {}), run = Function({ String, List(thing.Thing) }, {}) }
--: Tool = { stays = Optional(Boolean), id = String, says = String, begin = Function({}, {}), finish = Function({}, {}), give_up = Function({}, { Boolean }) }
--: Things = { at = Function({ List(String) }, { Optional(thing.Thing) }), chosen = Function({}, { List(thing.Thing) }), choose = Function({ thing.Thing }, {}), came = Function({ List(String) }, {}), renamed = Function({ String, String }, {}), over = Function({ Optional(List(String)) }, {}) }
--: History = { can = Function({ Boolean }, { Boolean }), step = Function({ Boolean }, {}), text = String }
-- rects(): the area that takes the pointer, in whole logical pixels.
-- says: a key that changes whenever rects would. is_part: instead, the boxes of the elements at these paths. If all are nil, the region is computed from what the window shows.
--: Takes = { is_part = Optional(Function({ String }, { Boolean })), says = Optional(String), rects = Optional(Function({}, { Optional(List(popups.Rect)) })) }
-- Where one can go within the thing. key: it stays the same; label: just its name; words: others that it's found by; note: what it is, such as "Sheet"
--: Place = { key = String, label = String, words = Optional(String), note = String, go = Function({}, {}) }
--: View = { choosers = Optional(Function({}, { List(choosers.Chooser) })), page = Function({}, { things.Page }), size = Function({ Optional(Number), Optional(Number) }, { Number, Number }), shape = Optional(Function({}, { Optional(Number) })), close = Function({ Function({}, {}) }, {}), closing = Optional(Function({}, {})), unsaved = Optional(Function({}, { Boolean })), out = Function({}, { Optional(Json) }), says = Optional(Function({}, { Optional(String) })), given = Optional(Function({}, { Optional(Given) })), large = Optional(Function({ String }, { Optional(shown.Large) })), pictures = Optional(Function({ String }, { Optional(paints.Image) })), documents = Optional(Function({ String }, { shown.Shown })), point = Optional(Function({ Function({ Function({ String }, { Boolean }) }, { Optional(controls.Box) }), Number, Number }, {})), actions = Function({}, { List(invoking.Action) }), places = Optional(Function({}, { List(Place) })), ask = Optional(invoking.Ask), tools = Optional(List(Tool)), again = Optional(Function({ Json }, { Optional(Change) })), label = Optional(Function({ String }, { Optional(String) })), things = Optional(Things), history = Optional(History), zoom = Optional(Function({ Optional(Number) }, {})), behind = Optional(Function({}, { String })), is_shaped = Optional(Function({}, { Boolean })), takes = Optional(Function({ Number, Number }, { Optional(Takes) })), looked = Function({}, {}), reload = Optional(Function({ Function({ Optional(String) }, {}) }, {})), is_paper = Optional(Boolean) }
--: Way = { id = String, shows = String, open = Function({ Around, Function({ Optional(View) }, {}) }, {}), small = Optional(Function({ String, Function({ results.Told(String) }, {}), Number, Function({ Optional(Small) }, {}), SmallOf }, {})) }

-- So much is read of a file to find out what it is.
M.BEGINS = 4096

function M.nothing() end

-- For close, where nothing is ever written.
function M.at_once(told)
	--: is(told, Function({}, {}))
	told()
end
--: is_function(M.at_once, { Function({}, {}) }, {})

function M.no_actions() return {} end
--: is_function(M.no_actions, {}, { List(invoking.Action) })

return M
