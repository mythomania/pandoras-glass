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
--   A password is in a field of that name, so that no watcher gets to see it
local results = require("results")

--: local Running = results.Running
--: local Nothing = results.Nothing
--: Content = { password = String }
--: Note = { name = String, content = String }
--: Secret = { name = String, find_notes = Function({ results.Told(List(Note)) }, { Running }), read_secret = Function({ results.Told(Content) }, { Running }), replace_secret = Function({ Content, results.Told(Nothing) }, { Running }), remove = Function({ results.Told(Nothing) }, { Running }) }
--: NewSecret = { name = String, notes = List(Note), password = String }
--: OpenSecrets = { list = Function({ results.Told(List(Secret)) }, { Running }), add = Function({ NewSecret, results.Told(Secret) }, { Running }), lock = Optional(Function({ results.Told(Nothing) }, { Running })) }
--: AreOpen = { is = "open", secrets = OpenSecrets }
--: NeedsPassword = { is = "needs password", is_first = Boolean, go_on = Function({ Content, results.Told(Opening) }, { Running }) }
--: Opening = OneOf(AreOpen, NeedsPassword)
--: Secrets = { open = Function({ results.Told(Opening) }, { Running }) }

return {}
