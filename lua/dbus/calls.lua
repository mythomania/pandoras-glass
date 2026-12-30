-- Calls whose arguments and results are values of Lua.
--
--   calls.call(object, ask, returns, read, done) -> stop. returns: the signature of the answer. read(reader) -> what done is given
--   calls.read(object, interface, property, signature, read, options, done) -> stop: a property
--   calls.hear(object, interface, member, signature, read, heard) -> stop: a signal, or, once, why there are no more
--   calls.write(object, interface, property, signature, write, options, done) -> stop
--   Generated modules (dbus.made) use these. Each is one interface, and its functions have the names that the interface has; object is one of
--   dbus.service, options are {} or its Options:
--
--     local player = require("dbus.made.org_mpris_MediaPlayer2_Player")
--     local object = sys.bus("session").service("org.mpris.MediaPlayer2.vlc").object("/org/mpris/MediaPlayer2")
--     player.call.Seek(object, 5e6, {}, function(answer, problem) ... end)       its results by their names, item1 and so on without one
--     player.read.Volume(object, {}, function(volume, problem) ... end)
--     player.write.Volume(object, 0.5, {}, function(answer, problem) ... end)
--     player.hear.Seeked(object, function(signal, problem) ... signal.Position ... end)
--     player.follow(object, {}, function(properties, problem) ... properties.PlaybackStatus ... end)
--
--   All but follow return a function that stops it; follow is that of dbus.mirrored_objects, and returns { again, stop }.
--   The functions below are for what is only known while the program runs:
--   calls.dynamic(object, interface, callable, arguments, options, done) -> stop. callable: one of a description. arguments: values
--     (dbus.variant_values) for its inputs; done(list of values for its outputs, problem)
--   calls.dynamic_signal(object, interface, signal, heard) -> stop: heard(list of values, problem, path)
--
-- What isn't as described is the problem "unfit": a wrong description can't put a value of another type anywhere.
local descriptions = require("dbus.description")
local libc = require("c.libc")
local messages = require("dbus.messages")
local problems = require("dbus.call_errors")
local services = require("dbus.service")
local types = require("dbus.signature_types")
local values = require("dbus.variant_values")
local wire = require("dbus.marshaling")

local M = {}

--: local Object = services.ObjectProxy
--: local Value = values.Value

local function take(got, signature, read)
	--: is(got, messages.ReceivedMessage)
	--: is(signature, String)
	local sent = got.message.signature
	if sent ~= signature then return nil, problems.new("unfit", ("it sent %q, but its description says %q"):format(sent, signature)) end
	local worked, result_or_why = pcall(function() return read(got.body) end)
	if not worked then return nil, problems.new("unfit", result_or_why) end
	return result_or_why, nil
end

function M.call(object, ask, returns, read, done)
	--: is(object, Object)
	--: is(ask, services.Ask)
	--: returns(Function({}, {}))
	return object.call(ask, function(got, problem)
		if not got then return done(nil, problem) end
		done(take(got, returns, read))
	end)
end

function M.read(object, interface, property, signature, read, options, done)
	--: is(object, Object)
	--: is(signature, String)
	--: is(options, services.CallOptions)
	--: returns(Function({}, {}))
	return object.read(interface, property, options, function(got, problem)
		if not got then return done(nil, problem) end
		done(take(got, "v", function(from)
			--: is(from, wire.Reader)
			local sent = from:g()
			if sent ~= signature then error(("it has %q, but its description says %q"):format(sent, signature), 0) end
			return read(from)
		end))
	end)
end

function M.subscribe_to_signal(object, interface, member, signature, read, heard)
	--: is(object, Object)
	--: is(member, String)
	--: returns(Function({}, {}))
	return object.hear(interface, member, function(got, problem)
		if not got then return heard(nil, problem) end
		heard(take(got, signature, read))
	end)
end

