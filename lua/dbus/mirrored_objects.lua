-- What a program on a bus has, kept as it is there now.
--
--   live.properties(object, interface, options, tell) -> { again, stop }: the properties of one interface. tell(values, problem) once they
--     are there and whenever some changed: all of them, a Map(String, values.Variant) that is a new one each time; nil and why while there
--     are none, as when the program went away. When it comes back, they are read again.
--     Programs only say that something changed if they were written to. dbus.description knows which properties say they don't
--     (tells = "never"); some don't although nothing says so. again() reads them once more
--   live.objects(object, options, tell) -> the same for all objects at and under this one, which has to have org.freedesktop.DBus.ObjectManager:
--     tell(objects, problem): a Map from paths to interfaces to properties. Tables of objects that didn't change are the same as before
local connections = require("dbus.connection")
local messages = require("dbus.messages")
local problems = require("dbus.call_errors")
local services = require("dbus.service")
local values = require("dbus.variant_values")
local wire = require("dbus.marshaling")

local M = {}

--: local Object = services.ObjectProxy
--: local Problem = problems.Problem
--: local Got = messages.ReceivedMessage
--: Properties = Map(String, values.Variant)
--: Interfaces = Map(String, Properties)
--: Objects = Map(String, Interfaces)
-- With what asks for everything again.
--: Told = Function({ Optional(Got), Optional(Problem), Function({}, {}) }, {})
--: MirrorSubscription = { refresh = Function({}, {}), stop = Function({}, {}) }

local MANAGER = "org.freedesktop.DBus.ObjectManager"

local function text(from)
	--: is(from, wire.Reader)
	return from:s()
end
local function properties(from)
	--: is(from, wire.Reader)
	--: returns(Properties)
	local all = wire.map(from, text, values.read_variant)
	--: is(all, Properties)
	return all
end
local function interfaces(from)
	--: is(from, wire.Reader)
	--: returns(Interfaces)
	local all = wire.map(from, text, properties)
	--: is(all, Interfaces)
	return all
end

-- What arrived, or nil and a problem.
local function read(got, signature, f)
	--: is(got, Got)
	--: is(signature, String)
	if got.message.signature ~= signature then return nil, problems.new("unfit", ("%q came, not %q"):format(got.message.signature, signature)) end
	local worked, result_or_why = pcall(function() return f(got.body) end)
	if not worked then return nil, problems.new("unfit", result_or_why) end
	return result_or_why, nil
end

-- old with what comes next in `from`.
local function read_onto(old, from)
	--: is(old, Properties)
	--: is(from, wire.Reader)
	--: returns(Properties)
	local all = {}
	--: is(all, Properties)
	for name, value in pairs(old) do all[name] = value end
	for name, value in pairs(properties(from)) do all[name] = value end
	return all
end

-- Whether a PropertiesChanged ends with names of properties that have to be asked for.
local function has_names(from)
	--: is(from, wire.Reader)
	--: returns(Boolean)
	return #wire.items(from, 4, text) > 0
end

