-- org.freedesktop.home1.Manager, made by lua/dbus/from_descriptions/write_modules.lua from data/dbus/org.freedesktop.home1.Manager.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
local calls = require("dbus.calls")
local libc = require("c.libc")
local live = require("dbus.mirrored_objects")
local problems = require("dbus.call_errors")
local services = require("dbus.service")
local wire = require("dbus.marshaling")

local NAME = "org.freedesktop.home1.Manager"

--: GetHomeByNameAnswer = { uid = Number, home_state = String, gid = Number, real_name = String, home_directory = String, shell = String, bus_path = String }
--: GetHomeByUIDAnswer = { user_name = String, home_state = String, gid = Number, real_name = String, home_directory = String, shell = String, bus_path = String }
--: GetUserRecordByNameAnswer = { user_record = String, incomplete = Boolean, bus_path = String }
--: GetUserRecordByUIDAnswer = { user_record = String, incomplete = Boolean, bus_path = String }
--: Struct_susussso = { item1 = String, item2 = Number, item3 = String, item4 = Number, item5 = String, item6 = String, item7 = String, item8 = String }
--: ListHomesAnswer = { home_areas = List(Struct_susussso) }
--: AcquireHomeAnswer = { send_fd = libc.Descriptor }
--: RefHomeAnswer = { send_fd = libc.Descriptor }
--: RefHomeUnrestrictedAnswer = { send_fd = libc.Descriptor }
--: Struct_sst = { item1 = String, item2 = String, item3 = wire.Integer64 }
--: ListSigningKeysAnswer = { keys = List(Struct_sst) }
--: GetSigningKeyAnswer = { der = String, flags = wire.Integer64 }
--: Struct_sso = { item1 = String, item2 = String, item3 = String }
-- Each may be missing: many programs leave out what they don't have, and what isn't of the type that was described is left out here.
--: Properties = { AutoLogin = Optional(List(Struct_sso)) }
--: Row = { signature = String, read = Function({ wire.Reader, Properties }, {}) }

local call = {}
local read = {}
local reading = {}
local writing = {}

function reading.SsususssoE(from)
	--: is(from, wire.Reader)
	--: returns(Struct_susussso)
	from:struct()
	local struct = { item1 = from:s(), item2 = from:u(), item3 = from:s(), item4 = from:u(), item5 = from:s(), item6 = from:s(), item7 = from:s(), item8 = from:o() }
	--: is(struct, Struct_susussso)
	return struct
end

function reading.aSsususssoE(from)
	--: is(from, wire.Reader)
	--: returns(List(Struct_susussso))
	local list = wire.items(from, 8, reading.SsususssoE)
	--: is(list, List(Struct_susussso))
	return list
end

function reading.SsstE(from)
	--: is(from, wire.Reader)
	--: returns(Struct_sst)
	from:struct()
	local struct = { item1 = from:s(), item2 = from:s(), item3 = from:t() }
	--: is(struct, Struct_sst)
	return struct
end

function reading.aSsstE(from)
	--: is(from, wire.Reader)
	--: returns(List(Struct_sst))
	local list = wire.items(from, 8, reading.SsstE)
	--: is(list, List(Struct_sst))
	return list
end

function reading.SssoE(from)
	--: is(from, wire.Reader)
	--: returns(Struct_sso)
	from:struct()
	local struct = { item1 = from:s(), item2 = from:s(), item3 = from:o() }
	--: is(struct, Struct_sso)
	return struct
end

function reading.aSssoE(from)
	--: is(from, wire.Reader)
	--: returns(List(Struct_sso))
	local list = wire.items(from, 8, reading.SssoE)
	--: is(list, List(Struct_sso))
	return list
end

function writing.aDshE(to, value)
	--: is(to, wire.Writer)
	--: is(value, Map(String, libc.Descriptor))
	--: returns()
	wire.write_map(to, value, calls.writing.s, calls.writing.h)
end

function call.GetHomeByName(object, user_name, options, done)
	--: is(object, services.ObjectProxy)
	--: is(user_name, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(GetHomeByNameAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GetHomeByName", signature = "s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(user_name)
	end }, "usussso", function(from)
		--: is(from, wire.Reader)
		local all = { uid = from:u(), home_state = from:s(), gid = from:u(), real_name = from:s(), home_directory = from:s(), shell = from:s(), bus_path = from:o() }
		--: is(all, GetHomeByNameAnswer)
		return all
	end, done)
end

function call.GetHomeByUID(object, uid, options, done)
	--: is(object, services.ObjectProxy)
	--: is(uid, Number)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(GetHomeByUIDAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GetHomeByUID", signature = "u", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:u(uid)
	end }, "ssussso", function(from)
		--: is(from, wire.Reader)
		local all = { user_name = from:s(), home_state = from:s(), gid = from:u(), real_name = from:s(), home_directory = from:s(), shell = from:s(), bus_path = from:o() }
		--: is(all, GetHomeByUIDAnswer)
		return all
	end, done)
end

