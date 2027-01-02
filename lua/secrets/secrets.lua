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
local Secret = {} --: is_interface(Secret)
Secret.name = {} --: is_interface_field(Secret.name, String)
function Secret.find_notes(on_secret_find_notes_result)
	--: is(on_secret_find_notes_result, results.ResultCallback(List(Note)))
	--: returns(Running)
end
function Secret.read_secret(on_secret_read_secret_result)
	--: is(on_secret_read_secret_result, results.ResultCallback(KeptSecret))
	--: returns(Running)
end
function Secret.replace_secret(replacement_secret, on_secret_replace_secret_result)
	--: is(replacement_secret, KeptSecret)
	--: is(on_secret_replace_secret_result, results.ResultCallback(Nothing))
	--: returns(Running)
end
function Secret.remove(on_secret_remove_result)
	--: is(on_secret_remove_result, results.ResultCallback(Nothing))
	--: returns(Running)
end
--: NewSecret = { name = String, notes = List(Note), password = results.Confidential(String) }
local OpenSecrets = {} --: is_interface(OpenSecrets)
function OpenSecrets.list(on_open_secrets_list_result)
	--: is(on_open_secrets_list_result, results.ResultCallback(List(Secret)))
	--: returns(Running)
end
function OpenSecrets.add(new_secret, on_open_secrets_add_result)
	--: is(new_secret, NewSecret)
	--: is(on_open_secrets_add_result, results.ResultCallback(Secret))
	--: returns(Running)
end
OpenSecrets.lock = {} --: is_interface_field(OpenSecrets.lock, Optional(Function({ results.ResultCallback(Nothing) }, { Running })))
--: AreOpen = { discriminator = "open", secrets = OpenSecrets }
local NeedsPassword = {} --: is_interface(NeedsPassword)
NeedsPassword.discriminator = {} --: is_interface_field(NeedsPassword.discriminator, "needs password")
NeedsPassword.is_first = {} --: is_interface_field(NeedsPassword.is_first, Boolean)
function NeedsPassword.go_on(keyring_password, on_needs_password_go_on_result)
	--: is(keyring_password, KeptSecret)
	--: is(on_needs_password_go_on_result, results.ResultCallback(Opening))
	--: returns(Running)
end
--: Opening = OneOf(AreOpen, NeedsPassword)
local Secrets = {} --: is_interface(Secrets)
function Secrets.open(on_secrets_open_result)
	--: is(on_secrets_open_result, results.ResultCallback(Opening))
	--: returns(Running)
end

local secrets_interface_function_effects = {
	[Secret.find_notes] = { changes_nothing_observable = true },
	[Secret.read_secret] = { changes_nothing_observable = true },
	[Secret.replace_secret] = { is_safe_to_repeat = true, destroys_irrecoverably = true },
	[Secret.remove] = { is_safe_to_repeat = true, destroys_irrecoverably = true },
	[OpenSecrets.list] = { changes_nothing_observable = true },
	[OpenSecrets.lock] = { is_safe_to_repeat = true },
}
--: is(secrets_interface_function_effects, Map(InterfaceMember, results.InterfaceFunctionEffects))

return { Secret = Secret, OpenSecrets = OpenSecrets, NeedsPassword = NeedsPassword, Secrets = Secrets, secrets_interface_function_effects = secrets_interface_function_effects }
