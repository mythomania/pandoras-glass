-- Reads manual pages, written with the macros of man(7) or mdoc(7), as far as what they say about commands depends on it: the
-- paragraphs, their indentation and fonts. Pages may define macros of their own, with conditions and numbers; these are
-- carried out. Drawings, equations, traps and the size of a sheet aren't.
--
--   roff(source, include) -> commands.blocks' Blocks. include(name) -> the source of another page that this one is or
--     contains, or nil (".so man1/other.1")
local blocks = require("commands.blocks")
local mdoc = require("commands.mdoc")

-- The indentation that groff gives a paragraph below its tag, in columns.
local STEP = 7
-- More lines than this come only of a macro that calls itself.
local MOST_LINES = 2000000

local SPECIAL = {
	hy = "-", ["-"] = "-", mi = "-", en = "-", em = "--", bu = "*", ["aq"] = "'", ["cq"] = "'", ["oq"] = "'", dq = "\"", lq = "\"", rq = "\"",
	ga = "`", ["^"] = "^", ha = "^", ti = "~", rs = "\\", sl = "/", ba = "|", bv = "|", br = "|", lB = "[", rB = "]", lC = "{", rC = "}",
	la = "<", ra = ">", ["<="] = "<=", [">="] = ">=", ["!="] = "!=", ["->"] = "->", ["<-"] = "<-", co = "(C)", rg = "(R)", tm = "(TM)", ["+-"] = "+-",
	mu = "x", ["at"] = "@", sh = "#", Do = "$", eq = "=", pl = "+", ["**"] = "*", ["*A"] = "A", ul = "_", ["ru"] = "_", ["cu"] = "", ["'e"] = "é", fo = "<", fc = ">",
	Fo = "<<", Fc = ">>", Cs = "o", ["de"] = "°", ["aa"] = "'", ["bs"] = "", ["sc"] = "§", ["dg"] = "+", ["ss"] = "ß", [":a"] = "ä", [":o"] = "ö", [":u"] = "ü",
}
--: is(SPECIAL, Map(String, String))

--: Frame = { lines = List(String), at = Number, arguments = List(String), name = String }
--: Text = { texts = List(String), fonts = List(String) }

