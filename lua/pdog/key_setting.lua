-- Gives an action another key: listens for it, and says whose key it was. docs/program.md, "Shortcuts".
--
--   key_setting.new(options) -> Setter. options:
--     defaults: the bindings as they ship. own(): the person's keys by command. bound: what applies now. name(id): the action's label; nil: people don't know it by name
--     keep(id, keys): the keys that this command has from now on, or nil for its default ones -> whether that was kept
--   Setter: listen(id) -> Listening
--   Listening: says(): what the person can do now. hear(key) -> what came of it, once it's over ("": nothing to say); nil: it still listens. changed: the commands that got other keys
--   key_setting.with_own(defaults, own, is_action) -> the defaults, and a binding for each action with a key of the person's that has none there
--   A command of the settings can be an action with arguments (actions.given), such as "set_property name=rating value=5": a binding of its own, under that text
--   key_setting.action_of(id) -> the id of the action that such a command runs; of any other its own
--   key_setting.named(keys, pointer) -> the person's keys by command, with an entry for each action with arguments that is only bound to the pointer, as nothing else names it
local bindings = require("ui.bindings")
local controls = require("ui.control")
local given = require("actions.given")

local M = {}

-- Where actions are run by keys; those of a text have their own.
local SCOPE, SCOPES = "thing", { "thing", "text" } --: is(SCOPES, List(String))

--: Keys = Map(String, List(String))
--: Options = {
--:   defaults = List(bindings.Binding),
--:   own = Function({}, { Keys }),
--:   bound = bindings.Bound,
--:   name = Function({ String }, { Optional(String) }),
--:   keep = Function({ String, Optional(List(String)) }, { Boolean }),
--: }
--: Listening = {
--:   says = Function({}, { String }),
--:   hear = Function({ controls.Key }, { Optional(String) }),
--:   changed = Set(String),
--: }
--: Setter = { listen = Function({ String }, { Listening }) }

-- Whether it's no key for typing, so that it can also apply in a text.
local function is_free_in_text(key) return key:find("ctrl+", 1, true) ~= nil or key:find("alt+", 1, true) ~= nil or key:find("super+", 1, true) ~= nil or key:find("^f%d+$") ~= nil or key:find("^shift%+f%d+$") ~= nil end
--: is_function(is_free_in_text, { String }, { Boolean })

function M.action_of(id)
	--: is(id, String)
	local own, has = given.read(id)
	return own and has and own.id or id
end
--: is_function(M.action_of, { String }, { String })

function M.named(keys, pointer)
	--: is(keys, Keys); is(pointer, Keys)
	local out = {} --: is(out, Keys)
	for id, own in pairs(keys) do out[id] = own end
	for id in pairs(pointer) do
		local _, has = given.read(id)
		if has and not out[id] then out[id] = {} end
	end
	return out
end
--: is_function(M.named, { Keys, Keys }, { Keys })

