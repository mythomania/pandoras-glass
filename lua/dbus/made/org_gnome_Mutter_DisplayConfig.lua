-- org.gnome.Mutter.DisplayConfig, made by lua/dbus/from_descriptions/write.lua from data/dbus/org.gnome.Mutter.DisplayConfig.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
local calls = require("dbus.calls")
local live = require("dbus.live")
local problems = require("dbus.problems")
local services = require("dbus.service")
local values = require("dbus.values")
local wire = require("dbus.wire")

local NAME = "org.gnome.Mutter.DisplayConfig"

--: Struct_uxiiiiiuauaDsvE = { item1 = Number, item2 = wire.Whole, item3 = Number, item4 = Number, item5 = Number, item6 = Number, item7 = Number, item8 = Number, item9 = List(Number), item10 = Map(String, values.Variant) }
--: Struct_uxiausauauaDsvE = { item1 = Number, item2 = wire.Whole, item3 = Number, item4 = List(Number), item5 = String, item6 = List(Number), item7 = List(Number), item8 = Map(String, values.Variant) }
--: Struct_uxuudu = { item1 = Number, item2 = wire.Whole, item3 = Number, item4 = Number, item5 = Number, item6 = Number }
--: GetResourcesAnswer = { serial = Number, crtcs = List(Struct_uxiiiiiuauaDsvE), outputs = List(Struct_uxiausauauaDsvE), modes = List(Struct_uxuudu), max_screen_width = Number, max_screen_height = Number }
--: Struct_uiiiuauaDsvE = { item1 = Number, item2 = Number, item3 = Number, item4 = Number, item5 = Number, item6 = List(Number), item7 = Map(String, values.Variant) }
--: Struct_uaDsvE = { item1 = Number, item2 = Map(String, values.Variant) }
--: ChangeBacklightAnswer = { new_value = Number }
--: GetCrtcGammaAnswer = { red = List(Number), green = List(Number), blue = List(Number) }
--: Struct_ssss = { item1 = String, item2 = String, item3 = String, item4 = String }
--: Struct_siiddadaDsvE = { item1 = String, item2 = Number, item3 = Number, item4 = Number, item5 = Number, item6 = List(Number), item7 = Map(String, values.Variant) }
--: Struct_SssssEaSsiiddadaDsvEEaDsvE = { item1 = Struct_ssss, item2 = List(Struct_siiddadaDsvE), item3 = Map(String, values.Variant) }
--: Struct_iidubaSssssEaDsvE = { item1 = Number, item2 = Number, item3 = Number, item4 = Number, item5 = Boolean, item6 = List(Struct_ssss), item7 = Map(String, values.Variant) }
--: GetCurrentStateAnswer = { serial = Number, monitors = List(Struct_SssssEaSsiiddadaDsvEEaDsvE), logical_monitors = List(Struct_iidubaSssssEaDsvE), properties = Map(String, values.Variant) }
--: Struct_ssaDsvE = { item1 = String, item2 = String, item3 = Map(String, values.Variant) }
--: Struct_iidubaSssaDsvEE = { item1 = Number, item2 = Number, item3 = Number, item4 = Number, item5 = Boolean, item6 = List(Struct_ssaDsvE) }
--: Struct_ttttttttt = { item1 = wire.Whole, item2 = wire.Whole, item3 = wire.Whole, item4 = wire.Whole, item5 = wire.Whole, item6 = wire.Whole, item7 = wire.Whole, item8 = wire.Whole, item9 = wire.Whole }
--: Struct_uaaDsvE = { item1 = Number, item2 = List(Map(String, values.Variant)) }
-- Each may be missing: many programs leave out what they don't have, and what isn't of the type that was described is left out here.
--: Properties = { Backlight = Optional(Struct_uaaDsvE),
--:     PowerSaveMode = Optional(Number),
--:     PanelOrientationManaged = Optional(Boolean),
--:     ApplyMonitorsConfigAllowed = Optional(Boolean),
--:     NightLightSupported = Optional(Boolean),
--:     HasExternalMonitor = Optional(Boolean) }
--: Row = { signature = String, read = Function({ wire.Reader, Properties }, {}) }

