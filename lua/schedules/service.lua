-- A program that runs in the background as long as it's wanted, whoever looks after it, such as a server.
--
--   Services: list(told): all that are known, also those that don't run
--   Service:
--     name, about: about is nil if nobody says so
--     find_state(told). start(told): done once it runs, as far as whoever looks after it can tell. stop(told): done once it has ended. restart(told): also starts one that didn't run
--     at_start: whether it's started with the computer, or with the login of its person, and changing that. It starts or stops nothing now. nil where
--       that can't be chosen
--     follow(follower): each new state. nil if it can only be looked at again
--   ServiceState: is: "failed": it ended although it shouldn't have, and nobody tries again. "waits to try again": the same, but somebody does. why: for people; nil if there is nothing to say.
--     since_unix_seconds: nil if nobody knows. failures: how often it ended by itself since somebody last started it, or "nobody counts"
--     A service that ends and is started again all the time is "running" most of the time: only failures shows it. Where nobody counts, nobody can say that all is well: one that has always been running
--       for only a moment is a sign. "stopped" is also what ended by itself without a complaint
local results = require("results")

--: local Running = results.Operation
--: local Nothing = results.NoValue
--: Phase = OneOf("running", "starting", "ending", "stopped", "failed", "waits to try again")
--: Counted = { discriminator = "counted", count = Number }
--: Uncounted = { discriminator = "nobody counts" }
--: Failures = OneOf(Counted, Uncounted)
--: ServiceState = { is_now = Phase, why = Optional(String), since_unix_seconds = Optional(Number), failures = Failures }
local AtStart = {} --: is_interface(AtStart)
function AtStart.find_whether(on_at_start_find_whether_result)
	--: is(on_at_start_find_whether_result, results.ResultCallback(Boolean))
	--: returns(Running)
end
function AtStart.change(should_start_with_system, on_at_start_change_result)
	--: is(should_start_with_system, Boolean)
	--: is(on_at_start_change_result, results.ResultCallback(Nothing))
	--: returns(Running)
end
local Service = {} --: is_interface(Service)
Service.name = {} --: is_interface_field(Service.name, results.Key(String))
Service.about = {} --: is_interface_field(Service.about, Optional(String))
function Service.find_state(on_service_find_state_result)
	--: is(on_service_find_state_result, results.ResultCallback(ServiceState))
	--: returns(Running)
end
function Service.start(on_service_start_result)
	--: is(on_service_start_result, results.ResultCallback(Nothing))
	--: returns(Running)
end
function Service.stop(on_service_stop_result)
	--: is(on_service_stop_result, results.ResultCallback(Nothing))
	--: returns(Running)
end
function Service.restart(on_service_restart_result)
	--: is(on_service_restart_result, results.ResultCallback(Nothing))
	--: returns(Running)
end
Service.at_start = {} --: is_interface_field(Service.at_start, Optional(AtStart))
Service.follow = {} --: is_interface_field(Service.follow, Optional(Function({ results.EventListener(ServiceState) }, { Running })))
local Services = {} --: is_interface(Services)
function Services.list(on_services_list_result)
	--: is(on_services_list_result, results.ResultCallback(List(Service)))
	--: returns(Running)
end

local service_interface_function_effects = {
	[AtStart.find_whether] = { changes_nothing_observable = true },
	[AtStart.change] = { is_safe_to_repeat = true },
	[Service.find_state] = { changes_nothing_observable = true },
	[Service.start] = { is_safe_to_repeat = true },
	[Service.stop] = { is_safe_to_repeat = true },
	[Service.follow] = { changes_nothing_observable = true },
	[Services.list] = { changes_nothing_observable = true },
}
--: is(service_interface_function_effects, Map(InterfaceMember, results.InterfaceFunctionEffects))

return { AtStart = AtStart, Service = Service, Services = Services, service_interface_function_effects = service_interface_function_effects }
