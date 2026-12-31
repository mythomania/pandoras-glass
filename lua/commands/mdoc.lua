-- Converts macro lines of mdoc(7), the manual page language of BSD, to text with the font escapes \fB, \fI and \fR. The meaning of a macro,
-- such as option or argument, is only preserved as its font.
--
-- text_from_macro_line(words, state): words: The macro without its dot, and its arguments. state: The same table for the whole page.
-- is_inline_macro(macro_name): Returns whether text_from_macro_line can convert this macro.
--: MdocState = { documented_command_name = String }

-- repeats_for_each_word: Whether text_before precedes each argument instead of only the first.
--: MacroStyle = { text_before = String, text_after = String, font = String, repeats_for_each_word = Boolean }
local function create_macro_style(font, text_before, text_after, repeats_for_each_word)
	--: is(font, String)
	--: is(text_before, Optional(String))
	--: is(text_after, Optional(String))
	--: is(repeats_for_each_word, Optional(Boolean))
	--: returns(MacroStyle)
	return { text_before = text_before or "", text_after = text_after or "", font = font, repeats_for_each_word = repeats_for_each_word == true }
end

local MACRO_STYLES = {
	Fl = create_macro_style("B", "\\-", "", true), Cm = create_macro_style("B"), Ic = create_macro_style("B"), Nm = create_macro_style("B"), Sy = create_macro_style("B"), Li = create_macro_style("B"),
	Ar = create_macro_style("I", "", "", true), Em = create_macro_style("I"), Pa = create_macro_style("I"), Va = create_macro_style("I"), Vt = create_macro_style("I"), Ft = create_macro_style("I"), Fa = create_macro_style("I"),
	Ev = create_macro_style("R"), Dv = create_macro_style("R"), Er = create_macro_style("R"), Ad = create_macro_style("R"), An = create_macro_style("R"), Tn = create_macro_style("R"), No = create_macro_style("R"), Ms = create_macro_style("R"),
	Fn = create_macro_style("B", "", "()"), In = create_macro_style("B", "<", ">"), Lk = create_macro_style("R"), Mt = create_macro_style("R"), Cd = create_macro_style("B"), Nd = create_macro_style("R", "\\- "),
	Op = create_macro_style("R", "[", "]"), Oo = create_macro_style("R", "["), Oc = create_macro_style("R", "", "]"), Aq = create_macro_style("R", "<", ">"), Ao = create_macro_style("R", "<"), Ac = create_macro_style("R", "", ">"),
	Bq = create_macro_style("R", "[", "]"), Bo = create_macro_style("R", "["), Bc = create_macro_style("R", "", "]"), Brq = create_macro_style("R", "{", "}"), Bro = create_macro_style("R", "{"), Brc = create_macro_style("R", "", "}"),
	Pq = create_macro_style("R", "(", ")"), Po = create_macro_style("R", "("), Pc = create_macro_style("R", "", ")"), Dq = create_macro_style("R", "\"", "\""), Do = create_macro_style("R", "\""), Dc = create_macro_style("R", "", "\""),
	Qq = create_macro_style("R", "\"", "\""), Qo = create_macro_style("R", "\""), Qc = create_macro_style("R", "", "\""), Sq = create_macro_style("R", "'", "'"), So = create_macro_style("R", "'"), Sc = create_macro_style("R", "", "'"),
	Ql = create_macro_style("B"), Xr = create_macro_style("R"), Sx = create_macro_style("R"), Rs = create_macro_style("R"), Re = create_macro_style("R"), St = create_macro_style("R"), Ux = create_macro_style("R", "UNIX"), Bx = create_macro_style("R", "BSD"),
	Fx = create_macro_style("R", "FreeBSD"), Nx = create_macro_style("R", "NetBSD"), Ox = create_macro_style("R", "OpenBSD"), Dx = create_macro_style("R", "DragonFly"), Bsx = create_macro_style("R", "BSD/OS"), At = create_macro_style("R", "AT&T UNIX"),
	Ns = create_macro_style("R"), Ap = create_macro_style("R", "'"), Pf = create_macro_style("R"), Eo = create_macro_style("R"), Ec = create_macro_style("R"), Bk = create_macro_style("R"), Ek = create_macro_style("R"),
	["%A"] = create_macro_style("R"), ["%T"] = create_macro_style("R"), ["%D"] = create_macro_style("R"), ["%R"] = create_macro_style("R"), ["%B"] = create_macro_style("R"), ["%J"] = create_macro_style("R"), ["%N"] = create_macro_style("R"),
} --: is(MACRO_STYLES, Map(String, MacroStyle))
-- These end with the line, even if other macros follow in it.
local ENCLOSING_MACROS = { Op = true, Aq = true, Bq = true, Brq = true, Pq = true, Dq = true, Qq = true, Sq = true } --: is(ENCLOSING_MACROS, Set(String))
local OPENING_MACROS = { Oo = true, Ao = true, Bo = true, Bro = true, Po = true, Do = true, Qo = true, So = true, Eo = true } --: is(OPENING_MACROS, Set(String))
local CLOSING_MACROS = { Oc = true, Ac = true, Bc = true, Brc = true, Pc = true, Dc = true, Qc = true, Sc = true, Ec = true } --: is(CLOSING_MACROS, Set(String))

