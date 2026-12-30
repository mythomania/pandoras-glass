-- A computer that can be put to sleep and turned off: this one, or a virtual one.
--
--   Computer:
--     turn_off(told), restart(told): programs are asked to end first. done once it has begun, for the computer that this runs on, as there is no later. For another one, once it is off, or on again
--     sleep(told): done once it woke up again. nil if it can't. hibernate(told): the same, but it needs no power meanwhile
--     Each of these is "not now" if somebody keeps it from that, and why says who
--     keep_awake(why, told): it doesn't go to sleep, nor turns off, by itself: tells the Hold. nil where that can't be done
--     follow(follower): "goes to sleep" just before, "woke up", "turns off". nil where nobody says so
--   Hold: let_go(told). It's let go when the program ends, too
local results = require("results")

--: local Running = results.Operation
--: local Nothing = results.NoValue
--: Hold = { let_go = results.Idempotent(Function({ results.ResultCallback(Nothing) }, { Running })) }
--: Happening = OneOf("goes to sleep", "woke up", "turns off")
--: Computer = { turn_off = results.Idempotent(Function({ results.ResultCallback(Nothing) }, { Running })), restart = Function({ results.ResultCallback(Nothing) }, { Running }), sleep = Optional(Function({ results.ResultCallback(Nothing) }, { Running })), hibernate = Optional(Function({ results.ResultCallback(Nothing) }, { Running })), keep_awake = Optional(Function({ String, results.ResultCallback(Hold) }, { Running })), follow = Optional(results.ReadOnly(Function({ results.EventListener(Happening) }, { Running }))) }

return {}
