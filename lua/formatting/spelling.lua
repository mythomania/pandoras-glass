-- The texts that can be written in more than one way and are the same program: which there are, and the edits that write each as a style has it.
--
--   spelling.CHOICES: what a style is asked, with the answers that there are. lua/annotated_lua/places.lua looks for a way to write something that none of these is about, in all short programs
--   spelling.looks(style) -> what formatting.layout needs of these
--   spelling.compile(style, grammar) -> respell(program) -> edits. What comes out may be respelled further, until there are no more edits. Only tokens change; layout.lua sets the gaps in order after that
local edits = require("text.source_edits")
local layout = require("formatting.layout")
local programs = require("formatting.program")
local styles = require("formatting.style")

local M = {}

M.CHOICES = {
	["and"] = { "and", "&&", "keep" },
	["or"] = { "or", "||", "keep" },
	["not"] = { "not", "!", "keep" },
	unequal = { "~=", "!=", "keep" },
	-- LuaJIT takes `+==` for `+=`.
	["compound assignment"] = { "=", "keep" },
	-- "needed": only where a statement that begins with "(" would go on with the one before
	semicolons = { "needed", "always", "keep" },
	-- "on one line": between two statements of one line, and nowhere else
	["annotation semicolons"] = { "needed", "always", "on one line", "keep" },
	["table separators"] = { ",", ";", "keep" },
	["last separator"] = { "none", "always", "on lines", "keep" },
	-- "double" and "single": unless that quote is in the string
	strings = { "double", "single", "keep" },
	-- of `[[a]]`. "for escapes": only where quotes would need a backslash, or the text has several lines
	["long strings"] = { "for escapes", "keep" },
	-- "upper digits": of hexadecimal numbers, and all else lower, but for LL
	numbers = { "lower", "upper digits", "keep" },
	-- of `f("a")` and `f({})`
	["sole argument"] = { "parentheses", "bare", "keep" },
	-- `a.b` and `{ b = 1 }`, or `a["b"]` and `{ ["b"] = 1 }`
	keys = { "names", "brackets", "keep" },
	-- "arrow": where the body is one value, and nothing after the function would become a part of it
	["short functions"] = { "arrow", "function", "keep" },
	["lone parameter"] = { "bare", "bars", "keep" },
	["no parameters"] = { "||", "| |", "keep" },
	["ends of comments"] = { "trimmed", "keep" },
	["byte order mark"] = { "none", "keep" },
	["line end"] = { "line feed", "carriage return and line feed" },
	indentation = { "tab", "1 space", "2 spaces", "3 spaces", "4 spaces", "8 spaces" },
	["annotation indentation"] = { "tab", "1 space", "2 spaces", "3 spaces", "4 spaces", "8 spaces" },
	["tab width"] = { "2", "3", "4", "8" },
}
--: is(M.CHOICES, Map(String, List(String)))

local NOWHERE = { inside = "", after = "", before = "" } --: is(NOWHERE, styles.Place)
local function answer(style, choice)
	--: is(style, styles.Style); is(choice, String)
	local first = styles.cases(styles.said(style, choice, NOWHERE, styles.new_ties()))[1]
	return first and first.answer or "keep"
end
--: is_function(answer, { styles.Style, String }, { String })

function M.looks(style)
	--: is(style, styles.Style)
	local function step(choice)
		--: is(choice, String)
		local text = answer(style, choice)
		return text == "tab" and "\t" or (" "):rep(tonumber(text:match("^%d+")) or 0)
	end
	--: is_function(step, { String }, { String })
	return {
		unit = step("indentation"), annotation_unit = step("annotation indentation"), tab_width = tonumber(answer(style, "tab width")) or 4,
		line_end = answer(style, "line end") == "line feed" and "\n" or "\r\n", separator = answer(style, "last separator"), mark = answer(style, "table separators") == ";" and ";" or ",", parts_notes = answer(style, "annotation semicolons") == "on one line",
	}
end
--: is_function(M.looks, { styles.Style }, { layout.Looks })