function call.GetUserRecordByName(object, user_name, options, done)
	--: is(object, services.ObjectProxy)
	--: is(user_name, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(GetUserRecordByNameAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GetUserRecordByName", signature = "s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(user_name)
	end }, "sbo", function(from)
		--: is(from, wire.Reader)
		local all = { user_record = from:s(), incomplete = from:b(), bus_path = from:o() }
		--: is(all, GetUserRecordByNameAnswer)
		return all
	end, done)
end

function call.GetUserRecordByUID(object, uid, options, done)
	--: is(object, services.ObjectProxy)
	--: is(uid, Number)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(GetUserRecordByUIDAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GetUserRecordByUID", signature = "u", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:u(uid)
	end }, "sbo", function(from)
		--: is(from, wire.Reader)
		local all = { user_record = from:s(), incomplete = from:b(), bus_path = from:o() }
		--: is(all, GetUserRecordByUIDAnswer)
		return all
	end, done)
end

function call.ListHomes(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(ListHomesAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "ListHomes", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "a(susussso)", function(from)
		--: is(from, wire.Reader)
		local all = { home_areas = reading.aSsususssoE(from) }
		--: is(all, ListHomesAnswer)
		return all
	end, done)
end

function call.ActivateHome(object, user_name, secret, options, done)
	--: is(object, services.ObjectProxy)
	--: is(user_name, String)
	--: is(secret, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "ActivateHome", signature = "ss", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(user_name)
		to:s(secret)
	end }, "", calls.read_empty_reply, done)
end

function call.ActivateHomeIfReferenced(object, user_name, secret, options, done)
	--: is(object, services.ObjectProxy)
	--: is(user_name, String)
	--: is(secret, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "ActivateHomeIfReferenced", signature = "ss", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(user_name)
		to:s(secret)
	end }, "", calls.read_empty_reply, done)
end

function call.DeactivateHome(object, user_name, options, done)
	--: is(object, services.ObjectProxy)
	--: is(user_name, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "DeactivateHome", signature = "s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(user_name)
	end }, "", calls.read_empty_reply, done)
end

function call.RegisterHome(object, user_record, options, done)
	--: is(object, services.ObjectProxy)
	--: is(user_record, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "RegisterHome", signature = "s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(user_record)
	end }, "", calls.read_empty_reply, done)
end

function call.AdoptHome(object, image_path, flags, options, done)
	--: is(object, services.ObjectProxy)
	--: is(image_path, String)
	--: is(flags, wire.Integer64)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "AdoptHome", signature = "st", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(image_path)
		to:t(flags)
	end }, "", calls.read_empty_reply, done)
end

function call.UnregisterHome(object, user_name, options, done)
	--: is(object, services.ObjectProxy)
	--: is(user_name, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "UnregisterHome", signature = "s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(user_name)
	end }, "", calls.read_empty_reply, done)
end

function call.CreateHome(object, user_record, options, done)
	--: is(object, services.ObjectProxy)
	--: is(user_record, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "CreateHome", signature = "s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(user_record)
	end }, "", calls.read_empty_reply, done)
end

function call.CreateHomeEx(object, user_record, blobs, flags, options, done)
	--: is(object, services.ObjectProxy)
	--: is(user_record, String)
	--: is(blobs, Map(String, libc.Descriptor))
	--: is(flags, wire.Integer64)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "CreateHomeEx", signature = "sa{sh}t", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(user_record)
		writing.aDshE(to, blobs)
		to:t(flags)
	end }, "", calls.read_empty_reply, done)
end

function call.RealizeHome(object, user_name, secret, options, done)
	--: is(object, services.ObjectProxy)
	--: is(user_name, String)
	--: is(secret, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "RealizeHome", signature = "ss", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(user_name)
		to:s(secret)
	end }, "", calls.read_empty_reply, done)
end

function call.RemoveHome(object, user_name, options, done)
	--: is(object, services.ObjectProxy)
	--: is(user_name, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "RemoveHome", signature = "s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(user_name)
	end }, "", calls.read_empty_reply, done)
end

function call.FixateHome(object, user_name, secret, options, done)
	--: is(object, services.ObjectProxy)
	--: is(user_name, String)
	--: is(secret, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "FixateHome", signature = "ss", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(user_name)
		to:s(secret)
	end }, "", calls.read_empty_reply, done)
end

function call.AuthenticateHome(object, user_name, secret, options, done)
	--: is(object, services.ObjectProxy)
	--: is(user_name, String)
	--: is(secret, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "AuthenticateHome", signature = "ss", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(user_name)
		to:s(secret)
	end }, "", calls.read_empty_reply, done)
end

function call.UpdateHome(object, user_record, options, done)
	--: is(object, services.ObjectProxy)
	--: is(user_record, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "UpdateHome", signature = "s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(user_record)
	end }, "", calls.read_empty_reply, done)
end

function call.UpdateHomeEx(object, user_record, blobs, flags, options, done)
	--: is(object, services.ObjectProxy)
	--: is(user_record, String)
	--: is(blobs, Map(String, libc.Descriptor))
	--: is(flags, wire.Integer64)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "UpdateHomeEx", signature = "sa{sh}t", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(user_record)
		writing.aDshE(to, blobs)
		to:t(flags)
	end }, "", calls.read_empty_reply, done)
