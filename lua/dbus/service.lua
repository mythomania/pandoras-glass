-- What is handed out of a connection to a bus: one program at a time, or a part of what it can do. Whoever has one of these can't get
-- from it to another program, nor to the connection.
--
--   services(connection, notes) -> Bus. notes(name) -> what is known of the errors of that program (dbus.notes)
--   Bus: service(name) -> a Service, whether or not anybody has that name yet
--        names(done): done(list, problem): each name that somebody has or that a program can be started for: { name, is_there, can_start }.
--          Without the unique names, which every connection has
--        offer(name, serve, done) -> stop: takes the name, if nobody has it, and has serve(call) answer what is called (connection:answer).
--          done(problem), nil if the name is ours. A connection has one serve for all of its names
--        signal(path, interface, member, signature, write): tells everybody who listens for it (connection:signal), as what is offered does
--        answer(serve): the same without a name, for programs that are told to call back, such as an agent that BlueZ asks for a code
--        state(tell) -> stop and close(): as those of the connection
--   Service: name; object(path) -> an Object; there(tell) -> stop: tell(true or false, problem), first once it's known, then
--          whenever it comes or goes. A program that comes back has forgotten what it was told before
--        only(rules) -> a Service that can do no more than one of these rules allows, whatever this one can do. A Rule is
--          { path, below, interface, member, use }, each optional: below: a path and all under it. use: "call", "read" or "write" (a
--          property) or "hear" (signals and changes of properties). What isn't allowed is answered with the problem not_allowed
--   Object: service, path
--        call(ask, done) -> stop, with done(got, problem) as connection:call has it. An Ask: interface, member, signature, write; optional: within,
--          no_start, may_ask and silent as in a Request
--        read(interface, property, options, done), read_all(interface, options, done), write(interface, property, signature, write, options, done)
--          -> stop: the properties. The body has a variant, a dictionary a{sv}, and nothing
--        hear(interface, member, heard) -> stop: heard(got, problem) for each signal. With member nil: every one of the interface
--        hear_changes(interface, heard) -> stop: the arguments of PropertiesChanged (sa{sv}as)
--        hear_below(interface, member, heard) -> stop: also signals of all objects under this one. got.message.path says whose
--        describe(options, done) -> stop: done(description, problem): what the object says about itself (dbus.description)
--        at(path) -> another object of the same service
local connections = require("dbus.connection")
local descriptions = require("dbus.description")
local messages = require("dbus.messages")
local known = require("dbus.notes")
local problems = require("dbus.call_errors")
local wire = require("dbus.marshaling")

local BUS, BUS_PATH = "org.freedesktop.DBus", "/org/freedesktop/DBus"
local PROPERTIES = BUS .. ".Properties"

--: local Problem = problems.Problem
--: local Got = messages.ReceivedMessage
--: local Done = connections.Done
--: Rule = { path = Optional(String), below = Optional(String), interface = Optional(String), member = Optional(String), use = Optional(String) }
--: CallOptions = { timeout_ms = Optional(Number), no_start = Optional(Boolean), may_ask = Optional(Boolean) }
--: Ask = { interface = String, member = String, signature = String, write = Function({ wire.Writer }, {}), timeout_ms = Optional(Number), no_start = Optional(Boolean), may_ask = Optional(Boolean), silent = Optional(Boolean) }
--: extends(Ask, CallOptions)
--: ObjectProxy = { service = String, path = String, call = Function({ Ask, Done }, { Function({}, {}) }),
--:     read = Function({ String, String, CallOptions, Done }, { Function({}, {}) }), read_all = Function({ String, CallOptions, Done }, { Function({}, {}) }),
--:     write = Function({ String, String, String, Function({ wire.Writer }, {}), CallOptions, Done }, { Function({}, {}) }),
--:     hear = Function({ String, Optional(String), Done }, { Function({}, {}) }), subscribe_to_property_changes = Function({ String, Done }, { Function({}, {}) }),
--:     subscribe_to_subtree_signals = Function({ String, String, Done }, { Function({}, {}) }), subscribe_to_availability = Function({ Function({ Boolean, Optional(Problem) }, {}) }, { Function({}, {}) }),
--:     describe = Function({ CallOptions, Function({ Optional(descriptions.Description), Optional(Problem) }, {}) }, { Function({}, {}) }), get_object = Function({ String }, { ObjectProxy }) }
--: Service = { name = String, object = Function({ String }, { ObjectProxy }), subscribe_to_availability = Function({ Function({ Boolean, Optional(Problem) }, {}) }, { Function({}, {}) }), only = Function({ List(Rule) }, { Service }) }
--: Name = { name = String, has_owner = Boolean, can_start = Boolean }
--: Bus = { service = Function({ String }, { Service }), names = Function({ Function({ Optional(List(Name)), Optional(Problem) }, {}) }, {}),
--:     offer = Function({ String, connections.Serve, Function({ Optional(Problem) }, {}) }, { Function({}, {}) }), set_call_handler = Function({ connections.Serve }, {}),
--:     signal = Function({ String, String, String, String, Function({ wire.Writer }, {}) }, {}), state = Function({ Function({ String, Optional(String) }, {}) }, { Function({}, {}) }), close = Function({}, {}) }
-- Each of what `only` was given, one after the other.
--: Limits = List(List(Rule))

