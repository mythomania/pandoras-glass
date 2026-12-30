-- org.mpris.MediaPlayer2.Player, made by lua/dbus/from_descriptions/write_modules.lua from data/dbus/org.mpris.MediaPlayer2.Player.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
-- Nobody is told when these properties change: Position CanControl
local calls = require("dbus.calls")
local libc = require("c.libc")
local live = require("dbus.mirrored_objects")
local problems = require("dbus.call_errors")
local services = require("dbus.service")
local values = require("dbus.variant_values")
local wire = require("dbus.marshaling")

local NAME = "org.mpris.MediaPlayer2.Player"

--: GetArtworkFdAnswer = { MimeType = String, Image = libc.Descriptor }
--: SeekedSignal = { Position = wire.Integer64 }
-- Each may be missing: many programs leave out what they don't have, and what isn't of the type that was described is left out here.
--: Properties = { PlaybackStatus = Optional(String),
--:     LoopStatus = Optional(String),
--:     Rate = Optional(Number),
--:     Shuffle = Optional(Boolean),
--:     Metadata = Optional(Map(String, values.Variant)),
--:     Volume = Optional(Number),
--:     Position = Optional(wire.Integer64),
--:     MinimumRate = Optional(Number),
--:     MaximumRate = Optional(Number),
--:     CanGoNext = Optional(Boolean),
--:     CanGoPrevious = Optional(Boolean),
--:     CanPlay = Optional(Boolean),
--:     CanPause = Optional(Boolean),
--:     CanSeek = Optional(Boolean),
--:     CanControl = Optional(Boolean) }
--: Row = { signature = String, read = Function({ wire.Reader, Properties }, {}) }

local call = {}
local read = {}
local write = {}
local hear = {}
local reading = {}

function reading.aDsvE(from)
	--: is(from, wire.Reader)
	--: returns(Map(String, values.Variant))
	local map = wire.map(from, calls.readers.s, values.read_variant)
	--: is(map, Map(String, values.Variant))
	return map
end

function call.Next(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Next", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "", calls.read_empty_reply, done)
end

function call.Previous(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Previous", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "", calls.read_empty_reply, done)
end

function call.Pause(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Pause", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "", calls.read_empty_reply, done)
end

function call.PlayPause(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "PlayPause", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "", calls.read_empty_reply, done)
end

function call.Stop(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Stop", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "", calls.read_empty_reply, done)
end

function call.Play(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Play", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "", calls.read_empty_reply, done)
end

function call.Seek(object, Offset, options, done)
	--: is(object, services.ObjectProxy)
	--: is(Offset, wire.Integer64)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Seek", signature = "x", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:x(Offset)
	end }, "", calls.read_empty_reply, done)
end

function call.SetPosition(object, TrackId, Position, options, done)
	--: is(object, services.ObjectProxy)
	--: is(TrackId, String)
	--: is(Position, wire.Integer64)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "SetPosition", signature = "ox", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:o(TrackId)
		to:x(Position)
	end }, "", calls.read_empty_reply, done)
end

function call.OpenUri(object, Uri, options, done)
	--: is(object, services.ObjectProxy)
	--: is(Uri, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "OpenUri", signature = "s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(Uri)
	end }, "", calls.read_empty_reply, done)
end

