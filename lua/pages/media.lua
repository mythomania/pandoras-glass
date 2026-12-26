-- What a page asks about where it is shown: Media Queries 5.
--
--   media.matches(words, setting) -> "yes", "no", "maybe": it asks for something that we don't know
--   media.widths(words, into): adds the widths at which the answer changes, in CSS pixels: from each of them on, and from right after it on, it may be another
local css = require("pages.css")
local values = require("pages.values")

local M = {}

--: local Word = css.Word
-- Where a page is shown. zero: how wide "0" is in a font of these families, in heights of the text. w, h: of what is seen at once, in CSS pixels. density: device pixels in one of them. text_px: how large the person wants text.
--: Setting = { w = Number, h = Number, screen_w = Number, screen_h = Number, density = Number, is_dark = Boolean, text_px = Number, zero = Function({ List(String) }, { Number }) }
--: Answer = OneOf("yes", "no", "maybe")

local function opposite(answer)
	--: is(answer, Answer)
	if answer == "yes" then return "no" elseif answer == "no" then return "yes" end
	return "maybe"
end
--: is_function(opposite, { Answer }, { Answer })
local function answer_of(is)
	--: is(is, Boolean)
	return is and "yes" or "no"
end
--: is_function(answer_of, { Boolean }, { Answer })

local function px(words, setting)
	--: is(words, List(Word)); is(setting, Setting)
	local sum = values.length(words, { negative = true })
	if not sum then return nil end
	return values.at(sum, { font = setting.text_px, root = setting.text_px, w = setting.w, h = setting.h, zero = 0.5 }).px
end
--: is_function(px, { List(Word), Setting }, { Optional(Number) })

local function number(words)
	--: is(words, List(Word))
	local first, second, third = words[1], words[2], words[3]
	if not first or first.kind ~= "number" and first.kind ~= "dimension" then return nil end
	if #words == 1 then
		if first.kind == "number" then return first.number end
		return first.unit == "dppx" and first.number or first.unit == "x" and first.number or first.unit == "dpi" and first.number / 96 or first.unit == "dpcm" and first.number * 2.54 / 96 or nil
	end
	if #words == 3 and second and second.kind == "/" and third and third.kind == "number" and third.number ~= 0 then return first.number / third.number end
	return nil
end
--: is_function(number, { List(Word) }, { Optional(Number) })

-- What has a size, and what it is here. is_length: whether it's compared with a length, not a number.
local function measure(name, setting)
	--: is(name, String); is(setting, Setting)
	if name == "width" then return setting.w, true end
	if name == "height" then return setting.h, true end
	if name == "device-width" then return setting.screen_w, true end
	if name == "device-height" then return setting.screen_h, true end
	if name == "aspect-ratio" then return setting.w / math.max(1, setting.h), false end
	if name == "device-aspect-ratio" then return setting.screen_w / math.max(1, setting.screen_h), false end
	if name == "resolution" or name == "-webkit-device-pixel-ratio" then return setting.density, false end
	if name == "color" then return 8, false end
	if name == "monochrome" or name == "color-index" or name == "grid" then return 0, false end
	return nil, false
end
--: is_function(measure, { String, Setting }, { Optional(Number), Boolean })

-- "min-width" -> "width", ">=".
local function without_bound(name)
	--: is(name, String)
	for _, bound in ipairs({ "min", "max" }) do
		local op = bound == "min" and ">=" or "<="
		if name:sub(1, 4) == bound .. "-" then return name:sub(5), op end
		if name:sub(1, 12) == "-webkit-" .. bound .. "-" then return "-webkit-" .. name:sub(13), op end
	end
	return name, "="
end
--: is_function(without_bound, { String }, { String, String })

local WORDS = { ["prefers-reduced-motion"] = "no-preference", ["prefers-contrast"] = "no-preference", ["forced-colors"] = "none", ["inverted-colors"] = "none", hover = "hover", ["any-hover"] = "hover", pointer = "fine", ["any-pointer"] = "fine", scripting = "none", update = "fast",
	["prefers-reduced-transparency"] = "no-preference", ["prefers-reduced-data"] = "no-preference", ["overflow-block"] = "scroll", ["overflow-inline"] = "scroll", ["display-mode"] = "browser", scan = "progressive" }