local call = {}
local read = {}
local write = {}
local hear = {}
local reading = {}
local writing = {}

function reading.au(from)
	--: is(from, wire.Reader)
	local list = wire.items(from, 4, calls.reading.u)
	--: is(list, List(Number))
	return list
end
--: is_function(reading.au, { wire.Reader }, { List(Number) })

function reading.aDsvE(from)
	--: is(from, wire.Reader)
	local map = wire.map(from, calls.reading.s, values.read_variant)
	--: is(map, Map(String, values.Variant))
	return map
end
--: is_function(reading.aDsvE, { wire.Reader }, { Map(String, values.Variant) })

function reading.SuxiiiiiuauaDsvEE(from)
	--: is(from, wire.Reader)
	from:struct()
	local struct = { item1 = from:u(), item2 = from:x(), item3 = from:i(), item4 = from:i(), item5 = from:i(), item6 = from:i(), item7 = from:i(), item8 = from:u(), item9 = reading.au(from), item10 = reading.aDsvE(from) }
	--: is(struct, Struct_uxiiiiiuauaDsvE)
	return struct
end
--: is_function(reading.SuxiiiiiuauaDsvEE, { wire.Reader }, { Struct_uxiiiiiuauaDsvE })

function reading.aSuxiiiiiuauaDsvEE(from)
	--: is(from, wire.Reader)
	local list = wire.items(from, 8, reading.SuxiiiiiuauaDsvEE)
	--: is(list, List(Struct_uxiiiiiuauaDsvE))
	return list
end
--: is_function(reading.aSuxiiiiiuauaDsvEE, { wire.Reader }, { List(Struct_uxiiiiiuauaDsvE) })

function reading.SuxiausauauaDsvEE(from)
	--: is(from, wire.Reader)
	from:struct()
	local struct = { item1 = from:u(), item2 = from:x(), item3 = from:i(), item4 = reading.au(from), item5 = from:s(), item6 = reading.au(from), item7 = reading.au(from), item8 = reading.aDsvE(from) }
	--: is(struct, Struct_uxiausauauaDsvE)
	return struct
end
--: is_function(reading.SuxiausauauaDsvEE, { wire.Reader }, { Struct_uxiausauauaDsvE })

function reading.aSuxiausauauaDsvEE(from)
	--: is(from, wire.Reader)
	local list = wire.items(from, 8, reading.SuxiausauauaDsvEE)
	--: is(list, List(Struct_uxiausauauaDsvE))
	return list
end
--: is_function(reading.aSuxiausauauaDsvEE, { wire.Reader }, { List(Struct_uxiausauauaDsvE) })

function reading.SuxuuduE(from)
	--: is(from, wire.Reader)
	from:struct()
	local struct = { item1 = from:u(), item2 = from:x(), item3 = from:u(), item4 = from:u(), item5 = from:d(), item6 = from:u() }
	--: is(struct, Struct_uxuudu)
	return struct
end
--: is_function(reading.SuxuuduE, { wire.Reader }, { Struct_uxuudu })

function reading.aSuxuuduE(from)
	--: is(from, wire.Reader)
	local list = wire.items(from, 8, reading.SuxuuduE)
	--: is(list, List(Struct_uxuudu))
	return list
end
--: is_function(reading.aSuxuuduE, { wire.Reader }, { List(Struct_uxuudu) })

function reading.aq(from)
	--: is(from, wire.Reader)
	local list = wire.items(from, 2, calls.reading.q)
	--: is(list, List(Number))
	return list
end
--: is_function(reading.aq, { wire.Reader }, { List(Number) })

function reading.SssssE(from)
	--: is(from, wire.Reader)
	from:struct()
	local struct = { item1 = from:s(), item2 = from:s(), item3 = from:s(), item4 = from:s() }
	--: is(struct, Struct_ssss)
	return struct
end
--: is_function(reading.SssssE, { wire.Reader }, { Struct_ssss })

function reading.ad(from)
	--: is(from, wire.Reader)
	local list = wire.items(from, 8, calls.reading.d)
	--: is(list, List(Number))
	return list
end
--: is_function(reading.ad, { wire.Reader }, { List(Number) })

