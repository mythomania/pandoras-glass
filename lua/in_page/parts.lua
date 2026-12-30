-- The types of what the program of a page (in_page.program) gets from page/, where it's written in JavaScript. No code.
local color_dialog = require("in_page.color_dialog")
local asking = require("in_page.asking")
local bindings = require("ui.bindings")
local browsers = require("web.browser")
local colorers = require("writing.colorer")
local controls = require("ui.control")
local documents = require("ui.shown")
local document_way = require("pdog.ways.document")
local pdf = require("in_page.pdf")
local elements = require("ui.elements")
local fields = require("ui.field")
local files = require("files.file")
local markings = require("ui.marking")
local paints = require("draw.paint")
local opening_fonts = require("in_page.opening_fonts")
local pictures = require("in_page.pictures")
local picture = require("pdog.ways.picture")
local presentations = require("pdog.presentation")
local rendered_texts = require("pdog.rendered_texts")
local results = require("results")
local filling_css = require("ui.filling_css")
local seens = require("pdog.seen")
local showing = require("in_page.showing")
local surfaces = require("in_page.drawn")
local text_colors = require("pdog.text_colors")
local text_helping = require("pdog.text_helping")
local thing = require("pdog.thing")
local thing_windows = require("pdog.thing_window")
local things = require("ui.things")
local ways = require("pdog.way")

--: local Own = thing_windows.ResourceWindow
--: local Thing = thing.Resource
--: Above = { name = String, to = String }
-- For what is shown in a part of the window `owner`: `inside` has its place there. close(): closes that window.
--: Docked = { owner = String, inside = browsers.Element, close = Function({}, {}) }
-- Shown: name(named): what the next window that is opened is called, also one that takes another's place in its window (its id stays the window's then). owner_of(node): the id of the window that this element is in, or nil
--: Named = { docked = Optional(Docked), id = String, above = Function({}, { List(Above) }), takes_files = Boolean }
-- tabs_above(): whether the tab strip is above the rest of the bar, and not between it and what the window shows.
--: Shared = { tabs_above = Function({}, { Boolean }), activated = Function({ Optional(String) }, {}), log = Function({ String }, {}), bindings = bindings.Bound }
--: Shown = { colors = color_dialog.Dialogs, own = presentations.Presentation, activate = Function({ String }, {}), active = Function({}, { Optional(String) }), is_single = Function({}, { Boolean }), name = Function({ Named }, {}), owner_of = Function({ browsers.Element }, { Optional(String) }) }
-- One of the two ranges can be empty. Lines are counted from 0, and `to` isn't included.
--: Region = { from_before = Number, to_before = Number, from_after = Number, to_after = Number }
--: Difference = { before = List(String), after = List(String), regions = List(Region) }
-- What in_page.presentation needs. native: for in_page.showing. document_in: what a view has under that name, as in_page.showing takes it. addressed: the same pictures; those of a page have an address. difference: what was changed in a text, if that is to be shown. read_only: the text of a field that can't be changed. is_text: whether that is a field for text.
-- show_line: selects that line of a textarea, counted from 1.
--: Bridge = { picture_of = Function({ String, Number, Number }, { paints.Image }), native = showing.Native, addressed = Function({ Function({ String }, { Optional(paints.Image) }) }, { filling_css.Pictures }), document_in = Function({ ways.View, String }, { Optional(surfaces.Surface) }),
--:   difference = Function({ fields.Field }, { Optional(Difference) }), read_only = Function({ things.Field }, { things.Text }), is_read_only = Function({ Optional(browsers.EventTarget) }, { Boolean }), is_text = Function({ Optional(browsers.EventTarget) }, { Boolean }), show_line = Function({ browsers.Element, Number }, {}) }
-- language_of(name): what `color` calls the language that the text of a document calls so. picture_at(from, address, told): the file that a picture in the thing at `from` has as its address, or nil. file_at(at, told): the file of the thing there, or nil. file_of(part): of a thing that is one
--: FileAt = Function({ String, Function({ Optional(files.File) }, {}) }, {})
--: DocumentOptions = { documents = Function({ Function({ rendered_texts.RenderedTexts }, {}) }, {}), color = Color, language_of = Function({ String }, { Optional(String) }), pictures = pictures.Pictures, picture_at = Function({ String, String, Function({ Optional(files.File) }, {}) }, {}), file_at = FileAt, file_of = Function({ Thing }, { files.File }) }
--: Helping = { name = String, wants = Function({}, { seens.TextAssistanceSettings }), colors = Function({}, { markings.Colors }), ask = Function({ Function({ text_helping.TextHelping }, { results.Operation }) }, { results.Operation }) }
-- canvas_shown(is, wants, put): a document that is a canvas, which in_page.drawn puts there: put(canvas) then, and wants(w, h) when it has this size in device pixels. put_there(put): a document that is a <div>, for elements: put(node) then. picture_at(address, w, h): a picture as the page has them. image_of(address, told): told(that of a data: URL, later), or told(nil) if the browser can't show it. let_go(picture): nobody shows it any more.
-- bytes, is_old_wanted: for in_page.asking.
--: Color = Function({ text_colors.TextAnalysisRequest, results.ResultCallback(text_colors.Colors) }, { results.Operation })
--: local PictureAt = Function({ String, Number, Number }, { paints.Image })
--: Parts = { person_of = Function({ Function({}, { seens.Theme }) }, { elements.Person }), colorer = Function({ Color }, { colorers.Colorer }), picture_of = Function({ String, Number, Number }, { paints.Image }), bytes = asking.Bytes, is_old_wanted = Function({}, { Boolean }), bridge = Bridge,
--:   put_there = Function({ Function({ browsers.Element }, {}) }, { documents.DocumentView }), canvas_shown = Function({ Function({}, { controls.ControlProperties }), Function({ Number, Number }, {}), Function({ browsers.HTMLCanvasElement }, {}) }, { documents.DocumentView }), picture_at = PictureAt, image_of = Function({ String, Function({ Optional(paints.Image) }, {}) }, {}), let_go = Function({ paints.Image }, {}), drawing_documents = Function({ DocumentOptions }, { document_way.Drawing }), framed_pdf = Optional(pdf.NewFramed), font_specimen = opening_fonts.NewSpecimen, help_with = Function({ fields.Field, Helping }, {}) }

return {}
