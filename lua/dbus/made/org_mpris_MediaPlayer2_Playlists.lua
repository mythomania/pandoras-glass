-- org.mpris.MediaPlayer2.Playlists, made by lua/dbus/from_descriptions/write_modules.lua from data/dbus/org.mpris.MediaPlayer2.Playlists.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
local calls = require("dbus.calls")
local libc = require("c.libc")
local live = require("dbus.mirrored_objects")
local problems = require("dbus.call_errors")
local services = require("dbus.service")
local wire = require("dbus.marshaling")

local NAME = "org.mpris.MediaPlayer2.Playlists"

--: Struct_oss = { item1 = String, item2 = String, item3 = String }
--: GetPlaylistsAnswer = { Playlists = List(Struct_oss) }
--: GetPlaylistIconFdAnswer = { MimeType = String, Icon = libc.Descriptor }
--: PlaylistChangedSignal = { Playlist = Struct_oss }
--: Struct_bSossE = { item1 = Boolean, item2 = Struct_oss }
-- Each may be missing: many programs leave out what they don't have, and what isn't of the type that was described is left out here.
--: Properties = { PlaylistCount = Optional(Number),
--:     Orderings = Optional(List(String)),
--:     ActivePlaylist = Optional(Struct_bSossE) }
--: Row = { signature = String, read = Function({ wire.Reader, Properties }, {}) }

local call = {}
local read = {}
local hear = {}
local reading = {}

function reading.SossE(from)
	--: is(from, wire.Reader)
	--: returns(Struct_oss)
	from:struct()
	local struct = { item1 = from:o(), item2 = from:s(), item3 = from:s() }
	--: is(struct, Struct_oss)
	return struct
end

function reading.aSossE(from)
	--: is(from, wire.Reader)
	--: returns(List(Struct_oss))
	local list = wire.items(from, 8, reading.SossE)
	--: is(list, List(Struct_oss))
	return list
end

function reading.as(from)
	--: is(from, wire.Reader)
	--: returns(List(String))
	local list = wire.items(from, 4, calls.readers.s)
	--: is(list, List(String))
	return list
end

function reading.SbSossEE(from)
	--: is(from, wire.Reader)
	--: returns(Struct_bSossE)
	from:struct()
	local struct = { item1 = from:b(), item2 = reading.SossE(from) }
	--: is(struct, Struct_bSossE)
	return struct
end

function call.ActivatePlaylist(object, PlaylistId, options, done)
	--: is(object, services.ObjectProxy)
	--: is(PlaylistId, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "ActivatePlaylist", signature = "o", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:o(PlaylistId)
	end }, "", calls.read_empty_reply, done)
end

function call.GetPlaylists(object, Index, MaxCount, Order, ReverseOrder, options, done)
	--: is(object, services.ObjectProxy)
	--: is(Index, Number)
	--: is(MaxCount, Number)
	--: is(Order, String)
	--: is(ReverseOrder, Boolean)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(GetPlaylistsAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GetPlaylists", signature = "uusb", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:u(Index)
		to:u(MaxCount)
		to:s(Order)
		to:b(ReverseOrder)
	end }, "a(oss)", function(from)
		--: is(from, wire.Reader)
		local all = { Playlists = reading.aSossE(from) }
		--: is(all, GetPlaylistsAnswer)
		return all
	end, done)
end

function call.GetPlaylistIconFd(object, PlaylistId, options, done)
	--: is(object, services.ObjectProxy)
	--: is(PlaylistId, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(GetPlaylistIconFdAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GetPlaylistIconFd", signature = "o", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:o(PlaylistId)
	end }, "sh", function(from)
		--: is(from, wire.Reader)
		local all = { MimeType = from:s(), Icon = from:h() }
		--: is(all, GetPlaylistIconFdAnswer)
		return all
	end, done)
end

function hear.PlaylistChanged(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(PlaylistChangedSignal), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "PlaylistChanged", "(oss)", function(from)
		--: is(from, wire.Reader)
		local all = { Playlist = reading.SossE(from) }
		--: is(all, PlaylistChangedSignal)
		return all
	end, heard)
end

function read.PlaylistCount(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "PlaylistCount", "u", calls.readers.u, options, done)
end

function read.Orderings(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(String)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Orderings", "as", reading.as, options, done)
end

function read.ActivePlaylist(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Struct_bSossE), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "ActivePlaylist", "(b(oss))", reading.SbSossEE, options, done)
end

local ROWS = {
	["PlaylistCount"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.PlaylistCount = from:u()
	end },
	["Orderings"] = { signature = "as", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Orderings = reading.as(from)
	end },
	["ActivePlaylist"] = { signature = "(b(oss))", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.ActivePlaylist = reading.SbSossEE(from)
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
		PlaylistCount = calls.newer(all.PlaylistCount, old.PlaylistCount),
		Orderings = calls.newer(all.Orderings, old.Orderings),
		ActivePlaylist = calls.newer(all.ActivePlaylist, old.ActivePlaylist)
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
