-- org.freedesktop.home1.Home, made by lua/dbus/from_descriptions/write_modules.lua from data/dbus/org.freedesktop.home1.Home.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
-- Nobody is told when these properties change: State
local calls = require("dbus.calls")
local libc = require("c.libc")
local live = require("dbus.mirrored_objects")
local problems = require("dbus.call_errors")
local services = require("dbus.service")
local wire = require("dbus.marshaling")

local NAME = "org.freedesktop.home1.Home"

--: AcquireAnswer = { send_fd = libc.Descriptor }
--: RefAnswer = { send_fd = libc.Descriptor }
--: RefUnrestrictedAnswer = { send_fd = libc.Descriptor }
--: Struct_suusss = { item1 = String, item2 = Number, item3 = Number, item4 = String, item5 = String, item6 = String }
--: Struct_sb = { item1 = String, item2 = Boolean }
-- Each may be missing: many programs leave out what they don't have, and what isn't of the type that was described is left out here.
--: Properties = { UserName = Optional(String),
--:     UID = Optional(Number),
--:     UnixRecord = Optional(Struct_suusss),
--:     State = Optional(String),
--:     UserRecord = Optional(Struct_sb) }
--: Row = { signature = String, read = Function({ wire.Reader, Properties }, {}) }

local call = {}
local read = {}
local reading = {}
local writing = {}

function reading.SsuusssE(from)
	--: is(from, wire.Reader)
	--: returns(Struct_suusss)
	from:struct()
	local struct = { item1 = from:s(), item2 = from:u(), item3 = from:u(), item4 = from:s(), item5 = from:s(), item6 = from:s() }
	--: is(struct, Struct_suusss)
	return struct
end

function reading.SsbE(from)
	--: is(from, wire.Reader)
	--: returns(Struct_sb)
	from:struct()
	local struct = { item1 = from:s(), item2 = from:b() }
	--: is(struct, Struct_sb)
	return struct
end

function writing.aDshE(to, value)
	--: is(to, wire.Writer)
	--: is(value, Map(String, libc.Descriptor))
	--: returns()
	wire.write_map(to, value, calls.writing.s, calls.writing.h)
end

function call.Activate(object, secret, options, done)
	--: is(object, services.ObjectProxy)
	--: is(secret, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Activate", signature = "s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(secret)
	end }, "", calls.read_empty_reply, done)
end

function call.ActivateIfReferenced(object, secret, options, done)
	--: is(object, services.ObjectProxy)
	--: is(secret, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "ActivateIfReferenced", signature = "s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(secret)
	end }, "", calls.read_empty_reply, done)
end

function call.Deactivate(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Deactivate", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "", calls.read_empty_reply, done)
end

function call.Unregister(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Unregister", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "", calls.read_empty_reply, done)
end

function call.Realize(object, secret, options, done)
	--: is(object, services.ObjectProxy)
	--: is(secret, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Realize", signature = "s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(secret)
	end }, "", calls.read_empty_reply, done)
end

function call.Remove(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Remove", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "", calls.read_empty_reply, done)
end

function call.Fixate(object, secret, options, done)
	--: is(object, services.ObjectProxy)
	--: is(secret, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Fixate", signature = "s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(secret)
	end }, "", calls.read_empty_reply, done)
end

function call.Authenticate(object, secret, options, done)
	--: is(object, services.ObjectProxy)
	--: is(secret, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Authenticate", signature = "s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(secret)
	end }, "", calls.read_empty_reply, done)
end

function call.Update(object, user_record, options, done)
	--: is(object, services.ObjectProxy)
	--: is(user_record, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Update", signature = "s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(user_record)
	end }, "", calls.read_empty_reply, done)
end

function call.UpdateEx(object, user_record, blobs, flags, options, done)
	--: is(object, services.ObjectProxy)
	--: is(user_record, String)
	--: is(blobs, Map(String, libc.Descriptor))
	--: is(flags, wire.Integer64)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "UpdateEx", signature = "sa{sh}t", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(user_record)
		writing.aDshE(to, blobs)
		to:t(flags)
	end }, "", calls.read_empty_reply, done)
end

function call.Resize(object, size, secret, options, done)
	--: is(object, services.ObjectProxy)
	--: is(size, wire.Integer64)
	--: is(secret, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Resize", signature = "ts", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:t(size)
		to:s(secret)
	end }, "", calls.read_empty_reply, done)
end

function call.ChangePassword(object, new_secret, old_secret, options, done)
	--: is(object, services.ObjectProxy)
	--: is(new_secret, String)
	--: is(old_secret, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "ChangePassword", signature = "ss", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(new_secret)
		to:s(old_secret)
	end }, "", calls.read_empty_reply, done)
end

function call.Lock(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Lock", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "", calls.read_empty_reply, done)
end

function call.Unlock(object, secret, options, done)
	--: is(object, services.ObjectProxy)
	--: is(secret, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Unlock", signature = "s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(secret)
	end }, "", calls.read_empty_reply, done)
end

function call.Acquire(object, secret, please_suspend, options, done)
	--: is(object, services.ObjectProxy)
	--: is(secret, String)
	--: is(please_suspend, Boolean)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(AcquireAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Acquire", signature = "sb", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(secret)
		to:b(please_suspend)
	end }, "h", function(from)
		--: is(from, wire.Reader)
		local all = { send_fd = from:h() }
		--: is(all, AcquireAnswer)
		return all
	end, done)
end

function call.Ref(object, please_suspend, options, done)
	--: is(object, services.ObjectProxy)
	--: is(please_suspend, Boolean)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(RefAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Ref", signature = "b", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:b(please_suspend)
	end }, "h", function(from)
		--: is(from, wire.Reader)
		local all = { send_fd = from:h() }
		--: is(all, RefAnswer)
		return all
	end, done)
end

function call.RefUnrestricted(object, please_suspend, options, done)
	--: is(object, services.ObjectProxy)
	--: is(please_suspend, Boolean)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(RefUnrestrictedAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "RefUnrestricted", signature = "b", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:b(please_suspend)
	end }, "h", function(from)
		--: is(from, wire.Reader)
		local all = { send_fd = from:h() }
		--: is(all, RefUnrestrictedAnswer)
		return all
	end, done)
end

function call.Release(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Release", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "", calls.read_empty_reply, done)
end

function read.UserName(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "UserName", "s", calls.readers.s, options, done)
end

function read.UID(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "UID", "u", calls.readers.u, options, done)
end

function read.UnixRecord(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Struct_suusss), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "UnixRecord", "(suusss)", reading.SsuusssE, options, done)
end

function read.State(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "State", "s", calls.readers.s, options, done)
end

function read.UserRecord(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Struct_sb), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "UserRecord", "(sb)", reading.SsbE, options, done)
end

local ROWS = {
	["UserName"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.UserName = from:s()
	end },
	["UID"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.UID = from:u()
	end },
	["UnixRecord"] = { signature = "(suusss)", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.UnixRecord = reading.SsuusssE(from)
	end },
	["State"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.State = from:s()
	end },
	["UserRecord"] = { signature = "(sb)", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.UserRecord = reading.SsbE(from)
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
		UserName = calls.newer(all.UserName, old.UserName),
		UID = calls.newer(all.UID, old.UID),
		UnixRecord = calls.newer(all.UnixRecord, old.UnixRecord),
		State = calls.newer(all.State, old.State),
		UserRecord = calls.newer(all.UserRecord, old.UserRecord)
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

return { call = call, read = read, NAME = NAME, follow = follow }
