-- Grammars as specifications of the Internet have them (ABNF: RFC 5234, RFC 7405, and "#rule" of RFC 9110), to read and write what they
-- describe, with values and types that come from the grammar alone.
--
--   abnf.read(text) -> a Grammar, problems. A rule that comes again replaces the one before, so what has to be corrected is added after it
--   abnf.missing(grammar) -> the names that are used and not defined, sorted
--   abnf.used(grammar, name) -> the rules that are used in a rule, in their order
--   abnf.speaker(grammar, options) -> a Speaker. options: { values, whole, words }: values: by the name of a rule, a Kind that knows it better.
--     whole: rules that are texts, whatever is in them. words: how what has no name in a row is called, "word" if it isn't there
--   Speaker: read(rule, text) -> a value, or nil and how far it was right. It has to be all of the text
--     write(rule, value) -> the text, or nil and why it can't be said
--     arguments(rule) -> { word, fields, only }, for a rule that is a word and what goes with it, such as a command; or nil. fields: what goes
--       with it, always by names. only: the name of its one field, whose value alone stands for it in what write takes
--     type(rule) -> its Type (net.service_types). names: what the types refer to: rules by their names. It fills as they are asked for
--   Kind: { type, read, write, find }: read(text) -> value; write(value) -> text, or nil if it can't be said this way. find(text, at) -> where
--     it ends if it begins at `at`, or nil; without it, the grammar says it
--
-- How values come out of a grammar: a rule in which nothing is separated by spaces, line breaks or parentheses is a text, or a number
-- if there are only digits. Rules in a row are the fields of a record, a rule that can come again is a list, and one of several
-- is itself. A word that is written out, such as UID in `"UID" SP uniqueid`, is the name of what comes after it, and true if nothing
-- does. A record of one field that has its name from a rule is that field.
local json = require("web.json")
local schema = require("net.schema")
local types = require("net.service_types")

local M = {}

--: local Json = json.Json
--: local Type = types.Type
--: Node = OneOf({ discriminator = "row", nodes = List(Node) }, { discriminator = "one of", nodes = List(Node) }, { discriminator = "again", node = Node, least = Number, most = Number }, { discriminator = "rule", name = String },
--: 	{ discriminator = "text", text = String, is_exact = Boolean }, { discriminator = "range", from = Number, to = Number }, { discriminator = "but", node = Node, others = List(Node) }, { discriminator = "prose", text = String })
--: Grammar = { rules = Map(String, Node), called = Map(String, String), order = List(String) }
--: Kind = { type = Type, read = Function({ String }, { Json }), write = Function({ Json }, { Optional(String) }), find = Optional(Function({ String, Number }, { Optional(Number) })) }
--: Options = { values = Map(String, Kind), whole = Set(String), words = Optional(String) }
-- What a match was: parallel to the node. index: which one of several.
--: Tree = { from = Number, to = Number, index = Number, inner = List(Tree) }

local MANY = math.huge

-- RFC 5234, appendix B.1. They are part of every grammar.
local CORE = [[
ALPHA = %x41-5A / %x61-7A
BIT = "0" / "1"
CHAR = %x01-7F
CR = %x0D
CRLF = %x0D.0A
CTL = %x00-1F / %x7F
DIGIT = %x30-39
DQUOTE = %x22
HEXDIG = DIGIT / "A" / "B" / "C" / "D" / "E" / "F"
HTAB = %x09
LF = %x0A
LWSP = *(WSP / CRLF WSP)
OCTET = %x00-FF
SP = %x20
VCHAR = %x21-7E
WSP = SP / HTAB
]]

local function literal(text, is_exact)
	--: is(text, String)
	--: is(is_exact, Boolean)
	--: returns(Node)
	return { discriminator = "text", text = text, is_exact = is_exact }
end
local function rule(name)
	--: is(name, String)
	--: returns(Node)
	return { discriminator = "rule", name = name:lower() }
end
local function are_rules(nodes)
	--: is(nodes, List(Node))
	--: returns(Boolean)
	for _, one in ipairs(nodes) do
		local is_rule = one.discriminator == "rule"
		if not is_rule then return false end
	end
	return true
