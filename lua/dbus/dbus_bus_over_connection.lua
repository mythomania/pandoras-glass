-- Implements dbus.service over a connection. Whoever gets a Service or an ObjectProxy from here can't get from it to the rest of the bus.
local connections = require("dbus.connection")
local descriptions = require("dbus.description")
local messages = require("dbus.messages")
local known = require("dbus.notes")
local problems = require("dbus.call_errors")
local services = require("dbus.service")
local wire = require("dbus.marshaling")

local M = {}

local BUS, BUS_PATH = "org.freedesktop.DBus", "/org/freedesktop/DBus"
local PROPERTIES = BUS .. ".Properties"

--: local Problem = problems.Problem
--: local Got = messages.ReceivedMessage
--: local Done = connections.Done
--: local Rule = services.Rule
--: local CallOptions = services.CallOptions
--: local Ask = services.Ask
--: local ObjectProxy = services.ObjectProxy
--: local Service = services.Service
--: local Name = services.Name
--: local Bus = services.Bus
-- Each of what `only` was given, one after the other. All of them have to allow it.
--: PermittedRuleLists = List(List(Rule))
--: DbusConnectionAccessDependencies = { dbus_connection = connections.DbusConnection, create_dbus_object_proxy = Function({ DbusObjectProxyDependencies }, { ObjectProxy }) }
--: is_data_type(DbusConnectionAccessDependencies)
-- program_error_kinds: what the errors of the program mean, as dbus.notes has it.
--: DbusProgramAccessDependencies = {
--:   dbus_connection = connections.DbusConnection, program_bus_name = String, program_error_kinds = Map(String, String), permitted_rule_lists = PermittedRuleLists,
--:   create_dbus_object_proxy = Function({ DbusObjectProxyDependencies }, { ObjectProxy }),
--: }
--: DbusObjectProxyDependencies = {
--:   dbus_connection = connections.DbusConnection, program_bus_name = String, program_error_kinds = Map(String, String), permitted_rule_lists = PermittedRuleLists,
--:   create_dbus_object_proxy = Function({ DbusObjectProxyDependencies }, { ObjectProxy }), program_object_path = String,
--: }
--: DbusServiceDependencies = {
--:   dbus_connection = connections.DbusConnection, program_bus_name = String, program_error_kinds = Map(String, String), permitted_rule_lists = PermittedRuleLists,
--:   create_dbus_object_proxy = Function({ DbusObjectProxyDependencies }, { ObjectProxy }), create_dbus_service = Function({ DbusServiceDependencies }, { Service }),
--: }
-- get_program_notes(name): what is known of the errors of the program with that name on the bus (dbus.notes).
--: DbusBusDependencies = {
--:   dbus_connection = connections.DbusConnection, get_program_notes = Function({ String }, { known.Notes }),
--:   create_dbus_object_proxy = Function({ DbusObjectProxyDependencies }, { ObjectProxy }), create_dbus_service = Function({ DbusServiceDependencies }, { Service }),
--: }
--: is_data_type(DbusBusDependencies)
--: extends(DbusProgramAccessDependencies, DbusConnectionAccessDependencies)
--: extends(DbusObjectProxyDependencies, DbusProgramAccessDependencies); extends(DbusServiceDependencies, DbusProgramAccessDependencies)
--: DbusServiceCreatorDependencies = { create_dbus_service = Function({ DbusServiceDependencies }, { Service }) }
--: is_data_type(DbusServiceCreatorDependencies)
--: extends(DbusServiceDependencies, DbusServiceCreatorDependencies); extends(DbusBusDependencies, DbusServiceCreatorDependencies); extends(DbusBusDependencies, DbusConnectionAccessDependencies)