--: is(WORDS, Map(String, String))
-- All that these can be, so that a word that none of them has is no answer.
local POSSIBLE = { ["prefers-reduced-motion"] = "reduce", ["prefers-contrast"] = "more less custom", ["forced-colors"] = "active", ["inverted-colors"] = "inverted", hover = "none", ["any-hover"] = "none", pointer = "none coarse", ["any-pointer"] = "none coarse", scripting = "initial-only enabled",
	update = "none slow", ["prefers-reduced-transparency"] = "reduce", ["prefers-reduced-data"] = "reduce", ["overflow-block"] = "none paged", ["overflow-inline"] = "none", ["display-mode"] = "fullscreen standalone minimal-ui window-controls-overlay picture-in-picture",
	scan = "interlace", ["prefers-color-scheme"] = "light dark", orientation = "landscape portrait" }
--: is(POSSIBLE, Map(String, String))

local function compared(here, op, there)
	--: is(here, Number); is(op, String); is(there, Number)
	if op == "=" then return here == there elseif op == "<" then return here < there elseif op == ">" then return here > there elseif op == "<=" then return here <= there end
	return here >= there
end
local TURNED = { ["<"] = ">", [">"] = "<", ["<="] = ">=", [">="] = "<=", ["="] = "=" }
--: is(TURNED, Map(String, String))

