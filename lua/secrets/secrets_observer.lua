-- From lua/secrets/secrets.lua. Made by lua/watching_from_annotations/write_wrappers.lua: don't change it here.
local secrets = require("secrets.secrets")
local results = require("results")
local call_observer = require("call_observer")

--: KeptSecret = {  }
--: Note = { name = String, content = call_observer.ObservedContent }
--: NewSecret = { name = String, notes = List(Note) }
--: Secret_find_notes = { does = "secrets.Secret.find_notes", on = secrets.Secret, result = Optional(results.Result(List(Note))) }
--: Secret_read_secret = { does = "secrets.Secret.read_secret", on = secrets.Secret, result = Optional(results.Result(KeptSecret)) }
--: Secret_replace_secret = { does = "secrets.Secret.replace_secret", on = secrets.Secret, given = KeptSecret, result = Optional(results.Result(results.NoValue)) }
--: Secret_remove = { does = "secrets.Secret.remove", on = secrets.Secret, result = Optional(results.Result(results.NoValue)) }
--: OpenSecrets_list = { does = "secrets.OpenSecrets.list", on = secrets.OpenSecrets, result = Optional(results.Result(List(secrets.Secret))) }
--: OpenSecrets_add = { does = "secrets.OpenSecrets.add", on = secrets.OpenSecrets, given = NewSecret, result = Optional(results.Result(secrets.Secret)) }
--: OpenSecrets_lock = { does = "secrets.OpenSecrets.lock", on = secrets.OpenSecrets, result = Optional(results.Result(results.NoValue)) }
--: NeedsPassword_go_on = { does = "secrets.NeedsPassword.go_on", on = secrets.NeedsPassword, given = KeptSecret, result = Optional(results.Result(secrets.Opening)) }
--: Secrets_open = { does = "secrets.Secrets.open", on = secrets.Secrets, result = Optional(results.Result(secrets.Opening)) }
--: Call = OneOf(Secret_find_notes, Secret_read_secret, Secret_replace_secret, Secret_remove, OpenSecrets_list, OpenSecrets_add, OpenSecrets_lock, NeedsPassword_go_on, Secrets_open)
--: Watcher = { began = call_observer.CallStartedCallback(Call), keeps_content = Optional(Function({ "Note.content" }, { Boolean })) }
--: Visitor = { Secret = Optional(Function({ secrets.Secret }, {})), OpenSecrets = Optional(Function({ secrets.OpenSecrets }, {})), NeedsPassword = Optional(Function({ secrets.NeedsPassword }, {})), Secrets = Optional(Function({ secrets.Secrets }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- By wrapper, the original object, which unwrap() returns.
local Secret_originals = weak_map() --: is(Secret_originals, Map(secrets.Secret, secrets.Secret))
local OpenSecrets_originals = weak_map() --: is(OpenSecrets_originals, Map(secrets.OpenSecrets, secrets.OpenSecrets))
local NeedsPassword_originals = weak_map() --: is(NeedsPassword_originals, Map(secrets.NeedsPassword, secrets.NeedsPassword))
local Secrets_originals = weak_map() --: is(Secrets_originals, Map(secrets.Secrets, secrets.Secrets))

local function keeps(watcher, place)
	--: is(watcher, Watcher)
	--: is(place, "Note.content")
	--: returns(Boolean)
	local keeps_content = watcher.keeps_content
	return keeps_content ~= nil and keeps_content(place)
end

function kinds.KeptSecret(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(secrets.KeptSecret, KeptSecret))
	local function create_observed_value(value)
		--: is(value, secrets.KeptSecret)
		--: returns(KeptSecret)
		local own = {  } --: is(own, KeptSecret)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.KeptSecret(_)
	--: is(_, KeptSecret)
	--: returns(String)
	return "KeptSecret"
end

function kinds.Note(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(secrets.Note, Note))
	local function create_observed_value(value)
		--: is(value, secrets.Note)
		--: returns(Note)
		local own = { name = value.name, content = call_observer.create_content_wrapper(keeps(watcher, "Note.content")).create_observed_value(value.content) } --: is(own, Note)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.Note(value)
	--: is(value, Note)
	--: returns(String)
	return call_observer.format_record("Note", call_observer.format_field("name", call_observer.quote_text(value.name)) .. call_observer.format_field("content", call_observer.text_from_content(value.content)))
end

function kinds.Secret(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(secrets.Secret, secrets.Secret))
	local function unwrap(value)
		--: is(value, secrets.Secret)
		--: returns(secrets.Secret)
		return Secret_originals[value] or value
	end
	local function wrap(value)
		--: is(value, secrets.Secret)
		--: returns(secrets.Secret)
		local own_find_notes = value.find_notes
		local own_read_secret = value.read_secret
		local own_replace_secret = value.replace_secret
		local own_remove = value.remove
		local kept = {} --: is(kept, List(secrets.Secret))
		local function on() return kept[1] or value end
		local wrapped = {
			name = value.name,
			find_notes = call_observer.wrap_async_function(own_find_notes, call_observer.create_list_wrapper(kinds.Note(watcher)), watcher.began, function(result)
				local call = { does = "secrets.Secret.find_notes", on = on(), result = result } --: is(call, Secret_find_notes)
				return call
			end),
			read_secret = call_observer.wrap_async_function(own_read_secret, kinds.KeptSecret(watcher), watcher.began, function(result)
				local call = { does = "secrets.Secret.read_secret", on = on(), result = result } --: is(call, Secret_read_secret)
				return call
			end),
			replace_secret = function(given, told)
			local given_noted = kinds.KeptSecret(watcher).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_replace_secret(kinds.KeptSecret(watcher).unwrap(given), own_told) end, call_observer.no_value_wrapper, watcher.began, function(result)
				local call = { does = "secrets.Secret.replace_secret", on = on(), given = given_noted, result = result } --: is(call, Secret_replace_secret)
				return call
			end)(told)
		end,
			remove = call_observer.wrap_async_function(own_remove, call_observer.no_value_wrapper, watcher.began, function(result)
				local call = { does = "secrets.Secret.remove", on = on(), result = result } --: is(call, Secret_remove)
				return call
			end),
		} --: is(wrapped, secrets.Secret)
		kept[1] = wrapped
		Secret_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.Secret(value)
	--: is(value, secrets.Secret)
	--: returns(String)
	return call_observer.format_record("Secret", call_observer.format_field("name", call_observer.quote_text(value.name)))
end
function walks.Secret(value, visitor)
	--: is(value, secrets.Secret)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.Secret
	if take then take(value) end
end

function kinds.NewSecret(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(secrets.NewSecret, NewSecret))
	local function create_observed_value(value)
		--: is(value, secrets.NewSecret)
		--: returns(NewSecret)
		local own = { name = value.name, notes = call_observer.create_list_wrapper(kinds.Note(watcher)).create_observed_value(value.notes) } --: is(own, NewSecret)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.NewSecret(value)
	--: is(value, NewSecret)
	--: returns(String)
	return call_observer.format_record("NewSecret", call_observer.format_field("name", call_observer.quote_text(value.name)) .. call_observer.format_field("notes", call_observer.create_list_formatter(texts.Note)(value.notes)))
end

function kinds.OpenSecrets(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(secrets.OpenSecrets, secrets.OpenSecrets))
	local function unwrap(value)
		--: is(value, secrets.OpenSecrets)
		--: returns(secrets.OpenSecrets)
		return OpenSecrets_originals[value] or value
	end
	local function wrap(value)
		--: is(value, secrets.OpenSecrets)
		--: returns(secrets.OpenSecrets)
		local own_list = value.list
		local own_add = value.add
		local own_lock = value.lock
		local kept = {} --: is(kept, List(secrets.OpenSecrets))
		local function on() return kept[1] or value end
		local wrapped = {
			list = call_observer.wrap_async_function(own_list, call_observer.create_list_wrapper(kinds.Secret(watcher)), watcher.began, function(result)
				local call = { does = "secrets.OpenSecrets.list", on = on(), result = result } --: is(call, OpenSecrets_list)
				return call
			end),
			add = function(given, told)
			local given_noted = kinds.NewSecret(watcher).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_add(kinds.NewSecret(watcher).unwrap(given), own_told) end, kinds.Secret(watcher), watcher.began, function(result)
				local call = { does = "secrets.OpenSecrets.add", on = on(), given = given_noted, result = result } --: is(call, OpenSecrets_add)
				return call
			end)(told)
		end,
			lock = own_lock and call_observer.wrap_async_function(own_lock, call_observer.no_value_wrapper, watcher.began, function(result)
				local call = { does = "secrets.OpenSecrets.lock", on = on(), result = result } --: is(call, OpenSecrets_lock)
				return call
			end) or nil,
		} --: is(wrapped, secrets.OpenSecrets)
		kept[1] = wrapped
		OpenSecrets_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.OpenSecrets(_)
	--: is(_, secrets.OpenSecrets)
	--: returns(String)
	return "OpenSecrets"
end
function walks.OpenSecrets(value, visitor)
	--: is(value, secrets.OpenSecrets)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.OpenSecrets
	if take then take(value) end
end

function kinds.AreOpen(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(secrets.AreOpen, secrets.AreOpen))
	local function unwrap(value)
		--: is(value, secrets.AreOpen)
		--: returns(secrets.AreOpen)
		return { discriminator = "open", secrets = kinds.OpenSecrets(watcher).unwrap(value.secrets) }
	end
	local function wrap(value)
		--: is(value, secrets.AreOpen)
		--: returns(secrets.AreOpen)
		return {
			discriminator = "open",
			secrets = kinds.OpenSecrets(watcher).wrap(value.secrets),
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.AreOpen(value)
	--: is(value, secrets.AreOpen)
	--: returns(String)
	return call_observer.format_record("AreOpen", call_observer.format_field("secrets", texts.OpenSecrets(value.secrets)))
end
function walks.AreOpen(value, visitor)
	--: is(value, secrets.AreOpen)
	--: is(visitor, Visitor)
	--: returns()
	walks.OpenSecrets(value.secrets, visitor)
end

function kinds.NeedsPassword(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(secrets.NeedsPassword, secrets.NeedsPassword))
	local function unwrap(value)
		--: is(value, secrets.NeedsPassword)
		--: returns(secrets.NeedsPassword)
		return NeedsPassword_originals[value] or value
	end
	local function wrap(value)
		--: is(value, secrets.NeedsPassword)
		--: returns(secrets.NeedsPassword)
		local own_go_on = value.go_on
		local kept = {} --: is(kept, List(secrets.NeedsPassword))
		local function on() return kept[1] or value end
		local wrapped = {
			discriminator = "needs password",
			is_first = value.is_first,
			go_on = function(given, told)
			local given_noted = kinds.KeptSecret(watcher).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_go_on(kinds.KeptSecret(watcher).unwrap(given), own_told) end, kinds.Opening(watcher), watcher.began, function(result)
				local call = { does = "secrets.NeedsPassword.go_on", on = on(), given = given_noted, result = result } --: is(call, NeedsPassword_go_on)
				return call
			end)(told)
		end,
		} --: is(wrapped, secrets.NeedsPassword)
		kept[1] = wrapped
		NeedsPassword_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.NeedsPassword(value)
	--: is(value, secrets.NeedsPassword)
	--: returns(String)
	return call_observer.format_record("NeedsPassword", call_observer.format_field("is_first", call_observer.text_from_boolean(value.is_first)))
end
function walks.NeedsPassword(value, visitor)
	--: is(value, secrets.NeedsPassword)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.NeedsPassword
	if take then take(value) end
end

function kinds.Opening(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(secrets.Opening, secrets.Opening))
	local function unwrap(value)
		--: is(value, secrets.Opening)
		--: returns(secrets.Opening)
		if value.discriminator == "open" then return kinds.AreOpen(watcher).unwrap(value)
		else return kinds.NeedsPassword(watcher).unwrap(value) end
	end
	local function wrap(value)
		--: is(value, secrets.Opening)
		--: returns(secrets.Opening)
		if value.discriminator == "open" then return kinds.AreOpen(watcher).wrap(value)
		else return kinds.NeedsPassword(watcher).wrap(value) end
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.Opening(value)
	--: is(value, secrets.Opening)
	--: returns(String)
		if value.discriminator == "open" then return texts.AreOpen(value)
		else return texts.NeedsPassword(value) end
end
function walks.Opening(value, visitor)
	--: is(value, secrets.Opening)
	--: is(visitor, Visitor)
	--: returns()
		if value.discriminator == "open" then walks.AreOpen(value, visitor)
		else walks.NeedsPassword(value, visitor) end
end

function kinds.Secrets(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(secrets.Secrets, secrets.Secrets))
	local function unwrap(value)
		--: is(value, secrets.Secrets)
		--: returns(secrets.Secrets)
		return Secrets_originals[value] or value
	end
	local function wrap(value)
		--: is(value, secrets.Secrets)
		--: returns(secrets.Secrets)
		local own_open = value.open
		local kept = {} --: is(kept, List(secrets.Secrets))
		local function on() return kept[1] or value end
		local wrapped = {
			open = call_observer.wrap_async_function(own_open, kinds.Opening(watcher), watcher.began, function(result)
				local call = { does = "secrets.Secrets.open", on = on(), result = result } --: is(call, Secrets_open)
				return call
			end),
		} --: is(wrapped, secrets.Secrets)
		kept[1] = wrapped
		Secrets_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.Secrets(_)
	--: is(_, secrets.Secrets)
	--: returns(String)
	return "Secrets"
end
function walks.Secrets(value, visitor)
	--: is(value, secrets.Secrets)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.Secrets
	if take then take(value) end
end

function M.Secret(value, watcher)
	--: is(value, secrets.Secret)
	--: is(watcher, Watcher)
	--: returns(secrets.Secret)
	return kinds.Secret(watcher).wrap(value)
end

function M.OpenSecrets(value, watcher)
	--: is(value, secrets.OpenSecrets)
	--: is(watcher, Watcher)
	--: returns(secrets.OpenSecrets)
	return kinds.OpenSecrets(watcher).wrap(value)
end

function M.NeedsPassword(value, watcher)
	--: is(value, secrets.NeedsPassword)
	--: is(watcher, Watcher)
	--: returns(secrets.NeedsPassword)
	return kinds.NeedsPassword(watcher).wrap(value)
end

function M.Secrets(value, watcher)
	--: is(value, secrets.Secrets)
	--: is(watcher, Watcher)
	--: returns(secrets.Secrets)
	return kinds.Secrets(watcher).wrap(value)
end

function M.visit(call, visitor)
	--: is(call, Call)
	--: is(visitor, Visitor)
	--: returns()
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
		call_observer.walk_result(call_observer.walk_list(walks.Secret))(call.result, visitor)
	elseif call.does == "secrets.OpenSecrets.add" then
		walks.OpenSecrets(call.on, visitor)
		call_observer.walk_result(walks.Secret)(call.result, visitor)
	elseif call.does == "secrets.OpenSecrets.lock" then
		walks.OpenSecrets(call.on, visitor)
	elseif call.does == "secrets.NeedsPassword.go_on" then
		walks.NeedsPassword(call.on, visitor)
		call_observer.walk_result(walks.Opening)(call.result, visitor)
	else
		walks.Secrets(call.on, visitor)
		call_observer.walk_result(walks.Opening)(call.result, visitor)
	end
end

function M.to_text(call)
	--: is(call, Call)
	--: returns(String)
	if call.does == "secrets.Secret.find_notes" then
		return texts.Secret(call.on) .. ": find_notes()" .. call_observer.create_result_formatter(call_observer.create_list_formatter(texts.Note))(call.result)
	elseif call.does == "secrets.Secret.read_secret" then
		return texts.Secret(call.on) .. ": read_secret()" .. call_observer.create_result_formatter(texts.KeptSecret)(call.result)
	elseif call.does == "secrets.Secret.replace_secret" then
		return texts.Secret(call.on) .. ": replace_secret(" .. texts.KeptSecret(call.given) .. ")" .. call_observer.create_result_formatter(call_observer.text_from_no_value)(call.result)
	elseif call.does == "secrets.Secret.remove" then
		return texts.Secret(call.on) .. ": remove()" .. call_observer.create_result_formatter(call_observer.text_from_no_value)(call.result)
	elseif call.does == "secrets.OpenSecrets.list" then
		return texts.OpenSecrets(call.on) .. ": list()" .. call_observer.create_result_formatter(call_observer.create_list_formatter(texts.Secret))(call.result)
	elseif call.does == "secrets.OpenSecrets.add" then
		return texts.OpenSecrets(call.on) .. ": add(" .. texts.NewSecret(call.given) .. ")" .. call_observer.create_result_formatter(texts.Secret)(call.result)
	elseif call.does == "secrets.OpenSecrets.lock" then
		return texts.OpenSecrets(call.on) .. ": lock()" .. call_observer.create_result_formatter(call_observer.text_from_no_value)(call.result)
	elseif call.does == "secrets.NeedsPassword.go_on" then
		return texts.NeedsPassword(call.on) .. ": go_on(" .. texts.KeptSecret(call.given) .. ")" .. call_observer.create_result_formatter(texts.Opening)(call.result)
	else
		return texts.Secrets(call.on) .. ": open()" .. call_observer.create_result_formatter(texts.Opening)(call.result)
	end
end

-- For the wrapper modules of interfaces that use these types.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
