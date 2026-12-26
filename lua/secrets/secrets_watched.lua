-- From lua/secrets/secrets.lua. Made by tools/watched/write.lua: don't change it here.
local secrets = require("secrets.secrets")
local watching = require("watching")

--: local Watcher = watching.Watcher
-- What each wrapped one was, for when it's given back.
local kinds, M = {}, {}
local Secret_originals = weak_map() --: is(Secret_originals, Map(secrets.Secret, secrets.Secret))
local OpenSecrets_originals = weak_map() --: is(OpenSecrets_originals, Map(secrets.OpenSecrets, secrets.OpenSecrets))
local NeedsPassword_originals = weak_map() --: is(NeedsPassword_originals, Map(secrets.NeedsPassword, secrets.NeedsPassword))
local Secrets_originals = weak_map() --: is(Secrets_originals, Map(secrets.Secrets, secrets.Secrets))

function kinds.Content(watcher)
	--: is(watcher, Watcher)
	local function describe(value)
		--: is(value, secrets.Content)
		return "Content { password = " .. watching.secret.describe(value.password) .. " }"
	end
	return { describe = describe, wrap = function(value) return value end, unwrap = function(value) return value end }
end
--: is_function(kinds.Content, { Watcher }, { watching.Kind(secrets.Content) })

function kinds.Note(watcher)
	--: is(watcher, Watcher)
	local function describe(value)
		--: is(value, secrets.Note)
		return "Note { name = " .. watching.text(watcher, "Note.name").describe(value.name) .. ", content = " .. watching.text(watcher, "Note.content").describe(value.content) .. " }"
	end
	return { describe = describe, wrap = function(value) return value end, unwrap = function(value) return value end }
end
--: is_function(kinds.Note, { Watcher }, { watching.Kind(secrets.Note) })

function kinds.Secret(watcher)
	--: is(watcher, Watcher)
	local function describe(value)
		--: is(value, secrets.Secret)
		return "Secret { name = " .. watching.text(watcher, "Secret.name").describe(value.name) .. ", notes = " .. watching.list(kinds.Note(watcher)).describe(value.notes) .. ", changed_at_unix_seconds = " .. watching.optional(watching.number).describe(value.changed_at_unix_seconds) .. " }"
	end
	return { describe = describe, unwrap = function(value)
		--: is(value, secrets.Secret)
		return Secret_originals[value] or value
	end, wrap = function(value)
		--: is(value, secrets.Secret)
		local function on() return describe(value) end
		local wrapped = {
			name = value.name,
			notes = value.notes,
			changed_at_unix_seconds = value.changed_at_unix_seconds,
			read_secret = watching.called(watcher, on, "read_secret", value.read_secret, kinds.Content(watcher)),
			replace_secret = watching.called_with(watcher, on, "replace_secret", value.replace_secret, kinds.Content(watcher), watching.nothing),
			remove = watching.called(watcher, on, "remove", value.remove, watching.nothing),
		} --: is(wrapped, secrets.Secret)
		Secret_originals[wrapped] = value
		return wrapped
	end }
end
--: is_function(kinds.Secret, { Watcher }, { watching.Kind(secrets.Secret) })

function kinds.NewSecret(watcher)
	--: is(watcher, Watcher)
	local function describe(value)
		--: is(value, secrets.NewSecret)
		return "NewSecret { name = " .. watching.text(watcher, "NewSecret.name").describe(value.name) .. ", notes = " .. watching.list(kinds.Note(watcher)).describe(value.notes) .. ", password = " .. watching.secret.describe(value.password) .. " }"
	end
	return { describe = describe, wrap = function(value) return value end, unwrap = function(value) return value end }
end
--: is_function(kinds.NewSecret, { Watcher }, { watching.Kind(secrets.NewSecret) })

function kinds.OpenSecrets(watcher)
	--: is(watcher, Watcher)
	local function describe()
		return "OpenSecrets"
	end
	return { describe = describe, unwrap = function(value)
		--: is(value, secrets.OpenSecrets)
		return OpenSecrets_originals[value] or value
	end, wrap = function(value)
		--: is(value, secrets.OpenSecrets)
		local function on() return describe() end
		local wrapped = {
			list = watching.called(watcher, on, "list", value.list, watching.list(kinds.Secret(watcher))),
			add = watching.called_with(watcher, on, "add", value.add, kinds.NewSecret(watcher), kinds.Secret(watcher)),
			lock = value.lock and watching.called(watcher, on, "lock", value.lock, watching.nothing) or nil,
		} --: is(wrapped, secrets.OpenSecrets)
		OpenSecrets_originals[wrapped] = value
		return wrapped
	end }
