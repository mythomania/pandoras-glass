-- org.mpris.MediaPlayer2.TrackList, made by lua/dbus/from_descriptions/write_modules.lua from data/dbus/org.mpris.MediaPlayer2.TrackList.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
local calls = require("dbus.calls")
local live = require("dbus.mirrored_objects")
local problems = require("dbus.call_errors")
local services = require("dbus.service")
local values = require("dbus.variant_values")
local wire = require("dbus.marshaling")

local NAME = "org.mpris.MediaPlayer2.TrackList"

--: GetTracksMetadataAnswer = { Metadata = List(Map(String, values.Variant)) }
--: TrackListReplacedSignal = { Tracks = List(String), CurrentTrack = String }
--: TrackAddedSignal = { Metadata = Map(String, values.Variant), AfterTrack = String }
--: TrackRemovedSignal = { TrackId = String }
--: TrackMetadataChangedSignal = { TrackId = String, Metadata = Map(String, values.Variant) }
-- Each may be missing: many programs leave out what they don't have, and what isn't of the type that was described is left out here.
--: Properties = { Tracks = Optional(List(String)),
--:     CanEditTracks = Optional(Boolean) }
--: Row = { signature = String, read = Function({ wire.Reader, Properties }, {}) }

local call = {}
local read = {}
local hear = {}
local reading = {}
local writing = {}

function reading.aDsvE(from)
	--: is(from, wire.Reader)
	--: returns(Map(String, values.Variant))
	local map = wire.map(from, calls.readers.s, values.read_variant)
	--: is(map, Map(String, values.Variant))
	return map
end

function reading.aaDsvE(from)
	--: is(from, wire.Reader)
	--: returns(List(Map(String, values.Variant)))
	local list = wire.items(from, 4, reading.aDsvE)
	--: is(list, List(Map(String, values.Variant)))
	return list
end

function reading.ao(from)
	--: is(from, wire.Reader)
	--: returns(List(String))
	local list = wire.items(from, 4, calls.readers.o)
	--: is(list, List(String))
	return list
end

function writing.ao(to, value)
	--: is(to, wire.Writer)
	--: is(value, List(String))
	--: returns()
	wire.write_items(to, 4, value, calls.writing.o)
end

function call.GetTracksMetadata(object, TrackIds, options, done)
	--: is(object, services.ObjectProxy)
	--: is(TrackIds, List(String))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(GetTracksMetadataAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GetTracksMetadata", signature = "ao", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		writing.ao(to, TrackIds)
	end }, "aa{sv}", function(from)
		--: is(from, wire.Reader)
		local all = { Metadata = reading.aaDsvE(from) }
		--: is(all, GetTracksMetadataAnswer)
		return all
	end, done)
end

function call.AddTrack(object, Uri, AfterTrack, SetAsCurrent, options, done)
	--: is(object, services.ObjectProxy)
	--: is(Uri, String)
	--: is(AfterTrack, String)
	--: is(SetAsCurrent, Boolean)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "AddTrack", signature = "sob", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(Uri)
		to:o(AfterTrack)
		to:b(SetAsCurrent)
	end }, "", calls.read_empty_reply, done)
end

function call.RemoveTrack(object, TrackId, options, done)
	--: is(object, services.ObjectProxy)
	--: is(TrackId, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "RemoveTrack", signature = "o", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:o(TrackId)
	end }, "", calls.read_empty_reply, done)
end

function call.GoTo(object, TrackId, options, done)
	--: is(object, services.ObjectProxy)
	--: is(TrackId, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GoTo", signature = "o", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:o(TrackId)
	end }, "", calls.read_empty_reply, done)
end

function hear.TrackListReplaced(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(TrackListReplacedSignal), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "TrackListReplaced", "aoo", function(from)
		--: is(from, wire.Reader)
		local all = { Tracks = reading.ao(from), CurrentTrack = from:o() }
		--: is(all, TrackListReplacedSignal)
		return all
	end, heard)
end

function hear.TrackAdded(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(TrackAddedSignal), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "TrackAdded", "a{sv}o", function(from)
		--: is(from, wire.Reader)
		local all = { Metadata = reading.aDsvE(from), AfterTrack = from:o() }
		--: is(all, TrackAddedSignal)
		return all
	end, heard)
end

function hear.TrackRemoved(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(TrackRemovedSignal), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "TrackRemoved", "o", function(from)
		--: is(from, wire.Reader)
		local all = { TrackId = from:o() }
		--: is(all, TrackRemovedSignal)
		return all
	end, heard)
end

function hear.TrackMetadataChanged(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(TrackMetadataChangedSignal), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "TrackMetadataChanged", "oa{sv}", function(from)
		--: is(from, wire.Reader)
		local all = { TrackId = from:o(), Metadata = reading.aDsvE(from) }
		--: is(all, TrackMetadataChangedSignal)
		return all
	end, heard)
end

function read.Tracks(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(String)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Tracks", "ao", reading.ao, options, done)
end

function read.CanEditTracks(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "CanEditTracks", "b", calls.readers.b, options, done)
end

local ROWS = {
	["Tracks"] = { signature = "ao", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Tracks = reading.ao(from)
	end },
	["CanEditTracks"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.CanEditTracks = from:b()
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
		Tracks = calls.newer(all.Tracks, old.Tracks),
		CanEditTracks = calls.newer(all.CanEditTracks, old.CanEditTracks)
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

return { call = call, read = read, hear = hear, NAME = NAME, follow = follow }
