-- Made by lua/commands/from_manuals/typed.lua from 8 sources, podman.help to podman unpause.help. Change that or its sources, not this.
local words = require("commands.words")
local places = require("commands.places")

--: local Place = places.Place
--: local Call = words.Call
local M = {}

--: OfPodman = { is = "podman", words = List(String), places = List(Place) }
--: extends(OfPodman, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "podman", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfPodman })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("podman", {  }, list)
	 end
	--: is_function(command.call, { List(OfPodman) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfPodman })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfPodman })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfPodman })
	function command.cdi_spec_dir(value) return made({ "--cdi-spec-dir", words.text(value) }, {  }) end
	--: is_function(command.cdi_spec_dir, { String }, { OfPodman })
	function command.cgroup_manager(value) return made({ "--cgroup-manager", words.text(value) }, {  }) end
	--: is_function(command.cgroup_manager, { String }, { OfPodman })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfPodman })
	function command.conmon(value) return made({ "--conmon", words.text(value) }, {  }) end
	--: is_function(command.conmon, { String }, { OfPodman })
	function command.connection(value) return made({ "--connection", words.text(value) }, {  }) end
	--: is_function(command.connection, { String }, { OfPodman })
	function command.events_backend(value) return made({ "--events-backend", words.text(value) }, {  }) end
	--: is_function(command.events_backend, { String }, { OfPodman })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfPodman })
	function command.hooks_dir(value) return made({ "--hooks-dir", words.text(value) }, {  }) end
	--: is_function(command.hooks_dir, { String }, { OfPodman })
	function command.identity(value) return made({ "--identity", words.text(value) }, {  }) end
	--: is_function(command.identity, { String }, { OfPodman })
	function command.imagestore(value) return made({ "--imagestore", words.text(value) }, {  }) end
	--: is_function(command.imagestore, { String }, { OfPodman })
	function command.log_level(value) return made({ "--log-level", words.text(value) }, {  }) end
	--: is_function(command.log_level, { String }, { OfPodman })
	function command.module(value) return made({ "--module", words.text(value) }, {  }) end
	--: is_function(command.module, { String }, { OfPodman })
	function command.network_config_dir(value) return made({ "--network-config-dir", words.text(value) }, {  }) end
	--: is_function(command.network_config_dir, { String }, { OfPodman })
	function command.out(value) return made({ "--out", words.text(value) }, {  }) end
	--: is_function(command.out, { String }, { OfPodman })
	function command.remote() return made({ "--remote" }, {}) end
	--: is_function(command.remote, {  }, { OfPodman })
	function command.root(value) return made({ "--root", words.text(value) }, {  }) end
	--: is_function(command.root, { String }, { OfPodman })
	function command.runroot(value) return made({ "--runroot", words.text(value) }, {  }) end
	--: is_function(command.runroot, { String }, { OfPodman })
	function command.runtime(value) return made({ "--runtime", words.text(value) }, {  }) end
	--: is_function(command.runtime, { String }, { OfPodman })
	function command.runtime_flag(value) return made({ "--runtime-flag", words.text(value) }, {  }) end
	--: is_function(command.runtime_flag, { String }, { OfPodman })
	function command.ssh(value) return made({ "--ssh", words.text(value) }, {  }) end
	--: is_function(command.ssh, { String }, { OfPodman })
	function command.storage_driver(value) return made({ "--storage-driver", words.text(value) }, {  }) end
	--: is_function(command.storage_driver, { String }, { OfPodman })
	function command.storage_opt(value) return made({ "--storage-opt", words.text(value) }, {  }) end
	--: is_function(command.storage_opt, { String }, { OfPodman })
	function command.syslog() return made({ "--syslog" }, {}) end
	--: is_function(command.syslog, {  }, { OfPodman })
	function command.tls_ca(value) return made({ "--tls-ca", words.text(value) }, {  }) end
	--: is_function(command.tls_ca, { String }, { OfPodman })
	function command.tls_cert(value) return made({ "--tls-cert", words.text(value) }, {  }) end
	--: is_function(command.tls_cert, { String }, { OfPodman })
	function command.tls_details(value) return made({ "--tls-details", words.text(value) }, {  }) end
	--: is_function(command.tls_details, { String }, { OfPodman })
	function command.tls_key(value) return made({ "--tls-key", words.text(value) }, {  }) end
	--: is_function(command.tls_key, { String }, { OfPodman })
	function command.tmpdir(value) return made({ "--tmpdir", words.text(value) }, {  }) end
	--: is_function(command.tmpdir, { String }, { OfPodman })
	function command.transient_store() return made({ "--transient-store" }, {}) end
	--: is_function(command.transient_store, {  }, { OfPodman })
	function command.url(value) return made({ "--url", words.text(value) }, {  }) end
	--: is_function(command.url, { String }, { OfPodman })
	function command.version() return made({ "--version" }, {}) end
	--: is_function(command.version, {  }, { OfPodman })
	function command.volumepath(value) return made({ "--volumepath", words.text(value) }, {  }) end
	--: is_function(command.volumepath, { String }, { OfPodman })
	M.itself = command