local function lower_number(text, has_upper_digits)
	--: is(text, String); is(has_upper_digits, Boolean)
	text = text:lower()
	if not has_upper_digits then return text end
	local digits, rest = text:match("^0x([%x_.]*)(.*)$")
	local marks = rest or text:match("[ul]*$") or ""
	local shown = marks:find("^[ul]+$") and marks:upper() or marks
	if digits then return "0x" .. digits:upper() .. shown end
	return text:sub(1, #text - #marks) .. shown
end
--: is_function(lower_number, { String, Boolean }, { String })

-- The same string between other quotes, or nil if it has that quote in it.
local function requoted(text, quote)
	--: is(text, String); is(quote, String)
	local old, inner = text:sub(1, 1), text:sub(2, -2)
	if old == quote or inner:find(quote, 1, true) then return nil end
	inner = inner:gsub("\\(.)", function(letter) return letter == old and letter or "\\" .. letter end)
	return quote .. inner .. quote
end
--: is_function(requoted, { String, String }, { Optional(String) })

function M.compile(style, grammar)
	--: is(style, styles.Style); is(grammar, programs.Grammar)
	local token_of, kind_of, field_of = programs.numbers(grammar), {}, {} --: is(kind_of, Map(String, Number)); is(field_of, Map(String, Number))
	for number, name in ipairs(grammar.node_kinds) do kind_of[name] = number end
	for number, name in ipairs(grammar.fields) do field_of[name] = #grammar.tokens + number end
	local function number_of(name) return token_of[name] or 0 end
	--: is_function(number_of, { String }, { Number })
	local function node_of(name) return kind_of[name] or 0 end
	--: is_function(node_of, { String }, { Number })
	local function field(name) return field_of[name] or 0 end
	--: is_function(field, { String }, { Number })
	local WHITESPACE, MARKER, COMMENT, LONG_COMMENT = number_of("whitespace"), number_of("annotation_line"), number_of("comment"), number_of("long_comment")
	local OPENED, CLOSED, END = number_of("annotation"), number_of("annotation_end"), number_of("end_of_source")
	local STRING, LONG_STRING, NUMBER, MARK = number_of("string"), number_of("long_string"), number_of("number"), number_of("byte_order_mark")
	local OPEN, CLOSE, OPEN_BRACKET, CLOSE_BRACKET = number_of("("), number_of(")"), number_of("["), number_of("]")
	local COMMA, SEMICOLON, PERIOD, SAFE, BAR, BARS, ARROW, DO = number_of(","), number_of(";"), number_of("."), number_of("?."), number_of("|"), number_of("||"), number_of("->"), number_of("do")
	local EQUAL, UNEQUAL, RETURNS = number_of("=="), number_of("~="), number_of("return")
	local CALL, METHOD_CALL, INDEX, ITEM, TABLE, TEXT = node_of("Call"), node_of("MethodCall"), node_of("Index"), node_of("Item"), node_of("Table"), node_of("String")
	local FUNCTION, RETURN, ANNOTATION, DECLARATION, COMPOUND = node_of("Function"), node_of("Return"), node_of("Annotation"), node_of("FunctionDecl"), node_of("CompoundAssign")
	local BINARY, UNARY, TERNARY = node_of("Binary"), node_of("Unary"), node_of("Ternary")
	local ARGS, KEY, VALUES, PARAMS, BODY, FUNC, RIGHT, NO = field("args"), field("key"), field("values"), field("params"), field("body"), field("func"), field("right"), field("no")
	local IS_BLOCK = { [BODY] = true, [field("orelse")] = true, [field("statements")] = true } --: is(IS_BLOCK, Set(Number))
	-- What a "(" after it would call.
	local IS_CALLED = { [CALL] = true, [METHOD_CALL] = true, [INDEX] = true, [node_of("Name")] = true, [node_of("Paren")] = true } --: is(IS_CALLED, Set(Number))

	local wants = {
		semicolons = answer(style, "semicolons"), noted_semicolons = answer(style, "annotation semicolons"), separators = answer(style, "table separators"), sole = answer(style, "sole argument"), keys = answer(style, "keys"),
		functions = answer(style, "short functions"), lone = answer(style, "lone parameter"), empty = answer(style, "no parameters"), numbers = answer(style, "numbers"),
		compound = answer(style, "compound assignment"), comments = answer(style, "ends of comments"), mark = answer(style, "byte order mark"), line_end = answer(style, "line end"),
	}
	local strings, is_short = answer(style, "strings"), answer(style, "long strings") == "for escapes"
	local quote = strings == "double" and '"' or strings == "single" and "'" or nil
	-- Tokens that only have another text.
	local other = {} --: is(other, Map(Number, String))
	for choice, both in pairs({ ["and"] = { "and", "&&" }, ["or"] = { "or", "||" }, ["not"] = { "not", "!" }, unequal = { "~=", "!=" } }) do
		local wanted = answer(style, choice)
		for _, name in ipairs(both) do
			if wanted ~= "keep" and name ~= wanted then other[number_of(name)] = " " .. wanted .. " " end
		end
	end

	return function(program)
		--: is(program, programs.Program)
		local source, kinds, ends, node_kind, node_from, node_to, node_parent, node_field = program.source, program.kinds, program.ends, program.node_kind, program.node_from, program.node_to, program.node_parent, program.node_field
		-- Of the tokens but white space, counted anew: what is put before and after it, and instead of it. A token goes by becoming a space, so that its neighbors don't become one.
		local ahead, said, behind, token = {}, {}, {}, {} --: is(ahead, Map(Number, String)); is(said, Map(Number, String)); is(behind, Map(Number, String)); is(token, List(Number))
		local count, changed = 0, false
		-- What is put around something goes around what was put around a part of it.
		local function before(i, text)
			--: is(i, Number); is(text, String)
			ahead[i], changed = text .. (ahead[i] or ""), true
		end
		local function after(i, text)
			--: is(i, Number); is(text, String)
			behind[i], changed = (behind[i] or "") .. text, true
		end
		local function instead(i, text)
			--: is(i, Number); is(text, String)
			said[i], changed = text, true
		end
		local function kind_at(i) return kinds[token[i] or 0] or 0 end
		--: is_function(kind_at, { Number }, { Number })
		local function text_at(i)
			local t = token[i] or 0
			return source:sub((ends[t - 1] or 0) + 1, ends[t] or 0)
		end
		--: is_function(text_at, { Number }, { String })

		local open, element, first, last, held, only = {}, {}, {}, {}, {}, {}
		--: is(open, List(Number)); is(element, List(Number)); is(first, List(Number)); is(last, List(Number)); is(held, List(Number)); is(only, List(Number))
		local depth, next_node, nodes = 0, 1, #node_kind
		-- Of the last token that isn't a comment; and of those, the last one that ends something that can be called, or a statement.
		local last_code, called_end, statement_end = 0, 0, 0
		-- How semicolons are here, in or outside of annotations, and how many of these are open.
		local semicolons, noted = wants.semicolons, 0

		-- Whether something after a function would be read as a part of its value, if that weren't closed by "end".
		local function is_last(node)
			--: is(node, Number)
			while true do
				local above, own = node_parent[node] or 0, node_field[node] or 0
				local kind = node_kind[above] or 0
				if kind == BINARY and own == RIGHT or kind == UNARY or kind == TERNARY and own == NO then node = above
				else return kind ~= BINARY and kind ~= TERNARY end
			end
		end
		--: is_function(is_last, { Number }, { Boolean })

		-- Whether nothing but a semicolon is between the end of the body and the "end" at `to`. An arrow function has no place for one.
		local function ends_at(body, to)
			--: is(body, Number); is(to, Number)
			return last[body] == to - 1 or last[body] == to - 2 and kind_at(to - 1) == SEMICOLON
		end
		local function without_end(body, to)
			--: is(body, Number); is(to, Number)
			local final = last[body] or 0
			if final == to - 2 then instead(to - 1, " ") end
			-- The one that this round has put there.
			local put = behind[final]
			if put then behind[final] = put:gsub(";$", "") end
			instead(to, " ")
		end
		local function close_function(node)
			--: is(node, Number)
			local from, to = first[node] or 0, last[node] or 0
			local own, body = kind_at(from), only[node] or 0
			local is_value = held[node] == 1 and node_kind[body] == RETURN and held[body] == 1
			local arrow = from
			if own == OPEN or node_field[node] == FUNC then return end
			local is_arrow = own == BAR or own == BARS or kind_at(from + 1) == ARROW
			if is_arrow then
				while kind_at(arrow) ~= ARROW do arrow = arrow + 1 end
				local has_do = kind_at(arrow + 1) == DO
				local return_at = first[body] or 0
				if wants.functions == "arrow" and has_do and is_value and is_last(node) and return_at == arrow + 2 and ends_at(body, to) then
					instead(arrow + 1, " ")
					instead(return_at, " ")
					without_end(body, to)
				elseif wants.functions == "function" or wants.functions == "arrow" and has_do then
					if own == BARS then
						instead(from, " function()")
					elseif own == BAR then
						instead(from, " function(")
						local bar = arrow - 1
						while kind_at(bar) ~= BAR do bar = bar - 1 end
						instead(bar, ")")
					else
						before(from, " function(")
						after(from, ")")
					end
					instead(arrow, " ")
					if has_do then
						instead(arrow + 1, " ")
					else
						before(first[body] or 0, " return ")
						after(to, " end ")
					end
				elseif wants.lone == "bare" and own == BAR and arrow == from + 3 and kind_at(from + 1) ~= number_of("...") then
					instead(from, " ")
					instead(from + 2, " ")
				elseif wants.lone == "bars" and own ~= BAR and own ~= BARS then
					before(from, " |")
					after(from, "|")
				elseif wants.empty == "||" and own == BAR and arrow == from + 2 then
					instead(from, " ||")
					instead(from + 1, " ")
				elseif wants.empty == "| |" and own == BARS then
					instead(from, " | |")
				end
			elseif wants.functions == "arrow" and is_value and is_last(node) then
				local return_at = first[body] or 0
				if kind_at(return_at - 1) == CLOSE and kind_at(from + 1) == OPEN and ends_at(body, to) then
					instead(from, " ")
					instead(from + 1, " |")
					instead(return_at - 1, "| ->")
					instead(return_at, " ")
					without_end(body, to)
				end
			end
		end
		--: is_function(close_function, { Number }, {})

		-- The token that comes now is behind the node.
		local function pop(kind)
			--: is(kind, Number)
			local node = open[depth] or 0
			last[node] = count
			depth = depth - 1
			local own, own_field = node_kind[node] or 0, node_field[node] or 0
			if IS_CALLED[own] then called_end = last_code end
			if IS_BLOCK[own_field] then
				statement_end = last_code
				-- `x -> y` returns y without saying so, and nothing can end that.
				local is_unsaid = own == RETURN and kind_at(first[node] or 0) ~= RETURNS
				if semicolons == "always" and own ~= ANNOTATION and not is_unsaid and kind ~= SEMICOLON then after(last_code, ";") end
			elseif own_field == ARGS and held[node_parent[node] or 0] == -1 then
				after(count, ")")
			end
			if own == FUNCTION then close_function(node) end
		end
		--: is_function(pop, { Number }, {})

		for t = 1, #kinds do
			local kind = kinds[t] or 0
			if kind ~= WHITESPACE and kind ~= MARKER then
				local from = (ends[t - 1] or 0) + 1
				if kind == CLOSED then
					while node_kind[open[depth] or 0] ~= ANNOTATION do pop(kind) end
				else
					while depth > 1 and (node_to[open[depth] or 0] or 0) < from do pop(kind) end
				end
				count = count + 1
				local i = count
				token[i] = t
				local is_comment = kind == COMMENT or kind == LONG_COMMENT
				if not is_comment and kind ~= CLOSED and kind ~= END then
					while next_node <= nodes and (node_from[next_node] == from or next_node == 1) do
						local node = next_node
						next_node = next_node + 1
						local parent, own_field = node_parent[node] or 0, node_field[node] or 0
						local above = node_kind[parent] or 0
						if own_field == ARGS and element[depth] ~= OPEN and element[depth] ~= COMMA then
							if wants.sole == "parentheses" then
								-- -1: it has got parentheses. A "(" that begins a line could begin a statement, too, so it's put behind what is called.
								held[parent] = -1
								after(last_code, "(")
							end
						elseif above == FUNCTION and own_field == BODY or above == RETURN and own_field == VALUES or own_field == ARGS then
							held[parent], only[parent] = (held[parent] or 0) + 1, node
						end
						if depth > 0 then element[depth] = own_field end
						depth = depth + 1
						open[depth], element[depth], first[node], held[node], only[node] = node, 0, i, 0, 0
					end
				end
				local node = open[depth] or 0
				local holder, left = node_kind[node] or 0, element[depth] or 0
				if is_comment then
					if kind == COMMENT and wants.comments == "trimmed" and source:find("^[ \t\v\f\r]", ends[t]) then instead(i, (text_at(i):gsub("%s+$", ""))) end
				elseif kind == STRING then
					if quote then
						local text = requoted(text_at(i), quote)
						if text then instead(i, text) end
					end
				elseif kind == LONG_STRING and is_short then
					local inner = text_at(i):match("^%[=*%[(.*)%]=*%]$")
					if inner and not inner:find("[%c\\]") and not inner:find(quote or '"', 1, true) then instead(i, " " .. (quote or '"') .. inner .. (quote or '"')) end
				elseif kind == NUMBER then
					if wants.numbers ~= "keep" then
						local text = text_at(i)
						local wanted = lower_number(text, wants.numbers == "upper digits")
						if wanted ~= text then instead(i, wanted) end
					end
				elseif kind == MARK then
					if wants.mark == "none" then instead(i, "") end
				elseif kind == SEMICOLON and holder == TABLE then
					if wants.separators == "," then instead(i, ",") end
				elseif kind == COMMA and holder == TABLE then
					if wants.separators == ";" then instead(i, ";") end
				elseif kind == SEMICOLON then
					if semicolons == "always" then
						if statement_end ~= last_code or statement_end == 0 or last_code ~= i - 1 then instead(i, " ") end
					elseif semicolons == "needed" then
						local following = t + 1
						while kinds[following] == WHITESPACE or kinds[following] == MARKER or kinds[following] == COMMENT or kinds[following] == LONG_COMMENT do following = following + 1 end
						if kinds[following] ~= OPEN or called_end ~= last_code or statement_end ~= last_code then instead(i, " ") end
					end
				elseif other[kind] and not (kind == BARS and holder == FUNCTION) and not (kind == UNEQUAL and holder == COMPOUND) then
					instead(i, other[kind] or "")
				elseif kind == EQUAL and holder == COMPOUND then
					if wants.compound == "=" then instead(i, "=") end
				elseif kind == CLOSE and wants.sole == "bare" and left == ARGS and held[node] == 1 then
					local own = only[node] or 0
					if (node_kind[own] == TEXT or node_kind[own] == TABLE) and last[own] == i - 1 and kind_at((first[own] or 0) - 1) == OPEN then
						instead((first[own] or 0) - 1, " ")
						instead(i, " ")
					end
				elseif kind == CLOSE_BRACKET and wants.keys == "names" and (holder == INDEX or holder == ITEM) and kind_at(i - 1) == STRING and kind_at(i - 2) == OPEN_BRACKET then
					local name = text_at(i - 1):match("^.([%a_\128-\255][%w_\128-\255]*).$")
					if name and not grammar.keywords[name] then
						instead(i - 2, holder == INDEX and kind_at(i - 3) ~= SAFE and "." or " ")
						instead(i - 1, name)
						instead(i, " ")
					end
				elseif holder == TEXT and wants.keys == "brackets" and kind ~= LONG_STRING and node_field[node] == KEY then
					local above = node_parent[node] or 0
					local outer = above
					while node_kind[outer] == INDEX do outer = node_parent[outer] or 0 end
					if node_kind[above] == ITEM or node_kind[outer] ~= DECLARATION or node_field[above] == FUNC then
						instead(i, '["' .. text_at(i) .. '"]')
						if kind_at(i - 1) == PERIOD then instead(i - 1, " ") end
					end
				end
				if (kind == LONG_STRING or kind == LONG_COMMENT or kind == STRING) and source:find("[\r\n]", from) then
					local text = said[i] or text_at(i)
					local plain = text:gsub("\r\n", "\n"):gsub("\n\r", "\n"):gsub("\r", "\n")
					if wants.line_end ~= "line feed" then plain = plain:gsub("\n", "\r\n") end
					if plain ~= text then instead(i, plain) end
				end
				element[depth] = is_comment and left or kind
				if kind == OPENED then
					noted, semicolons = noted + 1, wants.noted_semicolons
				elseif kind == CLOSED then
					pop(kind)
					noted = noted - 1
					if noted == 0 then semicolons = wants.semicolons end
				end
				if not is_comment then last_code = i end
			end
		end
		local out = {} --: is(out, List(edits.Edit))
		if not changed then return out end
		for i = 1, count do
			local text = said[i]
			if text or ahead[i] or behind[i] then
				local t = token[i] or 0
				out[#out + 1] = { from_byte = ends[t - 1] or 0, to_byte = ends[t] or 0, replacement = (ahead[i] or "") .. (text or text_at(i)) .. (behind[i] or "") }
			end
		end
		return out
	end
end
--: is_function(M.compile, { styles.Style, programs.Grammar }, { Function({ programs.Program }, { List(edits.Edit) }) })

return M
