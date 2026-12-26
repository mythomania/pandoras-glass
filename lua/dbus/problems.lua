-- Why something asked of a program on a bus didn't work.
--
--   problems.of(name, text, known) -> a Problem from an error that arrived. known: kinds of the errors of that program (notes, below)
--   problems.new(kind, text) -> one that was found on this side
--
-- A Problem: kind, one of
--     not_now    it can do this, but not at the moment, such as with a radio that is off
--     absent     nobody has that name on the bus, and nothing could be started for it
--     missing    the program is there, but has no such object, interface, member or property
--     not_allowed   whoever runs this program may not
--     must_ask   it may, if the person is asked for a password first, which the caller didn't allow (may_ask in a Request)
--     misused    what was sent isn't what it takes
--     unfit      what came back isn't what its description says
--     gone       the program went away before it answered
--     late       no answer came in the time that the caller gave
--     lost       the connection to the bus ended
--     failed     anything else
--   name: that of the error, if it came from the bus or the program. text: for a person, and not always there ("")
--   is_done: "no" if nothing was done, "unknown" if it may have been: whoever tries again may do it twice
--
-- Descriptions don't say which errors there are, let alone what they mean. The table below has those of the bus itself and of the
-- libraries that most programs answer with. What the errors of one program mean is said in its notes (dbus.notes).
local M = {}

--: Problem = { kind = String, name = Optional(String), text = String, is_done = String }

local BUS = "org.freedesktop.DBus.Error."

-- dbus 1.16, dbus/dbus-protocol.h; gio/gdbuserror.h; systemd 262, bus-common-errors.h; polkit 126.
local KINDS = {
	[BUS .. "ServiceUnknown"] = "absent", [BUS .. "NameHasNoOwner"] = "absent",
	[BUS .. "UnknownMethod"] = "missing", [BUS .. "UnknownObject"] = "missing", [BUS .. "UnknownInterface"] = "missing",
	[BUS .. "UnknownProperty"] = "missing", [BUS .. "NotSupported"] = "missing",
	[BUS .. "AccessDenied"] = "not_allowed", [BUS .. "AuthFailed"] = "not_allowed", [BUS .. "PropertyReadOnly"] = "not_allowed",
	[BUS .. "InteractiveAuthorizationRequired"] = "must_ask",
	[BUS .. "InvalidArgs"] = "misused", [BUS .. "InvalidSignature"] = "misused",
	[BUS .. "LimitsExceeded"] = "not_now", [BUS .. "NoMemory"] = "not_now",
	[BUS .. "NoReply"] = "gone", [BUS .. "Disconnected"] = "gone",
	["org.freedesktop.PolicyKit1.Error.NotAuthorized"] = "not_allowed",
}
--: is(KINDS, Map(String, String))

function M.of(name, text, known)
	--: is(name, String)
	--: is(text, String)
	--: is(known, Map(String, String))
	-- Spawn.ServiceNotFound, Spawn.ChildExited and others.
	local kind = known[name] or KINDS[name] or name:find(BUS .. "Spawn.", 1, true) == 1 and "absent" or "failed"
	return { kind = kind, name = name, text = text, is_done = (kind == "failed" or kind == "gone") and "unknown" or "no" }
end
--: is_function(M.of, { String, String, Map(String, String) }, { Problem })

function M.new(kind, text)
	--: is(kind, String)
	--: is(text, String)
	local is_open = kind == "late" or kind == "lost" or kind == "gone" or kind == "unfit"
	return { kind = kind, text = text, is_done = is_open and "unknown" or "no", name = nil }
end
--: is_function(M.new, { String, String }, { Problem })

return M