end

--: OfPodmanInspect = { is = "podman inspect", words = List(String), places = List(Place) }
--: extends(OfPodmanInspect, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "podman inspect", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfPodmanInspect })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("podman", { "inspect" }, list)
	 end
	--: is_function(command.call, { List(OfPodmanInspect) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfPodmanInspect })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfPodmanInspect })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfPodmanInspect })
	function command.format(value) return made({ "--format", words.text(value) }, {  }) end
	--: is_function(command.format, { String }, { OfPodmanInspect })
	function command.latest() return made({ "--latest" }, {}) end
	--: is_function(command.latest, {  }, { OfPodmanInspect })
	function command.size() return made({ "--size" }, {}) end
	--: is_function(command.size, {  }, { OfPodmanInspect })
	function command.type(value) return made({ "--type", words.text(value) }, {  }) end
	--: is_function(command.type, { String }, { OfPodmanInspect })
	M.inspect = command
end

--: OfPodmanKill = { is = "podman kill", words = List(String), places = List(Place) }
--: extends(OfPodmanKill, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "podman kill", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfPodmanKill })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("podman", { "kill" }, list)
	 end
	--: is_function(command.call, { List(OfPodmanKill) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfPodmanKill })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfPodmanKill })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfPodmanKill })
	function command.all() return made({ "--all" }, {}) end
	--: is_function(command.all, {  }, { OfPodmanKill })
	function command.cidfile(value) return made({ "--cidfile", words.text(value) }, {  }) end
	--: is_function(command.cidfile, { String }, { OfPodmanKill })
	function command.latest() return made({ "--latest" }, {}) end
	--: is_function(command.latest, {  }, { OfPodmanKill })
	function command.signal(value) return made({ "--signal", words.text(value) }, {  }) end
	--: is_function(command.signal, { String }, { OfPodmanKill })
	M.kill = command
end

--: OfPodmanPause = { is = "podman pause", words = List(String), places = List(Place) }
--: extends(OfPodmanPause, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "podman pause", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfPodmanPause })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("podman", { "pause" }, list)
	 end
	--: is_function(command.call, { List(OfPodmanPause) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfPodmanPause })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfPodmanPause })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfPodmanPause })
	function command.all() return made({ "--all" }, {}) end
	--: is_function(command.all, {  }, { OfPodmanPause })
	function command.cidfile(value) return made({ "--cidfile", words.text(value) }, {  }) end
	--: is_function(command.cidfile, { String }, { OfPodmanPause })
	function command.filter(value) return made({ "--filter", words.text(value) }, {  }) end
	--: is_function(command.filter, { String }, { OfPodmanPause })
	function command.latest() return made({ "--latest" }, {}) end
	--: is_function(command.latest, {  }, { OfPodmanPause })
	M.pause = command
end

--: OfPodmanPs = { is = "podman ps", words = List(String), places = List(Place) }
--: extends(OfPodmanPs, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "podman ps", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfPodmanPs })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("podman", { "ps" }, list)
	 end
	--: is_function(command.call, { List(OfPodmanPs) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfPodmanPs })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfPodmanPs })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfPodmanPs })
	function command.all() return made({ "--all" }, {}) end
	--: is_function(command.all, {  }, { OfPodmanPs })
	function command.external() return made({ "--external" }, {}) end
	--: is_function(command.external, {  }, { OfPodmanPs })
	function command.filter(value) return made({ "--filter", words.text(value) }, {  }) end
	--: is_function(command.filter, { String }, { OfPodmanPs })
	function command.format(value) return made({ "--format", words.text(value) }, {  }) end
	--: is_function(command.format, { String }, { OfPodmanPs })
	function command.last(value) return made({ "--last", words.number(value) }, {  }) end
	--: is_function(command.last, { Number }, { OfPodmanPs })
	function command.latest() return made({ "--latest" }, {}) end
	--: is_function(command.latest, {  }, { OfPodmanPs })
	function command.no_trunc() return made({ "--no-trunc" }, {}) end
	--: is_function(command.no_trunc, {  }, { OfPodmanPs })
	function command.noheading() return made({ "--noheading" }, {}) end
	--: is_function(command.noheading, {  }, { OfPodmanPs })
	function command.ns() return made({ "--ns" }, {}) end
	--: is_function(command.ns, {  }, { OfPodmanPs })
	function command.pod() return made({ "--pod" }, {}) end
	--: is_function(command.pod, {  }, { OfPodmanPs })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfPodmanPs })
	function command.size() return made({ "--size" }, {}) end
	--: is_function(command.size, {  }, { OfPodmanPs })
	function command.sort(value) return made({ "--sort", words.text(value) }, {  }) end
	--: is_function(command.sort, { String }, { OfPodmanPs })
	function command.sync() return made({ "--sync" }, {}) end
	--: is_function(command.sync, {  }, { OfPodmanPs })
	function command.watch(value) return made({ "--watch", words.number(value) }, {  }) end
	--: is_function(command.watch, { Number }, { OfPodmanPs })
	M.ps = command
