-- Made by lua/commands/from_manuals/typed.lua from ddcutil.help. Change that or its sources, not this.
local words = require("commands.words")
local places = require("commands.places")

--: local Place = places.Place
--: local Call = words.Call
local M = {}

--: OfDdcutil = { is = "ddcutil", words = List(String), places = List(Place) }
--: extends(OfDdcutil, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "ddcutil", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfDdcutil })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("ddcutil", {  }, list)
	 end
	--: is_function(command.call, { List(OfDdcutil) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfDdcutil })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfDdcutil })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfDdcutil })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfDdcutil })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfDdcutil })
	function command.terse() return made({ "--terse" }, {}) end
	--: is_function(command.terse, {  }, { OfDdcutil })
	function command.brief() return made({ "--brief" }, {}) end
	--: is_function(command.brief, {  }, { OfDdcutil })
	function command.settings() return made({ "--settings" }, {}) end
	--: is_function(command.settings, {  }, { OfDdcutil })
	function command.version() return made({ "--version" }, {}) end
	--: is_function(command.version, {  }, { OfDdcutil })
	function command.noconfig() return made({ "--noconfig" }, {}) end
	--: is_function(command.noconfig, {  }, { OfDdcutil })
	function command.display(value) return made({ "--display=" .. words.number(value) }, {  }) end
	--: is_function(command.display, { Number }, { OfDdcutil })
	function command.dis(value) return made({ "--dis=" .. words.number(value) }, {  }) end
	--: is_function(command.dis, { Number }, { OfDdcutil })
	function command.bus(value) return made({ "--bus=" .. words.text(value) }, {  }) end
	--: is_function(command.bus, { String }, { OfDdcutil })
	function command.hiddev(value) return made({ "--hiddev=" .. words.number(value) }, {  }) end
	--: is_function(command.hiddev, { Number }, { OfDdcutil })
	function command.usb(value) return made({ "--usb=" .. words.text(value) }, {  }) end
	--: is_function(command.usb, { String }, { OfDdcutil })
	function command.mfg(value) return made({ "--mfg=" .. words.text(value) }, {  }) end
	--: is_function(command.mfg, { String }, { OfDdcutil })
	function command.model(value) return made({ "--model=" .. words.text(value) }, {  }) end
	--: is_function(command.model, { String }, { OfDdcutil })
	function command.sn(value) return made({ "--sn=" .. words.number(value) }, {  }) end
	--: is_function(command.sn, { Number }, { OfDdcutil })
	function command.edid(value) return made({ "--edid=" .. words.text(value) }, {  }) end
	--: is_function(command.edid, { String }, { OfDdcutil })
	function command.show_unsupported() return made({ "--show-unsupported" }, {}) end
	--: is_function(command.show_unsupported, {  }, { OfDdcutil })
	function command.no_table() return made({ "--no-table" }, {}) end
	--: is_function(command.no_table, {  }, { OfDdcutil })
	function command.show_table() return made({ "--show-table" }, {}) end
	--: is_function(command.show_table, {  }, { OfDdcutil })
	function command.rw() return made({ "--rw" }, {}) end
	--: is_function(command.rw, {  }, { OfDdcutil })
	function command.ro() return made({ "--ro" }, {}) end
	--: is_function(command.ro, {  }, { OfDdcutil })
	function command.wo() return made({ "--wo" }, {}) end
	--: is_function(command.wo, {  }, { OfDdcutil })
	function command.skip_ddc_checks() return made({ "--skip-ddc-checks" }, {}) end
	--: is_function(command.skip_ddc_checks, {  }, { OfDdcutil })
	function command.ddcdata() return made({ "--ddcdata" }, {}) end
	--: is_function(command.ddcdata, {  }, { OfDdcutil })
	function command.stats(value) return made({ "--stats=" .. words.text(value) }, {  }) end
	--: is_function(command.stats, { String }, { OfDdcutil })
	function command.vstats(value) return made({ "--vstats=" .. words.text(value) }, {  }) end
	--: is_function(command.vstats, { String }, { OfDdcutil })
	function command.istats(value) return made({ "--istats=" .. words.text(value) }, {  }) end
	--: is_function(command.istats, { String }, { OfDdcutil })
	function command.syslog(value) return made({ "--syslog=" .. words.text(value) }, {  }) end
	--: is_function(command.syslog, { String }, { OfDdcutil })
	function command.enable_capabilities_cache() return made({ "--enable-capabilities-cache" }, {}) end
	--: is_function(command.enable_capabilities_cache, {  }, { OfDdcutil })
	function command.disable_capabilities_cache() return made({ "--disable-capabilities-cache" }, {}) end
	--: is_function(command.disable_capabilities_cache, {  }, { OfDdcutil })
	function command.sleep_multiplier(value) return made({ "--sleep-multiplier=" .. words.number(value) }, {  }) end
	--: is_function(command.sleep_multiplier, { Number }, { OfDdcutil })
	function command.enable_dynamic_sleep() return made({ "--enable-dynamic-sleep" }, {}) end
	--: is_function(command.enable_dynamic_sleep, {  }, { OfDdcutil })
	function command.disable_dynamic_sleep() return made({ "--disable-dynamic-sleep" }, {}) end
	--: is_function(command.disable_dynamic_sleep, {  }, { OfDdcutil })
	function command.min_dynamic_multiplier(value) return made({ "--min-dynamic-multiplier=" .. words.number(value) }, {  }) end
	--: is_function(command.min_dynamic_multiplier, { Number }, { OfDdcutil })
	function command.max_setvcp_and_verify_tries(value) return made({ "--max-setvcp-and-verify-tries=" .. words.number(value) }, {  }) end
	--: is_function(command.max_setvcp_and_verify_tries, { Number }, { OfDdcutil })
	function command.discard_cache(value) return made({ "--discard-cache=" .. words.text(value) }, {  }) end
	--: is_function(command.discard_cache, { String }, { OfDdcutil })
	function command.discard_capabilities_cache() return made({ "--discard-capabilities-cache" }, {}) end
	--: is_function(command.discard_capabilities_cache, {  }, { OfDdcutil })
	function command.discard_dynamic_sleep_cache() return made({ "--discard-dynamic-sleep-cache" }, {}) end
	--: is_function(command.discard_dynamic_sleep_cache, {  }, { OfDdcutil })
	function command.maxtries(value) return made({ "--maxtries=" .. words.text(value) }, {  }) end
	--: is_function(command.maxtries, { String }, { OfDdcutil })
	function command.verify() return made({ "--verify" }, {}) end
	--: is_function(command.verify, {  }, { OfDdcutil })
	function command.noverify() return made({ "--noverify" }, {}) end
	--: is_function(command.noverify, {  }, { OfDdcutil })
	function command.mccs(value) return made({ "--mccs=" .. words.text(value) }, {  }) end
	--: is_function(command.mccs, { String }, { OfDdcutil })
	function command.enable_udf() return made({ "--enable-udf" }, {}) end
	--: is_function(command.enable_udf, {  }, { OfDdcutil })
	function command.disable_udf() return made({ "--disable-udf" }, {}) end
	--: is_function(command.disable_udf, {  }, { OfDdcutil })
	function command.enable_cross_instance_locks() return made({ "--enable-cross-instance-locks" }, {}) end
	--: is_function(command.enable_cross_instance_locks, {  }, { OfDdcutil })
	function command.disable_cross_instance_locks() return made({ "--disable-cross-instance-locks" }, {}) end
	--: is_function(command.disable_cross_instance_locks, {  }, { OfDdcutil })
	function command.enable_flock() return made({ "--enable-flock" }, {}) end
	--: is_function(command.enable_flock, {  }, { OfDdcutil })
	function command.disable_flock() return made({ "--disable-flock" }, {}) end
	--: is_function(command.disable_flock, {  }, { OfDdcutil })
	function command.enable_try_get_edid_from_sysfs() return made({ "--enable-try-get-edid-from-sysfs" }, {}) end
	--: is_function(command.enable_try_get_edid_from_sysfs, {  }, { OfDdcutil })
	function command.disable_try_get_edid_from_sysfs() return made({ "--disable-try-get-edid-from-sysfs" }, {}) end
	--: is_function(command.disable_try_get_edid_from_sysfs, {  }, { OfDdcutil })
	function command.disable_watch_displays() return made({ "--disable-watch-displays" }, {}) end
	--: is_function(command.disable_watch_displays, {  }, { OfDdcutil })
	function command.enable_usb() return made({ "--enable-usb" }, {}) end
	--: is_function(command.enable_usb, {  }, { OfDdcutil })
	function command.disable_usb() return made({ "--disable-usb" }, {}) end
	--: is_function(command.disable_usb, {  }, { OfDdcutil })
	function command.ignore_usb_vid_pid(value) return made({ "--ignore-usb-vid-pid=" .. words.text(value) }, {  }) end
	--: is_function(command.ignore_usb_vid_pid, { String }, { OfDdcutil })
	function command.ignore_hiddev(value) return made({ "--ignore-hiddev=" .. words.number(value) }, {  }) end
	--: is_function(command.ignore_hiddev, { Number }, { OfDdcutil })
	function command.ignore_bus(value) return made({ "--ignore-bus=" .. words.number(value) }, {  }) end
	--: is_function(command.ignore_bus, { Number }, { OfDdcutil })
	function command.ignore_mmid(value) return made({ "--ignore-mmid=" .. words.text(value) }, {  }) end
	--: is_function(command.ignore_mmid, { String }, { OfDdcutil })
	function command.force_slave_address() return made({ "--force-slave-address" }, {}) end
	--: is_function(command.force_slave_address, {  }, { OfDdcutil })
	function command.use_file_io() return made({ "--use-file-io" }, {}) end
	--: is_function(command.use_file_io, {  }, { OfDdcutil })
	function command.edid_read_size(value) return made({ "--edid-read-size=" .. words.text(value) }, {  }) end
	--: is_function(command.edid_read_size, { String }, { OfDdcutil })
	function command.i2c_source_addr(value) return made({ "--i2c-source-addr=" .. words.text(value) }, {  }) end
	--: is_function(command.i2c_source_addr, { String }, { OfDdcutil })
	function command.permit_unknown_feature() return made({ "--permit-unknown-feature" }, {}) end
	--: is_function(command.permit_unknown_feature, {  }, { OfDdcutil })
	function command.hh() return made({ "--hh" }, {}) end
	--: is_function(command.hh, {  }, { OfDdcutil })
	function command.enable_traced_function_stack() return made({ "--enable-traced-function-stack" }, {}) end
	--: is_function(command.enable_traced_function_stack, {  }, { OfDdcutil })
	function command.disable_traced_function_stack() return made({ "--disable-traced-function-stack" }, {}) end
	--: is_function(command.disable_traced_function_stack, {  }, { OfDdcutil })
	M.itself = command
end

--: OfDdcutilGetvcp = { is = "ddcutil getvcp", words = List(String), places = List(Place) }
--: extends(OfDdcutilGetvcp, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "ddcutil getvcp", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfDdcutilGetvcp })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("ddcutil", { "getvcp" }, list)
	 end
	--: is_function(command.call, { List(OfDdcutilGetvcp) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfDdcutilGetvcp })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfDdcutilGetvcp })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfDdcutilGetvcp })
	M.getvcp = command
end

--: OfDdcutilLoadvcp = { is = "ddcutil loadvcp", words = List(String), places = List(Place) }
--: extends(OfDdcutilLoadvcp, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "ddcutil loadvcp", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfDdcutilLoadvcp })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("ddcutil", { "loadvcp" }, list)
	 end
	--: is_function(command.call, { List(OfDdcutilLoadvcp) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfDdcutilLoadvcp })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfDdcutilLoadvcp })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfDdcutilLoadvcp })
	M.loadvcp = command
end

return M
