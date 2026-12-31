-- Whom the rules of a style sheet are about: Selectors 4.
--
--   selectors.read(words) -> List(Selector), or nil if no browser takes such a list
--   selectors.match(selector, element, is_loose) -> "yes", "no", "maybe": it depends on something that we don't know, "pointed": only while somebody points at something, or has it chosen.
--     is_loose: a page in quirks mode, where names of classes and ids are the same in capitals
--   selectors.key(selector) -> kind, name: what each element that it's about has for sure: "id", "class", "name" or "any"
--
-- Selector.specificity: a * 1000000 + b * 1000 + c.
local css = require("pages.css")
local known = require("pages.browser_css_names")
local tree = require("pages.dom_tree")

local M = {}

--: local Word = css.Word
--: local Element = tree.Element
--: Answer = OneOf("yes", "no", "maybe", "pointed")
-- op: "" (has it), "=", "~=", "|=", "^=", "$=", "*=".
--: IdPart = { discriminator = "id", name = String }
--: ClassPart = { discriminator = "class", name = String }
--: NamePart = { discriminator = "name", name = String }
--: AttributePart = { discriminator = "attribute", name = String, op = String, value = String, ignores_case = Boolean }
-- step * n + first; from_end; of_type: counts only those of the same name.
--: NthPart = { discriminator = "nth", step = Number, first = Number, from_end = Boolean, of_type = Boolean }
--: AnyPart = { discriminator = "any", of = List(Selector), is_not = Boolean }
--: StatePart = { discriminator = "state", name = String }
--: UnknownPart = { discriminator = "unknown", text = String }
--: Part = OneOf(IdPart, ClassPart, NamePart, AttributePart, NthPart, AnyPart, StatePart, UnknownPart)
-- before: how the step before belongs to this one: " ", ">", "+", "~", or "" for the first.
--: Step = { before = String, parts = List(Part) }
-- of: "" for the element itself, or the name of its pseudo-element.
--: Selector = { steps = List(Step), of = String, specificity = Number, text = String }

local function set_of(text)
	--: is(text, String)
	--: returns(Set(String))
	local all = {}
	--: is(all, Set(String))
	for one in text:gmatch("%S+") do all[one] = true end
	return all
end

-- What can be said from the page alone.
local STATES = set_of("root scope empty link any-link -webkit-any-link visited checked disabled enabled required optional defined")
-- What is only so when somebody does something. A document is shown before anybody has.
local POINTED = set_of("hover active focus focus-visible focus-within target target-current -moz-focusring -webkit-drag -moz-drag-over")
-- What a page that is only read never is.
local NEVER = set_of("fullscreen -webkit-full-screen -moz-full-screen modal picture-in-picture popover-open playing paused seeking stalled buffering muted volume-locked autofill -webkit-autofill current past future user-invalid user-valid host host-context xr-overlay -moz-ui-invalid -moz-ui-valid state")
local OLD_ELEMENTS = set_of("before after first-letter first-line")
-- The HTML standard, 4.16.2: the values of these are compared without regard to capitals.
local LOOSE = set_of([[accept accept-charset align alink axis bgcolor charset checked clear codetype color compact declare defer dir direction disabled enctype face frame hreflang http-equiv lang language link media method multiple
	nohref noresize noshade nowrap readonly rel rev rules scope scrolling selected shape target text type valign valuetype vlink]])

local function number_of(text)
	--: is(text, String)
	--: returns(Number)
	return tonumber((text:gsub("^%+", ""))) or 0
end

-- CSS Syntax 3, 6: an+b.
local function nth(text)
	--: is(text, String)
	--: returns(Optional(Number), Number)
	text = text:lower():match("^%s*(.-)%s*$") or ""
	if text == "odd" then return 2, 1 end
	if text == "even" then return 2, 0 end
	if text:find("^[+-]?%d+$") then return 0, number_of(text) end
	local step, rest = text:match("^([+-]?%d*)n(.*)$")
	if type(step) ~= "string" or type(rest) ~= "string" then return nil, 0 end
	local by = step == "" and 1 or step == "+" and 1 or step == "-" and -1 or number_of(step)
	if rest == "" then return by, 0 end
	local sign, number = rest:match("^%s*([+-])%s*(%d+)$")
	if type(sign) ~= "string" or type(number) ~= "string" then return nil, 0 end
	return by, (sign == "-" and -1 or 1) * number_of(number)
end

-- The words as they were, for what is read from their signs.
local function written(words)
	--: is(words, List(Word))
	--: returns(String)
	local out = {}
	--: is(out, List(String))
	for i, word in ipairs(words) do
		out[i] = word.token_type == "number" and (word.number >= 0 and i > 1 and "+" or "") .. ("%d"):format(word.number) or word.token_type == "dimension" and ("%d"):format(word.number) .. word.unit or word.text
	end
	return table.concat(out)