-- What stands in one pair of brackets. widths: gets those that it asks for.
local function feature(words, setting, widths)
	--: is(words, List(Word)); is(setting, Setting); is(widths, Optional(List(Number)))
	words = css.trimmed(words)
	local first = words[1]
	if not first then return "maybe" end
	local parts, ops, part = {}, {}, {}
	--: is(parts, List(List(Word))); is(ops, List(String)); is(part, List(Word))
	local last_op_at = 0
	for i, word in ipairs(words) do
		if word.kind == ":" or word.kind == "<" or word.kind == ">" or word.kind == "=" then
			local before = ops[#ops]
			if word.kind == "=" and last_op_at == i - 1 and before and (before == "<" or before == ">") then ops[#ops] = before .. "="
			else
				parts[#parts + 1], part, ops[#ops + 1] = part, {}, word.kind
			end
			last_op_at = i
		elseif word.kind ~= "space" then part[#part + 1] = word end
	end
	parts[#parts + 1] = part
	local name_at = 0
	for i, one in ipairs(parts) do
		local word = one[1]
		if name_at == 0 and word and #one == 1 and word.kind == "ident" then name_at = i end
	end
	local name = values.word(parts[name_at] or {})
	if not name then return "maybe" end
	local plain, bound = without_bound(name)
	local here, is_length = measure(plain, setting)
	if here then
		local function value(i)
			--: is(i, Number)
			local one = parts[i] or {}
			local found = nil
			--: is(found, Optional(Number))
			if is_length then found = px(one, setting) else found = number(one) end
			if found and plain == "width" and widths then widths[#widths + 1] = found end
			return found
		end
		--: is_function(value, { Number }, { Optional(Number) })
		if #ops == 0 then return bound == "=" and answer_of(here ~= 0) or "no" end
		if ops[1] == ":" then
			local there = value(2)
			if name_at ~= 1 or #parts ~= 2 or not there then return "no" end
			return answer_of(compared(here, bound, there))
		end
		local answer = true
		for i, op in ipairs(ops) do
			local is_before = i < name_at
			local there = value(is_before and i or i + 1)
			if not there or op == ":" or bound ~= "=" then return "no" end
			answer = answer and compared(here, is_before and TURNED[op] or op, there)
		end
		return answer_of(answer)
	end
	local own, wanted = WORDS[name], values.word(parts[2] or {})
	if name == "prefers-color-scheme" then own = setting.is_dark and "dark" or "light"
	elseif name == "orientation" then own = setting.w > setting.h and "landscape" or "portrait" end
	if not own then return "maybe" end
	if #ops == 0 then return answer_of(own ~= "none" and own ~= "no-preference") end
	if ops[1] ~= ":" or not wanted then return "no" end
	return answer_of(own == wanted)
end
--: is_function(feature, { List(Word), Setting, Optional(List(Number)) }, { Answer })

local condition

-- One thing in brackets, and what comes after it.
local function in_brackets(words, at, setting, widths)
	--: is(words, List(Word)); is(at, Number); is(setting, Setting); is(widths, Optional(List(Number)))
	local word = words[at]
	if not word then return "maybe", at + 1 end
	if word.kind ~= "(" then
		if word.kind == "function" then
			local _, after = css.group(words, at)
			return "maybe", after
		end
		return "maybe", at + 1
	end
	local inside, after = css.group(words, at)
	inside = css.trimmed(inside)
	local first = inside[1]
	if first and (first.kind == "(" or first.kind == "function" or first.kind == "ident" and first.text:lower() == "not") then return condition(inside, setting, widths), after end
	return feature(inside, setting, widths), after
end
--: is_function(in_brackets, { List(Word), Number, Setting, Optional(List(Number)) }, { Answer, Number })

function condition(words, setting, widths)
	--: is(words, List(Word)); is(setting, Setting); is(widths, Optional(List(Number)))
	local answer, i, op, is_not = nil, 1, "", false
	--: is(answer, Optional(Answer))
	while i <= #words do
		local word = words[i]
		if not word then break end
		local name = word.kind == "ident" and word.text:lower() or ""
		if word.kind == "space" then i = i + 1
		elseif name == "not" then is_not, i = true, i + 1
		elseif name == "and" or name == "or" then op, i = name, i + 1
		else
			local own, after = in_brackets(words, i, setting, widths)
			if is_not then own, is_not = opposite(own), false end
			if answer == nil then answer = own
			elseif op == "and" then answer = (answer == "no" or own == "no") and "no" or (answer == "maybe" or own == "maybe") and "maybe" or "yes"
			elseif op == "or" then answer = (answer == "yes" or own == "yes") and "yes" or (answer == "maybe" or own == "maybe") and "maybe" or "no"
			else answer = "maybe" end
			i = after
		end
	end
	return answer or "maybe"
end
--: is_function(condition, { List(Word), Setting, Optional(List(Number)) }, { Answer })

local function matches(words, setting, widths)
	--: is(words, List(Word)); is(setting, Setting); is(widths, Optional(List(Number)))
	words = css.trimmed(words)
	if #words == 0 then return "yes" end
	local all = "no"
	--: is(all, Answer)
	for _, one in ipairs(css.split(words, ",")) do
		local query, is_not, kind = css.trimmed(one), false, nil
		--: is(kind, Optional(String))
		local rest = {}
		--: is(rest, List(Word))
		local i = 1
		while i <= #query do
			local word = query[i]
			if not word then break end
			local name = word.kind == "ident" and word.text:lower() or ""
			if word.kind == "(" or word.kind == "function" then break
			elseif name == "not" then
				-- "not (…)" is a condition of its own; "not screen and (…)" is about all of it.
				local after = query[i + 2]
				if after and after.kind == "(" then break end
				is_not = true
			elseif name ~= "" and name ~= "only" and name ~= "and" then kind = name end
			i = i + 1
		end
		for k = i, #query do
			local word = query[k]
			if word then rest[#rest + 1] = word end
		end
		local own = "yes"
		--: is(own, Answer)
		if kind and kind ~= "all" and kind ~= "screen" then own = "no" end
		if #rest > 0 then
			-- Asked also if it isn't for the screen, as it only costs a width more.
			local more = condition(rest, setting, widths)
			if own == "yes" then own = more end
		end
		if #query == 0 then own = "no" end
		if is_not then own = opposite(own) end
		if own == "yes" or own == "maybe" and all == "no" then all = own end
	end
	return all
end
--: is_function(matches, { List(Word), Setting, Optional(List(Number)) }, { Answer })

function M.matches(words, setting)
	--: is(words, List(Word)); is(setting, Setting)
	return matches(words, setting, nil)
end
--: is_function(M.matches, { List(Word), Setting }, { Answer })

function M.widths(words, setting, into)
	--: is(words, List(Word)); is(setting, Setting); is(into, List(Number))
	matches(words, setting, into)
end

return M
