-- What is known of single programs that their descriptions don't say, written by hand. Everything else in dbus/ works without it, and
-- knows no program.
--
--   notes(name) -> the Notes of the program with that name on the bus; empty ones if there are none
--   errors: what its errors mean, as kinds of dbus.problems. One that isn't here is "failed", which is right for most
--
-- The names are those in bluez 5.87, iwd 3.12, NetworkManager 1.58, udisks 2.11.2 and systemd 262; what they mean is from the documentation of each.
--: Notes = { errors = Map(String, String) }

local function errors(before, kinds)
	--: is(before, String)
	--: is(kinds, Map(String, String))
	local all = {}
	--: is(all, Map(String, String))
	for kind, names in pairs(kinds) do
		for name in names:gmatch("%S+") do all[before .. name] = kind end
	end
	return { errors = all }
end
--: is_function(errors, { String, Map(String, String) }, { Notes })

local NOTES = {
	["org.bluez"] = errors("org.bluez.Error.", {
		not_now = "NotReady InProgress Busy NotConnected NotAvailable AlreadyConnected AgentNotAvailable",
		missing = "DoesNotExist NoSuchAdapter NotSupported Unsupported",
		not_allowed = "NotAuthorized NotPermitted Blocked",
		misused = "InvalidArguments InvalidArgs InvalidOffset InvalidValueLength" }),
	["net.connman.iwd"] = errors("net.connman.iwd.", {
		not_now = "Busy InProgress NotAvailable NotConnected Timeout Aborted",
		missing = "NotSupported NotImplemented NotFound NotConfigured NoAgent",
		not_allowed = "PermissionDenied",
		misused = "InvalidArguments InvalidFormat" }),
	["org.freedesktop.NetworkManager"] = errors("org.freedesktop.NetworkManager.", {
		not_now = "Device.NotAllowed Device.NotActive ConnectionNotActive ConnectionNotAvailable",
		not_allowed = "PermissionDenied Settings.PermissionDenied",
		misused = "Settings.Connection.InvalidProperty Settings.Connection.MissingProperty" }),
	["org.freedesktop.UDisks2"] = errors("org.freedesktop.UDisks2.Error.", {
		not_now = "DeviceBusy WouldWakeup AlreadyMounted NotMounted AlreadyUnmounting MountedByOtherUser",
		missing = "NotSupported",
		must_ask = "NotAuthorizedCanObtain",
		not_allowed = "NotAuthorized NotAuthorizedDismissed OptionNotPermitted" }),
	["org.freedesktop.login1"] = errors("org.freedesktop.login1.", {
		not_now = "BlockedByInhibitorLock OperationInProgress SessionBusy DeviceIsTaken DeviceNotTaken NotInControl SessionNotOnSeat",
		missing = "NoSuchSession NoSuchUser NoSuchSeat NoSessionForPID NoUserForPID SleepVerbNotSupported" }),
	["org.freedesktop.systemd1"] = errors("org.freedesktop.systemd1.", {
		not_now = "ShuttingDown UnitBusy UnitInactive ScopeNotRunning FrozenByParent TransactionIsDestructive ConcurrencyLimitReached",
		missing = "NoSuchUnit NoSuchJob NoSuchProcess NoUnitForPID NoUnitForInvocationID JobTypeNotApplicable NoIsolation",
		not_allowed = "OnlyByDependency UnitMasked" }),
}
--: is(NOTES, Map(String, Notes))
local NONE = errors("", {})

return function(name)
	--: is(name, String)
	return NOTES[name] or NONE
end
