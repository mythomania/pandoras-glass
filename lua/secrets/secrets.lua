-- Passwords and keys that are kept, encrypted, by somebody else. Listing them tells names and never what is secret: that is only told when one of them is asked for.
--
--   Secrets:
--     open(told): what it takes to get at them. "needs password": the one that all others are encrypted with; tells the same again if it was wrong. A service that asks the person itself is
--       done when they have answered
--   OpenSecrets:
--     list(told): their names. add(new, told): fails if there is one with this name already, or if one of the notes can't be kept
--     lock(told): from then on nobody gets anything until it's opened again, no program that uses the same ones. nil if that can't be done
--   Secret:
--     name
--     find_notes(told): what is known about it that isn't secret, such as who it's for: "UserName", "URL" and others, as whoever keeps it calls them
--     read_secret(told). replace_secret(password, told), remove(told). Each fails if it's gone. What it was before is lost, if whoever keeps it has no older ones
--   No watcher gets to see a password, and the notes only if it asks for them
local results = require("results")

--: local Running = results.Operation
--: local Nothing = results.NoValue
--: KeptSecret = { password = results.Confidential(String) }
--: Note = { name = String, content = results.Content(String) }
--: Secret = { name = String, find_notes = results.ReadOnly(Function({ results.ResultCallback(List(Note)) }, { Running })), read_secret = results.ReadOnly(Function({ results.ResultCallback(KeptSecret) }, { Running })), replace_secret = results.Idempotent(results.Destructive(Function({ KeptSecret, results.ResultCallback(Nothing) }, { Running }))), remove = results.Idempotent(results.Destructive(Function({ results.ResultCallback(Nothing) }, { Running }))) }
--: NewSecret = { name = String, notes = List(Note), password = results.Confidential(String) }
--: OpenSecrets = { list = results.ReadOnly(Function({ results.ResultCallback(List(Secret)) }, { Running })), add = Function({ NewSecret, results.ResultCallback(Secret) }, { Running }), lock = Optional(results.Idempotent(Function({ results.ResultCallback(Nothing) }, { Running }))) }
--: AreOpen = { discriminator = "open", secrets = OpenSecrets }
--: NeedsPassword = { discriminator = "needs password", is_first = Boolean, go_on = Function({ KeptSecret, results.ResultCallback(Opening) }, { Running }) }
--: Opening = OneOf(AreOpen, NeedsPassword)
--: Secrets = { open = Function({ results.ResultCallback(Opening) }, { Running }) }

return {}
