-- Made by lua/commands/from_manuals/write_lua.lua from 5 sources, wpctl.help to wpctl set-volume.help. Change that or its sources, not this.
local words = require("commands.argument_list")
local places = require("commands.path_capabilities")

--: local Place = places.PathCapability
--: local Call = words.Call
local M = {}

--: OfWpctl = { is = "wpctl", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfWpctl, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfWpctl)
		return { is = "wpctl", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfWpctl))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("wpctl", {  }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfWpctl)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfWpctl)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfWpctl)
		return made({ words.checked_text(value) }, {})
	end
	function command.help()
		--: returns(OfWpctl)
		return made({ "--help" }, {})
	end
	M.itself = command
end

--: OfWpctlSetDefault = { is = "wpctl set-default", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfWpctlSetDefault, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfWpctlSetDefault)
		return { is = "wpctl set-default", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfWpctlSetDefault))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("wpctl", { "set-default" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfWpctlSetDefault)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfWpctlSetDefault)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfWpctlSetDefault)
		return made({ words.checked_text(value) }, {})
	end
	function command.help()
		--: returns(OfWpctlSetDefault)
		return made({ "--help" }, {})
	end
	M.set_default = command
end

--: OfWpctlSetMute = { is = "wpctl set-mute", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfWpctlSetMute, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfWpctlSetMute)
		return { is = "wpctl set-mute", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfWpctlSetMute))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("wpctl", { "set-mute" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfWpctlSetMute)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfWpctlSetMute)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfWpctlSetMute)
		return made({ words.checked_text(value) }, {})
	end
	function command.help()
		--: returns(OfWpctlSetMute)
		return made({ "--help" }, {})
	end
	function command.pid()
		--: returns(OfWpctlSetMute)
		return made({ "--pid" }, {})
	end
	M.set_mute = command
end

--: OfWpctlSetRoute = { is = "wpctl set-route", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfWpctlSetRoute, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfWpctlSetRoute)
		return { is = "wpctl set-route", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfWpctlSetRoute))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("wpctl", { "set-route" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfWpctlSetRoute)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfWpctlSetRoute)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfWpctlSetRoute)
		return made({ words.checked_text(value) }, {})
	end
	function command.help()
		--: returns(OfWpctlSetRoute)
		return made({ "--help" }, {})
	end
	M.set_route = command
end

--: OfWpctlSetVolume = { is = "wpctl set-volume", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfWpctlSetVolume, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfWpctlSetVolume)
		return { is = "wpctl set-volume", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfWpctlSetVolume))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("wpctl", { "set-volume" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfWpctlSetVolume)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfWpctlSetVolume)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfWpctlSetVolume)
		return made({ words.checked_text(value) }, {})
	end
	function command.help()
		--: returns(OfWpctlSetVolume)
		return made({ "--help" }, {})
	end
	function command.pid()
		--: returns(OfWpctlSetVolume)
		return made({ "--pid" }, {})
	end
	function command.limit()
		--: returns(OfWpctlSetVolume)
		return made({ "--limit" }, {})
	end
	M.set_volume = command
end

return M
