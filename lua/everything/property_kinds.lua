-- The kinds of the properties that people set (finding.property_kind), where a person meets them: the question for a value of a kind, and the action that declares one.
--
--   property_kinds.value_param(kind, name, recent) -> the invoking.Param that asks for a value of this kind: its choices where the kind has them, and of what is typed only
--     what is of the kind. recent: values that were set for names lately, the newest first
--   property_kinds.action(kinds, names, told, changed) -> "set_property_kind": takes `name` and `type`, a type as finding.property_kind reads it, or "" for none.
--     One step for Undo. names: the names to offer besides the declared ones. told: everything.doing's Done. changed(): a declaration is another one now
local doing = require("everything.doing")
local invoking = require("actions.invoking")
local kinds_in_store = require("finding.kinds_in_store")
local property = require("finding.property")
local property_kind = require("finding.property_kind")

local M = {}

--: local Choice = invoking.Choice

local function trimmed(text)
	--: is(text, String)
	return text:match("^%s*(.-)%s*$") or ""
end
--: is_function(trimmed, { String }, { String })

local function said_all(all)
	--: is(all, List(property.Property))
	local out = {} --: is(out, List(String))
	for i, one in ipairs(all) do out[i] = property_kind.said(one) end
	return table.concat(out, ", ")
end
--: is_function(said_all, { List(property.Property) }, { String })
M.said_all = said_all

function M.value_param(kind, name, recent)
	--: is(kind, property_kind.Kind); is(name, String); is(recent, List(property.Property))
	local choices, has = {}, {} --: is(choices, List(Choice)); is(has, Set(String))
	if kind.is == "one of" and not kind.is_list then for i, one in ipairs(kind.choices) do choices[i] = { value = one, label = one } end
	elseif kind.is == "yes or no" and not kind.is_list then choices = { { value = "yes", label = "Yes" }, { value = "no", label = "No" } }
	else
		for _, one in ipairs(recent) do
			local text = property_kind.to_text(one)
			if one.name == name and not has[text] and property_kind.value(kind, name, text) then choices[#choices + 1], has[text] = { value = text, label = property_kind.said(one) }, true end
		end
	end
	local label = property_kind.label(kind) .. (kind.is == "date" and ", e.g. 2026-12-27" or "") .. (kind.is_list and ", with commas between them" or "")
	local own = { name = "value", wants = "property value", label = "Value of “" .. name .. "”: " .. label:sub(1, 1):lower() .. label:sub(2), choices = choices, typed = function(words)
		local text = trimmed(words)
		local all = text ~= "" and property_kind.value(kind, name, text) or nil
		local out = {} --: is(out, List(Choice))
		if all then out[1] = { value = text, label = said_all(all) } end
		return out
	end } --: is(own, invoking.Param)
	return own
end
--: is_function(M.value_param, { property_kind.Kind, String, List(property.Property) }, { invoking.Param })

local OFFERED = { "String", "Number", "Boolean", "times.days.Day", "everything.thing.Thing", "List(String)", "List(Number)", "List(times.days.Day)" }

function M.action(kinds, names, told, changed)
	--: is(kinds, kinds_in_store.Kinds); is(names, List(Choice)); is(told, doing.Done); is(changed, Function({}, {}))
	local named, has = {}, {} --: is(named, List(Choice)); is(has, Set(String))
	for _, name in ipairs(kinds.names()) do
		local kind = kinds.of(name)
		named[#named + 1], has[name] = { value = name, label = name, note = kind and property_kind.label(kind) or nil }, true
	end
	for _, one in ipairs(names) do
		local name = one.value
		if type(name) == "string" and not has[name] then named[#named + 1], has[name] = { value = name, label = name, note = "Text" }, true end
	end
	local function types_for(name)
		--: is(name, String)
		local now = kinds.of(name)
		local choices = {} --: is(choices, List(Choice))
		for _, text in ipairs(OFFERED) do
			local kind = property_kind.read(text)
			if kind then choices[#choices + 1] = { value = text, label = property_kind.label(kind), note = text } end
		end
		if now then choices[#choices + 1] = { value = "", label = "No type", note = "Its values are texts" } end
		local own = { name = "type", wants = "property type", label = "Type of “" .. name .. "”" .. (now and " (now: " .. property_kind.label(now) .. ")" or "") .. ", or choices with commas between them", choices = choices, typed = function(words)
			local text = trimmed(words)
			local out = {} --: is(out, List(Choice))
			local kind = property_kind.read(text)
			if kind then
				out[1] = { value = property_kind.write(kind), label = property_kind.label(kind), note = property_kind.write(kind) }
				return out
			end
			local among = {} --: is(among, List(String))
			for part in text:gmatch("[^,]+") do if trimmed(part) ~= "" then among[#among + 1] = trimmed(part) end end
			if #among < 2 then return out end
			for _, is_list in ipairs({ false, true }) do
				local own = { is = "one of", choices = among, is_list = is_list } --: is(own, property_kind.Kind)
				out[#out + 1] = { value = property_kind.write(own), label = property_kind.label(own), note = property_kind.write(own) }
			end
			return out
		end } --: is(own, invoking.Param)
		return own
	end
	--: is_function(types_for, { String }, { invoking.Param })
	local action = { id = "set_property_kind", needs = { { name = "name", wants = "property name", label = "Property name", choices = named, typed = function(words)
		local text = trimmed(words)
		local out = {} --: is(out, List(Choice))
		if text ~= "" then out[1] = { value = text, label = text } end
		return out
	end }, { name = "type", wants = "property type", label = "Type", choices = {}, for_given = function(given)
		local name = given.name
		return type(name) == "string" and types_for(name) or nil
	end } }, run = function(given, context)
		local name, text = given.name, given.type
		if type(name) ~= "string" or name == "" or type(text) ~= "string" then return context.finish() end
		local before, after = kinds.text_of(name), text ~= "" and text or nil
		local kind = after and property_kind.read(after) or nil
		local function declare(new)
			--: is(new, Optional(String))
			return function(hear)
				--: is(hear, Function({ Optional(String) }, {}))
				kinds.declare(name, new, function(why)
					changed()
					hear(why)
				end)
			end
		end
		--: is_function(declare, { Optional(String) }, { Function({ Function({ Optional(String) }, {}) }, {}) })
		declare(after)(function(why)
			local said = kind and "set the type of “" .. name .. "” to " .. property_kind.label(kind):sub(1, 1):lower() .. property_kind.label(kind):sub(2) or "remove the type of “" .. name .. "”"
			if why then told(nil, "Can't set the type of “" .. name .. "”: " .. why .. ".") else told({ text = said, back = declare(before), forth = declare(after) }, "") end
			context.finish()
		end)
	end } --: is(action, invoking.Action)
	return action
end
--: is_function(M.action, { kinds_in_store.Kinds, List(Choice), doing.Done, Function({}, {}) }, { invoking.Action })

return M