end
--: is_function(kinds.OpenSecrets, { Watcher }, { watching.Kind(secrets.OpenSecrets) })

function kinds.AreOpen(watcher)
	--: is(watcher, Watcher)
	local function describe(value)
		--: is(value, secrets.AreOpen)
		return "AreOpen { secrets = " .. kinds.OpenSecrets(watcher).describe(value.secrets) .. " }"
	end
	return { describe = describe, unwrap = function(value)
		--: is(value, secrets.AreOpen)
		return { is = "open", secrets = kinds.OpenSecrets(watcher).unwrap(value.secrets) }
	end, wrap = function(value)
		--: is(value, secrets.AreOpen)
		return {
			is = "open",
			secrets = kinds.OpenSecrets(watcher).wrap(value.secrets),
		}
	end }
end
--: is_function(kinds.AreOpen, { Watcher }, { watching.Kind(secrets.AreOpen) })

function kinds.NeedsPassword(watcher)
	--: is(watcher, Watcher)
	local function describe(value)
		--: is(value, secrets.NeedsPassword)
		return "NeedsPassword { is_first = " .. watching.boolean.describe(value.is_first) .. " }"
	end
	return { describe = describe, unwrap = function(value)
		--: is(value, secrets.NeedsPassword)
		return NeedsPassword_originals[value] or value
	end, wrap = function(value)
		--: is(value, secrets.NeedsPassword)
		local function on() return describe(value) end
		local wrapped = {
			is = "needs password",
			is_first = value.is_first,
			go_on = watching.called_with(watcher, on, "go_on", value.go_on, kinds.Content(watcher), kinds.Opening(watcher)),
		} --: is(wrapped, secrets.NeedsPassword)
		NeedsPassword_originals[wrapped] = value
		return wrapped
	end }
end
--: is_function(kinds.NeedsPassword, { Watcher }, { watching.Kind(secrets.NeedsPassword) })

function kinds.Opening(watcher)
	--: is(watcher, Watcher)
	return { describe = function(value)
		--: is(value, secrets.Opening)
		if value.is == "open" then return kinds.AreOpen(watcher).describe(value)
		else return kinds.NeedsPassword(watcher).describe(value) end
	end, wrap = function(value)
		--: is(value, secrets.Opening)
		if value.is == "open" then return kinds.AreOpen(watcher).wrap(value)
		else return kinds.NeedsPassword(watcher).wrap(value) end
	end, unwrap = function(value)
		--: is(value, secrets.Opening)
		if value.is == "open" then return kinds.AreOpen(watcher).unwrap(value)
		else return kinds.NeedsPassword(watcher).unwrap(value) end
	end }
end
--: is_function(kinds.Opening, { Watcher }, { watching.Kind(secrets.Opening) })

function kinds.Secrets(watcher)
	--: is(watcher, Watcher)
	local function describe()
		return "Secrets"
	end
	return { describe = describe, unwrap = function(value)
		--: is(value, secrets.Secrets)
		return Secrets_originals[value] or value
	end, wrap = function(value)
		--: is(value, secrets.Secrets)
		local function on() return describe() end
		local wrapped = {
			open = watching.called(watcher, on, "open", value.open, kinds.Opening(watcher)),
		} --: is(wrapped, secrets.Secrets)
		Secrets_originals[wrapped] = value
		return wrapped
	end }
end
--: is_function(kinds.Secrets, { Watcher }, { watching.Kind(secrets.Secrets) })

function M.Secrets(value, watcher)
	--: is(value, secrets.Secrets)
	--: is(watcher, Watcher)
	return kinds.Secrets(watcher).wrap(value)
end
--: is_function(M.Secrets, { secrets.Secrets, Watcher }, { secrets.Secrets })

-- For the wrappers of interfaces that have these types in them.
M.kinds = kinds

return M
