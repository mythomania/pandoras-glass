-- Telling a person something, wherever they are told: on the screen, on a phone.
--
--   Notifier:
--     find_abilities(told): what is shown. What isn't is left out, and nothing says so
--     show(notification, told): done once nobody sees it any more, with what the person did. Stopping it takes it away. "not now" and "failed": nobody saw it
--   Notification: text: "" for none. urgency: "low": can be left out. "critical": stays until somebody has seen it, also if nobody wants to be disturbed now
--     answers: what can be chosen, for people. shown_ms: nil for as long as whoever shows it finds right
--   Reaction: "chosen": which of the answers, by its place. "opened": it was clicked without choosing. "dismissed": somebody closed it. "expired": nobody did anything. "handed on": it's
--     where the person gets it, but nobody says what became of it: a phone, for instance. take_back(told): it isn't shown there any more
local results = require("results")

--: local Running = results.Operation
--: Urgency = OneOf("low", "normal", "critical")
--: Notification = { title = results.Content(String), text = results.Content(String), urgency = Urgency, answers = List(String), shown_ms = Optional(Number) }
--: Chosen = { discriminator = "chosen", answer_index = Number }
--: Opened = { discriminator = "opened" }
--: Dismissed = { discriminator = "dismissed" }
--: Expired = { discriminator = "expired" }
--: HandedOn = { discriminator = "handed on", withdraw_notification = results.Idempotent(Function({ results.ResultCallback(results.NoValue) }, { Running })) }
--: Reaction = OneOf(Chosen, Opened, Dismissed, Expired, HandedOn)
--: Abilities = { has_answers = Boolean, says_what_became_of_it = Boolean }
--: Notifier = { find_abilities = results.ReadOnly(Function({ results.ResultCallback(Abilities) }, { Running })), show_notification = Function({ Notification, results.ResultCallback(Reaction) }, { Running }) }

return {}
