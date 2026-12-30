-- asking(service, members) -> a dbus.service Service that can do what `service` can, and whose calls of these members let the program ask the person for a password first
-- (may_ask in a Request), as polkit does through the desktop's own dialog. Such a call waits as long as a person takes to answer. members: the names of the methods, whatever their interface.
--
-- Whoever hands this out decides that a person is there to be asked: a call without it is refused where a password would be needed (the problem must_ask).
local services = require("dbus.service")

-- polkit's own dialogs give up after about this long.
local WITHIN_MS = 5 * 60 * 1000

local function asking(service, members)
	--: is(service, services.Service); is(members, Set(String))
	--: returns(services.Service)
	local function wrap(object)
		--: is(object, services.ObjectProxy)
		--: returns(services.ObjectProxy)
		local own = { service = object.service, path = object.path, call = function(ask, done)
			if not members[ask.member] then return object.call(ask, done) end
			return object.call({ interface = ask.interface, member = ask.member, signature = ask.signature, write = ask.write, timeout_ms = math.max(ask.timeout_ms or 0, WITHIN_MS), no_start = ask.no_start, may_ask = true,
				silent = ask.silent }, done)
		end, read = object.read, read_all = object.read_all, write = object.write, hear = object.hear, subscribe_to_property_changes = object.subscribe_to_property_changes, subscribe_to_subtree_signals = object.subscribe_to_subtree_signals, subscribe_to_availability = object.subscribe_to_availability,
			describe = object.describe, get_object = function(path) return wrap(object.get_object(path)) end }
		--: is(own, services.ObjectProxy)
		return own
	end
	local own = { name = service.name, object = function(path) return wrap(service.object(path)) end, subscribe_to_availability = service.subscribe_to_availability, only = function(rules) return asking(service.only(rules), members) end }
	--: is(own, services.Service)
	return own
end

return asking
