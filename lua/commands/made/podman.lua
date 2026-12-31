-- Made by lua/commands/from_manuals/write_lua.lua from 8 sources, podman.help to podman unpause.help. Change that or its sources, not this.
local words = require("commands.argument_list")
local places = require("commands.path_capabilities")

--: local Place = places.PathCapability
--: local Call = words.Call
local M = {}

--: OfPodman = { is = "podman", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfPodman, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfPodman)
		return { is = "podman", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfPodman))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("podman", {  }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfPodman)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfPodman)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfPodman)
		return made({ words.checked_text(value) }, {})
	end
	function command.cdi_spec_dir(value)
		--: is(value, String)
		--: returns(OfPodman)
		return made({ "--cdi-spec-dir", words.checked_text(value) }, {  })
	end
	function command.cgroup_manager(value)
		--: is(value, String)
		--: returns(OfPodman)
		return made({ "--cgroup-manager", words.checked_text(value) }, {  })
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfPodman)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.conmon(value)
		--: is(value, String)
		--: returns(OfPodman)
		return made({ "--conmon", words.checked_text(value) }, {  })
	end
	function command.connection(value)
		--: is(value, String)
		--: returns(OfPodman)
		return made({ "--connection", words.checked_text(value) }, {  })
	end
	function command.events_backend(value)
		--: is(value, String)
		--: returns(OfPodman)
		return made({ "--events-backend", words.checked_text(value) }, {  })
	end
	function command.help()
		--: returns(OfPodman)
		return made({ "--help" }, {})
	end
	function command.hooks_dir(value)
		--: is(value, String)
		--: returns(OfPodman)
		return made({ "--hooks-dir", words.checked_text(value) }, {  })
	end
	function command.identity(value)
		--: is(value, String)
		--: returns(OfPodman)
		return made({ "--identity", words.checked_text(value) }, {  })
	end
	function command.imagestore(value)
		--: is(value, String)
		--: returns(OfPodman)
		return made({ "--imagestore", words.checked_text(value) }, {  })
	end
	function command.log_level(value)
		--: is(value, String)
		--: returns(OfPodman)
		return made({ "--log-level", words.checked_text(value) }, {  })
	end
	function command.module(value)
		--: is(value, String)
		--: returns(OfPodman)
		return made({ "--module", words.checked_text(value) }, {  })
	end
	function command.network_config_dir(value)
		--: is(value, String)
		--: returns(OfPodman)
		return made({ "--network-config-dir", words.checked_text(value) }, {  })
	end
	function command.out(value)
		--: is(value, String)
		--: returns(OfPodman)
		return made({ "--out", words.checked_text(value) }, {  })
	end
	function command.remote()
		--: returns(OfPodman)
		return made({ "--remote" }, {})
	end
	function command.root(value)
		--: is(value, String)
		--: returns(OfPodman)
		return made({ "--root", words.checked_text(value) }, {  })
	end
	function command.runroot(value)
		--: is(value, String)
		--: returns(OfPodman)
		return made({ "--runroot", words.checked_text(value) }, {  })
	end
	function command.runtime(value)
		--: is(value, String)
		--: returns(OfPodman)
		return made({ "--runtime", words.checked_text(value) }, {  })
	end
	function command.runtime_flag(value)
		--: is(value, String)
		--: returns(OfPodman)
		return made({ "--runtime-flag", words.checked_text(value) }, {  })
	end
	function command.ssh(value)
		--: is(value, String)
		--: returns(OfPodman)
		return made({ "--ssh", words.checked_text(value) }, {  })
	end
	function command.storage_driver(value)
		--: is(value, String)
		--: returns(OfPodman)
		return made({ "--storage-driver", words.checked_text(value) }, {  })
	end
	function command.storage_opt(value)
		--: is(value, String)
		--: returns(OfPodman)
		return made({ "--storage-opt", words.checked_text(value) }, {  })
	end
	function command.syslog()
		--: returns(OfPodman)
		return made({ "--syslog" }, {})
	end
	function command.tls_ca(value)
		--: is(value, String)
		--: returns(OfPodman)
		return made({ "--tls-ca", words.checked_text(value) }, {  })
	end
	function command.tls_cert(value)
		--: is(value, String)
		--: returns(OfPodman)
		return made({ "--tls-cert", words.checked_text(value) }, {  })
	end
	function command.tls_details(value)
		--: is(value, String)
		--: returns(OfPodman)
		return made({ "--tls-details", words.checked_text(value) }, {  })
	end
	function command.tls_key(value)
		--: is(value, String)
		--: returns(OfPodman)
		return made({ "--tls-key", words.checked_text(value) }, {  })
	end
	function command.tmpdir(value)
		--: is(value, String)
		--: returns(OfPodman)
		return made({ "--tmpdir", words.checked_text(value) }, {  })
	end
	function command.transient_store()
		--: returns(OfPodman)
		return made({ "--transient-store" }, {})
	end
	function command.url(value)
		--: is(value, String)
		--: returns(OfPodman)
		return made({ "--url", words.checked_text(value) }, {  })
	end
	function command.version()
		--: returns(OfPodman)
		return made({ "--version" }, {})
	end
	function command.volumepath(value)
		--: is(value, String)
		--: returns(OfPodman)
		return made({ "--volumepath", words.checked_text(value) }, {  })
	end
	M.itself = command
