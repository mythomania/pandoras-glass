-- What a field in which conditions are typed shows and offers: a name with its colon and its value as a token (Field:set_token_reader() of ui.text_field), and how the piece at the caret
-- could go on. The text stays what is typed, pasted and kept (pdog.query_tokens reads it); nothing here keeps conditions.
--
--   typed_conditions.tokens(text) -> every name with a colon and what is behind it, as set_token_reader() takes them: what the search window's text compares

--   typed_conditions.new(options) -> pdog.command_palette's Conditions: tokens, and suggest(text, caret) -> List(Suggestion): for the piece where the caret is (a byte, from 0). options:
--     names() -> the names of the properties that people set, to offer. kind_of(name) -> the declared kind (search.property_type), or nil
--     recent() -> the properties that were set lately, the newest first: their values are offered for a name whose kind has no choices
--     today() -> the day it is; nil: no days are offered for a date
--     knows_metadata: the names that the search knows by itself are offered too (typed_names.listed). scopes() -> the words behind "in:"; nil: none
--     A Suggestion is pdog.list_sorting's.
--   typed_conditions.plain(scopes) -> the same where nobody sets properties: the names that the search knows by itself, and the sources behind "in:"
--   Before the colon, names are offered that begin as the word does, from its second letter on. Behind it: the choices of a `OneOf`, yes and no, days for a date,
--   and for any other name what was set under it lately.
local arranging = require("pdog.list_sorting")
local days = require("times.days")
local editors = require("text.editor")
local finders = require("pdog.command_palette")
local property = require("search.property")
local property_kind = require("search.property_type")
local texts = require("unicode.text_operations")
local typed_names = require("pdog.query_tokens")

local M = {}

--: local Suggestion = arranging.Suggestion
--: Options = {
--:   names = Function({}, { List(String) }),
--:   kind_of = Function({ String }, { Optional(property_kind.PropertyType) }),
--:   recent = Function({}, { List(property.Property) }),
--:   today = Optional(Function({}, { days.Day })),
--:   knows_metadata = Boolean,
--:   scopes = Optional(Function({}, { List(String) })),
--: }
--: is_data_type(Options)

--: local Offered = { value = String, note = Optional(String) }

-- How many are offered at most, and from how many letters on a word is taken as the beginning of a name.
local MOST_NAMES, MOST_VALUES, LEAST = 5, 8, 2