function call.GetArtworkFd(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(GetArtworkFdAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GetArtworkFd", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "sh", function(from)
		--: is(from, wire.Reader)
		local all = { MimeType = from:s(), Image = from:h() }
		--: is(all, GetArtworkFdAnswer)
		return all
	end, done)
end

function hear.Seeked(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(SeekedSignal), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "Seeked", "x", function(from)
		--: is(from, wire.Reader)
		local all = { Position = from:x() }
		--: is(all, SeekedSignal)
		return all
	end, heard)
end

function read.PlaybackStatus(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "PlaybackStatus", "s", calls.readers.s, options, done)
end

function read.LoopStatus(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "LoopStatus", "s", calls.readers.s, options, done)
end

function write.LoopStatus(object, value, options, done)
	--: is(object, services.ObjectProxy)
	--: is(value, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.write(object, NAME, "LoopStatus", "s", function(to)
		--: is(to, wire.Writer)
		to:s(value)
	end, options, done)
end

function read.Rate(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Rate", "d", calls.readers.d, options, done)
end

function write.Rate(object, value, options, done)
	--: is(object, services.ObjectProxy)
	--: is(value, Number)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.write(object, NAME, "Rate", "d", function(to)
		--: is(to, wire.Writer)
		to:d(value)
	end, options, done)
end

function read.Shuffle(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Shuffle", "b", calls.readers.b, options, done)
end

function write.Shuffle(object, value, options, done)
	--: is(object, services.ObjectProxy)
	--: is(value, Boolean)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.write(object, NAME, "Shuffle", "b", function(to)
		--: is(to, wire.Writer)
		to:b(value)
	end, options, done)
end

function read.Metadata(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Map(String, values.Variant)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Metadata", "a{sv}", reading.aDsvE, options, done)
end

function read.Volume(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Volume", "d", calls.readers.d, options, done)
end

function write.Volume(object, value, options, done)
	--: is(object, services.ObjectProxy)
	--: is(value, Number)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.write(object, NAME, "Volume", "d", function(to)
		--: is(to, wire.Writer)
		to:d(value)
	end, options, done)
end

function read.Position(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Position", "x", calls.readers.x, options, done)
end

function read.MinimumRate(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "MinimumRate", "d", calls.readers.d, options, done)
end

function read.MaximumRate(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "MaximumRate", "d", calls.readers.d, options, done)
end

function read.CanGoNext(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "CanGoNext", "b", calls.readers.b, options, done)
end

function read.CanGoPrevious(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "CanGoPrevious", "b", calls.readers.b, options, done)
end

function read.CanPlay(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "CanPlay", "b", calls.readers.b, options, done)
end

function read.CanPause(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "CanPause", "b", calls.readers.b, options, done)
end

function read.CanSeek(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "CanSeek", "b", calls.readers.b, options, done)
end

function read.CanControl(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "CanControl", "b", calls.readers.b, options, done)
end

local ROWS = {
	["PlaybackStatus"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.PlaybackStatus = from:s()
	end },
	["LoopStatus"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.LoopStatus = from:s()
	end },
	["Rate"] = { signature = "d", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Rate = from:d()
	end },
	["Shuffle"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Shuffle = from:b()
	end },
	["Metadata"] = { signature = "a{sv}", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Metadata = reading.aDsvE(from)
	end },
	["Volume"] = { signature = "d", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Volume = from:d()
	end },
	["Position"] = { signature = "x", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Position = from:x()
	end },
	["MinimumRate"] = { signature = "d", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.MinimumRate = from:d()
	end },
	["MaximumRate"] = { signature = "d", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.MaximumRate = from:d()
	end },
	["CanGoNext"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.CanGoNext = from:b()
	end },
	["CanGoPrevious"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.CanGoPrevious = from:b()
	end },
	["CanPlay"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.CanPlay = from:b()
	end },
	["CanPause"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.CanPause = from:b()
	end },
	["CanSeek"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.CanSeek = from:b()
	end },
	["CanControl"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.CanControl = from:b()
	end },
}
--: is(ROWS, Map(String, Row))

local function read_onto(old, from)
	--: is(old, Properties)
	--: is(from, wire.Reader)
	--: returns(Properties)
	local all = {}
	--: is(all, Properties)
	calls.each_property(from, function(name, signature)
		local row = ROWS[name]
		if not row or row.signature ~= signature then return false end
		row.read(from, all)
		return true
	end)
	return {
		PlaybackStatus = calls.newer(all.PlaybackStatus, old.PlaybackStatus),
		LoopStatus = calls.newer(all.LoopStatus, old.LoopStatus),
		Rate = calls.newer(all.Rate, old.Rate),
		Shuffle = calls.newer(all.Shuffle, old.Shuffle),
		Metadata = calls.newer(all.Metadata, old.Metadata),
		Volume = calls.newer(all.Volume, old.Volume),
		Position = calls.newer(all.Position, old.Position),
		MinimumRate = calls.newer(all.MinimumRate, old.MinimumRate),
		MaximumRate = calls.newer(all.MaximumRate, old.MaximumRate),
		CanGoNext = calls.newer(all.CanGoNext, old.CanGoNext),
		CanGoPrevious = calls.newer(all.CanGoPrevious, old.CanGoPrevious),
		CanPlay = calls.newer(all.CanPlay, old.CanPlay),
		CanPause = calls.newer(all.CanPause, old.CanPause),
		CanSeek = calls.newer(all.CanSeek, old.CanSeek),
		CanControl = calls.newer(all.CanControl, old.CanControl)
	}
end

-- All of its properties, now and whenever some change (dbus.mirrored_objects).
local function follow(object, options, tell)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(tell, Function({ Optional(Properties), Optional(problems.Problem) }, {}))
	--: returns(live.MirrorSubscription)
	local none = {}
	--: is(none, Properties)
	return live.mirror_typed_properties(object, NAME, options, none, read_onto, tell)
end

return { call = call, read = read, write = write, hear = hear, NAME = NAME, follow = follow }
