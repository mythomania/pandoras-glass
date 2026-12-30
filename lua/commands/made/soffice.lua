-- Made by lua/commands/from_manuals/write_lua.lua from soffice.help. Change that or its sources, not this.
local words = require("commands.argument_list")
local places = require("commands.path_capabilities")

--: local Place = places.PathCapability
--: local Call = words.Call
local M = {}

--: OfSoffice = { is = "soffice", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfSoffice, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfSoffice)
		return { is = "soffice", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfSoffice))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("soffice", {  }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfSoffice)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfSoffice)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfSoffice)
		return made({ words.checked_text(value) }, {})
	end
	function command.help()
		--: returns(OfSoffice)
		return made({ "--help" }, {})
	end
	function command.helpwriter()
		--: returns(OfSoffice)
		return made({ "--helpwriter" }, {})
	end
	function command.helpcalc()
		--: returns(OfSoffice)
		return made({ "--helpcalc" }, {})
	end
	function command.helpdraw()
		--: returns(OfSoffice)
		return made({ "--helpdraw" }, {})
	end
	function command.helpimpress()
		--: returns(OfSoffice)
		return made({ "--helpimpress" }, {})
	end
	function command.helpbase()
		--: returns(OfSoffice)
		return made({ "--helpbase" }, {})
	end
	function command.helpbasic()
		--: returns(OfSoffice)
		return made({ "--helpbasic" }, {})
	end
	function command.helpmath()
		--: returns(OfSoffice)
		return made({ "--helpmath" }, {})
	end
	function command.version()
		--: returns(OfSoffice)
		return made({ "--version" }, {})
	end
	function command.nstemporarydirectory()
		--: returns(OfSoffice)
		return made({ "--nstemporarydirectory" }, {})
	end
	function command.quickstart(value)
		--: is(value, Optional(String))
		--: returns(OfSoffice)
		if value then return made({ "--quickstart=" .. words.checked_text(value) }, {  }) end return made({ "--quickstart" }, {})
	end
	function command.nolockcheck()
		--: returns(OfSoffice)
		return made({ "--nolockcheck" }, {})
	end
	function command.infilter(value)
		--: is(value, String)
		--: returns(OfSoffice)
		return made({ "--infilter=" .. words.checked_text(value) }, {  })
	end
	function command.infilter_(value)
		--: is(value, String)
		--: returns(OfSoffice)
		return made({ "--infilter=" .. words.checked_text(value) }, {  })
	end
	function command.infilter__(value)
		--: is(value, String)
		--: returns(OfSoffice)
		return made({ "--infilter=" .. words.checked_text(value) }, {  })
	end
	function command.pidfile(value)
		--: is(value, Place)
		--: returns(OfSoffice)
		return made({ "--pidfile=" .. value.path }, { value })
	end
	function command.display()
		--: returns(OfSoffice)
		return made({ "--display" }, {})
	end
	function command.nologo()
		--: returns(OfSoffice)
		return made({ "--nologo" }, {})
	end
	function command.minimized()
		--: returns(OfSoffice)
		return made({ "--minimized" }, {})
	end
	function command.nodefault()
		--: returns(OfSoffice)
		return made({ "--nodefault" }, {})
	end
	function command.invisible()
		--: returns(OfSoffice)
		return made({ "--invisible" }, {})
	end
	function command.headless()
		--: returns(OfSoffice)
		return made({ "--headless" }, {})
	end
	function command.norestore()
		--: returns(OfSoffice)
		return made({ "--norestore" }, {})
	end
	function command.safe_mode()
		--: returns(OfSoffice)
		return made({ "--safe-mode" }, {})
	end
	function command.accept(value)
		--: is(value, String)
		--: returns(OfSoffice)
		return made({ "--accept=" .. words.checked_text(value) }, {  })
	end
	function command.unaccept(value)
		--: is(value, String)
		--: returns(OfSoffice)
		return made({ "--unaccept=" .. words.checked_text(value) }, {  })
	end
	function command.language(value)
		--: is(value, String)
		--: returns(OfSoffice)
		return made({ "--language=" .. words.checked_text(value) }, {  })
	end
	function command.terminate_after_init()
		--: returns(OfSoffice)
		return made({ "--terminate_after_init" }, {})
	end
	function command.writer()
		--: returns(OfSoffice)
		return made({ "--writer" }, {})
	end
	function command.calc()
		--: returns(OfSoffice)
		return made({ "--calc" }, {})
	end
	function command.draw()
		--: returns(OfSoffice)
		return made({ "--draw" }, {})
	end
	function command.impress()
		--: returns(OfSoffice)
		return made({ "--impress" }, {})
	end
	function command.base()
		--: returns(OfSoffice)
		return made({ "--base" }, {})
	end
	function command.global()
		--: returns(OfSoffice)
		return made({ "--global" }, {})
	end
	function command.math()
		--: returns(OfSoffice)
		return made({ "--math" }, {})
	end
	function command.web()
		--: returns(OfSoffice)
		return made({ "--web" }, {})
	end
	function command.n()
		--: returns(OfSoffice)
		return made({ "-n" }, {})
	end
	function command.o()
		--: returns(OfSoffice)
		return made({ "-o" }, {})
	end
	function command.pt(value)
		--: is(value, String)
		--: returns(OfSoffice)
		return made({ "--pt", words.checked_text(value) }, {  })
	end
	function command.pt_()
		--: returns(OfSoffice)
		return made({ "--pt" }, {})
	end
	function command.printer_name()
		--: returns(OfSoffice)
		return made({ "--printer-name" }, {})
	end
	function command.print_to_file(value, value_2, value_3, value_4)
		--: is(value, String); is(value_2, String); is(value_3, String); is(value_4, String)
		--: returns(OfSoffice)
		return made({ "--print-to-file", words.checked_text(value), words.checked_text(value_2), words.checked_text(value_3), words.checked_text(value_4) }, {  })
	end
	function command.p()
		--: returns(OfSoffice)
		return made({ "-p" }, {})
	end
	function command.view()
		--: returns(OfSoffice)
		return made({ "--view" }, {})
	end
	function command.show(value)
		--: is(value, Optional(Number))
		--: returns(OfSoffice)
		if value then return made({ "--show=" .. words.text_from_number(value) }, {  }) end return made({ "--show" }, {})
	end
	function command.convert_to()
		--: returns(OfSoffice)
		return made({ "--convert-to" }, {})
	end
	function command.convert_to_(value)
		--: is(value, String)
		--: returns(OfSoffice)
		return made({ "--convert-to", words.checked_text(value) }, {  })
	end
	function command.outdir()
		--: returns(OfSoffice)
		return made({ "--outdir" }, {})
	end
	function command.convert_images_to()
		--: returns(OfSoffice)
		return made({ "--convert-images-to" }, {})
	end
	function command.print_to_file_(values)
		--: is(values, List(String))
		--: returns(OfSoffice)
		local list = { "--print-to-file" } for _, value in ipairs(values) do list[#list + 1] = words.checked_text(value) end return made(list, {})
	end
	function command.cat()
		--: returns(OfSoffice)
		return made({ "--cat" }, {})
	end
	function command.script_cat()
		--: returns(OfSoffice)
		return made({ "--script-cat" }, {})
	end
	function command.env(value)
		--: is(value, String)
		--: returns(OfSoffice)
		return made({ "-env" .. words.checked_text(value) }, {  })
	end
	function command.env_UserInstallation(value)
		--: is(value, String)
		--: returns(OfSoffice)
		return made({ "-env:UserInstallation=" .. words.checked_text(value) }, {  })
	end
	function command.psn()
		--: returns(OfSoffice)
		return made({ "-psn" }, {})
	end
	function command.Embedding()
		--: returns(OfSoffice)
		return made({ "-Embedding" }, {})
	end
	function command.protector(value, value_2)
		--: is(value, String); is(value_2, String)
		--: returns(OfSoffice)
		return made({ "--protector", words.checked_text(value), words.checked_text(value_2) }, {  })
	end
	M.itself = command
end

return M
