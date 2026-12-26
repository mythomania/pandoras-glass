-- XML as RELAX NG's compact form describes it (ISO/IEC 19757-2, annex C), as types (net.types) with the names that net.xml_values needs.
--
--   rnc.read(text) -> starts, problems. starts: a Start for each element that a document can begin with: { space, name, type }
-- Left out is what types can't say: the order of elements, and what goes only together with what. Of several forms that an element can have, a field is
-- required if all have it. What can't be read is in problems. Not there: include, external, grammars in grammars, "|=" and "&=".
local types = require("net.types")

local M = {}

--: local Type = types.Type
--: Start = { space = String, name = String, type = Type }
--: Token = { is = OneOf("word", "text", "mark"), text = String }
-- Marks are ",", "&" and "|" for groups, "?", "*" and "+" for how often.
--: Pattern = { is = OneOf("group", "often", "element", "attribute", "ref", "text", "words", "data", "empty"), mark = String, text = String, nodes = List(Pattern) }
--: Found = { fields = List(types.Field), texts = List(Type), is_open = Boolean }

local MOST_DEPTH = 24

local function tokens_of(text)
	--: is(text, String)
	local list, at = {}, 1
	--: is(list, List(Token))
	while at <= #text do
		local space = text:match("^%s+()", at) or text:match("^#[^\n]*()", at)
		if space then at = space continue end
		local quoted, stop = text:match('^"([^"]*)"()', at)
		if quoted and stop then list[#list + 1] = { is = "text", text = quoted } at = stop continue end
		local word, after = text:match("^([%a_][%w_.-]*:%*)()", at)
		if not word then word, after = text:match("^\\?([%a_][%w_.:-]*)()", at) end
		if word and after then list[#list + 1] = { is = "word", text = word } at = after continue end
		list[#list + 1] = { is = "mark", text = text:sub(at, at) }
		at = at + 1
	end
	return list
end
--: is_function(tokens_of, { String }, { List(Token) })

function M.read(text)
	--: is(text, String)
	local tokens, at = tokens_of(text), 1
	local problems, spaces, rules = {}, { xml = "http://www.w3.org/XML/1998/namespace" }, {}
	--: is(problems, List(String)); is(spaces, Map(String, String)); is(rules, Map(String, Pattern))
	local usual_space = ""

	local function is_next(what)
		--: is(what, String)
		local token = tokens[at]
		return token ~= nil and token.is ~= "text" and token.text == what
	end
	local function take(what)
		--: is(what, String)
		if not is_next(what) then return false end
		at = at + 1
		return true
	end
	-- "[ ... ]": notes for other tools.
	local function skip_notes()
		while take("[") do
			local depth = 1
			while depth > 0 and tokens[at] do
				if is_next("[") then depth = depth + 1 elseif is_next("]") then depth = depth - 1 end
				at = at + 1
			end
		end
	end
	local pattern
	local function braces()
		if not take("{") then
			problems[#problems + 1] = "a { is missing"
			return { is = "empty", mark = "", text = "", nodes = {} }
		end
		local own = pattern()
		if not take("}") then problems[#problems + 1] = "a } is missing" end
		return own
	end
	--: is_function(braces, {}, { Pattern })
	local function one()
		skip_notes()
		local token = tokens[at]
		at = at + 1
		if not token then return { is = "empty", mark = "", text = "", nodes = {} } end
		if token.is == "text" then return { is = "words", mark = "", text = token.text, nodes = {} } end
		if token.is == "mark" then
			if token.text ~= "(" then
				problems[#problems + 1] = "can't be read: " .. token.text
				return { is = "empty", mark = "", text = "", nodes = {} }
			end
			local own = pattern()
			if not take(")") then problems[#problems + 1] = "a ) is missing" end
			return own
		end
		local word = token.text
		if word == "element" or word == "attribute" then
			-- Any name but some: "* - (a | b)", "atom:* - ...".
			local name = tokens[at]
			at = at + 1
			local called = name and name.text or "*"
			if called:sub(-1) == "*" or called == "(" then
				called = "*"
				while tokens[at] and not is_next("{") do at = at + 1 end
			end
			local inner = braces()
			return { is = word == "element" and "element" or "attribute", mark = "", text = called, nodes = { inner } }
		elseif word == "text" or word == "string" or word == "token" then return { is = "text", mark = "", text = "", nodes = {} }
		elseif word == "empty" or word == "notAllowed" then return { is = "empty", mark = "", text = "", nodes = {} }
		elseif word == "mixed" or word == "list" then
			local inner = braces()
			return { is = "group", mark = ",", text = "", nodes = { { is = "text", mark = "", text = "", nodes = {} }, inner } }
		elseif word:find(":", 1, true) then
			if is_next("{") then
				while tokens[at] and not is_next("}") do at = at + 1 end
				at = at + 1
			end
			return { is = "data", mark = "", text = word:match(":(.*)$") or word, nodes = {} }
		end
		return { is = "ref", mark = "", text = word, nodes = {} }
	end
	--: is_function(one, {}, { Pattern })
	local function often()
		local own = one()
		for _, mark in ipairs({ "?", "*", "+" }) do if take(mark) then
			local again = { is = "often", mark = mark, text = "", nodes = { own } }
			--: is(again, Pattern)
			own = again
		end end
		return own
	end
	--: is_function(often, {}, { Pattern })
	function pattern()
		local first = often()
		local nodes, mark = { first }, ""
		--: is(nodes, List(Pattern))
		while is_next(",") or is_next("&") or is_next("|") do
			local token = tokens[at]
			if token then mark = token.text end
			at = at + 1
			nodes[#nodes + 1] = often()
		end
		if #nodes == 1 then return first end
		return { is = "group", mark = mark, text = "", nodes = nodes }
	end
	--: is_function(pattern, {}, { Pattern })

	while tokens[at] do
		skip_notes()
		local token = tokens[at]
		local word = token and token.text or ""
		at = at + 1
		if word == "namespace" or word == "default" or word == "datatypes" then
			local is_usual = word == "default"
			if is_usual then take("namespace") end
			local name = tokens[at]
			if name and name.text ~= "=" then at = at + 1 else name = nil end
			take("=")
			local value = tokens[at]
			at = at + 1
			if value and word ~= "datatypes" then
				if name then spaces[name.text] = value.text end
				if is_usual then usual_space = value.text end
			end
		elseif take("=") then rules[word] = pattern()
		else problems[#problems + 1] = "can't be read: " .. word end
	end

	local function split(name)
		--: is(name, String)
		local prefix, own = name:match("^([^:]*):(.*)$")
		if not prefix or not own then return usual_space, name end
		if not spaces[prefix] then problems[#problems + 1] = "no namespace " .. prefix end
		return spaces[prefix] or "", own
	end
	--: is_function(split, { String }, { String, String })

	-- What is either of two, as one: the same element or attribute, in two forms.
	local joined
	function joined(a, b, depth)
		--: is(a, Type)
		--: is(b, Type)
		--: is(depth, Number)
		if depth > MOST_DEPTH then return a end
		if a.is == "text" and b.is == "text" then
			local ours, theirs = a.choices, b.choices
			if not ours or not theirs then return { is = "text" } end
			local both, seen = {}, {}
			--: is(both, List(String)); is(seen, Set(String))
			for _, words in ipairs({ ours, theirs }) do for _, word in ipairs(words) do
				if not seen[word] then both[#both + 1] = word end
				seen[word] = true
			end end
			return { is = "text", choices = both }
		end
		local one, other = types.as_record(a), types.as_record(b)
		if not one and not other then return a end
		local fields = {}
		--: is(fields, List(types.Field))
		-- A text beside a record is what is in the element.
		local text_ = { { name = "", type = { is = "text" }, is_required = false, xml = { name = "", is_attribute = false, is_flat = false } } }
		--: is(text_, List(types.Field))
		local ours, theirs = one and one.fields or text_, other and other.fields or text_
		for _, field in ipairs(ours) do
			local its = nil
			--: is(its, Optional(types.Field))
			for _, each in ipairs(theirs) do if each.name == field.name then its = each end end
			fields[#fields + 1] = { name = field.name, type = its and joined(field.type, its.type, depth + 1) or field.type, is_required = field.is_required and its ~= nil and its.is_required, xml = field.xml }
		end
		for _, each in ipairs(theirs) do
			local is_known = false
			for _, field in ipairs(ours) do is_known = is_known or field.name == each.name end
			if not is_known then fields[#fields + 1] = { name = each.name, type = each.type, is_required = false, xml = each.xml } end
		end
		return { is = "record", fields = fields, others = one and one.others or other and other.others or nil }
	end
	--: is_function(joined, { Type, Type, Number }, { Type })

	local type_of
	local function look(node, found, is_required, is_many, depth)
		--: is(node, Pattern)
		--: is(found, Found)
		--: is(is_required, Boolean)
		--: is(is_many, Boolean)
		--: is(depth, Number)
		if depth > MOST_DEPTH then return end
		local function add(field)
			--: is(field, types.Field)
			for i, before in ipairs(found.fields) do
				if before.name == field.name then
					local listed = types.as_list(before.type)
					if not listed and field.xml and not field.xml.is_attribute then
						field.type, field.is_required = { is = "list", of = field.type }, before.is_required or field.is_required
						field.xml = { name = field.xml.name, space = field.xml.space, is_attribute = false, is_flat = true }
						found.fields[i] = field
					end
					return
				end
			end
			found.fields[#found.fields + 1] = field
		end
		--: is_function(add, { types.Field }, {})
		local first = node.nodes[1]
		if node.is == "group" then
			if node.mark ~= "|" then
				for _, each in ipairs(node.nodes) do look(each, found, is_required, is_many, depth + 1) end
				return
			end
			local words, all = {}, {}
			--: is(words, List(String)); is(all, List(Found))
			for _, each in ipairs(node.nodes) do
				if each.is == "words" then words[#words + 1] = each.text else
					local own = { fields = {}, texts = {}, is_open = false }
					--: is(own, Found)
					look(each, own, is_required, is_many, depth + 1)
					all[#all + 1] = own
				end
			end
			if #words > 0 then found.texts[#found.texts + 1] = { is = "text", choices = words } end
			for i, own in ipairs(all) do
				found.is_open = found.is_open or own.is_open
				for _, text_ in ipairs(own.texts) do found.texts[#found.texts + 1] = text_ end
				for _, field in ipairs(own.fields) do
					local is_seen, count = false, 0
					for j, other in ipairs(all) do
						for _, its in ipairs(other.fields) do
							if its.name == field.name then
								if j < i then is_seen = true end
								if its.is_required then count = count + 1 end
								if j > i then field.type = joined(field.type, its.type, 0) end
							end
						end
					end
					field.is_required = count == #all and #words == 0
					if not is_seen then add(field) end
				end
			end
		elseif node.is == "often" and first then look(first, found, is_required and node.mark == "+", is_many or node.mark ~= "?", depth + 1)
		elseif node.is == "ref" then
			local rule = rules[node.text]
			if rule then look(rule, found, is_required, is_many, depth + 1) else problems[#problems + 1] = "no rule " .. node.text end
		elseif (node.is == "element" or node.is == "attribute") and first then
			if node.text == "*" then found.is_open = true return end
			local space, name = split(node.text)
			local own, is_attribute = type_of(first, depth + 1), node.is == "attribute"
			if is_attribute then
				if not node.text:find(":", 1, true) then space = "" end
				-- As net.xml names them.
				local called = space ~= "" and "{" .. space .. "}" .. name or name
				add({ name = node.text, type = own, is_required = is_required, xml = { name = called, is_attribute = true, is_flat = false } })
			else
				local listed = { is = "list", of = own }
				--: is(listed, Type)
				add({ name = name, type = is_many and listed or own, is_required = is_required, xml = { name = name, space = space, is_attribute = false, is_flat = is_many } })
			end
		elseif node.is == "words" then found.texts[#found.texts + 1] = { is = "text", choices = { node.text } }
		elseif node.is == "text" then found.texts[#found.texts + 1] = { is = "text" }
		elseif node.is == "data" then
			local name = node.text
			if name:lower():find("integer$") or name == "int" or name == "long" or name == "short" then found.texts[#found.texts + 1] = { is = "number", is_whole = true }
			elseif name == "decimal" or name == "double" or name == "float" then found.texts[#found.texts + 1] = { is = "number", is_whole = false }
			elseif name == "boolean" then found.texts[#found.texts + 1] = { is = "boolean" }
			else found.texts[#found.texts + 1] = { is = "text", format = name == "dateTime" and "date-time" or name ~= "string" and name or nil } end
		end
	end
	--: is_function(look, { Pattern, Found, Boolean, Boolean, Number }, {})
	function type_of(node, depth)
		--: is(node, Pattern)
		--: is(depth, Number)
		local found = { fields = {}, texts = {}, is_open = false }
		--: is(found, Found)
		look(node, found, true, false, depth)
		local text_, one_ = found.texts[1], { is = "text" }
		--: is(one_, Type)
		if #found.texts == 1 and text_ then one_ = text_ end
		if #found.fields == 0 and text_ then return one_ end
		if text_ then found.fields[#found.fields + 1] = { name = "", type = one_, is_required = false, xml = { name = "", is_attribute = false, is_flat = false } } end
		return { is = "record", fields = found.fields, others = found.is_open and types.anything("others can have more in it") or nil }
	end
	--: is_function(type_of, { Pattern, Number }, { Type })

	local starts = {}
	--: is(starts, List(Start))
	local function start(node, depth)
		--: is(node, Pattern)
		--: is(depth, Number)
		local first = node.nodes[1]
		if node.is == "element" and first then
			local space, name = split(node.text)
			starts[#starts + 1] = { space = space, name = name, type = type_of(first, 0) }
		elseif node.is == "ref" and depth < MOST_DEPTH then
			local rule = rules[node.text]
			if rule then start(rule, depth + 1) end
		else for _, each in ipairs(node.nodes) do start(each, depth + 1) end end
	end
	--: is_function(start, { Pattern, Number }, {})
	local begin = rules.start
	if begin then start(begin, 0) else problems[#problems + 1] = "no start" end
	return starts, problems
end
--: is_function(M.read, { String }, { List(Start), List(String) })

return M
