-- Made by lua/commands/from_manuals/typed.lua from tree-sitter parse.help. Change that or its sources, not this.
local words = require("commands.words")
local places = require("commands.places")

--: local Place = places.Place
--: local Call = words.Call
local M = {}

--: OfTreeSitterParse = { is = "tree-sitter parse", words = List(String), places = List(Place) }
--: extends(OfTreeSitterParse, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "tree-sitter parse", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfTreeSitterParse })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("tree-sitter", { "parse" }, list)
	 end
	--: is_function(command.call, { List(OfTreeSitterParse) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfTreeSitterParse })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfTreeSitterParse })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfTreeSitterParse })
	function command.paths(value) return made({ "--paths", value.path }, { value }) end
	--: is_function(command.paths, { Place }, { OfTreeSitterParse })
	function command.grammar_path(value) return made({ "--grammar-path", value.path }, { value }) end
	--: is_function(command.grammar_path, { Place }, { OfTreeSitterParse })
	function command.lib_path(value) return made({ "--lib-path", value.path }, { value }) end
	--: is_function(command.lib_path, { Place }, { OfTreeSitterParse })
	function command.lang_name(value) return made({ "--lang-name", words.text(value) }, {  }) end
	--: is_function(command.lang_name, { String }, { OfTreeSitterParse })
	function command.scope(value) return made({ "--scope", words.text(value) }, {  }) end
	--: is_function(command.scope, { String }, { OfTreeSitterParse })
	function command.debug(value) if value then return made({ "--debug", value }, {  }) end return made({ "--debug" }, {}) end
	--: is_function(command.debug, { Optional(OneOf("quiet", "normal", "pretty")) }, { OfTreeSitterParse })
	function command.debug_build() return made({ "--debug-build" }, {}) end
	--: is_function(command.debug_build, {  }, { OfTreeSitterParse })
	function command.debug_graph() return made({ "--debug-graph" }, {}) end
	--: is_function(command.debug_graph, {  }, { OfTreeSitterParse })
	function command.dot() return made({ "--dot" }, {}) end
	--: is_function(command.dot, {  }, { OfTreeSitterParse })
	function command.xml() return made({ "--xml" }, {}) end
	--: is_function(command.xml, {  }, { OfTreeSitterParse })
	function command.cst() return made({ "--cst" }, {}) end
	--: is_function(command.cst, {  }, { OfTreeSitterParse })
	function command.stat() return made({ "--stat" }, {}) end
	--: is_function(command.stat, {  }, { OfTreeSitterParse })
	function command.timeout(value) return made({ "--timeout", words.text(value) }, {  }) end
	--: is_function(command.timeout, { String }, { OfTreeSitterParse })
	function command.time() return made({ "--time" }, {}) end
	--: is_function(command.time, {  }, { OfTreeSitterParse })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfTreeSitterParse })
	function command.edits(value) return made({ "--edits", words.text(value) }, {  }) end
	--: is_function(command.edits, { String }, { OfTreeSitterParse })
	function command.encoding(value) return made({ "--encoding", value }, {  }) end
	--: is_function(command.encoding, { OneOf("utf8", "utf16-le", "utf16-be") }, { OfTreeSitterParse })
	function command.open_log() return made({ "--open-log" }, {}) end
	--: is_function(command.open_log, {  }, { OfTreeSitterParse })
	function command.json() return made({ "--json" }, {}) end
	--: is_function(command.json, {  }, { OfTreeSitterParse })
	function command.json_summary() return made({ "--json-summary" }, {}) end
	--: is_function(command.json_summary, {  }, { OfTreeSitterParse })
	function command.config_path(value) return made({ "--config-path", value.path }, { value }) end
	--: is_function(command.config_path, { Place }, { OfTreeSitterParse })
	function command.test_number(value) return made({ "--test-number", words.number(value) }, {  }) end
	--: is_function(command.test_number, { Number }, { OfTreeSitterParse })
	function command.rebuild() return made({ "--rebuild" }, {}) end
	--: is_function(command.rebuild, {  }, { OfTreeSitterParse })
	function command.no_ranges() return made({ "--no-ranges" }, {}) end
	--: is_function(command.no_ranges, {  }, { OfTreeSitterParse })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfTreeSitterParse })
	M.parse = command
end

return M
