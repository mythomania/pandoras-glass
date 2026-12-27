-- What a field in which conditions are typed shows and offers: a name with its colon and its value as a token (ui.field's mark_tokens), and how the piece at the caret
-- could go on. The text stays what is typed, pasted and kept (everything.typed_names reads it); nothing here keeps conditions.
--
--   typed_conditions.tokens(text) -> every name with a colon and what is behind it, as mark_tokens takes them: what the search window's text compares

--   typed_conditions.new(options) -> everything.finder's Conditions: tokens, and suggest(text, caret) -> List(Suggestion): for the piece where the caret is (a byte, from 0). options:
--     names() -> the names of the properties that people set, to offer. kind_of(name) -> the declared kind (finding.property_kind), or nil
--     recent() -> the properties that were set lately, the newest first: their values are offered for a name whose kind has no choices
--     today() -> the day it is; nil: no days are offered for a date
--     knows_metadata: the names that the search knows by itself are offered too (typed_names.listed). scopes() -> the words behind "in:"; nil: none
--     A Suggestion is everything.arranging's.
--   typed_conditions.plain(scopes) -> the same where nobody sets properties: the names that the search knows by itself, and the sources behind "in:"
--   Before the colon, names are offered that begin as the word does, from its second letter on. Behind it: the choices of a `OneOf`, yes and no, days for a date,
--   and for any other name what was set under it lately.
local arranging = require("everything.arranging")
local days = require("times.days")
local editors = require("text.editor")
local finders = require("everything.finder")
local property = require("finding.property")
local property_kind = require("finding.property_kind")
local texts = require("unicode.texts")
local typed_names = require("everything.typed_names")

local M = {}

--: local Suggestion = arranging.Suggestion
--: Options = {
--:   names = Function({}, { List(String) }),
--:   kind_of = Function({ String }, { Optional(property_kind.Kind) }),
--:   recent = Function({}, { List(property.Property) }),
--:   today = Optional(Function({}, { days.Day })),
--:   knows_metadata = Boolean,
--:   scopes = Optional(Function({}, { List(String) })),
--: }

--: local Offered = { value = String, note = Optional(String) }

-- How many are offered at most, and from how many letters on a word is taken as the beginning of a name.
local MOST_NAMES, MOST_VALUES, LEAST = 5, 8, 2

function M.tokens(text)
	--: is(text, String)
	local out = {} --: is(out, List(editors.Token))
	for _, piece in ipairs(typed_names.pieces(text)) do if piece.typed then out[#out + 1] = { from = piece.from - 1, colon = piece.value_from - 1, to = piece.to - 1 } end end
	return out
end
--: is_function(M.tokens, { String }, { List(editors.Token) })


local function day_text(day, letters)
	--: is(day, days.Day); is(letters, Number)
	return (("%04d-%02d-%02d"):format(day.year, day.month, day.day):sub(1, letters))
end
--: is_function(day_text, { days.Day, Number }, { String })

-- A day, a month and a year are all that a date is compared with (property_kind.conditions).
local function days_from(today)
	--: is(today, days.Day)
	local before = days.from_number(days.number(today) - 1)
	local last_month = today.month > 1 and { year = today.year, month = today.month - 1, day = 1 } or { year = today.year - 1, month = 12, day = 1 } --: is(last_month, days.Day)
	local last_year = { year = today.year - 1, month = 1, day = 1 } --: is(last_year, days.Day)
	local out = { { value = day_text(today, 10), note = "Today" }, { value = day_text(before, 10), note = "Yesterday" }, { value = day_text(today, 7), note = "This month" },
		{ value = day_text(last_month, 7), note = "Last month" }, { value = day_text(today, 4), note = "This year" }, { value = day_text(last_year, 4), note = "Last year" } } --: is(out, List(Offered))
	return out
end
--: is_function(days_from, { days.Day }, { List(Offered) })

local function values_of(o, name)
	--: is(o, Options); is(name, String)
	local out, key, today, scopes = {}, name:lower(), o.today, o.scopes --: is(out, List(Offered))
	if scopes and key == "in" then
		for i, word in ipairs(scopes()) do out[i] = { value = word, note = "Source" } end
		return out
	end
	local is_known = o.knows_metadata and name:find("^%a+$") ~= nil and typed_names.is_known(key)
	local kind = not is_known and o.kind_of(name) or nil
	if is_known and key == "taken" or kind and kind.is == "date" then return today and days_from(today()) or out end
	if is_known then return out end
	if kind and kind.is == "one of" then
		for i, one in ipairs(kind.choices) do out[i] = { value = one, note = nil } end
	elseif kind and kind.is == "yes or no" then out = { { value = "yes", note = nil }, { value = "no", note = nil } }
	else
		local has = {} --: is(has, Set(String))
		for _, one in ipairs(o.recent()) do
			local text = property_kind.to_text(one)
			if one.name == name and not has[text] then out[#out + 1], has[text] = { value = text, note = nil }, true end
		end
	end
	return out
end
--: is_function(values_of, { Options, String }, { List(Offered) })

local function names_of(o)
	--: is(o, Options)
	local out, has = {}, {} --: is(out, List(Offered)); is(has, Set(String))
	for _, name in ipairs(o.names()) do
		local kind = o.kind_of(name)
		if typed_names.is_typed(name) and not has[name] then out[#out + 1], has[name] = { value = name, note = kind and property_kind.label(kind) or "Property" }, true end
	end
	if o.scopes and not has["in"] then out[#out + 1], has["in"] = { value = "in", note = "Source" }, true end
	if o.knows_metadata then for _, name in ipairs(typed_names.listed()) do if not has[name] then out[#out + 1], has[name] = { value = name, note = "Metadata" }, true end end end
	return out
end
--: is_function(names_of, { Options }, { List(Offered) })

function M.new(o)
	--: is(o, Options)
	local function suggest(text, caret)
		--: is(text, String); is(caret, Number)
		local out, at = {}, nil --: is(out, List(Suggestion)); is(at, Optional(typed_names.Piece))
		for _, piece in ipairs(typed_names.pieces(text)) do if piece.from - 1 <= caret and caret <= piece.to - 1 then at = piece end end
		if not at then return out end
		local name, from, to = at.typed, at.from - 1, at.to - 1
		if name and caret >= at.value_from - 1 then
			local typed = texts.fold(at.value)
			for _, one in ipairs(values_of(o, name)) do
				local folded, quoted = texts.fold(one.value), typed_names.quoted(one.value)
				-- What is there already isn't offered.
				if #out < MOST_VALUES and quoted and folded ~= typed and texts.starts(folded, typed) then
					out[#out + 1] = { label = name .. ":" .. quoted, note = one.note, from_byte = from, to_byte = to, text = name .. ":" .. quoted, is_value = true }
				end
			end
			return out
		end
		local word = name or text:sub(at.from, at.to - 1)
		if texts.size(word) < LEAST or not typed_names.is_typed(word) then return out end
		local typed = texts.fold(word)
		for _, one in ipairs(names_of(o)) do
			local folded = texts.fold(one.value)
			if #out < MOST_NAMES and texts.starts(folded, typed) and not (name and folded == typed) then
				out[#out + 1] = { label = one.value .. ":", note = one.note, from_byte = from, to_byte = name and at.value_from - 1 or to, text = one.value .. ":", is_value = false }
			end
		end
		return out
	end
	--: is_function(suggest, { String, Number }, { List(Suggestion) })
	local own = { suggest = suggest, tokens = M.tokens } --: is(own, finders.Conditions)
	return own
end
--: is_function(M.new, { Options }, { finders.Conditions })

function M.plain(scopes)
	--: is(scopes, Function({}, { List(String) }))
	return M.new({ names = function() return {} end, kind_of = function() return nil end, recent = function() return {} end, today = nil, knows_metadata = true, scopes = scopes })
end
--: is_function(M.plain, { Function({}, { List(String) }) }, { finders.Conditions })

return M