function reading.SsiiddadaDsvEE(from)
	--: is(from, wire.Reader)
	from:struct()
	local struct = { item1 = from:s(), item2 = from:i(), item3 = from:i(), item4 = from:d(), item5 = from:d(), item6 = reading.ad(from), item7 = reading.aDsvE(from) }
	--: is(struct, Struct_siiddadaDsvE)
	return struct
end
--: is_function(reading.SsiiddadaDsvEE, { wire.Reader }, { Struct_siiddadaDsvE })

function reading.aSsiiddadaDsvEE(from)
	--: is(from, wire.Reader)
	local list = wire.items(from, 8, reading.SsiiddadaDsvEE)
	--: is(list, List(Struct_siiddadaDsvE))
	return list
end
--: is_function(reading.aSsiiddadaDsvEE, { wire.Reader }, { List(Struct_siiddadaDsvE) })

function reading.SSssssEaSsiiddadaDsvEEaDsvEE(from)
	--: is(from, wire.Reader)
	from:struct()
	local struct = { item1 = reading.SssssE(from), item2 = reading.aSsiiddadaDsvEE(from), item3 = reading.aDsvE(from) }
	--: is(struct, Struct_SssssEaSsiiddadaDsvEEaDsvE)
	return struct
end
--: is_function(reading.SSssssEaSsiiddadaDsvEEaDsvEE, { wire.Reader }, { Struct_SssssEaSsiiddadaDsvEEaDsvE })

function reading.aSSssssEaSsiiddadaDsvEEaDsvEE(from)
	--: is(from, wire.Reader)
	local list = wire.items(from, 8, reading.SSssssEaSsiiddadaDsvEEaDsvEE)
	--: is(list, List(Struct_SssssEaSsiiddadaDsvEEaDsvE))
	return list
end
--: is_function(reading.aSSssssEaSsiiddadaDsvEEaDsvEE, { wire.Reader }, { List(Struct_SssssEaSsiiddadaDsvEEaDsvE) })

function reading.aSssssE(from)
	--: is(from, wire.Reader)
	local list = wire.items(from, 8, reading.SssssE)
	--: is(list, List(Struct_ssss))
	return list
end
--: is_function(reading.aSssssE, { wire.Reader }, { List(Struct_ssss) })

function reading.SiidubaSssssEaDsvEE(from)
	--: is(from, wire.Reader)
	from:struct()
	local struct = { item1 = from:i(), item2 = from:i(), item3 = from:d(), item4 = from:u(), item5 = from:b(), item6 = reading.aSssssE(from), item7 = reading.aDsvE(from) }
	--: is(struct, Struct_iidubaSssssEaDsvE)
	return struct
end
--: is_function(reading.SiidubaSssssEaDsvEE, { wire.Reader }, { Struct_iidubaSssssEaDsvE })

function reading.aSiidubaSssssEaDsvEE(from)
	--: is(from, wire.Reader)
	local list = wire.items(from, 8, reading.SiidubaSssssEaDsvEE)
	--: is(list, List(Struct_iidubaSssssEaDsvE))
	return list
end
--: is_function(reading.aSiidubaSssssEaDsvEE, { wire.Reader }, { List(Struct_iidubaSssssEaDsvE) })

function reading.aaDsvE(from)
	--: is(from, wire.Reader)
	local list = wire.items(from, 4, reading.aDsvE)
	--: is(list, List(Map(String, values.Variant)))
	return list
end
--: is_function(reading.aaDsvE, { wire.Reader }, { List(Map(String, values.Variant)) })

function reading.SuaaDsvEE(from)
	--: is(from, wire.Reader)
	from:struct()
	local struct = { item1 = from:u(), item2 = reading.aaDsvE(from) }
	--: is(struct, Struct_uaaDsvE)
	return struct
end
--: is_function(reading.SuaaDsvEE, { wire.Reader }, { Struct_uaaDsvE })

function writing.au(to, value)
	--: is(to, wire.Writer)
	--: is(value, List(Number))
	wire.write_items(to, 4, value, calls.writing.u)
end

function writing.aDsvE(to, value)
	--: is(to, wire.Writer)
	--: is(value, Map(String, values.Variant))
	wire.write_map(to, value, calls.writing.s, values.write_variant)
