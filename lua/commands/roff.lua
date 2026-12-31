-- Reads manual pages with the macros of man(7) or mdoc(7), as far as descriptions of commands need it: paragraphs, indentation and fonts.
-- Macros, conditions and number registers that a page defines are evaluated. Drawings, equations, traps and page sizes are ignored.
--
-- read(source, read_included_page): Returns a list of commands.text_blocks' Block.
-- read_included_page(name): Returns the source of a page that this one includes, as in ".so man1/other.1", or nil.
local text_blocks = require("commands.text_blocks")
local mdoc = require("commands.mdoc")

-- groff's default indentation of a paragraph below its tag.
local DEFAULT_INDENT_COLUMNS = 7
-- Only a macro that calls itself produces more lines than this.
local MAX_LINES = 2000000

local SPECIAL_CHARACTERS = {
	hy = "-", ["-"] = "-", mi = "-", en = "-", em = "--", bu = "*", ["aq"] = "'", ["cq"] = "'", ["oq"] = "'", dq = "\"", lq = "\"", rq = "\"",
	ga = "`", ["^"] = "^", ha = "^", ti = "~", rs = "\\", sl = "/", ba = "|", bv = "|", br = "|", lB = "[", rB = "]", lC = "{", rC = "}",
	la = "<", ra = ">", ["<="] = "<=", [">="] = ">=", ["!="] = "!=", ["->"] = "->", ["<-"] = "<-", co = "(C)", rg = "(R)", tm = "(TM)", ["+-"] = "+-",
	mu = "x", ["at"] = "@", sh = "#", Do = "$", eq = "=", pl = "+", ["**"] = "*", ["*A"] = "A", ul = "_", ["ru"] = "_", ["cu"] = "", ["'e"] = "é", fo = "<", fc = ">",
	Fo = "<<", Fc = ">>", Cs = "o", ["de"] = "°", ["aa"] = "'", ["bs"] = "", ["sc"] = "§", ["dg"] = "+", ["ss"] = "ß", [":a"] = "ä", [":o"] = "ö", [":u"] = "ü",
}
--: is(SPECIAL_CHARACTERS, Map(String, String))

--: InputFrame = { lines = List(String), line_index = Number, arguments = List(String), macro_name = String }
--: StyledText = { texts = List(String), fonts = List(String) }

