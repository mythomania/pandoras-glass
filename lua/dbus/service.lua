-- What is handed out of a connection to a bus: one program at a time, or a part of what it can do. Whoever has one of these can't get
-- from it to another program, nor to the connection.
--
--   Bus: service(name) -> a Service, whether or not anybody has that name yet
--        names(done): done(list, problem): each name that somebody has or that a program can be started for: { name, has_owner, can_start }.
--          Without the unique names, which every connection has
--        offer(name, serve, done) -> stop: takes the name, if nobody has it, and has serve(call) answer what is called (dbus.connection).
--          done(problem), nil if the name is ours. A connection has one serve for all of its names
--        signal(path, interface, member, signature, write): tells everybody who listens for it, as what is offered does
--        set_call_handler(serve): the same as offer without a name, for programs that are told to call back, such as an agent that BlueZ asks for a code
--        state(tell) -> stop and close(): as those of a DbusConnection (dbus.connection)
--   Service: name; object(path) -> an ObjectProxy; subscribe_to_availability(tell) -> stop: tell(true or false, problem), first once it's known, then
--          whenever it comes or goes. A program that comes back has forgotten what it was told before
--        only(rules) -> a Service that can do no more than one of these rules allows, whatever this one can do. A Rule is
--          { path, below, interface, member, use }, each optional: below: a path and all under it. use: "call", "read" or "write" (a
--          property) or "hear" (signals and changes of properties). What isn't allowed is answered with the problem not_allowed
--   ObjectProxy: service, path
--        call(ask, done) -> stop, with done(got, problem) as send_dbus_method_call of dbus.connection has it. An Ask: interface, member, signature, write; optional: timeout_ms,
--          no_start, may_ask and silent as in a Request, whose within is timeout_ms
--        read(interface, property, options, done), read_all(interface, options, done), write(interface, property, signature, write, options, done)
--          -> stop: the properties. The body has a variant, a dictionary a{sv}, and nothing
--        hear(interface, member, heard) -> stop: heard(got, problem) for each signal. With member nil: every one of the interface
--        subscribe_to_property_changes(interface, heard) -> stop: the arguments of PropertiesChanged (sa{sv}as)
--        subscribe_to_subtree_signals(interface, member, heard) -> stop: also signals of all objects under this one. got.message.path says whose
--        describe(options, done) -> stop: done(description, problem): what the object says about itself (dbus.description)
--        get_object(path) -> another object of the same service
local connections = require("dbus.connection")
local descriptions = require("dbus.description")
local problems = require("dbus.call_errors")
local wire = require("dbus.marshaling")

--: local Problem = problems.Problem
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

return {}
