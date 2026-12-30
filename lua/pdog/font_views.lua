-- Font files for somebody who is far away, such as a web page, whose browser draws the text itself. All are asked by the file, so nothing stays open for anybody.
--
--   FontViews:
--     describe(wanted, told): what one face of the file says of itself. index: from 1. faces: how many there are. names: theirs, as many as were read in a short time. face: a text for font.font_face. sections: its characters by blocks (font.characters)
--     names(codes, told): the name of each of these characters, at most MOST of them; "": it has none
--     letters(file, told): a few letters for a preview. path: their outlines as an SVG path, in the box from left, top; "": they have colors of their own, or, if text is "" too, there are none
local files = require("files.file")
local results = require("results")

--: local Running = results.Operation
--: Section = { name = String, first = Number, count = Number }
--: ToDescribe = { file = files.File, index = Number }
--: FontDescription = { faces = Number, names = List(String), face = results.Content(String), sections = List(Section) }
--: Codes = { codes = List(Number) }
--: Named = { names = List(String) }
--: Letters = { text = String, path = String, left = Number, top = Number, width = Number, height = Number }
-- A device that may only read can do all of this.
--: FontViews = { describe = results.ImmutableResult(Function({ ToDescribe, results.ResultCallback(FontDescription) }, { Running })), names = results.ReadOnly(Function({ Codes, results.ResultCallback(Named) }, { Running })),
--:     letters = results.ImmutableResult(Function({ files.File, results.ResultCallback(Letters) }, { Running })) }

return { MOST = 512 }