end

function writing.SuiiiuauaDsvEE(to, value)
	--: is(to, wire.Writer)
	--: is(value, Struct_uiiiuauaDsvE)
	to:struct()
	to:u(value.item1)
	to:i(value.item2)
	to:i(value.item3)
	to:i(value.item4)
	to:u(value.item5)
	writing.au(to, value.item6)
	writing.aDsvE(to, value.item7)
end

function writing.aSuiiiuauaDsvEE(to, value)
	--: is(to, wire.Writer)
	--: is(value, List(Struct_uiiiuauaDsvE))
	wire.write_items(to, 8, value, writing.SuiiiuauaDsvEE)
end

function writing.SuaDsvEE(to, value)
	--: is(to, wire.Writer)
	--: is(value, Struct_uaDsvE)
	to:struct()
	to:u(value.item1)
	writing.aDsvE(to, value.item2)
end

function writing.aSuaDsvEE(to, value)
	--: is(to, wire.Writer)
	--: is(value, List(Struct_uaDsvE))
	wire.write_items(to, 8, value, writing.SuaDsvEE)
end

function writing.aq(to, value)
	--: is(to, wire.Writer)
	--: is(value, List(Number))
	wire.write_items(to, 2, value, calls.writing.q)
end

function writing.SssaDsvEE(to, value)
	--: is(to, wire.Writer)
	--: is(value, Struct_ssaDsvE)
	to:struct()
	to:s(value.item1)
	to:s(value.item2)
	writing.aDsvE(to, value.item3)
end

function writing.aSssaDsvEE(to, value)
	--: is(to, wire.Writer)
	--: is(value, List(Struct_ssaDsvE))
	wire.write_items(to, 8, value, writing.SssaDsvEE)
end

function writing.SiidubaSssaDsvEEE(to, value)
	--: is(to, wire.Writer)
	--: is(value, Struct_iidubaSssaDsvEE)
	to:struct()
	to:i(value.item1)
	to:i(value.item2)
	to:d(value.item3)
	to:u(value.item4)
	to:b(value.item5)
	writing.aSssaDsvEE(to, value.item6)
end

function writing.aSiidubaSssaDsvEEE(to, value)
	--: is(to, wire.Writer)
	--: is(value, List(Struct_iidubaSssaDsvEE))
	wire.write_items(to, 8, value, writing.SiidubaSssaDsvEEE)
end

function writing.StttttttttE(to, value)
	--: is(to, wire.Writer)
	--: is(value, Struct_ttttttttt)
	to:struct()
	to:t(value.item1)
	to:t(value.item2)
	to:t(value.item3)
	to:t(value.item4)
	to:t(value.item5)
	to:t(value.item6)
	to:t(value.item7)
	to:t(value.item8)
	to:t(value.item9)
end

function call.GetResources(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(GetResourcesAnswer), Optional(problems.Problem) }, {}))
	return calls.call(object, { interface = NAME, member = "GetResources", signature = "", within = options.within, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "ua(uxiiiiiuaua{sv})a(uxiausauaua{sv})a(uxuudu)ii", function(from)
		--: is(from, wire.Reader)
		local all = { serial = from:u(), crtcs = reading.aSuxiiiiiuauaDsvEE(from), outputs = reading.aSuxiausauauaDsvEE(from), modes = reading.aSuxuuduE(from), max_screen_width = from:i(), max_screen_height = from:i() }
		--: is(all, GetResourcesAnswer)
		return all
	end, done)
end

function call.ApplyConfiguration(object, serial, persistent, crtcs, outputs, options, done)
	--: is(object, services.Object)
	--: is(serial, Number)
	--: is(persistent, Boolean)
	--: is(crtcs, List(Struct_uiiiuauaDsvE))
	--: is(outputs, List(Struct_uaDsvE))
	--: is(options, services.Options)
	--: is(done, Function({ Optional(calls.Nothing), Optional(problems.Problem) }, {}))
	return calls.call(object, { interface = NAME, member = "ApplyConfiguration", signature = "uba(uiiiuaua{sv})a(ua{sv})", within = options.within, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:u(serial)
		to:b(persistent)
		writing.aSuiiiuauaDsvEE(to, crtcs)
		writing.aSuaDsvEE(to, outputs)
	end }, "", calls.nothing, done)
end

-- Only for programs that still use it.
function call.ChangeBacklight(object, serial, output, value, options, done)
	--: is(object, services.Object)
	--: is(serial, Number)
	--: is(output, Number)
	--: is(value, Number)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(ChangeBacklightAnswer), Optional(problems.Problem) }, {}))
	return calls.call(object, { interface = NAME, member = "ChangeBacklight", signature = "uui", within = options.within, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:u(serial)
		to:u(output)
		to:i(value)
	end }, "i", function(from)
		--: is(from, wire.Reader)
		local all = { new_value = from:i() }
		--: is(all, ChangeBacklightAnswer)
		return all
	end, done)
