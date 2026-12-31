-- What programs want to tell a person, for whoever shows it, keeps it or acts on it. The other end of notifications.notifier.
--
--   Notices: follow(follower): each Happening from now on
--   Happening: "came": a new one. "changed": notice is what it is now; is_same_as says which one it was. "taken back": whoever sent it doesn't want it shown any more. "seen elsewhere": the person has dismissed it on another device
--   Notice: sender_name: the program or the topic, nil if nobody says so. answers: what can be chosen
--     choose(answer, told): by its place in answers. dismiss(told): the person has seen it. Both tell whoever sent it. nil where nobody would hear of it

local results = require("results")

--: local Running = results.Operation
--: local Nothing = results.NoValue
--: Urgency = OneOf("low", "normal", "critical")
--: Notice = { sender_name = Optional(String), title = results.Content(String), text = results.Content(String), urgency = Urgency, answers = List(String), sent_at_unix_seconds = Number, choose = Optional(Function({ Number, results.ResultCallback(Nothing) }, { Running })), dismiss = Optional(results.Idempotent(Function({ results.ResultCallback(Nothing) }, { Running }))), is_same_as = Function({ Notice }, { Boolean }) }
--: Came = { discriminator = "came", notice = Notice }
--: ChangedNotice = { discriminator = "changed", notice = Notice }
--: TakenBack = { discriminator = "taken back", notice = Notice }
--: SeenElsewhere = { discriminator = "seen elsewhere", notice = Notice }
--: Happening = OneOf(Came, ChangedNotice, TakenBack, SeenElsewhere)
--: Notices = { follow = results.ReadOnly(Function({ results.EventListener(Happening) }, { Running })) }

return {}
