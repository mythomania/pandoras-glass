-- Made by lua/commands/from_manuals/write_lua.lua from tree-sitter parse.help. Change that or its sources, not this.
local words = require("commands.argument_list")
local places = require("commands.path_capabilities")

--: local Place = places.PathCapability
--: local Call = words.Call
local M = {}

--: OfTreeSitterParse = { is = "tree-sitter parse", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfTreeSitterParse, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfTreeSitterParse)
		return { is = "tree-sitter parse", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfTreeSitterParse))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("tree-sitter", { "parse" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfTreeSitterParse)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfTreeSitterParse)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfTreeSitterParse)
		return made({ words.checked_text(value) }, {})
	end
	function command.paths(value)
		--: is(value, Place)
		--: returns(OfTreeSitterParse)
		return made({ "--paths", value.path }, { value })
	end
	function command.grammar_path(value)
		--: is(value, Place)
		--: returns(OfTreeSitterParse)
		return made({ "--grammar-path", value.path }, { value })
	end
	function command.lib_path(value)
		--: is(value, Place)
		--: returns(OfTreeSitterParse)
		return made({ "--lib-path", value.path }, { value })
	end
	function command.lang_name(value)
		--: is(value, String)
		--: returns(OfTreeSitterParse)
		return made({ "--lang-name", words.checked_text(value) }, {  })
	end
	function command.scope(value)
		--: is(value, String)
		--: returns(OfTreeSitterParse)
		return made({ "--scope", words.checked_text(value) }, {  })
	end
	function command.debug(value)
		--: is(value, Optional(OneOf("quiet", "normal", "pretty")))
		--: returns(OfTreeSitterParse)
		if value then return made({ "--debug", value }, {  }) end return made({ "--debug" }, {})
	end
	function command.debug_build()
		--: returns(OfTreeSitterParse)
		return made({ "--debug-build" }, {})
	end
	function command.debug_graph()
		--: returns(OfTreeSitterParse)
		return made({ "--debug-graph" }, {})
	end
	function command.dot()
		--: returns(OfTreeSitterParse)
		return made({ "--dot" }, {})
	end
	function command.xml()
		--: returns(OfTreeSitterParse)
		return made({ "--xml" }, {})
	end
	function command.cst()
		--: returns(OfTreeSitterParse)
		return made({ "--cst" }, {})
	end
	function command.stat()
		--: returns(OfTreeSitterParse)
		return made({ "--stat" }, {})
	end
	function command.timeout(value)
		--: is(value, String)
		--: returns(OfTreeSitterParse)
		return made({ "--timeout", words.checked_text(value) }, {  })
	end
	function command.time()
		--: returns(OfTreeSitterParse)
		return made({ "--time" }, {})
	end
	function command.quiet()
		--: returns(OfTreeSitterParse)
		return made({ "--quiet" }, {})
	end
	function command.edits(value)
		--: is(value, String)
		--: returns(OfTreeSitterParse)
		return made({ "--edits", words.checked_text(value) }, {  })
	end
	function command.encoding(value)
		--: is(value, OneOf("utf8", "utf16-le", "utf16-be"))
		--: returns(OfTreeSitterParse)
		return made({ "--encoding", value }, {  })
	end
	function command.open_log()
		--: returns(OfTreeSitterParse)
		return made({ "--open-log" }, {})
	end
	function command.json()
		--: returns(OfTreeSitterParse)
		return made({ "--json" }, {})
	end
	function command.json_summary()
		--: returns(OfTreeSitterParse)
		return made({ "--json-summary" }, {})
	end
	function command.config_path(value)
		--: is(value, Place)
		--: returns(OfTreeSitterParse)
		return made({ "--config-path", value.path }, { value })
	end
	function command.test_number(value)
		--: is(value, Number)
		--: returns(OfTreeSitterParse)
		return made({ "--test-number", words.text_from_number(value) }, {  })
	end
	function command.rebuild()
		--: returns(OfTreeSitterParse)
		return made({ "--rebuild" }, {})
	end
	function command.no_ranges()
		--: returns(OfTreeSitterParse)
		return made({ "--no-ranges" }, {})
	end
	function command.help()
		--: returns(OfTreeSitterParse)
		return made({ "--help" }, {})
	end
	M.parse = command
end

return M
