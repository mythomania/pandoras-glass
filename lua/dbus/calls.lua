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
--   All but follow return a function that stops it; follow is that of dbus.live, and returns { again, stop }.
--   The functions below are for what is only known while the program runs:
--   calls.dynamic(object, interface, callable, arguments, options, done) -> stop. callable: one of a description. arguments: values
--     (dbus.values) for its inputs; done(list of values for its outputs, problem)
--   calls.dynamic_signal(object, interface, signal, heard) -> stop: heard(list of values, problem, path)
--
-- What isn't as described is the problem "unfit": a wrong description can't put a value of another type anywhere.
local descriptions = require("dbus.description")
local libc = require("c.libc")
local messages = require("dbus.messages")
local problems = require("dbus.problems")
local services = require("dbus.service")
local types = require("dbus.types")
local values = require("dbus.values")
local wire = require("dbus.wire")

local M = {}

--: local Object = services.Object
--: local Value = values.Value

local function take(got, signature, read)
	--: is(got, messages.Got)
	--: is(signature, String)
	local sent = got.message.signature
	if sent ~= signature then return nil, problems.new("unfit", ("it sent %q, but its description says %q"):format(sent, signature)) end
	local result, why = attempt(function() return read(got.body) end)
	if result == nil then return nil, problems.new("unfit", why or "") end
	return result, nil
end

function M.call(object, ask, returns, read, done)
	--: is(object, Object)
	--: is(ask, services.Ask)
	return object.call(ask, function(got, problem)
		if not got then return done(nil, problem) end
		done(take(got, returns, read))
	end)
end

function M.read(object, interface, property, signature, read, options, done)
	--: is(object, Object)
	--: is(signature, String)
	--: is(options, services.Options)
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

function M.hear(object, interface, member, signature, read, heard)
	--: is(object, Object)
	--: is(member, String)
	return object.hear(interface, member, function(got, problem)
		if not got then return heard(nil, problem) end
		heard(take(got, signature, read))
	end)
end

function M.write(object, interface, property, signature, write, options, done)
	--: is(object, Object)
	--: is(interface, String)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(Nothing), Optional(problems.Problem) }, {}))
	return object.write(interface, property, signature, write, options, function(got, problem)
		if not got then return done(nil, problem) end
		done(take(got, "", M.nothing))
	end)
end

-- What comes back from a call that has no results, and how nothing is read and written.
--: Nothing = { is_done = Boolean }
function M.nothing(_)
	local nothing = { is_done = true }
	--: is(nothing, Nothing)
	return nothing
end
function M.write_nothing(_) end

-- Goes through a dictionary of properties, a{sv}. f(name, signature) reads the value that comes next, or returns false; then it is
-- passed over.
function M.each_property(from, f)
	--: is(from, wire.Reader)
	--: is(f, Function({ String, String }, { Boolean }))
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
	return from:y()
end
--: is_function(reading.y, { wire.Reader }, { Number })
function reading.n(from)
	--: is(from, wire.Reader)
	return from:n()
end
--: is_function(reading.n, { wire.Reader }, { Number })
function reading.q(from)
	--: is(from, wire.Reader)
	return from:q()
end
--: is_function(reading.q, { wire.Reader }, { Number })
function reading.i(from)
	--: is(from, wire.Reader)
	return from:i()
end
--: is_function(reading.i, { wire.Reader }, { Number })
function reading.u(from)
	--: is(from, wire.Reader)
	return from:u()
end
--: is_function(reading.u, { wire.Reader }, { Number })
function reading.x(from)
	--: is(from, wire.Reader)
	return from:x()
end
--: is_function(reading.x, { wire.Reader }, { wire.Whole })
function reading.t(from)
	--: is(from, wire.Reader)
	return from:t()
end
--: is_function(reading.t, { wire.Reader }, { wire.Whole })
function reading.d(from)
	--: is(from, wire.Reader)
	return from:d()
