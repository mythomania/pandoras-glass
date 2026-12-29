-- Made by lua/commands/from_manuals/typed.lua from pw-dump.help. Change that or its sources, not this.
local words = require("commands.words")
local places = require("commands.places")

--: local Place = places.Place
--: local Call = words.Call
local M = {}

--: OfPwDump = { is = "pw-dump", words = List(String), places = List(Place) }
--: extends(OfPwDump, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "pw-dump", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfPwDump })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("pw-dump", {  }, list)
	 end
	--: is_function(command.call, { List(OfPwDump) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfPwDump })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfPwDump })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfPwDump })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfPwDump })
	function command.version() return made({ "--version" }, {}) end
	--: is_function(command.version, {  }, { OfPwDump })
	function command.remote() return made({ "--remote" }, {}) end
	--: is_function(command.remote, {  }, { OfPwDump })
	function command.monitor() return made({ "--monitor" }, {}) end
	--: is_function(command.monitor, {  }, { OfPwDump })
	function command.no_colors() return made({ "--no-colors" }, {}) end
	--: is_function(command.no_colors, {  }, { OfPwDump })
	function command.color(value) if value then return made({ "--color=" .. words.text(value) }, {  }) end return made({ "--color" }, {}) end
	--: is_function(command.color, { Optional(String) }, { OfPwDump })
	function command.raw_() return made({ "--raw" }, {}) end
	--: is_function(command.raw_, {  }, { OfPwDump })
	function command.indent() return made({ "--indent" }, {}) end
	--: is_function(command.indent, {  }, { OfPwDump })
	function command.spa() return made({ "--spa" }, {}) end
	--: is_function(command.spa, {  }, { OfPwDump })
	M.itself = command
end

return M
