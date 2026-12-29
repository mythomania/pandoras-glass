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
local source_file = require("annotated_lua.source_file")

local match, sub, char, concat = string.match, string.sub, string.char, table.concat

-- The nodes as above. A hole of a pattern can stand among the statements, as a Name.
--: ChunkNode = { type = "Chunk", from = Number, to = Number, body = List(StatementNode), kinds = List(Number), ends = Map(Number, Number) }
--: IdNode = { type = "Id", from = Number, to = Number, name = String }
--: LocalNode = { type = "Local", from = Number, to = Number, names = List(IdNode), values = List(ExpressionNode), const = Boolean }
--: LocalFunctionNode = { type = "LocalFunction", from = Number, to = Number, name = IdNode, func = FunctionNode, const = Boolean }
--: FunctionDeclNode = { type = "FunctionDecl", from = Number, to = Number, target = NamedTargetNode, method = Boolean, func = FunctionNode }
--: AssignNode = { type = "Assign", from = Number, to = Number, targets = List(TargetNode), values = List(ExpressionNode) }
--: CompoundAssignNode = { type = "CompoundAssign", from = Number, to = Number, target = TargetNode, op = String, value = ExpressionNode }
--: CallStatementNode = { type = "CallStatement", from = Number, to = Number, call = CallExpression }
--: DoNode = { type = "Do", from = Number, to = Number, body = List(StatementNode) }
--: WhileNode = { type = "While", from = Number, to = Number, test = ExpressionNode, body = List(StatementNode) }
--: RepeatNode = { type = "Repeat", from = Number, to = Number, body = List(StatementNode), test = ExpressionNode }
--: ClauseNode = { type = "Clause", from = Number, to = Number, test = ExpressionNode, body = List(StatementNode) }
--: IfNode = { type = "If", from = Number, to = Number, clauses = List(ClauseNode), orelse = Optional(List(StatementNode)) }
--: NumericForNode = { type = "NumericFor", from = Number, to = Number, var = IdNode, start = ExpressionNode, limit = ExpressionNode, step = Optional(ExpressionNode), body = List(StatementNode) }
--: GenericForNode = { type = "GenericFor", from = Number, to = Number, vars = List(IdNode), values = List(ExpressionNode), body = List(StatementNode) }
--: ReturnNode = { type = "Return", from = Number, to = Number, values = List(ExpressionNode) }
--: BreakNode = { type = "Break", from = Number, to = Number }
--: ContinueNode = { type = "Continue", from = Number, to = Number }
--: GotoNode = { type = "Goto", from = Number, to = Number, label = IdNode }
--: LabelNode = { type = "Label", from = Number, to = Number, name = IdNode }
--: AnnotationNode = { type = "Annotation", from = Number, to = Number, level = Number, statements = List(StatementNode) }
--: NilNode = { type = "Nil", from = Number, to = Number }
--: TrueNode = { type = "True", from = Number, to = Number }
--: FalseNode = { type = "False", from = Number, to = Number }
--: VarargNode = { type = "Vararg", from = Number, to = Number }
--: NameNode = { type = "Name", from = Number, to = Number, name = String }
--: StringNode = { type = "String", from = Number, to = Number, value = String }
--: NumberNode = { type = "Number", from = Number, to = Number, value = Number, suffix = Optional(String) }
--: FunctionNode = { type = "Function", from = Number, to = Number, params = List(IdNode), vararg = Boolean, body = List(StatementNode), arrow = Boolean }
--: ItemNode = { type = "Item", from = Number, to = Number, key = Optional(ExpressionNode), value = ExpressionNode, named = Optional(Boolean) }
--: TableNode = { type = "Table", from = Number, to = Number, items = List(ItemNode) }
--: BinaryNode = { type = "Binary", from = Number, to = Number, op = String, left = ExpressionNode, right = ExpressionNode }
--: UnaryNode = { type = "Unary", from = Number, to = Number, op = String, operand = ExpressionNode }
--: TernaryNode = { type = "Ternary", from = Number, to = Number, test = ExpressionNode, yes = ExpressionNode, no = ExpressionNode }
--: ParenNode = { type = "Paren", from = Number, to = Number, expr = ExpressionNode }
--: IndexNode = { type = "Index", from = Number, to = Number, object = ExpressionNode, key = ExpressionNode, named = Boolean, safe = Boolean }
--: CallNode = { type = "Call", from = Number, to = Number, callee = ExpressionNode, args = List(ExpressionNode), safe = Boolean }
--: MethodCallNode = { type = "MethodCall", from = Number, to = Number, object = ExpressionNode, method = StringNode, args = List(ExpressionNode), safe = Boolean, safe_method = Boolean }
--: ChainNode = { type = "Chain", from = Number, to = Number, expr = ExpressionNode }
--: ExpressionNode = OneOf(NilNode, TrueNode, FalseNode, VarargNode, NameNode, StringNode, NumberNode, FunctionNode, TableNode, BinaryNode, UnaryNode, TernaryNode, ParenNode, IndexNode, CallNode, MethodCallNode, ChainNode)
--: StatementNode = OneOf(LocalNode, LocalFunctionNode, FunctionDeclNode, AssignNode, CompoundAssignNode, CallStatementNode, DoNode, WhileNode, RepeatNode, IfNode, NumericForNode, GenericForNode, ReturnNode, BreakNode, ContinueNode, GotoNode, LabelNode, AnnotationNode, NameNode)
--: Suffixed = OneOf(NameNode, ParenNode, IndexNode, CallNode, MethodCallNode, FunctionNode)
--: NamedTargetNode = OneOf(NameNode, IndexNode)
--: TargetNode = OneOf(NameNode, IndexNode, ChainNode)
--: CallExpression = OneOf(CallNode, MethodCallNode, ChainNode)
--: SyntaxMistake = { from = Number, to = Number, message = String, places = Optional(List(source_file.CodePlace)) }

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
--: is(kind_of, Map(String, Number))
for kind, name in ipairs(kind_names) do
	kind_of[name] = kind
end
local function kind_called(name)
	return (assert(kind_of[name], name))
end
--: is_function(kind_called, { String }, { Number })

