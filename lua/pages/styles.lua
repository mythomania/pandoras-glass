-- What each element of a page looks like: the cascade of CSS (Cascade 5), over the style sheets of the page and those that everything starts from. What we don't do stays in it, so that it's known
-- wherever it would have won: the check of what is outside of our subset is this same code.
--
--   styles.open(page, options) -> Sheets. options.sheets: further style sheets that come before those of the page, as CSS. options.found(address, in_sheet): the text of a style sheet that the page asks
--     for, or nil: it isn't there, or not yet
--   styles.at(sheets, setting) -> Styling: for one place where the page is shown
--   styling.of(element) -> Computed. styling.beside(element, "before" or "after") -> what comes before or after what's in it, or nil
--   styling.said_of(element) -> something that a style sheet of the page says of it, or nil: for elements whose look comes from elsewhere
--   styles.widths(sheets, setting) -> List(Number): the widths from which on something else may hold, sorted
local css = require("pages.css")
local defaults = require("pages.defaults")
local media = require("pages.media")
local properties = require("pages.properties")
local selectors = require("pages.selectors")
local tree = require("pages.tree")

local M = {}

--: local Word = css.Word
--: local Element = tree.Element
--: local Style = properties.Style
--: local Selector = selectors.Selector
-- Where something is written. sheet: "" for a style attribute, else the address, or "<style>" with its number. line: in it, from 1. from_byte: of the element, for an attribute; else in the sheet.
--: Place = { sheet = String, line = Number, from_byte = Number }
-- Something that we don't do. what: as it's written. why: "" if it's this itself; else what it depends on that we don't know. is_pointed: only while somebody points at something.
--: Mark = { id = Number, what = String, why = String, place = Place, is_pointed = Boolean }
-- A declaration as the cascade has it. pending: it has var() in it, and is read once these are known. variable: it is one.
--: Pending = { name = String, words = List(Word) }
--: Prepared = { id = Number, said = List(properties.Said), pending = Optional(Pending), variable = Optional(Pending), is_important = Boolean, place = Place, text = String }
--: Unknown = { is = "unknown", text = String }
--: Asked = { is = "media", words = List(Word) }
--: Supported = { is = "supports", words = List(Word) }
--: Condition = OneOf(Unknown, Asked, Supported)
-- tier: 0 for what everything starts from, 2 for the page.
--: Flat = { id = Number, selector = Selector, declarations = List(Prepared), conditions = List(Condition), tier = Number }
-- families: those of @font-face that the page brings along. addresses: of the files of each.
--: Face = { family = String, addresses = List(String), mark = Mark }
-- missing: the addresses of style sheets that it asks for and that weren't found.
--: Sheets = { page = tree.Page, rules = List(Flat), marks = List(Mark), faces = List(Face), missing = List(String), is_old = Boolean, count = Number }
-- marks: what would have won for this element, and that we don't do.
--: Computed = { id = Number, style = Style, variables = Map(String, List(Word)), marks = List(Mark) }
--: Styling = { of = Function({ Element }, { Computed }), beside = Function({ Element, OneOf("before", "after") }, { Optional(Computed) }), said_of = Function({ Element }, { Optional(String) }), setting = media.Setting }
--: Found = Function({ String, String }, { Optional(String) })
--: Options = { sheets = Optional(List(String)), found = Optional(Found) }
-- order: later ones win among the same.
--: Hit = { priority = Number, order = Number, declaration = Prepared, answer = selectors.Answer, why = String }

local TIER = 1e14
local SPECIFICITY = 1e6

local function has_var(words)
	--: is(words, List(Word))
	for _, word in ipairs(words) do if word.kind == "function" and word.text == "var" then return true end end
	return false
end

-- Reading the sheets ----------------------------------------------------------------------------------------------------------

