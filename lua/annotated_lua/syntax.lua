-- Lua source to a syntax tree, as LuaJIT 2.1 (commit b82d612f, relver 1795877850) reads it, with `--:` annotations.
--
-- parse(source) returns a Chunk, or nil and an error of the form in source_file.lua, without its file. Its place is what
-- the message says is still open. Positions are bytes, counted from 1; ranges include both ends.
-- required(source) returns what the source requires, from its tokens alone: see there.
-- read_pattern(source) reads a pattern, which is the language with holes: see there.
--
-- Nodes have `type`, `from`, `to` and the fields below; "?" marks a field that may be absent, "[]" a list.
-- children[type] names the fields that hold nodes or lists of nodes, in source order. Nothing is desugared, except
-- that an operator with two spellings has one `op` and a bare name used as a key is a String.
-- written[type] names its other fields, but `type`, `from` and `to`, where it has any.
-- spelled[field]: such a field only says how the same thing is written.
--
--   Chunk { body, kinds, ends }
-- Statements:
--   Local { names = Id[], values[], const }     LocalFunction { name = Id, func, const }
--   FunctionDecl { target, method, func }       method: written `a:b`, so func has a `self` that is not in params
--   Assign { targets[], values[] }              CompoundAssign { target, op, value }
--   CallStatement { call }                      Do { body }
--   While { test, body }                        Repeat { body, test }      test is in the scope of body
--   If { clauses = Clause { test, body }[], orelse? }
--   NumericFor { var = Id, start, limit, step?, body }                     GenericFor { vars = Id[], values[], body }
--   Return { values[] }   Break   Continue   Goto { label = Id }   Label { name = Id }
--   Annotation { level, statements[] }
-- Expressions:
--   Nil   True   False   Vararg   Name { name }   String { value }
--   Number { value, suffix? }                   suffix: "LL", "ULL" or "i"; value is the double nearest to the digits
--   Function { params = Id[], vararg, body, arrow }                        `x -> e` has the body { Return { e } }
--   Table { items = Item { key?, value, named? }[] }        a positional item has no key
--   Binary { op, left, right }   Unary { op, operand }   Ternary { test, yes, no }   Paren { expr }
--   Index { object, key, named, safe }          Call { callee, args[], safe }
--   MethodCall { object, method = String, args[], safe, safe_method }
--   Chain { expr }                              around a run of suffixes in which one is safe
-- An Id is a name that is not an expression. `body` and `orelse` are lists of statements that have their own scope.
-- `named`: the key is written as a bare name (`a.b`, `{ b = 1 }`), and its range is that name.
-- `safe`: written after `?.`. When what stands before it is nil, the whole Chain is nil; if the Chain is the target
-- of an assignment, the statement does nothing. `safe_method`: the same for `a:b?.()` and the method.
-- The func of a LocalFunction and a FunctionDecl starts at its "(". Statements do not include a ";" after them.
--
-- Annotations: a comment that starts with `--:` holds statements, and `--:` comments on consecutive lines hold one
-- stream of them. An Annotation stands among the statements of the block it is written in. Its `statements` belong to
-- that block's scope, as if they stood there themselves; its level is 1 more than that of the code around it, which
-- is 0 outside annotations. It reaches from its first marker to the end of its last line.
-- Code is read as if annotations of higher levels than its own were plain comments: a rule that LuaJIT enforces is
-- applied to a statement with regard to the code of its own level and lower ones. The limits on locals and upvalues
-- hold for level 0 only, and annotations have no line number directives.
--
-- Tokens: token i has the kind kind_names[kinds[i]] and is the bytes ends[i - 1] + 1 to ends[i]; ends[0] is 0. Tokens
-- follow each other without gaps and cover the source. An annotation is the tokens from "annotation" to the matching
-- "annotation_end", which is empty; "annotation_line" is a `--:` that continues one on another line. A string or
-- long comment in an annotation that goes on over several lines includes their markers, and its value does not.

local byte, find, gsub, lower = string.byte, string.find, string.gsub, string.lower
local match, sub, char, concat = string.match, string.sub, string.char, table.concat
local error, pcall, tonumber, type = error, pcall, tonumber, type

local children = {
	Chunk = { "body" },
	Local = { "names", "values" },
	LocalFunction = { "name", "func" },
	FunctionDecl = { "target", "func" },
	Assign = { "targets", "values" },
	CompoundAssign = { "target", "value" },
	CallStatement = { "call" },
	Do = { "body" },
	While = { "test", "body" },
	Repeat = { "body", "test" },
	If = { "clauses", "orelse" },
	Clause = { "test", "body" },
	NumericFor = { "var", "start", "limit", "step", "body" },
	GenericFor = { "vars", "values", "body" },
	Return = { "values" },
	Break = {},
	Continue = {},
	Goto = { "label" },
	Label = { "name" },
	Annotation = { "statements" },
	Nil = {},
	True = {},
	False = {},
	Vararg = {},
	Name = {},
	Id = {},
	String = {},
	Number = {},
	Function = { "params", "body" },
	Table = { "items" },
	Item = { "key", "value" },
	Binary = { "left", "right" },
	Unary = { "operand" },
	Ternary = { "test", "yes", "no" },
	Paren = { "expr" },
	Index = { "object", "key" },
	Call = { "callee", "args" },
	MethodCall = { "object", "method", "args" },
	Chain = { "expr" },
}

local written = {
	Local = { "const" },
	LocalFunction = { "const" },
	FunctionDecl = { "method" },
	CompoundAssign = { "op" },
	Annotation = { "level" },
	Name = { "name" },
	Id = { "name" },
	String = { "value" },
	Number = { "value", "suffix" },
	Function = { "vararg", "arrow" },
	Item = { "named" },
	Binary = { "op" },
	Unary = { "op" },
	Index = { "named", "safe" },
	Call = { "safe" },
	MethodCall = { "safe", "safe_method" },
}
for name in pairs(children) do
	written[name] = written[name] or {}
end

local spelled = { named = true, arrow = true }

-- The kinds of tokens. Those from "annotation" on are not part of the code around them.
local kind_names = {
	"and", "break", "const", "continue", "do", "else", "elseif", "end", "false", "for", "function", "goto", "if",
	"in", "local", "nil", "not", "or", "repeat", "return", "then", "true", "until", "while",
	"+", "-", "*", "/", "%", "^", "#", "&", "|", "~", "<<", ">>", "~>>", "..", "==", "~=", "!=", "<", "<=", ">", ">=",
	"&&", "||", "!", "??", "?", "?.", "->", "=", "(", ")", "{", "}", "[", "]", ";", ":", "::", ",", ".", "...",
	"name", "hole", "number", "string", "long_string",
	"malformed_number", "unfinished_string", "invalid_escape", "malformed_long_string", "unfinished_long_string",
	"unfinished_long_comment", "malformed_line_directive", "unexpected_byte",
	"annotation_end", "end_of_source",
	"annotation", "annotation_line", "whitespace", "comment", "long_comment", "line_directive", "first_line",
	"byte_order_mark",
}
local kind_of = {}
for kind = 1, #kind_names do
	kind_of[kind_names[kind]] = kind
end

local AND, BREAK, CONST, CONTINUE = kind_of["and"], kind_of["break"], kind_of["const"], kind_of["continue"]
local DO, ELSE, ELSEIF, END = kind_of["do"], kind_of["else"], kind_of["elseif"], kind_of["end"]
local FALSE, FOR, FUNCTION, GOTO = kind_of["false"], kind_of["for"], kind_of["function"], kind_of["goto"]
local IF, IN, LOCAL, NIL = kind_of["if"], kind_of["in"], kind_of["local"], kind_of["nil"]
local REPEAT, RETURN, THEN = kind_of["repeat"], kind_of["return"], kind_of["then"]
local TRUE, UNTIL, WHILE = kind_of["true"], kind_of["until"], kind_of["while"]
local HYPHEN, NUMBER_SIGN, BAR, BAR_BAR, TILDE = kind_of["-"], kind_of["#"], kind_of["|"], kind_of["||"], kind_of["~"]
local QUESTION, QUESTION_PERIOD, ARROW = kind_of["?"], kind_of["?."], kind_of["->"]
local EQUALS, TILDE_EQUALS = kind_of["="], kind_of["~="]
local LEFT_PARENTHESIS, RIGHT_PARENTHESIS = kind_of["("], kind_of[")"]
local LEFT_BRACE, RIGHT_BRACE, LEFT_BRACKET, RIGHT_BRACKET = kind_of["{"], kind_of["}"], kind_of["["], kind_of["]"]
local SEMICOLON, COLON, COLON_COLON, COMMA = kind_of[";"], kind_of[":"], kind_of["::"], kind_of[","]
local PERIOD, PERIOD_PERIOD, PERIOD_PERIOD_PERIOD = kind_of["."], kind_of[".."], kind_of["..."]
local NAME, NUMBER, STRING, LONG_STRING = kind_of.name, kind_of.number, kind_of.string, kind_of.long_string
local HOLE = kind_of.hole
local MALFORMED_NUMBER, UNFINISHED_STRING = kind_of.malformed_number, kind_of.unfinished_string
local INVALID_ESCAPE, MALFORMED_LONG_STRING = kind_of.invalid_escape, kind_of.malformed_long_string
local UNFINISHED_LONG_STRING = kind_of.unfinished_long_string
local UNFINISHED_LONG_COMMENT = kind_of.unfinished_long_comment
local MALFORMED_LINE_DIRECTIVE, UNEXPECTED_BYTE = kind_of.malformed_line_directive, kind_of.unexpected_byte
local ANNOTATION_END, END_OF_SOURCE = kind_of.annotation_end, kind_of.end_of_source
local ANNOTATION, ANNOTATION_LINE, WHITESPACE = kind_of.annotation, kind_of.annotation_line, kind_of.whitespace
local COMMENT, LONG_COMMENT, LINE_DIRECTIVE = kind_of.comment, kind_of.long_comment, kind_of.line_directive
local FIRST_LINE, BYTE_ORDER_MARK = kind_of.first_line, kind_of.byte_order_mark