end

function call.SetBacklight(object, serial, connector, value, options, done)
	--: is(object, services.Object)
	--: is(serial, Number)
	--: is(connector, String)
	--: is(value, Number)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(calls.Nothing), Optional(problems.Problem) }, {}))
	return calls.call(object, { interface = NAME, member = "SetBacklight", signature = "usi", within = options.within, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:u(serial)
		to:s(connector)
		to:i(value)
	end }, "", calls.nothing, done)
end

function call.GetCrtcGamma(object, serial, crtc, options, done)
	--: is(object, services.Object)
	--: is(serial, Number)
	--: is(crtc, Number)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(GetCrtcGammaAnswer), Optional(problems.Problem) }, {}))
	return calls.call(object, { interface = NAME, member = "GetCrtcGamma", signature = "uu", within = options.within, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:u(serial)
		to:u(crtc)
	end }, "aqaqaq", function(from)
		--: is(from, wire.Reader)
		local all = { red = reading.aq(from), green = reading.aq(from), blue = reading.aq(from) }
		--: is(all, GetCrtcGammaAnswer)
		return all
	end, done)
end

function call.SetCrtcGamma(object, serial, crtc, red, green, blue, options, done)
	--: is(object, services.Object)
	--: is(serial, Number)
	--: is(crtc, Number)
	--: is(red, List(Number))
	--: is(green, List(Number))
	--: is(blue, List(Number))
	--: is(options, services.Options)
	--: is(done, Function({ Optional(calls.Nothing), Optional(problems.Problem) }, {}))
	return calls.call(object, { interface = NAME, member = "SetCrtcGamma", signature = "uuaqaqaq", within = options.within, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:u(serial)
		to:u(crtc)
		writing.aq(to, red)
		writing.aq(to, green)
		writing.aq(to, blue)
	end }, "", calls.nothing, done)
end

function call.GetCurrentState(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(GetCurrentStateAnswer), Optional(problems.Problem) }, {}))
	return calls.call(object, { interface = NAME, member = "GetCurrentState", signature = "", within = options.within, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "ua((ssss)a(siiddada{sv})a{sv})a(iiduba(ssss)a{sv})a{sv}", function(from)
		--: is(from, wire.Reader)
		local all = { serial = from:u(), monitors = reading.aSSssssEaSsiiddadaDsvEEaDsvEE(from), logical_monitors = reading.aSiidubaSssssEaDsvEE(from), properties = reading.aDsvE(from) }
		--: is(all, GetCurrentStateAnswer)
		return all
	end, done)
end

function call.ApplyMonitorsConfig(object, serial, method, logical_monitors, properties, options, done)
	--: is(object, services.Object)
	--: is(serial, Number)
	--: is(method, Number)
	--: is(logical_monitors, List(Struct_iidubaSssaDsvEE))
	--: is(properties, Map(String, values.Variant))
	--: is(options, services.Options)
	--: is(done, Function({ Optional(calls.Nothing), Optional(problems.Problem) }, {}))
	return calls.call(object, { interface = NAME, member = "ApplyMonitorsConfig", signature = "uua(iiduba(ssa{sv}))a{sv}", within = options.within, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:u(serial)
		to:u(method)
		writing.aSiidubaSssaDsvEEE(to, logical_monitors)
		writing.aDsvE(to, properties)
	end }, "", calls.nothing, done)
end

function call.SetOutputCTM(object, serial, output, ctm, options, done)
	--: is(object, services.Object)
	--: is(serial, Number)
	--: is(output, Number)
	--: is(ctm, Struct_ttttttttt)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(calls.Nothing), Optional(problems.Problem) }, {}))
	return calls.call(object, { interface = NAME, member = "SetOutputCTM", signature = "uu(ttttttttt)", within = options.within, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:u(serial)
		to:u(output)
		writing.StttttttttE(to, ctm)
	end }, "", calls.nothing, done)
