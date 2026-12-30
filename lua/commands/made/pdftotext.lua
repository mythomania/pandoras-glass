-- Made by lua/commands/from_manuals/write_lua.lua from pdftotext.1. Change that or its sources, not this.
local words = require("commands.argument_list")
local places = require("commands.path_capabilities")

--: local Place = places.PathCapability
--: local Call = words.Call
local M = {}

--: OfPdftotext = { is = "pdftotext", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfPdftotext, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfPdftotext)
		return { is = "pdftotext", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfPdftotext))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("pdftotext", {  }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfPdftotext)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfPdftotext)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfPdftotext)
		return made({ words.checked_text(value) }, {})
	end
	function command.f(value)
		--: is(value, Number)
		--: returns(OfPdftotext)
		return made({ "-f", words.text_from_number(value) }, {  })
	end
	function command.l(value)
		--: is(value, Number)
		--: returns(OfPdftotext)
		return made({ "-l", words.text_from_number(value) }, {  })
	end
	function command.r(value)
		--: is(value, Number)
		--: returns(OfPdftotext)
		return made({ "-r", words.text_from_number(value) }, {  })
	end
	function command.x(value)
		--: is(value, Number)
		--: returns(OfPdftotext)
		return made({ "-x", words.text_from_number(value) }, {  })
	end
	function command.y(value)
		--: is(value, Number)
		--: returns(OfPdftotext)
		return made({ "-y", words.text_from_number(value) }, {  })
	end
	function command.W(value)
		--: is(value, Number)
		--: returns(OfPdftotext)
		return made({ "-W", words.text_from_number(value) }, {  })
	end
	function command.H(value)
		--: is(value, Number)
		--: returns(OfPdftotext)
		return made({ "-H", words.text_from_number(value) }, {  })
	end
	function command.layout()
		--: returns(OfPdftotext)
		return made({ "-layout" }, {})
	end
	function command.fixed(value)
		--: is(value, Number)
		--: returns(OfPdftotext)
		return made({ "-fixed", words.text_from_number(value) }, {  })
	end
	function command.raw_()
		--: returns(OfPdftotext)
		return made({ "-raw" }, {})
	end
	function command.remove_hyphens(value)
		--: is(value, String)
		--: returns(OfPdftotext)
		return made({ "-remove-hyphens", words.checked_text(value) }, {  })
	end
	function command.nodiag()
		--: returns(OfPdftotext)
		return made({ "-nodiag" }, {})
	end
	function command.htmlmeta()
		--: returns(OfPdftotext)
		return made({ "-htmlmeta" }, {})
	end
	function command.bbox()
		--: returns(OfPdftotext)
		return made({ "-bbox" }, {})
	end
	function command.bbox_layout()
		--: returns(OfPdftotext)
		return made({ "-bbox-layout" }, {})
	end
	function command.tsv()
		--: returns(OfPdftotext)
		return made({ "-tsv" }, {})
	end
	function command.cropbox()
		--: returns(OfPdftotext)
		return made({ "-cropbox" }, {})
	end
	function command.colspacing(value)
		--: is(value, Number)
		--: returns(OfPdftotext)
		return made({ "-colspacing", words.text_from_number(value) }, {  })
	end
	function command.enc(value)
		--: is(value, String)
		--: returns(OfPdftotext)
		return made({ "-enc", words.checked_text(value) }, {  })
	end
	function command.listenc()
		--: returns(OfPdftotext)
		return made({ "-listenc" }, {})
	end
	function command.eol(value)
		--: is(value, OneOf("unix", "dos", "mac"))
		--: returns(OfPdftotext)
		return made({ "-eol", value }, {  })
	end
	function command.nopgbrk()
		--: returns(OfPdftotext)
		return made({ "-nopgbrk" }, {})
	end
	function command.urls()
		--: returns(OfPdftotext)
		return made({ "-urls" }, {})
	end
	function command.opw(value)
		--: is(value, String)
		--: returns(OfPdftotext)
		return made({ "-opw", words.checked_text(value) }, {  })
	end
	function command.upw(value)
		--: is(value, String)
		--: returns(OfPdftotext)
		return made({ "-upw", words.checked_text(value) }, {  })
	end
	function command.q()
		--: returns(OfPdftotext)
		return made({ "-q" }, {})
	end
	function command.v()
		--: returns(OfPdftotext)
		return made({ "-v" }, {})
	end
	function command.h()
		--: returns(OfPdftotext)
		return made({ "-h" }, {})
	end
	M.itself = command
end

return M
