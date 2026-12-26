-- A program that runs in the background as long as it's wanted, whoever looks after it, such as a server.
--
--   Services: list(told): all that are known, also those that don't run
--   Service:
--     name, about: about is nil if nobody says so
--     find_state(told). start(told): done once it runs, as far as whoever looks after it can tell. stop(told): done once it has ended. restart(told): also starts one that didn't run
--     at_start: whether it's started with the computer, or with the login of its person, and changing that. It starts or stops nothing now. nil where
--       that can't be chosen
--     follow(follower): each new state. nil if it can only be looked at again
--   ServiceState: is: "failed": it ended although it shouldn't have, and nobody tries again. "waits to try again": the same, but somebody does. why: for people.
--     since_unix_seconds: nil if nobody knows. failures: how often it ended by itself since somebody last started it, nil if nobody counts
--     A service that ends and is started again all the time is "running" most of the time: failures shows it
local results = require("results")

--: local Running = results.Running
--: local Nothing = results.Nothing
--: Phase = OneOf("running", "starting", "ending", "stopped", "failed", "waits to try again")
--: ServiceState = { is_now = Phase, why = Optional(String), since_unix_seconds = Optional(Number), failures = Optional(Number) }
--: AtStart = { find_whether = Function({ results.Told(Boolean) }, { Running }), change = Function({ Boolean, results.Told(Nothing) }, { Running }) }
--: Service = { name = String, about = Optional(String), find_state = Function({ results.Told(ServiceState) }, { Running }), start = Function({ results.Told(Nothing) }, { Running }), stop = Function({ results.Told(Nothing) }, { Running }), restart = Function({ results.Told(Nothing) }, { Running }), at_start = Optional(AtStart), follow = Optional(Function({ results.Follower(ServiceState) }, { Running })) }
--: Services = { list = Function({ results.Told(List(Service)) }, { Running }) }

return {}
