-- The types of what the program of a page (in_page.program) gets from page/, where it's written in JavaScript. No code.
local bindings = require("ui.bindings")
local browsers = require("web.browser")
local carried = require("web.carried")
local colorers = require("writing.colorer")
local controls = require("ui.control")
local described = require("web.described")
local doing = require("everything.doing")
local documents = require("ui.shown")
local drawn = require("drawings.drawn")
local elements = require("ui.elements")
local fields = require("ui.field")
local files = require("files.file")
local folders = require("folders.folder")
local markings = require("ui.marking")
local paints = require("draw.paint")
local picture = require("everything.ways.picture")
local picture_edits = require("everything.picture_edits")
local presentations = require("everything.presentation")
local reaching = require("everything.reach")
local results = require("results")
local seens = require("everything.seen")
local selections = require("window.selections")
local text_colors = require("everything.text_colors")
local text_helping = require("everything.text_helping")
local thing = require("everything.thing")
local thing_windows = require("everything.thing_window")
local tiles = require("picture.tiles")

--: local Own = thing_windows.Own
--: local Thing = thing.Thing
--: Above = { name = String, to = String }
--: Named = { id = String, above = Function({}, { List(Above) }), takes_files = Boolean }
--: Shared = { activated = Function({ Optional(String) }, {}), log = Function({ String }, {}), bindings = bindings.Bound }
--: Shown = { own = presentations.Presentation, activate = Function({ String }, {}), active = Function({}, { Optional(String) }), is_single = Function({}, { Boolean }), name = Function({ Named }, {}) }
--: Downloads = { add = Function({ List(Thing), Own }, {}), stop = Function({ Own }, { Boolean }) }
--: DownloadOptions = { types = described.Types, file_of = Function({ Thing }, { files.File }), now_ms = Function({}, { Number }) }
--: Uploads = { add_from = Function({ selections.Given, String, Own }, { Boolean }), stop = Function({ Own }, { Boolean }) }
--: UploadOptions = { reach = reaching.Reach, doing = doing.Doing, now_ms = Function({}, { Number }) }
--: PictureOptions = { tiles = tiles.Tiles, file_of = Function({ Thing }, { files.File }), edits = Optional(Function({ Function({ picture_edits.PictureEdits }, {}) }, {})), folder_at = Function({ String, Function({ Optional(folders.Folder), String }, {}) }, {}) }
--: Helping = { name = String, wants = Function({}, { seens.Help }), colors = Function({}, { markings.Colors }), ask = Function({ Function({ text_helping.TextHelping }, { results.Running }) }, { results.Running }) }
-- A Side whose contents stay the bytes that came: where a function gives a results.Content, a name comes instead, and take(name) gives the bytes, only while it's being told. For what is large and no text.
--: Buffers = { side = carried.Side, take = Function({ String }, { Optional(browsers.ArrayBuffer) }) }
-- canvas_shown(is, wants, put): a document that is a canvas, which page/drawn.js puts there: put(canvas) then, and wants(w, h) when it has this size in device pixels. picture_at(address, w, h): a picture as the page has them.
-- side: of page/web/asking.js. FILES: the type of files that come from outside.
--: Color = Function({ text_colors.What, results.Told(text_colors.Colors) }, { results.Running })
--: Parts = { person_of = Function({ Function({}, { seens.Seen }) }, { elements.Person }), letters = drawn.Style, colorer = Function({ Color }, { colorers.Colorer }), FILES = String, picture_of = Function({ String, Number, Number }, { paints.Image }), side = Function({}, { carried.Side }), buffers = Function({}, { Buffers }), presentation = Function({ Shared }, { Shown }),
--:   downloading = Function({ DownloadOptions }, { Downloads }), uploading = Function({ UploadOptions }, { Uploads }), dragged = Function({ described.Types, List(Thing) }, { Optional(String) }), opening_pictures = Function({ PictureOptions }, { picture.Opener }), canvas_shown = Function({ Function({}, { controls.Is }), Function({ Number, Number }, {}), Function({ browsers.HTMLCanvasElement }, {}) }, { documents.Shown }), picture_at = Function({ String, Number, Number }, { paints.Image }), help_with = Function({ fields.Field, Helping }, {}) }

return {}
