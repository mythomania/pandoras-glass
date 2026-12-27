-- Which fonts a PDF file's text gets whose own font isn't in the file: for each script of pdf.pdf's Reader.open, what the program itself takes for text of it.
--
--   fonts() -> of(list): List(pdf.pdf's Font). list: a text.fonts list. Looked for once per list, as going through the system's fonts takes a while
local layouts = require("text.layout")
local pdfs = require("pdf.pdf")

-- A letter that fonts for the script have. written: its own script (ISO 15924).
--: Sample = { script = String, language = String, letter = Number, written = String }
local SAMPLES = {
	{ script = "Jpan", language = "ja", letter = 0x6F22, written = "Hani" },
	{ script = "Kore", language = "ko", letter = 0xD55C, written = "Hang" },
	{ script = "Hans", language = "zh-Hans", letter = 0x6C49, written = "Hani" },
	{ script = "Hant", language = "zh-Hant", letter = 0x6F22, written = "Hani" },
} --: is(SAMPLES, List(Sample))

return function()
	local known, found = nil, {} --: is(known, Optional(layouts.Fonts)); is(found, List(pdfs.Font))
	local function of(list)
		--: is(list, layouts.Fonts)
		if known == list then return found end
		local out = {} --: is(out, List(pdfs.Font))
		for _, one in ipairs(SAMPLES) do
			local stretch = list:itemize({ one.letter }, { one.written }, { true }, one.language)[1]
			local face = stretch and stretch.face
			if face and face.font:glyph(one.letter) then out[#out + 1] = { script = one.script, file = face.file, face = face.index } end
		end
		known, found = list, out
		return out
	end
	--: is_function(of, { layouts.Fonts }, { List(pdfs.Font) })
	return of
end