function M.write(object, interface, property, signature, write, options, done)
	--: is(object, Object)
	--: is(interface, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return object.write(interface, property, signature, write, options, function(got, problem)
		if not got then return done(nil, problem) end
		done(take(got, "", M.read_empty_reply))
	end)
end

-- What comes back from a call that has no results, and how nothing is read and written.
--: EmptyReply = { is_done = Boolean }
function M.read_empty_reply(_)
	local nothing = { is_done = true }
	--: is(nothing, EmptyReply)
	return nothing
end
function M.write_nothing(_) end

-- Goes through a dictionary of properties, a{sv}. f(name, signature) reads the value that comes next, or returns false; then it is
-- passed over.
function M.each_property(from, f)
	--: is(from, wire.Reader)
	--: is(f, Function({ String, String }, { Boolean }))
	--: returns()
	local stop = from:array(8)
	while from.at < stop do
		from:struct()
		local name, at = from:s(), from.at
		if not f(name, from:g()) then
			from.at = at
			values.read_variant(from)
		end
	end
end

-- value, or old if there is none. A value can be false.
function M.newer(value, old)
	if value == nil then return old end
	return value
end

-- What reads and writes the types that have nothing else in them, as functions of their own.
local reading, writing = {}, {}
function reading.y(from)
	--: is(from, wire.Reader)
	--: returns(Number)
	return from:y()
end
function reading.n(from)
	--: is(from, wire.Reader)
	--: returns(Number)
	return from:n()
end
function reading.q(from)
	--: is(from, wire.Reader)
	--: returns(Number)
	return from:q()
end
function reading.i(from)
	--: is(from, wire.Reader)
	--: returns(Number)
	return from:i()
end
function reading.u(from)
	--: is(from, wire.Reader)
	--: returns(Number)
	return from:u()
end
function reading.x(from)
	--: is(from, wire.Reader)
	--: returns(wire.Integer64)
	return from:x()
end
function reading.t(from)
	--: is(from, wire.Reader)
	--: returns(wire.Integer64)
	return from:t()
end
function reading.d(from)
	--: is(from, wire.Reader)
	--: returns(Number)
	return from:d()
end
function reading.b(from)
	--: is(from, wire.Reader)
	--: returns(Boolean)
	return from:b()
end
function reading.s(from)
	--: is(from, wire.Reader)
	--: returns(String)
	return from:s()
end
function reading.o(from)
	--: is(from, wire.Reader)
	--: returns(String)
	return from:o()
end
function reading.g(from)
	--: is(from, wire.Reader)
	--: returns(String)
	return from:g()
end
function reading.h(from)
	--: is(from, wire.Reader)
	--: returns(libc.Descriptor)
	return from:h()
end
function reading.ay(from)
	--: is(from, wire.Reader)
	--: returns(String)
	return from:ay()
end
function writing.y(to, value)
	--: is(to, wire.Writer)
	--: is(value, Number)
	--: returns()
	to:y(value)
end
function writing.n(to, value)
	--: is(to, wire.Writer)
	--: is(value, Number)
	--: returns()
	to:n(value)
end
function writing.q(to, value)
	--: is(to, wire.Writer)
	--: is(value, Number)
	--: returns()
	to:q(value)
end
function writing.i(to, value)
	--: is(to, wire.Writer)
	--: is(value, Number)
	--: returns()
	to:i(value)
end
function writing.u(to, value)
	--: is(to, wire.Writer)
	--: is(value, Number)
	--: returns()
	to:u(value)
end
function writing.x(to, value)
	--: is(to, wire.Writer)
	--: is(value, wire.Integer64)
	--: returns()
	to:x(value)
end
function writing.t(to, value)
	--: is(to, wire.Writer)
	--: is(value, wire.Integer64)
	--: returns()
	to:t(value)
end
function writing.d(to, value)
	--: is(to, wire.Writer)
	--: is(value, Number)
	--: returns()
	to:d(value)
end
function writing.b(to, value)
	--: is(to, wire.Writer)
	--: is(value, Boolean)
	--: returns()
	to:b(value)
end
function writing.s(to, value)
	--: is(to, wire.Writer)
	--: is(value, String)
	--: returns()
	to:s(value)
end
function writing.o(to, value)
	--: is(to, wire.Writer)
	--: is(value, String)
	--: returns()
	to:o(value)
end
function writing.g(to, value)
	--: is(to, wire.Writer)
	--: is(value, String)
	--: returns()
	to:g(value)
end
function writing.h(to, value)
	--: is(to, wire.Writer)
	--: is(value, libc.Descriptor)
	--: returns()
	to:h(value)
end
function writing.ay(to, value)
	--: is(to, wire.Writer)
	--: is(value, String)
	--: returns()
	to:ay(value)
end
M.readers, M.writing = reading, writing

local function signature_of(args)
	--: is(args, List(descriptions.Arg))
	--: returns(String)
	local parts = {}
	for place, arg in ipairs(args) do parts[place] = arg.signature end
	return table.concat(parts)
end
M.signature_of = signature_of

local function reader_of(args)
	--: is(args, List(descriptions.Arg))
	--: returns(Function({ wire.Reader }, { List(Value) }))
	return function(from)
		--: is(from, wire.Reader)
		local list = {}
		--: is(list, List(Value))
		for place, arg in ipairs(args) do
			local one, why = types.parse_single_type(arg.signature)
			if not one then error(why or "", 0) end
			list[place] = values.read(from, one)
		end
		return list
	end
end

function M.dynamic(object, interface, callable, arguments, options, done)
	--: is(object, Object)
	--: is(interface, String)
	--: is(callable, descriptions.Callable)
	--: is(arguments, List(Value))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(Value)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	local ask = { interface = interface, member = callable.name, signature = signature_of(callable.inputs), timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, silent = callable.is_silent, write = function(to)
			--: is(to, wire.Writer)
			if #arguments ~= #callable.inputs then error(("%s takes %d arguments, not %d"):format(callable.name, #callable.inputs, #arguments), 0) end
			for place, arg in ipairs(callable.inputs) do
				local one, why = types.parse_single_type(arg.signature)
				local value = arguments[place]
				if not one or not value then error(why or "", 0) end
				values.write(to, one, value)
			end
		end }
	--: is(ask, services.Ask)
	return M.call(object, ask, signature_of(callable.outputs), reader_of(callable.outputs), done)
end

function M.dynamic_signal(object, interface, signal, heard)
	--: is(object, Object)
	--: is(interface, String)
	--: is(signal, descriptions.Signal)
	--: is(heard, Function({ Optional(List(Value)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return M.subscribe_to_signal(object, interface, signal.name, signature_of(signal.args), reader_of(signal.args), heard)
end

return M