end
--: is_function(reading.d, { wire.Reader }, { Number })
function reading.b(from)
	--: is(from, wire.Reader)
	return from:b()
end
--: is_function(reading.b, { wire.Reader }, { Boolean })
function reading.s(from)
	--: is(from, wire.Reader)
	return from:s()
end
--: is_function(reading.s, { wire.Reader }, { String })
function reading.o(from)
	--: is(from, wire.Reader)
	return from:o()
end
--: is_function(reading.o, { wire.Reader }, { String })
function reading.g(from)
	--: is(from, wire.Reader)
	return from:g()
end
--: is_function(reading.g, { wire.Reader }, { String })
function reading.h(from)
	--: is(from, wire.Reader)
	return from:h()
end
--: is_function(reading.h, { wire.Reader }, { libc.Descriptor })
function reading.ay(from)
	--: is(from, wire.Reader)
	return from:ay()
end
--: is_function(reading.ay, { wire.Reader }, { String })
function writing.y(to, value)
	--: is(to, wire.Writer)
	--: is(value, Number)
	to:y(value)
end
function writing.n(to, value)
	--: is(to, wire.Writer)
	--: is(value, Number)
	to:n(value)
end
function writing.q(to, value)
	--: is(to, wire.Writer)
	--: is(value, Number)
	to:q(value)
end
function writing.i(to, value)
	--: is(to, wire.Writer)
	--: is(value, Number)
	to:i(value)
end
function writing.u(to, value)
	--: is(to, wire.Writer)
	--: is(value, Number)
	to:u(value)
end
function writing.x(to, value)
	--: is(to, wire.Writer)
	--: is(value, wire.Whole)
	to:x(value)
end
function writing.t(to, value)
	--: is(to, wire.Writer)
	--: is(value, wire.Whole)
	to:t(value)
end
function writing.d(to, value)
	--: is(to, wire.Writer)
	--: is(value, Number)
	to:d(value)
end
function writing.b(to, value)
	--: is(to, wire.Writer)
	--: is(value, Boolean)
	to:b(value)
end
function writing.s(to, value)
	--: is(to, wire.Writer)
	--: is(value, String)
	to:s(value)
end
function writing.o(to, value)
	--: is(to, wire.Writer)
	--: is(value, String)
	to:o(value)
end
function writing.g(to, value)
	--: is(to, wire.Writer)
	--: is(value, String)
	to:g(value)
end
function writing.h(to, value)
	--: is(to, wire.Writer)
	--: is(value, libc.Descriptor)
	to:h(value)
end
function writing.ay(to, value)
	--: is(to, wire.Writer)
	--: is(value, String)
	to:ay(value)
end
M.reading, M.writing = reading, writing

local function signature_of(args)
	--: is(args, List(descriptions.Arg))
	local parts = {}
	for place, arg in ipairs(args) do parts[place] = arg.signature end
	return table.concat(parts)
end
M.signature_of = signature_of

local function reader_of(args)
	--: is(args, List(descriptions.Arg))
	return function(from)
		--: is(from, wire.Reader)
		local list = {}
		--: is(list, List(Value))
		for place, arg in ipairs(args) do
			local one, why = types.one(arg.signature)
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
	--: is(options, services.Options)
	--: is(done, Function({ Optional(List(Value)), Optional(problems.Problem) }, {}))
	local ask = { interface = interface, member = callable.name, signature = signature_of(callable.inputs), within = options.within, no_start = options.no_start,
		may_ask = options.may_ask, silent = callable.is_silent, write = function(to)
			--: is(to, wire.Writer)
			if #arguments ~= #callable.inputs then error(("%s takes %d arguments, not %d"):format(callable.name, #callable.inputs, #arguments), 0) end
			for place, arg in ipairs(callable.inputs) do
				local one, why = types.one(arg.signature)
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
	return M.hear(object, interface, signal.name, signature_of(signal.args), reader_of(signal.args), heard)
end

return M