function M.with_own(defaults, own, is_action)
	--: is(defaults, List(bindings.Binding)); is(own, Keys); is(is_action, Function({ String }, { Boolean }))
	local out, has, ids = {}, {}, {} --: is(out, List(bindings.Binding)); is(has, Set(String)); is(ids, List(String))
	for i, one in ipairs(defaults) do out[i], has[one.id] = one, true end
	for id in pairs(own) do if not has[id] and is_action(id) then ids[#ids + 1] = id end end
	table.sort(ids)
	for _, id in ipairs(ids) do
		local is_free = true
		for _, key in ipairs(own[id] or {}) do is_free = is_free and is_free_in_text(key) end
		local with, has = given.read(id)
		out[#out + 1] = { id = id, scope = SCOPE, keys = {}, in_text = is_free, runs = with and has and with.id or nil, args = with and has and with.args or nil }
	end
	return out
end
--: is_function(M.with_own, { List(bindings.Binding), Keys, Function({ String }, { Boolean }) }, { List(bindings.Binding) })

function M.new(o)
	--: is(o, Options)
	local function default_of(id)
		--: is(id, String)
		for _, one in ipairs(o.defaults) do if one.id == id and (one.scope == SCOPE or one.scope == "text") then return one.keys or {} end end
		return {}
	end
	--: is_function(default_of, { String }, { List(String) })
	local function keys_of(id)
		--: is(id, String)
		return o.own()[id] or default_of(id)
	end
	--: is_function(keys_of, { String }, { List(String) })
	local function is_same(a, b)
		--: is(a, List(String)); is(b, List(String))
		if #a ~= #b then return false end
		for i, one in ipairs(a) do if b[i] ~= one then return false end end
		return true
	end
	--: is_function(is_same, { List(String), List(String) }, { Boolean })
	local function set(id, keys)
		--: is(id, String); is(keys, List(String))
		local default = default_of(id)
		-- What is as it ships isn't kept as the person's.
		if is_same(keys, default) then return o.keep(id, nil) end
		return o.keep(id, keys)
	end
	--: is_function(set, { String, List(String) }, { Boolean })
	-- The other commands with one of these keys, each once.
	local function others_with(id, keys)
		--: is(id, String); is(keys, List(String))
		local out, seen = {}, { [id] = true } --: is(out, List(String)); is(seen, Set(String))
		for _, key in ipairs(keys) do
			for _, scope in ipairs(SCOPES) do
				for _, one in ipairs(o.bound.by_press[scope .. " " .. key] or {}) do
					if not seen[one.id] and not one.if_unused then out[#out + 1], seen[one.id] = one.id, true end
				end
			end
		end
		return out
	end
	--: is_function(others_with, { String, List(String) }, { List(String) })
	local function has_any(keys, of)
		--: is(keys, List(String)); is(of, List(String))
		for _, one in ipairs(keys) do for _, other in ipairs(of) do if one == other then return true end end end
		return false
	end
	--: is_function(has_any, { List(String), List(String) }, { Boolean })
	-- Several commands can share a default key, and each applies where the others don't, as "save" and the one that says that there's nothing to save. Whoever took the key took it
	-- from all of them, so with one of them the others that are left without a key get it back, too.
	local function restore_companions(keys)
		--: is(keys, List(String))
		local own = o.own()
		for _, one in ipairs(o.defaults) do
			local now = own[one.id]
			if now and #now == 0 and has_any(keys, one.keys or {}) and not o.keep(one.id, nil) then return false end
		end
		return true
	end
	--: is_function(restore_companions, { List(String) }, { Boolean })

	return { listen = function(id)
		--: is(id, String)
		-- The press that would take a key from another action, once it was pressed, and what's said of it.
		local wanted, question = nil, "" --: is(wanted, Optional(String))
		local before, default = keys_of(id), default_of(id)
		local can_restore = #default > 0 and not is_same(before, default)
		local changed = {} --: is(changed, Set(String))
		-- press: again, it takes the keys that others have.
		local function give(keys, press, done)
			--: is(keys, List(String)); is(press, String); is(done, String)
			local others, names = others_with(id, keys), {} --: is(names, List(String))
			if #others > 0 and press ~= wanted then
				for _, other in ipairs(others) do
					local name = o.name(other)
					if name then names[#names + 1] = "“" .. name .. "”" end
				end
				local shown, pressed = {}, bindings.name_of(press) --: is(shown, List(String))
				for i, one in ipairs(keys) do shown[i] = bindings.name_of(one) end
				wanted, question = press, table.concat(shown, ", ") .. (#shown > 1 and " are" or " is") .. " already used for " .. (#names > 0 and table.concat(names, " and ") or "something else") .. ". Press " .. pressed .. " again to use " .. (#shown > 1 and "them" or "it") .. " here instead."
				return nil
			end
			for _, other in ipairs(others) do
				local left = {} --: is(left, List(String))
				for _, one in ipairs(keys_of(other)) do if not has_any({ one }, keys) then left[#left + 1] = one end end
				changed[other] = true
				if not set(other, left) then return "" end
			end
			changed[id] = true
			if not set(id, keys) or is_same(keys, default) and not restore_companions(keys) then return "" end
			return done
		end
		--: is_function(give, { List(String), String, String }, { Optional(String) })
		return { changed = changed, says = function()
			if wanted then return question end
			return "Press the new shortcut." .. (#before > 0 and " Backspace: no shortcut." or "") .. (can_restore and " Delete: restore the default (" .. bindings.name_of(default[1] or "") .. ")." or "") .. " Esc: cancel."
		end, hear = function(e)
			if bindings.is_modifier(e) or e.again then return nil end
			local key = bindings.of_key(e)
			if not key then return nil end
			if key == "escape" then return "" end
			if key == "backspace" then return #before > 0 and give({}, key, "Shortcut removed") or nil end
			if key == "delete" then return can_restore and give(default, key, "Default shortcut restored") or nil end
			if has_any({ key }, before) then return "" end
			return give({ key }, key, "Shortcut set")
		end }
	end }
end
--: is_function(M.new, { Options }, { Setter })

return M