end

local read_list

-- One compound or more. nil: no browser takes it.
local function read_one(words)
	--: is(words, List(Word))
	--: returns(Optional(Selector))
	local steps, parts, before, of = {}, {}, "", ""
	--: is(steps, List(Step)); is(parts, List(Part))
	local a, b, c = 0, 0, 0
	local i = 1
	local function put(part)
		--: is(part, Part)
		--: returns()
		parts[#parts + 1] = part
	end
	while i <= #words do
		local word = words[i]
		if not word then break end
		local kind, after = word.token_type, words[i + 1]
		if of ~= "" and kind ~= "space" and kind ~= ":" then return nil end
		if kind == "space" or kind == ">" or kind == "+" or kind == "~" then
			local sign = " "
			while word and (word.token_type == "space" or word.token_type == ">" or word.token_type == "+" or word.token_type == "~") do
				if word.token_type ~= "space" then
					if sign ~= " " then return nil end
					sign = word.token_type
				end
				i = i + 1
				word = words[i]
			end
			if #parts == 0 or i > #words or of ~= "" then return nil end
			steps[#steps + 1] = { before = before, parts = parts }
			parts, before = {}, sign
		elseif kind == "ident" or kind == "*" then
			if #parts > 0 then return nil end
			if after and after.token_type == "|" then
				local name = words[i + 2]
				if kind ~= "*" or not name or name.token_type ~= "ident" and name.token_type ~= "*" then return nil end
				put({ discriminator = "unknown", text = "*|" .. name.text })
				i, after = i + 2, nil
			end
			local own = words[i]
			put({ discriminator = "name", name = own and own.token_type == "ident" and own.text or "*" })
			if own and own.token_type == "ident" then c = c + 1 end
			i = i + 1
		elseif kind == "hash" then
			put({ discriminator = "id", name = word.text })
			a, i = a + 1, i + 1
		elseif kind == "." then
			if not after or after.token_type ~= "ident" then return nil end
			put({ discriminator = "class", name = after.text })
			b, i = b + 1, i + 2
		elseif kind == "[" then
			local inside, past = css.group(words, i)
			inside = css.trimmed(inside)
			local name = inside[1]
			if not name or name.token_type ~= "ident" then return nil end
			local plain, op, value, ignores = {}, "", nil, nil
			--: is(plain, List(Word)); is(value, Optional(String)); is(ignores, Optional(Boolean))
			for k = 2, #inside do
				local one = inside[k]
				if one and one.token_type ~= "space" then plain[#plain + 1] = one end
			end
			for _, one in ipairs(plain) do
				if value == nil and (one.token_type == "~" or one.token_type == "|" or one.token_type == "^" or one.token_type == "$" or one.token_type == "*") and op == "" then op = one.token_type
				elseif value == nil and one.token_type == "=" and #op < 2 and op ~= "=" then op = op .. "="
				elseif value == nil and (one.token_type == "ident" or one.token_type == "string") and op:sub(-1) == "=" then value = one.text
				elseif value ~= nil and ignores == nil and one.token_type == "ident" and (one.text:lower() == "i" or one.text:lower() == "s") then ignores = one.text:lower() == "i"
				else return nil end
			end
			if (value == nil) ~= (op == "") then return nil end
			if ignores == nil then ignores = LOOSE[name.text:lower()] == true end
			put({ discriminator = "attribute", name = name.text:lower(), op = op, value = value or "", ignores_case = ignores })
			b, i = b + 1, past
		elseif kind == ":" then
			local is_element = after ~= nil and after.token_type == ":"
			local name_word = is_element and words[i + 2] or after
			if not name_word or name_word.token_type ~= "ident" and name_word.token_type ~= "function" then return nil end
			local name, inside, past = name_word.text:lower(), {}, i + (is_element and 3 or 2)
			--: is(inside, List(Word))
			if name_word.token_type == "function" then inside, past = css.group(words, is_element and i + 2 or i + 1) end
			i = past
			if is_element or OLD_ELEMENTS[name] and name_word.token_type == "ident" then
				if not known.pseudo_elements[name] and not name:find("^%-webkit%-") then return nil end
				if of ~= "" then return nil end
				of, c = name, c + 1
			else
				local step, first = nil, 0
				--: is(step, Optional(Number))
				if of ~= "" and not POINTED[name] then return nil end
				local side, type_of = name:match("^nth%-(l?a?s?t?%-?)(.*)$")
				if name_word.token_type == "function" and type(side) == "string" and type(type_of) == "string" and (side == "" or side == "last-") and (type_of == "child" or type_of == "of-type") then
					local text = written(inside)
					if text:lower():find("%sof%s") then
						put({ discriminator = "unknown", text = ":" .. name .. "(" .. text .. ")" })
					else
						step, first = nth(text)
						if not step then return nil end
						put({ discriminator = "nth", step = step, first = first, from_end = side == "last-", of_type = type_of == "of-type" })
					end
					b = b + 1
				elseif name == "not" or name == "is" or name == "where" or name == "-webkit-any" or name == "-moz-any" then
					if name_word.token_type ~= "function" then return nil end
					local all = read_list(inside, name ~= "not")
					if not all then return nil end
					local most = 0
					for _, one in ipairs(all) do most = math.max(most, one.specificity) end
					if name ~= "where" then a, b, c = a + math.floor(most / 1000000), b + math.floor(most / 1000) % 1000, c + most % 1000 end
					put({ discriminator = "any", of = all, is_not = name == "not" })
				else
					b = b + 1
					if not known.pseudo_classes[name] then return nil end
					local last, by_type = name:match("^(%a+)%-(.+)$")
					if name_word.token_type == "ident" and (last == "first" or last == "last") and (by_type == "child" or by_type == "of-type") then
						put({ discriminator = "nth", step = 0, first = 1, from_end = last == "last", of_type = by_type == "of-type" })
					elseif name_word.token_type == "ident" and last == "only" then
						put({ discriminator = "nth", step = 0, first = 1, from_end = false, of_type = by_type == "of-type" })
						put({ discriminator = "nth", step = 0, first = 1, from_end = true, of_type = by_type == "of-type" })
					elseif name_word.token_type == "ident" and STATES[name] or POINTED[name] or NEVER[name] then put({ discriminator = "state", name = name })
					else put({ discriminator = "unknown", text = ":" .. name .. (name_word.token_type == "function" and "(" .. css.serialize_tokens(inside) .. ")" or "") }) end
				end
			end
		else return nil end
	end
	if #parts == 0 and of == "" then return nil end
	steps[#steps + 1] = { before = before, parts = parts }
	return { steps = steps, of = of, specificity = a * 1000000 + b * 1000 + c, text = css.serialize_tokens(words) }
end

-- is_forgiving: one that can't be read leaves the others as they are, as in :is().
function read_list(words, is_forgiving)
	--: is(words, List(Word)); is(is_forgiving, Boolean)
	--: returns(Optional(List(Selector)))
	local all = {}
	--: is(all, List(Selector))
	for _, one in ipairs(css.split(words, ",")) do
		local selector = read_one(css.trimmed(one))
		if selector and (selector.of == "" or not is_forgiving) then all[#all + 1] = selector elseif not is_forgiving then return nil end
	end
	return all
end

function M.read(words)
	--: is(words, List(Word))
	--: returns(Optional(List(Selector)))
	return read_list(words, false)
end

function M.key(selector)
	--: is(selector, Selector)
	local last = selector.steps[#selector.steps]
	local class, name = nil, nil
	--: is(class, Optional(String)); is(name, Optional(String))
	for _, part in ipairs(last and last.parts or {}) do
		if part.discriminator == "id" then return "id", part.name
		elseif part.discriminator == "class" then class = part.name
		elseif part.discriminator == "name" then if part.name ~= "*" then name = part.name:lower() end
		else end
	end
	if class then return "class", class end
	if name then return "name", name end
	return "any", ""
end

-- Matching ------------------------------------------------------------------------------------------------------------------

local function both(a, b)
	--: is(a, Answer); is(b, Answer)
	--: returns(Answer)
	if a == "no" or b == "no" then return "no" end
	if a == "maybe" or b == "maybe" then return "maybe" end
	if a == "pointed" or b == "pointed" then return "pointed" end
	return "yes"
end
local function either(a, b)
	--: is(a, Answer); is(b, Answer)
	--: returns(Answer)
	if a == "yes" or b == "yes" then return "yes" end
	if a == "maybe" or b == "maybe" then return "maybe" end
	if a == "pointed" or b == "pointed" then return "pointed" end
	return "no"
end

local function element_near(element, by)
	--: is(element, Element); is(by, Number)
	--: returns(Optional(Element))
	local parent = element.parent
	if not parent then return nil end
	local at = element.child_index + by
	while true do
		local node = parent.child_nodes[at]
		if not node then return nil end
		if node.discriminator == "element" then return node end
		at = at + by
	end
end

local function counts(element, part)
	--: is(element, Element); is(part, NthPart)
	--: returns(Boolean)
	local place, by = 1, part.from_end and 1 or -1
	-- For the first or last one, the next one says it all.
	local most = part.step == 0 and part.first or math.huge
	local near = element_near(element, by)
	while near and place <= most do
		if not part.of_type or near.name == element.name then place = place + 1 end
		near = element_near(near, by)
	end
	if part.step == 0 then return place == part.first end
	local n = (place - part.first) / part.step
	return n >= 0 and n == math.floor(n)
end

local FORMS = set_of("button input select textarea optgroup option fieldset")
local function is_state(element, name)
	--: is(element, Element); is(name, String)
	--: returns(Answer)
	local own = element.attributes
	if POINTED[name] then return "pointed" end
	local answer = false
	if name == "root" or name == "scope" then answer = element.parent == nil or element.name == "html" and element.element_namespace == "html"
	elseif name == "link" or name == "any-link" or name == "-webkit-any-link" then answer = (element.name == "a" or element.name == "area") and own.href ~= nil
	elseif name == "empty" then
		answer = true
		for _, node in ipairs(element.child_nodes) do if node.discriminator == "element" or node.text ~= "" then answer = false end end
	elseif name == "checked" then answer = element.name == "input" and own.checked ~= nil and (own.type == "checkbox" or own.type == "radio") or element.name == "option" and own.selected ~= nil
	elseif name == "disabled" then answer = FORMS[element.name] and own.disabled ~= nil
	elseif name == "enabled" then answer = FORMS[element.name] and own.disabled == nil
	elseif name == "required" then answer = (element.name == "input" or element.name == "select" or element.name == "textarea") and own.required ~= nil
	elseif name == "optional" then answer = (element.name == "input" or element.name == "select" or element.name == "textarea") and own.required == nil
	elseif name == "defined" then answer = element.element_namespace ~= "html" or not element.name:find("-", 1, true) end
	return answer and "yes" or "no"
end

local function has_attribute(element, part)
	--: is(element, Element); is(part, AttributePart)
	--: returns(Boolean)
	local own, value, op = element.attributes[part.name], part.value, part.op
	if own == nil then return false end
	if op == "" then return true end
	if part.ignores_case then own, value = own:lower(), value:lower() end
	if op == "=" then return own == value end
	if op == "|=" then return own == value or own:sub(1, #value + 1) == value .. "-" end
	if value == "" then return false end
	if op == "^=" then return own:sub(1, #value) == value end
	if op == "$=" then return own:sub(-#value) == value end
	if op == "*=" then return own:find(value, 1, true) ~= nil end
	for one in own:gmatch("[^ \t\r\n\f]+") do if one == value then return true end end
	return false
end

local match

local function has(element, part, is_loose)
	--: is(element, Element); is(part, Part); is(is_loose, Boolean)
	--: returns(Answer)
	local answer = false
	if part.discriminator == "name" then
		answer = part.name == "*" or element.name == (element.element_namespace == "html" and part.name:lower() or part.name)
	elseif part.discriminator == "class" then
		local own = element.attributes.class
		if own then
			local name = is_loose and part.name:lower() or part.name
			for one in (is_loose and own:lower() or own):gmatch("[^ \t\r\n\f]+") do if one == name then answer = true end end
		end
	elseif part.discriminator == "id" then
		local own = element.attributes.id
		answer = own ~= nil and (own == part.name or is_loose and own:lower() == part.name:lower())
	elseif part.discriminator == "attribute" then answer = has_attribute(element, part)
	elseif part.discriminator == "nth" then answer = counts(element, part)
	elseif part.discriminator == "state" then return is_state(element, part.name)
	elseif part.discriminator == "any" then
		local any = "no"
		--: is(any, Answer)
		for _, one in ipairs(part.of) do any = either(any, match(one, element, is_loose)) end
		if part.is_not then
			if any == "yes" then any = "no" elseif any == "no" or any == "pointed" then any = "yes" end
		end
		return any
	else return "maybe" end
	return answer and "yes" or "no"
end

local function step_from(selector, at, element, is_loose)
	--: is(selector, Selector); is(at, Number); is(element, Element); is(is_loose, Boolean)
	--: returns(Answer)
	local step = selector.steps[at]
	if not step then return "yes" end
	local answer = "yes"
	--: is(answer, Answer)
	for _, part in ipairs(step.parts) do
		answer = both(answer, has(element, part, is_loose))
		if answer == "no" then return "no" end
	end
	if step.before == "" then return answer end
	local is_next = step.before == "+" or step.before == "~"
	local other = nil
	--: is(other, Optional(Element))
	if is_next then other = element_near(element, -1) else other = element.parent end
	local found = "no"
	--: is(found, Answer)
	while other do
		if other.name:sub(1, 1) ~= "#" then found = either(found, step_from(selector, at - 1, other, is_loose)) end
		if found == "yes" or step.before == ">" or step.before == "+" then break end
		if is_next then other = element_near(other, -1) else other = other.parent end
	end
	return both(answer, found)
end

function match(selector, element, is_loose)
	--: is(selector, Selector); is(element, Element); is(is_loose, Boolean)
	--: returns(Answer)
	return step_from(selector, #selector.steps, element, is_loose)
end
M.match = match

return M
