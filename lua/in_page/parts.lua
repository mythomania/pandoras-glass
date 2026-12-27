-- The types of what the program of a page (in_page.program) gets from page/, where it's written in JavaScript. No code.
local bindings = require("ui.bindings")
local browsers = require("web.browser")
local carried = require("web.carried")
local colorers = require("writing.colorer")
local controls = require("ui.control")
local described = require("web.described")
local doing = require("everything.doing")
local documents = require("ui.shown")
local document_way = require("everything.ways.document")
local drawn = require("drawings.drawn")
local elements = require("ui.elements")
local fields = require("ui.field")
local files = require("files.file")
local folders = require("folders.folder")
local keeping = require("ui.kept")
local kinds = require("backdrop.kind")
local markings = require("ui.marking")
local paints = require("draw.paint")
local picture = require("everything.ways.picture")
local picture_edits = require("everything.picture_edits")
local presentations = require("everything.presentation")
local reaching = require("everything.reach")
local rendered_texts = require("everything.rendered_texts")
local results = require("results")
local seens = require("everything.seen")
local selections = require("window.selections")
local text_colors = require("everything.text_colors")
local text_helping = require("everything.text_helping")
local thing = require("everything.thing")
local thing_windows = require("everything.thing_window")
local things = require("ui.things")
local tiles = require("picture.tiles")
local ways = require("everything.way")

--: local Own = thing_windows.Own
--: local Thing = thing.Thing
--: Above = { name = String, to = String }
--: Named = { id = String, above = Function({}, { List(Above) }), takes_files = Boolean }
--: Shared = { activated = Function({ Optional(String) }, {}), log = Function({ String }, {}), bindings = bindings.Bound }
--: Shown = { own = presentations.Presentation, activate = Function({ String }, {}), active = Function({}, { Optional(String) }), is_single = Function({}, { Boolean }), name = Function({ Named }, {}) }
-- One of the two ranges can be empty. Lines are counted from 0, and `to` isn't included.
--: Region = { from_before = Number, to_before = Number, from_after = Number, to_after = Number }
--: Difference = { before = List(String), after = List(String), regions = List(Region) }
-- What in_page.presentation needs. show, sheets, key_of, put_backdrop, given_of: as in page/. view: for its pictures and drawings. difference: what was changed in a text, if that is to be shown. read_only: the text of a field that can't be changed. is_text: whether that is a field for text.
-- show_line: selects that line of a textarea, counted from 1. pick_files: asks for files of this device.
--: Showing = { keep = Function({}, {}), open_menu = Function({ String, Number, Number }, {}) }
--: ToShow = { root = browsers.Element, prefix = String, signal = browsers.AbortSignal, kept = keeping.Kept, page = Function({}, { things.Page }), wear = Function({ things.Page }, { Boolean }), pictures = Function({ String }, { Optional(paints.Image) }), view = Optional(ways.View), noted = Optional(Function({}, {})), menu = Optional(Function({ Number, Number }, {})) }
--: Bridge = { FILES = String, picture_of = Function({ String, Number, Number }, { paints.Image }), show = Function({ ToShow }, { Showing }), sheets = Function({ Function({ String }, { Optional(paints.Image) }), browsers.Element }, { Function({ things.Page }, { Boolean }) }), key_of = Function({ browsers.KeyboardEvent }, { controls.Key }), put_backdrop = Function({ browsers.Style, String, List(kinds.Effect), Number }, {}),
--:   given_of = Function({ browsers.DataTransfer, Optional(browsers.DragEvent) }, { selections.Given }), pick_files = Function({ Function({ selections.Given }, {}) }, {}), difference = Function({ fields.Field }, { Optional(Difference) }), read_only = Function({ things.Field }, { things.Text }), is_text = Function({ Optional(browsers.EventTarget) }, { Boolean }), show_line = Function({ browsers.Element, Number }, {}) }
--: Downloads = { add = Function({ List(Thing), Own }, {}), stop = Function({ Own }, { Boolean }) }
--: DownloadOptions = { types = described.Types, file_of = Function({ Thing }, { files.File }), now_ms = Function({}, { Number }) }
--: Uploads = { add_from = Function({ selections.Given, String, Own }, { Boolean }), stop = Function({ Own }, { Boolean }) }
--: UploadOptions = { reach = reaching.Reach, doing = doing.Doing, now_ms = Function({}, { Number }) }
--: PictureOptions = { tiles = tiles.Tiles, file_of = Function({ Thing }, { files.File }), edits = Optional(Function({ Function({ picture_edits.PictureEdits }, {}) }, {})), folder_at = Function({ String, Function({ Optional(folders.Folder), String }, {}) }, {}), side = carried.Side }
-- language_of(name): what `color` calls the language that the text of a document calls so. picture_at(from, address, told): the file that a picture in the thing at `from` has as its address, or nil. file_at(at, told): the file of the thing there, or nil
--: FileAt = Function({ String, Function({ Optional(files.File) }, {}) }, {})
--: DocumentOptions = { documents = Function({ Function({ rendered_texts.RenderedTexts }, {}) }, {}), color = Color, language_of = Function({ String }, { Optional(String) }), tiles = tiles.Tiles, picture_at = Function({ String, String, Function({ Optional(files.File) }, {}) }, {}), file_at = FileAt }
--: Helping = { name = String, wants = Function({}, { seens.Help }), colors = Function({}, { markings.Colors }), ask = Function({ Function({ text_helping.TextHelping }, { results.Running }) }, { results.Running }) }
-- A Side whose contents stay the bytes that came: where a function gives a results.Content, a name comes instead, and take(name) gives the bytes, only while it's being told. For what is large and no text.
--: Buffers = { side = carried.Side, take = Function({ String }, { Optional(browsers.ArrayBuffer) }) }
-- canvas_shown(is, wants, put): a document that is a canvas, which page/drawn.js puts there: put(canvas) then, and wants(w, h) when it has this size in device pixels. picture_at(address, w, h): a picture as the page has them. image_of(address, told): told(that of a data: URL, later), or told(nil) if the browser can't show it. let_go(picture): nobody shows it any more.
-- side: of page/web/asking.js. FILES: the type of files that come from outside.
--: Color = Function({ text_colors.What, results.Told(text_colors.Colors) }, { results.Running })
--: Parts = { person_of = Function({ Function({}, { seens.Seen }) }, { elements.Person }), letters = drawn.Style, colorer = Function({ Color }, { colorers.Colorer }), FILES = String, picture_of = Function({ String, Number, Number }, { paints.Image }), side = Function({}, { carried.Side }), buffers = Function({}, { Buffers }), bridge = Bridge,
--:   downloading = Function({ DownloadOptions }, { Downloads }), uploading = Function({ UploadOptions }, { Uploads }), dragged = Function({ described.Types, List(Thing) }, { Optional(String) }), opening_pictures = Function({ PictureOptions }, { picture.Opener }), canvas_shown = Function({ Function({}, { controls.Is }), Function({ Number, Number }, {}), Function({ browsers.HTMLCanvasElement }, {}) }, { documents.Shown }), picture_at = Function({ String, Number, Number }, { paints.Image }), image_of = Function({ String, Function({ Optional(paints.Image) }, {}) }, {}), let_go = Function({ paints.Image }, {}), drawing_documents = Function({ DocumentOptions }, { Function({ ways.Around }, { document_way.Drawn }) }), help_with = Function({ fields.Field, Helping }, {}) }

return {}
