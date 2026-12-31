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
--: AtStart = { find_whether = results.ReadOnly(Function({ results.ResultCallback(Boolean) }, { Running })), change = results.Idempotent(Function({ Boolean, results.ResultCallback(Nothing) }, { Running })) }
--: Service = { name = results.Key(String), about = Optional(String), find_state = results.ReadOnly(Function({ results.ResultCallback(ServiceState) }, { Running })), start = results.Idempotent(Function({ results.ResultCallback(Nothing) }, { Running })), stop = results.Idempotent(Function({ results.ResultCallback(Nothing) }, { Running })), restart = Function({ results.ResultCallback(Nothing) }, { Running }), at_start = Optional(AtStart), follow = Optional(results.ReadOnly(Function({ results.EventListener(ServiceState) }, { Running }))) }
--: Services = { list = results.ReadOnly(Function({ results.ResultCallback(List(Service)) }, { Running })) }

return {}
