-- Made by lua/commands/from_manuals/typed.lua from tesseract.help. Change that or its sources, not this.
local words = require("commands.words")
local places = require("commands.places")

--: local Place = places.Place
--: local Call = words.Call
local M = {}

--: OfTesseract = { is = "tesseract", words = List(String), places = List(Place) }
--: extends(OfTesseract, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "tesseract", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfTesseract })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("tesseract", {  }, list)
	 end
	--: is_function(command.call, { List(OfTesseract) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfTesseract })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfTesseract })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfTesseract })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfTesseract })
	function command.version() return made({ "--version" }, {}) end
	--: is_function(command.version, {  }, { OfTesseract })
	function command.tessdata_dir(value) return made({ "--tessdata-dir", value.path }, { value }) end
	--: is_function(command.tessdata_dir, { Place }, { OfTesseract })
	function command.user_words(value) return made({ "--user-words", value.path }, { value }) end
	--: is_function(command.user_words, { Place }, { OfTesseract })
	function command.user_patterns(value) return made({ "--user-patterns", value.path }, { value }) end
	--: is_function(command.user_patterns, { Place }, { OfTesseract })
	function command.dpi(value) return made({ "--dpi", words.text(value) }, {  }) end
	--: is_function(command.dpi, { String }, { OfTesseract })
	function command.loglevel(value) return made({ "--loglevel", words.text(value) }, {  }) end
	--: is_function(command.loglevel, { String }, { OfTesseract })
	function command.l(value) return made({ "-l", words.text(value) }, {  }) end
	--: is_function(command.l, { String }, { OfTesseract })
	function command.c(value) return made({ "-c", words.text(value) }, {  }) end
	--: is_function(command.c, { String }, { OfTesseract })
	function command.psm(value) return made({ "--psm", words.text(value) }, {  }) end
	--: is_function(command.psm, { String }, { OfTesseract })
	function command.oem(value) return made({ "--oem", words.text(value) }, {  }) end
	--: is_function(command.oem, { String }, { OfTesseract })
	function command.help_() return made({ "--help" }, {}) end
	--: is_function(command.help_, {  }, { OfTesseract })
	function command.help_extra() return made({ "--help-extra" }, {}) end
	--: is_function(command.help_extra, {  }, { OfTesseract })
	function command.help_psm() return made({ "--help-psm" }, {}) end
	--: is_function(command.help_psm, {  }, { OfTesseract })
	function command.help_oem() return made({ "--help-oem" }, {}) end
	--: is_function(command.help_oem, {  }, { OfTesseract })
	function command.version_() return made({ "--version" }, {}) end
	--: is_function(command.version_, {  }, { OfTesseract })
	function command.list_langs() return made({ "--list-langs" }, {}) end
	--: is_function(command.list_langs, {  }, { OfTesseract })
	function command.print_fonts_table() return made({ "--print-fonts-table" }, {}) end
	--: is_function(command.print_fonts_table, {  }, { OfTesseract })
	function command.print_parameters() return made({ "--print-parameters" }, {}) end
	--: is_function(command.print_parameters, {  }, { OfTesseract })
	M.itself = command
end

return M