function M.open(page, options)
	--: is(page, tree.Page); is(options, Options)
	local sheets = { page = page, rules = {}, marks = {}, faces = {}, missing = {}, is_old = page.quirks == "quirks", count = 0 }
	--: is(sheets, Sheets)
	local seen = {}
	--: is(seen, Set(String))

	-- lines: where each line of the sheet begins.
	local function read(text, name, tier, conditions)
		--: is(text, String); is(name, String); is(tier, Number); is(conditions, List(Condition))
		local starts = { 0 }
		--: is(starts, List(Number))
		for after in text:gmatch("\n()") do if type(after) == "number" then starts[#starts + 1] = after - 1 end end
		local function place(from)
			--: is(from, Number)
			local low, high = 1, #starts
			while low < high do
				local middle = math.ceil((low + high) / 2)
				if (starts[middle] or 0) <= from then low = middle else high = middle - 1 end
			end
			return { sheet = name, line = low, from_byte = from }
		end
		--: is_function(place, { Number }, { Place })
		local function mark(what, why, from)
			--: is(what, String); is(why, String); is(from, Number)
			sheets.count = sheets.count + 1
			return { id = sheets.count, what = what, why = why, place = place(from), is_pointed = false }
		end
		--: is_function(mark, { String, String, Number }, { Mark })
		local function prepared(list)
			--: is(list, List(css.Declaration))
			local out = {}
			--: is(out, List(Prepared))
			for _, one in ipairs(list) do
				sheets.count = sheets.count + 1
				out[#out + 1] = M.prepared(one, sheets.count, place(one.from), sheets.is_old and tier > 0)
			end
			return out
		end
		local rules
		local function with(condition, inner, list, around, deeper)
			--: is(condition, Condition); is(inner, List(css.Rule)); is(list, List(css.Declaration)); is(around, Optional(List(Word))); is(deeper, List(Condition))
			local more = {}
			--: is(more, List(Condition))
			for i, one in ipairs(deeper) do more[i] = one end
			more[#more + 1] = condition
			rules(inner, around, more)
			-- Declarations of their own, in a rule that stands in another.
			if around and #list > 0 then
				for _, selector in ipairs(selectors.read(around) or {}) do
					sheets.rules[#sheets.rules + 1] = { id = #sheets.rules + 1, selector = selector, declarations = prepared(list), conditions = more, tier = tier }
				end
			end
		end
		-- around: the selectors of the rule that these stand in, as one ":is()".
		function rules(all, around, deeper)
			--: is(all, List(css.Rule)); is(around, Optional(List(Word))); is(deeper, List(Condition))
			local is_first = true
			for _, rule in ipairs(all) do
				if rule.is == "style" then
					is_first = false
					local prelude = around and M.nested(rule.prelude, around) or rule.prelude
					local own = selectors.read(prelude)
					if own then
						local declarations = prepared(rule.declarations)
						if #declarations > 0 then
							for _, selector in ipairs(own) do sheets.rules[#sheets.rules + 1] = { id = #sheets.rules + 1, selector = selector, declarations = declarations, conditions = deeper, tier = tier } end
						end
						if #rule.rules > 0 then rules(rule.rules, prelude, deeper) end
					end
				elseif rule.name == "import" then
					if is_first and not rule.has_block then
						local words = css.trimmed(rule.prelude)
						local first = words[1]
						local address, i = nil, 2
						--: is(address, Optional(String))
						if first and (first.kind == "string" or first.kind == "url") then address = first.text
						elseif first and first.kind == "function" and first.text == "url" then
							local inside, after = css.group(words, 1)
							local only = css.trimmed(inside)[1]
							address, i = only and only.text or nil, after
						end
						local wanted = address
						if wanted then
							local rest, is_plain = {}, true
							--: is(rest, List(Word))
							for k = i, #words do
								local word = words[k]
								if word then
									rest[#rest + 1] = word
									if word.kind == "function" or word.kind == "ident" and word.text:lower() == "layer" then is_plain = false end
								end
							end
							local more = {}
							--: is(more, List(Condition))
							for k, one in ipairs(deeper) do more[k] = one end
							rest = css.trimmed(rest)
							if not is_plain then more[#more + 1] = { is = "unknown", text = "@import " .. css.written(rest) } elseif #rest > 0 then more[#more + 1] = { is = "media", words = rest } end
							M.ask(sheets, wanted, name, options, seen, function(found) read(found, wanted, tier, more) end)
						end
					end
				elseif rule.name == "media" then
					is_first = false
					with({ is = "media", words = rule.prelude }, rule.rules, rule.declarations, around, deeper)
				elseif rule.name == "supports" then
					is_first = false
					with({ is = "supports", words = rule.prelude }, rule.rules, rule.declarations, around, deeper)
				elseif rule.name == "layer" or rule.name == "container" or rule.name == "scope" then
					if rule.has_block then
						is_first = false
						with({ is = "unknown", text = "@" .. rule.name .. " " .. css.written(css.trimmed(rule.prelude)) }, rule.rules, rule.declarations, around, deeper)
					end
				elseif rule.name == "font-face" then
					is_first = false
					local family, addresses = "", {}
					--: is(addresses, List(String))
					for _, one in ipairs(rule.declarations) do
						if one.name == "font-family" then
							local first = css.trimmed(one.words)[1]
							if first and first.kind == "string" then family = first.text else family = css.written(css.trimmed(one.words)) end
						elseif one.name == "src" then
							for k, word in ipairs(one.words) do
								if word.kind == "url" then addresses[#addresses + 1] = word.text
								elseif word.kind == "function" and word.text == "url" then
									local inside = css.group(one.words, k)
									local only = css.trimmed(inside)[1]
									if only then addresses[#addresses + 1] = only.text end
								end
							end
						end
					end
					sheets.faces[#sheets.faces + 1] = { family = family, addresses = addresses, mark = mark("@font-face " .. family, "", rule.from) }
				elseif rule.name == "namespace" then
					is_first = false
					sheets.marks[#sheets.marks + 1] = mark("@namespace", "", rule.from)
				elseif rule.name ~= "charset" then is_first = false end
				-- What the others say (@page, @keyframes, @counter-style and the like) has an effect only through something that we don't do, which is noted there.
			end
		end
		--: is_function(rules, { List(css.Rule), Optional(List(Word)), List(Condition) }, {})
		rules(css.sheet(text, 0).rules, nil, conditions)
	end
	--: is_function(read, { String, String, Number, List(Condition) }, {})

	read(defaults.SHEET, "HTML", 0, {})
	if sheets.is_old then read(defaults.QUIRKS, "HTML", 0, {}) end
	for i, text in ipairs(options.sheets or {}) do read(text, "sheet " .. i, 2, {}) end
	local styles = 0
	for _, element in ipairs(tree.all(page.root)) do
		local own = element.attributes
		local asks = own.media and css.trimmed(css.words(own.media, 0)) or {}
		local conditions = {}
		--: is(conditions, List(Condition))
		if #asks > 0 then conditions[1] = { is = "media", words = asks } end
		if element.name == "style" and element.kind ~= "math" then
			local kind = (own.type or ""):lower()
			styles = styles + 1
			if kind == "" or kind == "text/css" then read(tree.words(element), "<style> " .. styles, 2, conditions) end
		elseif element.name == "link" and element.kind == "html" and own.href and own.href ~= "" and not own.disabled then
			local rel, is_sheet, is_other = (own.rel or ""):lower(), false, false
			for one in rel:gmatch("%S+") do
				is_sheet = is_sheet or one == "stylesheet"
				is_other = is_other or one == "alternate"
			end
			local kind = (own.type or "text/css"):lower()
			local address = own.href
			if address and is_sheet and not is_other and (kind == "text/css" or kind == "") then
				M.ask(sheets, address, "", options, seen, function(found) read(found, address, 2, conditions) end)
			end
		end
	end
	return sheets
end
--: is_function(M.open, { tree.Page, Options }, { Sheets })

function M.ask(sheets, address, in_sheet, options, seen, read)
	--: is(sheets, Sheets); is(address, String); is(in_sheet, String); is(options, Options); is(seen, Set(String)); is(read, Function({ String }, {}))
	local key = in_sheet .. "\0" .. address
	-- A sheet that asks for itself has nothing new.
	if in_sheet ~= "" and seen[key] then return end
	seen[key] = true
	local text = options.found and options.found(address, in_sheet) or nil
	if text then read(text) else sheets.missing[#sheets.missing + 1] = address end
end

function M.prepared(one, id, place, is_old)
	--: is(one, css.Declaration); is(id, Number); is(place, Place); is(is_old, Boolean)
	local out = { id = id, said = {}, pending = nil, variable = nil, is_important = one.is_important, place = place, text = one.name .. ": " .. css.written(one.words) }
	--: is(out, Prepared)
	if one.name:sub(1, 2) == "--" then out.variable = { name = one.name, words = one.words }
	elseif has_var(one.words) then out.pending = { name = one.name, words = one.words }
	else out.said = properties.read(one.name, one.words, is_old) end
	return out
end
--: is_function(M.prepared, { css.Declaration, Number, Place, Boolean }, { Prepared })

-- CSS Nesting 1: a rule in another, as one that stands alone.
function M.nested(prelude, around)
	--: is(prelude, List(Word)); is(around, List(Word))
	local out = {}
	--: is(out, List(Word))
	local function put(kind, text)
		--: is(kind, String); is(text, String)
		out[#out + 1] = { kind = kind, text = text, number = 0, unit = "", from = 0, to = 0, is_whole = false }
	end
	local function put_around()
		put(":", ":")
		put("function", "is")
		for _, word in ipairs(around) do out[#out + 1] = word end
		put(")", ")")
	end
	for i, one in ipairs(css.split(prelude, ",")) do
		if i > 1 then put(",", ",") end
		one = css.trimmed(one)
		local has_it = false
		for _, word in ipairs(one) do has_it = has_it or word.kind == "&" end
		local first = one[1]
		if not has_it or first and (first.kind == ">" or first.kind == "+" or first.kind == "~") then
			put_around()
			put("space", " ")
		end
		for _, word in ipairs(one) do if word.kind == "&" then put_around() else out[#out + 1] = word end end
	end
	return out
end
--: is_function(M.nested, { List(Word), List(Word) }, { List(Word) })

-- Conditions -------------------------------------------------------------------------------------------------------------------

local function supports(words)
	--: is(words, List(Word))
	words = css.trimmed(words)
	local answer, op, is_not, i = nil, "", false, 1
	--: is(answer, Optional(media.Answer))
	while i <= #words do
		local word = words[i]
		if not word then break end
		local name = word.kind == "ident" and word.text:lower() or ""
		if word.kind == "space" then i = i + 1
		elseif name == "not" then is_not, i = true, i + 1
		elseif name == "and" or name == "or" then op, i = name, i + 1
		elseif word.kind == "(" or word.kind == "function" then
			local inside, after = css.group(words, i)
			local own = "maybe"
			--: is(own, media.Answer)
			inside = css.trimmed(inside)
			local first, second = inside[1], inside[2]
			if word.kind == "(" and first then
				if second and second.kind == "space" then second = inside[3] end
				if first.kind == "ident" and second and second.kind == ":" then
					local value, is_after = {}, false
					--: is(value, List(Word))
					for _, one in ipairs(inside) do
						if is_after then value[#value + 1] = one elseif one.kind == ":" then is_after = true end
					end
					own = properties.takes(first.text:lower(), css.trimmed(value))
				else own = supports(inside) end
			end
			if is_not then
				is_not = false
				if own == "yes" then own = "no" elseif own == "no" then own = "yes" end
			end
			if answer == nil then answer = own
			elseif op == "and" then answer = (answer == "no" or own == "no") and "no" or (answer == "maybe" or own == "maybe") and "maybe" or "yes"
			else answer = (answer == "yes" or own == "yes") and "yes" or (answer == "maybe" or own == "maybe") and "maybe" or "no" end
			i = after
		else return "no" end
	end
	return answer or "no"
end
--: is_function(supports, { List(Word) }, { media.Answer })

-- What the conditions of a rule come to, and which of them we don't know.
local function holds(conditions, setting)
	--: is(conditions, List(Condition)); is(setting, media.Setting)
	local why = ""
	for _, one in ipairs(conditions) do
		local answer, text = "maybe", ""
		--: is(answer, media.Answer)
		if one.is == "media" then answer, text = media.matches(one.words, setting), "@media " .. css.written(css.trimmed(one.words))
		elseif one.is == "supports" then answer, text = supports(one.words), "@supports " .. css.written(css.trimmed(one.words))
		else text = one.text end
		if answer == "no" then return "no", "" end
		if answer == "maybe" and why == "" then why = text end
	end
	return why == "" and "yes" or "maybe", why
end
--: is_function(holds, { List(Condition), media.Setting }, { media.Answer, String })

function M.widths(sheets, setting)
	--: is(sheets, Sheets); is(setting, media.Setting)
	local all, seen, out = {}, {}, {}
	--: is(all, List(Number)); is(seen, Set(Number)); is(out, List(Number))
	local done = {}
	--: is(done, Set(List(Condition)))
	for _, rule in ipairs(sheets.rules) do
		if not done[rule.conditions] then
			done[rule.conditions] = true
			for _, one in ipairs(rule.conditions) do if one.is == "media" then media.widths(one.words, setting, all) else end end
		end
	end
	for _, one in ipairs(all) do
		if one > 0 and not seen[one] then
			seen[one] = true
			out[#out + 1] = one
		end
	end
	table.sort(out)
	return out
end
--: is_function(M.widths, { Sheets, media.Setting }, { List(Number) })

-- The cascade --------------------------------------------------------------------------------------------------------------------

--: Active = { rule = Flat, answer = media.Answer, why = String }
--: Match = { active = Active, answer = selectors.Answer }

local function add_to(map, key, one)
	--: is(map, Map(String, List(Active))); is(key, String); is(one, Active)
	local all = map[key]
	if all then all[#all + 1] = one else map[key] = { one } end
end

-- Those of its pseudo-elements that a page shows without anybody doing something.
local SHOWN = { ["first-letter"] = true, ["first-line"] = true, marker = true }
--: is(SHOWN, Set(String))

function M.at(sheets, setting)
	--: is(sheets, Sheets); is(setting, media.Setting)
	local by_id, by_class, by_name, by_any = {}, {}, {}, {}
	--: is(by_id, Map(String, List(Active))); is(by_class, Map(String, List(Active))); is(by_name, Map(String, List(Active))); is(by_any, List(Active))
	local is_loose = sheets.is_old
	local held, whys = {}, {}
	--: is(held, Map(List(Condition), media.Answer)); is(whys, Map(List(Condition), String))
	for _, rule in ipairs(sheets.rules) do
		local answer = held[rule.conditions]
		if not answer then
			local own, why = holds(rule.conditions, setting)
			answer, held[rule.conditions], whys[rule.conditions] = own, own, why
		end
		if answer ~= "no" then
			local one = { rule = rule, answer = answer, why = whys[rule.conditions] or "" }
			--: is(one, Active)
			local kind, name = selectors.key(rule.selector)
			if kind == "id" then add_to(by_id, is_loose and name:lower() or name, one)
			elseif kind == "class" then add_to(by_class, is_loose and name:lower() or name, one)
			elseif kind == "name" then add_to(by_name, name, one)
			else by_any[#by_any + 1] = one end
		end
	end

	local count = sheets.count
	local function next_id()
		count = count + 1
		return count
	end
	local text_px = setting.text_px
	local root_style = properties.initial(text_px, false)
	local none = { id = 0, style = root_style, variables = {}, marks = {} }
	--: is(none, Computed)
	local root_px, body_color = text_px, root_style.color

	-- The rules about an element, or about what is beside it.
	local function rules_of(element)
		--: is(element, Element)
		local out = {}
		--: is(out, List(Match))
		local function look(all)
			--: is(all, Optional(List(Active)))
			for _, one in ipairs(all or {}) do
				local answer = selectors.match(one.rule.selector, element, is_loose)
				if answer ~= "no" then out[#out + 1] = { active = one, answer = answer } end
			end
		end
		local own = element.attributes
		local id = own.id
		if id then look(by_id[is_loose and id:lower() or id]) end
		if own.class then
			local seen = {}
			--: is(seen, Set(String))
			for one in own.class:gmatch("[^ \t\r\n\f]+") do
				if is_loose then one = one:lower() end
				if not seen[one] then
					seen[one] = true
					look(by_class[one])
				end
			end
		end
		look(by_name[element.name:lower()])
		look(by_any)
		return out
	end

	local function resolved(words, variables, depth)
		--: is(words, List(Word)); is(variables, Map(String, List(Word))); is(depth, Number)
		if not has_var(words) then return words end
		if depth > 30 then return nil end
		local out, i = {}, 1
		--: is(out, List(Word))
		while i <= #words do
			local word = words[i]
			if not word then break end
			if word.kind == "function" and word.text == "var" then
				local inside, after = css.group(words, i)
				local parts = css.split(inside, ",")
				local name = css.trimmed(parts[1] or {})[1]
				local value = name and variables[name.text] or nil
				local found = value and resolved(value, variables, depth + 1) or nil
				if not found and #parts > 1 then
					local rest, is_after = {}, false
					--: is(rest, List(Word))
					for _, one in ipairs(inside) do
						if is_after then rest[#rest + 1] = one elseif one.kind == "," then is_after = true end
					end
					found = resolved(css.trimmed(rest), variables, depth + 1)
				end
				if not found then return nil end
				for _, one in ipairs(found) do out[#out + 1] = one end
				i = after
			else out[#out + 1], i = word, i + 1 end
		end
		return out
	end
	--: is_function(resolved, { List(Word), Map(String, List(Word)), Number }, { Optional(List(Word)) })

	local marks_made = {}
	--: is(marks_made, Map(String, Mark))
	local function mark_of(declaration, why, is_pointed, what)
		--: is(declaration, Prepared); is(why, String); is(is_pointed, Boolean); is(what, Optional(String))
		local key = declaration.id .. (is_pointed and "p" or "a") .. why .. (what or "")
		local made = marks_made[key]
		if not made then
			made = { id = next_id(), what = what or declaration.text, why = why, place = declaration.place, is_pointed = is_pointed }
			--: is(made, Mark)
			marks_made[key] = made
		end
		return made
	end
	--: is_function(mark_of, { Prepared, String, Boolean, Optional(String) }, { Mark })

	local function computed(parent, hits, is_table)
		--: is(parent, Computed); is(hits, List(Hit)); is(is_table, Boolean)
		table.sort(hits, function(a, b)
			--: is(a, Hit); is(b, Hit)
			if a.priority ~= b.priority then return a.priority > b.priority end
			return a.order > b.order
		end)
		local marks, marked = {}, {}
		--: is(marks, List(Mark)); is(marked, Set(Number))
		local function note(hit, is_pointed, what)
			--: is(hit, Hit); is(is_pointed, Boolean); is(what, Optional(String))
			local mark = mark_of(hit.declaration, hit.why, is_pointed, what)
			if not marked[mark.id] then
				marked[mark.id] = true
				marks[#marks + 1] = mark
			end
		end
		-- Variables come first, as everything may have them in it.
		local variables, own_ones = parent.variables, nil
		--: is(own_ones, Optional(Map(String, List(Word))))
		for _, hit in ipairs(hits) do
			local variable = hit.declaration.variable
			if variable then
				if not own_ones then
					own_ones = {}
				end
				if not own_ones[variable.name] then
					if hit.answer == "yes" then own_ones[variable.name] = variable.words else note(hit, hit.answer == "pointed") end
				end
			end
		end
		if own_ones then
			local all = {}
			--: is(all, Map(String, List(Word)))
			for name, words in pairs(parent.variables) do all[name] = words end
			for name, words in pairs(own_ones) do
				local first = words[1]
				local word = first and #words == 1 and first.kind == "ident" and first.text:lower() or ""
				if word == "initial" then all[name] = nil elseif word ~= "inherit" and word ~= "unset" then all[name] = words end
			end
			-- What they say of each other is settled where they stand, not where they're used.
			variables = {}
			for name, words in pairs(all) do variables[name] = resolved(words, all, 0) end
		end
		local style = properties.inherited(parent.style)
		local making = { style = style, parent = parent.style, root_px = root_px, w = setting.w, h = setting.h, is_dark = setting.is_dark, zero = setting.zero(parent.style.families), text_px = text_px, body_color = body_color, density = setting.density, is_old = is_loose }
		--: is(making, properties.Making)
		-- What each declaration says, once the variables are known.
		local all_said = {}
		--: is(all_said, List(List(properties.Said)))
		for i, hit in ipairs(hits) do
			local declaration = hit.declaration
			local pending, said = declaration.pending, declaration.said
			if pending then
				local words = resolved(pending.words, variables, 0)
				said = words and properties.read(pending.name, css.trimmed(words), false) or {}
				-- Nobody can take it: then it's as if it said "unset", and what counted less stays out all the same.
				if #said == 0 then said = properties.read(pending.name, css.words("unset", 0), false) end
			end
			all_said[i] = said
		end
		local function winner(name)
			--: is(name, String)
			for i, hit in ipairs(hits) do
				if hit.answer == "yes" then
					for _, one in ipairs(all_said[i] or {}) do if one.name == name and one.set then return one.set end end
				end
			end
			return nil
		end
		--: is_function(winner, { String }, { Optional(properties.Effect) })
		local direction = winner("direction")
		if direction then direction(making) end
		local sets, by = {}, {}
		--: is(sets, Map(String, properties.Effect)); is(by, Map(String, Hit))
		for i, hit in ipairs(hits) do
			-- Of what a declaration says twice, the last counts.
			local said = all_said[i] or {}
			for k = #said, 1, -1 do
				local one = said[k]
				if one then
					local name = properties.physical(one.name, style.is_rtl)
					if name == "all" then note(hit, hit.answer == "pointed")
					elseif not sets[name] then
						if hit.answer == "yes" and one.set then sets[name], by[name] = one.set, hit else note(hit, hit.answer == "pointed") end
					end
				end
			end
		end
		for _, name in ipairs(properties.FIRST) do
			local set = sets[name]
			if set then set(making) end
			if name == "font-size" then properties.settle_size(making) end
		end
		making.zero = setting.zero(style.families)
		for name, set in pairs(sets) do if not properties.is_first(name) then set(making) end end
		-- What is outside only together with something else.
		if style.is_positioned and style.is_moved then
			local hit = by.position
			if hit then note(hit, false, "position: relative; top, right, bottom or left") end
		end
		if style.overflow_y == "auto" and (style.height or style.most_h) then
			local hit = by["overflow-y"]
			if hit then note(hit, false, "overflow: auto; height") end
		end
		-- Tables only cut what is too much.
		local shape = style.display
		if shape == "table" or shape == "table-row" or shape == "table-row-group" or shape == "table-header-group" or shape == "table-footer-group" then
			if style.overflow_x ~= style.overflow_y or style.overflow_x == "auto" then style.overflow_x, style.overflow_y = "visible", "visible" end
		end
		-- CSS Overflow 3: one that is cut in one direction isn't visible in the other.
		if style.overflow_x ~= "visible" and style.overflow_x ~= "clip" and style.overflow_y == "visible" then style.overflow_y = "auto" end
		if style.overflow_y ~= "visible" and style.overflow_y ~= "clip" and style.overflow_x == "visible" then style.overflow_x = "auto" end
		-- A table is moved to the middle; what's in it isn't.
		if is_table and style.is_centered_inside then style.align, style.is_centered_inside = "start", false end
		-- Lines through the text go through everything that is in the same flow of it.
		local display = style.display
		if display == "inline-block" or display == "inline-table" then style.decorations = {} end
		if #style.own_lines > 0 then
			local lines = {}
			--: is(lines, List(properties.Decoration))
			for i, one in ipairs(style.decorations) do lines[i] = one end
			for _, one in ipairs(style.own_lines) do
				local line = one == "underline" and "underline" or one == "overline" and "overline" or "line-through"
				local thickness = style.line_thickness
				lines[#lines + 1] = { line = line, style = style.line_style, color = style.line_color or style.color, thickness = thickness and thickness.px or nil, size = style.font_size, offset = style.line_offset }
			end
			style.decorations = lines
		end
		return { id = next_id(), style = style, variables = variables, marks = marks }
	end
	--: is_function(computed, { Computed, List(Hit), Boolean }, { Computed })

	local hints, attributes = {}, {}
	--: is(hints, Map(String, List(Prepared))); is(attributes, Map(String, List(Prepared)))
	local function inline(cache, text, sheet, from_byte)
		--: is(cache, Map(String, List(Prepared))); is(text, String); is(sheet, String); is(from_byte, Number)
		local made = cache[text]
		if not made then
			made = {}
			for _, one in ipairs(css.declarations(text, 0)) do
				made[#made + 1] = M.prepared(one, next_id(), { sheet = sheet, line = 0, from_byte = from_byte }, sheets.is_old or sheet ~= "")
			end
			cache[text] = made
		end
		return made
	end
	--: is_function(inline, { Map(String, List(Prepared)), String, String, Number }, { List(Prepared) })

	local function hits_of(found, of, hint, own)
		--: is(found, List(Match)); is(of, String); is(hint, List(Prepared)); is(own, List(Prepared))
		local hits = {}
		--: is(hits, List(Hit))
		local function put(declaration, tier, specificity, order, answer, why)
			--: is(declaration, Prepared); is(tier, Number); is(specificity, Number); is(order, Number); is(answer, selectors.Answer); is(why, String)
			if declaration.is_important then tier = tier == 0 and 7 or tier + 2 end
			hits[#hits + 1] = { priority = tier * TIER + specificity, order = order, declaration = declaration, answer = answer, why = why }
		end
		local order = 0
		for _, one in ipairs(found) do
			local rule = one.active.rule
			local selector, answer, why = rule.selector, one.answer, one.active.why
			local is_shown = of == "" and SHOWN[selector.of] == true
			if selector.of == of or is_shown then
				if answer == "maybe" then why = selector.text .. (why ~= "" and ", " .. why or "")
				elseif one.active.answer == "maybe" then answer = "maybe" end
				if is_shown then answer, why = "maybe", selector.text end
				for k, declaration in ipairs(rule.declarations) do put(declaration, rule.tier, selector.specificity, rule.id * 1000 + k, answer, why) end
			end
		end
		for _, one in ipairs(hint) do
			order = order + 1
			put(one, 1, 0, order, "yes", "")
		end
		for _, one in ipairs(own) do
			order = order + 1
			put(one, 3, 0, order, "yes", "")
		end
		return hits
	end
	--: is_function(hits_of, { List(Match), String, List(Prepared), List(Prepared) }, { List(Hit) })

	local shared, known, beside_of = {}, {}, {}
	--: is(shared, Map(String, Computed)); is(known, Map(Element, Computed)); is(beside_of, Map(String, Computed))
	local matched = {}
	--: is(matched, Map(Element, List(Match)))

	local function key_of(parent, found, of)
		--: is(parent, Computed); is(found, List(Match)); is(of, String)
		local parts = { of, ("%d"):format(parent.id) }
		--: is(parts, List(String))
		for _, one in ipairs(found) do parts[#parts + 1] = one.active.rule.id .. one.answer end
		return table.concat(parts, " ")
	end

	local function of(element)
		--: is(element, Element)
		local made = known[element]
		if made then return made end
		-- From the top down, so that a deep page needs no deep stack.
		local path, at = {}, element
		--: is(path, List(Element)); is(at, Optional(Element))
		while at and not known[at] do
			if at.name:sub(1, 1) ~= "#" then path[#path + 1] = at end
			at = at.parent
		end
		local around = at and known[at] or none
		for i = #path, 1, -1 do
			local one = path[i]
			if one then
				local found = rules_of(one)
				matched[one] = found
				local hint, own = defaults.hints(one), one.attributes.style or ""
				local key = key_of(around, found, "") .. "\0" .. hint .. "\0" .. own
				local style = shared[key]
				if not style then
					style = computed(around, hits_of(found, "", hint == "" and {} or inline(hints, hint, "HTML", one.from_byte), own == "" and {} or inline(attributes, own, "", one.from_byte)), one.name == "table")
					if around == none then
						root_px = style.style.font_size
						if style.style.display == "inline" or style.style.display == "contents" then style.style.display = "block" end
					end
					shared[key] = style
				end
				if one.name == "body" then body_color = style.style.color end
				known[one] = style
				around = style
			end
		end
		return around
	end
	--: is_function(of, { Element }, { Computed })

	local function beside(element, which)
		--: is(element, Element); is(which, OneOf("before", "after"))
		local around = of(element)
		local found = matched[element] or {}
		local is_any = false
		for _, one in ipairs(found) do is_any = is_any or one.active.rule.selector.of == which end
		if not is_any then return nil end
		local key = key_of(around, found, which)
		local made = beside_of[key]
		if not made then
			made = computed(around, hits_of(found, which, {}, {}), false)
			beside_of[key] = made
		end
		return made
	end
	--: is_function(beside, { Element, OneOf("before", "after") }, { Optional(Computed) })

	local function said_of(element)
		--: is(element, Element)
		of(element)
		for _, one in ipairs(matched[element] or {}) do
			if one.active.rule.tier > 0 then
				for _, declaration in ipairs(one.active.rule.declarations) do
					if declaration.text:lower():match("^[%w-]+") ~= "box-sizing" then return declaration.text end
				end
			end
		end
		return nil
	end
	--: is_function(said_of, { Element }, { Optional(String) })

	return { of = of, beside = beside, said_of = said_of, setting = setting }
end
--: is_function(M.at, { Sheets, media.Setting }, { Styling })

return M
