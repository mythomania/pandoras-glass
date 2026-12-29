-- Made by lua/commands/from_manuals/typed.lua from 5 sources, wpctl.help to wpctl set-volume.help. Change that or its sources, not this.
local words = require("commands.words")
local places = require("commands.places")

--: local Place = places.Place
--: local Call = words.Call
local M = {}

--: OfWpctl = { is = "wpctl", words = List(String), places = List(Place) }
--: extends(OfWpctl, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "wpctl", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfWpctl })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("wpctl", {  }, list)
	 end
	--: is_function(command.call, { List(OfWpctl) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfWpctl })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfWpctl })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfWpctl })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfWpctl })
	M.itself = command
end

--: OfWpctlSetDefault = { is = "wpctl set-default", words = List(String), places = List(Place) }
--: extends(OfWpctlSetDefault, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "wpctl set-default", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfWpctlSetDefault })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("wpctl", { "set-default" }, list)
	 end
	--: is_function(command.call, { List(OfWpctlSetDefault) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfWpctlSetDefault })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfWpctlSetDefault })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfWpctlSetDefault })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfWpctlSetDefault })
	M.set_default = command
end

--: OfWpctlSetMute = { is = "wpctl set-mute", words = List(String), places = List(Place) }
--: extends(OfWpctlSetMute, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "wpctl set-mute", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfWpctlSetMute })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("wpctl", { "set-mute" }, list)
	 end
	--: is_function(command.call, { List(OfWpctlSetMute) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfWpctlSetMute })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfWpctlSetMute })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfWpctlSetMute })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfWpctlSetMute })
	function command.pid() return made({ "--pid" }, {}) end
	--: is_function(command.pid, {  }, { OfWpctlSetMute })
	M.set_mute = command
end

--: OfWpctlSetRoute = { is = "wpctl set-route", words = List(String), places = List(Place) }
--: extends(OfWpctlSetRoute, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "wpctl set-route", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfWpctlSetRoute })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("wpctl", { "set-route" }, list)
	 end
	--: is_function(command.call, { List(OfWpctlSetRoute) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfWpctlSetRoute })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfWpctlSetRoute })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfWpctlSetRoute })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfWpctlSetRoute })
	M.set_route = command
end

--: OfWpctlSetVolume = { is = "wpctl set-volume", words = List(String), places = List(Place) }
--: extends(OfWpctlSetVolume, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "wpctl set-volume", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfWpctlSetVolume })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("wpctl", { "set-volume" }, list)
	 end
	--: is_function(command.call, { List(OfWpctlSetVolume) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfWpctlSetVolume })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfWpctlSetVolume })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfWpctlSetVolume })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfWpctlSetVolume })
	function command.pid() return made({ "--pid" }, {}) end
	--: is_function(command.pid, {  }, { OfWpctlSetVolume })
	function command.limit() return made({ "--limit" }, {}) end
	--: is_function(command.limit, {  }, { OfWpctlSetVolume })
	M.set_volume = command
end

return M