end

function hear.MonitorsChanged(object, heard)
	--: is(object, services.Object)
	--: is(heard, Function({ Optional(calls.Nothing), Optional(problems.Problem) }, {}))
	return calls.hear(object, NAME, "MonitorsChanged", "", calls.nothing, heard)
end

function read.Backlight(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(Struct_uaaDsvE), Optional(problems.Problem) }, {}))
	return calls.read(object, NAME, "Backlight", "(uaa{sv})", reading.SuaaDsvEE, options, done)
end

function read.PowerSaveMode(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	return calls.read(object, NAME, "PowerSaveMode", "i", calls.reading.i, options, done)
end

function write.PowerSaveMode(object, value, options, done)
	--: is(object, services.Object)
	--: is(value, Number)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(calls.Nothing), Optional(problems.Problem) }, {}))
	return calls.write(object, NAME, "PowerSaveMode", "i", function(to)
		--: is(to, wire.Writer)
		to:i(value)
	end, options, done)
end

function read.PanelOrientationManaged(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	return calls.read(object, NAME, "PanelOrientationManaged", "b", calls.reading.b, options, done)
end

function read.ApplyMonitorsConfigAllowed(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	return calls.read(object, NAME, "ApplyMonitorsConfigAllowed", "b", calls.reading.b, options, done)
end

function read.NightLightSupported(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	return calls.read(object, NAME, "NightLightSupported", "b", calls.reading.b, options, done)
end

function read.HasExternalMonitor(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	return calls.read(object, NAME, "HasExternalMonitor", "b", calls.reading.b, options, done)
end

local ROWS = {
	["Backlight"] = { signature = "(uaa{sv})", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Backlight = reading.SuaaDsvEE(from)
	end },
	["PowerSaveMode"] = { signature = "i", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.PowerSaveMode = from:i()
	end },
	["PanelOrientationManaged"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.PanelOrientationManaged = from:b()
	end },
	["ApplyMonitorsConfigAllowed"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.ApplyMonitorsConfigAllowed = from:b()
	end },
	["NightLightSupported"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.NightLightSupported = from:b()
	end },
	["HasExternalMonitor"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.HasExternalMonitor = from:b()
	end },
}
--: is(ROWS, Map(String, Row))

local function read_onto(old, from)
	--: is(old, Properties)
	--: is(from, wire.Reader)
	local all = {}
	--: is(all, Properties)
	calls.each_property(from, function(name, signature)
		local row = ROWS[name]
		if not row or row.signature ~= signature then return false end
		row.read(from, all)
		return true
	end)
	return {
		Backlight = calls.newer(all.Backlight, old.Backlight),
		PowerSaveMode = calls.newer(all.PowerSaveMode, old.PowerSaveMode),
		PanelOrientationManaged = calls.newer(all.PanelOrientationManaged, old.PanelOrientationManaged),
		ApplyMonitorsConfigAllowed = calls.newer(all.ApplyMonitorsConfigAllowed, old.ApplyMonitorsConfigAllowed),
		NightLightSupported = calls.newer(all.NightLightSupported, old.NightLightSupported),
		HasExternalMonitor = calls.newer(all.HasExternalMonitor, old.HasExternalMonitor)
	}
end
--: is_function(read_onto, { Properties, wire.Reader }, { Properties })

-- All of its properties, now and whenever some change (dbus.live).
local function follow(object, options, tell)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(tell, Function({ Optional(Properties), Optional(problems.Problem) }, {}))
	local none = {}
	--: is(none, Properties)
	return live.kept(object, NAME, options, none, read_onto, tell)
end

return { call = call, read = read, write = write, hear = hear, NAME = NAME, follow = follow }