end

function call.ResizeHome(object, user_name, size, secret, options, done)
	--: is(object, services.ObjectProxy)
	--: is(user_name, String)
	--: is(size, wire.Integer64)
	--: is(secret, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "ResizeHome", signature = "sts", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(user_name)
		to:t(size)
		to:s(secret)
	end }, "", calls.read_empty_reply, done)
end

function call.ChangePasswordHome(object, user_name, new_secret, old_secret, options, done)
	--: is(object, services.ObjectProxy)
	--: is(user_name, String)
	--: is(new_secret, String)
	--: is(old_secret, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "ChangePasswordHome", signature = "sss", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(user_name)
		to:s(new_secret)
		to:s(old_secret)
	end }, "", calls.read_empty_reply, done)
end

function call.LockHome(object, user_name, options, done)
	--: is(object, services.ObjectProxy)
	--: is(user_name, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "LockHome", signature = "s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(user_name)
	end }, "", calls.read_empty_reply, done)
end

function call.UnlockHome(object, user_name, secret, options, done)
	--: is(object, services.ObjectProxy)
	--: is(user_name, String)
	--: is(secret, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "UnlockHome", signature = "ss", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(user_name)
		to:s(secret)
	end }, "", calls.read_empty_reply, done)
end

function call.AcquireHome(object, user_name, secret, please_suspend, options, done)
	--: is(object, services.ObjectProxy)
	--: is(user_name, String)
	--: is(secret, String)
	--: is(please_suspend, Boolean)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(AcquireHomeAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "AcquireHome", signature = "ssb", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(user_name)
		to:s(secret)
		to:b(please_suspend)
	end }, "h", function(from)
		--: is(from, wire.Reader)
		local all = { send_fd = from:h() }
		--: is(all, AcquireHomeAnswer)
		return all
	end, done)
end

function call.RefHome(object, user_name, please_suspend, options, done)
	--: is(object, services.ObjectProxy)
	--: is(user_name, String)
	--: is(please_suspend, Boolean)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(RefHomeAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "RefHome", signature = "sb", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(user_name)
		to:b(please_suspend)
	end }, "h", function(from)
		--: is(from, wire.Reader)
		local all = { send_fd = from:h() }
		--: is(all, RefHomeAnswer)
		return all
	end, done)
end

function call.RefHomeUnrestricted(object, user_name, please_suspend, options, done)
	--: is(object, services.ObjectProxy)
	--: is(user_name, String)
	--: is(please_suspend, Boolean)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(RefHomeUnrestrictedAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "RefHomeUnrestricted", signature = "sb", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(user_name)
		to:b(please_suspend)
	end }, "h", function(from)
		--: is(from, wire.Reader)
		local all = { send_fd = from:h() }
		--: is(all, RefHomeUnrestrictedAnswer)
		return all
	end, done)
end

function call.ReleaseHome(object, user_name, options, done)
	--: is(object, services.ObjectProxy)
	--: is(user_name, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "ReleaseHome", signature = "s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(user_name)
	end }, "", calls.read_empty_reply, done)
end

function call.ListSigningKeys(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(ListSigningKeysAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "ListSigningKeys", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "a(sst)", function(from)
		--: is(from, wire.Reader)
		local all = { keys = reading.aSsstE(from) }
		--: is(all, ListSigningKeysAnswer)
		return all
	end, done)
end

function call.GetSigningKey(object, name, options, done)
	--: is(object, services.ObjectProxy)
	--: is(name, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(GetSigningKeyAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GetSigningKey", signature = "s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(name)
	end }, "st", function(from)
		--: is(from, wire.Reader)
		local all = { der = from:s(), flags = from:t() }
		--: is(all, GetSigningKeyAnswer)
		return all
	end, done)
end

function call.AddSigningKey(object, name, pem, flags, options, done)
	--: is(object, services.ObjectProxy)
	--: is(name, String)
	--: is(pem, String)
	--: is(flags, wire.Integer64)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "AddSigningKey", signature = "sst", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(name)
		to:s(pem)
		to:t(flags)
	end }, "", calls.read_empty_reply, done)
end

function call.RemoveSigningKey(object, name, flags, options, done)
	--: is(object, services.ObjectProxy)
	--: is(name, String)
	--: is(flags, wire.Integer64)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "RemoveSigningKey", signature = "st", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(name)
		to:t(flags)
	end }, "", calls.read_empty_reply, done)
end

function call.LockAllHomes(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "LockAllHomes", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "", calls.read_empty_reply, done)
end

function call.DeactivateAllHomes(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "DeactivateAllHomes", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "", calls.read_empty_reply, done)
end

function call.Rebalance(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Rebalance", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "", calls.read_empty_reply, done)
end

function read.AutoLogin(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(Struct_sso)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "AutoLogin", "a(sso)", reading.aSssoE, options, done)
end

local ROWS = {
	["AutoLogin"] = { signature = "a(sso)", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.AutoLogin = reading.aSssoE(from)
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
		AutoLogin = calls.newer(all.AutoLogin, old.AutoLogin)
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
