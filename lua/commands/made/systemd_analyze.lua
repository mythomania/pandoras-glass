-- Made by lua/commands/from_manuals/typed.lua from systemd-analyze.1. Change that or its sources, not this.
local words = require("commands.words")
local places = require("commands.places")

--: local Place = places.Place
--: local Call = words.Call
local M = {}

--: OfSystemdAnalyze = { is = "systemd-analyze", words = List(String), places = List(Place) }
--: extends(OfSystemdAnalyze, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "systemd-analyze", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfSystemdAnalyze })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("systemd-analyze", {  }, list)
	 end
	--: is_function(command.call, { List(OfSystemdAnalyze) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfSystemdAnalyze })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfSystemdAnalyze })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfSystemdAnalyze })
	function command.m() return made({ "-m" }, {}) end
	--: is_function(command.m, {  }, { OfSystemdAnalyze })
	function command.mask() return made({ "--mask" }, {}) end
	--: is_function(command.mask, {  }, { OfSystemdAnalyze })
	function command.system() return made({ "--system" }, {}) end
	--: is_function(command.system, {  }, { OfSystemdAnalyze })
	function command.user() return made({ "--user" }, {}) end
	--: is_function(command.user, {  }, { OfSystemdAnalyze })
	function command.global() return made({ "--global" }, {}) end
	--: is_function(command.global, {  }, { OfSystemdAnalyze })
	function command.order() return made({ "--order" }, {}) end
	--: is_function(command.order, {  }, { OfSystemdAnalyze })
	function command.require() return made({ "--require" }, {}) end
	--: is_function(command.require, {  }, { OfSystemdAnalyze })
	function command.from_pattern(value) return made({ "--from-pattern=" .. words.text(value) }, {  }) end
	--: is_function(command.from_pattern, { String }, { OfSystemdAnalyze })
	function command.to_pattern(value) return made({ "--to-pattern=" .. words.text(value) }, {  }) end
	--: is_function(command.to_pattern, { String }, { OfSystemdAnalyze })
	function command.fuzz(value) return made({ "--fuzz=" .. words.text(value) }, {  }) end
	--: is_function(command.fuzz, { String }, { OfSystemdAnalyze })
	function command.man(value) return made({ "--man=" .. words.text(value) }, {  }) end
	--: is_function(command.man, { String }, { OfSystemdAnalyze })
	function command.generators() return made({ "--generators" }, {}) end
	--: is_function(command.generators, {  }, { OfSystemdAnalyze })
	function command.instance(value) return made({ "--instance=" .. words.text(value) }, {  }) end
	--: is_function(command.instance, { String }, { OfSystemdAnalyze })
	function command.recursive_errors(value) return made({ "--recursive-errors=" .. words.text(value) }, {  }) end
	--: is_function(command.recursive_errors, { String }, { OfSystemdAnalyze })
	function command.root(value) return made({ "--root=" .. value.path }, { value }) end
	--: is_function(command.root, { Place }, { OfSystemdAnalyze })
	function command.image(value) return made({ "--image=" .. value.path }, { value }) end
	--: is_function(command.image, { Place }, { OfSystemdAnalyze })
	function command.image_policy(value) return made({ "--image-policy=" .. words.text(value) }, {  }) end
	--: is_function(command.image_policy, { String }, { OfSystemdAnalyze })
	function command.offline(value) return made({ "--offline=" .. words.text(value) }, {  }) end
	--: is_function(command.offline, { String }, { OfSystemdAnalyze })
	function command.profile(value) return made({ "--profile=" .. value.path }, { value }) end
	--: is_function(command.profile, { Place }, { OfSystemdAnalyze })
	function command.threshold(value) return made({ "--threshold=" .. words.number(value) }, {  }) end
	--: is_function(command.threshold, { Number }, { OfSystemdAnalyze })
	function command.security_policy(value) return made({ "--security-policy=" .. value.path }, { value }) end
	--: is_function(command.security_policy, { Place }, { OfSystemdAnalyze })
	function command.json(value) return made({ "--json=" .. words.text(value) }, {  }) end
	--: is_function(command.json, { String }, { OfSystemdAnalyze })
	function command.iterations(value) return made({ "--iterations=" .. words.number(value) }, {  }) end
	--: is_function(command.iterations, { Number }, { OfSystemdAnalyze })
	function command.base_time(value) return made({ "--base-time=" .. words.text(value) }, {  }) end
	--: is_function(command.base_time, { String }, { OfSystemdAnalyze })
	function command.unit(value) return made({ "--unit=" .. words.text(value) }, {  }) end
	--: is_function(command.unit, { String }, { OfSystemdAnalyze })
	function command.table() return made({ "--table" }, {}) end
	--: is_function(command.table, {  }, { OfSystemdAnalyze })
	function command.no_legend() return made({ "--no-legend" }, {}) end
	--: is_function(command.no_legend, {  }, { OfSystemdAnalyze })
	function command.host(value) return made({ "--host=" .. words.text(value) }, {  }) end
	--: is_function(command.host, { String }, { OfSystemdAnalyze })
	function command.machine(value) return made({ "--machine=" .. words.text(value) }, {  }) end
	--: is_function(command.machine, { String }, { OfSystemdAnalyze })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfSystemdAnalyze })
	function command.tldr() return made({ "--tldr" }, {}) end
	--: is_function(command.tldr, {  }, { OfSystemdAnalyze })
	function command.scale_svg(value) return made({ "--scale-svg=" .. words.text(value) }, {  }) end
	--: is_function(command.scale_svg, { String }, { OfSystemdAnalyze })
	function command.detailed() return made({ "--detailed" }, {}) end
	--: is_function(command.detailed, {  }, { OfSystemdAnalyze })
	function command.drm_device(value) return made({ "--drm-device=" .. value.path }, { value }) end
	--: is_function(command.drm_device, { Place }, { OfSystemdAnalyze })
	function command.debugger(value) return made({ "--debugger=" .. words.text(value) }, {  }) end
	--: is_function(command.debugger, { String }, { OfSystemdAnalyze })
	function command.debugger_arguments(value) return made({ "--debugger-arguments=" .. words.text(value) }, {  }) end
	--: is_function(command.debugger_arguments, { String }, { OfSystemdAnalyze })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfSystemdAnalyze })
	function command.version() return made({ "--version" }, {}) end
	--: is_function(command.version, {  }, { OfSystemdAnalyze })
	function command.no_pager() return made({ "--no-pager" }, {}) end
	--: is_function(command.no_pager, {  }, { OfSystemdAnalyze })
	M.itself = command
end

return M
