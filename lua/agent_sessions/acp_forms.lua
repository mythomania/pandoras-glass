-- What an agent asks a person through the Agent Client Protocol with a form (https://agentclientprotocol.com/protocol/v1/elicitation), as session.Questions.
--
--   acp_forms.read(message_text) -> a AskedForm, or nil: it has something that isn't known here. message_text: the whole message, as only there the fields have an order
--   AskedForm: form_questions, for people. fill_form(answers) -> what the agent gets as `content`, or nil, and why not
local json = require("web.json")
local schema = require("net.schema")
local sessions = require("agent_sessions.session")

local M = {}

--: local Json = json.Json
--: local Fields = schema.Fields
--: AskedForm = { form_questions = List(sessions.Question), fill_form = Function({ List(List(sessions.Chosen)) }, { Optional(Fields), String }) }
-- What one can choose, and what it's called in the form.
--: FormChoice = { choice_shown = sessions.Choice, choice_value = Json }
--: FormField = { field_name = String, field_kind = String, field_is_required = Boolean, field_choices = Optional(List(FormChoice)), field_about = Fields }

local fields_of, items_of, text_of, number_of = schema.fields, schema.items, schema.text, schema.number
local NONE = {} --: is(NONE, Fields)
local DEEPEST = 256
local ASKS_FOR = { number = "a number", integer = "a whole number" }
--: is(ASKS_FOR, Map(String, String))

local function choices_in(about, titled_name)
	--: is(about, Fields); is(titled_name, String)
	local plain, titled, all, there = items_of(about.enum), items_of(about[titled_name]), {}, {}
	--: is(all, List(FormChoice)); is(there, Set(String))
	if not plain and not titled then return nil end
	for _, one in ipairs(titled or {}) do
		local own = fields_of(one) or NONE
		local value = text_of(own.const) or ""
		local shown = text_of(own.title) or value
		-- An answer says what is shown, so no two can look the same.
		if there[shown] then shown = shown .. " (" .. value .. ")" end
		there[shown] = true
		all[#all + 1] = { choice_shown = { text = shown, description = text_of(own.description) or "" }, choice_value = value }
	end
	for _, one in ipairs(plain or {}) do all[#all + 1] = { choice_shown = { text = text_of(one) or "", description = "" }, choice_value = one } end
	return all
end
--: is_function(choices_in, { Fields, String }, { Optional(List(FormChoice)) })

local function field_of(name, about, field_is_required)
	--: is(name, String); is(about, Fields); is(field_is_required, Boolean)
	local kind, choices = text_of(about.type), nil
	--: is(choices, Optional(List(FormChoice)))
	if kind == "string" then choices = choices_in(about, "oneOf")
	elseif kind == "boolean" then choices = { { choice_shown = { text = "Yes", description = "" }, choice_value = true }, { choice_shown = { text = "No", description = "" }, choice_value = false } }
	elseif kind == "array" then
		choices = choices_in(fields_of(about.items) or NONE, "anyOf")
		if not choices then return nil end
	elseif not kind or not ASKS_FOR[kind] then return nil end
	return { field_name = name, field_kind = kind or "", field_is_required = field_is_required, field_choices = choices, field_about = about }
end
--: is_function(field_of, { String, Fields, Boolean }, { Optional(FormField) })

local function question_of(field, before)
	--: is(field, FormField); is(before, String)
	local about, shown, lines = field.field_about, {}, {}
	--: is(shown, List(sessions.Choice)); is(lines, List(String))
	for i, one in ipairs(field.field_choices or {}) do shown[i] = one.choice_shown end
	if before ~= "" then lines[1] = before end
	lines[#lines + 1] = text_of(about.title) or field.field_name
	lines[#lines + 1] = text_of(about.description)
	local asks_for, usual = ASKS_FOR[field.field_kind], about.default
	if asks_for then lines[#lines + 1] = "It has to be " .. asks_for end
	if usual ~= nil then lines[#lines + 1] = "Usually: " .. (text_of(usual) or json.write(usual)) end
	if not field.field_is_required then lines[#lines + 1] = "It can be left out" end
	return { text = table.concat(lines, "\n"), choices = shown, can_choose_several = field.field_kind == "array" }
end
--: is_function(question_of, { FormField, String }, { sessions.Question })

local function choice_of(field, text)
	--: is(field, FormField); is(text, String)
	for _, one in ipairs(field.field_choices or {}) do if one.choice_shown.text == text then return one.choice_value end end
	return nil
end
--: is_function(choice_of, { FormField, String }, { Optional(Json) })

-- What was said to one field, or nil, and what is wrong with it: "" if it's only left out.
local function value_of(field, chosen)
	--: is(field, FormField); is(chosen, List(sessions.Chosen))
	local first, about, values = chosen[1], field.field_about, {}
	--: is(values, List(Json))
	if field.field_kind == "array" then
		if not first and not field.field_is_required then return nil, "" end
		for i, one in ipairs(chosen) do
			local value = choice_of(field, one.text)
			if value == nil then return nil, "it isn't one of the choices" end
			values[i] = value
		end
		if #values < (number_of(about.minItems) or 0) or #values > (number_of(about.maxItems) or math.huge) then return nil, "that's too few or too many" end
		return { is = "list", items = values }, ""
	end
	if not first then return nil, field.field_is_required and "it has to be said" or "" end
	if #chosen > 1 then return nil, "it can only be one" end
	if field.field_choices then
		local value = choice_of(field, first.text)
		return value, value == nil and "it isn't one of the choices" or ""
	end
	if field.field_kind == "string" then
		if not json.is_utf8(first.text) then return nil, "it isn't valid UTF-8" end
		return first.text, ""
	end
	local number = tonumber(first.text)
	if not number or number ~= number or number == math.huge or number == -math.huge or field.field_kind == "integer" and number % 1 ~= 0 then return nil, "it has to be " .. (ASKS_FOR[field.field_kind] or "something else") end
	if number < (number_of(about.minimum) or -math.huge) or number > (number_of(about.maximum) or math.huge) then return nil, "it's too small or too large" end
	return number, ""
end
--: is_function(value_of, { FormField, List(sessions.Chosen) }, { Optional(Json), String })

function M.read(message_text)
	--: is(message_text, String)
	local given = fields_of((fields_of((json.read_in_order(message_text, DEEPEST))) or NONE).params) or NONE
	local form = fields_of(given.requestedSchema)
	if given.mode ~= "form" or not form then return nil end
	local properties, required, all, questions = form.properties, {}, {}, {}
	--: is(required, Set(String)); is(all, List(FormField)); is(questions, List(sessions.Question))
	for _, one in ipairs(items_of(form.required) or {}) do required[text_of(one) or ""] = true end
	local own, before = fields_of(properties) or NONE, text_of(given.message) or ""
	local names = type(properties) == "table" and properties.is == "object" and properties.order or {}
	for _, name in ipairs(names) do
		local field = field_of(name, fields_of(own[name]) or NONE, required[name] == true)
		if not field then return nil end
		all[#all + 1] = field
		questions[#questions + 1] = question_of(field, #questions == 0 and before or "")
	end
	-- Then it only asks whether to go on.
	if #questions == 0 then questions[1] = { text = before, choices = { { text = "Yes", description = "" } }, can_choose_several = false } end
	return { form_questions = questions, fill_form = function(answers)
		local content = {} --: is(content, Fields)
		if #all == 0 then
			local first = answers[1]
			if not first or not first[1] or first[1].text ~= "Yes" then return nil, "it can only be agreed to or declined" end
		end
		for i, field in ipairs(all) do
			local value, why = value_of(field, answers[i] or {})
			if value == nil and why ~= "" then return nil, (text_of(field.field_about.title) or field.field_name) .. ": " .. why end
			content[field.field_name] = value
		end
		return content, ""
	end }
end
--: is_function(M.read, { String }, { Optional(AskedForm) })

return M
