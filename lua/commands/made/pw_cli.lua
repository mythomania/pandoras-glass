-- Made by lua/commands/from_manuals/typed.lua from pw-cli.help. Change that or its sources, not this.
local words = require("commands.words")
local places = require("commands.places")

--: local Place = places.Place
--: local Call = words.Call
local M = {}

--: OfPwCli = { is = "pw-cli", words = List(String), places = List(Place) }
--: extends(OfPwCli, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "pw-cli", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfPwCli })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("pw-cli", {  }, list)
	 end
	--: is_function(command.call, { List(OfPwCli) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfPwCli })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfPwCli })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfPwCli })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfPwCli })
	function command.version() return made({ "--version" }, {}) end
	--: is_function(command.version, {  }, { OfPwCli })
	function command.daemon() return made({ "--daemon" }, {}) end
	--: is_function(command.daemon, {  }, { OfPwCli })
	function command.remote() return made({ "--remote" }, {}) end
	--: is_function(command.remote, {  }, { OfPwCli })
	function command.monitor() return made({ "--monitor" }, {}) end
	--: is_function(command.monitor, {  }, { OfPwCli })
	M.itself = command
end

return M
