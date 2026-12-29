-- Made by lua/commands/from_manuals/typed.lua from soffice.help. Change that or its sources, not this.
local words = require("commands.words")
local places = require("commands.places")

--: local Place = places.Place
--: local Call = words.Call
local M = {}

--: OfSoffice = { is = "soffice", words = List(String), places = List(Place) }
--: extends(OfSoffice, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "soffice", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfSoffice })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("soffice", {  }, list)
	 end
	--: is_function(command.call, { List(OfSoffice) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfSoffice })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfSoffice })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfSoffice })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfSoffice })
	function command.helpwriter() return made({ "--helpwriter" }, {}) end
	--: is_function(command.helpwriter, {  }, { OfSoffice })
	function command.helpcalc() return made({ "--helpcalc" }, {}) end
	--: is_function(command.helpcalc, {  }, { OfSoffice })
	function command.helpdraw() return made({ "--helpdraw" }, {}) end
	--: is_function(command.helpdraw, {  }, { OfSoffice })
	function command.helpimpress() return made({ "--helpimpress" }, {}) end
	--: is_function(command.helpimpress, {  }, { OfSoffice })
	function command.helpbase() return made({ "--helpbase" }, {}) end
	--: is_function(command.helpbase, {  }, { OfSoffice })
	function command.helpbasic() return made({ "--helpbasic" }, {}) end
	--: is_function(command.helpbasic, {  }, { OfSoffice })
	function command.helpmath() return made({ "--helpmath" }, {}) end
	--: is_function(command.helpmath, {  }, { OfSoffice })
	function command.version() return made({ "--version" }, {}) end
	--: is_function(command.version, {  }, { OfSoffice })
	function command.nstemporarydirectory() return made({ "--nstemporarydirectory" }, {}) end
	--: is_function(command.nstemporarydirectory, {  }, { OfSoffice })
	function command.quickstart(value) if value then return made({ "--quickstart=" .. words.text(value) }, {  }) end return made({ "--quickstart" }, {}) end
	--: is_function(command.quickstart, { Optional(String) }, { OfSoffice })
	function command.nolockcheck() return made({ "--nolockcheck" }, {}) end
	--: is_function(command.nolockcheck, {  }, { OfSoffice })
	function command.infilter(value) return made({ "--infilter=" .. words.text(value) }, {  }) end
	--: is_function(command.infilter, { String }, { OfSoffice })
	function command.infilter_(value) return made({ "--infilter=" .. words.text(value) }, {  }) end
	--: is_function(command.infilter_, { String }, { OfSoffice })
	function command.infilter__(value) return made({ "--infilter=" .. words.text(value) }, {  }) end
	--: is_function(command.infilter__, { String }, { OfSoffice })
	function command.pidfile(value) return made({ "--pidfile=" .. value.path }, { value }) end
	--: is_function(command.pidfile, { Place }, { OfSoffice })
	function command.display() return made({ "--display" }, {}) end
	--: is_function(command.display, {  }, { OfSoffice })
	function command.nologo() return made({ "--nologo" }, {}) end
	--: is_function(command.nologo, {  }, { OfSoffice })
	function command.minimized() return made({ "--minimized" }, {}) end
	--: is_function(command.minimized, {  }, { OfSoffice })
	function command.nodefault() return made({ "--nodefault" }, {}) end
	--: is_function(command.nodefault, {  }, { OfSoffice })
	function command.invisible() return made({ "--invisible" }, {}) end
	--: is_function(command.invisible, {  }, { OfSoffice })
	function command.headless() return made({ "--headless" }, {}) end
	--: is_function(command.headless, {  }, { OfSoffice })
	function command.norestore() return made({ "--norestore" }, {}) end
	--: is_function(command.norestore, {  }, { OfSoffice })
	function command.safe_mode() return made({ "--safe-mode" }, {}) end
	--: is_function(command.safe_mode, {  }, { OfSoffice })
	function command.accept(value) return made({ "--accept=" .. words.text(value) }, {  }) end
	--: is_function(command.accept, { String }, { OfSoffice })
	function command.unaccept(value) return made({ "--unaccept=" .. words.text(value) }, {  }) end
	--: is_function(command.unaccept, { String }, { OfSoffice })
	function command.language(value) return made({ "--language=" .. words.text(value) }, {  }) end
	--: is_function(command.language, { String }, { OfSoffice })
	function command.terminate_after_init() return made({ "--terminate_after_init" }, {}) end
	--: is_function(command.terminate_after_init, {  }, { OfSoffice })
	function command.writer() return made({ "--writer" }, {}) end
	--: is_function(command.writer, {  }, { OfSoffice })
	function command.calc() return made({ "--calc" }, {}) end
	--: is_function(command.calc, {  }, { OfSoffice })
	function command.draw() return made({ "--draw" }, {}) end
	--: is_function(command.draw, {  }, { OfSoffice })
	function command.impress() return made({ "--impress" }, {}) end
	--: is_function(command.impress, {  }, { OfSoffice })
	function command.base() return made({ "--base" }, {}) end
	--: is_function(command.base, {  }, { OfSoffice })
	function command.global() return made({ "--global" }, {}) end
	--: is_function(command.global, {  }, { OfSoffice })
	function command.math() return made({ "--math" }, {}) end
	--: is_function(command.math, {  }, { OfSoffice })
	function command.web() return made({ "--web" }, {}) end
	--: is_function(command.web, {  }, { OfSoffice })
	function command.n() return made({ "-n" }, {}) end
	--: is_function(command.n, {  }, { OfSoffice })
	function command.o() return made({ "-o" }, {}) end
	--: is_function(command.o, {  }, { OfSoffice })
	function command.pt(value) return made({ "--pt", words.text(value) }, {  }) end
	--: is_function(command.pt, { String }, { OfSoffice })
	function command.pt_() return made({ "--pt" }, {}) end
	--: is_function(command.pt_, {  }, { OfSoffice })
	function command.printer_name() return made({ "--printer-name" }, {}) end
	--: is_function(command.printer_name, {  }, { OfSoffice })
	function command.print_to_file(value, value_2, value_3, value_4) return made({ "--print-to-file", words.text(value), words.text(value_2), words.text(value_3), words.text(value_4) }, {  }) end
	--: is_function(command.print_to_file, { String, String, String, String }, { OfSoffice })
	function command.p() return made({ "-p" }, {}) end
	--: is_function(command.p, {  }, { OfSoffice })
	function command.view() return made({ "--view" }, {}) end
	--: is_function(command.view, {  }, { OfSoffice })
	function command.show(value) if value then return made({ "--show=" .. words.number(value) }, {  }) end return made({ "--show" }, {}) end
	--: is_function(command.show, { Optional(Number) }, { OfSoffice })
	function command.convert_to() return made({ "--convert-to" }, {}) end
	--: is_function(command.convert_to, {  }, { OfSoffice })
	function command.convert_to_(value) return made({ "--convert-to", words.text(value) }, {  }) end
	--: is_function(command.convert_to_, { String }, { OfSoffice })
	function command.outdir() return made({ "--outdir" }, {}) end
	--: is_function(command.outdir, {  }, { OfSoffice })
	function command.convert_images_to() return made({ "--convert-images-to" }, {}) end
	--: is_function(command.convert_images_to, {  }, { OfSoffice })
	function command.print_to_file_(values) local list = { "--print-to-file" } for _, value in ipairs(values) do list[#list + 1] = words.text(value) end return made(list, {}) end
	--: is_function(command.print_to_file_, { List(String) }, { OfSoffice })
	function command.cat() return made({ "--cat" }, {}) end
	--: is_function(command.cat, {  }, { OfSoffice })
	function command.script_cat() return made({ "--script-cat" }, {}) end
	--: is_function(command.script_cat, {  }, { OfSoffice })
	function command.env(value) return made({ "-env" .. words.text(value) }, {  }) end
	--: is_function(command.env, { String }, { OfSoffice })
	function command.env_UserInstallation(value) return made({ "-env:UserInstallation=" .. words.text(value) }, {  }) end
	--: is_function(command.env_UserInstallation, { String }, { OfSoffice })
	function command.psn() return made({ "-psn" }, {}) end
	--: is_function(command.psn, {  }, { OfSoffice })
	function command.Embedding() return made({ "-Embedding" }, {}) end
	--: is_function(command.Embedding, {  }, { OfSoffice })
	function command.protector(value, value_2) return made({ "--protector", words.text(value), words.text(value_2) }, {  }) end
	--: is_function(command.protector, { String, String }, { OfSoffice })
	M.itself = command
end

return M