end

--: OfPodmanInspect = { is = "podman inspect", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfPodmanInspect, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfPodmanInspect)
		return { is = "podman inspect", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfPodmanInspect))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("podman", { "inspect" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfPodmanInspect)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfPodmanInspect)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfPodmanInspect)
		return made({ words.checked_text(value) }, {})
	end
	function command.format(value)
		--: is(value, String)
		--: returns(OfPodmanInspect)
		return made({ "--format", words.checked_text(value) }, {  })
	end
	function command.latest()
		--: returns(OfPodmanInspect)
		return made({ "--latest" }, {})
	end
	function command.size()
		--: returns(OfPodmanInspect)
		return made({ "--size" }, {})
	end
	function command.type(value)
		--: is(value, String)
		--: returns(OfPodmanInspect)
		return made({ "--type", words.checked_text(value) }, {  })
	end
	M.inspect = command
end

--: OfPodmanKill = { is = "podman kill", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfPodmanKill, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfPodmanKill)
		return { is = "podman kill", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfPodmanKill))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("podman", { "kill" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfPodmanKill)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfPodmanKill)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfPodmanKill)
		return made({ words.checked_text(value) }, {})
	end
	function command.all()
		--: returns(OfPodmanKill)
		return made({ "--all" }, {})
	end
	function command.cidfile(value)
		--: is(value, String)
		--: returns(OfPodmanKill)
		return made({ "--cidfile", words.checked_text(value) }, {  })
	end
	function command.latest()
		--: returns(OfPodmanKill)
		return made({ "--latest" }, {})
	end
	function command.signal(value)
		--: is(value, String)
		--: returns(OfPodmanKill)
		return made({ "--signal", words.checked_text(value) }, {  })
	end
	M.kill = command
end

--: OfPodmanPause = { is = "podman pause", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfPodmanPause, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfPodmanPause)
		return { is = "podman pause", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfPodmanPause))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("podman", { "pause" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfPodmanPause)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfPodmanPause)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfPodmanPause)
		return made({ words.checked_text(value) }, {})
	end
	function command.all()
		--: returns(OfPodmanPause)
		return made({ "--all" }, {})
	end
	function command.cidfile(value)
		--: is(value, String)
		--: returns(OfPodmanPause)
		return made({ "--cidfile", words.checked_text(value) }, {  })
	end
	function command.filter(value)
		--: is(value, String)
		--: returns(OfPodmanPause)
		return made({ "--filter", words.checked_text(value) }, {  })
	end
	function command.latest()
		--: returns(OfPodmanPause)
		return made({ "--latest" }, {})
	end
	M.pause = command
end

