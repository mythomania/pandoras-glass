-- Made by lua/commands/from_manuals/typed.lua from hunspell.1, hunspell.help. Change that or its sources, not this.
local words = require("commands.words")
local places = require("commands.places")

--: local Place = places.Place
--: local Call = words.Call
local M = {}

--: OfHunspell = { is = "hunspell", words = List(String), places = List(Place) }
--: extends(OfHunspell, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "hunspell", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfHunspell })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("hunspell", {  }, list)
	 end
	--: is_function(command.call, { List(OfHunspell) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfHunspell })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfHunspell })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfHunspell })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfHunspell })
	function command.version() return made({ "--version" }, {}) end
	--: is_function(command.version, {  }, { OfHunspell })
	function command._1() return made({ "-1" }, {}) end
	--: is_function(command._1, {  }, { OfHunspell })
	function command.a() return made({ "-a" }, {}) end
	--: is_function(command.a, {  }, { OfHunspell })
	function command.check_apostrophe() return made({ "--check-apostrophe" }, {}) end
	--: is_function(command.check_apostrophe, {  }, { OfHunspell })
	function command.check_url() return made({ "--check-url" }, {}) end
	--: is_function(command.check_url, {  }, { OfHunspell })
	function command.D() return made({ "-D" }, {}) end
	--: is_function(command.D, {  }, { OfHunspell })
	function command.d(value) return made({ "-d", words.text(value) }, {  }) end
	--: is_function(command.d, { String }, { OfHunspell })
	function command.G() return made({ "-G" }, {}) end
	--: is_function(command.G, {  }, { OfHunspell })
	function command.H() return made({ "-H" }, {}) end
	--: is_function(command.H, {  }, { OfHunspell })
	function command.help_() return made({ "--help" }, {}) end
	--: is_function(command.help_, {  }, { OfHunspell })
	function command.i(value) return made({ "-i", words.text(value) }, {  }) end
	--: is_function(command.i, { String }, { OfHunspell })
	function command.L() return made({ "-L" }, {}) end
	--: is_function(command.L, {  }, { OfHunspell })
	function command.l() return made({ "-l" }, {}) end
	--: is_function(command.l, {  }, { OfHunspell })
	function command.m() return made({ "-m" }, {}) end
	--: is_function(command.m, {  }, { OfHunspell })
	function command.n() return made({ "-n" }, {}) end
	--: is_function(command.n, {  }, { OfHunspell })
	function command.O() return made({ "-O" }, {}) end
	--: is_function(command.O, {  }, { OfHunspell })
	function command.P(value) return made({ "-P", words.text(value) }, {  }) end
	--: is_function(command.P, { String }, { OfHunspell })
	function command.p(value) return made({ "-p", words.text(value) }, {  }) end
	--: is_function(command.p, { String }, { OfHunspell })
	function command.no_default_personal() return made({ "--no-default-personal" }, {}) end
	--: is_function(command.no_default_personal, {  }, { OfHunspell })
	function command.r() return made({ "-r" }, {}) end
	--: is_function(command.r, {  }, { OfHunspell })
	function command.s() return made({ "-s" }, {}) end
	--: is_function(command.s, {  }, { OfHunspell })
	function command.t() return made({ "-t" }, {}) end
	--: is_function(command.t, {  }, { OfHunspell })
	function command.trace() return made({ "--trace" }, {}) end
	--: is_function(command.trace, {  }, { OfHunspell })
	function command.u() return made({ "-u" }, {}) end
	--: is_function(command.u, {  }, { OfHunspell })
	function command.U() return made({ "-U" }, {}) end
	--: is_function(command.U, {  }, { OfHunspell })
	function command.u2() return made({ "-u2" }, {}) end
	--: is_function(command.u2, {  }, { OfHunspell })
	function command.u3() return made({ "-u3" }, {}) end
	--: is_function(command.u3, {  }, { OfHunspell })
	function command.version_() return made({ "--version" }, {}) end
	--: is_function(command.version_, {  }, { OfHunspell })
	function command.vv() return made({ "-vv" }, {}) end
	--: is_function(command.vv, {  }, { OfHunspell })
	function command.w() return made({ "-w" }, {}) end
	--: is_function(command.w, {  }, { OfHunspell })
	function command.X() return made({ "-X" }, {}) end
	--: is_function(command.X, {  }, { OfHunspell })
	function command.S() return made({ "-S" }, {}) end
	--: is_function(command.S, {  }, { OfHunspell })
	M.itself = command
end

return M