-- Asks whenever the program is there, and tells of nothing older than what was told already. ask(done) -> stop; hear(is_current)
-- -> the stops of what listens.
local function follow(object, ask, listen, tell)
	--: is(object, Object)
	--: is(ask, Function({ connections.Done }, { Function({}, {}) }))
	--: is(listen, Function({ connections.Done }, { List(Function({}, {})) }))
	--: is(tell, Told)
	--: returns(MirrorSubscription)
	local is_stopped, is_asking, is_there, wants_more = false, false, false, false
	local stop_asking = function() end
	local stops = {}
	--: is(stops, List(Function({}, {})))
	local function start()
		if is_stopped then return end
		if is_asking then
			wants_more = true
			return
		end
		is_asking, wants_more = true, false
		stop_asking = ask(function(got, problem)
			is_asking = false
			if is_stopped then return end
			tell(got, problem, start)
			if wants_more then start() end
		end)
	end
	-- Listening starts before asking, and the bus keeps the order: what arrives before the answer is older than it.
	for _, stop in ipairs(listen(function(got, problem)
		if not is_stopped and not is_asking and is_there or problem and problem.discriminator ~= "lost" then tell(got, problem, start) end
	end)) do stops[#stops + 1] = stop end
	stops[#stops + 1] = object.subscribe_to_availability(function(is_now, problem)
		stop_asking()
		is_asking, is_there = false, is_now
		if is_stopped then return end
		if is_now then return start() end
		tell(nil, problem or problems.new("absent", "nobody has the name " .. object.service .. " now"), start)
	end)
	return { refresh = start, stop = function()
		is_stopped = true
		stop_asking()
		for _, stop in ipairs(stops) do stop() end
	end }
end

-- As M.properties, but of any table: none: that without any. read(old, reader) -> a new one with the a{sv} that comes next.
function M.mirror_typed_properties(object, interface, options, none, read_more, tell)
	--: is(object, Object)
	--: is(interface, String)
	--: is(options, services.CallOptions)
	--: returns(MirrorSubscription)
	local now = none
	return follow(object, function(done) return object.read_all(interface, options, done) end, function(heard)
		return { (object.subscribe_to_property_changes(interface, heard)) }
	end, function(got, problem, again)
		if not got then return tell(nil, problem) end
		if got.message.signature == "a{sv}" then
			local all, trouble = read(got, "a{sv}", function(from) return read_more(none, from) end)
			now = all or now
			return tell(all, trouble)
		end
		local has_more = false
		local new, trouble = read(got, "sa{sv}as", function(from)
			--: is(from, wire.Reader)
			from:s()
			local all = read_more(now, from)
			has_more = has_names(from)
			return all
		end)
		if new == nil then return tell(nil, trouble) end
		now = new
		if has_more then again() else tell(new, nil) end
	end)
end

function M.properties(object, interface, options, tell)
	--: is(object, Object)
	--: is(interface, String)
	--: is(options, services.CallOptions)
	--: is(tell, Function({ Optional(Properties), Optional(Problem) }, {}))
	--: returns(MirrorSubscription)
	local none = {}
	--: is(none, Properties)
	return M.mirror_typed_properties(object, interface, options, none, read_onto, tell)
end

function M.objects(object, options, tell)
	--: is(object, Object)
	--: is(options, services.CallOptions)
	--: is(tell, Function({ Optional(Objects), Optional(Problem) }, {}))
	--: returns(MirrorSubscription)
	local now = {}
	--: is(now, Objects)
	local function with(path, own)
		--: is(path, String)
		--: is(own, Optional(Interfaces))
		--: returns()
		local all = {}
		--: is(all, Objects)
		for key, value in pairs(now) do all[key] = value end
		all[path] = own
		now = all
		tell(now, nil)
	end
	return follow(object, function(done)
		return object.call({ interface = MANAGER, member = "GetManagedObjects", signature = "", write = function() end, timeout_ms = options.timeout_ms,
			no_start = options.no_start, may_ask = options.may_ask }, done)
	end, function(heard)
		return { (object.hear(MANAGER, "InterfacesAdded", heard)), (object.hear(MANAGER, "InterfacesRemoved", heard)),
			(object.subscribe_to_subtree_signals("org.freedesktop.DBus.Properties", "PropertiesChanged", heard)) }
	end, function(got, problem, again)
		if not got then return tell(nil, problem) end
		local member, path, trouble = got.message.member, nil, nil
		if not member then
			local all
			all, trouble = read(got, "a{oa{sa{sv}}}", function(from) return wire.map(from, text, interfaces) end)
			if all then now = all end
			return tell(all, trouble)
		end
		local own = {}
		--: is(own, Interfaces)
		local function start(from)
			--: is(from, String)
			--: returns()
			path = from
			for name, value in pairs(now[from] or {}) do own[name] = value end
		end
		local is_read, has_more = false, false
		if member == "InterfacesAdded" then
			is_read, trouble = read(got, "oa{sa{sv}}", function(from)
				--: is(from, wire.Reader)
				start(from:o())
				for name, value in pairs(interfaces(from)) do own[name] = value end
				return true
			end)
		elseif member == "InterfacesRemoved" then
			is_read, trouble = read(got, "oas", function(from)
				--: is(from, wire.Reader)
				start(from:o())
				for _, name in ipairs(wire.items(from, 4, text)) do own[name] = nil end
				return true
			end)
		else
			start(got.message.path or "")
			is_read, trouble = read(got, "sa{sv}as", function(from)
				--: is(from, wire.Reader)
				local name = from:s()
				local old = own[name]
				-- Of an interface that the manager doesn't have, such as one of its own.
				if not old then return true end
				own[name] = read_onto(old, from)
				has_more = has_names(from)
				return true
			end)
		end
		local place = path
		if not is_read or not place then return tell(nil, trouble) end
		if has_more then again() end
		with(place, next(own) and own or nil)
	end)
end

return M
