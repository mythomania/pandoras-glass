-- Made by lua/commands/from_manuals/typed.lua from pdftotext.1. Change that or its sources, not this.
local words = require("commands.words")
local places = require("commands.places")

--: local Place = places.Place
--: local Call = words.Call
local M = {}

--: OfPdftotext = { is = "pdftotext", words = List(String), places = List(Place) }
--: extends(OfPdftotext, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "pdftotext", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfPdftotext })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("pdftotext", {  }, list)
	 end
	--: is_function(command.call, { List(OfPdftotext) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfPdftotext })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfPdftotext })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfPdftotext })
	function command.f(value) return made({ "-f", words.number(value) }, {  }) end
	--: is_function(command.f, { Number }, { OfPdftotext })
	function command.l(value) return made({ "-l", words.number(value) }, {  }) end
	--: is_function(command.l, { Number }, { OfPdftotext })
	function command.r(value) return made({ "-r", words.number(value) }, {  }) end
	--: is_function(command.r, { Number }, { OfPdftotext })
	function command.x(value) return made({ "-x", words.number(value) }, {  }) end
	--: is_function(command.x, { Number }, { OfPdftotext })
	function command.y(value) return made({ "-y", words.number(value) }, {  }) end
	--: is_function(command.y, { Number }, { OfPdftotext })
	function command.W(value) return made({ "-W", words.number(value) }, {  }) end
	--: is_function(command.W, { Number }, { OfPdftotext })
	function command.H(value) return made({ "-H", words.number(value) }, {  }) end
	--: is_function(command.H, { Number }, { OfPdftotext })
	function command.layout() return made({ "-layout" }, {}) end
	--: is_function(command.layout, {  }, { OfPdftotext })
	function command.fixed(value) return made({ "-fixed", words.number(value) }, {  }) end
	--: is_function(command.fixed, { Number }, { OfPdftotext })
	function command.raw_() return made({ "-raw" }, {}) end
	--: is_function(command.raw_, {  }, { OfPdftotext })
	function command.remove_hyphens(value) return made({ "-remove-hyphens", words.text(value) }, {  }) end
	--: is_function(command.remove_hyphens, { String }, { OfPdftotext })
	function command.nodiag() return made({ "-nodiag" }, {}) end
	--: is_function(command.nodiag, {  }, { OfPdftotext })
	function command.htmlmeta() return made({ "-htmlmeta" }, {}) end
	--: is_function(command.htmlmeta, {  }, { OfPdftotext })
	function command.bbox() return made({ "-bbox" }, {}) end
	--: is_function(command.bbox, {  }, { OfPdftotext })
	function command.bbox_layout() return made({ "-bbox-layout" }, {}) end
	--: is_function(command.bbox_layout, {  }, { OfPdftotext })
	function command.tsv() return made({ "-tsv" }, {}) end
	--: is_function(command.tsv, {  }, { OfPdftotext })
	function command.cropbox() return made({ "-cropbox" }, {}) end
	--: is_function(command.cropbox, {  }, { OfPdftotext })
	function command.colspacing(value) return made({ "-colspacing", words.number(value) }, {  }) end
	--: is_function(command.colspacing, { Number }, { OfPdftotext })
	function command.enc(value) return made({ "-enc", words.text(value) }, {  }) end
	--: is_function(command.enc, { String }, { OfPdftotext })
	function command.listenc() return made({ "-listenc" }, {}) end
	--: is_function(command.listenc, {  }, { OfPdftotext })
	function command.eol(value) return made({ "-eol", value }, {  }) end
	--: is_function(command.eol, { OneOf("unix", "dos", "mac") }, { OfPdftotext })
	function command.nopgbrk() return made({ "-nopgbrk" }, {}) end
	--: is_function(command.nopgbrk, {  }, { OfPdftotext })
	function command.urls() return made({ "-urls" }, {}) end
	--: is_function(command.urls, {  }, { OfPdftotext })
	function command.opw(value) return made({ "-opw", words.text(value) }, {  }) end
	--: is_function(command.opw, { String }, { OfPdftotext })
	function command.upw(value) return made({ "-upw", words.text(value) }, {  }) end
	--: is_function(command.upw, { String }, { OfPdftotext })
	function command.q() return made({ "-q" }, {}) end
	--: is_function(command.q, {  }, { OfPdftotext })
	function command.v() return made({ "-v" }, {}) end
	--: is_function(command.v, {  }, { OfPdftotext })
	function command.h() return made({ "-h" }, {}) end
	--: is_function(command.h, {  }, { OfPdftotext })
	M.itself = command
end

return M