local function is_below(path, top)
	--: is(path, String)
	--: is(top, String)
	--: returns(Boolean)
	return top == "/" or path == top or path:sub(1, #top + 1) == top .. "/"
end

-- member nil: all of the interface.
local function allows(limits, use, path, interface, member, with_below)
	--: is(limits, PermittedRuleLists)
	--: is(path, String)
	--: is(member, Optional(String))
	--: is(with_below, Boolean)
	--: returns(Boolean)
	for _, rules in ipairs(limits) do
		local is_allowed = false
		for _, rule in ipairs(rules) do
			local below = rule.below
			is_allowed = is_allowed or (not rule.use or rule.use == use) and (not rule.interface or rule.interface == interface)
				and (not rule.member or rule.member == member) and (not rule.path or rule.path == path and not with_below)
				and (not below or is_below(path, below))
		end
		if not is_allowed then return false end
	end
	return true
end

-- Whether anything of this object was handed out.
local function reaches(limits, path)
	--: is(limits, PermittedRuleLists)
	--: is(path, String)
	--: returns(Boolean)
	for _, rules in ipairs(limits) do
		local is_allowed = false
		for _, rule in ipairs(rules) do
			local below = rule.below
			is_allowed = is_allowed or (not rule.path or rule.path == path) and (not below or is_below(path, below))
		end
		if not is_allowed then return false end
	end
	return true
end

local function options_of(ask, options)
	--: is(ask, connections.Request)
	--: is(options, CallOptions)
	--: returns(connections.Request)
	ask.within, ask.no_start, ask.may_ask = options.timeout_ms, options.no_start, options.may_ask
	return ask
end

local function subscribe_to_program_availability(connection, name, tell)
	--: is(connection, connections.DbusConnection); is(name, String)
	--: is(tell, Function({ Boolean, Optional(Problem) }, {}))
	--: returns(Function({}, {}))
	local was = nil
	return connection.subscribe_to_bus_name_owner(name, function(owner, problem)
		--: is(owner, Optional(String))
		--: is(problem, Optional(Problem))
		local is_there = owner ~= nil
		-- From one owner to the next: the first is gone.
		if was and is_there and not problem then tell(false, nil) end
		was = is_there
		tell(is_there, problem)
	end)
end

function M.create_dbus_object_proxy_over_connection(dependencies)
	--: is(dependencies, DbusObjectProxyDependencies)
	--: returns(ObjectProxy)
	local connection, name, errors, limits, path = dependencies.dbus_connection, dependencies.program_bus_name, dependencies.program_error_kinds, dependencies.permitted_rule_lists, dependencies.program_object_path

	-- The problem of something that wasn't handed out arrives like any other.
	local function refuse(what, done)
		--: is(done, Done)
		--: returns(Function({}, {}))
		local is_stopped = false
		connection.run_from_event_loop(function()
			if not is_stopped then done(nil, problems.new("not_allowed", what .. " wasn't handed out here")) end
		end)
		return function() is_stopped = true end
	end

	local function send(request, done)
		--: is(request, connections.Request)
		--: is(done, Done)
		--: returns(Function({}, {}))
		return connection.send_dbus_method_call(request, function(got, problem)
			--: is(got, Optional(Got))
			--: is(problem, Optional(Problem))
			local error_name = problem and problem.name
			if problem and error_name then problem = problems.call_error_from_dbus_error(error_name, problem.text, errors) end
			done(got, problem)
		end)
	end

	local function call(ask, done)
		--: is(ask, Ask)
		--: is(done, Done)
		--: returns(Function({}, {}))
		-- Otherwise a rule for one property, or for calls alone, could be passed by with these.
		if #limits > 0 and ask.interface == PROPERTIES or not allows(limits, "call", path, ask.interface, ask.member, false) then
			return refuse(ask.interface .. "." .. ask.member, done)
		end
		local request = { to = name, path = path, interface = ask.interface, member = ask.member, signature = ask.signature, write = ask.write }
		--: is(request, connections.Request)
		request.silent = ask.silent
		return send(options_of(request, ask), done)
	end

	local function of_properties(use, member, interface, property, signature, write, options, done)
		--: is(member, String)
		--: is(interface, String)
		--: is(property, Optional(String))
		--: is(signature, String)
		--: is(write, Function({ wire.Writer }, {}))
		--: is(options, CallOptions)
		--: is(done, Done)
		--: returns(Function({}, {}))
		if not allows(limits, use, path, interface, property, false) then return refuse(interface .. "." .. (property or "*"), done) end
		local request = { to = name, path = path, interface = PROPERTIES, member = member, signature = signature, write = write }
		--: is(request, connections.Request)
		return send(options_of(request, options), done)
	end

	local function hear(rule, with_below, interface, member, heard)
		--: is(rule, connections.Rule)
		--: is(with_below, Boolean)
		--: is(interface, String)
		--: is(member, Optional(String))
		--: is(heard, Done)
		--: returns(Function({}, {}))
		if not allows(limits, "hear", path, interface, member, with_below) then return refuse(interface .. "." .. (member or "*"), heard) end
		rule.from = name
		if with_below then rule.below = path else rule.path = path end
		return connection.subscribe_to_dbus_signals(rule, heard)
	end

	return {
		service = name, path = path, call = call, subscribe_to_availability = function(tell) return subscribe_to_program_availability(connection, name, tell) end,
		get_object = function(other_path)
			return dependencies.create_dbus_object_proxy({ dbus_connection = connection, program_bus_name = name, program_error_kinds = errors, permitted_rule_lists = limits, program_object_path = other_path,
				create_dbus_object_proxy = dependencies.create_dbus_object_proxy })
		end,
		read = function(interface, property, options, done)
			--: is(interface, String)
			--: is(property, String)
			--: is(options, CallOptions)
			--: is(done, Done)
			return of_properties("read", "Get", interface, property, "ss", function(to)
				--: is(to, wire.Writer)
				to:s(interface)
				to:s(property)
			end, options, done)
		end,
		read_all = function(interface, options, done)
			--: is(interface, String)
			--: is(options, CallOptions)
			--: is(done, Done)
			return of_properties("read", "GetAll", interface, nil, "s", function(to)
				--: is(to, wire.Writer)
				to:s(interface)
			end, options, done)
		end,
		write = function(interface, property, signature, write, options, done)
			--: is(interface, String)
			--: is(property, String)
			--: is(signature, String)
			--: is(write, Function({ wire.Writer }, {}))
			--: is(options, CallOptions)
			--: is(done, Done)
			return of_properties("write", "Set", interface, property, "ssv", function(to)
				--: is(to, wire.Writer)
				to:s(interface)
				to:s(property)
				to:g(signature)
				write(to)
			end, options, done)
		end,
		hear = function(interface, member, heard)
			--: is(interface, String)
			--: is(member, Optional(String))
			local rule = { interface = interface, member = member }
			--: is(rule, connections.Rule)
			return hear(rule, false, interface, member, heard)
		end,
		subscribe_to_property_changes = function(interface, heard)
			--: is(interface, String)
			local rule = { interface = PROPERTIES, member = "PropertiesChanged", first = interface }
			--: is(rule, connections.Rule)
			return hear(rule, false, interface, nil, heard)
		end,
		subscribe_to_subtree_signals = function(interface, member, heard)
			--: is(interface, String)
			--: is(member, String)
			local rule = { interface = interface, member = member }
			--: is(rule, connections.Rule)
			return hear(rule, true, interface, member, heard)
		end,
		describe = function(options, done)
			--: is(options, CallOptions)
			--: is(done, Function({ Optional(descriptions.Description), Optional(Problem) }, {}))
			if not reaches(limits, path) then return refuse("the object " .. path, function(_, problem) done(nil, problem) end) end
			local request = { to = name, path = path, interface = BUS .. ".Introspectable", member = "Introspect", signature = "", write = function() end }
			--: is(request, connections.Request)
			return send(options_of(request, options), function(got, problem)
				--: is(got, Optional(Got))
				if not got then return done(nil, problem) end
				if got.message.signature ~= "s" then return done(nil, problems.new("unfit", "a description that isn't a text")) end
				local description, why = descriptions.read(got.body:s())
				done(description, not description and problems.new("unfit", why or "") or nil)
			end)
		end,
	}
end

function M.create_dbus_service_over_connection(dependencies)
	--: is(dependencies, DbusServiceDependencies)
	--: returns(Service)
	local connection, name, errors, limits = dependencies.dbus_connection, dependencies.program_bus_name, dependencies.program_error_kinds, dependencies.permitted_rule_lists
	return {
		name = name,
		object = function(path)
			return dependencies.create_dbus_object_proxy({ dbus_connection = connection, program_bus_name = name, program_error_kinds = errors, permitted_rule_lists = limits, program_object_path = path,
				create_dbus_object_proxy = dependencies.create_dbus_object_proxy })
		end,
		subscribe_to_availability = function(tell) return subscribe_to_program_availability(connection, name, tell) end,
		only = function(rules)
			local more = { unpack(limits) } --: is(more, PermittedRuleLists)
			more[#more + 1] = rules
			return dependencies.create_dbus_service({ dbus_connection = connection, program_bus_name = name, program_error_kinds = errors, permitted_rule_lists = more,
				create_dbus_object_proxy = dependencies.create_dbus_object_proxy, create_dbus_service = dependencies.create_dbus_service })
		end,
	}
end

function M.create_dbus_bus_over_connection(dependencies)
	--: is(dependencies, DbusBusDependencies)
	--: returns(Bus)
	local connection = dependencies.dbus_connection

	local function ask_bus(member, signature, write, done)
		--: is(member, String)
		--: is(signature, String)
		--: is(write, Function({ wire.Writer }, {}))
		--: is(done, Done)
		--: returns(Function({}, {}))
		local request = { to = BUS, path = BUS_PATH, interface = BUS, member = member, signature = signature, write = write }
		--: is(request, connections.Request)
		return connection.send_dbus_method_call(request, done)
	end

	local function names(done)
		--: is(done, Function({ Optional(List(Name)), Optional(Problem) }, {}))
		--: returns()
		local found, list = {}, {}
		--: is(found, Map(String, Name))
		--: is(list, List(Name))
		local function take(got, is_there)
			--: is(got, Got)
			--: is(is_there, Boolean)
			--: returns()
			for _, name in ipairs(wire.items(got.body, 4, |from| -> from:s())) do
				if name:sub(1, 1) ~= ":" then
					local known = found[name]
					local one = known
					if not one then
						one = { name = name, has_owner = false, can_start = false }
						--: is(one, Name)
					end
					if is_there then one.has_owner = true else one.can_start = true end
					if not known then found[name], list[#list + 1] = one, one end
				end
			end
		end
		ask_bus("ListNames", "", function() end, function(got, problem)
			if not got then return done(nil, problem) end
			take(got, true)
			ask_bus("ListActivatableNames", "", function() end, function(more, trouble)
				if not more then return done(nil, trouble) end
				take(more, false)
				table.sort(list, |a, b| -> a.name < b.name)
				done(list, nil)
			end)
		end)
	end

	-- "RequestName": with DO_NOT_QUEUE.
	local AT_ONCE, OWNER, OWNED_ALREADY = 4, 1, 4
	local function offer(name, serve, done)
		--: is(name, String)
		--: is(serve, connections.Serve)
		--: is(done, Function({ Optional(Problem) }, {}))
		--: returns(Function({}, {}))
		connection.set_dbus_call_handler(serve)
		ask_bus("RequestName", "su", function(to)
			to:s(name)
			to:u(AT_ONCE)
		end, function(got, problem)
			if not got then return done(problem) end
			local result = got.body:u()
			done(result ~= OWNER and result ~= OWNED_ALREADY and problems.new("not_now", "another app has the name " .. name) or nil)
		end)
		return function() ask_bus("ReleaseName", "s", function(to) to:s(name) end, function() end) end
	end

	local bus = {
		service = function(name)
			return dependencies.create_dbus_service({ dbus_connection = connection, program_bus_name = name, program_error_kinds = dependencies.get_program_notes(name).errors, permitted_rule_lists = {},
				create_dbus_object_proxy = dependencies.create_dbus_object_proxy, create_dbus_service = dependencies.create_dbus_service })
		end, names = names, offer = offer,
		set_call_handler = function(serve)
			--: is(serve, connections.Serve)
			connection.set_dbus_call_handler(serve)
		end,
		signal = function(path, interface, member, signature, write)
			--: is(path, String); is(interface, String); is(member, String); is(signature, String); is(write, Function({ wire.Writer }, {}))
			connection.emit_dbus_signal(path, interface, member, signature, write)
		end,
		state = function(tell)
			--: is(tell, Function({ String, Optional(String) }, {}))
			return connection.subscribe_to_dbus_connection_state(tell)
		end,
		close = connection.close_dbus_connection }
	--: is(bus, Bus)
	return bus
end

return M