local function is_below(path, top)
	--: is(path, String)
	--: is(top, String)
	--: returns(Boolean)
	return top == "/" or path == top or path:sub(1, #top + 1) == top .. "/"
end

-- member nil: all of the interface.
local function allows(limits, use, path, interface, member, with_below)
	--: is(limits, Limits)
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
	--: is(limits, Limits)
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

return function(connection, notes)
	--: is(connection, connections.Connection)
	--: is(notes, Function({ String }, { known.Notes }))

	-- limits: a List of what `only` was given, all of which have to allow it.
	local function service(name, limits)
		--: is(name, String)
		--: is(limits, Limits)
		--: returns(Service)
		local errors = notes(name).errors

		local function there(tell)
			--: is(tell, Function({ Boolean, Optional(Problem) }, {}))
			--: returns(Function({}, {}))
			local was = nil
			return connection:owner(name, function(owner, problem)
				--: is(owner, Optional(String))
				--: is(problem, Optional(Problem))
				local is_there = owner ~= nil
				-- From one owner to the next: the first is gone.
				if was and is_there and not problem then tell(false, nil) end
				was = is_there
				tell(is_there, problem)
			end)
		end

		-- The problem of something that wasn't handed out arrives like any other.
		local function refuse(what, done)
			--: is(done, Done)
			--: returns(Function({}, {}))
			local is_stopped = false
			connection:later(function()
				if not is_stopped then done(nil, problems.new("not_allowed", what .. " wasn't handed out here")) end
			end)
			return function() is_stopped = true end
		end

		local function make(path)
			--: is(path, String)
			--: returns(ObjectProxy)
			local function send(request, done)
				--: is(request, connections.Request)
				--: is(done, Done)
				--: returns(Function({}, {}))
				return connection:call(request, function(got, problem)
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
				return connection:listen(rule, heard)
			end

			return {
				service = name, path = path, call = call, subscribe_to_availability = there, get_object = function(other) return make(other) end,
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
		return { name = name, object = make, subscribe_to_availability = there, only = function(rules)
			--: is(rules, List(Rule))
			local more = { unpack(limits) }
			--: is(more, Limits)
			more[#more + 1] = rules
			return service(name, more)
		end }
	end

	local function ask_bus(member, signature, write, done)
		--: is(member, String)
		--: is(signature, String)
		--: is(write, Function({ wire.Writer }, {}))
		--: is(done, Done)
		--: returns(Function({}, {}))
		local request = { to = BUS, path = BUS_PATH, interface = BUS, member = member, signature = signature, write = write }
		--: is(request, connections.Request)
		return connection:call(request, done)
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
		connection:answer(serve)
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

	local bus = { service = function(name) return service(name, {}) end, names = names, offer = offer,
		set_call_handler = function(serve)
			--: is(serve, connections.Serve)
			connection:answer(serve)
		end,
		signal = function(path, interface, member, signature, write)
			--: is(path, String); is(interface, String); is(member, String); is(signature, String); is(write, Function({ wire.Writer }, {}))
			connection:signal(path, interface, member, signature, write)
		end,
		state = function(tell)
			--: is(tell, Function({ String, Optional(String) }, {}))
			return connection:state(tell)
		end,
		close = function() connection:close() end }
	--: is(bus, Bus)
	return bus
end
