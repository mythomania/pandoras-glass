-- From lua/secrets/secrets.lua. Made by lua/watching_from_annotations/write.lua: don't change it here.
local secrets = require("secrets.secrets")
local results = require("results")
local watching = require("watching")

--: KeptSecret = {  }
--: Note = { name = String, content = watching.Content }
--: NewSecret = { name = String, notes = List(Note) }
--: Secret_find_notes = { does = "secrets.Secret.find_notes", on = secrets.Secret, result = Optional(results.Result(List(Note))) }
--: Secret_read_secret = { does = "secrets.Secret.read_secret", on = secrets.Secret, result = Optional(results.Result(KeptSecret)) }
--: Secret_replace_secret = { does = "secrets.Secret.replace_secret", on = secrets.Secret, given = KeptSecret, result = Optional(results.Result(results.Nothing)) }
--: Secret_remove = { does = "secrets.Secret.remove", on = secrets.Secret, result = Optional(results.Result(results.Nothing)) }
--: OpenSecrets_list = { does = "secrets.OpenSecrets.list", on = secrets.OpenSecrets, result = Optional(results.Result(List(secrets.Secret))) }
--: OpenSecrets_add = { does = "secrets.OpenSecrets.add", on = secrets.OpenSecrets, given = NewSecret, result = Optional(results.Result(secrets.Secret)) }
--: OpenSecrets_lock = { does = "secrets.OpenSecrets.lock", on = secrets.OpenSecrets, result = Optional(results.Result(results.Nothing)) }
--: NeedsPassword_go_on = { does = "secrets.NeedsPassword.go_on", on = secrets.NeedsPassword, given = KeptSecret, result = Optional(results.Result(secrets.Opening)) }
--: Secrets_open = { does = "secrets.Secrets.open", on = secrets.Secrets, result = Optional(results.Result(secrets.Opening)) }
--: Call = OneOf(Secret_find_notes, Secret_read_secret, Secret_replace_secret, Secret_remove, OpenSecrets_list, OpenSecrets_add, OpenSecrets_lock, NeedsPassword_go_on, Secrets_open)
--: Watcher = { began = watching.Began(Call), keeps_content = Optional(Function({ "Note.content" }, { Boolean })) }
--: Visitor = { Secret = Optional(Function({ secrets.Secret }, {})), OpenSecrets = Optional(Function({ secrets.OpenSecrets }, {})), NeedsPassword = Optional(Function({ secrets.NeedsPassword }, {})), Secrets = Optional(Function({ secrets.Secrets }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- What each wrapped one was, for when it's given back.
local Secret_originals = weak_map() --: is(Secret_originals, Map(secrets.Secret, secrets.Secret))
local OpenSecrets_originals = weak_map() --: is(OpenSecrets_originals, Map(secrets.OpenSecrets, secrets.OpenSecrets))
local NeedsPassword_originals = weak_map() --: is(NeedsPassword_originals, Map(secrets.NeedsPassword, secrets.NeedsPassword))
local Secrets_originals = weak_map() --: is(Secrets_originals, Map(secrets.Secrets, secrets.Secrets))

local function keeps(watcher, place)
	--: is(watcher, Watcher)
	--: is(place, "Note.content")
	local keeps_content = watcher.keeps_content
	return keeps_content ~= nil and keeps_content(place)
end

function kinds.KeptSecret(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, secrets.KeptSecret)
		local own = {  } --: is(own, KeptSecret)
		return own
	end
	--: is_function(note, { secrets.KeptSecret }, { KeptSecret })
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
--: is_function(kinds.KeptSecret, { Watcher }, { watching.Kind(secrets.KeptSecret, KeptSecret) })
function texts.KeptSecret(_)
	--: is(_, KeptSecret)
	return "KeptSecret"
end

function kinds.Note(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, secrets.Note)
		local own = { name = value.name, content = watching.content(keeps(watcher, "Note.content")).note(value.content) } --: is(own, Note)
		return own
	end
	--: is_function(note, { secrets.Note }, { Note })
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
--: is_function(kinds.Note, { Watcher }, { watching.Kind(secrets.Note, Note) })
function texts.Note(value)
	--: is(value, Note)
	return watching.fields("Note", watching.field("name", watching.quoted(value.name)) .. watching.field("content", watching.content_text(value.content)))
end

function kinds.Secret(watcher)
	--: is(watcher, Watcher)
	local function unwrap(value)
		--: is(value, secrets.Secret)
		return Secret_originals[value] or value
	end
	--: is_function(unwrap, { secrets.Secret }, { secrets.Secret })
	local function wrap(value)
		--: is(value, secrets.Secret)
		local own_find_notes = value.find_notes
		local own_read_secret = value.read_secret
		local own_replace_secret = value.replace_secret
		local own_remove = value.remove
		local kept = {} --: is(kept, List(secrets.Secret))
		local function on() return kept[1] or value end
		local wrapped = {
			name = value.name,
			find_notes = watching.called(own_find_notes, watching.list(kinds.Note(watcher)), watcher.began, function(result)
				local call = { does = "secrets.Secret.find_notes", on = on(), result = result } --: is(call, Secret_find_notes)
				return call
			end),
			read_secret = watching.called(own_read_secret, kinds.KeptSecret(watcher), watcher.began, function(result)
				local call = { does = "secrets.Secret.read_secret", on = on(), result = result } --: is(call, Secret_read_secret)
				return call
			end),
			replace_secret = function(given, told)
			local given_noted = kinds.KeptSecret(watcher).note(given)
			return watching.called(function(own_told) return own_replace_secret(kinds.KeptSecret(watcher).unwrap(given), own_told) end, watching.nothing, watcher.began, function(result)
				local call = { does = "secrets.Secret.replace_secret", on = on(), given = given_noted, result = result } --: is(call, Secret_replace_secret)
				return call
			end)(told)
		end,
			remove = watching.called(own_remove, watching.nothing, watcher.began, function(result)
				local call = { does = "secrets.Secret.remove", on = on(), result = result } --: is(call, Secret_remove)
				return call
			end),
		} --: is(wrapped, secrets.Secret)
		kept[1] = wrapped
		Secret_originals[wrapped] = value
		return wrapped
	end
	--: is_function(wrap, { secrets.Secret }, { secrets.Secret })
	return { wrap = wrap, unwrap = unwrap, note = function(value) return value end }
end
--: is_function(kinds.Secret, { Watcher }, { watching.Kind(secrets.Secret, secrets.Secret) })
function texts.Secret(value)
	--: is(value, secrets.Secret)
	return watching.fields("Secret", watching.field("name", watching.quoted(value.name)))
end
function walks.Secret(value, visitor)
	--: is(value, secrets.Secret)
	--: is(visitor, Visitor)
	local take = visitor.Secret
	if take then take(value) end
end

function kinds.NewSecret(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, secrets.NewSecret)
		local own = { name = value.name, notes = watching.list(kinds.Note(watcher)).note(value.notes) } --: is(own, NewSecret)
		return own
	end
	--: is_function(note, { secrets.NewSecret }, { NewSecret })
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
--: is_function(kinds.NewSecret, { Watcher }, { watching.Kind(secrets.NewSecret, NewSecret) })
function texts.NewSecret(value)
	--: is(value, NewSecret)
	return watching.fields("NewSecret", watching.field("name", watching.quoted(value.name)) .. watching.field("notes", watching.list_text(texts.Note)(value.notes)))
end

function kinds.OpenSecrets(watcher)
	--: is(watcher, Watcher)
	local function unwrap(value)
		--: is(value, secrets.OpenSecrets)
		return OpenSecrets_originals[value] or value
	end
	--: is_function(unwrap, { secrets.OpenSecrets }, { secrets.OpenSecrets })
	local function wrap(value)
		--: is(value, secrets.OpenSecrets)
		local own_list = value.list
		local own_add = value.add
		local own_lock = value.lock
		local kept = {} --: is(kept, List(secrets.OpenSecrets))
		local function on() return kept[1] or value end
		local wrapped = {
			list = watching.called(own_list, watching.list(kinds.Secret(watcher)), watcher.began, function(result)
				local call = { does = "secrets.OpenSecrets.list", on = on(), result = result } --: is(call, OpenSecrets_list)
				return call
			end),
			add = function(given, told)
			local given_noted = kinds.NewSecret(watcher).note(given)
			return watching.called(function(own_told) return own_add(kinds.NewSecret(watcher).unwrap(given), own_told) end, kinds.Secret(watcher), watcher.began, function(result)
				local call = { does = "secrets.OpenSecrets.add", on = on(), given = given_noted, result = result } --: is(call, OpenSecrets_add)
				return call
			end)(told)
		end,
			lock = own_lock and watching.called(own_lock, watching.nothing, watcher.began, function(result)
				local call = { does = "secrets.OpenSecrets.lock", on = on(), result = result } --: is(call, OpenSecrets_lock)
				return call
			end) or nil,
		} --: is(wrapped, secrets.OpenSecrets)
		kept[1] = wrapped
		OpenSecrets_originals[wrapped] = value
		return wrapped
	end
	--: is_function(wrap, { secrets.OpenSecrets }, { secrets.OpenSecrets })
	return { wrap = wrap, unwrap = unwrap, note = function(value) return value end }
end
--: is_function(kinds.OpenSecrets, { Watcher }, { watching.Kind(secrets.OpenSecrets, secrets.OpenSecrets) })
function texts.OpenSecrets(_)
	--: is(_, secrets.OpenSecrets)
	return "OpenSecrets"
end
function walks.OpenSecrets(value, visitor)
	--: is(value, secrets.OpenSecrets)
	--: is(visitor, Visitor)
	local take = visitor.OpenSecrets
	if take then take(value) end
end

function kinds.AreOpen(watcher)
	--: is(watcher, Watcher)
	local function unwrap(value)
		--: is(value, secrets.AreOpen)
		return { is = "open", secrets = kinds.OpenSecrets(watcher).unwrap(value.secrets) }
	end
	--: is_function(unwrap, { secrets.AreOpen }, { secrets.AreOpen })
	local function wrap(value)
		--: is(value, secrets.AreOpen)
		return {
			is = "open",
			secrets = kinds.OpenSecrets(watcher).wrap(value.secrets),
		}
	end
	--: is_function(wrap, { secrets.AreOpen }, { secrets.AreOpen })
	return { wrap = wrap, unwrap = unwrap, note = function(value) return value end }
end
--: is_function(kinds.AreOpen, { Watcher }, { watching.Kind(secrets.AreOpen, secrets.AreOpen) })
function texts.AreOpen(value)
	--: is(value, secrets.AreOpen)
	return watching.fields("AreOpen", watching.field("secrets", texts.OpenSecrets(value.secrets)))
end
function walks.AreOpen(value, visitor)
	--: is(value, secrets.AreOpen)
	--: is(visitor, Visitor)
	walks.OpenSecrets(value.secrets, visitor)
end

function kinds.NeedsPassword(watcher)
	--: is(watcher, Watcher)
	local function unwrap(value)
		--: is(value, secrets.NeedsPassword)
		return NeedsPassword_originals[value] or value
	end
	--: is_function(unwrap, { secrets.NeedsPassword }, { secrets.NeedsPassword })
	local function wrap(value)
		--: is(value, secrets.NeedsPassword)
		local own_go_on = value.go_on
		local kept = {} --: is(kept, List(secrets.NeedsPassword))
		local function on() return kept[1] or value end
		local wrapped = {
			is = "needs password",
			is_first = value.is_first,
			go_on = function(given, told)
			local given_noted = kinds.KeptSecret(watcher).note(given)
			return watching.called(function(own_told) return own_go_on(kinds.KeptSecret(watcher).unwrap(given), own_told) end, kinds.Opening(watcher), watcher.began, function(result)
				local call = { does = "secrets.NeedsPassword.go_on", on = on(), given = given_noted, result = result } --: is(call, NeedsPassword_go_on)
				return call
			end)(told)
		end,
		} --: is(wrapped, secrets.NeedsPassword)
		kept[1] = wrapped
		NeedsPassword_originals[wrapped] = value
		return wrapped
	end
	--: is_function(wrap, { secrets.NeedsPassword }, { secrets.NeedsPassword })
	return { wrap = wrap, unwrap = unwrap, note = function(value) return value end }
end
--: is_function(kinds.NeedsPassword, { Watcher }, { watching.Kind(secrets.NeedsPassword, secrets.NeedsPassword) })
function texts.NeedsPassword(value)
	--: is(value, secrets.NeedsPassword)
	return watching.fields("NeedsPassword", watching.field("is_first", watching.boolean_text(value.is_first)))
end
function walks.NeedsPassword(value, visitor)
	--: is(value, secrets.NeedsPassword)
	--: is(visitor, Visitor)
	local take = visitor.NeedsPassword
	if take then take(value) end
end

function kinds.Opening(watcher)
	--: is(watcher, Watcher)
	local function unwrap(value)
		--: is(value, secrets.Opening)
		if value.is == "open" then return kinds.AreOpen(watcher).unwrap(value)
		else return kinds.NeedsPassword(watcher).unwrap(value) end
	end
	local function wrap(value)
		--: is(value, secrets.Opening)
		if value.is == "open" then return kinds.AreOpen(watcher).wrap(value)
		else return kinds.NeedsPassword(watcher).wrap(value) end
	end
	return { wrap = wrap, unwrap = unwrap, note = function(value) return value end }
end
--: is_function(kinds.Opening, { Watcher }, { watching.Kind(secrets.Opening, secrets.Opening) })
function texts.Opening(value)
	--: is(value, secrets.Opening)
		if value.is == "open" then return texts.AreOpen(value)
		else return texts.NeedsPassword(value) end
end
function walks.Opening(value, visitor)
	--: is(value, secrets.Opening)
	--: is(visitor, Visitor)
		if value.is == "open" then walks.AreOpen(value, visitor)
		else walks.NeedsPassword(value, visitor) end
end

function kinds.Secrets(watcher)
	--: is(watcher, Watcher)
	local function unwrap(value)
		--: is(value, secrets.Secrets)
		return Secrets_originals[value] or value
	end
	--: is_function(unwrap, { secrets.Secrets }, { secrets.Secrets })
	local function wrap(value)
		--: is(value, secrets.Secrets)
		local own_open = value.open
		local kept = {} --: is(kept, List(secrets.Secrets))
		local function on() return kept[1] or value end
		local wrapped = {
			open = watching.called(own_open, kinds.Opening(watcher), watcher.began, function(result)
				local call = { does = "secrets.Secrets.open", on = on(), result = result } --: is(call, Secrets_open)
				return call
			end),
		} --: is(wrapped, secrets.Secrets)
		kept[1] = wrapped
		Secrets_originals[wrapped] = value
		return wrapped
	end
	--: is_function(wrap, { secrets.Secrets }, { secrets.Secrets })
	return { wrap = wrap, unwrap = unwrap, note = function(value) return value end }
end
--: is_function(kinds.Secrets, { Watcher }, { watching.Kind(secrets.Secrets, secrets.Secrets) })
function texts.Secrets(_)
	--: is(_, secrets.Secrets)
	return "Secrets"
end
function walks.Secrets(value, visitor)
	--: is(value, secrets.Secrets)
	--: is(visitor, Visitor)
	local take = visitor.Secrets
	if take then take(value) end
end

function M.Secret(value, watcher)
	--: is(value, secrets.Secret)
	--: is(watcher, Watcher)
	return kinds.Secret(watcher).wrap(value)
end
--: is_function(M.Secret, { secrets.Secret, Watcher }, { secrets.Secret })

function M.OpenSecrets(value, watcher)
	--: is(value, secrets.OpenSecrets)
	--: is(watcher, Watcher)
	return kinds.OpenSecrets(watcher).wrap(value)
end
--: is_function(M.OpenSecrets, { secrets.OpenSecrets, Watcher }, { secrets.OpenSecrets })

function M.NeedsPassword(value, watcher)
	--: is(value, secrets.NeedsPassword)
	--: is(watcher, Watcher)
	return kinds.NeedsPassword(watcher).wrap(value)
end
--: is_function(M.NeedsPassword, { secrets.NeedsPassword, Watcher }, { secrets.NeedsPassword })

function M.Secrets(value, watcher)
	--: is(value, secrets.Secrets)
	--: is(watcher, Watcher)
	return kinds.Secrets(watcher).wrap(value)
end
--: is_function(M.Secrets, { secrets.Secrets, Watcher }, { secrets.Secrets })

function M.visit(call, visitor)
	--: is(call, Call)
	--: is(visitor, Visitor)
	if call.does == "secrets.Secret.find_notes" then
		walks.Secret(call.on, visitor)
	elseif call.does == "secrets.Secret.read_secret" then
		walks.Secret(call.on, visitor)
	elseif call.does == "secrets.Secret.replace_secret" then
		walks.Secret(call.on, visitor)
	elseif call.does == "secrets.Secret.remove" then
		walks.Secret(call.on, visitor)
	elseif call.does == "secrets.OpenSecrets.list" then
		walks.OpenSecrets(call.on, visitor)
		watching.walk_result(watching.walk_list(walks.Secret))(call.result, visitor)
	elseif call.does == "secrets.OpenSecrets.add" then
		walks.OpenSecrets(call.on, visitor)
		watching.walk_result(walks.Secret)(call.result, visitor)
	elseif call.does == "secrets.OpenSecrets.lock" then
		walks.OpenSecrets(call.on, visitor)
	elseif call.does == "secrets.NeedsPassword.go_on" then
		walks.NeedsPassword(call.on, visitor)
		watching.walk_result(walks.Opening)(call.result, visitor)
	else
		walks.Secrets(call.on, visitor)
		watching.walk_result(walks.Opening)(call.result, visitor)
	end
end

function M.to_text(call)
	--: is(call, Call)
	if call.does == "secrets.Secret.find_notes" then
		return texts.Secret(call.on) .. ": find_notes()" .. watching.result_text(watching.list_text(texts.Note))(call.result)
	elseif call.does == "secrets.Secret.read_secret" then
		return texts.Secret(call.on) .. ": read_secret()" .. watching.result_text(texts.KeptSecret)(call.result)
	elseif call.does == "secrets.Secret.replace_secret" then
		return texts.Secret(call.on) .. ": replace_secret(" .. texts.KeptSecret(call.given) .. ")" .. watching.result_text(watching.nothing_text)(call.result)
	elseif call.does == "secrets.Secret.remove" then
		return texts.Secret(call.on) .. ": remove()" .. watching.result_text(watching.nothing_text)(call.result)
	elseif call.does == "secrets.OpenSecrets.list" then
		return texts.OpenSecrets(call.on) .. ": list()" .. watching.result_text(watching.list_text(texts.Secret))(call.result)
	elseif call.does == "secrets.OpenSecrets.add" then
		return texts.OpenSecrets(call.on) .. ": add(" .. texts.NewSecret(call.given) .. ")" .. watching.result_text(texts.Secret)(call.result)
	elseif call.does == "secrets.OpenSecrets.lock" then
		return texts.OpenSecrets(call.on) .. ": lock()" .. watching.result_text(watching.nothing_text)(call.result)
	elseif call.does == "secrets.NeedsPassword.go_on" then
		return texts.NeedsPassword(call.on) .. ": go_on(" .. texts.KeptSecret(call.given) .. ")" .. watching.result_text(texts.Opening)(call.result)
	else
		return texts.Secrets(call.on) .. ": open()" .. watching.result_text(texts.Opening)(call.result)
	end
end
--: is_function(M.to_text, { Call }, { String })

-- For the wrappers of interfaces that have these types in them.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
