-- Gives an action another key: listens for it, and says whose key it was. docs/program.md, "Shortcuts".
--
--   key_setting.new(options) -> Setter. options:
--     defaults: the bindings as they ship. own(): the person's keys by command. bound: what applies now. name(id): the action's label; nil: people don't know it by name
--     keep(id, keys): the keys that this command has from now on, or nil for its default ones -> whether that was kept
--   Setter: listen(id) -> Listening
--   Listening: says(): what the person can do now. hear(key) -> what came of it, once it's over ("": nothing to say); nil: it still listens. changed: the commands that got other keys
--   key_setting.with_own(defaults, own, is_action) -> the defaults, and a binding for each action with a key of the person's that has none there
--   A command of the settings can be an action with arguments (actions.bound_action), such as "set_property name=rating value=5": a binding of its own, under that text
--   key_setting.action_of(id) -> the id of the action that such a command runs; of any other its own
--   key_setting.named(keys, pointer) -> the person's keys by command, with an entry for each action with arguments that is only bound to the pointer, as nothing else names it
local bindings = require("ui.input_bindings")
local controls = require("ui.control")
local given = require("actions.bound_action")

local M = {}

-- Where actions are run by keys; those of a text have their own.
local SCOPE, SCOPES = "thing", { "thing", "text" } --: is(SCOPES, List(String))

--: Keys = Map(String, List(String))
--: Options = {
--:   defaults = List(bindings.Binding),
--:   own = Function({}, { Keys }),
--:   bound = bindings.BindingIndex,
--:   name = Function({ String }, { Optional(String) }),
--:   keep = Function({ String, Optional(List(String)) }, { Boolean }),
--: }
--: is_data_type(Options)
--: Listening = {
--:   says = Function({}, { String }),
--:   hear = Function({ controls.Key }, { Optional(String) }),
--:   changed = Set(String),
--: }
--: Setter = { listen = Function({ String }, { Listening }) }

-- Whether it's no key for typing, so that it can also apply in a text.
local function is_free_in_text(key)
	--: is(key, String)
	--: returns(Boolean)
	return key:find("ctrl+", 1, true) ~= nil or key:find("alt+", 1, true) ~= nil or key:find("super+", 1, true) ~= nil or key:find("^f%d+$") ~= nil or key:find("^shift%+f%d+$") ~= nil
end

function M.action_of(id)
	--: is(id, String)
	--: returns(String)
	local own, has = given.parse(id)
	return own and has and own.action_id or id
end

function M.named(keys, pointer)
	--: is(keys, Keys); is(pointer, Keys)
	--: returns(Keys)
	local out = {} --: is(out, Keys)
	for id, own in pairs(keys) do out[id] = own end
	for id in pairs(pointer) do
		local _, has = given.parse(id)
		if has and not out[id] then out[id] = {} end
	end
	return out
end

function M.with_own(defaults, own, is_action)
	--: is(defaults, List(bindings.Binding)); is(own, Keys); is(is_action, Function({ String }, { Boolean }))
	--: returns(List(bindings.Binding))
	local out, has, ids = {}, {}, {} --: is(out, List(bindings.Binding)); is(has, Set(String)); is(ids, List(String))
	for i, one in ipairs(defaults) do out[i], has[one.id] = one, true end
	for id in pairs(own) do if not has[id] and is_action(id) then ids[#ids + 1] = id end end
	table.sort(ids)
	for _, id in ipairs(ids) do
		local is_free = true
		for _, key in ipairs(own[id] or {}) do is_free = is_free and is_free_in_text(key) end
		local with, has = given.parse(id)
		out[#out + 1] = { id = id, scope = SCOPE, key_inputs = {}, applies_in_text = is_free, command_id = with and has and with.action_id or nil, arguments = with and has and with.preset_arguments or nil }
	end
	return out
end

function M.new(o)
	--: is(o, Options)
	--: returns(Setter)
	local function default_of(id)
		--: is(id, String)
		--: returns(List(String))
		for _, one in ipairs(o.defaults) do if one.id == id and (one.scope == SCOPE or one.scope == "text") then return one.key_inputs or {} end end
		return {}
	end
	local function keys_of(id)
		--: is(id, String)
		--: returns(List(String))
		return o.own()[id] or default_of(id)
	end
	local function is_same(a, b)
		--: is(a, List(String)); is(b, List(String))
		--: returns(Boolean)
		if #a ~= #b then return false end
		for i, one in ipairs(a) do if b[i] ~= one then return false end end
		return true
	end
	local function set(id, keys)
		--: is(id, String); is(keys, List(String))
		--: returns(Boolean)
		local default = default_of(id)
		-- What is as it ships isn't kept as the person's.
		if is_same(keys, default) then return o.keep(id, nil) end
		return o.keep(id, keys)
	end
	-- The other commands with one of these keys, each once.
	local function others_with(id, keys)
		--: is(id, String); is(keys, List(String))
		--: returns(List(String))
		local out, seen = {}, { [id] = true } --: is(out, List(String)); is(seen, Set(String))
		for _, key in ipairs(keys) do
			for _, scope in ipairs(SCOPES) do
				for _, one in ipairs(o.bound.bindings_by_input[scope .. " " .. key] or {}) do
					if not seen[one.id] and not one.is_fallback then out[#out + 1], seen[one.id] = one.id, true end
				end
			end
		end
		return out
	end
	local function has_any(keys, of)
		--: is(keys, List(String)); is(of, List(String))
		--: returns(Boolean)
		for _, one in ipairs(keys) do for _, other in ipairs(of) do if one == other then return true end end end
		return false
	end
	-- Several commands can share a default key, and each applies where the others don't, as "save" and the one that says that there's nothing to save. Whoever took the key took it
	-- from all of them, so with one of them the others that are left without a key get it back, too.
	local function restore_companions(keys)
		--: is(keys, List(String))
		--: returns(Boolean)
		local own = o.own()
		for _, one in ipairs(o.defaults) do
			local now = own[one.id]
			if now and #now == 0 and has_any(keys, one.key_inputs or {}) and not o.keep(one.id, nil) then return false end
		end
		return true
	end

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
			--: returns(Optional(String))
			local others, names = others_with(id, keys), {} --: is(names, List(String))
			if #others > 0 and press ~= wanted then
				for _, other in ipairs(others) do
					local name = o.name(other)
					if name then names[#names + 1] = "“" .. name .. "”" end
				end
				local shown, pressed = {}, bindings.get_key_label(press) --: is(shown, List(String))
				for i, one in ipairs(keys) do shown[i] = bindings.get_key_label(one) end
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
		return { changed = changed, says = function()
			if wanted then return question end
			return "Press the new shortcut." .. (#before > 0 and " Backspace: no shortcut." or "") .. (can_restore and " Delete: restore the default (" .. bindings.get_key_label(default[1] or "") .. ")." or "") .. " Esc: cancel."
		end, hear = function(e)
			if bindings.is_modifier(e) or e.is_repeat then return nil end
			local key = bindings.input_from_key_event(e)
			if not key then return nil end
			if key == "escape" then return "" end
			if key == "backspace" then return #before > 0 and give({}, key, "Shortcut removed") or nil end
			if key == "delete" then return can_restore and give(default, key, "Default shortcut restored") or nil end
			if has_any({ key }, before) then return "" end
			return give({ key }, key, "Shortcut set")
		end }
	end }
end

return M
