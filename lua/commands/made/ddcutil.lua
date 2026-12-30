-- Made by lua/commands/from_manuals/write_lua.lua from ddcutil.help. Change that or its sources, not this.
local words = require("commands.argument_list")
local places = require("commands.path_capabilities")

--: local Place = places.PathCapability
--: local Call = words.Call
local M = {}

--: OfDdcutil = { is = "ddcutil", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfDdcutil, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfDdcutil)
		return { is = "ddcutil", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfDdcutil))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("ddcutil", {  }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfDdcutil)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfDdcutil)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfDdcutil)
		return made({ words.checked_text(value) }, {})
	end
	function command.help()
		--: returns(OfDdcutil)
		return made({ "--help" }, {})
	end
	function command.verbose()
		--: returns(OfDdcutil)
		return made({ "--verbose" }, {})
	end
	function command.terse()
		--: returns(OfDdcutil)
		return made({ "--terse" }, {})
	end
	function command.brief()
		--: returns(OfDdcutil)
		return made({ "--brief" }, {})
	end
	function command.settings()
		--: returns(OfDdcutil)
		return made({ "--settings" }, {})
	end
	function command.version()
		--: returns(OfDdcutil)
		return made({ "--version" }, {})
	end
	function command.noconfig()
		--: returns(OfDdcutil)
		return made({ "--noconfig" }, {})
	end
	function command.display(value)
		--: is(value, Number)
		--: returns(OfDdcutil)
		return made({ "--display=" .. words.text_from_number(value) }, {  })
	end
	function command.dis(value)
		--: is(value, Number)
		--: returns(OfDdcutil)
		return made({ "--dis=" .. words.text_from_number(value) }, {  })
	end
	function command.bus(value)
		--: is(value, String)
		--: returns(OfDdcutil)
		return made({ "--bus=" .. words.checked_text(value) }, {  })
	end
	function command.hiddev(value)
		--: is(value, Number)
		--: returns(OfDdcutil)
		return made({ "--hiddev=" .. words.text_from_number(value) }, {  })
	end
	function command.usb(value)
		--: is(value, String)
		--: returns(OfDdcutil)
		return made({ "--usb=" .. words.checked_text(value) }, {  })
	end
	function command.mfg(value)
		--: is(value, String)
		--: returns(OfDdcutil)
		return made({ "--mfg=" .. words.checked_text(value) }, {  })
	end
	function command.model(value)
		--: is(value, String)
		--: returns(OfDdcutil)
		return made({ "--model=" .. words.checked_text(value) }, {  })
	end
	function command.sn(value)
		--: is(value, Number)
		--: returns(OfDdcutil)
		return made({ "--sn=" .. words.text_from_number(value) }, {  })
	end
	function command.edid(value)
		--: is(value, String)
		--: returns(OfDdcutil)
		return made({ "--edid=" .. words.checked_text(value) }, {  })
	end
	function command.show_unsupported()
		--: returns(OfDdcutil)
		return made({ "--show-unsupported" }, {})
	end
	function command.no_table()
		--: returns(OfDdcutil)
		return made({ "--no-table" }, {})
	end
	function command.show_table()
		--: returns(OfDdcutil)
		return made({ "--show-table" }, {})
	end
	function command.rw()
		--: returns(OfDdcutil)
		return made({ "--rw" }, {})
	end
	function command.ro()
		--: returns(OfDdcutil)
		return made({ "--ro" }, {})
	end
	function command.wo()
		--: returns(OfDdcutil)
		return made({ "--wo" }, {})
	end
	function command.skip_ddc_checks()
		--: returns(OfDdcutil)
		return made({ "--skip-ddc-checks" }, {})
	end
	function command.ddcdata()
		--: returns(OfDdcutil)
		return made({ "--ddcdata" }, {})
	end
	function command.stats(value)
		--: is(value, String)
		--: returns(OfDdcutil)
		return made({ "--stats=" .. words.checked_text(value) }, {  })
	end
	function command.vstats(value)
		--: is(value, String)
		--: returns(OfDdcutil)
		return made({ "--vstats=" .. words.checked_text(value) }, {  })
	end
	function command.istats(value)
		--: is(value, String)
		--: returns(OfDdcutil)
		return made({ "--istats=" .. words.checked_text(value) }, {  })
	end
	function command.syslog(value)
		--: is(value, String)
		--: returns(OfDdcutil)
		return made({ "--syslog=" .. words.checked_text(value) }, {  })
	end
	function command.enable_capabilities_cache()
		--: returns(OfDdcutil)
		return made({ "--enable-capabilities-cache" }, {})
	end
	function command.disable_capabilities_cache()
		--: returns(OfDdcutil)
		return made({ "--disable-capabilities-cache" }, {})
	end
	function command.sleep_multiplier(value)
		--: is(value, Number)
		--: returns(OfDdcutil)
		return made({ "--sleep-multiplier=" .. words.text_from_number(value) }, {  })
	end
	function command.enable_dynamic_sleep()
		--: returns(OfDdcutil)
		return made({ "--enable-dynamic-sleep" }, {})
	end
	function command.disable_dynamic_sleep()
		--: returns(OfDdcutil)
		return made({ "--disable-dynamic-sleep" }, {})
	end
	function command.min_dynamic_multiplier(value)
		--: is(value, Number)
		--: returns(OfDdcutil)
		return made({ "--min-dynamic-multiplier=" .. words.text_from_number(value) }, {  })
	end
	function command.max_setvcp_and_verify_tries(value)
		--: is(value, Number)
		--: returns(OfDdcutil)
		return made({ "--max-setvcp-and-verify-tries=" .. words.text_from_number(value) }, {  })
	end
	function command.discard_cache(value)
		--: is(value, String)
		--: returns(OfDdcutil)
		return made({ "--discard-cache=" .. words.checked_text(value) }, {  })
	end
	function command.discard_capabilities_cache()
		--: returns(OfDdcutil)
		return made({ "--discard-capabilities-cache" }, {})
	end
	function command.discard_dynamic_sleep_cache()
		--: returns(OfDdcutil)
		return made({ "--discard-dynamic-sleep-cache" }, {})
	end
	function command.maxtries(value)
		--: is(value, String)
		--: returns(OfDdcutil)
		return made({ "--maxtries=" .. words.checked_text(value) }, {  })
	end
	function command.verify()
		--: returns(OfDdcutil)
		return made({ "--verify" }, {})
	end
	function command.noverify()
		--: returns(OfDdcutil)
		return made({ "--noverify" }, {})
	end
	function command.mccs(value)
		--: is(value, String)
		--: returns(OfDdcutil)
		return made({ "--mccs=" .. words.checked_text(value) }, {  })
	end
	function command.enable_udf()
		--: returns(OfDdcutil)
		return made({ "--enable-udf" }, {})
	end
	function command.disable_udf()
		--: returns(OfDdcutil)
		return made({ "--disable-udf" }, {})
	end
	function command.enable_cross_instance_locks()
		--: returns(OfDdcutil)
		return made({ "--enable-cross-instance-locks" }, {})
	end
	function command.disable_cross_instance_locks()
		--: returns(OfDdcutil)
		return made({ "--disable-cross-instance-locks" }, {})
	end
	function command.enable_flock()
		--: returns(OfDdcutil)
		return made({ "--enable-flock" }, {})
	end
	function command.disable_flock()
		--: returns(OfDdcutil)
		return made({ "--disable-flock" }, {})
	end
	function command.enable_try_get_edid_from_sysfs()
		--: returns(OfDdcutil)
		return made({ "--enable-try-get-edid-from-sysfs" }, {})
	end
	function command.disable_try_get_edid_from_sysfs()
		--: returns(OfDdcutil)
		return made({ "--disable-try-get-edid-from-sysfs" }, {})
	end
	function command.disable_watch_displays()
		--: returns(OfDdcutil)
		return made({ "--disable-watch-displays" }, {})
	end
	function command.enable_usb()
		--: returns(OfDdcutil)
		return made({ "--enable-usb" }, {})
	end
	function command.disable_usb()
		--: returns(OfDdcutil)
		return made({ "--disable-usb" }, {})
	end
	function command.ignore_usb_vid_pid(value)
		--: is(value, String)
		--: returns(OfDdcutil)
		return made({ "--ignore-usb-vid-pid=" .. words.checked_text(value) }, {  })
	end
	function command.ignore_hiddev(value)
		--: is(value, Number)
		--: returns(OfDdcutil)
		return made({ "--ignore-hiddev=" .. words.text_from_number(value) }, {  })
	end
	function command.ignore_bus(value)
		--: is(value, Number)
		--: returns(OfDdcutil)
		return made({ "--ignore-bus=" .. words.text_from_number(value) }, {  })
	end
	function command.ignore_mmid(value)
		--: is(value, String)
		--: returns(OfDdcutil)
		return made({ "--ignore-mmid=" .. words.checked_text(value) }, {  })
	end
	function command.force_slave_address()
		--: returns(OfDdcutil)
		return made({ "--force-slave-address" }, {})
	end
	function command.use_file_io()
		--: returns(OfDdcutil)
		return made({ "--use-file-io" }, {})
	end
	function command.edid_read_size(value)
		--: is(value, String)
		--: returns(OfDdcutil)
		return made({ "--edid-read-size=" .. words.checked_text(value) }, {  })
	end
	function command.i2c_source_addr(value)
		--: is(value, String)
		--: returns(OfDdcutil)
		return made({ "--i2c-source-addr=" .. words.checked_text(value) }, {  })
	end
	function command.permit_unknown_feature()
		--: returns(OfDdcutil)
		return made({ "--permit-unknown-feature" }, {})
	end
	function command.hh()
		--: returns(OfDdcutil)
		return made({ "--hh" }, {})
	end
	function command.enable_traced_function_stack()
		--: returns(OfDdcutil)
		return made({ "--enable-traced-function-stack" }, {})
	end
	function command.disable_traced_function_stack()
		--: returns(OfDdcutil)
		return made({ "--disable-traced-function-stack" }, {})
	end
	M.itself = command
end

--: OfDdcutilGetvcp = { is = "ddcutil getvcp", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfDdcutilGetvcp, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfDdcutilGetvcp)
		return { is = "ddcutil getvcp", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfDdcutilGetvcp))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("ddcutil", { "getvcp" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfDdcutilGetvcp)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfDdcutilGetvcp)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfDdcutilGetvcp)
		return made({ words.checked_text(value) }, {})
	end
	M.getvcp = command
end

--: OfDdcutilLoadvcp = { is = "ddcutil loadvcp", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfDdcutilLoadvcp, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfDdcutilLoadvcp)
		return { is = "ddcutil loadvcp", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfDdcutilLoadvcp))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("ddcutil", { "loadvcp" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfDdcutilLoadvcp)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfDdcutilLoadvcp)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfDdcutilLoadvcp)
		return made({ words.checked_text(value) }, {})
	end
	M.loadvcp = command
end

return M