local AND, BREAK, CONST, CONTINUE = kind_called("and"), kind_called("break"), kind_called("const"), kind_called("continue")
local DO, ELSE, ELSEIF, END = kind_called("do"), kind_called("else"), kind_called("elseif"), kind_called("end")
local FALSE, FOR, FUNCTION, GOTO = kind_called("false"), kind_called("for"), kind_called("function"), kind_called("goto")
local IF, IN, LOCAL, NIL = kind_called("if"), kind_called("in"), kind_called("local"), kind_called("nil")
local REPEAT, RETURN, THEN = kind_called("repeat"), kind_called("return"), kind_called("then")
local TRUE, UNTIL, WHILE = kind_called("true"), kind_called("until"), kind_called("while")
local HYPHEN, NUMBER_SIGN, BAR, BAR_BAR, TILDE = kind_called("-"), kind_called("#"), kind_called("|"), kind_called("||"), kind_called("~")
local QUESTION, QUESTION_PERIOD, ARROW = kind_called("?"), kind_called("?."), kind_called("->")
local EQUALS, TILDE_EQUALS = kind_called("="), kind_called("~=")
local LEFT_PARENTHESIS, RIGHT_PARENTHESIS = kind_called("("), kind_called(")")
local LEFT_BRACE, RIGHT_BRACE, LEFT_BRACKET, RIGHT_BRACKET = kind_called("{"), kind_called("}"), kind_called("["), kind_called("]")
local SEMICOLON, COLON, COLON_COLON, COMMA = kind_called(";"), kind_called(":"), kind_called("::"), kind_called(",")
local PERIOD, PERIOD_PERIOD, PERIOD_PERIOD_PERIOD = kind_called("."), kind_called(".."), kind_called("...")
local NAME, NUMBER, STRING, LONG_STRING = kind_called("name"), kind_called("number"), kind_called("string"), kind_called("long_string")
local HOLE = kind_called("hole")
local MALFORMED_NUMBER, UNFINISHED_STRING = kind_called("malformed_number"), kind_called("unfinished_string")
local INVALID_ESCAPE, MALFORMED_LONG_STRING = kind_called("invalid_escape"), kind_called("malformed_long_string")
local UNFINISHED_LONG_STRING = kind_called("unfinished_long_string")
local UNFINISHED_LONG_COMMENT = kind_called("unfinished_long_comment")
local MALFORMED_LINE_DIRECTIVE, UNEXPECTED_BYTE = kind_called("malformed_line_directive"), kind_called("unexpected_byte")
local ANNOTATION_END, END_OF_SOURCE = kind_called("annotation_end"), kind_called("end_of_source")
local ANNOTATION, ANNOTATION_LINE, WHITESPACE = kind_called("annotation"), kind_called("annotation_line"), kind_called("whitespace")
local COMMENT, LONG_COMMENT, LINE_DIRECTIVE = kind_called("comment"), kind_called("long_comment"), kind_called("line_directive")
local FIRST_LINE, BYTE_ORDER_MARK = kind_called("first_line"), kind_called("byte_order_mark")

-- The source being read and its tokens. closing[i] is the "annotation_end" of the "annotation" at token i.
local source, length = "", 0
local kinds, ends, count = {}, {}, 0
local closing = {}
--: is(kinds, List(Number)); is(ends, Map(Number, Number)); is(closing, Map(Number, Number))
-- The annotation level of the code being read, by the tokenizer and later by the parser.
local level = 0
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

-- The byte there, or -1 outside of the source.
--: ReadToken = Function({ Number }, { Number, Number })
local function byte_at(position)
	return byte(source, position) or -1
end
--: is_function(byte_at, { Number }, { Number })
-- The last byte of a token.
local function end_of(index)
	return ends[index] or 0
end
--: is_function(end_of, { Number }, { Number })