-- The source being read and its tokens. closing[i] is the "annotation_end" of the "annotation" at token i.
local source, length
local kinds, ends, count
local closing
-- The annotation level of the code being read, by the tokenizer and later by the parser.
local level
-- Whether a pattern is being read: only then are there tokens of the kind "hole".
local has_holes = false

---------------------------------------------------------------------------------------------------------------------
-- Tokens

-- Tokenizes the whole source. What is not a token becomes one of the kinds "malformed_number" to "unexpected_byte".
local tokenize
-- The value of the string token of bytes from..to, read at `level`.
local short_string_value, long_string_value
-- Where in the "invalid_escape" token that starts at `from` the escape is.
local invalid_escape_at
-- The first byte after a line end at `position`: "\n", "\r", "\r\n" or "\n\r".
local after_line_end

do
	local LINE_FEED_BYTE, CARRIAGE_RETURN_BYTE = 10, 13
	local QUOTATION_MARK_BYTE, BACKSLASH_BYTE, NUMBER_SIGN_BYTE, HYPHEN_BYTE = byte('"\\#-', 1, 4)
	local PERIOD_BYTE, COLON_BYTE, UNDERSCORE_BYTE, EQUALS_BYTE = byte(".:_=", 1, 4)
	local LEFT_BRACKET_BYTE, LEFT_BRACE_BYTE, RIGHT_BRACE_BYTE = byte("[{}", 1, 3)
	local EXCLAMATION_MARK_BYTE, PLUS_BYTE, GREATER_THAN_BYTE = byte("!+>", 1, 3)
	local ZERO_BYTE, LOWER_E_BYTE, LOWER_P_BYTE = byte("0ep", 1, 3)
	local LOWER_U_BYTE, LOWER_X_BYTE, LOWER_Z_BYTE = byte("uxz", 1, 3)
	local DOLLAR_BYTE = byte("$")

	local function bytes_of(text)
		local set = {}
		for index = 1, #text do
			set[byte(text, index)] = true
		end
		return set
	end
	local is_digit = bytes_of("0123456789")
	local is_blank = bytes_of(" \t\v\f")
	local is_whitespace = bytes_of(" \t\v\f\n\r")
	local is_name_byte = bytes_of("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ_0123456789")
	for value = 128, 255 do
		is_name_byte[value] = true
	end
	local hexadecimal_value = {}
	for value = 0, 15 do
		hexadecimal_value[byte("0123456789abcdef", value + 1)] = value
		hexadecimal_value[byte("0123456789ABCDEF", value + 1)] = value
	end
	local escaped = {
		a = "\a", b = "\b", f = "\f", n = "\n", r = "\r", t = "\t", v = "\v", ["\\"] = "\\", ['"'] = '"', ["'"] = "'",
	}
	local is_character_escape = {}
	for letter in pairs(escaped) do
		is_character_escape[byte(letter)] = true
	end
	local keyword = {}
	for kind = AND, WHILE do
		keyword[kind_names[kind]] = kind
	end

	-- A "#" here is not the start of a line for LuaJIT, although a line end is before it.
	local after_first_line
	local has_carriage_return

	-- The functions below that read a token are given its first byte, and return its kind and last byte.

	local function word(from)
		local to = from
		while is_name_byte[byte(source, to + 1)] do
			to = to + 1
		end
		return keyword[sub(source, from, to)] or NAME, to
	end

	local function whitespace(from)
		local to = from
		while is_whitespace[byte(source, to + 1)] do
			to = to + 1
		end
		return WHITESPACE, to
	end

	-- The last byte before the next line end or the end of the source.
	local function line_last(from)
		if not has_carriage_return then
			return (find(source, "\n", from, true) or length + 1) - 1
		end
		return (find(source, "[\r\n]", from) or length + 1) - 1
	end

	function after_line_end(position)
		local one, other = byte(source, position, position + 1)
		if (other == LINE_FEED_BYTE or other == CARRIAGE_RETURN_BYTE) and other ~= one then
			return position + 2
		end
		return position + 1
	end

	-- How many markers, up to `wanted`, the line starting at `position` starts with, and the byte after the last.
	local function markers(position, wanted)
		local found = 0
		while found < wanted do
			local marker = position
			while is_blank[byte(source, marker)] do
				marker = marker + 1
			end
			if sub(source, marker, marker + 2) ~= "--:" then
				break
			end
			found, position = found + 1, marker + 3
		end
		return found, position
	end

	-- Where a token at `level` goes on after the line end at `position`. Nothing when its annotation ends there.
	local function next_line(position)
		position = after_line_end(position)
		if level == 0 then
			return position
		end
		local found, after = markers(position, level)
		return found == level and after or nil
	end

	-- Whether `text`, without "_", is a number. The bounds are those of LuaJIT's lj_strscan.c.
	local function is_number(text)
		text = lower(text)
		local base = 10
		local rest = match(text, "^0x(.*)")
		if rest then
			base = 16
		else
			rest = match(text, "^0b(.*)")
			if rest then
				base = 2
			else
				rest = text
			end
		end
		local digits, suffix = match(rest, base == 16 and "^([%x.]*)(.*)" or "^([%d.]*)(.*)")
		local whole, fraction = match(digits, "^(%w*)%.?(%w*)$")
		if not whole or whole .. fraction == "" then
			return false
		end
		local has_period = find(digits, ".", 1, true)
		local significant = match(whole .. fraction, "^0*(.*)")
		if base == 2 and (has_period or #significant > 64 or find(significant, "[^01]")) then
			return false
		end
		local exponent, after = match(suffix, base == 16 and "^p[+-]?(%d+)(.*)" or "^e[+-]?(%d+)(.*)")
		if exponent and base ~= 2 then
			if #match(exponent, "^0*(.*)") > 7 or tonumber(exponent) >= 2 ^ 20 then
				return false
			end
			suffix = after
		end
		if significant ~= "" and #match(fraction, "^(.-)0*$") >= 2 ^ 20 then
			return false
		elseif suffix == "" or suffix == "i" then
			return true
		elseif (suffix ~= "ll" and suffix ~= "ull" and suffix ~= "llu") or has_period or exponent then
			return false
		elseif base == 10 then
			return #significant < 20 or (#significant == 20 and significant <= "18446744073709551615")
		end
		return base == 2 or #significant <= 16
	end

	local function number(from)
		local position = from
		while is_digit[byte(source, position)] do
			position = position + 1
		end
		local next = byte(source, position)
		if not is_name_byte[next] and next ~= PERIOD_BYTE then
			return NUMBER, position - 1
		end
		position = from
		if byte(source, position) == PERIOD_BYTE then
			position = position + 1
		end
		-- What LuaJIT takes for a number, valid or not: a sign belongs to it after the mark of an exponent.
		local mark, last = LOWER_E_BYTE, nil
		if byte(source, position) == ZERO_BYTE then
			repeat
				position = position + 1
				last = byte(source, position)
			until last ~= UNDERSCORE_BYTE
			if last == LOWER_X_BYTE or last == LOWER_X_BYTE - 32 then
				mark = LOWER_P_BYTE
			end
		end
		while true do
			next = byte(source, position)
			local is_sign = (next == PLUS_BYTE or next == HYPHEN_BYTE) and (last == mark or last == mark - 32)
			if not is_sign and not is_name_byte[next] and next ~= PERIOD_BYTE then
				break
			end
			if next ~= UNDERSCORE_BYTE then
				last = next
			end
			position = position + 1
		end
		local text = gsub(sub(source, from, position - 1), "_", "")
		return is_number(text) and NUMBER or MALFORMED_NUMBER, position - 1
	end

	-- The last byte of the escape whose backslash is at `position`. Nothing when it is none, and then whether the
	-- string ends there because its annotation or the source does.
	local function escape(position)
		local second = byte(source, position + 1)
		if is_character_escape[second] then
			return position + 1
		elseif second == nil then
			return nil, true
		elseif second == LINE_FEED_BYTE or second == CARRIAGE_RETURN_BYTE then
			local after = next_line(position + 1)
			if not after then
				return nil, true
			end
			return after - 1
		elseif second == LOWER_X_BYTE then
			if hexadecimal_value[byte(source, position + 2)] and hexadecimal_value[byte(source, position + 3)] then
				return position + 3
			end
			return nil
		elseif second == LOWER_Z_BYTE then
			position = position + 2
			while true do
				local next = byte(source, position)
				if next == LINE_FEED_BYTE or next == CARRIAGE_RETURN_BYTE then
					position = next_line(position)
					if not position then
						return nil, true
					end
				elseif is_blank[next] then
					position = position + 1
				else
					return position - 1
				end
			end
		elseif second == LOWER_U_BYTE then
			if byte(source, position + 2) ~= LEFT_BRACE_BYTE then
				return nil
			end
			position = position + 3
			local value = 0
			repeat
				local digit = hexadecimal_value[byte(source, position)]
				if not digit then
					return nil
				end
				value = value * 16 + digit
				if value >= 0x110000 then
					return nil
				end
				position = position + 1
			until byte(source, position) == RIGHT_BRACE_BYTE
			if value >= 0xD800 and value < 0xE000 then
				return nil
			end
			return position
		elseif is_digit[second] then
			local digits = match(source, "^%d%d?%d?", position + 1)
			if tonumber(digits) > 255 then
				return nil
			end
			return position + #digits
		end
		return nil
	end

	-- Also returns where the first invalid escape is.
	local function short_string(from)
		local quote = byte(source, from)
		local position = from + 1
		local invalid
		while true do
			local next = byte(source, position)
			if next == quote then
				return invalid and INVALID_ESCAPE or STRING, position, invalid
			elseif next == BACKSLASH_BYTE then
				local to, unfinished = escape(position)
				if to then
					position = to + 1
				elseif unfinished then
					return invalid and INVALID_ESCAPE or UNFINISHED_STRING, position, invalid
				else
					invalid = invalid or position
					position = position + 1
				end
			elseif next == nil or next == LINE_FEED_BYTE or next == CARRIAGE_RETURN_BYTE then
				return invalid and INVALID_ESCAPE or UNFINISHED_STRING, position - 1, invalid
			else
				position = position + 1
			end
		end
	end

	function invalid_escape_at(from)
		local _, _, invalid = short_string(from)
		return invalid
	end

	-- The number of "=" of the long bracket that opens at `from`. Nothing when none does, and then the last "=".
	local function long_bracket_level(from)
		local position = from + 1
		while byte(source, position) == EQUALS_BYTE do
			position = position + 1
		end
		if byte(source, position) == LEFT_BRACKET_BYTE then
			return position - from - 1
		end
		return nil, position - 1
	end

	-- Whether the long bracket that opens at `from` is closed, and its last byte.
	local function long_bracket(from, equals)
		local closer = "]" .. sub(source, from + 1, from + equals) .. "]"
		local position = from + equals + 2
		local close = find(source, closer, position, true)
		if level == 0 then
			if close then
				return true, close + equals + 1
			end
			return false, length
		end
		while true do
			local last = line_last(position)
			if close and close < position then
				close = find(source, closer, position, true)
			end
			if close and close <= last then
				return true, close + equals + 1
			end
			position = last < length and next_line(last + 1)
			if not position then
				return false, last
			end
		end
	end

	local function left_bracket(from)
		local equals, last = long_bracket_level(from)
		if equals then
			local closed, to = long_bracket(from, equals)
			return closed and LONG_STRING or UNFINISHED_LONG_STRING, to
		elseif last > from then
			return MALFORMED_LONG_STRING, last
		end
		return LEFT_BRACKET, from
	end

	local function hyphen(from)
		local second = byte(source, from + 1)
		if second == GREATER_THAN_BYTE then
			return ARROW, from + 1
		elseif second ~= HYPHEN_BYTE then
			return HYPHEN, from
		end
		local third = byte(source, from + 2)
		if third == COLON_BYTE then
			return ANNOTATION, from + 2
		elseif third == LEFT_BRACKET_BYTE then
			local equals = long_bracket_level(from + 2)
			if equals then
				local closed, to = long_bracket(from + 2, equals)
				return closed and LONG_COMMENT or UNFINISHED_LONG_COMMENT, to
			end
		end
		return COMMENT, line_last(from + 2)
	end

	local function period(from)
		local second, third = byte(source, from + 1, from + 2)
		if is_digit[second] then
			return number(from)
		elseif second ~= PERIOD_BYTE then
			return PERIOD, from
		elseif third ~= PERIOD_BYTE then
			return PERIOD_PERIOD, from + 1
		end
		return PERIOD_PERIOD_PERIOD, from + 2
	end

	-- A "#" at the start of a line is a line number directive when a digit follows.
	local function number_sign(from)
		local previous = byte(source, from - 1)
		local starts_line = from == 1 or previous == LINE_FEED_BYTE or previous == CARRIAGE_RETURN_BYTE
			or kinds[1] == BYTE_ORDER_MARK and from == ends[1] + 1
		if not starts_line or from == after_first_line then
			return NUMBER_SIGN, from
		end
		local line, position = match(source, "^#[ \t]*(%d+)[ \t]*()", from)
		if not line then
			return NUMBER_SIGN, from
		end
		local valid = true
		-- LuaJIT compares what it has read so far, before each further digit.
		if #line > 1 and tonumber(sub(line, 1, -2)) >= (0x7fffff00 - 9) / 10 - (0x7fffff00 - 9) / 10 % 1 then
			valid = false
		end
		if byte(source, position) == QUOTATION_MARK_BYTE then
			local kind, to = short_string(position)
			valid = valid and kind == STRING and not find(sub(source, position, to), "[\r\n]")
			position = match(source, "^[ \t]*()", to + 1)
		end
		local last = line_last(position)
		if not valid or last >= position then
			return MALFORMED_LINE_DIRECTIVE, last
		elseif last == length then
			return LINE_DIRECTIVE, last
		end
		return LINE_DIRECTIVE, after_line_end(last + 1) - 1
	end

	-- symbols[b]: the kinds of the symbols that start with byte b, the longest first.
	local symbols = {}
	for kind = kind_of["+"], PERIOD_PERIOD_PERIOD do
		local text = kind_names[kind]
		local same = symbols[byte(text)] or {}
		symbols[byte(text)] = same
		local place = 1
		while same[place] and #kind_names[same[place]] > #text do
			place = place + 1
		end
		table.insert(same, place, kind)
	end

	local function symbol_reader(same)
		local one, two, three = same[1], same[2], same[3]
		if not two then
			return function(from)
				return one, from
			end
		end
		-- "~>>" is the only symbol of three bytes that is read here; "~>" alone is none.
		if #kind_names[one] == 3 then
			return function(from)
				local second, third = byte(source, from + 1, from + 2)
				if second == GREATER_THAN_BYTE then
					if third == GREATER_THAN_BYTE then
						return one, from + 2
					end
					return UNEXPECTED_BYTE, from + 1
				elseif second == EQUALS_BYTE then
					return TILDE_EQUALS, from + 1
				end
				return TILDE, from
			end
		end
		local second_of_one = byte(kind_names[one], 2)
		if not three then
			return function(from)
				if byte(source, from + 1) == second_of_one then
					return one, from + 1
				end
				return two, from
			end
		end
		local second_of_two = byte(kind_names[two], 2)
		return function(from)
			local second = byte(source, from + 1)
			if second == second_of_one then
				return one, from + 1
			elseif second == second_of_two then
				return two, from + 1
			end
			return three, from
		end
	end

	local function unexpected_byte(from)
		return UNEXPECTED_BYTE, from
	end

	-- In a pattern, `$` or `$$` with the name after it is a hole. Anywhere else no token starts with "$".
	local function dollar(from)
		if not has_holes then
			return UNEXPECTED_BYTE, from
		end
		local to = byte(source, from + 1) == DOLLAR_BYTE and from + 1 or from
		if not is_name_byte[byte(source, to + 1)] then
			return UNEXPECTED_BYTE, from
		end
		repeat
			to = to + 1
		until not is_name_byte[byte(source, to + 1)]
		return HOLE, to
	end

	-- The function that reads the token starting with each byte.
	local read_token = {}
	for value = 0, 255 do
		if is_digit[value] then
			read_token[value] = number
		elseif is_name_byte[value] then
			read_token[value] = word
		elseif is_whitespace[value] then
			read_token[value] = whitespace
		elseif symbols[value] then
			read_token[value] = symbol_reader(symbols[value])
		else
			read_token[value] = unexpected_byte
		end
	end
	read_token[byte('"')], read_token[byte("'")] = short_string, short_string
	read_token[LEFT_BRACKET_BYTE], read_token[HYPHEN_BYTE] = left_bracket, hyphen
	read_token[PERIOD_BYTE], read_token[NUMBER_SIGN_BYTE] = period, number_sign
	read_token[DOLLAR_BYTE] = dollar

	local function add(kind, to)
		count = count + 1
		kinds[count], ends[count] = kind, to
	end

	-- Reads the annotation whose first marker is the last token, and those in it. Returns the byte after it.
	local function annotation(position)
		local open = { count }
		level = 1
		while level > 0 do
			local next = byte(source, position)
			if next == nil or next == LINE_FEED_BYTE or next == CARRIAGE_RETURN_BYTE then
				local found, after = 0, nil
				if next then
					found, after = markers(after_line_end(position), level)
				end
				while level > found do
					add(ANNOTATION_END, position - 1)
					closing[open[level]] = count
					level = level - 1
				end
				if found > 0 then
					position = after_line_end(position)
					while position < after do
						while is_blank[byte(source, position)] do
							position = position + 1
						end
						if position - 1 > ends[count] then
							add(WHITESPACE, position - 1)
						end
						add(ANNOTATION_LINE, position + 2)
						position = position + 3
					end
				end
			elseif is_blank[next] then
				repeat
					position = position + 1
				until not is_blank[byte(source, position)]
				add(WHITESPACE, position - 1)
			else
				local kind, to = read_token[next](position)
				add(kind, to)
				if kind == ANNOTATION then
					level = level + 1
					open[level] = count
				end
				position = to + 1
			end
		end
		return position
	end

	function tokenize()
		local position = 1
		level, after_first_line = 0, nil
		has_carriage_return = find(source, "\r", 1, true)
		if sub(source, 1, 3) == "\239\187\191" then
			add(BYTE_ORDER_MARK, 3)
			position = 4
		end
		if byte(source, position) == NUMBER_SIGN_BYTE and byte(source, position + 1) == EXCLAMATION_MARK_BYTE then
			local last = line_last(position)
			position = last == length and length + 1 or after_line_end(last + 1)
			after_first_line = position
			add(FIRST_LINE, position - 1)
		end
		while position <= length do
			local kind, to = read_token[byte(source, position)](position)
			count = count + 1
			kinds[count], ends[count] = kind, to
			position = to + 1
			if kind == ANNOTATION then
				position = annotation(position)
			end
		end
		add(END_OF_SOURCE, length)
	end

	local function utf8(value)
		if value < 0x80 then
			return char(value)
		elseif value < 0x800 then
			return char(0xC0 + (value - value % 64) / 64, 0x80 + value % 64)
		end
		local low, middle = value % 64, (value - value % 64) / 64
		if value < 0x10000 then
			return char(0xE0 + (middle - middle % 64) / 64, 0x80 + middle % 64, 0x80 + low)
		end
		local high = (middle - middle % 64) / 64
		return char(0xF0 + (high - high % 64) / 64, 0x80 + high % 64, 0x80 + middle % 64, 0x80 + low)
	end

	function short_string_value(from, to)
		local text = sub(source, from + 1, to - 1)
		if not find(text, "\\", 1, true) then
			return text
		end
		local parts, position = {}, from + 1
		local backslash = find(source, "\\", position, true)
		while backslash and backslash < to do
			parts[#parts + 1] = sub(source, position, backslash - 1)
			local letter = sub(source, backslash + 1, backslash + 1)
			local last = escape(backslash)
			local value = escaped[letter]
			if value then
				parts[#parts + 1] = value
			elseif letter == "x" then
				parts[#parts + 1] = char(tonumber(sub(source, backslash + 2, last), 16))
			elseif letter == "u" then
				parts[#parts + 1] = utf8(tonumber(sub(source, backslash + 3, last - 1), 16))
			elseif letter == "\n" or letter == "\r" then
				parts[#parts + 1] = "\n"
			elseif letter ~= "z" then
				parts[#parts + 1] = char(tonumber(sub(source, backslash + 1, last)))
			end
			position = last + 1
			backslash = find(source, "\\", position, true)
		end
		parts[#parts + 1] = sub(source, position, to - 1)
		return concat(parts)
	end

	function long_string_value(from, to)
		local equals = long_bracket_level(from)
		local position, last = from + equals + 2, to - equals - 2
		local parts = {}
		local first_line_last = line_last(position)
		if first_line_last + 1 == position and position <= last then
			position = next_line(position)
		end
		while true do
			local line_to = line_last(position)
			if line_to >= last then
				parts[#parts + 1] = sub(source, position, last)
				return concat(parts, "\n")
			end
			parts[#parts + 1] = sub(source, position, line_to)
			position = next_line(line_to + 1)
		end
	end
end

---------------------------------------------------------------------------------------------------------------------
-- Rules on names, that LuaJIT enforces while it parses

local fail

-- The variables in scope at this point, outermost first. Variables of all levels are here.
--   visible[name] is the last one with that name, and shadowed[i] the one before variable i, or false.
local variable_count, variable_names, variable_levels, is_const, visible, shadowed
-- The gotos of the function that have no label yet, and the labels in scope. Each scope has those after its start.
-- A goto is { name, id, level, variables = number of variables in scope }, or false once it has its label.
local jumps, jump_count, jump_start
-- A label is { name, level, variables, jumps = jump_count there, open = nothing but labels has followed yet }.
local labels, label_count, label_start, open_labels
-- The name of the jumps that a `continue` in a `repeat` makes to its `until`.
local CONTINUE_JUMP = false

-- Of the function being read: the number of level 0 locals, whether it has `...`, and the innermost loop.
local local_count, has_vararg, loop
-- Upvalues are only counted where there can be too many: { count, outer, below, [variable] = true }, or false.
-- Variables up to `below` are outside of the function.
local upvalues

local LOCAL_LIMIT, UPVALUE_LIMIT, DEPTH_LIMIT = 200, 60, 200

-- Checks that `id` may be declared, as the one after `earlier` others of the same statement.
local function check_declaration(name, id, earlier)
	local variable = visible[name]
	while variable do
		if is_const[variable] and variable_levels[variable] <= level then
			fail("attempt to re-declare const variable '" .. name .. "'", id.from, id.to)
		end
		variable = shadowed[variable]
	end
	if level == 0 and local_count + earlier >= LOCAL_LIMIT then
		fail("more than " .. LOCAL_LIMIT .. " local variables in one function", id.from, id.to)
	end
end

local function declare(name, const)
	variable_count = variable_count + 1
	variable_names[variable_count] = name
	variable_levels[variable_count] = level
	is_const[variable_count] = const
	shadowed[variable_count] = visible[name] or false
	visible[name] = variable_count
	if level == 0 then
		local_count = local_count + 1
	end
end

-- The variable that `name` means at this level, or nothing.
local function lookup(name)
	local variable = visible[name]
	while variable and variable_levels[variable] > level do
		variable = shadowed[variable]
	end
	return variable
end

local function check_assignment(target)
	if target.type == "Name" then
		local variable = lookup(target.name)
		if variable and is_const[variable] then
			fail("attempt to assign to const variable '" .. target.name .. "'", target.from, target.to)
		end
	end
end

local function count_upvalue(name, from, to)
	local variable = lookup(name)
	local owner = upvalues
	while variable and owner and variable <= owner.below and not owner[variable] do
		if owner.count >= UPVALUE_LIMIT then
			fail("more than " .. UPVALUE_LIMIT .. " upvalues in one function", from, to)
		end
		owner.count = owner.count + 1
		owner[variable] = true
		owner = owner.outer
	end
end

-- Gives the gotos before it to a label.
local function resolve_label(label)
	for index = jump_start + 1, label.jumps do
		local jump = jumps[index]
		if jump and jump.name == label.name and jump.level >= label.level then
			for variable = jump.variables + 1, label.variables do
				if variable_levels[variable] <= jump.level then
					fail((jump.name and "goto '" .. jump.name .. "'" or "continue") .. " jumps into the scope of local '"
						.. variable_names[variable] .. "'", jump.id.from, jump.id.to)
				end
			end
			jumps[index] = false
		end
	end
end

-- A statement of `at_level` follows the open labels of that level and higher ones.
local function close_labels(at_level)
	for index = label_start + 1, label_count do
		local label = labels[index]
		if label.open and label.level >= at_level then
			label.open = false
			open_labels = open_labels - 1
			resolve_label(label)
		end
	end
end

-- Ends a scope that started when there were `variables` of them.
local function close_scope(variables)
	-- A label that is still open is at the end of the block, outside the scope of its locals: any goto may reach it.
	if jump_count > jump_start then
		local kept = jump_start
		for index = jump_start + 1, jump_count do
			local jump = jumps[index]
			for place = label_start + 1, jump and label_count or 0 do
				if labels[place].name == jump.name and labels[place].level <= jump.level then
					jump = false
					break
				end
			end
			if jump then
				kept = kept + 1
				jumps[kept] = jump
				jump.variables = variables
			end
		end
		jump_count = kept
	end
	label_count = label_start
	for variable = variable_count, variables + 1, -1 do
		visible[variable_names[variable]] = shadowed[variable]
	end
	variable_count = variables
end

---------------------------------------------------------------------------------------------------------------------
-- Parser

-- The current token and its kind, and the last byte of the token before it.
local token, kind, last_to
-- The first annotation between the token before and the current one, when it has not been read.
local pending
-- LuaJIT's count of nested blocks and expressions.
local depth
-- A "(" that LuaJIT has looked ahead to, and therefore takes to be on the same line as the token before it.
local looked_at

local function set_of(...)
	local set = {}
	for _, name in ipairs({ ... }) do
		set[kind_of[name]] = true
	end
	return set
end
local is_name = set_of("name", "goto", "continue", "const", "hole")
local ends_block = set_of("else", "elseif", "end", "until", "end_of_source", "annotation_end")
local compound = set_of("+", "-", "*", "/", "%", "&", "|", "~", "<<", ">>", "~>>", "..")

local left_priority, right_priority, binary_operator = {}, {}, {}
for priority, names in ipairs({
	{ "or", "||", "??" }, { "and", "&&" }, { "<", ">", "<=", ">=", "~=", "!=", "==" }, { "|" }, { "~" }, { "&" },
	{ "<<", ">>", "~>>" }, {}, { ".." }, { "+", "-" }, { "*", "/", "%" }, {}, {}, { "^" },
}) do
	for _, name in ipairs(names) do
		local right_associative = name == ".." or name == "^"
		left_priority[kind_of[name]] = priority
		right_priority[kind_of[name]] = right_associative and priority - 1 or priority
		binary_operator[kind_of[name]] = name
	end
end
binary_operator[BAR_BAR], binary_operator[kind_of["&&"]], binary_operator[kind_of["!="]] = "or", "and", "~="
local UNARY_PRIORITY = 12
local unary_operator = {
	[kind_of["not"]] = "not", [kind_of["!"]] = "not", [HYPHEN] = "-", [NUMBER_SIGN] = "#", [TILDE] = "~",
}

-- The word or the bracket that starts there.
local function opened(opener)
	return match(source, "^[%w_]+", opener) or sub(source, opener, opener)
end

-- opener?: the first byte of what is still open
function fail(message, from, to, opener)
	error({ from = from, to = to, message = message, places = opener and {
		{ from = opener, to = opener + #opened(opener) - 1, text = "opened here" } } }, 0)
end

local malformed = {
	[MALFORMED_NUMBER] = "malformed number",
	[UNFINISHED_STRING] = "unfinished string: closing quote expected",
	[INVALID_ESCAPE] = "invalid escape sequence",
	[MALFORMED_LONG_STRING] = "invalid long string delimiter: '[' expected",
	[UNFINISHED_LONG_STRING] = "unfinished long string: closing bracket expected",
	[UNFINISHED_LONG_COMMENT] = "unfinished long comment: closing bracket expected",
	[MALFORMED_LINE_DIRECTIVE] = "malformed line number directive",
}

-- Fails at the current token. `message` says what was expected or is wrong there.
local function fail_here(message, opener)
	local from, to = ends[token - 1] + 1, ends[token]
	if kind == INVALID_ESCAPE then
		from = invalid_escape_at(from)
		fail(malformed[kind], from, from, opener)
	elseif malformed[kind] then
		fail(malformed[kind], from, to, opener)
	elseif kind == END_OF_SOURCE then
		message = message .. " near the end of the source"
	elseif kind == ANNOTATION_END then
		message = message .. " near the end of the annotation"
	else
		message = message .. " near '" .. match(sub(source, from, from + 39 < to and from + 39 or to), "^[^\r\n]*") .. "'"
	end
	fail(message, from, to, opener)
end

local function fail_expected(expected, opener)
	if opener then
		fail_here("'" .. kind_names[expected] .. "' expected to close '" .. opened(opener) .. "'", opener)
	end
	fail_here("'" .. kind_names[expected] .. "' expected")
end

local function fail_pending(where)
	fail("statement expected: an annotation cannot stand " .. where, ends[pending - 1] + 1, ends[closing[pending]])
end

local function advance()
	if pending then
		fail_pending("in the middle of a statement")
	end
	last_to = ends[token]
	local next = token + 1
	local next_kind = kinds[next]
	while next_kind >= ANNOTATION do
		if next_kind == ANNOTATION then
			pending = pending or next
			next = closing[next]
		end
		next = next + 1
		next_kind = kinds[next]
	end
	token, kind = next, next_kind
end

-- The kind of the token after the current one, and which token it is.
local function peek()
	local next = token + 1
	while kinds[next] >= ANNOTATION do
		if kinds[next] == ANNOTATION then
			next = closing[next]
		end
		next = next + 1
	end
	return kinds[next], next
end

local function expect(expected, opener)
	if kind ~= expected then
		fail_expected(expected, opener)
	end
	advance()
end

local function enter()
	depth = depth + 1
	if depth >= DEPTH_LIMIT then
		fail("more than " .. DEPTH_LIMIT .. " syntax levels", ends[token - 1] + 1, ends[token])
	end
end

-- Whether LuaJIT takes the current token to be on the same line as the token before it.
local function on_same_line()
	local from = ends[token - 1] + 1
	local has_line_end = false
	for position = last_to + 1, from - 1 do
		local value = byte(source, position)
		if value == 10 or value == 13 then
			has_line_end = true
			break
		end
	end
	if not has_line_end or token == looked_at then
		return true
	end
	-- Line number directives can give two lines the same number.
	local function line_ends(position, before)
		local lines = 0
		while true do
			position = find(source, "[\r\n]", position)
			if not position or position >= before then
				return lines
			end
			lines, position = lines + 1, after_line_end(position)
		end
	end
	local function line_at(position, before)
		for index = before, 1, -1 do
			if kinds[index] == LINE_DIRECTIVE and ends[index] < position then
				local line = tonumber(match(source, "^#[ \t]*(%d+)", ends[index - 1] + 1))
				return line + line_ends(ends[index] + 1, position), index
			end
		end
		return 1 + line_ends(1, position), 0
	end
	local line, directive = line_at(from, token - 1)
	return ends[directive] > last_to and line == line_at(last_to + 1, directive - 1)
end

local expression, block, table_constructor

local function name_id()
	if not is_name[kind] then
		fail_here("<name> expected")
	end
	local from, to = ends[token - 1] + 1, ends[token]
	advance()
	return { type = "Id", from = from, to = to, name = sub(source, from, to) }
end

local function name_key()
	if not is_name[kind] then
		fail_here("<name> expected")
	end
	local from, to = ends[token - 1] + 1, ends[token]
	advance()
	return { type = "String", from = from, to = to, value = sub(source, from, to) }
end

local function string_node()
	local from, to = ends[token - 1] + 1, ends[token]
	local value = kind == STRING and short_string_value(from, to) or kind == LONG_STRING and long_string_value(from, to)
	advance()
	return { type = "String", from = from, to = to, value = value }
end

local function number_node()
	local from, to = ends[token - 1] + 1, ends[token]
	local text = sub(source, from, to)
	local value, suffix = tonumber(text), nil
	if not value then
		text = lower(gsub(text, "_", ""))
		local digits = match(text, "^(.-)i$")
		if digits then
			suffix = "i"
		else
			digits = match(text, "^([^lu]*)")
			if digits ~= text then
				suffix = find(text, "u", 1, true) and "ULL" or "LL"
			end
		end
		value = tonumber(digits)
	end
	advance()
	local node = { type = "Number", from = from, to = to, value = value }
	if suffix then
		node.suffix = suffix
	end
	return node
end

local function expression_list()
	local list, size = { expression(false) }, 1
	while kind == COMMA do
		advance()
		size = size + 1
		list[size] = expression(false)
	end
	return list
end

-- What parameters and body of a function share: read(...) is called with the state of a new function, and what it
-- returns is put in the Function node.
local function in_function(read, from, arrow, parameter)
	local outer_locals, outer_vararg, outer_loop, outer_upvalues = local_count, has_vararg, loop, upvalues
	local outer_jumps, outer_labels, outer_open = jump_start, label_start, open_labels
	local_count, has_vararg, loop = 0, false, false
	jump_start, label_start, open_labels = jump_count, label_count, 0
	upvalues = level == 0 and variable_count > UPVALUE_LIMIT
		and { count = 0, below = variable_count, outer = outer_upvalues }
	local variables = variable_count
	local params, body = read(parameter)
	close_scope(variables)
	local jump = jump_count > jump_start and jumps[jump_start + 1]
	if jump then
		fail("undefined label '" .. jump.name .. "'", jump.id.from, jump.id.to)
	end
	local vararg = has_vararg
	local_count, has_vararg, loop, upvalues = outer_locals, outer_vararg, outer_loop, outer_upvalues
	jump_start, label_start, open_labels = outer_jumps, outer_labels, outer_open
	return {
		type = "Function", from = from, to = last_to, params = params, vararg = vararg, body = body, arrow = arrow,
	}
end

-- The parameters up to the token of kind `close`, declared. `method`: the name of a method, which has a `self`.
local function parameters(close, method)
	local opener = ends[token - 1] + 1
	advance()
	local params, size, earlier = {}, 0, 0
	if method then
		check_declaration("self", method, 0)
		earlier = 1
	end
	if kind ~= close then
		while true do
			if is_name[kind] then
				local id = name_id()
				check_declaration(id.name, id, size + earlier)
				size = size + 1
				params[size] = id
			elseif kind == PERIOD_PERIOD_PERIOD then
				advance()
				has_vararg = true
				break
			else
				fail_here("<name> or '...' expected")
			end
			if kind ~= COMMA then
				break
			end
			advance()
		end
	end
	if method then
		declare("self", false)
	end
	for index = 1, size do
		declare(params[index].name, false)
	end
	expect(close, opener)
	return params
end

local statements

local function function_body_parts(state)
	if kind ~= LEFT_PARENTHESIS then
		fail_expected(LEFT_PARENTHESIS)
	end
	local params = parameters(RIGHT_PARENTHESIS, state.method)
	enter()
	local body = {}
	statements(body)
	depth = depth - 1
	expect(END, state.opener)
	return params, body
end

-- `opener`: the first byte of the keyword that the `end` closes.
local function function_body(from, opener, method)
	return in_function(function_body_parts, from, false, { opener = opener, method = method })
end

-- `state.id`: the only parameter, when it stands before the "->" without bars.
local function short_function_parts(state)
	local id, params = state.id, nil
	if id then
		check_declaration(id.name, id, 0)
		declare(id.name, false)
		params = { id }
	elseif kind == BAR_BAR then
		advance()
		params = {}
	else
		params = parameters(BAR)
	end
	expect(ARROW)
	local from = ends[token - 1] + 1
	if kind == DO then
		advance()
		enter()
		local body = {}
		statements(body)
		depth = depth - 1
		expect(END, from)
		return params, body
	end
	local value = expression(state.no_colon)
	return params, { { type = "Return", from = value.from, to = value.to, values = { value } } }
end

local function short_function(from, no_colon, id)
	return in_function(short_function_parts, from, true, { no_colon = no_colon, id = id })
end

function table_constructor()
	local from = ends[token - 1] + 1
	advance()
	local items, size = {}, 0
	while kind ~= RIGHT_BRACE do
		local item_from = ends[token - 1] + 1
		local key, named = nil, false
		if kind == LEFT_BRACKET then
			advance()
			key = expression(false)
			expect(RIGHT_BRACKET, item_from)
			expect(EQUALS)
		elseif is_name[kind] then
			local next_kind, next = peek()
			if next_kind == EQUALS then
				key, named = name_key(), true
				advance()
			elseif next_kind == LEFT_PARENTHESIS then
				looked_at = next
			end
		end
		local value = expression(false)
		size = size + 1
		if key then
			items[size] = { type = "Item", from = item_from, to = last_to, key = key, value = value, named = named }
		else
			items[size] = { type = "Item", from = item_from, to = last_to, value = value }
		end
		if kind ~= COMMA and kind ~= SEMICOLON then
			break
		end
		advance()
	end
	expect(RIGHT_BRACE, from)
	return { type = "Table", from = from, to = last_to, items = items }
end

local function arguments()
	if kind == LEFT_PARENTHESIS then
		if last_to + 1 ~= ends[token - 1] + 1 and not on_same_line() then
			fail_here("ambiguous syntax: ';' expected before a new statement, or the call's '(' on the line of the function")
		end
		local from = ends[token - 1] + 1
		advance()
		local list = kind == RIGHT_PARENTHESIS and {} or expression_list()
		expect(RIGHT_PARENTHESIS, from)
		return list
	elseif kind == LEFT_BRACE then
		return { table_constructor() }
	elseif kind == STRING or kind == LONG_STRING then
		return { string_node() }
	end
	fail_here("function arguments expected")
end

-- A name or parentheses with the suffixes after it, without a Chain around it. Also returns whether one is safe.
--   no_colon      inside `? :`, where ":" is not a method call
--   in_statement  at the start of a statement, where a name does not start a short function
--   no_safe       for further targets of an assignment, that cannot have `?.`
local function suffixed(no_colon, in_statement, no_safe)
	local from = ends[token - 1] + 1
	local node
	if is_name[kind] then
		local to = ends[token]
		local name = sub(source, from, to)
		advance()
		if kind == ARROW and not in_statement then
			return short_function(from, no_colon, { type = "Id", from = from, to = to, name = name }), false
		end
		if upvalues and level == 0 then
			count_upvalue(name, from, to)
		end
		node = { type = "Name", from = from, to = to, name = name }
	elseif kind == LEFT_PARENTHESIS then
		advance()
		local inner = expression(false)
		expect(RIGHT_PARENTHESIS, from)
		node = { type = "Paren", from = from, to = last_to, expr = inner }
	else
		fail_here(in_statement and "statement expected" or "expression expected")
	end
	local any_safe = false
	while true do
		local safe = kind == QUESTION_PERIOD and not no_safe
		if safe then
			any_safe = true
			advance()
		end
		if kind == PERIOD and not safe then
			advance()
			local key = name_key()
			node = { type = "Index", from = from, to = last_to, object = node, key = key, named = true, safe = false }
		elseif kind == LEFT_PARENTHESIS or kind == STRING or kind == LEFT_BRACE or kind == LONG_STRING then
			local args = arguments()
			node = { type = "Call", from = from, to = last_to, callee = node, args = args, safe = safe }
		elseif kind == LEFT_BRACKET then
			local opener = ends[token - 1] + 1
			advance()
			local key = expression(false)
			expect(RIGHT_BRACKET, opener)
			node = { type = "Index", from = from, to = last_to, object = node, key = key, named = false, safe = safe }
		elseif kind == COLON and not no_colon then
			advance()
			local method = name_key()
			local safe_method = kind == QUESTION_PERIOD and not no_safe
			if safe_method then
				any_safe = true
				advance()
			end
			local args = arguments()
			node = {
				type = "MethodCall", from = from, to = last_to, object = node, method = method, args = args,
				safe = safe, safe_method = safe_method,
			}
		elseif safe then
			local key = name_key()
			node = { type = "Index", from = from, to = last_to, object = node, key = key, named = true, safe = true }
		else
			return node, any_safe
		end
	end
end

local constant = { [NIL] = "Nil", [TRUE] = "True", [FALSE] = "False" }

local function simple(no_colon)
	if is_name[kind] or kind == LEFT_PARENTHESIS then
		local node, any_safe = suffixed(no_colon, false, false)
		if any_safe then
			return { type = "Chain", from = node.from, to = node.to, expr = node }
		end
		return node
	elseif kind == STRING or kind == LONG_STRING then
		return string_node()
	elseif kind == NUMBER then
		return number_node()
	elseif kind == LEFT_BRACE then
		return table_constructor()
	end
	local from = ends[token - 1] + 1
	if kind == FUNCTION then
		advance()
		return function_body(from, from)
	elseif constant[kind] then
		local name = constant[kind]
		advance()
		return { type = name, from = from, to = last_to }
	elseif kind == PERIOD_PERIOD_PERIOD then
		if not has_vararg then
			fail_here("cannot use '...' outside a vararg function")
		end
		advance()
		return { type = "Vararg", from = from, to = last_to }
	elseif kind == BAR or kind == BAR_BAR then
		return short_function(from, no_colon)
	end
	fail_here("expression expected")
end

-- An expression of binary operators with a higher priority than `limit`.
local function binary(limit, no_colon)
	enter()
	local node
	local operator = unary_operator[kind]
	if operator then
		local from = ends[token - 1] + 1
		advance()
		local operand = binary(UNARY_PRIORITY, no_colon)
		node = { type = "Unary", from = from, to = last_to, op = operator, operand = operand }
	else
		node = simple(no_colon)
	end
	while true do
		local priority = left_priority[kind]
		if not priority or priority <= limit then
			break
		end
		local operator_kind = kind
		advance()
		local right = binary(right_priority[operator_kind], no_colon)
		node = {
			type = "Binary", from = node.from, to = last_to, op = binary_operator[operator_kind], left = node,
			right = right,
		}
	end
	depth = depth - 1
	return node
end

function expression(no_colon)
	local node = binary(0, no_colon)
	if kind ~= QUESTION then
		return node
	end
	advance()
	enter()
	local yes = expression(true)
	expect(COLON)
	local no = expression(false)
	depth = depth - 1
	return { type = "Ternary", from = node.from, to = last_to, test = node, yes = yes, no = no }
end

-- Reads the block of a statement, whose scope started when there were `variables`. `is_repeat`: then also `until`
-- and the condition, which is in the same scope; `opener` is the first byte of the `repeat`.
function block(variables, is_repeat, opener)
	local outer_jumps, outer_labels, outer_open, outer_locals = jump_start, label_start, open_labels, local_count
	jump_start, label_start, open_labels = jump_count, label_count, 0
	enter()
	local body, test = {}, nil
	statements(body)
	depth = depth - 1
	if is_repeat then
		expect(UNTIL, opener)
		close_labels(0)
		resolve_label({ name = CONTINUE_JUMP, level = 0, variables = variable_count, jumps = jump_count })
		test = expression(false)
	end
	close_scope(variables)
	jump_start, label_start, open_labels, local_count = outer_jumps, outer_labels, outer_open, outer_locals
	return body, test
end

local function loop_block(variables)
	local from = ends[token - 1] + 1
	expect(DO)
	local outer = loop
	loop = "loop"
	local body = block(variables)
	loop = outer
	expect(END, from)
	return body
end

local function local_statement(from, const)
	advance()
	if kind == FUNCTION then
		local opener = ends[token - 1] + 1
		advance()
		local id = name_id()
		check_declaration(id.name, id, 0)
		declare(id.name, const)
		local func = function_body(ends[token - 1] + 1, opener)
		return { type = "LocalFunction", from = from, to = last_to, name = id, func = func, const = const }
	end
	local names, size = {}, 0
	while true do
		local id = name_id()
		check_declaration(id.name, id, size)
		if const then
			for index = 1, size do
				if names[index].name == id.name then
					fail("attempt to re-declare const variable '" .. id.name .. "'", id.from, id.to)
				end
			end
		end
		size = size + 1
		names[size] = id
		if kind ~= COMMA then
			break
		end
		advance()
	end
	local values
	if kind == EQUALS then
		advance()
		values = expression_list()
	else
		values = {}
	end
	for index = 1, size do
		declare(names[index].name, const)
	end
	return { type = "Local", from = from, to = last_to, names = names, values = values, const = const }
end

local function call_or_assignment()
	local from = ends[token - 1] + 1
	local node, any_safe = suffixed(false, true, false)
	local node_type = node.type
	if any_safe then
		node = { type = "Chain", from = from, to = last_to, expr = node }
	end
	if node_type == "Call" or node_type == "MethodCall" then
		return { type = "CallStatement", from = from, to = last_to, call = node }
	elseif node_type == "Paren" then
		fail_here("function arguments expected")
	end
	check_assignment(node)
	if compound[kind] and byte(source, ends[token] + 1) == 61 or kind == TILDE_EQUALS then
		local operator = kind == TILDE_EQUALS and "~" or binary_operator[kind]
		if kind ~= TILDE_EQUALS then
			advance()
		end
		-- LuaJIT looks for the "=" after the operator and then skips a token, which may be "==".
		advance()
		local value = expression(false)
		return { type = "CompoundAssign", from = from, to = last_to, target = node, op = operator, value = value }
	end
	local targets, size = { node }, 1
	if any_safe and kind == COMMA then
		fail_here("'=' expected: a target with '?.' must be the only one")
	end
	while kind == COMMA do
		advance()
		local target = suffixed(false, false, true)
		if target.type ~= "Name" and target.type ~= "Index" then
			fail("variable expected as a target of the assignment", target.from, target.to)
		end
		check_assignment(target)
		if depth + size >= DEPTH_LIMIT then
			fail("more than " .. DEPTH_LIMIT .. " variable names", target.from, target.to)
		end
		size = size + 1
		targets[size] = target
	end
	if kind ~= EQUALS then
		-- A hole alone stands for statements: it is in the list as it is, with no statement around it.
		if has_holes and size == 1 and node_type == "Name" and byte(source, from) == 36 then
			return node
		end
		fail_expected(EQUALS)
	end
	advance()
	local values = expression_list()
	return { type = "Assign", from = from, to = last_to, targets = targets, values = values }
end

-- The statements by the kind of their first token. They are given its first byte, and return the node and whether it
-- must be the last one of its block.
local statement_of = {}

statement_of[LOCAL] = function(from)
	return local_statement(from, false)
end

statement_of[CONST] = function(from)
	local next_kind, next = peek()
	if is_name[next_kind] or next_kind == FUNCTION then
		return local_statement(from, true)
	end
	looked_at = next
	return call_or_assignment()
end

statement_of[IF] = function(from)
	local clauses, size = {}, 0
	local orelse
	repeat
		local clause_from = ends[token - 1] + 1
		advance()
		local test = expression(false)
		expect(THEN)
		local body = block(variable_count)
		local last = body[#body]
		local to = last and last.to > last_to and last.to or last_to
		size = size + 1
		clauses[size] = { type = "Clause", from = clause_from, to = to, test = test, body = body }
	until kind ~= ELSEIF
	if kind == ELSE then
		advance()
		orelse = block(variable_count)
	end
	expect(END, from)
	return { type = "If", from = from, to = last_to, clauses = clauses, orelse = orelse }
end

statement_of[WHILE] = function(from)
	advance()
	local test = expression(false)
	local body = loop_block(variable_count)
	return { type = "While", from = from, to = last_to, test = test, body = body }
end

statement_of[DO] = function(from)
	advance()
	local body = block(variable_count)
	expect(END, from)
	return { type = "Do", from = from, to = last_to, body = body }
end

statement_of[REPEAT] = function(from)
	advance()
	local outer = loop
	loop = "repeat"
	local body, test = block(variable_count, true, from)
	loop = outer
	return { type = "Repeat", from = from, to = last_to, body = body, test = test }
end

statement_of[FOR] = function(from)
	advance()
	local variables, outer_locals = variable_count, local_count
	local id = name_id()
	-- LuaJIT has three hidden locals before the variables of a loop.
	check_declaration(id.name, id, 3)
	if kind == EQUALS then
		advance()
		local start = expression(false)
		expect(COMMA)
		local limit, step = expression(false), nil
		if kind == COMMA then
			advance()
			step = expression(false)
		end
		local_count = level == 0 and local_count + 3 or local_count
		declare(id.name, false)
		local body = loop_block(variables)
		local_count = outer_locals
		return {
			type = "NumericFor", from = from, to = last_to, var = id, start = start, limit = limit, step = step,
			body = body,
		}
	elseif kind ~= COMMA and kind ~= IN then
		fail_here("'=' or 'in' expected")
	end
	local vars, size = { id }, 1
	while kind == COMMA do
		advance()
		id = name_id()
		check_declaration(id.name, id, 3 + size)
		size = size + 1
		vars[size] = id
	end
	expect(IN)
	local values = expression_list()
	local_count = level == 0 and local_count + 3 or local_count
	for index = 1, size do
		declare(vars[index].name, false)
	end
	local body = loop_block(variables)
	local_count = outer_locals
	return { type = "GenericFor", from = from, to = last_to, vars = vars, values = values, body = body }
end

statement_of[FUNCTION] = function(from)
	advance()
	local id = name_id()
	local target = { type = "Name", from = id.from, to = id.to, name = id.name }
	if upvalues and level == 0 then
		count_upvalue(id.name, id.from, id.to)
	end
	local method
	while kind == PERIOD or kind == COLON do
		local is_method = kind == COLON
		advance()
		local key = name_key()
		target = { type = "Index", from = id.from, to = key.to, object = target, key = key, named = true, safe = false }
		if is_method then
			method = key
			break
		end
	end
	check_assignment(target)
	local func = function_body(ends[token - 1] + 1, from, method)
	return {
		type = "FunctionDecl", from = from, to = last_to, target = target, method = method ~= nil, func = func,
	}
end

statement_of[RETURN] = function(from)
	advance()
	local values = (ends_block[kind] or kind == SEMICOLON) and {} or expression_list()
	return { type = "Return", from = from, to = last_to, values = values }, true
end

statement_of[BREAK] = function(from)
	if not loop then
		fail_here("no loop to break")
	end
	advance()
	return { type = "Break", from = from, to = last_to }, true
end

statement_of[CONTINUE] = function(from)
	local next_kind, next = peek()
	if not ends_block[next_kind] and next_kind ~= SEMICOLON then
		looked_at = next
		return call_or_assignment()
	elseif not loop then
		fail_here("no loop to continue")
	end
	advance()
	local node = { type = "Continue", from = from, to = last_to }
	if loop == "repeat" then
		jump_count = jump_count + 1
		jumps[jump_count] = { name = CONTINUE_JUMP, id = node, level = level, variables = variable_count }
	end
	return node, true
end

statement_of[GOTO] = function(from)
	local next_kind, next = peek()
	if not is_name[next_kind] then
		looked_at = next
		return call_or_assignment()
	end
	advance()
	local id = name_id()
	jump_count = jump_count + 1
	jumps[jump_count] = { name = id.name, id = id, level = level, variables = variable_count }
	return { type = "Goto", from = from, to = last_to, label = id }
end

statement_of[COLON_COLON] = function(from)
	advance()
	local id = name_id()
	local run = 0
	for index = label_start + 1, label_count do
		local label = labels[index]
		if label.name == id.name and label.level <= level then
			fail("duplicate label '" .. id.name .. "'", id.from, id.to)
		elseif label.open and label.level == level then
			run = run + 1
		end
	end
	if depth + run >= DEPTH_LIMIT then
		fail("more than " .. DEPTH_LIMIT .. " syntax levels", id.from, id.to)
	end
	expect(COLON_COLON)
	label_count, open_labels = label_count + 1, open_labels + 1
	labels[label_count] = {
		name = id.name, level = level, variables = variable_count, jumps = jump_count, open = true,
	}
	return { type = "Label", from = from, to = last_to, name = id }
end

-- Reads statements into `list` up to a token that ends the block. Annotations are read here without recursion, so
-- that they can be nested to any depth: `outside` is where to go on after the current one.
function statements(list)
	local size = 0
	local outside
	local ended = false
	while true do
		if pending then
			if ended then
				fail_pending("after the last statement of a block")
			end
			local opened = pending
			local node = {
				type = "Annotation", from = ends[opened - 1] + 1, to = ends[closing[opened]], level = level + 1,
				statements = {},
			}
			size = size + 1
			list[size] = node
			outside = {
				outside = outside, list = list, size = size, token = token, kind = kind, last_to = last_to,
				closed = closing[opened],
			}
			list, size = node.statements, 0
			token, pending, level = opened, nil, level + 1
			advance()
		elseif kind == SEMICOLON then
			advance()
		elseif kind == ANNOTATION_END and outside then
			list, size, token, kind, last_to = outside.list, outside.size, outside.token, outside.kind, outside.last_to
			level = level - 1
			local next = outside.closed + 1
			while next < token and kinds[next] ~= ANNOTATION do
				next = next + 1
			end
			pending = next < token and next or nil
			outside = outside.outside
		elseif ended or ends_block[kind] then
			if outside then
				fail_here(ended and "the end of the annotation expected after the last statement of a block"
					or "statement or the end of the annotation expected")
			end
			return
		else
			if open_labels > 0 and kind ~= COLON_COLON then
				close_labels(level)
			end
			local read = statement_of[kind] or call_or_assignment
			size = size + 1
			list[size], ended = read(ends[token - 1] + 1)
		end
	end
end

local function read_chunk()
	tokenize()
	token, last_to, pending, level, depth, looked_at = 0, 0, nil, 0, 0, nil
	advance()
	local body = {}
	enter()
	statements(body)
	if kind ~= END_OF_SOURCE then
		fail_here("the end of the source expected")
	end
	close_scope(0)
	local jump = jump_count > 0 and jumps[1]
	if jump then
		fail("undefined label '" .. jump.name .. "'", jump.id.from, jump.id.to)
	end
	return { type = "Chunk", from = 1, to = length, body = body, kinds = kinds, ends = ends }
end

-- Before a source is read, and after: nothing of it is kept here.
local function start(text)
	source, length = text, #text
	kinds, ends, count, closing = {}, { [0] = 0 }, 0, {}
	variable_count, variable_names, variable_levels, is_const, visible, shadowed = 0, {}, {}, {}, {}, {}
	jumps, jump_count, jump_start = {}, 0, 0
	labels, label_count, label_start, open_labels = {}, 0, 0, 0
	local_count, has_vararg, loop, upvalues = 0, true, false, false
end

local function finish()
	source, kinds, ends, closing = nil, nil, nil, nil
	variable_names, variable_levels, is_const, visible, shadowed, jumps, labels = nil, nil, nil, nil, nil, nil, nil
	upvalues = nil
end

local function parse(text)
	start(text)
	local ok, result = pcall(read_chunk)
	finish()
	if ok then
		return result
	elseif type(result) == "table" then
		return nil, result
	end
	error(result, 0)
end

-- The pattern as one expression, when it is one.
local function read_expression()
	tokenize()
	token, last_to, pending, level, depth, looked_at = 0, 0, nil, 0, 0, nil
	advance()
	local node = expression(false)
	if kind ~= END_OF_SOURCE then
		fail_here("the end of the pattern expected")
	end
	return { node = node, kinds = kinds, ends = ends }
end

-- read_pattern(source) -> { node, kinds, ends }, or nil and an error as parse() gives it: of the two ways to read it,
-- the one that got further.
-- A pattern is the language with one more kind of token, "hole": `$name` or `$$name`. A hole is read wherever a name
-- is, and is then the Name, Id or String that a name is there, whose text starts with "$"; and alone where a
-- statement is, where it is a Name in the list of statements. What a hole stands for is not decided here.
-- node: the expression, if the pattern is one; or else its only statement; or else a Chunk of its statements. A
-- pattern is read as if it stood in a loop of a function that takes `...`.
local function read_pattern(text)
	local result
	local ok
	-- What was wrong with it as an expression.
	local first
	for attempt = 1, 2 do
		start(text)
		loop = "loop"
		has_holes = true
		ok, result = pcall(attempt == 1 and read_expression or read_chunk)
		has_holes = false
		if ok then
			break
		elseif type(result) ~= "table" then
			result = { from = 1, to = #text, message = tostring(result) }
		end
		first = first or result
	end
	finish()
	if not ok then
		return nil, first.from >= result.from and first or result
	end
	if result.node then
		return result
	end
	local only = #result.body == 1 and result.body[1]
	return { node = only or result, kinds = result.kinds, ends = result.ends }
end

-- required(source) -> the values of the strings that `require` is called with outside of annotations, in source order. Only the tokens are
-- read: for a source that parse() reads, these are the first arguments of the Calls whose callee is the Name `require`, where they are Strings.
local function required(text)
	source, length = text, #text
	kinds, ends, count, closing = {}, { [0] = 0 }, 0, {}
	local ok, result = pcall(function()
		tokenize()
		level = 0
		-- The first token of code from `index` on.
		local function code_from(index)
			while (kinds[index] or END_OF_SOURCE) >= ANNOTATION do
				if kinds[index] == ANNOTATION then
					index = closing[index]
				end
				index = index + 1
			end
			return index
		end
		local values, before = {}, nil
		local at = code_from(1)
		while kinds[at] ~= END_OF_SOURCE do
			local following = code_from(at + 1)
			-- After these it is a key, and no variable.
			if kinds[at] == NAME and before ~= PERIOD and before ~= COLON and before ~= QUESTION_PERIOD
				and sub(source, ends[at - 1] + 1, ends[at]) == "require" then
				local is_open = kinds[following] == LEFT_PARENTHESIS
				local argument = is_open and code_from(following + 1) or following
				local after = kinds[code_from(argument + 1)]
				-- In parentheses the string can be a part of a longer expression.
				if (kinds[argument] == STRING or kinds[argument] == LONG_STRING) and (not is_open or after == RIGHT_PARENTHESIS or after == COMMA) then
					local from, to = ends[argument - 1] + 1, ends[argument]
					values[#values + 1] = kinds[argument] == STRING and short_string_value(from, to) or long_string_value(from, to)
				end
			end
			before, at = kinds[at], following
		end
		return values
	end)
	source, kinds, ends, closing = nil, nil, nil, nil
	if ok then
		return result
	end
	error(result, 0)
end

return {
	parse = parse, required = required, read_pattern = read_pattern, children = children, written = written,
	spelled = spelled, kind_names = kind_names,
}