local M = {}


function M.is_inline_macro(macro_name)
	--: is(macro_name, String)
	--: returns(Boolean)
	return MACRO_STYLES[macro_name] ~= nil
end

function M.text_from_macro_line(words, state)
	--: is(words, List(String))
	--: is(state, MdocState)
	--: returns(String)
	local parts, closing_texts = {}, {}
	--: is(parts, List(String)); is(closing_texts, List(String))
	local is_attached = true
	local function append_text(text, attaches_to_previous)
		--: is(text, String)
		--: is(attaches_to_previous, Boolean)
		--: returns()
		if text == "" then return end
		parts[#parts + 1] = (is_attached or attaches_to_previous) and text or " " .. text
		is_attached = false
	end
	local current_style = nil
	--: is(current_style, Optional(MacroStyle))
	local argument_count = 0
	local macro_name = ""
	local function finish_macro()
		if current_style and argument_count == 0 then
			local macro_text = current_style.text_before .. (macro_name == "Nm" and state.documented_command_name or macro_name == "Ar" and "file ..." or "") .. current_style.text_after
			if macro_text ~= "" then
				append_text(current_style.font == "R" and macro_text or "\\f" .. current_style.font .. macro_text .. "\\fR", CLOSING_MACROS[macro_name] == true)
				if OPENING_MACROS[macro_name] or macro_name == "Ap" then is_attached = true end
			end
		end
		current_style = nil
	end
	for index, word in ipairs(words) do
		local is_macro = MACRO_STYLES[word] and (index == 1 or #word > 1)
		if is_macro then
			finish_macro()
			macro_name, argument_count = word, 0
			if word == "Ns" or word == "Ap" and index > 1 then
				is_attached = true
				if word == "Ap" then append_text("'", true) is_attached = true end
			elseif ENCLOSING_MACROS[word] then
				local macro_style = MACRO_STYLES[word]
				if macro_style then
					append_text(macro_style.text_before, false)
					is_attached = true
					closing_texts[#closing_texts + 1] = macro_style.text_after
				end
			else
				current_style = MACRO_STYLES[word]
			end
		elseif #word == 1 and word:find("[%.,:;%)%]%?!]") then
			-- "Fl A , -askpass" means -A, --askpass.
			local continued_style = current_style and current_style.repeats_for_each_word and argument_count > 0 and current_style or nil
			finish_macro()
			append_text(word, true)
			current_style = continued_style
		elseif #word == 1 and word:find("[%(%[]") then
			finish_macro()
			append_text(word, false)
			is_attached = true
		elseif current_style then
			argument_count = argument_count + 1
			local font = current_style.font
			if macro_name == "Pf" and argument_count == 1 then
				append_text(word, false)
				is_attached = true
			elseif macro_name == "Xr" and argument_count == 2 then
				append_text("(" .. word .. ")", true)
			else
				-- The arguments of Fl don't contain the dash. A "|" between two of them isn't an option.
				local prefix = (argument_count == 1 or current_style.repeats_for_each_word) and word ~= "|" and current_style.text_before or ""
				local styled_text = prefix .. word .. (argument_count == 1 and current_style.text_after or "")
				append_text(font == "R" and styled_text or "\\f" .. font .. styled_text .. "\\fR", false)
				if argument_count == 1 and OPENING_MACROS[macro_name] then current_style = nil end
			end
		else
			append_text(word, false)
		end
	end
	finish_macro()
	for index = #closing_texts, 1, -1 do append_text(closing_texts[index] or "", true) end
	return table.concat(parts)
end

return M