local function split_lines(text)
	--: is(text, String)
	--: returns(List(String))
	local lines = {}
	for line in (text:gsub("\r\n", "\n") .. "\n"):gmatch("(.-)\n") do lines[#lines + 1] = line end
	return lines
end

-- Splits the arguments of a control line. "a b" is one argument, in which "" stands for a quote.
local function parse_macro_arguments(argument_text)
	--: is(argument_text, String)
	--: returns(List(String))
	local words, position = {}, 1
	while true do
		position = argument_text:find("[^ \t]", position) or #argument_text + 1
		if position > #argument_text or argument_text:sub(position, position + 1) == "\\\"" then return words end
		local word_parts = {}
		if argument_text:sub(position, position) == "\"" then
			position = position + 1
			while true do
				local quote_position = argument_text:find("\"", position, true) or #argument_text + 1
				word_parts[#word_parts + 1] = argument_text:sub(position, quote_position - 1)
				position = quote_position + 1
				if argument_text:sub(position, position) ~= "\"" then break end
				word_parts[#word_parts + 1] = "\""
				position = position + 1
			end
		else
			while true do
				local character = argument_text:sub(position, position)
				if character == "" or character == " " or character == "\t" then break end
				local width = character == "\\" and 2 or 1
				if argument_text:sub(position, position + 1) == "\\\"" then break end
				word_parts[#word_parts + 1] = argument_text:sub(position, position + width - 1)
				position = position + width
			end
		end
		words[#words + 1] = table.concat(word_parts)
	end
end

local function split_by_separator(text, separator)
	--: is(text, String)
	--: is(separator, String)
	--: returns(List(String))
	local parts, position = {}, 1
	while true do
		local separator_position = text:find(separator, position, true)
		if not separator_position then break end
		parts[#parts + 1] = text:sub(position, separator_position - 1)
		position = separator_position + #separator
	end
	parts[#parts + 1] = text:sub(position)
	return parts
end

return function(source, read_included_page)
	--: is(source, String)
	--: is(read_included_page, Function({ String }, { Optional(String) }))
	--: returns(text_blocks.Blocks)
	local page_blocks = {}
	--: is(page_blocks, text_blocks.Blocks)
	local macro_lines_by_name, strings_by_name, registers_by_name, original_names_by_alias = {}, { R = "(R)", Tm = "(TM)", lq = "\"", rq = "\"" }, { [".g"] = 1, [".$"] = 0 }, {}
	--: is(macro_lines_by_name, Map(String, List(String)))
	--: is(strings_by_name, Map(String, String))
	--: is(registers_by_name, Map(String, Number))
	--: is(original_names_by_alias, Map(String, String))
	local input_frames = { { lines = split_lines(source), line_index = 1, arguments = {}, macro_name = "" } }
	--: is(input_frames, List(InputFrame))

	local current_font, previous_font = "R", "R"
	local pending_text = { texts = {}, fonts = {} } --: is(pending_text, StyledText)
	-- base_indent: of paragraphs without a tag. relative_indent: added below the last tag. temporary_indent: only for the next output line.
	local base_indent, relative_indent, temporary_indent = DEFAULT_INDENT_COLUMNS, 0, 0
	local saved_indents = {} --: is(saved_indents, List(Number))
	local is_filled, expects_tag, joins_next_text = true, false, false
	-- list_types: of the open mdoc lists, innermost last. mdoc_state: has the name that .Nm without an argument prints.
	local list_types = {} --: is(list_types, List(String))
	local mdoc_state = { documented_command_name = "" } --: is(mdoc_state, mdoc.MdocState)
	local section_heading = ""
	local condition_results = {} --: is(condition_results, List(Boolean))
	local font_for_next_line = nil --: is(font_for_next_line, Optional(String))
	local evaluate_number

	local function set_font(font_name)
		--: is(font_name, String)
		--: returns()
		local next_font = font_name == "P" and previous_font or font_name == "" and previous_font
			or (font_name == "B" or font_name == "3" or font_name == "CB" or font_name == "b" or font_name == "BI" or font_name == "CBI" or font_name == "4") and "B"
			or (font_name == "I" or font_name == "2" or font_name == "CI" or font_name == "i") and "I" or "R"
		previous_font, current_font = current_font, next_font
	end

	-- Reads the name after an escape sequence: x, (xx or [name]. Returns it and the position after it.
	local function read_escape_name(text, position)
		--: is(text, String)
		--: is(position, Number)
		--: returns(String, Number)
		local first_character = text:sub(position, position)
		if first_character == "(" then return text:sub(position + 1, position + 2), position + 3 end
		if first_character == "[" then
			local closing_position = text:find("]", position, true) or #text
			return text:sub(position + 1, closing_position - 1), closing_position + 1
		end
		return first_character, position + 1
	end
	-- Reads text between two equal delimiters, as in \w'text'. Returns it and the position after it.
	local function read_delimited_text(text, position)
		--: is(text, String)
		--: is(position, Number)
		--: returns(String, Number)
		local closing_position = text:find(text:sub(position, position), position + 1, true) or #text
		return text:sub(position + 1, closing_position - 1), closing_position + 1
	end

	-- Replaces the escapes for strings, number registers and widths, which roff evaluates before it processes the line.
	local function interpolate_escapes(line)
		--: is(line, String)
		--: returns(String)
		if not line:find("\\[%*n%$w]") then return line end
		for _ = 1, 8 do
			local parts, position, has_changed = {}, 1, false
			while true do
				local backslash_position = line:find("\\", position, true)
				if not backslash_position then break end
				parts[#parts + 1] = line:sub(position, backslash_position - 1)
				local escape_character = line:sub(backslash_position + 1, backslash_position + 1)
				position = backslash_position + 2
				if escape_character == "*" then
					local name
					name, position = read_escape_name(line, position)
					parts[#parts + 1] = strings_by_name[name:match("^%S*") or ""] or ""
					has_changed = true
				elseif escape_character == "n" then
					local sign = line:sub(position, position)
					if sign == "+" or sign == "-" then position = position + 1 end
					local name
					name, position = read_escape_name(line, position)
					local frame = input_frames[#input_frames]
					parts[#parts + 1] = ("%d"):format(name == ".$" and frame and #frame.arguments or registers_by_name[name] or 0)
				elseif escape_character == "w" then
					local measured_text
					measured_text, position = read_delimited_text(line, position)
					parts[#parts + 1] = ("%d"):format(#measured_text:gsub("\\f.", ""))
				elseif escape_character == "\"" then
					parts[#parts + 1] = line:sub(backslash_position)
					position = #line + 1
				else
					parts[#parts + 1] = line:sub(backslash_position, backslash_position + 1)
				end
			end
			if not has_changed then
				parts[#parts + 1] = line:sub(position)
				return table.concat(parts)
			end
			parts[#parts + 1] = line:sub(position)
			line = table.concat(parts)
		end
		return line
	end

	local function append_text(text)
		--: is(text, String)
		--: returns()
		if text == "" then return end
		pending_text.texts[#pending_text.texts + 1] = text
		pending_text.fonts[#pending_text.fonts + 1] = current_font:rep(#text)
	end

	-- Adds text to the pending block and evaluates its remaining escapes.
	local function append_line(line)
		--: is(line, String)
		--: returns()
		if #pending_text.texts > 0 and not joins_next_text then append_text(" ") end
		joins_next_text = false
		local position = 1
		while true do
			local backslash_position = line:find("\\", position, true)
			if not backslash_position then break end
			append_text(line:sub(position, backslash_position - 1))
			local escape_character = line:sub(backslash_position + 1, backslash_position + 1)
			position = backslash_position + 2
			if escape_character == "f" then
				local name
				name, position = read_escape_name(line, position)
				set_font(name)
			elseif escape_character == "-" then append_text("-")
			elseif escape_character == "e" or escape_character == "\\" or escape_character == "E" then append_text("\\")
			elseif escape_character == " " or escape_character == "~" or escape_character == "0" then append_text(" ")
			elseif escape_character == "(" or escape_character == "[" then
				local name
				name, position = read_escape_name(line, backslash_position + 1)
				local code_point_digits = name:match("^u(%x%x%x%x)$")
				local code_point = code_point_digits and tonumber(code_point_digits, 16)
				append_text(SPECIAL_CHARACTERS[name] or code_point and code_point < 128 and string.char(code_point) or code_point and "?" or "")
			elseif escape_character == "'" then append_text("'")
			elseif escape_character == "`" then append_text("`")
			elseif escape_character == "." then append_text(".")
			-- No escapes: the character stands for itself.
			elseif escape_character:find("[=@+;<>_]") then append_text(escape_character)
			elseif escape_character == "t" then append_text("\t")
			elseif escape_character == "s" then
				position = line:match("^[%+%-]?%d%d?()", position) or line:match("^%b[]()", position) or line:match("^[%+%-]?%(%d%d()", position) or position
			elseif escape_character == "h" then
				local distance_text
				distance_text, position = read_delimited_text(line, position)
				if not distance_text:find("^%-") and distance_text:find("[1-9]") then append_text(" ") end
			elseif escape_character == "v" or escape_character == "D" or escape_character == "l" or escape_character == "L" or escape_character == "o" or escape_character == "X" or escape_character == "N" or escape_character == "b" or escape_character == "A" or escape_character == "Z" then
				local delimited_text
				delimited_text, position = read_delimited_text(line, position)
				if escape_character == "o" then append_text(delimited_text:sub(1, 1))
				elseif escape_character == "N" then
					local character_code = tonumber(delimited_text)
					if character_code and character_code >= 32 and character_code < 128 then append_text(string.char(character_code)) end
				end
			elseif escape_character == "m" or escape_character == "M" or escape_character == "F" or escape_character == "k" or escape_character == "Y" or escape_character == "V" then
				local _
				_, position = read_escape_name(line, position)
			elseif escape_character == "c" then joins_next_text = true
			elseif escape_character == "\"" or escape_character == "#" then
				position = #line + 1
			end
		end
		append_text(line:sub(position))
	end

	local function flush_text(block_type)
		--: is(block_type, text_blocks.BlockType)
		--: returns()
		if #pending_text.texts == 0 then return end
		local text, character_fonts = table.concat(pending_text.texts), table.concat(pending_text.fonts)
		pending_text = { texts = {}, fonts = {} }
		joins_next_text = false
		if block_type ~= "line" then text, character_fonts = text_blocks.collapse_spaces(text, character_fonts) end
		if text:find("%S") then page_blocks[#page_blocks + 1] = text_blocks.create_block(block_type, block_type == "heading" and 0 or block_type == "subheading" and 3 or math.max(base_indent + relative_indent + temporary_indent, 0), text, character_fonts, false) end
	end
	local function break_line()
		flush_text(is_filled and "text" or "line")
		temporary_indent = 0
	end
	-- Emits the pending text as the tag of the following blocks.
	local function flush_tag()
		local block_count_before = #page_blocks
		local saved_relative_indent = relative_indent
		relative_indent = 0
		flush_text("text")
		relative_indent = saved_relative_indent
		local last_block = page_blocks[#page_blocks]
		if last_block and #page_blocks > block_count_before then last_block.is_tag = true end
	end
	local function reset_font() current_font, previous_font = "R", "R" end

	function evaluate_number(text, default_value)
		--: is(text, String)
		--: is(default_value, Number)
		--: returns(Number)
		text = text:gsub("[%s%(%)]", "")
		local value, position = nil, 1
		--: is(value, Optional(Number))
		local operator, sign = "+", 1
		while position <= #text do
			local digits, unit, next_position = text:match("^(%d+%.?%d*)([a-zA-Z]?)()", position)
			if digits and next_position then
				local number = (tonumber(digits) or 0) * (unit == "i" and 10 or sign)
				sign = 1
				local left_operand = value or 0
				if operator == "+" then value = left_operand + number
				elseif operator == "-" then value = left_operand - number
				elseif operator == "*" then value = left_operand * number
				elseif operator == "/" then value = number ~= 0 and math.floor(left_operand / number) or 0
				elseif operator == "%" then value = number ~= 0 and left_operand % number or 0
				elseif operator == ">" then value = left_operand > number and 1 or 0
				elseif operator == "<" then value = left_operand < number and 1 or 0
				elseif operator == ">=" then value = left_operand >= number and 1 or 0
				elseif operator == "<=" then value = left_operand <= number and 1 or 0
				elseif operator == "&" then value = left_operand > 0 and number > 0 and 1 or 0
				elseif operator == ":" then value = (left_operand > 0 or number > 0) and 1 or 0
				else value = left_operand == number and 1 or 0 end
				position = next_position
			else
				local two_characters = text:sub(position, position + 1)
				if two_characters == ">=" or two_characters == "<=" or two_characters == "==" then
					operator, position = two_characters, position + 2
				else
					local character = text:sub(position, position)
					if character:find("[%+%-%*/%%<>=&:]") then operator = character else return value or default_value end
					position = position + 1
				end
			end
		end
		return value or default_value
	end

	-- Evaluates the condition of .if or .ie. Returns whether it's true, and the text after it.
	local function evaluate_condition(condition_text)
		--: is(condition_text, String)
		--: returns(Boolean, String)
		condition_text = condition_text:match("^%s*(.*)$") or ""
		local negated = false
		if condition_text:sub(1, 1) == "!" then negated, condition_text = true, condition_text:sub(2) end
		local is_true, remaining_text
		local first_character = condition_text:sub(1, 1)
		if condition_text:find("^[notev]%f[%s\\{]") then
			is_true, remaining_text = first_character == "n" or first_character == "o", condition_text:sub(2)
		elseif condition_text:find("^[dr]%s*%S+") and condition_text:find("^[drmFS]%s+") then
			local name, text_after_name = condition_text:match("^.%s*(%S+)(.*)$")
			name = name or ""
			if first_character == "d" then is_true = macro_lines_by_name[name] ~= nil or strings_by_name[name] ~= nil else is_true = registers_by_name[name] ~= nil end
			remaining_text = text_after_name or ""
		elseif first_character:find("[%d%(%-\\]") then
			local expression, text_after_expression = condition_text:match("^(%b()%S*)(.*)$")
			if not expression then expression, text_after_expression = condition_text:match("^([^%s\\{]*)(.*)$") end
			is_true, remaining_text = evaluate_number(expression or "", 0) > 0, text_after_expression or ""
		elseif first_character ~= "" and not first_character:find("%w") then
			local compared_parts = split_by_separator(condition_text:sub(2), first_character)
			is_true, remaining_text = compared_parts[1] == compared_parts[2], table.concat(compared_parts, first_character, 3)
		else
			is_true, remaining_text = false, condition_text:match("^%S+(.*)$") or ""
		end
		if negated then is_true = not is_true end
		return is_true, (remaining_text:match("^%s*(.*)$") or "")
	end

	local function read_next_line()
		--: returns(Optional(String))
		while true do
			local frame = input_frames[#input_frames]
			if not frame then return nil end
			local line = frame.lines[frame.line_index]
			if line then
				frame.line_index = frame.line_index + 1
				-- A backslash at the end continues the line.
				while line:find("\\$") and not line:find("\\\\$") and frame.lines[frame.line_index] do
					line = line:sub(1, -2) .. (frame.lines[frame.line_index] or "")
					frame.line_index = frame.line_index + 1
				end
				return line
			end
			if #input_frames == 1 then return nil end
			table.remove(input_frames)
		end
	end

	local process_line

	-- Skips a branch that isn't taken, up to its closing \}.
	local function skip_branch(branch_text)
		--: is(branch_text, String)
		--: returns()
		if not branch_text:find("^\\{") then return end
		local open_brace_count = 0
		local line = branch_text
		--: is(line, Optional(String))
		while line do
			for brace in line:gmatch("\\([{}])") do open_brace_count = open_brace_count + (brace == "{" and 1 or -1) end
			if open_brace_count <= 0 then return end
			line = read_next_line()
		end
	end
	local function process_branch(branch_text)
		--: is(branch_text, String)
		--: returns()
		branch_text = branch_text:gsub("^\\{%s*", "")
		if branch_text ~= "" and branch_text ~= "\\" then process_line(branch_text) end
	end

	-- Replaces \$1 and the like in a line of a macro definition.
	local function substitute_arguments(line, arguments, macro_name)
		--: is(line, String)
		--: is(arguments, List(String))
		--: is(macro_name, String)
		--: returns(String)
		if not line:find("\\", 1, true) then return line end
		line = line:gsub("\\\\", "\\"):gsub("\\%$(%d)", function(digit)
			return digit == "0" and macro_name or arguments[tonumber(digit) or 0] or ""
		end)
		return (line:gsub("\\%$[%*@]", function() return table.concat(arguments, " ") end))
	end

	local function read_table_rows()
		-- Skips the format section of the table, which ends with a line that ends in ".".
		local cell_separator = "\t"
		local options = read_next_line()
		if options and options:find(";%s*$") then
			cell_separator = options:match("tab%s*%((.)%)") or cell_separator
		elseif options and options:find("%.%s*$") then
			options = nil
		end
		while options do
			local line = read_next_line()
			if not line or line:find("%.%s*$") then break end
		end
		while true do
			local line = read_next_line()
			if not line or line:find("^[%.']%s*TE") then return end
			if line:find("^[%.']%s*T&") then
				repeat line = read_next_line() until not line or line:find("%.%s*$")
			elseif line:find("^[%.']") or line:find("^[_=%s]*$") then
				-- Horizontal rules and requests between the rows.
			else
				local text = line
				while text:find("T{%s*$") do
					text = text:gsub("T{%s*$", "")
					local continued_line = read_next_line()
					while continued_line and not continued_line:find("^T}") do
						if not continued_line:find("^[%.']") then text = text .. continued_line .. " "
						else text = text .. (continued_line:match("^[%.']%s*[BIR]+%s+(.*)$") or "") .. " " end
						continued_line = read_next_line()
					end
					text = text .. (continued_line and continued_line:sub(3) or "")
				end
				local cells = split_by_separator(text, cell_separator)
				local is_first = true
				for _, cell in ipairs(cells) do
					if is_first then append_line(interpolate_escapes(cell))
					else
						joins_next_text = true
						append_text("\t")
						joins_next_text = true
						append_line(interpolate_escapes(cell))
					end
					is_first = false
					reset_font()
				end
				flush_text("line")
			end
		end
	end

	-- Alternates between two fonts, as .BR does.
	local function append_with_alternating_fonts(arguments, odd_font, even_font)
		--: is(arguments, List(String))
		--: is(odd_font, String)
		--: is(even_font, String)
		--: returns()
		local parts = {}
		for index, word in ipairs(arguments) do parts[index] = "\\f" .. (index % 2 == 1 and odd_font or even_font) .. word end
		append_line(table.concat(parts) .. "\\fR")
		reset_font()
	end

	local function add_heading(block_type, arguments)
		--: is(block_type, text_blocks.BlockType)
		--: is(arguments, List(String))
		--: returns()
		break_line()
		reset_font()
		base_indent, relative_indent, saved_indents, is_filled = DEFAULT_INDENT_COLUMNS, 0, {}, true
		if #arguments == 0 then
			local line = read_next_line()
			if line then arguments = { line } end
		end
		append_line(table.concat(arguments, " "))
		if block_type == "heading" then section_heading = table.concat(arguments, " ") end
		flush_text(block_type)
		reset_font()
	end

	local function start_paragraph()
		break_line()
		relative_indent = 0
		reset_font()
	end

	local process_request

	-- Adds a line of text, and ends the effect of a .B or .I that stood alone in the line before.
	local function process_text_line(line)
		--: is(line, String)
		--: returns()
		if line == "" then
			if #pending_text.texts > 0 then break_line() end
			return
		end
		if not is_filled then
			append_line(line)
			if not joins_next_text then flush_text(expects_tag and "text" or "line") end
		else
			if line:find("^%s") and #pending_text.texts > 0 then break_line() end
			append_line(line)
			-- A line with columns that are aligned by spaces isn't filled.
			if line:find("^%s+%S.-%s%s%s*%S") and not expects_tag then flush_text("line") end
		end
		if font_for_next_line then font_for_next_line = nil reset_font() end
		if expects_tag and not joins_next_text then
			expects_tag = false
			local last_block = page_blocks[#page_blocks]
			if not is_filled and last_block then last_block.is_tag = true else flush_tag() end
		end
	end

	local function process_mdoc_macro(macro_name, arguments)
		--: is(macro_name, String)
		--: is(arguments, List(String))
		--: returns(Boolean)
		if macro_name == "Dd" or macro_name == "Dt" or macro_name == "Os" or macro_name == "Bk" or macro_name == "Ek" then return true end
		if macro_name == "Sh" then add_heading("heading", arguments)
		elseif macro_name == "Ss" then add_heading("subheading", arguments)
		elseif macro_name == "Pp" then
			break_line()
			reset_font()
		elseif macro_name == "Bl" then
			break_line()
			list_types[#list_types + 1] = arguments[1] or ""
			saved_indents[#saved_indents + 1] = base_indent
			base_indent, relative_indent = base_indent + relative_indent, 0
		elseif macro_name == "El" then
			break_line()
			list_types[#list_types] = nil
			base_indent, relative_indent = table.remove(saved_indents) or DEFAULT_INDENT_COLUMNS, 0
			-- The enclosing list continues below its tag.
			if #list_types > 0 then relative_indent = DEFAULT_INDENT_COLUMNS end
		elseif macro_name == "It" then
			break_line()
			reset_font()
			relative_indent = 0
			local list_type = list_types[#list_types] or ""
			if list_type == "-column" then
				local cells = {}
				for index, word in ipairs(arguments) do cells[index] = word == "Ta" and "\t" or word end
				append_line(table.concat(cells, " "))
				flush_text("line")
			elseif #arguments > 0 then
				if arguments[#arguments] == "Xo" then
					-- .Xo continues the tag of the item until .Xc.
					arguments[#arguments] = nil
					local line
					repeat
						line = read_next_line()
						local item_macro, item_arguments = (line or ""):match("^%.%s*(%S+)(.*)$")
						if item_macro and item_macro ~= "Xc" and item_arguments then
							arguments[#arguments + 1] = item_macro
							for _, word in ipairs(parse_macro_arguments(item_arguments)) do arguments[#arguments + 1] = word end
						end
					until not line or item_macro == "Xc"
				end
				append_line(mdoc.text_from_macro_line(arguments, mdoc_state))
				flush_tag()
				relative_indent = DEFAULT_INDENT_COLUMNS
			else
				relative_indent = DEFAULT_INDENT_COLUMNS
			end
		elseif macro_name == "Bd" then
			break_line()
			saved_indents[#saved_indents + 1] = base_indent
			is_filled = not (arguments[1] == "-literal" or arguments[1] == "-unfilled")
		elseif macro_name == "Ed" then
			break_line()
			base_indent = table.remove(saved_indents) or DEFAULT_INDENT_COLUMNS
			is_filled = true
		elseif macro_name == "D1" or macro_name == "Dl" then
			break_line()
			append_line(mdoc.text_from_macro_line(arguments, mdoc_state))
			flush_text("line")
		elseif macro_name == "Nm" and (mdoc_state.documented_command_name == "" or #arguments == 0 or arguments[1] ~= nil) and mdoc.is_inline_macro("Nm") then
			if mdoc_state.documented_command_name == "" and arguments[1] then mdoc_state.documented_command_name = arguments[1] end
			-- In SYNOPSIS, each .Nm starts a new synopsis form.
			if section_heading == "SYNOPSIS" and #pending_text.texts > 0 then break_line() end
			table.insert(arguments, 1, "Nm")
			process_text_line(mdoc.text_from_macro_line(arguments, mdoc_state))
		elseif mdoc.is_inline_macro(macro_name) then
			table.insert(arguments, 1, macro_name)
			if macro_name == "Ns" or macro_name == "Oc" or macro_name == "Pc" or macro_name == "Bc" or macro_name == "Brc" or macro_name == "Dc" or macro_name == "Qc" or macro_name == "Sc" or macro_name == "Ac" then joins_next_text = true end
			if macro_name == "Pf" or macro_name == "Oo" or macro_name == "Po" or macro_name == "Bro" or macro_name == "Bo" then
				process_text_line(mdoc.text_from_macro_line(arguments, mdoc_state))
				if #arguments == 1 then joins_next_text = true end
			else
				process_text_line(mdoc.text_from_macro_line(arguments, mdoc_state))
			end
		else
			return false
		end
		return true
	end

	local is_mdoc = source:find("^%.%s*Dd%s") ~= nil or source:find("\n%.%s*Dd%s") ~= nil

	function process_request(request_name, argument_text)
		--: is(request_name, String)
		--: is(argument_text, String)
		--: returns()
		request_name = original_names_by_alias[request_name] or request_name
		local macro_lines = macro_lines_by_name[request_name]
		if macro_lines then
			local arguments = parse_macro_arguments(argument_text)
			local expanded_lines = {}
			for index, line in ipairs(macro_lines) do expanded_lines[index] = substitute_arguments(line, arguments, request_name) end
			if #input_frames < 60 then input_frames[#input_frames + 1] = { lines = expanded_lines, line_index = 1, arguments = arguments, macro_name = request_name } end
			return
		end
		if request_name == "if" or request_name == "ie" then
			local is_true, branch_text = evaluate_condition(argument_text)
			if request_name == "ie" then condition_results[#condition_results + 1] = is_true end
			if is_true then process_branch(branch_text) else skip_branch(branch_text) end
			return
		elseif request_name == "el" then
			local condition_result = table.remove(condition_results)
			argument_text = argument_text:match("^%s*(.*)$") or ""
			if condition_result == false then process_branch(argument_text) else skip_branch(argument_text) end
			return
		end
		if is_mdoc and process_mdoc_macro(request_name, parse_macro_arguments(argument_text)) then return end
		local arguments = parse_macro_arguments(argument_text)
		local first_argument = arguments[1]
		if request_name == "SH" then add_heading("heading", arguments)
		elseif request_name == "SS" then add_heading("subheading", arguments)
		elseif request_name == "PP" or request_name == "P" or request_name == "LP" then start_paragraph()
		elseif request_name == "TP" or request_name == "TQ" then
			break_line()
			reset_font()
			if expects_tag then flush_tag() end
			relative_indent = first_argument and evaluate_number(first_argument, DEFAULT_INDENT_COLUMNS) or DEFAULT_INDENT_COLUMNS
			if relative_indent < 1 then relative_indent = DEFAULT_INDENT_COLUMNS end
			expects_tag = true
		elseif request_name == "IP" then
			break_line()
			reset_font()
			relative_indent = arguments[2] and evaluate_number(arguments[2], DEFAULT_INDENT_COLUMNS) or relative_indent > 0 and relative_indent or DEFAULT_INDENT_COLUMNS
			if relative_indent < 1 then relative_indent = DEFAULT_INDENT_COLUMNS end
			if first_argument and first_argument ~= "" then
				append_line(first_argument)
				flush_tag()
				reset_font()
			end
		elseif request_name == "HP" then
			start_paragraph()
		elseif request_name == "RS" then
			break_line()
			saved_indents[#saved_indents + 1] = base_indent
			saved_indents[#saved_indents + 1] = relative_indent
			base_indent = base_indent + (first_argument and evaluate_number(first_argument, DEFAULT_INDENT_COLUMNS) or relative_indent > 0 and relative_indent or DEFAULT_INDENT_COLUMNS)
			relative_indent = 0
		elseif request_name == "RE" then
			break_line()
			relative_indent = table.remove(saved_indents) or 0
			base_indent = table.remove(saved_indents) or DEFAULT_INDENT_COLUMNS
		elseif request_name == "B" or request_name == "I" or request_name == "SB" or request_name == "SM" or request_name == "R" or request_name == "CW" then
			local line_font = (request_name == "B" or request_name == "SB") and "B" or request_name == "I" and "I" or "R"
			if first_argument then
				current_font = line_font
				process_text_line(table.concat(arguments, " "))
				reset_font()
			elseif line_font ~= "R" then
				current_font, font_for_next_line = line_font, line_font
			end
		elseif request_name == "BR" or request_name == "RB" or request_name == "BI" or request_name == "IB" or request_name == "IR" or request_name == "RI" then
			append_with_alternating_fonts(arguments, request_name:sub(1, 1), request_name:sub(2, 2))
			if not is_filled then flush_text(expects_tag and "text" or "line") end
			if expects_tag and not joins_next_text then
				expects_tag = false
				local last_block = page_blocks[#page_blocks]
				if not is_filled and last_block then last_block.is_tag = true else flush_tag() end
			end
		elseif request_name == "MR" then
			process_text_line("\\fB" .. (first_argument or "") .. "\\fR(" .. (arguments[2] or "") .. ")" .. (arguments[3] or ""))
		elseif request_name == "UR" or request_name == "MT" then append_line(first_argument or "")
		elseif request_name == "UE" or request_name == "ME" then
			joins_next_text = true
			append_line(first_argument or "")
		elseif request_name == "OP" then
			append_line("[\\fB" .. (first_argument or "") .. "\\fR" .. (arguments[2] and " \\fI" .. arguments[2] .. "\\fR" or "") .. "]")
		elseif request_name == "SY" then
			break_line()
			append_line("\\fB" .. (first_argument or "") .. "\\fR")
		elseif request_name == "YS" then break_line()
		elseif request_name == "br" then
			if not expects_tag then break_line() end
		elseif request_name == "sp" then
			if not expects_tag then break_line() end
		elseif request_name == "nf" or request_name == "EX" or request_name == "Vb" and false then
			break_line()
			is_filled = false
		elseif request_name == "fi" or request_name == "EE" then
			break_line()
			is_filled = true
		elseif request_name == "in" then
			break_line()
			if first_argument then
				local distance = evaluate_number(first_argument:gsub("^[%+%-]", ""), 0)
				if first_argument:find("^%+") then base_indent = base_indent + distance
				elseif first_argument:find("^%-") then base_indent = base_indent - distance
				else base_indent = distance end
			else
				base_indent = DEFAULT_INDENT_COLUMNS
			end
		elseif request_name == "ti" then
			break_line()
			if first_argument then temporary_indent = evaluate_number(first_argument:gsub("^[%+%-]", ""), 0) * (first_argument:find("^%-") and -1 or 1) end
			if not (first_argument and first_argument:find("^[%+%-]")) then temporary_indent = temporary_indent - base_indent - relative_indent end
		elseif request_name == "ft" then set_font(first_argument or "P")
		elseif request_name == "de" or request_name == "am" or request_name == "de1" or request_name == "ig" then
			local definition_lines = request_name == "am" and first_argument and macro_lines_by_name[first_argument] or {}
			local end_macro_name = request_name == "ig" and first_argument or arguments[2] or "."
			while true do
				local line = read_next_line()
				if not line or line:find("^[%.']%s*" .. (end_macro_name == "." and "%." or end_macro_name:gsub("%p", "%%%0")) .. "%s*$") then break end
				definition_lines[#definition_lines + 1] = line
			end
			-- Some pages redefine standard macros to change their appearance. The standard meaning is kept.
			if first_argument and request_name ~= "ig" and not (first_argument == "SH" or first_argument == "SS" or first_argument == "TP" or first_argument == "IP" or first_argument == "PP" or first_argument == "RS" or first_argument == "RE" or first_argument == "TH"
				or first_argument == "UR" or first_argument == "UE" or first_argument == "MT" or first_argument == "ME" or first_argument == "EX" or first_argument == "EE" or first_argument == "SY" or first_argument == "YS" or first_argument == "OP" or first_argument == "TQ" or first_argument == "MR") then
				macro_lines_by_name[first_argument] = definition_lines
			end
		elseif request_name == "ds" or request_name == "ds1" or request_name == "as" then
			local string_name, string_text = argument_text:match("^%s*(%S+)%s?(.*)$")
			if string_name and string_text then
				string_text = string_text:gsub("^\"", "")
				strings_by_name[string_name] = (request_name == "as" and strings_by_name[string_name] or "") .. string_text
			end
		elseif request_name == "nr" then
			if first_argument and arguments[2] then
				local register_text = arguments[2]
				local register_value = evaluate_number(register_text:gsub("^[%+%-]", ""), 0)
				registers_by_name[first_argument] = register_text:find("^%+") and (registers_by_name[first_argument] or 0) + register_value or register_text:find("^%-") and (registers_by_name[first_argument] or 0) - register_value or register_value
			end
		elseif request_name == "rr" then
			if first_argument then registers_by_name[first_argument] = nil end
		elseif request_name == "rm" then
			for _, removed_name in ipairs(arguments) do
				macro_lines_by_name[removed_name] = nil
				strings_by_name[removed_name] = nil
			end
		elseif request_name == "rn" or request_name == "als" then
			local original_name, alias_name = first_argument, arguments[2]
			if request_name == "als" then original_name, alias_name = alias_name, original_name end
			if original_name and alias_name then
				if macro_lines_by_name[original_name] then macro_lines_by_name[alias_name] = macro_lines_by_name[original_name] elseif original_name ~= alias_name then original_names_by_alias[alias_name] = original_names_by_alias[original_name] or original_name end
				if original_names_by_alias[original_name] == alias_name then original_names_by_alias[original_name] = nil end
			end
		elseif request_name == "so" or request_name == "mso" then
			local included_page = request_name == "so" and first_argument and read_included_page(first_argument)
			if included_page and #input_frames < 10 then
				if not is_mdoc then is_mdoc = included_page:find("^%.%s*Dd%s") ~= nil or included_page:find("\n%.%s*Dd%s") ~= nil end
				input_frames[#input_frames + 1] = { lines = split_lines(included_page), line_index = 1, arguments = {}, macro_name = "" }
			end
		elseif request_name == "TS" then
			break_line()
			reset_font()
			read_table_rows()
		elseif request_name == "EQ" or request_name == "PS" then
			local line
			repeat line = read_next_line() until not line or line:find("^[%.']%s*[EP][NE]")
		end
	end

	function process_line(line)
		--: is(line, String)
		--: returns()
		-- "\}" ends a branch that was taken.
		if line:find("\\}", 1, true) then
			line = line:gsub("\\}", "")
			if line:find("^[%.']?%s*$") then return end
		end
		local request_name, argument_text = line:match("^[%.']%s*([^%s\\]+)(.*)$")
		if request_name and argument_text and line:find("^[%.']") then
			if request_name == "de" or request_name == "am" or request_name == "de1" or request_name == "ig" then return process_request(request_name, argument_text) end
			return process_request(request_name, interpolate_escapes(argument_text))
		elseif line:find("^[%.']") then
			return
		end
		process_text_line(interpolate_escapes(line))
	end

	local line_count = 0
	while true do
		local line = read_next_line()
		line_count = line_count + 1
		if not line or line_count > MAX_LINES then break end
		process_line(line)
	end
	break_line()
	return page_blocks
end
