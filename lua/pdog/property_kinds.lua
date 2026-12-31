-- The kinds of the properties that people set (search.property_type), where a person meets them: the question for a value of a kind, and the action that declares one.
--
--   property_kinds.value_param(kind, name, recent) -> the invoking.Param that asks for a value of this kind: its choices where the kind has them, and of what is typed only
--     what is of the kind. recent: values that were set for names lately, the newest first
--   property_kinds.action(kinds, names, told, changed) -> "set_property_kind": takes `name` and `type`, a type as search.property_type reads it, or "" for none.
--     One step for Undo. names: the names to offer besides the declared ones. told: pdog.undoable_actions's Done. changed(): a declaration is another one now
local doing = require("pdog.undoable_actions")
local invoking = require("actions.action")
local kinds_in_store = require("search.stored_property_types")
local property = require("search.property")
local property_kind = require("search.property_type")

local M = {}

--: local Choice = invoking.ParameterChoice

local function trimmed(text)
	--: is(text, String)
	--: returns(String)
	return text:match("^%s*(.-)%s*$") or ""
end

local function said_all(all)
	--: is(all, List(property.Property))
	--: returns(String)
	local out = {} --: is(out, List(String))
	for i, one in ipairs(all) do out[i] = property_kind.display_text_from_property(one) end
	return table.concat(out, ", ")
end
M.said_all = said_all

function M.value_param(kind, name, recent)
	--: is(kind, property_kind.PropertyType); is(name, String); is(recent, List(property.Property))
	--: returns(invoking.ActionParameter)
	local choices, has = {}, {} --: is(choices, List(Choice)); is(has, Set(String))
	if kind.discriminator == "one of" and not kind.is_list then for i, one in ipairs(kind.choices) do choices[i] = { value = one, label = one } end
	elseif kind.discriminator == "yes or no" and not kind.is_list then choices = { { value = "yes", label = "Yes" }, { value = "no", label = "No" } }
	else
		for _, one in ipairs(recent) do
			local text = property_kind.stored_text_from_property(one)
			if one.name == name and not has[text] and property_kind.properties_from_input(kind, name, text) then choices[#choices + 1], has[text] = { value = text, label = property_kind.display_text_from_property(one) }, true end
		end
	end
	local label = property_kind.get_label(kind) .. (kind.discriminator == "date" and ", e.g. 2026-12-27" or "") .. (kind.is_list and ", with commas between them" or "")
	local own = { name = "value", value_type = "property value", label = "Value of “" .. name .. "”: " .. label:sub(1, 1):lower() .. label:sub(2), choices = choices, list_choices_for_input = function(words)
		local text = trimmed(words)
		local all = text ~= "" and property_kind.properties_from_input(kind, name, text) or nil
		local out = {} --: is(out, List(Choice))
		if all then out[1] = { value = text, label = said_all(all) } end
		return out
	end } --: is(own, invoking.ActionParameter)
	return own
end

local OFFERED = { "String", "Number", "Boolean", "times.days.Day", "pdog.resource.Thing", "List(String)", "List(Number)", "List(times.days.Day)" }

function M.action(kinds, names, told, changed)
	--: is(kinds, kinds_in_store.PropertyTypeStore); is(names, List(Choice)); is(told, doing.Done); is(changed, Function({}, {}))
	--: returns(invoking.Action)
	local named, has = {}, {} --: is(named, List(Choice)); is(has, Set(String))
	for _, name in ipairs(kinds.list_names_with_type()) do
		local kind = kinds.find_property_type(name)
		named[#named + 1], has[name] = { value = name, label = name, secondary_text = kind and property_kind.get_label(kind) or nil }, true
	end
	for _, one in ipairs(names) do
		local name = one.value
		if type(name) == "string" and not has[name] then named[#named + 1], has[name] = { value = name, label = name, secondary_text = "Text" }, true end
	end
	local function types_for(name)
		--: is(name, String)
		--: returns(invoking.ActionParameter)
		local now = kinds.find_property_type(name)
		local choices = {} --: is(choices, List(Choice))
		for _, text in ipairs(OFFERED) do
			local kind = property_kind.parse(text)
			if kind then choices[#choices + 1] = { value = text, label = property_kind.get_label(kind), secondary_text = text } end
		end
		if now then choices[#choices + 1] = { value = "", label = "No type", secondary_text = "Its values are texts" } end
		local own = { name = "type", value_type = "property type", label = "Type of “" .. name .. "”" .. (now and " (now: " .. property_kind.get_label(now) .. ")" or "") .. ", or choices with commas between them", choices = choices, list_choices_for_input = function(words)
			local text = trimmed(words)
			local out = {} --: is(out, List(Choice))
			local kind = property_kind.parse(text)
			if kind then
				out[1] = { value = property_kind.serialize(kind), label = property_kind.get_label(kind), secondary_text = property_kind.serialize(kind) }
				return out
			end
			local among = {} --: is(among, List(String))
			for part in text:gmatch("[^,]+") do if trimmed(part) ~= "" then among[#among + 1] = trimmed(part) end end
			if #among < 2 then return out end
			for _, is_list in ipairs({ false, true }) do
				local own = { discriminator = "one of", choices = among, is_list = is_list } --: is(own, property_kind.PropertyType)
				out[#out + 1] = { value = property_kind.serialize(own), label = property_kind.get_label(own), secondary_text = property_kind.serialize(own) }
			end
			return out
		end } --: is(own, invoking.ActionParameter)
		return own
	end
	local action = { id = "set_property_kind", required_parameters = { { name = "name", value_type = "property name", label = "Property name", choices = named, list_choices_for_input = function(words)
		local text = trimmed(words)
		local out = {} --: is(out, List(Choice))
		if text ~= "" then out[1] = { value = text, label = text } end
		return out
	end }, { name = "type", value_type = "property type", label = "Type", choices = {}, resolve_with_arguments = function(given)
		local name = given.name
		return type(name) == "string" and types_for(name) or nil
	end } }, run = function(given, context)
		local name, text = given.name, given.type
		if type(name) ~= "string" or name == "" or type(text) ~= "string" then return context.finish() end
		local before, after = kinds.find_property_type_text(name), text ~= "" and text or nil
		local kind = after and property_kind.parse(after) or nil
		local function declare(new)
			--: is(new, Optional(String))
			--: returns(Function({ Function({ Optional(String) }, {}) }, {}))
			return function(hear)
				--: is(hear, Function({ Optional(String) }, {}))
				kinds.declare_property_type(name, new, function(why)
					changed()
					hear(why)
				end)
			end
		end
		declare(after)(function(why)
			local said = kind and "set the type of “" .. name .. "” to " .. property_kind.get_label(kind):sub(1, 1):lower() .. property_kind.get_label(kind):sub(2) or "remove the type of “" .. name .. "”"
			if why then told(nil, "Can't set the type of “" .. name .. "”: " .. why .. ".") else told({ text = said, back = declare(before), forth = declare(after) }, "") end
			context.finish()
		end)
	end } --: is(action, invoking.Action)
	return action
end

return M