end

--: OfPodmanStats = { is = "podman stats", words = List(String), places = List(Place) }
--: extends(OfPodmanStats, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "podman stats", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfPodmanStats })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("podman", { "stats" }, list)
	 end
	--: is_function(command.call, { List(OfPodmanStats) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfPodmanStats })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfPodmanStats })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfPodmanStats })
	function command.all() return made({ "--all" }, {}) end
	--: is_function(command.all, {  }, { OfPodmanStats })
	function command.format(value) return made({ "--format", words.text(value) }, {  }) end
	--: is_function(command.format, { String }, { OfPodmanStats })
	function command.interval(value) return made({ "--interval", words.number(value) }, {  }) end
	--: is_function(command.interval, { Number }, { OfPodmanStats })
	function command.latest() return made({ "--latest" }, {}) end
	--: is_function(command.latest, {  }, { OfPodmanStats })
	function command.no_reset() return made({ "--no-reset" }, {}) end
	--: is_function(command.no_reset, {  }, { OfPodmanStats })
	function command.no_stream() return made({ "--no-stream" }, {}) end
	--: is_function(command.no_stream, {  }, { OfPodmanStats })
	function command.no_trunc() return made({ "--no-trunc" }, {}) end
	--: is_function(command.no_trunc, {  }, { OfPodmanStats })
	M.stats = command
end

--: OfPodmanStop = { is = "podman stop", words = List(String), places = List(Place) }
--: extends(OfPodmanStop, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "podman stop", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfPodmanStop })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("podman", { "stop" }, list)
	 end
	--: is_function(command.call, { List(OfPodmanStop) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfPodmanStop })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfPodmanStop })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfPodmanStop })
	function command.all() return made({ "--all" }, {}) end
	--: is_function(command.all, {  }, { OfPodmanStop })
	function command.cidfile(value) return made({ "--cidfile", words.text(value) }, {  }) end
	--: is_function(command.cidfile, { String }, { OfPodmanStop })
	function command.filter(value) return made({ "--filter", words.text(value) }, {  }) end
	--: is_function(command.filter, { String }, { OfPodmanStop })
	function command.ignore() return made({ "--ignore" }, {}) end
	--: is_function(command.ignore, {  }, { OfPodmanStop })
	function command.latest() return made({ "--latest" }, {}) end
	--: is_function(command.latest, {  }, { OfPodmanStop })
	function command.time(value) return made({ "--time", words.number(value) }, {  }) end
	--: is_function(command.time, { Number }, { OfPodmanStop })
	M.stop = command
end

--: OfPodmanUnpause = { is = "podman unpause", words = List(String), places = List(Place) }
--: extends(OfPodmanUnpause, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "podman unpause", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfPodmanUnpause })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("podman", { "unpause" }, list)
	 end
	--: is_function(command.call, { List(OfPodmanUnpause) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfPodmanUnpause })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfPodmanUnpause })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfPodmanUnpause })
	function command.all() return made({ "--all" }, {}) end
	--: is_function(command.all, {  }, { OfPodmanUnpause })
	function command.cidfile(value) return made({ "--cidfile", words.text(value) }, {  }) end
	--: is_function(command.cidfile, { String }, { OfPodmanUnpause })
	function command.filter(value) return made({ "--filter", words.text(value) }, {  }) end
	--: is_function(command.filter, { String }, { OfPodmanUnpause })
	function command.latest() return made({ "--latest" }, {}) end
	--: is_function(command.latest, {  }, { OfPodmanUnpause })
	M.unpause = command
end

return M