--: OfPodmanPs = { is = "podman ps", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfPodmanPs, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfPodmanPs)
		return { is = "podman ps", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfPodmanPs))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("podman", { "ps" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfPodmanPs)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfPodmanPs)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfPodmanPs)
		return made({ words.checked_text(value) }, {})
	end
	function command.all()
		--: returns(OfPodmanPs)
		return made({ "--all" }, {})
	end
	function command.external()
		--: returns(OfPodmanPs)
		return made({ "--external" }, {})
	end
	function command.filter(value)
		--: is(value, String)
		--: returns(OfPodmanPs)
		return made({ "--filter", words.checked_text(value) }, {  })
	end
	function command.format(value)
		--: is(value, String)
		--: returns(OfPodmanPs)
		return made({ "--format", words.checked_text(value) }, {  })
	end
	function command.last(value)
		--: is(value, Number)
		--: returns(OfPodmanPs)
		return made({ "--last", words.text_from_number(value) }, {  })
	end
	function command.latest()
		--: returns(OfPodmanPs)
		return made({ "--latest" }, {})
	end
	function command.no_trunc()
		--: returns(OfPodmanPs)
		return made({ "--no-trunc" }, {})
	end
	function command.noheading()
		--: returns(OfPodmanPs)
		return made({ "--noheading" }, {})
	end
	function command.ns()
		--: returns(OfPodmanPs)
		return made({ "--ns" }, {})
	end
	function command.pod()
		--: returns(OfPodmanPs)
		return made({ "--pod" }, {})
	end
	function command.quiet()
		--: returns(OfPodmanPs)
		return made({ "--quiet" }, {})
	end
	function command.size()
		--: returns(OfPodmanPs)
		return made({ "--size" }, {})
	end
	function command.sort(value)
		--: is(value, String)
		--: returns(OfPodmanPs)
		return made({ "--sort", words.checked_text(value) }, {  })
	end
	function command.sync()
		--: returns(OfPodmanPs)
		return made({ "--sync" }, {})
	end
	function command.watch(value)
		--: is(value, Number)
		--: returns(OfPodmanPs)
		return made({ "--watch", words.text_from_number(value) }, {  })
	end
	M.ps = command
end

--: OfPodmanStats = { is = "podman stats", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfPodmanStats, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfPodmanStats)
		return { is = "podman stats", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfPodmanStats))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("podman", { "stats" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfPodmanStats)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfPodmanStats)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfPodmanStats)
		return made({ words.checked_text(value) }, {})
	end
	function command.all()
		--: returns(OfPodmanStats)
		return made({ "--all" }, {})
	end
	function command.format(value)
		--: is(value, String)
		--: returns(OfPodmanStats)
		return made({ "--format", words.checked_text(value) }, {  })
	end
	function command.interval(value)
		--: is(value, Number)
		--: returns(OfPodmanStats)
		return made({ "--interval", words.text_from_number(value) }, {  })
	end
	function command.latest()
		--: returns(OfPodmanStats)
		return made({ "--latest" }, {})
	end
	function command.no_reset()
		--: returns(OfPodmanStats)
		return made({ "--no-reset" }, {})
	end
	function command.no_stream()
		--: returns(OfPodmanStats)
		return made({ "--no-stream" }, {})
	end
	function command.no_trunc()
		--: returns(OfPodmanStats)
		return made({ "--no-trunc" }, {})
	end
	M.stats = command
end

--: OfPodmanStop = { is = "podman stop", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfPodmanStop, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfPodmanStop)
		return { is = "podman stop", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfPodmanStop))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("podman", { "stop" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfPodmanStop)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfPodmanStop)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfPodmanStop)
		return made({ words.checked_text(value) }, {})
	end
	function command.all()
		--: returns(OfPodmanStop)
		return made({ "--all" }, {})
	end
	function command.cidfile(value)
		--: is(value, String)
		--: returns(OfPodmanStop)
		return made({ "--cidfile", words.checked_text(value) }, {  })
	end
	function command.filter(value)
		--: is(value, String)
		--: returns(OfPodmanStop)
		return made({ "--filter", words.checked_text(value) }, {  })
	end
	function command.ignore()
		--: returns(OfPodmanStop)
		return made({ "--ignore" }, {})
	end
	function command.latest()
		--: returns(OfPodmanStop)
		return made({ "--latest" }, {})
	end
	function command.time(value)
		--: is(value, Number)
		--: returns(OfPodmanStop)
		return made({ "--time", words.text_from_number(value) }, {  })
	end
	M.stop = command
end

--: OfPodmanUnpause = { is = "podman unpause", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfPodmanUnpause, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfPodmanUnpause)
		return { is = "podman unpause", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfPodmanUnpause))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("podman", { "unpause" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfPodmanUnpause)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfPodmanUnpause)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfPodmanUnpause)
		return made({ words.checked_text(value) }, {})
	end
	function command.all()
		--: returns(OfPodmanUnpause)
		return made({ "--all" }, {})
	end
	function command.cidfile(value)
		--: is(value, String)
		--: returns(OfPodmanUnpause)
		return made({ "--cidfile", words.checked_text(value) }, {  })
	end
	function command.filter(value)
		--: is(value, String)
		--: returns(OfPodmanUnpause)
		return made({ "--filter", words.checked_text(value) }, {  })
	end
	function command.latest()
		--: returns(OfPodmanUnpause)
		return made({ "--latest" }, {})
	end
	M.unpause = command
end

return M