function M.tokens(text)
	--: is(text, String)
	--: returns(List(editors.TextToken))
	local out = {} --: is(out, List(editors.TextToken))
	for _, piece in ipairs(typed_names.tokenize(text)) do if piece.typed then out[#out + 1] = { start_byte = piece.from - 1, name_end_byte = piece.value_from - 1, end_byte = piece.to - 1 } end end
	return out
end


local function day_text(day, letters)
	--: is(day, days.Day); is(letters, Number)
	--: returns(String)
	return (("%04d-%02d-%02d"):format(day.year, day.month, day.day):sub(1, letters))
end

-- A day, a month and a year are all that a date is compared with (property_kind.conditions).
local function days_from(today)
	--: is(today, days.Day)
	--: returns(List(Offered))
	local before = days.day_from_day_number(days.day_number_from_day(today) - 1)
	local last_month = today.month > 1 and { year = today.year, month = today.month - 1, day = 1 } or { year = today.year - 1, month = 12, day = 1 } --: is(last_month, days.Day)
	local last_year = { year = today.year - 1, month = 1, day = 1 } --: is(last_year, days.Day)
	local out = { { value = day_text(today, 10), note = "Today" }, { value = day_text(before, 10), note = "Yesterday" }, { value = day_text(today, 7), note = "This month" },
		{ value = day_text(last_month, 7), note = "Last month" }, { value = day_text(today, 4), note = "This year" }, { value = day_text(last_year, 4), note = "Last year" } } --: is(out, List(Offered))
	return out
end

local function values_of(o, name)
	--: is(o, Options); is(name, String)
	--: returns(List(Offered))
	local out, key, today, scopes = {}, name:lower(), o.today, o.scopes --: is(out, List(Offered))
	if scopes and key == "in" then
		for i, word in ipairs(scopes()) do out[i] = { value = word, note = "Source" } end
		return out
	end
	local is_known = o.knows_metadata and name:find("^%a+$") ~= nil and typed_names.is_known(key)
	local kind = not is_known and o.kind_of(name) or nil
	if is_known and key == "taken" or kind and kind.discriminator == "date" then return today and days_from(today()) or out end
	if is_known then return out end
	if kind and kind.discriminator == "one of" then
		for i, one in ipairs(kind.choices) do out[i] = { value = one, note = nil } end
	elseif kind and kind.discriminator == "yes or no" then out = { { value = "yes", note = nil }, { value = "no", note = nil } }
	else
		local has = {} --: is(has, Set(String))
		for _, one in ipairs(o.recent()) do
			local text = property_kind.stored_text_from_property(one)
			if one.name == name and not has[text] then out[#out + 1], has[text] = { value = text, note = nil }, true end
		end
	end
	return out
end

local function names_of(o)
	--: is(o, Options)
	--: returns(List(Offered))
	local out, has = {}, {} --: is(out, List(Offered)); is(has, Set(String))
	for _, name in ipairs(o.names()) do
		local kind = o.kind_of(name)
		if typed_names.is_typed(name) and not has[name] then out[#out + 1], has[name] = { value = name, note = kind and property_kind.get_label(kind) or "Property" }, true end
	end
	if o.scopes and not has["in"] then out[#out + 1], has["in"] = { value = "in", note = "Source" }, true end
	if o.knows_metadata then for _, name in ipairs(typed_names.list_property_names()) do if not has[name] then out[#out + 1], has[name] = { value = name, note = "Metadata" }, true end end end
	return out
end

function M.new(o)
	--: is(o, Options)
	--: returns(finders.Conditions)
	local function suggest(text, caret)
		--: is(text, String); is(caret, Number)
		--: returns(List(Suggestion))
		local out, at = {}, nil --: is(out, List(Suggestion)); is(at, Optional(typed_names.Piece))
		for _, piece in ipairs(typed_names.tokenize(text)) do if piece.from - 1 <= caret and caret <= piece.to - 1 then at = piece end end
		if not at then return out end
		local name, from, to = at.typed, at.from - 1, at.to - 1
		if name and caret >= at.value_from - 1 then
			local typed = texts.lowercase_ascii(at.value)
			for _, one in ipairs(values_of(o, name)) do
				local folded, quoted = texts.lowercase_ascii(one.value), typed_names.quoted(one.value)
				-- What is there already isn't offered.
				if #out < MOST_VALUES and quoted and folded ~= typed and texts.starts_with(folded, typed) then
					out[#out + 1] = { label = name .. ":" .. quoted, note = one.note, from_byte = from, to_byte = to, text = name .. ":" .. quoted, is_value = true }
				end
			end
			return out
		end
		local word = name or text:sub(at.from, at.to - 1)
		if texts.utf8_byte_count(word) < LEAST or not typed_names.is_typed(word) then return out end
		local typed = texts.lowercase_ascii(word)
		for _, one in ipairs(names_of(o)) do
			local folded = texts.lowercase_ascii(one.value)
			if #out < MOST_NAMES and texts.starts_with(folded, typed) and not (name and folded == typed) then
				out[#out + 1] = { label = one.value .. ":", note = one.note, from_byte = from, to_byte = name and at.value_from - 1 or to, text = one.value .. ":", is_value = false }
			end
		end
		return out
	end
	local own = { suggest = suggest, tokens = M.tokens } --: is(own, finders.Conditions)
	return own
end

function M.plain(scopes)
	--: is(scopes, Function({}, { List(String) }))
	--: returns(finders.Conditions)
	return M.new({ names = function() return {} end, kind_of = function() return nil end, recent = function() return {} end, today = nil, knows_metadata = true, scopes = scopes })
end

return M