end
local function row(nodes)
	--: is(nodes, List(Node))
	--: returns(Node)
	if #nodes == 1 then return nodes[1] or error("a node is missing", 0) end
	-- (["+" / "-"] "FLAGS") SP flag-list: brackets around a part of a row change nothing.
	local flat = {}
	--: is(flat, List(Node))
	for _, one in ipairs(nodes) do
		if one.discriminator == "row" then for _, each in ipairs(one.nodes) do flat[#flat + 1] = each end else flat[#flat + 1] = one end
	end
	return { discriminator = "row", nodes = flat }
end
local function one_of(nodes)
	--: is(nodes, List(Node))
	--: returns(Node)
	if #nodes == 1 then return nodes[1] or error("a node is missing", 0) end
	return { discriminator = "one of", nodes = nodes }
end
local function again(node, least, most)
	--: is(node, Node)
	--: is(least, Number)
	--: is(most, Number)
	--: returns(Node)
	return { discriminator = "again", node = node, least = least, most = most }
end

-- "<any CHAR except "(" and SP>", which specifications like to write where they could have a rule.
local function prose(text)
	--: is(text, String)
	--: returns(Node)
	local wanted, others = text:match("^[Aa]ny ([%w-]+) except (.*)$")
	if not wanted then wanted, others = text:match("^[Aa]ny ([%w-]+)$"), "" end
	if not wanted then return { discriminator = "prose", text = text } end
	local list = {}
	--: is(list, List(Node))
	local rest = (others or ""):gsub('"(.-)"', function(one)
		--: is(one, String)
		list[#list + 1] = literal(one == "" and '"' or one, true)
		return " "
	end)
	for word in rest:gmatch("[%w-]+") do
		--: is(word, String)
		if word ~= "and" and word ~= "or" then list[#list + 1] = rule(word) end
	end
	return { discriminator = "but", node = rule(wanted), others = list }
end

-- One definition, from after its "=".
local function parse(text)
	--: is(text, String)
	--: returns(Node)
	local at = 1
	local function skip()
		while true do
			local stop = text:match("^[ \t\r\n]*()", at) or at
			if text:sub(stop, stop) == ";" then stop = text:match("^[^\n]*()", stop) or stop end
			if stop == at then return end
			at = stop
		end
	end
	local alternatives

	local function element()
		--: returns(Node)
		skip()
		local c = text:sub(at, at)
		local name, stop = text:match("^([%a][%w_-]*)()", at)
		if name then
			at = stop or at
			return rule(name)
		end
		if c == "(" or c == "[" then
			at = at + 1
			local inner = alternatives()
			skip()
			if text:sub(at, at) ~= (c == "(" and ")" or "]") then error("no end of a group", 0) end
			at = at + 1
			return c == "(" and inner or again(inner, 0, 1)
		end
		local mark, quoted, after = text:match('^(%%?[siSI]?)"([^"]*)"()', at)
		if quoted then
			at = after or at
			return literal(quoted, (mark or ""):lower() == "%s")
		end
		local base, first, rest_at = text:match("^%%([xdbXDB])(%x+)()", at)
		if base and first and rest_at then
			local of = ({ x = 16, d = 10, b = 2 })[base:lower()] or 16
			local from = tonumber(first, of) or 0
			local to, past = text:match("^%-(%x+)()", rest_at)
			if to then
				at = past or at
				return { discriminator = "range", from = from, to = tonumber(to, of) or 0 }
			end
			local bytes = { string.char(from % 256) }
			--: is(bytes, List(String))
			at = rest_at
			while true do
				local next_one, next_at = text:match("^%.(%x+)()", at)
				if not next_one then break end
				bytes[#bytes + 1], at = string.char((tonumber(next_one, of) or 0) % 256), next_at or at
			end
			return literal(table.concat(bytes), true)
		end
		local said, past = text:match("^<([^>]*)>()", at)
		-- <any TEXT-CHAR except "]"> can have a ">" in quotes.
		if said then
			at = past or at
			return prose((said:gsub("%s+", " ")))
		end
		error("'" .. text:sub(at, at + 10):gsub("%c.*", "") .. "' isn't known", 0)
	end

	local function repetition()
		--: returns(Node)
		skip()
		local least, mark, most, stop = text:match("^(%d*)([%*#])(%d*)()", at)
		if mark then
			at = stop or at
			local own = element()
			local from, to = tonumber(least or "") or 0, tonumber(most or "") or MANY
			if mark == "*" then return again(own, from, to) end
			-- RFC 9110, section 5.6.1: a list with commas.
			local comma = row({ again(rule("wsp"), 0, MANY), literal(",", true), again(rule("wsp"), 0, MANY), own })
			local list = row({ own, again(comma, math.max(from - 1, 0), to - 1) })
			return from == 0 and again(list, 0, 1) or list
		end
		local exact, past = text:match("^(%d+)()", at)
		if exact then
			at = past or at
			local n = tonumber(exact) or 0
			return again(element(), n, n)
		end
		return element()
	end

	function alternatives()
		--: returns(Node)
		local all, own = {}, {}
		--: is(all, List(Node)); is(own, List(Node))
		while true do
			skip()
			local c = text:sub(at, at)
			if c == "/" or c == "|" then
				if #own == 0 then error("nothing before a /", 0) end
				all[#all + 1], own, at = row(own), {}, at + 1
			elseif c == "" or c == ")" or c == "]" then
				if #own == 0 then error("nothing where something should be", 0) end
				all[#all + 1] = row(own)
				return one_of(all)
			else own[#own + 1] = repetition() end
		end
	end
	local result = alternatives()
	skip()
	if at <= #text then error("more than one group ends", 0) end
	return result
end

function M.read(text)
	--: is(text, String)
	--: returns(Grammar, List(String))
	local rules, called, order, problems = {}, {}, {}, {}
	--: is(rules, Map(String, Node)); is(called, Map(String, String)); is(order, List(String)); is(problems, List(String))
	local name, body, is_more = nil, {}, false
	--: is(name, Optional(String)); is(body, List(String))
	local function finish()
		local name = name
		if not name then return end
		local key = name:lower()
		local worked, own = pcall(function() return parse(table.concat(body, "\n")) end)
		if not worked then problems[#problems + 1] = name .. ": " .. own
		else
			local before = rules[key]
			-- "SP = <Defined in RFC 5234>"
			local is_known = before ~= nil and own.discriminator == "prose"
			if is_known then return end
			if before and is_more then rules[key] = one_of({ before, own })
			else
				if not before then order[#order + 1] = key end
				rules[key], called[key] = own, name
			end
		end
	end
	for line in (CORE .. text .. "\n"):gmatch("([^\n]*)\n") do
		--: is(line, String)
		local own, more, rest = line:match("^%s*([%a][%w_-]*)%s*=(/?)(.*)$")
		-- In what is taken from an RFC all rules begin at the left; whatever else has a "=" is in quotes or in a comment.
		if own and not line:find("^%s") then
			finish()
			name, is_more, body = own, more == "/", { rest or "" }
		else body[#body + 1] = line end
	end
	finish()
	return { rules = rules, called = called, order = order }, problems
end

local function each_rule(node, f)
	--: is(node, Node)
	--: is(f, Function({ String }, {}))
	--: returns()
	if node.discriminator == "rule" then f(node.name)
	elseif node.discriminator == "row" or node.discriminator == "one of" then for _, one in ipairs(node.nodes) do each_rule(one, f) end
	elseif node.discriminator == "again" then each_rule(node.node, f)
	elseif node.discriminator == "but" then
		each_rule(node.node, f)
		for _, one in ipairs(node.others) do each_rule(one, f) end
	else return end
end

-- The rules that are used in a rule, in the order in which they are written.
function M.list_referenced_rules(grammar, name)
	--: is(grammar, Grammar)
	--: is(name, String)
	--: returns(List(String))
	local list, node = {}, grammar.rules[name:lower()]
	--: is(list, List(String))
	if node then
		each_rule(node, function(used)
			--: is(used, String)
			list[#list + 1] = used
		end)
	end
	return list
end

function M.missing(grammar)
	--: is(grammar, Grammar)
	--: returns(List(String))
	local seen, list = {}, {}
	--: is(seen, Set(String)); is(list, List(String))
	for _, name in ipairs(grammar.order) do
		local node = grammar.rules[name]
		if node then
			each_rule(node, function(used)
				--: is(used, String)
				if not grammar.rules[used] and not seen[used] then
					seen[used] = true
					list[#list + 1] = used
				end
			end)
		end
	end
	table.sort(list)
	return list
end

--: Speaker = { read = Function({ String, String }, { Optional(Json), Optional(Number) }), write = Function({ String, Json }, { Optional(String), Optional(String) }), type = Function({ String }, { Type }), arguments = Function({ String }, { Optional(Arguments) }), names = types.Names }
--: Arguments = { word = String, fields = List(types.Field), only = Optional(String) }
local BLANK = { sp = true, wsp = true, crlf = true, cr = true, lf = true, htab = true, lwsp = true, fws = true, cfws = true }
--: is(BLANK, Set(String))
local YES, NOTHING = { discriminator = "boolean" }, {}
--: is(YES, Type); is(NOTHING, List(Tree))

function M.speaker(grammar, options)
	--: is(grammar, Grammar)
	--: is(options, Options)
	--: returns(Speaker)
	local rules, values, whole, nameless = grammar.rules, options.values, options.whole, options.words or "word"

	-- Of a node that is always exactly one byte: which ones. Long runs of them are then one step.
	--: Bytes = Map(Number, Boolean)
	local bytes_of_rule, in_work = {}, {}
	--: is(bytes_of_rule, Map(String, OneOf(Bytes, Boolean))); is(in_work, Set(String))
	local bytes_of
	function bytes_of(node)
		--: is(node, Node)
		--: returns(Optional(Bytes))
		if node.discriminator == "text" then
			if #node.text ~= 1 then return nil end
			local set = { [node.text:byte() or 0] = true }
			--: is(set, Bytes)
			if not node.is_exact then set[node.text:lower():byte() or 0], set[node.text:upper():byte() or 0] = true, true end
			return set
		elseif node.discriminator == "range" then
			if node.to > 255 then return nil end
			local set = {}
			--: is(set, Bytes)
			for i = node.from, node.to do set[i] = true end
			return set
		elseif node.discriminator == "one of" then
			local set = {}
			--: is(set, Bytes)
			for _, one in ipairs(node.nodes) do
				local own = bytes_of(one)
				if not own then return nil end
				for i in pairs(own) do set[i] = true end
			end
			return set
		elseif node.discriminator == "but" then
			local set = bytes_of(node.node)
			if not set then return nil end
			local result = {}
			--: is(result, Bytes)
			for i in pairs(set) do result[i] = true end
			for _, one in ipairs(node.others) do
				for i in pairs(bytes_of(one) or {}) do result[i] = nil end
			end
			return result
		elseif node.discriminator == "rule" then
			local name = node.name
			if values[name] or in_work[name] then return nil end
			local known = bytes_of_rule[name]
			if known ~= nil then return type(known) == "table" and known or nil end
			local own = rules[name]
			if not own then return nil end
			in_work[name] = true
			local set = bytes_of(own)
			in_work[name] = nil
			bytes_of_rule[name] = set or false
			return set
		end
		return nil
	end

	-- Matching goes on with what comes after, so that another way is tried if that doesn't fit: the order of ABNF means nothing.
	--: Then = Function({ Number, Tree }, { Boolean })
	--: Matcher = Function({ String, Number, Then }, { Boolean })
	local matchers = {}
	--: is(matchers, Map(Node, Matcher))
	local furthest = 1
	local matcher_of

	local function make(node)
		--: is(node, Node)
		--: returns(Matcher)
		local set = bytes_of(node)
		if set then
			return function(text, at, next_)
				--: is(text, String)
				--: is(at, Number)
				--: is(next_, Then)
				local byte = text:byte(at)
				if not byte or not set[byte] then return false end
				return next_(at + 1, { from = at, to = at + 1, index = 1, inner = NOTHING })
			end
		end
		if node.discriminator == "text" then
			local wanted, is_exact = node.text, node.is_exact
			local lower, length = wanted:lower(), #wanted
			return function(text, at, next_)
				--: is(text, String)
				--: is(at, Number)
				--: is(next_, Then)
				local found = text:sub(at, at + length - 1)
				if found ~= wanted and (is_exact or found:lower() ~= lower) then return false end
				if at > furthest then furthest = at end
				return next_(at + length, { from = at, to = at + length, index = 1, inner = NOTHING })
			end
		elseif node.discriminator == "row" then
			local parts = {}
			--: is(parts, List(Matcher))
			for i, one in ipairs(node.nodes) do parts[i] = matcher_of(one) end
			return function(text, at, next_)
				--: is(text, String)
				--: is(at, Number)
				--: is(next_, Then)
				local trees = {}
				--: is(trees, List(Tree))
				local function go(i, from)
					--: is(i, Number)
					--: is(from, Number)
					--: returns(Boolean)
					local part = parts[i]
					if not part then
						local inner = {}
						--: is(inner, List(Tree))
						for j = 1, #parts do inner[j] = trees[j] end
						return next_(from, { from = at, to = from, index = 1, inner = inner })
					end
					return part(text, from, function(to, tree)
						--: is(to, Number)
						--: is(tree, Tree)
						trees[i] = tree
						return go(i + 1, to)
					end)
				end
				return go(1, at)
			end
		elseif node.discriminator == "one of" then
			local parts = {}
			--: is(parts, List(Matcher))
			for i, one in ipairs(node.nodes) do parts[i] = matcher_of(one) end
			return function(text, at, next_)
				--: is(text, String)
				--: is(at, Number)
				--: is(next_, Then)
				for i, part in ipairs(parts) do
					local is_right = part(text, at, function(to, tree)
						--: is(to, Number)
						--: is(tree, Tree)
						return next_(to, { from = at, to = to, index = i, inner = { tree } })
					end)
					if is_right then return true end
				end
				return false
			end
		elseif node.discriminator == "again" then
			local least, most = node.least, node.most
			local own = bytes_of(node.node)
			if own then
				return function(text, at, next_)
					--: is(text, String)
					--: is(at, Number)
					--: is(next_, Then)
					local to = at
					while to - at < most do
						local byte = text:byte(to)
						if not byte or not own[byte] then break end
						to = to + 1
					end
					if to > furthest then furthest = to end
					for stop = to, at + least, -1 do
						if next_(stop, { from = at, to = stop, index = 1, inner = NOTHING }) then return true end
					end
					return false
				end
			end
			local part = matcher_of(node.node)
			return function(text, at, next_)
				--: is(text, String)
				--: is(at, Number)
				--: is(next_, Then)
				local trees = {}
				--: is(trees, List(Tree))
				local function go(count, from)
					--: is(count, Number)
					--: is(from, Number)
					--: returns(Boolean)
					if count < most then
						local is_right = part(text, from, function(to, tree)
							--: is(to, Number)
							--: is(tree, Tree)
							if to == from then return false end
							trees[count + 1] = tree
							return go(count + 1, to)
						end)
						if is_right then return true end
					end
					if count < least then return false end
					local inner = {}
					--: is(inner, List(Tree))
					for j = 1, count do inner[j] = trees[j] end
					return next_(from, { from = at, to = from, index = 1, inner = inner })
				end
				return go(0, at)
			end
		elseif node.discriminator == "rule" then
			local name = node.name
			local kind = values[name]
			local find = kind and kind.find
			if find then
				return function(text, at, next_)
					--: is(text, String)
					--: is(at, Number)
					--: is(next_, Then)
					local to = find(text, at)
					return to ~= nil and next_(to, { from = at, to = to, index = 1, inner = NOTHING })
				end
			end
			local own = nil
			--: is(own, Optional(Matcher))
			return function(text, at, next_)
				--: is(text, String)
				--: is(at, Number)
				--: is(next_, Then)
				local inner = own
				if not inner then
					local body = rules[name]
					if not body then return false end
					inner = matcher_of(body)
					own = inner
				end
				return inner(text, at, function(to, tree)
					--: is(to, Number)
					--: is(tree, Tree)
					return next_(to, { from = at, to = to, index = 1, inner = { tree } })
				end)
			end
		end
		return function() return false end
	end
	function matcher_of(node)
		--: is(node, Node)
		--: returns(Matcher)
		local known = matchers[node]
		if known then return known end
		local made = make(node)
		matchers[node] = made
		return made
	end

	-- Whether there is anything in it to tell apart: "token", or "parts".
	local parts_of_rule = {}
	--: is(parts_of_rule, Map(String, Boolean))
	local has_parts
	function has_parts(node)
		--: is(node, Node)
		--: returns(Boolean)
		if node.discriminator == "text" then return node.text:find("[%s()]") ~= nil
		elseif node.discriminator == "row" or node.discriminator == "one of" then
			for _, one in ipairs(node.nodes) do if has_parts(one) then return true end end
			return false
		elseif node.discriminator == "again" then return has_parts(node.node)
		elseif node.discriminator == "rule" then
			local name = node.name
			if values[name] then return true end
			if whole[name] then return false end
			local known = parts_of_rule[name]
			if known ~= nil then return known end
			local is_blank, body = BLANK[name] == true, rules[name]
			parts_of_rule[name] = is_blank
			local own = is_blank or body ~= nil and bytes_of(body) == nil and has_parts(body)
			parts_of_rule[name] = own
			return own
		end
		return false
	end

	-- A blank, or a mark such as "(": it says nothing by itself.
	local function is_silent(node)
		--: is(node, Node)
		--: returns(Boolean)
		if node.discriminator == "text" then return not node.text:find("%w")
		elseif node.discriminator == "rule" then
			if BLANK[node.name] or node.name == "dquote" then return true end
			local own = rules[node.name]
			return own ~= nil and not values[node.name] and own.discriminator == "text" and is_silent(own)
		elseif node.discriminator == "again" then return is_silent(node.node)
		elseif node.discriminator == "row" then
			for _, one in ipairs(node.nodes) do if not is_silent(one) then return false end end
			return true
		elseif node.discriminator == "one of" then
			-- Which one of several marks it is does say something, such as "+" / "-".
			for _, one in ipairs(node.nodes) do if one.discriminator == "text" and one.text:find("%S") or not is_silent(one) then return false end end
			return true
		end
		return false
	end
	local function word_of(node)
		--: is(node, Node)
		--: returns(Optional(String))
		if node.discriminator == "text" and node.text:find("%a[%w.-]*%w") then return (node.text:gsub("^[%s(]+", ""):gsub("[%s(]+$", "")) end
		return nil
	end
	local function are_words(node)
		--: is(node, Node)
		--: returns(Boolean)
		if node.discriminator == "text" then return word_of(node) ~= nil end
		if node.discriminator ~= "one of" then return false end
		for _, one in ipairs(node.nodes) do if not are_words(one) then return false end end
		return true
	end

	-- What a node adds to the record it's in. from_rule: its name is that of a rule, or nothing's.
	--: Part = { name = String, type = Type, is_many = Boolean, is_optional = Boolean, from_rule = Boolean }
	local type_of_rule, parts_of
	local names = {}
	--: is(names, types.Names)

	local function add(list, one)
		--: is(list, List(Part))
		--: is(one, Part)
		--: returns()
		for i, each in ipairs(list) do
			if each.name == one.name then
				list[i] = { name = one.name, type = each.type, is_many = true, is_optional = each.is_optional and one.is_optional, from_rule = one.from_rule }
				return
			end
		end
		list[#list + 1] = one
	end
	local function type_of_part(one)
		--: is(one, Part)
		--: returns(Type)
		if one.is_many then return { discriminator = "list", element_type = one.type } end
		return one.type
	end
	-- One field that has a rule's name is itself.
	local function lone(parts)
		--: is(parts, List(Part))
		--: returns(Optional(Part))
		local first = parts[1]
		if #parts == 1 and first and first.from_rule and (first.is_many or not first.is_optional) then return first end
		return nil
	end
	local function record_of(parts)
		--: is(parts, List(Part))
		--: returns(Type)
		local only = lone(parts)
		if only then return type_of_part(only) end
		local fields = {}
		--: is(fields, List(types.Field))
		for _, one in ipairs(parts) do fields[#fields + 1] = { name = one.name, data_type = type_of_part(one), is_required = not one.is_optional } end
		return { discriminator = "record", fields = fields, additional_fields_type = nil }
	end

	-- Where in a row the word is that names the rest of it, and what comes after it.
	local function naming(node)
		--: is(node, Node)
		--: returns(Optional(String), Optional(Number), Optional(List(Node)))
		if node.discriminator ~= "row" then return nil end
		for i, one in ipairs(node.nodes) do
			local word = word_of(one)
			if word then
				local rest = {}
				--: is(rest, List(Node))
				for j = i + 1, #node.nodes do
					local each = node.nodes[j]
					if each then rest[#rest + 1] = each end
				end
				return word, i, rest
			end
		end
		return nil
	end

	-- What stands for one of several: each is itself.
	local function type_of_choice(nodes)
		--: is(nodes, List(Node))
		--: returns(Type)
		local list, texts, seen = {}, {}, {}
		--: is(list, List(Type)); is(texts, List(String)); is(seen, Set(String))
		local is_text, is_open = false, false
		local function put(own)
			--: is(own, Type)
			--: returns()
			if own.discriminator == "either" then for _, one in ipairs(own.types) do put(one) end return end
			if own.discriminator == "text" then
				is_text = true
				local choices = own.choices
				if choices then for _, one in ipairs(choices) do texts[#texts + 1] = one end else is_open = true end
				return
			end
			local shown = types.format_type(own, {}, 9)
			if not seen[shown] then
				seen[shown] = true
				list[#list + 1] = own
			end
		end
		for _, one in ipairs(nodes) do
			local word = word_of(one)
			if word then put({ discriminator = "text", choices = { word } })
			elseif not has_parts(one) and one.discriminator ~= "rule" then put({ discriminator = "text" })
			else put(record_of(parts_of(one))) end
		end
		if is_text then table.insert(list, 1, { discriminator = "text", choices = not is_open and texts or nil }) end
		if #list == 1 then return list[1] or types.anything("") end
		return { discriminator = "either", types = list }
	end

	function parts_of(node)
		--: is(node, Node)
		--: returns(List(Part))
		local list = {}
		--: is(list, List(Part))
		if is_silent(node) then return list end
		if node.discriminator == "rule" then return { { name = grammar.called[node.name] or node.name, type = type_of_rule(node.name), is_many = false, is_optional = false, from_rule = true } }
		elseif node.discriminator == "text" then
			local word = word_of(node)
			if word then list[1] = { name = word, type = YES, is_many = false, is_optional = false, from_rule = false } end
			return list
		elseif node.discriminator == "row" then
			local word, at, rest = naming(node)
			if word and at and rest then
				for i = 1, at - 1 do
					local one = node.nodes[i]
					if one then for _, each in ipairs(parts_of(one)) do add(list, each) end end
				end
				local inner = parts_of({ discriminator = "row", nodes = rest })
				add(list, { name = word, type = #inner == 0 and YES or record_of(inner), is_many = false, is_optional = false, from_rule = false })
				return list
			end
			for _, one in ipairs(node.nodes) do for _, each in ipairs(parts_of(one)) do add(list, each) end end
			return list
		elseif node.discriminator == "again" then
			for _, each in ipairs(parts_of(node.node)) do
				add(list, { name = each.name, type = each.type, is_many = each.is_many or node.most > 1, is_optional = each.is_optional or node.least == 0, from_rule = each.from_rule })
			end
			return list
		elseif node.discriminator == "one of" then
			-- Of several rules without anything else, in a row with others, each keeps its name.
			local are_all, common = are_rules(node.nodes), {}
			--: is(common, List(Part))
			for _, one in ipairs(node.nodes) do
				for _, each in ipairs(parts_of(one)) do
					add(common, { name = each.name, type = each.type, is_many = each.is_many, is_optional = true, from_rule = each.from_rule })
				end
			end
			if are_all then
				for i, one in ipairs(common) do common[i] = { name = one.name, type = one.type, is_many = false, is_optional = true, from_rule = true } end
				return common
			end
			list[1] = { name = nameless, type = type_of_choice(node.nodes), is_many = false, is_optional = false, from_rule = true }
			return list
		end
		list[1] = { name = nameless, type = { discriminator = "text" }, is_many = false, is_optional = false, from_rule = true }
		return list
	end

	local function is_number(node)
		--: is(node, Node)
		--: returns(Boolean)
		local inner = node
		if node.discriminator == "row" then
			for _, one in ipairs(node.nodes) do if not is_number(one) then return false end end
			return true
		end
		local is_many = node.discriminator == "again" and node.most > 1
		if node.discriminator == "again" then inner = node.node else inner = node end
		if inner.discriminator == "rule" then
			local own = rules[inner.name]
			if inner.name == "digit" then return is_many or node.discriminator == "rule" end
			return own ~= nil and is_number(own)
		end
		local set = bytes_of(inner)
		if not set then return false end
		for i in pairs(set) do if i < 48 or i > 57 then return false end end
		return true
	end
	-- "one of" isn't a number by this, as with dates, where 07 isn't 7.
	local kinds = {}
	--: is(kinds, Map(String, OneOf("number", "text", "choice", "parts", "kind")))
	local function kind_of(name)
		--: is(name, String)
		--: returns(OneOf("number", "text", "choice", "parts", "kind"))
		local known = kinds[name]
		if known then return known end
		local body = rules[name]
		local kind = "text"
		--: is(kind, OneOf("number", "text", "choice", "parts", "kind"))
		local is_choice = body ~= nil and body.discriminator == "one of"
		if values[name] then kind = "kind"
		elseif not body or whole[name] then kind = "text"
		elseif is_choice and (are_words(body) or has_parts(body)) then kind = "choice"
		elseif has_parts(body) then kind = "parts"
		elseif is_number(body) then kind = "number" end
		kinds[name] = kind
		return kind
	end

	function type_of_rule(name)
		--: is(name, String)
		--: returns(Type)
		local kind, body, value = kind_of(name), rules[name], values[name]
		if value then return value.type end
		if kind == "text" or not body then return { discriminator = "text" } end
		if kind == "number" then return { discriminator = "number", is_integer = true, min_value = 0 } end
		local called = grammar.called[name] or name
		if not names[called] then
			names[called] = types.anything("")
			names[called] = kind == "choice" and body.discriminator == "one of" and type_of_choice(body.nodes) or record_of(parts_of(body))
		end
		return { discriminator = "named", name = called }
	end

	-- Reading: the same way as the types, with what was found.
	local value_of_rule, value_of_choice
	--: Found = { fields = Map(String, Json), lists = Map(String, List(Json)) }
	local function put(found, many, name, value)
		--: is(found, Found)
		--: is(many, Set(String))
		--: is(name, String)
		--: is(value, Json)
		--: returns()
		if not many[name] then found.fields[name] = value return end
		local list = found.lists[name] or {}
		list[#list + 1] = value
		if #list == 1 then found.lists[name], found.fields[name] = list, { discriminator = "list", items = list } end
	end
	--: Shape = { only = Optional(Part), many = Set(String), nodes = List(Node) }
	local shapes = {}
	--: is(shapes, Map(Node, Shape))
	local function shape_of(node)
		--: is(node, Node)
		--: returns(Shape)
		local known = shapes[node]
		if known then return known end
		local parts, many = parts_of(node), {}
		--: is(many, Set(String))
		for _, one in ipairs(parts) do if one.is_many then many[one.name] = true end end
		local made = { only = lone(parts), many = many, nodes = {} }
		--: is(made, Shape)
		shapes[node] = made
		return made
	end
	-- The node for what comes after a word, one for each row, so that its shape is only made once.
	local rests = {}
	--: is(rests, Map(Node, Node))
	local function rest_of(node, nodes)
		--: is(node, Node)
		--: is(nodes, List(Node))
		--: returns(Node)
		local known = rests[node]
		if known then return known end
		local made = { discriminator = "row", nodes = nodes }
		--: is(made, Node)
		rests[node] = made
		return made
	end

	local collect
	local function value_of(node, trees, text)
		--: is(node, Node)
		--: is(trees, Tree)
		--: is(text, String)
		--: returns(Json)
		local shape = shape_of(node)
		local found = { fields = {}, lists = {} }
		--: is(found, Found)
		collect(node, trees, text, found, shape.many)
		local only = shape.only
		if only then
			local value = found.fields[only.name]
			if value ~= nil then return value end
			if only.is_many then return { discriminator = "list", items = {} } end
			return { discriminator = "null" }
		end
		return { discriminator = "object", fields = found.fields }
	end

	function collect(node, tree, text, found, many)
		--: is(node, Node)
		--: is(tree, Tree)
		--: is(text, String)
		--: is(found, Found)
		--: is(many, Set(String))
		--: returns()
		if is_silent(node) then return end
		if node.discriminator == "rule" then put(found, many, grammar.called[node.name] or node.name, value_of_rule(node.name, tree, text))
		elseif node.discriminator == "text" then
			local word = word_of(node)
			if word then put(found, many, word, true) end
		elseif node.discriminator == "row" then
			local word, at, rest = naming(node)
			for i, one in ipairs(node.nodes) do
				local own = tree.inner[i]
				if word and at and rest and i == at then
					local inner = {}
					--: is(inner, List(Tree))
					for j = at + 1, #node.nodes do inner[#inner + 1] = tree.inner[j] end
					local following = rest_of(node, rest)
					put(found, many, word, #parts_of(following) == 0 or value_of(following, { from = tree.from, to = tree.to, index = 1, inner = inner }, text))
					return
				end
				if own then collect(one, own, text, found, many) end
			end
		elseif node.discriminator == "again" then
			if #tree.inner == 0 and tree.to > tree.from then return put(found, many, nameless, text:sub(tree.from, tree.to - 1)) end
			for _, each in ipairs(tree.inner) do collect(node.node, each, text, found, many) end
		elseif node.discriminator == "one of" then
			local one, own = node.nodes[tree.index], tree.inner[1]
			if are_rules(node.nodes) and one and own then return collect(one, own, text, found, many) end
			put(found, many, nameless, value_of_choice(node.nodes, tree, text))
		else put(found, many, nameless, text:sub(tree.from, tree.to - 1)) end
	end

	function value_of_choice(nodes, tree, text)
		--: is(nodes, List(Node))
		--: is(tree, Tree)
		--: is(text, String)
		--: returns(Json)
		local one, own = nodes[tree.index], tree.inner[1]
		if not one or not own then return text:sub(tree.from, tree.to - 1) end
		local word = word_of(one)
		if word then return word end
		if not has_parts(one) and one.discriminator ~= "rule" then return text:sub(own.from, own.to - 1) end
		return value_of(one, own, text)
	end

	function value_of_rule(name, tree, text)
		--: is(name, String)
		--: is(tree, Tree)
		--: is(text, String)
		--: returns(Json)
		local kind, body, value = kind_of(name), rules[name], values[name]
		local own = text:sub(tree.from, tree.to - 1)
		if value then return value.read(own) end
		if kind == "number" then return tonumber(own) or own end
		local inner = tree.inner[1]
		if kind == "text" or not body or not inner then return own end
		if kind == "choice" and body.discriminator == "one of" then return value_of_choice(body.nodes, inner, text) end
		return value_of(body, inner, text)
	end

	local function read(name, text)
		--: is(name, String)
		--: is(text, String)
		--: returns(Optional(Json), Optional(Number))
		local key = name:lower()
		local result = nil
		--: is(result, Optional(Tree))
		furthest = 1
		matcher_of(rule(key))(text, 1, function(to, tree)
			--: is(to, Number)
			--: is(tree, Tree)
			if to > furthest then furthest = to end
			if to ~= #text + 1 then return false end
			result = tree
			return true
		end)
		local found = result
		if not found then return nil, furthest end
		return value_of_rule(key, found, text), nil
	end

	-- Writing: a cursor over the fields of a record; each is used up as it is written.
	--: Cursor = { fields = Map(String, Json), used = Map(String, Number), left = Number }
	local write_rule, write_choice, put_out

	local function fits(node, text)
		--: is(node, Node)
		--: is(text, String)
		--: returns(Boolean)
		return matcher_of(node)(text, 1, function(to)
			--: is(to, Number)
			return to == #text + 1
		end)
	end
	local function cursor_of(node, value)
		--: is(node, Node)
		--: is(value, Json)
		--: returns(Optional(Cursor))
		local shape = shape_of(node)
		local only = shape.only
		local fields = only and { [only.name] = value } or schema.fields(value)
		--: is(fields, Optional(Map(String, Json)))
		if not fields then return nil end
		local used, left = {}, 0
		--: is(used, Map(String, Number))
		for name, one in pairs(fields) do
			local items = shape.many[name] and schema.items(one)
			left = left + (items and #items or one == false and 0 or 1)
		end
		return { fields = fields, used = used, left = left }
	end
	local function next_of(cursor, many, name)
		--: is(cursor, Cursor)
		--: is(many, Set(String))
		--: is(name, String)
		--: returns(Optional(Json))
		local value, n = cursor.fields[name], (cursor.used[name] or 0) + 1
		if value == nil or value == false then return nil end
		local items = many[name] and schema.items(value)
		local own = nil
		--: is(own, Optional(Json))
		if items then own = items[n] elseif n == 1 then own = value end
		if own ~= nil then
			cursor.used[name] = n
			cursor.left = cursor.left - 1
		end
		return own
	end
	local function copy(cursor)
		--: is(cursor, Cursor)
		--: returns(Cursor)
		local used = {}
		--: is(used, Map(String, Number))
		for name, n in pairs(cursor.used) do used[name] = n end
		return { fields = cursor.fields, used = used, left = cursor.left }
	end

	local function write_value(node, value)
		--: is(node, Node)
		--: is(value, Json)
		--: returns(Optional(String))
		local cursor = cursor_of(node, value)
		if not cursor then return nil end
		local text, after = put_out(node, cursor, shape_of(node).many)
		if not text or not after or after.left > 0 then return nil end
		return text
	end

	-- The text, and the cursor after it.
	function put_out(node, cursor, many)
		--: is(node, Node)
		--: is(cursor, Cursor)
		--: is(many, Set(String))
		--: returns(Optional(String), Optional(Cursor))
		if is_silent(node) then
			if node.discriminator == "text" then return node.text, cursor end
			if node.discriminator == "rule" then
				local body = rules[node.name]
				return node.name == "crlf" and "\r\n" or node.name == "dquote" and '"' or body and body.discriminator == "text" and body.text or " ", cursor
			end
			if node.discriminator == "again" then
				if node.least == 0 then return "", cursor end
				local one = put_out(node.node, cursor, many)
				return one and one:rep(node.least), cursor
			end
			if node.discriminator == "row" then
				local parts = {}
				--: is(parts, List(String))
				for i, one in ipairs(node.nodes) do parts[i] = put_out(one, cursor, many) or "" end
				return table.concat(parts), cursor
			end
			local first = node.discriminator == "one of" and node.nodes[1]
			if first then return put_out(first, cursor, many) end
			return nil, nil
		end
		if node.discriminator == "rule" then
			local after = copy(cursor)
			local value = next_of(after, many, grammar.called[node.name] or node.name)
			if value == nil then return nil, nil end
			return write_rule(node.name, value), after
		elseif node.discriminator == "text" then
			local word = word_of(node)
			if not word then return node.text, cursor end
			local after = copy(cursor)
			if next_of(after, many, word) == nil then return nil, nil end
			return node.text, after
		elseif node.discriminator == "row" then
			local word, at, rest = naming(node)
			local parts, now = {}, cursor
			--: is(parts, List(String))
			for i, one in ipairs(node.nodes) do
				if word and at and rest and i == at and one.discriminator == "text" then
					local after = copy(now)
					local value = next_of(after, many, word)
					if value == nil then return nil, nil end
					local following = rest_of(node, rest)
					local text = nil
					--: is(text, Optional(String))
					if #parts_of(following) == 0 then text = put_out(following, { fields = {}, used = {}, left = 0 }, {}) else text = write_value(following, value) end
					if not text then return nil, nil end
					parts[#parts + 1] = one.text .. text
					return table.concat(parts), after
				end
				local text, after = put_out(one, now, many)
				if not text or not after then return nil, nil end
				parts[#parts + 1], now = text, after
			end
			return table.concat(parts), now
		elseif node.discriminator == "again" then
			local parts, now, count = {}, cursor, 0
			--: is(parts, List(String))
			while count < node.most do
				local text, after = put_out(node.node, now, many)
				-- What takes nothing is only there if it has to be.
				if not text or not after or after.left == now.left then break end
				parts[#parts + 1], now, count = text, after, count + 1
			end
			while count < node.least do
				local text, after = put_out(node.node, now, many)
				if not text or not after then return nil, nil end
				parts[#parts + 1], now, count = text, after, count + 1
			end
			return table.concat(parts), now
		elseif node.discriminator == "one of" then
			if are_rules(node.nodes) then
				for _, one in ipairs(node.nodes) do
					local text, after = put_out(one, cursor, many)
					if text and after then return text, after end
				end
				return nil, nil
			end
			local after = copy(cursor)
			local value = next_of(after, many, nameless)
			if value == nil then return nil, nil end
			return write_choice(node.nodes, value), after
		end
		local after = copy(cursor)
		local value = next_of(after, many, nameless)
		if type(value) ~= "string" or not fits(node, value) then return nil, nil end
		return value, after
	end

	function write_choice(nodes, value)
		--: is(nodes, List(Node))
		--: is(value, Json)
		--: returns(Optional(String))
		for _, one in ipairs(nodes) do
			local word = word_of(one)
			local text = nil
			--: is(text, Optional(String))
			if word then text = type(value) == "string" and value:lower() == word:lower() and word or nil
			elseif not has_parts(one) and one.discriminator ~= "rule" then
				local own = type(value) == "number" and json.serialize_number(value) or value
				text = type(own) == "string" and fits(one, own) and own or nil
			else text = write_value(one, value) end
			if text then return text end
		end
		return nil
	end

	-- For each rule the values that it's being written for right now. Asked for the same value again inside of that, it could go on forever: search-key
	-- can be a "(" search-key ")".
	local under_way = {}
	--: is(under_way, Map(String, Set(Json)))
	local write_once
	function write_rule(name, value)
		--: is(name, String)
		--: is(value, Json)
		--: returns(Optional(String))
		if not under_way[name] then under_way[name] = {} end
		local own = under_way[name]
		if own[value] then return nil end
		own[value] = true
		local text = write_once(name, value)
		own[value] = nil
		return text
	end
	function write_once(name, value)
		--: is(name, String)
		--: is(value, Json)
		--: returns(Optional(String))
		local kind, body, known = kind_of(name), rules[name], values[name]
		if known then return known.write(value) end
		if not body then return nil end
		if kind == "text" or kind == "number" then
			local own = type(value) == "number" and json.serialize_number(value) or value
			if type(own) == "string" and fits(body, own) then return own end
			return nil
		end
		if kind == "choice" and body.discriminator == "one of" then return write_choice(body.nodes, value) end
		return write_value(body, value)
	end

	local function write(name, value)
		--: is(name, String)
		--: is(value, Json)
		--: returns(Optional(String), Optional(String))
		local text = write_rule(name:lower(), value)
		if not text then return nil, name .. " has no way to say this" end
		return text, nil
	end

	local function arguments(name)
		--: is(name, String)
		--: returns(Optional(Arguments))
		local body = rules[name:lower()]
		if not body then return nil end
		local word = word_of(body)
		if word then return { word = word, fields = {}, only = nil } end
		local called, _, rest = naming(body)
		if not called or not rest then return nil end
		local parts = parts_of(rest_of(body, rest))
		local fields, only = {}, lone(parts)
		--: is(fields, List(types.Field))
		for _, one in ipairs(parts) do fields[#fields + 1] = { name = one.name, data_type = type_of_part(one), is_required = not one.is_optional } end
		return { word = called, fields = fields, only = only and only.name }
	end

	return { read = read, write = write, arguments = arguments, names = names, type = function(name)
		--: is(name, String)
		return type_of_rule(name:lower())
	end }
end

return M