do
	local function byte_in(text, index)
		return byte(text, index) or -1
	end
	--: is_function(byte_in, { String, Number }, { Number })

	local LINE_FEED_BYTE, CARRIAGE_RETURN_BYTE = 10, 13
	local QUOTATION_MARK_BYTE, APOSTROPHE_BYTE, BACKSLASH_BYTE, NUMBER_SIGN_BYTE, HYPHEN_BYTE = 34, 39, 92, 35, 45
	local PERIOD_BYTE, COLON_BYTE, UNDERSCORE_BYTE, EQUALS_BYTE = 46, 58, 95, 61
	local LEFT_BRACKET_BYTE, LEFT_BRACE_BYTE, RIGHT_BRACE_BYTE = 91, 123, 125
	local EXCLAMATION_MARK_BYTE, PLUS_BYTE, GREATER_THAN_BYTE = 33, 43, 62
	local ZERO_BYTE, LOWER_E_BYTE, LOWER_P_BYTE = 48, 101, 112
	local LOWER_U_BYTE, LOWER_X_BYTE, LOWER_Z_BYTE = 117, 120, 122
	local DOLLAR_BYTE = 36

	local function bytes_of(text)
		local set = {}
		--: is(set, Set(Number))
		for index = 1, #text do
			set[byte_in(text, index)] = true
		end
		return set
	end
	--: is_function(bytes_of, { String }, { Set(Number) })
	local is_digit = bytes_of("0123456789")
	local is_blank = bytes_of(" \t\v\f")
	local is_whitespace = bytes_of(" \t\v\f\n\r")
	local is_name_byte = bytes_of("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ_0123456789")
	for value = 128, 255 do
		is_name_byte[value] = true
	end
	local hexadecimal_value = {}
	for value = 0, 15 do
		hexadecimal_value[byte_in("0123456789abcdef", value + 1)] = value
		hexadecimal_value[byte_in("0123456789ABCDEF", value + 1)] = value
	end
	local escaped = {
		a = "\a", b = "\b", f = "\f", n = "\n", r = "\r", t = "\t", v = "\v", ["\\"] = "\\", ['"'] = '"', ["'"] = "'",
	}
	local is_character_escape = {}
	for letter in pairs(escaped) do
		is_character_escape[byte_in(letter, 1)] = true
	end
	local keyword = {}
	--: is(keyword, Map(String, Number))
	for kind, name in ipairs(kind_names) do
		if kind >= AND and kind <= WHILE then
			keyword[name] = kind
		end
	end

	-- A "#" here is not the start of a line for LuaJIT, although a line end is before it.
	local after_first_line
	local has_carriage_return

	-- The functions below that read a token are given its first byte, and return its kind and last byte.

	local function word(from)
		local to = from
		while is_name_byte[byte_at(to + 1)] do
			to = to + 1
		end
		return keyword[sub(source, from, to)] or NAME, to
	end
	--: is(word, ReadToken)

	local function whitespace(from)
		local to = from
		while is_whitespace[byte_at(to + 1)] do
			to = to + 1
		end
		return WHITESPACE, to
	end
	--: is(whitespace, ReadToken)

	-- The last byte before the next line end or the end of the source.
	local function line_last(from)
		if not has_carriage_return then
			return (find(source, "\n", from, true) or length + 1) - 1
		end
		return (find(source, "[\r\n]", from) or length + 1) - 1
	end

	function after_line_end(position)
		local one, other = byte_at(position), byte_at(position + 1)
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
			while is_blank[byte_at(marker)] do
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
		local digits = (base == 16 and match(rest, "^[%x.]*") or match(rest, "^[%d.]*")) or ""
		local suffix = sub(rest, #digits + 1)
		local whole, fraction = match(digits, "^(%w*)%.?(%w*)$")
		if not whole or not fraction or whole .. fraction == "" then
			return false
		end
		local has_period = find(digits, ".", 1, true)
		local significant = match(whole .. fraction, "^0*(.*)") or ""
		if base == 2 and (has_period or #significant > 64 or find(significant, "[^01]")) then
			return false
		end
		local exponent, after = nil, nil
		if base == 16 then
			exponent, after = match(suffix, "^p[+-]?(%d+)(.*)")
		else
			exponent, after = match(suffix, "^e[+-]?(%d+)(.*)")
		end
		if exponent and after and base ~= 2 then
			if #(match(exponent, "^0*(.*)") or "") > 7 or assert(tonumber(exponent)) >= 2 ^ 20 then
				return false
			end
			suffix = after
		end
		if significant ~= "" and #(match(fraction, "^(.-)0*$") or "") >= 2 ^ 20 then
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
		while is_digit[byte_at(position)] do
			position = position + 1
		end
		local next = byte_at(position)
		if not is_name_byte[next] and next ~= PERIOD_BYTE then
			return NUMBER, position - 1
		end
		position = from
		if byte_at(position) == PERIOD_BYTE then
			position = position + 1
		end
		-- What LuaJIT takes for a number, valid or not: a sign belongs to it after the mark of an exponent.
		local mark, last = LOWER_E_BYTE, nil
		if byte_at(position) == ZERO_BYTE then
			repeat
				position = position + 1
				last = byte_at(position)
			until last ~= UNDERSCORE_BYTE
			if last == LOWER_X_BYTE or last == LOWER_X_BYTE - 32 then
				mark = LOWER_P_BYTE
			end
		end
		while true do
			next = byte_at(position)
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
	--: is(number, ReadToken)

	-- The last byte of the escape whose backslash is at `position`. Nothing when it is none, and then whether the
	-- string ends there because its annotation or the source does.
	local function escape(position)
		local second = byte_at(position + 1)
		if is_character_escape[second] then
			return position + 1
		elseif second < 0 then
			return nil, true
		elseif second == LINE_FEED_BYTE or second == CARRIAGE_RETURN_BYTE then
			local after = next_line(position + 1)
			if not after then
				return nil, true
			end
			return after - 1
		elseif second == LOWER_X_BYTE then
			if hexadecimal_value[byte_at(position + 2)] and hexadecimal_value[byte_at(position + 3)] then
				return position + 3
			end
			return nil
		elseif second == LOWER_Z_BYTE then
			position = position + 2
			while true do
				local next = byte_at(position)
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
			if byte_at(position + 2) ~= LEFT_BRACE_BYTE then
				return nil
			end
			position = position + 3
			local value = 0
			repeat
				local digit = hexadecimal_value[byte_at(position)]
				if not digit then
					return nil
				end
				value = value * 16 + digit
				if value >= 0x110000 then
					return nil
				end
				position = position + 1
			until byte_at(position) == RIGHT_BRACE_BYTE
			if value >= 0xD800 and value < 0xE000 then
				return nil
			end
			return position
		elseif is_digit[second] then
			local digits = match(source, "^%d%d?%d?", position + 1) or ""
			if assert(tonumber(digits)) > 255 then
				return nil
			end
			return position + #digits
		end
		return nil
	end

	-- Also returns where the first invalid escape is.
	local function short_string(from)
		local quote = byte_at(from)
		local position = from + 1
		local invalid
		while true do
			local next = byte_at(position)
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
			elseif next < 0 or next == LINE_FEED_BYTE or next == CARRIAGE_RETURN_BYTE then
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
		while byte_at(position) == EQUALS_BYTE do
			position = position + 1
		end
		if byte_at(position) == LEFT_BRACKET_BYTE then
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
		elseif last and last > from then
			return MALFORMED_LONG_STRING, last
		end
		return LEFT_BRACKET, from
	end
	--: is(left_bracket, ReadToken)

	local function hyphen(from)
		local second = byte_at(from + 1)
		if second == GREATER_THAN_BYTE then
			return ARROW, from + 1
		elseif second ~= HYPHEN_BYTE then
			return HYPHEN, from
		end
		local third = byte_at(from + 2)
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
	--: is(hyphen, ReadToken)

	local function period(from)
		local second, third = byte_at(from + 1), byte_at(from + 2)
		if is_digit[second] then
			return number(from)
		elseif second ~= PERIOD_BYTE then
			return PERIOD, from
		elseif third ~= PERIOD_BYTE then
			return PERIOD_PERIOD, from + 1
		end
		return PERIOD_PERIOD_PERIOD, from + 2
	end
	--: is(period, ReadToken)

	-- A "#" at the start of a line is a line number directive when a digit follows.
	local function number_sign(from)
		local previous = byte_at(from - 1)
		local starts_line = from == 1 or previous == LINE_FEED_BYTE or previous == CARRIAGE_RETURN_BYTE
			or kinds[1] == BYTE_ORDER_MARK and from == end_of(1) + 1
		if not starts_line or from == after_first_line then
			return NUMBER_SIGN, from
		end
		local line, position = match(source, "^#[ \t]*(%d+)[ \t]*()", from)
		if not line or not position then
			return NUMBER_SIGN, from
		end
		local valid = true
		-- LuaJIT compares what it has read so far, before each further digit.
		if #line > 1 and assert(tonumber((sub(line, 1, -2)))) >= (0x7fffff00 - 9) / 10 - (0x7fffff00 - 9) / 10 % 1 then
			valid = false
		end
		if byte_at(position) == QUOTATION_MARK_BYTE then
			local kind, to = short_string(position)
			valid = valid and kind == STRING and not find(sub(source, position, to), "[\r\n]")
			position = match(source, "^[ \t]*()", to + 1) or to + 1
		end
		local last = line_last(position)
		if not valid or last >= position then
			return MALFORMED_LINE_DIRECTIVE, last
		elseif last == length then
			return LINE_DIRECTIVE, last
		end
		return LINE_DIRECTIVE, after_line_end(last + 1) - 1
	end
	--: is(number_sign, ReadToken)

	local function unexpected_byte(from)
		return UNEXPECTED_BYTE, from
	end
	--: is(unexpected_byte, ReadToken)

	-- symbols[b]: the kinds of the symbols that start with byte b, the longest first.
	local symbols = {}
	--: is(symbols, Map(Number, List(Number)))
	for kind, text in ipairs(kind_names) do
		if kind >= kind_called("+") and kind <= PERIOD_PERIOD_PERIOD then
			local first = byte_in(text, 1)
			local same, place = symbols[first] or {}, 1
			for index, other in ipairs(same) do
				if #(kind_names[other] or "") > #text then
					place = index + 1
				end
			end
			table.insert(same, place, kind)
			symbols[first] = same
		end
	end

	local function symbol_reader(same)
		local one, two, three = same[1], same[2], same[3]
		if not one then
			return unexpected_byte
		elseif not two then
			return function(from)
				return one, from
			end
		end
		-- "~>>" is the only symbol of three bytes that is read here; "~>" alone is none.
		local name_of_one, name_of_two = kind_names[one] or "", kind_names[two] or ""
		if #name_of_one == 3 then
			return function(from)
				local second, third = byte_at(from + 1), byte_at(from + 2)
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
		local second_of_one = byte_in(name_of_one, 2)
		if not three then
			local function one_of_two(from)
				if byte_at(from + 1) == second_of_one then
					return one, from + 1
				end
				return two, from
			end
			--: is(one_of_two, ReadToken)
			return one_of_two
		end
		local second_of_two = byte_in(name_of_two, 2)
		local function one_of_three(from)
			local second = byte_at(from + 1)
			if second == second_of_one then
				return one, from + 1
			elseif second == second_of_two then
				return two, from + 1
			end
			return three, from
		end
		--: is(one_of_three, ReadToken)
		return one_of_three
	end
	--: is_function(symbol_reader, { List(Number) }, { ReadToken })

	-- In a pattern, `$` or `$$` with the name after it is a hole. Anywhere else no token starts with "$".
	local function dollar(from)
		if not has_holes then
			return UNEXPECTED_BYTE, from
		end
		local to = byte_at(from + 1) == DOLLAR_BYTE and from + 1 or from
		if not is_name_byte[byte_at(to + 1)] then
			return UNEXPECTED_BYTE, from
		end
		repeat
			to = to + 1
		until not is_name_byte[byte_at(to + 1)]
		return HOLE, to
	end
	--: is(dollar, ReadToken)

	-- The function that reads the token starting with each byte.
	local function string_token(from)
		local kind, to = short_string(from)
		return kind, to
	end
	--: is(string_token, ReadToken)
	local read_token = {}
	--: is(read_token, Map(Number, ReadToken))
	for value = 0, 255 do
		local same = symbols[value]
		if is_digit[value] then
			read_token[value] = number
		elseif is_name_byte[value] then
			read_token[value] = word
		elseif is_whitespace[value] then
			read_token[value] = whitespace
		elseif same then
			read_token[value] = symbol_reader(same)
		else
			read_token[value] = unexpected_byte
		end
	end
	read_token[QUOTATION_MARK_BYTE], read_token[APOSTROPHE_BYTE] = string_token, string_token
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
		--: is(open, List(Number))
		level = 1
		while level > 0 do
			local next = byte_at(position)
			if next < 0 or next == LINE_FEED_BYTE or next == CARRIAGE_RETURN_BYTE then
				local found, after = 0, position
				if next >= 0 then
					found, after = markers(after_line_end(position), level)
				end
				while level > found do
					add(ANNOTATION_END, position - 1)
					closing[open[level] or 0] = count
					level = level - 1
				end
				if found > 0 then
					position = after_line_end(position)
					while position < after do
						while is_blank[byte_at(position)] do
							position = position + 1
						end
						if position - 1 > end_of(count) then
							add(WHITESPACE, position - 1)
						end
						add(ANNOTATION_LINE, position + 2)
						position = position + 3
					end
				end
			elseif is_blank[next] then
				repeat
					position = position + 1
				until not is_blank[byte_at(position)]
				add(WHITESPACE, position - 1)
			else
				local kind, to = (read_token[next] or unexpected_byte)(position)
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
		if byte_at(position) == NUMBER_SIGN_BYTE and byte_at(position + 1) == EXCLAMATION_MARK_BYTE then
			local last = line_last(position)
			position = last == length and length + 1 or after_line_end(last + 1)
			after_first_line = position
			add(FIRST_LINE, position - 1)
		end
		while position <= length do
			local kind, to = (read_token[byte_at(position)] or unexpected_byte)(position)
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
			local last = assert((escape(backslash)), "an escape that the tokenizer accepted")
			local value = escaped[letter]
			if value then
				parts[#parts + 1] = value
			elseif letter == "x" then
				parts[#parts + 1] = char(assert(tonumber(sub(source, backslash + 2, last), 16)))
			elseif letter == "u" then
				parts[#parts + 1] = utf8(assert(tonumber(sub(source, backslash + 3, last - 1), 16)))
			elseif letter == "\n" or letter == "\r" then
				parts[#parts + 1] = "\n"
			elseif letter ~= "z" then
				parts[#parts + 1] = char(assert(tonumber((sub(source, backslash + 1, last)))))
			end
			position = last + 1
			backslash = find(source, "\\", position, true)
		end
		parts[#parts + 1] = sub(source, position, to - 1)
		return concat(parts)
	end

	function long_string_value(from, to)
		local equals = long_bracket_level(from) or 0
		local position, last = from + equals + 2, to - equals - 2
		local parts = {}
		local first_line_last = line_last(position)
		if first_line_last + 1 == position and position <= last then
			position = next_line(position) or last + 1
		end
		while true do
			local line_to = line_last(position)
			if line_to >= last then
				parts[#parts + 1] = sub(source, position, last)
				return concat(parts, "\n")
			end
			parts[#parts + 1] = sub(source, position, line_to)
			position = next_line(line_to + 1) or last + 1
		end
	end
end

---------------------------------------------------------------------------------------------------------------------
-- Rules on names, that LuaJIT enforces while it parses

local fail
-- What `fail` was called with. Where that is not nil, reading ended there.
local mistake = nil --: is(mistake, Optional(SyntaxMistake))

-- The variables in scope at this point, outermost first. Variables of all levels are here.
--   visible[name] is the last one with that name, and shadowed[i] the one before variable i.
local variable_count, variable_names, variable_levels, is_const, visible, shadowed = 0, {}, {}, {}, {}, {}
--: is(variable_names, Map(Number, String)); is(variable_levels, Map(Number, Number)); is(is_const, Map(Number, Boolean)); is(visible, Map(String, Number)); is(shadowed, Map(Number, Number))
-- The gotos of the function that have no label yet, and the labels in scope. Each scope has those after its start.
-- A goto is { name, id, level, variables = number of variables in scope }, or nil once it has its label.
--: JumpNode = OneOf(IdNode, ContinueNode)
--: Jump = { name = String, id = JumpNode, level = Number, variables = Number }
local jumps, jump_count, jump_start = {}, 0, 0
--: is(jumps, Map(Number, Jump))
-- A label is { name, level, variables, jumps = jump_count there, open = nothing but labels has followed yet }.
--: LabelInScope = { name = String, level = Number, variables = Number, jumps = Number, open = Boolean }
local labels, label_count, label_start, open_labels = {}, 0, 0, 0
--: is(labels, Map(Number, LabelInScope))
-- The name of the jumps that a `continue` in a `repeat` makes to its `until`.
local CONTINUE_JUMP = ""

-- Of the function being read: the number of level 0 locals, whether it has `...`, and the innermost loop: "loop", "repeat" or "".
local local_count, has_vararg, loop = 0, false, ""
-- Upvalues are only counted where there can be too many: { count, outer, below, is_counted_here[variable] }, or nil.
-- Variables up to `below` are outside of the function.
--: CountedUpvalues = { count = Number, outer = Optional(CountedUpvalues), below = Number, is_counted_here = Set(Number) }
local upvalues = nil --: is(upvalues, Optional(CountedUpvalues))

local function level_of(variable)
	return variable_levels[variable] or 0
end
--: is_function(level_of, { Number }, { Number })

local LOCAL_LIMIT, UPVALUE_LIMIT, DEPTH_LIMIT = 200, 60, 200

-- Checks that `id` may be declared, as the one after `earlier` others of the same statement.
local function check_declaration(name, id, earlier)
	local variable = visible[name]
	while variable do
		if is_const[variable] and level_of(variable) <= level then
			fail("attempt to re-declare const variable '" .. name .. "'", id.from, id.to)
		end
		variable = shadowed[variable]
	end
	if level == 0 and local_count + earlier >= LOCAL_LIMIT then
		fail("more than " .. LOCAL_LIMIT .. " local variables in one function", id.from, id.to)
	end
end
--: is_function(check_declaration, { String, OneOf(IdNode, StringNode), Number }, {})

local function declare(name, const)
	variable_count = variable_count + 1
	variable_names[variable_count] = name
	variable_levels[variable_count] = level
	is_const[variable_count] = const
	shadowed[variable_count] = visible[name]
	visible[name] = variable_count
	if level == 0 then
		local_count = local_count + 1
	end
end

-- The variable that `name` means at this level, or nothing.
local function lookup(name)
	local variable = visible[name]
	while variable and level_of(variable) > level do
		variable = shadowed[variable]
	end
	return variable
end

local function check_assignment(target)
	if target.type ~= "Name" then
		return
	end
	local variable = lookup(target.name)
	if variable and is_const[variable] then
		fail("attempt to assign to const variable '" .. target.name .. "'", target.from, target.to)
	end
end
--: is_function(check_assignment, { OneOf(Suffixed, ChainNode) }, {})

local function count_upvalue(name, from, to)
	local variable = lookup(name)
	local owner = upvalues
	while variable and owner and variable <= owner.below and not owner.is_counted_here[variable] do
		if owner.count >= UPVALUE_LIMIT then
			fail("more than " .. UPVALUE_LIMIT .. " upvalues in one function", from, to)
		end
		owner.count = owner.count + 1
		owner.is_counted_here[variable] = true
		owner = owner.outer
	end
end

-- Gives the gotos before it to a label.
local function resolve_label(label)
	for index = jump_start + 1, label.jumps do
		local jump = jumps[index]
		if jump and jump.name == label.name and jump.level >= label.level then
			for variable = jump.variables + 1, label.variables do
				if level_of(variable) <= jump.level then
					fail((jump.name ~= CONTINUE_JUMP and "goto '" .. jump.name .. "'" or "continue") .. " jumps into the scope of local '"
						.. (variable_names[variable] or "") .. "'", jump.id.from, jump.id.to)
				end
			end
			jumps[index] = nil
		end
	end
end
--: is_function(resolve_label, { LabelInScope }, {})

-- A statement of `at_level` follows the open labels of that level and higher ones.
local function close_labels(at_level)
	for index = label_start + 1, label_count do
		local label = labels[index]
		if label and label.open and label.level >= at_level then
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
			local is_resolved = false
			for place = label_start + 1, jump and label_count or 0 do
				local label = labels[place]
				if jump and label and label.name == jump.name and label.level <= jump.level then
					is_resolved = true
					break
				end
			end
			if jump and not is_resolved then
				kept = kept + 1
				jumps[kept] = jump
				jump.variables = variables
			end
		end
		jump_count = kept
	end
	label_count = label_start
	for variable = variable_count, variables + 1, -1 do
		visible[variable_names[variable] or ""] = shadowed[variable]
	end
	variable_count = variables
end

---------------------------------------------------------------------------------------------------------------------
-- Parser

-- The current token and its kind, and the last byte of the token before it.
local token, kind, last_to = 0, END_OF_SOURCE, 0
-- The bytes of the current token.
local token_from, token_to = 1, 0
-- The first annotation between the token before and the current one, when it has not been read.
local pending = nil --: is(pending, Optional(Number))
-- LuaJIT's count of nested blocks and expressions.
local depth = 0
-- A "(" that LuaJIT has looked ahead to, and therefore takes to be on the same line as the token before it.
local looked_at = 0

local function set_of(names)
	local set = {}
	--: is(set, Set(Number))
	for _, name in ipairs(names) do
		set[kind_called(name)] = true
	end
	return set
end
--: is_function(set_of, { List(String) }, { Set(Number) })
local is_name = set_of({ "name", "goto", "continue", "const", "hole" })
local ends_block = set_of({ "else", "elseif", "end", "until", "end_of_source", "annotation_end" })
local compound = set_of({ "+", "-", "*", "/", "%", "&", "|", "~", "<<", ">>", "~>>", ".." })

local left_priority, right_priority, binary_operator = {}, {}, {}
--: is(left_priority, Map(Number, Number)); is(right_priority, Map(Number, Number)); is(binary_operator, Map(Number, String))
for priority, names in ipairs({
	{ "or", "||", "??" }, { "and", "&&" }, { "<", ">", "<=", ">=", "~=", "!=", "==" }, { "|" }, { "~" }, { "&" },
	{ "<<", ">>", "~>>" }, {}, { ".." }, { "+", "-" }, { "*", "/", "%" }, {}, {}, { "^" },
}) do
	for _, name in ipairs(names) do
		local right_associative = name == ".." or name == "^"
		local operator_kind = kind_called(name)
		left_priority[operator_kind] = priority
		right_priority[operator_kind] = right_associative and priority - 1 or priority
		binary_operator[operator_kind] = name
	end
end
binary_operator[BAR_BAR], binary_operator[kind_called("&&")], binary_operator[kind_called("!=")] = "or", "and", "~="
local UNARY_PRIORITY = 12
local unary_operator = {
	[kind_called("not")] = "not", [kind_called("!")] = "not", [HYPHEN] = "-", [NUMBER_SIGN] = "#", [TILDE] = "~",
}

-- The word or the bracket that starts there.
local function opened(opener)
	return match(source, "^[%w_]+", opener) or sub(source, opener, opener)
end

-- opener?: the first byte of what is still open
function fail(message, from, to, opener)
	mistake = { from = from, to = to, message = message, places = opener and {
		{ from = opener, to = opener + #opened(opener) - 1, text = "opened here" } } or nil }
	error(message, 0)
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
	local from, to = token_from, token_to
	local wrong = malformed[kind]
	if kind == INVALID_ESCAPE then
		from = invalid_escape_at(from) or from
		to = from
	end
	if wrong then
		fail(wrong, from, to, opener)
	elseif kind == END_OF_SOURCE then
		message = message .. " near the end of the source"
	elseif kind == ANNOTATION_END then
		message = message .. " near the end of the annotation"
	else
		message = message .. " near '" .. (match(sub(source, from, from + 39 < to and from + 39 or to), "^[^\r\n]*") or "") .. "'"
	end
	fail(message, from, to, opener)
end

local function fail_expected(expected, opener)
	local name = kind_names[expected] or ""
	if opener then
		fail_here("'" .. name .. "' expected to close '" .. opened(opener) .. "'", opener)
	end
	fail_here("'" .. name .. "' expected")
end

local function fail_pending(where, first)
	fail("statement expected: an annotation cannot stand " .. where, end_of(first - 1) + 1, end_of(closing[first] or first))
end

local function advance()
	if pending then
		fail_pending("in the middle of a statement", pending)
	end
	last_to = token_to
	local next = token + 1
	local next_kind = kinds[next] or END_OF_SOURCE
	while next_kind >= ANNOTATION do
		if next_kind == ANNOTATION then
			pending = pending or next
			next = closing[next] or next
		end
		next = next + 1
		next_kind = kinds[next] or END_OF_SOURCE
	end
	token, kind = next, next_kind
	token_from, token_to = end_of(next - 1) + 1, ends[next] or length
end

-- The kind of the token after the current one, and which token it is.
local function peek()
	local next = token + 1
	local next_kind = kinds[next] or END_OF_SOURCE
	while next_kind >= ANNOTATION do
		if next_kind == ANNOTATION then
			next = closing[next] or next
		end
		next = next + 1
		next_kind = kinds[next] or END_OF_SOURCE
	end
	return next_kind, next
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
		fail("more than " .. DEPTH_LIMIT .. " syntax levels", token_from, token_to)
	end
end

-- Whether LuaJIT takes the current token to be on the same line as the token before it.
local function on_same_line()
	local from = token_from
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
			if kinds[index] == LINE_DIRECTIVE and end_of(index) < position then
				local line = tonumber(match(source, "^#[ \t]*(%d+)", end_of(index - 1) + 1)) or 0
				return line + line_ends(end_of(index) + 1, position), index
			end
		end
		return 1 + line_ends(1, position), 0
	end
	local line, directive = line_at(from, token - 1)
	return end_of(directive) > last_to and line == line_at(last_to + 1, directive - 1)
end

local expression, block, table_constructor

local function name_id()
	if not is_name[kind] then
		fail_here("<name> expected")
	end
	local from, to = token_from, token_to
	advance()
	return { type = "Id", from = from, to = to, name = sub(source, from, to) }
end
--: is_function(name_id, {}, { IdNode })

local function name_key()
	if not is_name[kind] then
		fail_here("<name> expected")
	end
	local from, to = token_from, token_to
	advance()
	return { type = "String", from = from, to = to, value = sub(source, from, to) }
end
--: is_function(name_key, {}, { StringNode })

local function string_node()
	local from, to = token_from, token_to
	local value = kind == STRING and short_string_value(from, to) or long_string_value(from, to)
	advance()
	return { type = "String", from = from, to = to, value = value }
end
--: is_function(string_node, {}, { StringNode })

local function number_node()
	local from, to = token_from, token_to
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
		value = assert(tonumber(digits))
	end
	advance()
	return { type = "Number", from = from, to = to, value = value, suffix = suffix }
end
--: is_function(number_node, {}, { NumberNode })

local function expression_list()
	local list, size = { expression(false) }, 1
	while kind == COMMA do
		advance()
		size = size + 1
		list[size] = expression(false)
	end
	return list
end
--: is_function(expression_list, {}, { List(ExpressionNode) })

-- What parameters and body of a function share: read(...) is called with the state of a new function, and what it
-- returns is put in the Function node.
--: FunctionState = { opener = Optional(Number), method = Optional(StringNode), no_colon = Optional(Boolean), id = Optional(IdNode) }
--: ReadFunction = Function({ FunctionState }, { List(IdNode), List(StatementNode) })
local function in_function(read, from, arrow, parameter)
	local outer_locals, outer_vararg, outer_loop, outer_upvalues = local_count, has_vararg, loop, upvalues
	local outer_jumps, outer_labels, outer_open = jump_start, label_start, open_labels
	local_count, has_vararg, loop = 0, false, ""
	jump_start, label_start, open_labels = jump_count, label_count, 0
	upvalues = level == 0 and variable_count > UPVALUE_LIMIT
		and { count = 0, below = variable_count, outer = outer_upvalues, is_counted_here = {} } or nil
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
--: is_function(in_function, { ReadFunction, Number, Boolean, FunctionState }, { FunctionNode })

-- The parameters up to the token of kind `close`, declared. `method`: the name of a method, which has a `self`.
local function parameters(close, method)
	local opener = token_from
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
	for _, id in ipairs(params) do
		declare(id.name, false)
	end
	expect(close, opener)
	return params
end
--: is_function(parameters, { Number, Optional(StringNode) }, { List(IdNode) })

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
--: is(function_body_parts, ReadFunction)

-- `opener`: the first byte of the keyword that the `end` closes.
local function function_body(from, opener, method)
	return in_function(function_body_parts, from, false, { opener = opener, method = method })
end
--: is_function(function_body, { Number, Number, Optional(StringNode) }, { FunctionNode })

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
	local from = token_from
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
--: is(short_function_parts, ReadFunction)

local function short_function(from, no_colon, id)
	return in_function(short_function_parts, from, true, { no_colon = no_colon, id = id })
end
--: is_function(short_function, { Number, Optional(Boolean), Optional(IdNode) }, { FunctionNode })

function table_constructor()
	local from = token_from
	advance()
	local items, size = {}, 0
	--: is(items, List(ItemNode))
	while kind ~= RIGHT_BRACE do
		local item_from = token_from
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
--: is_function(table_constructor, {}, { TableNode })

local function arguments()
	if kind == LEFT_PARENTHESIS then
		if last_to + 1 ~= token_from and not on_same_line() then
			fail_here("ambiguous syntax: ';' expected before a new statement, or the call's '(' on the line of the function")
		end
		local from = token_from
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
--: is_function(arguments, {}, { List(ExpressionNode) })

-- A name or parentheses with the suffixes after it, without a Chain around it. Also returns whether one is safe.
--   no_colon      inside `? :`, where ":" is not a method call
--   in_statement  at the start of a statement, where a name does not start a short function
--   no_safe       for further targets of an assignment, that cannot have `?.`
local function suffixed(no_colon, in_statement, no_safe)
	local from = token_from
	local node = nil --: is(node, Optional(Suffixed))
	if is_name[kind] then
		local to = token_to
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
			local opener = token_from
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
--: is_function(suffixed, { Optional(Boolean), Boolean, Boolean }, { Suffixed, Boolean })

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
	local from = token_from
	if kind == FUNCTION then
		advance()
		return function_body(from, from)
	elseif kind == NIL then
		advance()
		return { type = "Nil", from = from, to = last_to }
	elseif kind == TRUE then
		advance()
		return { type = "True", from = from, to = last_to }
	elseif kind == FALSE then
		advance()
		return { type = "False", from = from, to = last_to }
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
--: is_function(simple, { Optional(Boolean) }, { ExpressionNode })

-- An expression of binary operators with a higher priority than `limit`.
local function binary(limit, no_colon)
	enter()
	local node = nil --: is(node, Optional(ExpressionNode))
	local operator = unary_operator[kind]
	if operator then
		local from = token_from
		advance()
		local operand = binary(UNARY_PRIORITY, no_colon)
		node = { type = "Unary", from = from, to = last_to, op = operator, operand = operand }
	else
		node = simple(no_colon)
	end
	while true do
		local priority, priority_after, name = left_priority[kind], right_priority[kind], binary_operator[kind]
		if not priority or not priority_after or not name or priority <= limit then
			break
		end
		advance()
		local right = binary(priority_after, no_colon)
		node = {
			type = "Binary", from = node.from, to = last_to, op = name, left = node,
			right = right,
		}
	end
	depth = depth - 1
	return node
end
--: is_function(binary, { Number, Optional(Boolean) }, { ExpressionNode })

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
--: is_function(expression, { Optional(Boolean) }, { ExpressionNode })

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
		resolve_label({ name = CONTINUE_JUMP, level = 0, variables = variable_count, jumps = jump_count, open = false })
		test = expression(false)
	end
	close_scope(variables)
	jump_start, label_start, open_labels, local_count = outer_jumps, outer_labels, outer_open, outer_locals
	return body, test
end
--: is_function(block, { Number, Optional(Boolean), Optional(Number) }, { List(StatementNode), Optional(ExpressionNode) })

local function loop_block(variables)
	local from = token_from
	expect(DO)
	local outer = loop
	loop = "loop"
	local body = block(variables)
	loop = outer
	expect(END, from)
	return body
end

--: ReadStatement = Function({ Number }, { StatementNode, Boolean })
local function local_statement(from, const)
	advance()
	if kind == FUNCTION then
		local opener = token_from
		advance()
		local id = name_id()
		check_declaration(id.name, id, 0)
		declare(id.name, const)
		local func = function_body(token_from, opener)
		return { type = "LocalFunction", from = from, to = last_to, name = id, func = func, const = const }, false
	end
	local names, size = {}, 0
	while true do
		local id = name_id()
		check_declaration(id.name, id, size)
		if const then
			for _, other in ipairs(names) do
				if other.name == id.name then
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
	for _, id in ipairs(names) do
		declare(id.name, const)
	end
	return { type = "Local", from = from, to = last_to, names = names, values = values, const = const }, false
end
--: is_function(local_statement, { Number, Boolean }, { StatementNode, Boolean })

local function call_or_assignment(from)
	local inner, any_safe = suffixed(false, true, false)
	if inner.type == "Call" or inner.type == "MethodCall" then
		local call = inner --: is(call, CallExpression)
		if any_safe then
			call = { type = "Chain", from = from, to = last_to, expr = inner }
		end
		return { type = "CallStatement", from = from, to = last_to, call = call }, false
	elseif inner.type ~= "Name" and inner.type ~= "Index" then
		fail_here("function arguments expected")
	end
	local node = inner --: is(node, TargetNode)
	if any_safe then
		node = { type = "Chain", from = from, to = last_to, expr = inner }
	end
	check_assignment(node)
	if compound[kind] and byte(source, token_to + 1) == 61 or kind == TILDE_EQUALS then
		local operator = kind == TILDE_EQUALS and "~" or binary_operator[kind] or ""
		if kind ~= TILDE_EQUALS then
			advance()
		end
		-- LuaJIT looks for the "=" after the operator and then skips a token, which may be "==".
		advance()
		local value = expression(false)
		return { type = "CompoundAssign", from = from, to = last_to, target = node, op = operator, value = value }, false
	end
	local targets, size = { node }, 1
	--: is(targets, List(TargetNode))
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
		if has_holes and size == 1 and inner.type == "Name" and byte(source, from) == 36 then
			return inner, false
		end
		fail_expected(EQUALS)
	end
	advance()
	local values = expression_list()
	return { type = "Assign", from = from, to = last_to, targets = targets, values = values }, false
end
--: is(call_or_assignment, ReadStatement)

-- The statements by the kind of their first token. They are given its first byte, and return the node and whether it
-- must be the last one of its block.
local statement_of = {} --: is(statement_of, Map(Number, ReadStatement))

-- Reads statements into `list` up to a token that ends the block. Annotations are read here without recursion, so
-- that they can be nested to any depth: `outside` is where to go on after the current one.
function statements(list)
	local size = 0
	local outside
	local ended = false
	while true do
		if pending then
			if ended then
				fail_pending("after the last statement of a block", pending)
			end
			local opened = pending
			local node = {
				type = "Annotation", from = end_of(opened - 1) + 1, to = end_of(closing[opened] or opened), level = level + 1,
				statements = {},
			} --: is(node, AnnotationNode)
			size = size + 1
			list[size] = node
			outside = {
				outside = outside, list = list, size = size, token = token, kind = kind, last_to = last_to,
				from = token_from, to = token_to, closed = closing[opened] or opened,
			}
			list, size = node.statements, 0
			token, pending, level = opened, nil, level + 1
			token_to = end_of(opened)
			advance()
		elseif kind == SEMICOLON then
			advance()
		elseif kind == ANNOTATION_END and outside then
			list, size, token, kind, last_to = outside.list, outside.size, outside.token, outside.kind, outside.last_to
			token_from, token_to = outside.from, outside.to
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
			list[size], ended = read(token_from)
		end
	end
end

statement_of[LOCAL] = function(from)
	return local_statement(from, false)
end

statement_of[CONST] = function(from)
	local next_kind, next = peek()
	if is_name[next_kind] or next_kind == FUNCTION then
		return local_statement(from, true)
	end
	looked_at = next
	return call_or_assignment(from)
end

statement_of[IF] = function(from)
	local clauses, size = {}, 0
	--: is(clauses, List(ClauseNode))
	local orelse
	repeat
		local clause_from = token_from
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
	return { type = "If", from = from, to = last_to, clauses = clauses, orelse = orelse }, false
end

statement_of[WHILE] = function(from)
	advance()
	local test = expression(false)
	local body = loop_block(variable_count)
	return { type = "While", from = from, to = last_to, test = test, body = body }, false
end

statement_of[DO] = function(from)
	advance()
	local body = block(variable_count)
	expect(END, from)
	return { type = "Do", from = from, to = last_to, body = body }, false
end

statement_of[REPEAT] = function(from)
	advance()
	local outer = loop
	loop = "repeat"
	local body, test = block(variable_count, true, from)
	loop = outer
	return { type = "Repeat", from = from, to = last_to, body = body, test = assert(test, "the condition after 'until'") }, false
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
		}, false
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
	for _, one in ipairs(vars) do
		declare(one.name, false)
	end
	local body = loop_block(variables)
	local_count = outer_locals
	return { type = "GenericFor", from = from, to = last_to, vars = vars, values = values, body = body }, false
end

statement_of[FUNCTION] = function(from)
	advance()
	local id = name_id()
	local target = { type = "Name", from = id.from, to = id.to, name = id.name }
	--: is(target, NamedTargetNode)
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
	local func = function_body(token_from, from, method)
	return {
		type = "FunctionDecl", from = from, to = last_to, target = target, method = method ~= nil, func = func,
	}, false
end

statement_of[RETURN] = function(from)
	advance()
	local values = (ends_block[kind] or kind == SEMICOLON) and {} or expression_list()
	return { type = "Return", from = from, to = last_to, values = values }, true
end

statement_of[BREAK] = function(from)
	if loop == "" then
		fail_here("no loop to break")
	end
	advance()
	return { type = "Break", from = from, to = last_to }, true
end

statement_of[CONTINUE] = function(from)
	local next_kind, next = peek()
	if not ends_block[next_kind] and next_kind ~= SEMICOLON then
		looked_at = next
		return call_or_assignment(from)
	elseif loop == "" then
		fail_here("no loop to continue")
	end
	advance()
	local node = { type = "Continue", from = from, to = last_to } --: is(node, ContinueNode)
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
		return call_or_assignment(from)
	end
	advance()
	local id = name_id()
	jump_count = jump_count + 1
	jumps[jump_count] = { name = id.name, id = id, level = level, variables = variable_count }
	return { type = "Goto", from = from, to = last_to, label = id }, false
end

statement_of[COLON_COLON] = function(from)
	advance()
	local id = name_id()
	local run = 0
	for index = label_start + 1, label_count do
		local label = labels[index]
		if label and label.name == id.name and label.level <= level then
			fail("duplicate label '" .. id.name .. "'", id.from, id.to)
		elseif label and label.open and label.level == level then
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
	return { type = "Label", from = from, to = last_to, name = id }, false
end

local function read_chunk()
	tokenize()
	token, last_to, pending, level, depth, looked_at = 0, 0, nil, 0, 0, 0
	token_from, token_to = 1, 0
	advance()
	local body = {} --: is(body, List(StatementNode))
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
--: is_function(read_chunk, {}, { ChunkNode })

-- Before a source is read, and after: nothing of it is kept here.
local function start(text)
	source, length = text, #text
	kinds, ends, count, closing = {}, { [0] = 0 }, 0, {}
	variable_count, variable_names, variable_levels, is_const, visible, shadowed = 0, {}, {}, {}, {}, {}
	jumps, jump_count, jump_start = {}, 0, 0
	labels, label_count, label_start, open_labels = {}, 0, 0, 0
	local_count, has_vararg, loop, upvalues = 0, true, "", nil
	mistake = nil
end
--: is_function(start, { String }, {})

local function finish()
	source, kinds, ends, closing = "", {}, {}, {}
	variable_names, variable_levels, is_const, visible, shadowed, jumps, labels = {}, {}, {}, {}, {}, {}, {}
	upvalues = nil
end

local function parse(text)
	start(text)
	local chunk, why = attempt(read_chunk)
	finish()
	if not chunk and not mistake then
		error(why, 0)
	end
	return chunk, mistake
end
--: is_function(parse, { String }, { Optional(ChunkNode), Optional(SyntaxMistake) })

-- The pattern as one expression, when it is one.
local function read_expression()
	tokenize()
	token, last_to, pending, level, depth, looked_at = 0, 0, nil, 0, 0, 0
	token_from, token_to = 1, 0
	advance()
	local node = expression(false)
	if kind ~= END_OF_SOURCE then
		fail_here("the end of the pattern expected")
	end
	return { node = node, kinds = kinds, ends = ends }
end
--: PatternNode = OneOf(ExpressionNode, StatementNode, ChunkNode)
--: ReadPattern = { node = PatternNode, kinds = List(Number), ends = Map(Number, Number) }
--: is_function(read_expression, {}, { ReadPattern })
local function read_statements()
	local chunk = read_chunk()
	local only = #chunk.body == 1 and chunk.body[1]
	return { node = only or chunk, kinds = chunk.kinds, ends = chunk.ends }
end
--: is_function(read_statements, {}, { ReadPattern })

local function whole_mistake(text, why)
	return { from = 1, to = #text, message = why or "" }
end
--: is_function(whole_mistake, { String, Optional(String) }, { SyntaxMistake })

-- read_pattern(source) -> { node, kinds, ends }, or nil and an error as parse() gives it: of the two ways to read it,
-- the one that got further.
-- A pattern is the language with one more kind of token, "hole": `$name` or `$$name`. A hole is read wherever a name
-- is, and is then the Name, Id or String that a name is there, whose text starts with "$"; and alone where a
-- statement is, where it is a Name in the list of statements. What a hole stands for is not decided here.
-- node: the expression, if the pattern is one; or else its only statement; or else a Chunk of its statements. A
-- pattern is read as if it stood in a loop of a function that takes `...`.
local function read_pattern(text)
	local result, why = nil, nil
	-- What was wrong with it as an expression, and as statements.
	local first, second = nil, nil
	for try = 1, 2 do
		start(text)
		loop = "loop"
		has_holes = true
		if try == 1 then
			result, why = attempt(read_expression)
		else
			result, why = attempt(read_statements)
		end
		has_holes = false
		if result then
			break
		end
		second = mistake or whole_mistake(text, why)
		first = first or second
	end
	finish()
	if result then
		return result
	end
	return nil, first and second and first.from < second.from and second or first
end
--: is_function(read_pattern, { String }, { Optional(ReadPattern), Optional(SyntaxMistake) })

-- required(source) -> the values of the strings that `require` is called with outside of annotations, in source order. Only the tokens are
-- read: for a source that parse() reads, these are the first arguments of the Calls whose callee is the Name `require`, where they are Strings.
local function required(text)
	source, length = text, #text
	kinds, ends, count, closing = {}, { [0] = 0 }, 0, {}
	local values, why = attempt(function()
		tokenize()
		level = 0
		-- The first token of code from `index` on.
		local function code_from(index)
			while (kinds[index] or END_OF_SOURCE) >= ANNOTATION do
				if kinds[index] == ANNOTATION then
					index = closing[index] or index
				end
				index = index + 1
			end
			return index
		end
		--: is_function(code_from, { Number }, { Number })
		local values, before = {}, nil
		local at = code_from(1)
		while kinds[at] ~= END_OF_SOURCE do
			local following = code_from(at + 1)
			-- After these it is a key, and no variable.
			if kinds[at] == NAME and before ~= PERIOD and before ~= COLON and before ~= QUESTION_PERIOD
				and sub(source, end_of(at - 1) + 1, end_of(at)) == "require" then
				local is_open = kinds[following] == LEFT_PARENTHESIS
				local argument = is_open and code_from(following + 1) or following
				local after = kinds[code_from(argument + 1)]
				-- In parentheses the string can be a part of a longer expression.
				if (kinds[argument] == STRING or kinds[argument] == LONG_STRING) and (not is_open or after == RIGHT_PARENTHESIS or after == COMMA) then
					local from, to = end_of(argument - 1) + 1, end_of(argument)
					values[#values + 1] = kinds[argument] == STRING and short_string_value(from, to) or long_string_value(from, to)
				end
			end
			before, at = kinds[at], following
		end
		return values
	end)
	source, kinds, ends, closing = "", {}, {}, {}
	if not values then
		error(why, 0)
	end
	return values
end
--: is_function(required, { String }, { List(String) })

return {
	parse = parse, required = required, read_pattern = read_pattern, children = children, written = written,
	spelled = spelled, kind_names = kind_names,
}
