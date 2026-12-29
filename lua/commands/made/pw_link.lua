-- Made by lua/commands/from_manuals/typed.lua from pw-link.help. Change that or its sources, not this.
local words = require("commands.words")
local places = require("commands.places")

--: local Place = places.Place
--: local Call = words.Call
local M = {}

--: OfPwLink = { is = "pw-link", words = List(String), places = List(Place) }
--: extends(OfPwLink, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "pw-link", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfPwLink })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("pw-link", {  }, list)
	 end
	--: is_function(command.call, { List(OfPwLink) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfPwLink })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfPwLink })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfPwLink })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfPwLink })
	function command.version() return made({ "--version" }, {}) end
	--: is_function(command.version, {  }, { OfPwLink })
	function command.remote(value) return made({ "--remote=" .. words.text(value) }, {  }) end
	--: is_function(command.remote, { String }, { OfPwLink })
	function command.output() return made({ "--output" }, {}) end
	--: is_function(command.output, {  }, { OfPwLink })
	function command.input() return made({ "--input" }, {}) end
	--: is_function(command.input, {  }, { OfPwLink })
	function command.links() return made({ "--links" }, {}) end
	--: is_function(command.links, {  }, { OfPwLink })
	function command.latency() return made({ "--latency" }, {}) end
	--: is_function(command.latency, {  }, { OfPwLink })
	function command.monitor() return made({ "--monitor" }, {}) end
	--: is_function(command.monitor, {  }, { OfPwLink })
	function command.id() return made({ "--id" }, {}) end
	--: is_function(command.id, {  }, { OfPwLink })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfPwLink })
	function command.linger() return made({ "--linger" }, {}) end
	--: is_function(command.linger, {  }, { OfPwLink })
	function command.passive() return made({ "--passive" }, {}) end
	--: is_function(command.passive, {  }, { OfPwLink })
	function command.props(value) return made({ "--props=" .. words.text(value) }, {  }) end
	--: is_function(command.props, { String }, { OfPwLink })
	function command.wait() return made({ "--wait" }, {}) end
	--: is_function(command.wait, {  }, { OfPwLink })
	function command.disconnect() return made({ "--disconnect" }, {}) end
	--: is_function(command.disconnect, {  }, { OfPwLink })
	M.itself = command
end

return M
