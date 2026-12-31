-- Made by lua/commands/from_manuals/write_lua.lua from systemd-analyze.1. Change that or its sources, not this.
local words = require("commands.argument_list")
local places = require("commands.path_capabilities")

--: local Place = places.PathCapability
--: local Call = words.Call
local M = {}

--: OfSystemdAnalyze = { is = "systemd-analyze", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfSystemdAnalyze, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfSystemdAnalyze)
		return { is = "systemd-analyze", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfSystemdAnalyze))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("systemd-analyze", {  }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfSystemdAnalyze)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfSystemdAnalyze)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfSystemdAnalyze)
		return made({ words.checked_text(value) }, {})
	end
	function command.m()
		--: returns(OfSystemdAnalyze)
		return made({ "-m" }, {})
	end
	function command.mask()
		--: returns(OfSystemdAnalyze)
		return made({ "--mask" }, {})
	end
	function command.system()
		--: returns(OfSystemdAnalyze)
		return made({ "--system" }, {})
	end
	function command.user()
		--: returns(OfSystemdAnalyze)
		return made({ "--user" }, {})
	end
	function command.global()
		--: returns(OfSystemdAnalyze)
		return made({ "--global" }, {})
	end
	function command.order()
		--: returns(OfSystemdAnalyze)
		return made({ "--order" }, {})
	end
	function command.require()
		--: returns(OfSystemdAnalyze)
		return made({ "--require" }, {})
	end
	function command.from_pattern(value)
		--: is(value, String)
		--: returns(OfSystemdAnalyze)
		return made({ "--from-pattern=" .. words.checked_text(value) }, {  })
	end
	function command.to_pattern(value)
		--: is(value, String)
		--: returns(OfSystemdAnalyze)
		return made({ "--to-pattern=" .. words.checked_text(value) }, {  })
	end
	function command.fuzz(value)
		--: is(value, String)
		--: returns(OfSystemdAnalyze)
		return made({ "--fuzz=" .. words.checked_text(value) }, {  })
	end
	function command.man(value)
		--: is(value, String)
		--: returns(OfSystemdAnalyze)
		return made({ "--man=" .. words.checked_text(value) }, {  })
	end
	function command.generators()
		--: returns(OfSystemdAnalyze)
		return made({ "--generators" }, {})
	end
	function command.instance(value)
		--: is(value, String)
		--: returns(OfSystemdAnalyze)
		return made({ "--instance=" .. words.checked_text(value) }, {  })
	end
	function command.recursive_errors(value)
		--: is(value, String)
		--: returns(OfSystemdAnalyze)
		return made({ "--recursive-errors=" .. words.checked_text(value) }, {  })
	end
	function command.root(value)
		--: is(value, Place)
		--: returns(OfSystemdAnalyze)
		return made({ "--root=" .. value.path }, { value })
	end
	function command.image(value)
		--: is(value, Place)
		--: returns(OfSystemdAnalyze)
		return made({ "--image=" .. value.path }, { value })
	end
	function command.image_policy(value)
		--: is(value, String)
		--: returns(OfSystemdAnalyze)
		return made({ "--image-policy=" .. words.checked_text(value) }, {  })
	end
	function command.offline(value)
		--: is(value, String)
		--: returns(OfSystemdAnalyze)
		return made({ "--offline=" .. words.checked_text(value) }, {  })
	end
	function command.profile(value)
		--: is(value, Place)
		--: returns(OfSystemdAnalyze)
		return made({ "--profile=" .. value.path }, { value })
	end
	function command.threshold(value)
		--: is(value, Number)
		--: returns(OfSystemdAnalyze)
		return made({ "--threshold=" .. words.text_from_number(value) }, {  })
	end
	function command.security_policy(value)
		--: is(value, Place)
		--: returns(OfSystemdAnalyze)
		return made({ "--security-policy=" .. value.path }, { value })
	end
	function command.json(value)
		--: is(value, String)
		--: returns(OfSystemdAnalyze)
		return made({ "--json=" .. words.checked_text(value) }, {  })
	end
	function command.iterations(value)
		--: is(value, Number)
		--: returns(OfSystemdAnalyze)
		return made({ "--iterations=" .. words.text_from_number(value) }, {  })
	end
	function command.base_time(value)
		--: is(value, String)
		--: returns(OfSystemdAnalyze)
		return made({ "--base-time=" .. words.checked_text(value) }, {  })
	end
	function command.unit(value)
		--: is(value, String)
		--: returns(OfSystemdAnalyze)
		return made({ "--unit=" .. words.checked_text(value) }, {  })
	end
	function command.table()
		--: returns(OfSystemdAnalyze)
		return made({ "--table" }, {})
	end
	function command.no_legend()
		--: returns(OfSystemdAnalyze)
		return made({ "--no-legend" }, {})
	end
	function command.host(value)
		--: is(value, String)
		--: returns(OfSystemdAnalyze)
		return made({ "--host=" .. words.checked_text(value) }, {  })
	end
	function command.machine(value)
		--: is(value, String)
		--: returns(OfSystemdAnalyze)
		return made({ "--machine=" .. words.checked_text(value) }, {  })
	end
	function command.quiet()
		--: returns(OfSystemdAnalyze)
		return made({ "--quiet" }, {})
	end
	function command.tldr()
		--: returns(OfSystemdAnalyze)
		return made({ "--tldr" }, {})
	end
	function command.scale_svg(value)
		--: is(value, String)
		--: returns(OfSystemdAnalyze)
		return made({ "--scale-svg=" .. words.checked_text(value) }, {  })
	end
	function command.detailed()
		--: returns(OfSystemdAnalyze)
		return made({ "--detailed" }, {})
	end
	function command.drm_device(value)
		--: is(value, Place)
		--: returns(OfSystemdAnalyze)
		return made({ "--drm-device=" .. value.path }, { value })
	end
	function command.debugger(value)
		--: is(value, String)
		--: returns(OfSystemdAnalyze)
		return made({ "--debugger=" .. words.checked_text(value) }, {  })
	end
	function command.debugger_arguments(value)
		--: is(value, String)
		--: returns(OfSystemdAnalyze)
		return made({ "--debugger-arguments=" .. words.checked_text(value) }, {  })
	end
	function command.help()
		--: returns(OfSystemdAnalyze)
		return made({ "--help" }, {})
	end
	function command.version()
		--: returns(OfSystemdAnalyze)
		return made({ "--version" }, {})
	end
	function command.no_pager()
		--: returns(OfSystemdAnalyze)
		return made({ "--no-pager" }, {})
	end
	M.itself = command
end

return M
