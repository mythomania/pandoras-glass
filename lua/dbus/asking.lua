-- asking(service, members) -> a dbus.service Service that can do what `service` can, and whose calls of these members let the program ask the person for a password first
-- (may_ask in a Request), as polkit does through the desktop's own dialog. Such a call waits as long as a person takes to answer. members: the names of the methods, whatever their interface.
--
-- Whoever hands this out decides that a person is there to be asked: a call without it is refused where a password would be needed (the problem must_ask).
local services = require("dbus.service")

-- polkit's own dialogs give up after about this long.
local WITHIN_MS = 5 * 60 * 1000

local function asking(service, members)
	--: is(service, services.Service); is(members, Set(String))
	local function wrap(object)
		--: is(object, services.Object)
		local own = { service = object.service, path = object.path, call = function(ask, done)
			if not members[ask.member] then return object.call(ask, done) end
			return object.call({ interface = ask.interface, member = ask.member, signature = ask.signature, write = ask.write, within = math.max(ask.within or 0, WITHIN_MS), no_start = ask.no_start, may_ask = true,
				silent = ask.silent }, done)
		end, read = object.read, read_all = object.read_all, write = object.write, hear = object.hear, hear_changes = object.hear_changes, hear_below = object.hear_below, there = object.there,
			describe = object.describe, at = function(path) return wrap(object.at(path)) end }
		--: is(own, services.Object)
		return own
	end
	--: is_function(wrap, { services.Object }, { services.Object })
	local own = { name = service.name, object = function(path) return wrap(service.object(path)) end, there = service.there, only = function(rules) return asking(service.only(rules), members) end }
	--: is(own, services.Service)
	return own
end
--: is_function(asking, { services.Service, Set(String) }, { services.Service })

return asking
