-- Made by lua/commands/from_manuals/write_lua.lua from tesseract.help. Change that or its sources, not this.
local words = require("commands.argument_list")
local places = require("commands.path_capabilities")

--: local Place = places.PathCapability
--: local Call = words.Call
local M = {}

--: OfTesseract = { is = "tesseract", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfTesseract, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfTesseract)
		return { is = "tesseract", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfTesseract))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("tesseract", {  }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfTesseract)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfTesseract)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfTesseract)
		return made({ words.checked_text(value) }, {})
	end
	function command.help()
		--: returns(OfTesseract)
		return made({ "--help" }, {})
	end
	function command.version()
		--: returns(OfTesseract)
		return made({ "--version" }, {})
	end
	function command.tessdata_dir(value)
		--: is(value, Place)
		--: returns(OfTesseract)
		return made({ "--tessdata-dir", value.path }, { value })
	end
	function command.user_words(value)
		--: is(value, Place)
		--: returns(OfTesseract)
		return made({ "--user-words", value.path }, { value })
	end
	function command.user_patterns(value)
		--: is(value, Place)
		--: returns(OfTesseract)
		return made({ "--user-patterns", value.path }, { value })
	end
	function command.dpi(value)
		--: is(value, String)
		--: returns(OfTesseract)
		return made({ "--dpi", words.checked_text(value) }, {  })
	end
	function command.loglevel(value)
		--: is(value, String)
		--: returns(OfTesseract)
		return made({ "--loglevel", words.checked_text(value) }, {  })
	end
	function command.l(value)
		--: is(value, String)
		--: returns(OfTesseract)
		return made({ "-l", words.checked_text(value) }, {  })
	end
	function command.c(value)
		--: is(value, String)
		--: returns(OfTesseract)
		return made({ "-c", words.checked_text(value) }, {  })
	end
	function command.psm(value)
		--: is(value, String)
		--: returns(OfTesseract)
		return made({ "--psm", words.checked_text(value) }, {  })
	end
	function command.oem(value)
		--: is(value, String)
		--: returns(OfTesseract)
		return made({ "--oem", words.checked_text(value) }, {  })
	end
	function command.help_()
		--: returns(OfTesseract)
		return made({ "--help" }, {})
	end
	function command.help_extra()
		--: returns(OfTesseract)
		return made({ "--help-extra" }, {})
	end
	function command.help_psm()
		--: returns(OfTesseract)
		return made({ "--help-psm" }, {})
	end
	function command.help_oem()
		--: returns(OfTesseract)
		return made({ "--help-oem" }, {})
	end
	function command.version_()
		--: returns(OfTesseract)
		return made({ "--version" }, {})
	end
	function command.list_langs()
		--: returns(OfTesseract)
		return made({ "--list-langs" }, {})
	end
	function command.print_fonts_table()
		--: returns(OfTesseract)
		return made({ "--print-fonts-table" }, {})
	end
	function command.print_parameters()
		--: returns(OfTesseract)
		return made({ "--print-parameters" }, {})
	end
	M.itself = command
end

return M