local function split(text)
	--: is(text, String)
	--: returns(List(String))
	local lines = {}
	for line in (text:gsub("\r\n", "\n") .. "\n"):gmatch("(.-)\n") do lines[#lines + 1] = line end
	return lines
end

-- The words of a control line. "a b" is one word, and "" in it a quote.
local function words_of(rest)
	--: is(rest, String)
	--: returns(List(String))
	local words, at = {}, 1
	while true do
		at = rest:find("[^ \t]", at) or #rest + 1
		if at > #rest or rest:sub(at, at + 1) == "\\\"" then return words end
		local word = {}
		if rest:sub(at, at) == "\"" then
			at = at + 1
			while true do
				local quote = rest:find("\"", at, true) or #rest + 1
				word[#word + 1] = rest:sub(at, quote - 1)
				at = quote + 1
				if rest:sub(at, at) ~= "\"" then break end
				word[#word + 1] = "\""
				at = at + 1
			end
		else
			while true do
				local character = rest:sub(at, at)
				if character == "" or character == " " or character == "\t" then break end
				local width = character == "\\" and 2 or 1
				if rest:sub(at, at + 1) == "\\\"" then break end
				word[#word + 1] = rest:sub(at, at + width - 1)
				at = at + width
			end
		end
		words[#words + 1] = table.concat(word)
	end
end

-- The parts of text between the places where `by` stands.
local function pieces(text, by)
	--: is(text, String)
	--: is(by, String)
	--: returns(List(String))
	local parts, at = {}, 1
	while true do
		local from = text:find(by, at, true)
		if not from then break end
		parts[#parts + 1] = text:sub(at, from - 1)
		at = from + #by
	end
	parts[#parts + 1] = text:sub(at)
	return parts
end

return function(source, include)
	--: is(source, String)
	--: is(include, Function({ String }, { Optional(String) }))
	local found = {}
	--: is(found, blocks.Blocks)
	local macros, strings, numbers, renamed = {}, { R = "(R)", Tm = "(TM)", lq = "\"", rq = "\"" }, { [".g"] = 1, [".$"] = 0 }, {}
	--: is(macros, Map(String, List(String)))
	--: is(strings, Map(String, String))
	--: is(numbers, Map(String, Number))
	--: is(renamed, Map(String, String))
	local frames = { { lines = split(source), at = 1, arguments = {}, name = "" } }
	--: is(frames, List(Frame))

	local font, font_before = "R", "R"
	local pending = { texts = {}, fonts = {} } --: is(pending, Text)
	-- outer: the depth of what isn't below a tag. inner: how much deeper what's below the last one is. sideways: for one paragraph
	local outer, inner, sideways = STEP, 0, 0
	local kept_outer = {} --: is(kept_outer, List(Number))
	local is_filled, waits_for_tag, joins = true, false, false
	-- What mdoc is in: the kind of each list, and what .Nm without a name is.
	local lists = {} --: is(lists, List(String))
	local state = { name = "" } --: is(state, mdoc.State)
	local section = ""
	local if_taken = {} --: is(if_taken, List(Boolean))
	local font_once = nil --: is(font_once, Optional(String))
	local number_of

	local function set_font(name)
		--: is(name, String)
		--: returns()
		local next_font = name == "P" and font_before or name == "" and font_before
			or (name == "B" or name == "3" or name == "CB" or name == "b" or name == "BI" or name == "CBI" or name == "4") and "B"
			or (name == "I" or name == "2" or name == "CI" or name == "i") and "I" or "R"
		font_before, font = font, next_font
	end

	-- Reads a name after an escape: x, (xx or [name]. Returns it and where the text goes on.
	local function name_at(text, at)
		--: is(text, String)
		--: is(at, Number)
		--: returns(String, Number)
		local first = text:sub(at, at)
		if first == "(" then return text:sub(at + 1, at + 2), at + 3 end
		if first == "[" then
			local close = text:find("]", at, true) or #text
			return text:sub(at + 1, close - 1), close + 1
		end
		return first, at + 1
	end
	-- Something between two equal characters, as in \w'text'
	local function quoted_at(text, at)
		--: is(text, String)
		--: is(at, Number)
		--: returns(String, Number)
		local close = text:find(text:sub(at, at), at + 1, true) or #text
		return text:sub(at + 1, close - 1), close + 1
	end

	-- What is replaced before a line is looked at: strings, numbers, and the arguments of a macro.
	local function interpolate(line)
		--: is(line, String)
		--: returns(String)
		if not line:find("\\[%*n%$w]") then return line end
		for _ = 1, 8 do
			local out, at, changed = {}, 1, false
			while true do
				local slash = line:find("\\", at, true)
				if not slash then break end
				out[#out + 1] = line:sub(at, slash - 1)
				local kind = line:sub(slash + 1, slash + 1)
				at = slash + 2
				if kind == "*" then
					local name
					name, at = name_at(line, at)
					out[#out + 1] = strings[name:match("^%S*") or ""] or ""
					changed = true
				elseif kind == "n" then
					local sign = line:sub(at, at)
					if sign == "+" or sign == "-" then at = at + 1 end
					local name
					name, at = name_at(line, at)
					local frame = frames[#frames]
					out[#out + 1] = ("%d"):format(name == ".$" and frame and #frame.arguments or numbers[name] or 0)
				elseif kind == "w" then
					local text
					text, at = quoted_at(line, at)
					out[#out + 1] = ("%d"):format(#text:gsub("\\f.", ""))
				elseif kind == "\"" then
					out[#out + 1] = line:sub(slash)
					at = #line + 1
				else
					out[#out + 1] = line:sub(slash, slash + 1)
				end
			end
			if not changed then
				out[#out + 1] = line:sub(at)
				return table.concat(out)
			end
			out[#out + 1] = line:sub(at)
			line = table.concat(out)
		end
		return line
	end

	local function put(text)
		--: is(text, String)
		--: returns()
		if text == "" then return end
		pending.texts[#pending.texts + 1] = text
		pending.fonts[#pending.fonts + 1] = font:rep(#text)
	end

	-- Adds text to the paragraph, with its escapes carried out.
	local function add(line)
		--: is(line, String)
		--: returns()
		if #pending.texts > 0 and not joins then put(" ") end
		joins = false
		local at = 1
		while true do
			local slash = line:find("\\", at, true)
			if not slash then break end
			put(line:sub(at, slash - 1))
			local kind = line:sub(slash + 1, slash + 1)
			at = slash + 2
			if kind == "f" then
				local name
				name, at = name_at(line, at)
				set_font(name)
			elseif kind == "-" then put("-")
			elseif kind == "e" or kind == "\\" or kind == "E" then put("\\")
			elseif kind == " " or kind == "~" or kind == "0" then put(" ")
			elseif kind == "(" or kind == "[" then
				local name
				name, at = name_at(line, slash + 1)
				local code = name:match("^u(%x%x%x%x)$")
				local value = code and tonumber(code, 16)
				put(SPECIAL[name] or value and value < 128 and string.char(value) or value and "?" or "")
			elseif kind == "'" then put("'")
			elseif kind == "`" then put("`")
			elseif kind == "." then put(".")
			-- No escapes, so they are what they stand for.
			elseif kind:find("[=@+;<>_]") then put(kind)
			elseif kind == "t" then put("\t")
			elseif kind == "s" then
				at = line:match("^[%+%-]?%d%d?()", at) or line:match("^%b[]()", at) or line:match("^[%+%-]?%(%d%d()", at) or at
			elseif kind == "h" then
				local text
				text, at = quoted_at(line, at)
				if not text:find("^%-") and text:find("[1-9]") then put(" ") end
			elseif kind == "v" or kind == "D" or kind == "l" or kind == "L" or kind == "o" or kind == "X" or kind == "N" or kind == "b" or kind == "A" or kind == "Z" then
				local text
				text, at = quoted_at(line, at)
				if kind == "o" then put(text:sub(1, 1))
				elseif kind == "N" then
					local value = tonumber(text)
					if value and value >= 32 and value < 128 then put(string.char(value)) end
				end
			elseif kind == "m" or kind == "M" or kind == "F" or kind == "k" or kind == "Y" or kind == "V" then
				local _
				_, at = name_at(line, at)
			elseif kind == "c" then joins = true
			elseif kind == "\"" or kind == "#" then
				at = #line + 1
			end
		end
		put(line:sub(at))
	end

	local function flush(kind)
		--: is(kind, blocks.Kind)
		--: returns()
		if #pending.texts == 0 then return end
		local text, fonts = table.concat(pending.texts), table.concat(pending.fonts)
		pending = { texts = {}, fonts = {} }
		joins = false
		if kind ~= "line" then text, fonts = blocks.tidy(text, fonts) end
		if text:find("%S") then found[#found + 1] = blocks.new(kind, kind == "heading" and 0 or kind == "subheading" and 3 or math.max(outer + inner + sideways, 0), text, fonts, false) end
	end
	local function break_line()
		flush(is_filled and "text" or "line")
		sideways = 0
	end
	-- A tag, which what comes next explains.
	local function tag()
		local before = #found
		local kept = inner
		inner = 0
		flush("text")
		inner = kept
		local last = found[#found]
		if last and #found > before then last.tag = true end
	end
	local function plain_font() font, font_before = "R", "R" end

	function number_of(text, base)
		--: is(text, String)
		--: is(base, Number)
		--: returns(Number)
		text = text:gsub("[%s%(%)]", "")
		local value, at = nil, 1
		--: is(value, Optional(Number))
		local operator, sign = "+", 1
		while at <= #text do
			local digits, unit, after = text:match("^(%d+%.?%d*)([a-zA-Z]?)()", at)
			if digits and after then
				local number = (tonumber(digits) or 0) * (unit == "i" and 10 or sign)
				sign = 1
				local left = value or 0
				if operator == "+" then value = left + number
				elseif operator == "-" then value = left - number
				elseif operator == "*" then value = left * number
				elseif operator == "/" then value = number ~= 0 and math.floor(left / number) or 0
				elseif operator == "%" then value = number ~= 0 and left % number or 0
				elseif operator == ">" then value = left > number and 1 or 0
				elseif operator == "<" then value = left < number and 1 or 0
				elseif operator == ">=" then value = left >= number and 1 or 0
				elseif operator == "<=" then value = left <= number and 1 or 0
				elseif operator == "&" then value = left > 0 and number > 0 and 1 or 0
				elseif operator == ":" then value = (left > 0 or number > 0) and 1 or 0
				else value = left == number and 1 or 0 end
				at = after
			else
				local two = text:sub(at, at + 1)
				if two == ">=" or two == "<=" or two == "==" then
					operator, at = two, at + 2
				else
					local one = text:sub(at, at)
					if one:find("[%+%-%*/%%<>=&:]") then operator = one else return value or base end
					at = at + 1
				end
			end
		end
		return value or base
	end

	-- Whether a condition holds, and what comes after it.
	local function condition(rest)
		--: is(rest, String)
		--: returns(Boolean, String)
		rest = rest:match("^%s*(.*)$") or ""
		local negated = false
		if rest:sub(1, 1) == "!" then negated, rest = true, rest:sub(2) end
		local holds, after
		local kind = rest:sub(1, 1)
		if rest:find("^[notev]%f[%s\\{]") then
			holds, after = kind == "n" or kind == "o", rest:sub(2)
		elseif rest:find("^[dr]%s*%S+") and rest:find("^[drmFS]%s+") then
			local name, more = rest:match("^.%s*(%S+)(.*)$")
			name = name or ""
			if kind == "d" then holds = macros[name] ~= nil or strings[name] ~= nil else holds = numbers[name] ~= nil end
			after = more or ""
		elseif kind:find("[%d%(%-\\]") then
			local expression, more = rest:match("^(%b()%S*)(.*)$")
			if not expression then expression, more = rest:match("^([^%s\\{]*)(.*)$") end
			holds, after = number_of(expression or "", 0) > 0, more or ""
		elseif kind ~= "" and not kind:find("%w") then
			local parts = pieces(rest:sub(2), kind)
			holds, after = parts[1] == parts[2], table.concat(parts, kind, 3)
		else
			holds, after = false, rest:match("^%S+(.*)$") or ""
		end
		if negated then holds = not holds end
		return holds, (after:match("^%s*(.*)$") or "")
	end

	local function next_line()
		--: returns(Optional(String))
		while true do
			local frame = frames[#frames]
			if not frame then return nil end
			local line = frame.lines[frame.at]
			if line then
				frame.at = frame.at + 1
				-- A line that goes on in the next.
				while line:find("\\$") and not line:find("\\\\$") and frame.lines[frame.at] do
					line = line:sub(1, -2) .. (frame.lines[frame.at] or "")
					frame.at = frame.at + 1
				end
				return line
			end
			if #frames == 1 then return nil end
			table.remove(frames)
		end
	end

	local run

	-- Passes over a branch that isn't taken, which ends with \}.
	local function skip(rest)
		--: is(rest, String)
		--: returns()
		if not rest:find("^\\{") then return end
		local open = 0
		local line = rest
		--: is(line, Optional(String))
		while line do
			for mark in line:gmatch("\\([{}])") do open = open + (mark == "{" and 1 or -1) end
			if open <= 0 then return end
			line = next_line()
		end
	end
	local function take(rest)
		--: is(rest, String)
		--: returns()
		rest = rest:gsub("^\\{%s*", "")
		if rest ~= "" and rest ~= "\\" then run(rest) end
	end

	-- The arguments of a macro in its own lines.
	local function with_arguments(line, arguments, name)
		--: is(line, String)
		--: is(arguments, List(String))
		--: is(name, String)
		--: returns(String)
		if not line:find("\\", 1, true) then return line end
		line = line:gsub("\\\\", "\\"):gsub("\\%$(%d)", function(digit)
			return digit == "0" and name or arguments[tonumber(digit) or 0] or ""
		end)
		return (line:gsub("\\%$[%*@]", function() return table.concat(arguments, " ") end))
	end

	local function table_rows()
		-- Until the line with a ".", which ends what says how the columns look.
		local tab = "\t"
		local options = next_line()
		if options and options:find(";%s*$") then
			tab = options:match("tab%s*%((.)%)") or tab
		elseif options and options:find("%.%s*$") then
			options = nil
		end
		while options do
			local line = next_line()
			if not line or line:find("%.%s*$") then break end
		end
		while true do
			local line = next_line()
			if not line or line:find("^[%.']%s*TE") then return end
			if line:find("^[%.']%s*T&") then
				repeat line = next_line() until not line or line:find("%.%s*$")
			elseif line:find("^[%.']") or line:find("^[_=%s]*$") then
				-- Lines between rows, and requests for how they look.
			else
				local text = line
				while text:find("T{%s*$") do
					text = text:gsub("T{%s*$", "")
					local more = next_line()
					while more and not more:find("^T}") do
						if not more:find("^[%.']") then text = text .. more .. " "
						else text = text .. (more:match("^[%.']%s*[BIR]+%s+(.*)$") or "") .. " " end
						more = next_line()
					end
					text = text .. (more and more:sub(3) or "")
				end
				local cells = pieces(text, tab)
				local is_first = true
				for _, cell in ipairs(cells) do
					if is_first then add(interpolate(cell))
					else
						joins = true
						put("\t")
						joins = true
						add(interpolate(cell))
					end
					is_first = false
					plain_font()
				end
				flush("line")
			end
		end
	end

	-- Text whose fonts take turns, as .BR has it.
	local function turns(arguments, first, second)
		--: is(arguments, List(String))
		--: is(first, String)
		--: is(second, String)
		--: returns()
		local out = {}
		for index, word in ipairs(arguments) do out[index] = "\\f" .. (index % 2 == 1 and first or second) .. word end
		add(table.concat(out) .. "\\fR")
		plain_font()
	end

	local function heading(kind, arguments)
		--: is(kind, blocks.Kind)
		--: is(arguments, List(String))
		--: returns()
		break_line()
		plain_font()
		outer, inner, kept_outer, is_filled = STEP, 0, {}, true
		if #arguments == 0 then
			local line = next_line()
			if line then arguments = { line } end
		end
		add(table.concat(arguments, " "))
		if kind == "heading" then section = table.concat(arguments, " ") end
		flush(kind)
		plain_font()
	end

	local function paragraph()
		break_line()
		inner = 0
		plain_font()
	end

	local request

	-- A line of text, or one for a font alone.
	local function text_line(line)
		--: is(line, String)
		--: returns()
		if line == "" then
			if #pending.texts > 0 then break_line() end
			return
		end
		if not is_filled then
			add(line)
			if not joins then flush(waits_for_tag and "text" or "line") end
		else
			if line:find("^%s") and #pending.texts > 0 then break_line() end
			add(line)
			-- Columns made with spaces stay as they are.
			if line:find("^%s+%S.-%s%s%s*%S") and not waits_for_tag then flush("line") end
		end
		if font_once then font_once = nil plain_font() end
		if waits_for_tag and not joins then
			waits_for_tag = false
			local last = found[#found]
			if not is_filled and last then last.tag = true else tag() end
		end
	end

	local function mdoc_request(name, arguments)
		--: is(name, String)
		--: is(arguments, List(String))
		--: returns(Boolean)
		if name == "Dd" or name == "Dt" or name == "Os" or name == "Bk" or name == "Ek" then return true end
		if name == "Sh" then heading("heading", arguments)
		elseif name == "Ss" then heading("subheading", arguments)
		elseif name == "Pp" then
			break_line()
			plain_font()
		elseif name == "Bl" then
			break_line()
			lists[#lists + 1] = arguments[1] or ""
			kept_outer[#kept_outer + 1] = outer
			outer, inner = outer + inner, 0
		elseif name == "El" then
			break_line()
			lists[#lists] = nil
			outer, inner = table.remove(kept_outer) or STEP, 0
			-- Back below the tag of the list around it.
			if #lists > 0 then inner = STEP end
		elseif name == "It" then
			break_line()
			plain_font()
			inner = 0
			local kind = lists[#lists] or ""
			if kind == "-column" then
				local cells = {}
				for index, word in ipairs(arguments) do cells[index] = word == "Ta" and "\t" or word end
				add(table.concat(cells, " "))
				flush("line")
			elseif #arguments > 0 then
				if arguments[#arguments] == "Xo" then
					-- What the item is called goes on until .Xc.
					arguments[#arguments] = nil
					local line
					repeat
						line = next_line()
						local macro, rest = (line or ""):match("^%.%s*(%S+)(.*)$")
						if macro and macro ~= "Xc" and rest then
							arguments[#arguments + 1] = macro
							for _, word in ipairs(words_of(rest)) do arguments[#arguments + 1] = word end
						end
					until not line or macro == "Xc"
				end
				add(mdoc.text(arguments, state))
				tag()
				inner = STEP
			else
				inner = STEP
			end
		elseif name == "Bd" then
			break_line()
			kept_outer[#kept_outer + 1] = outer
			is_filled = not (arguments[1] == "-literal" or arguments[1] == "-unfilled")
		elseif name == "Ed" then
			break_line()
			outer = table.remove(kept_outer) or STEP
			is_filled = true
		elseif name == "D1" or name == "Dl" then
			break_line()
			add(mdoc.text(arguments, state))
			flush("line")
		elseif name == "Nm" and (state.name == "" or #arguments == 0 or arguments[1] ~= nil) and mdoc.is_inline("Nm") then
			if state.name == "" and arguments[1] then state.name = arguments[1] end
			-- In a synopsis each .Nm begins a form of its own.
			if section == "SYNOPSIS" and #pending.texts > 0 then break_line() end
			table.insert(arguments, 1, "Nm")
			text_line(mdoc.text(arguments, state))
		elseif mdoc.is_inline(name) then
			table.insert(arguments, 1, name)
			if name == "Ns" or name == "Oc" or name == "Pc" or name == "Bc" or name == "Brc" or name == "Dc" or name == "Qc" or name == "Sc" or name == "Ac" then joins = true end
			if name == "Pf" or name == "Oo" or name == "Po" or name == "Bro" or name == "Bo" then
				text_line(mdoc.text(arguments, state))
				if #arguments == 1 then joins = true end
			else
				text_line(mdoc.text(arguments, state))
			end
		else
			return false
		end
		return true
	end

	local is_mdoc = source:find("^%.%s*Dd%s") ~= nil or source:find("\n%.%s*Dd%s") ~= nil

	function request(name, rest)
		--: is(name, String)
		--: is(rest, String)
		--: returns()
		name = renamed[name] or name
		local own = macros[name]
		if own then
			local arguments = words_of(rest)
			local lines = {}
			for index, line in ipairs(own) do lines[index] = with_arguments(line, arguments, name) end
			if #frames < 60 then frames[#frames + 1] = { lines = lines, at = 1, arguments = arguments, name = name } end
			return
		end
		if name == "if" or name == "ie" then
			local holds, after = condition(rest)
			if name == "ie" then if_taken[#if_taken + 1] = holds end
			if holds then take(after) else skip(after) end
			return
		elseif name == "el" then
			local taken = table.remove(if_taken)
			rest = rest:match("^%s*(.*)$") or ""
			if taken == false then take(rest) else skip(rest) end
			return
		end
		if is_mdoc and mdoc_request(name, words_of(rest)) then return end
		local arguments = words_of(rest)
		local first = arguments[1]
		if name == "SH" then heading("heading", arguments)
		elseif name == "SS" then heading("subheading", arguments)
		elseif name == "PP" or name == "P" or name == "LP" then paragraph()
		elseif name == "TP" or name == "TQ" then
			break_line()
			plain_font()
			if waits_for_tag then tag() end
			inner = first and number_of(first, STEP) or STEP
			if inner < 1 then inner = STEP end
			waits_for_tag = true
		elseif name == "IP" then
			break_line()
			plain_font()
			inner = arguments[2] and number_of(arguments[2], STEP) or inner > 0 and inner or STEP
			if inner < 1 then inner = STEP end
			if first and first ~= "" then
				add(first)
				tag()
				plain_font()
			end
		elseif name == "HP" then
			paragraph()
		elseif name == "RS" then
			break_line()
			kept_outer[#kept_outer + 1] = outer
			kept_outer[#kept_outer + 1] = inner
			outer = outer + (first and number_of(first, STEP) or inner > 0 and inner or STEP)
			inner = 0
		elseif name == "RE" then
			break_line()
			inner = table.remove(kept_outer) or 0
			outer = table.remove(kept_outer) or STEP
		elseif name == "B" or name == "I" or name == "SB" or name == "SM" or name == "R" or name == "CW" then
			local new = (name == "B" or name == "SB") and "B" or name == "I" and "I" or "R"
			if first then
				font = new
				text_line(table.concat(arguments, " "))
				plain_font()
			elseif new ~= "R" then
				font, font_once = new, new
			end
		elseif name == "BR" or name == "RB" or name == "BI" or name == "IB" or name == "IR" or name == "RI" then
			turns(arguments, name:sub(1, 1), name:sub(2, 2))
			if not is_filled then flush(waits_for_tag and "text" or "line") end
			if waits_for_tag and not joins then
				waits_for_tag = false
				local last = found[#found]
				if not is_filled and last then last.tag = true else tag() end
			end
		elseif name == "MR" then
			text_line("\\fB" .. (first or "") .. "\\fR(" .. (arguments[2] or "") .. ")" .. (arguments[3] or ""))
		elseif name == "UR" or name == "MT" then add(first or "")
		elseif name == "UE" or name == "ME" then
			joins = true
			add(first or "")
		elseif name == "OP" then
			add("[\\fB" .. (first or "") .. "\\fR" .. (arguments[2] and " \\fI" .. arguments[2] .. "\\fR" or "") .. "]")
		elseif name == "SY" then
			break_line()
			add("\\fB" .. (first or "") .. "\\fR")
		elseif name == "YS" then break_line()
		elseif name == "br" then
			if not waits_for_tag then break_line() end
		elseif name == "sp" then
			if not waits_for_tag then break_line() end
		elseif name == "nf" or name == "EX" or name == "Vb" and false then
			break_line()
			is_filled = false
		elseif name == "fi" or name == "EE" then
			break_line()
			is_filled = true
		elseif name == "in" then
			break_line()
			if first then
				local by = number_of(first:gsub("^[%+%-]", ""), 0)
				if first:find("^%+") then outer = outer + by
				elseif first:find("^%-") then outer = outer - by
				else outer = by end
			else
				outer = STEP
			end
		elseif name == "ti" then
			break_line()
			if first then sideways = number_of(first:gsub("^[%+%-]", ""), 0) * (first:find("^%-") and -1 or 1) end
			if not (first and first:find("^[%+%-]")) then sideways = sideways - outer - inner end
		elseif name == "ft" then set_font(first or "P")
		elseif name == "de" or name == "am" or name == "de1" or name == "ig" then
			local lines = name == "am" and first and macros[first] or {}
			local ending = name == "ig" and first or arguments[2] or "."
			while true do
				local line = next_line()
				if not line or line:find("^[%.']%s*" .. (ending == "." and "%." or ending:gsub("%p", "%%%0")) .. "%s*$") then break end
				lines[#lines + 1] = line
			end
			-- Pages replace some of man's own, for how they look. What those mean stays.
			if first and name ~= "ig" and not (first == "SH" or first == "SS" or first == "TP" or first == "IP" or first == "PP" or first == "RS" or first == "RE" or first == "TH"
				or first == "UR" or first == "UE" or first == "MT" or first == "ME" or first == "EX" or first == "EE" or first == "SY" or first == "YS" or first == "OP" or first == "TQ" or first == "MR") then
				macros[first] = lines
			end
		elseif name == "ds" or name == "ds1" or name == "as" then
			local key, text = rest:match("^%s*(%S+)%s?(.*)$")
			if key and text then
				text = text:gsub("^\"", "")
				strings[key] = (name == "as" and strings[key] or "") .. text
			end
		elseif name == "nr" then
			if first and arguments[2] then
				local text = arguments[2]
				local by = number_of(text:gsub("^[%+%-]", ""), 0)
				numbers[first] = text:find("^%+") and (numbers[first] or 0) + by or text:find("^%-") and (numbers[first] or 0) - by or by
			end
		elseif name == "rr" then
			if first then numbers[first] = nil end
		elseif name == "rm" then
			for _, gone in ipairs(arguments) do
				macros[gone] = nil
				strings[gone] = nil
			end
		elseif name == "rn" or name == "als" then
			local from, to = first, arguments[2]
			if name == "als" then from, to = to, from end
			if from and to then
				if macros[from] then macros[to] = macros[from] elseif from ~= to then renamed[to] = renamed[from] or from end
				if renamed[from] == to then renamed[from] = nil end
			end
		elseif name == "so" or name == "mso" then
			local page = name == "so" and first and include(first)
			if page and #frames < 10 then
				if not is_mdoc then is_mdoc = page:find("^%.%s*Dd%s") ~= nil or page:find("\n%.%s*Dd%s") ~= nil end
				frames[#frames + 1] = { lines = split(page), at = 1, arguments = {}, name = "" }
			end
		elseif name == "TS" then
			break_line()
			plain_font()
			table_rows()
		elseif name == "EQ" or name == "PS" then
			local line
			repeat line = next_line() until not line or line:find("^[%.']%s*[EP][NE]")
		end
	end

	function run(line)
		--: is(line, String)
		--: returns()
		-- "\}" ends a branch that was taken.
		if line:find("\\}", 1, true) then
			line = line:gsub("\\}", "")
			if line:find("^[%.']?%s*$") then return end
		end
		local name, rest = line:match("^[%.']%s*([^%s\\]+)(.*)$")
		if name and rest and line:find("^[%.']") then
			if name == "de" or name == "am" or name == "de1" or name == "ig" then return request(name, rest) end
			return request(name, interpolate(rest))
		elseif line:find("^[%.']") then
			return
		end
		text_line(interpolate(line))
	end

	local count = 0
	while true do
		local line = next_line()
		count = count + 1
		if not line or count > MOST_LINES then break end
		run(line)
	end
	break_line()
	return found
end
