-- The words of BSD's language for pages, mdoc(7), as text with fonts. It says what each word is (an option, an argument), which
-- here is kept as the font that man pages show it in.
--
--   mdoc(words, state) -> text with \fB, \fI and \fR in it; words: of one line, the first its macro without the dot
--   mdoc.is_inline(name) -> whether that's a macro for words in a line
--: State = { name = String }

-- What stands before and after what a macro is given, and its font.
--: Look = { before = String, after = String, font = String, each = Boolean }
local function look(font, before, after, each)
	--: is(font, String)
	--: is(before, Optional(String))
	--: is(after, Optional(String))
	--: is(each, Optional(Boolean))
	return { before = before or "", after = after or "", font = font, each = each == true }
end
--: is_function(look, { String, Optional(String), Optional(String), Optional(Boolean) }, { Look })

local LOOKS = {
	Fl = look("B", "\\-", "", true), Cm = look("B"), Ic = look("B"), Nm = look("B"), Sy = look("B"), Li = look("B"),
	Ar = look("I", "", "", true), Em = look("I"), Pa = look("I"), Va = look("I"), Vt = look("I"), Ft = look("I"), Fa = look("I"),
	Ev = look("R"), Dv = look("R"), Er = look("R"), Ad = look("R"), An = look("R"), Tn = look("R"), No = look("R"), Ms = look("R"),
	Fn = look("B", "", "()"), In = look("B", "<", ">"), Lk = look("R"), Mt = look("R"), Cd = look("B"), Nd = look("R", "\\- "),
	Op = look("R", "[", "]"), Oo = look("R", "["), Oc = look("R", "", "]"), Aq = look("R", "<", ">"), Ao = look("R", "<"), Ac = look("R", "", ">"),
	Bq = look("R", "[", "]"), Bo = look("R", "["), Bc = look("R", "", "]"), Brq = look("R", "{", "}"), Bro = look("R", "{"), Brc = look("R", "", "}"),
	Pq = look("R", "(", ")"), Po = look("R", "("), Pc = look("R", "", ")"), Dq = look("R", "\"", "\""), Do = look("R", "\""), Dc = look("R", "", "\""),
	Qq = look("R", "\"", "\""), Qo = look("R", "\""), Qc = look("R", "", "\""), Sq = look("R", "'", "'"), So = look("R", "'"), Sc = look("R", "", "'"),
	Ql = look("B"), Xr = look("R"), Sx = look("R"), Rs = look("R"), Re = look("R"), St = look("R"), Ux = look("R", "UNIX"), Bx = look("R", "BSD"),
	Fx = look("R", "FreeBSD"), Nx = look("R", "NetBSD"), Ox = look("R", "OpenBSD"), Dx = look("R", "DragonFly"), Bsx = look("R", "BSD/OS"), At = look("R", "AT&T UNIX"),
	Ns = look("R"), Ap = look("R", "'"), Pf = look("R"), Eo = look("R"), Ec = look("R"), Bk = look("R"), Ek = look("R"),
	["%A"] = look("R"), ["%T"] = look("R"), ["%D"] = look("R"), ["%R"] = look("R"), ["%B"] = look("R"), ["%J"] = look("R"), ["%N"] = look("R"),
} --: is(LOOKS, Map(String, Look))
-- These close with the words of the line, also if other macros come in between.
local AROUND = { Op = true, Aq = true, Bq = true, Brq = true, Pq = true, Dq = true, Qq = true, Sq = true } --: is(AROUND, Set(String))
local OPENS = { Oo = true, Ao = true, Bo = true, Bro = true, Po = true, Do = true, Qo = true, So = true, Eo = true } --: is(OPENS, Set(String))
local CLOSES = { Oc = true, Ac = true, Bc = true, Brc = true, Pc = true, Dc = true, Qc = true, Sc = true, Ec = true } --: is(CLOSES, Set(String))

local M = {}


function M.is_inline(name)
	--: is(name, String)
	return LOOKS[name] ~= nil
end

function M.text(words, state)
	--: is(words, List(String))
	--: is(state, State)
	local out, after = {}, {}
	--: is(out, List(String)); is(after, List(String))
	local glued = true
	local function put(text, joins)
		--: is(text, String)
		--: is(joins, Boolean)
		if text == "" then return end
		out[#out + 1] = (glued or joins) and text or " " .. text
		glued = false
	end
	local current = nil
	--: is(current, Optional(Look))
	local given = 0
	local name = ""
	local function finish()
		if current and given == 0 then
			local shown = current.before .. (name == "Nm" and state.name or name == "Ar" and "file ..." or "") .. current.after
			if shown ~= "" then
				put(current.font == "R" and shown or "\\f" .. current.font .. shown .. "\\fR", CLOSES[name] == true)
				if OPENS[name] or name == "Ap" then glued = true end
			end
		end
		current = nil
	end
	for index, word in ipairs(words) do
		local is_macro = LOOKS[word] and (index == 1 or #word > 1)
		if is_macro then
			finish()
			name, given = word, 0
			if word == "Ns" or word == "Ap" and index > 1 then
				glued = true
				if word == "Ap" then put("'", true) glued = true end
			elseif AROUND[word] then
				local shown = LOOKS[word]
				if shown then
					put(shown.before, false)
					glued = true
					after[#after + 1] = shown.after
				end
			else
				current = LOOKS[word]
			end
		elseif #word == 1 and word:find("[%.,:;%)%]%?!]") then
			-- "Fl A , -askpass" is -A, --askpass.
			local goes_on = current and current.each and given > 0 and current or nil
			finish()
			put(word, true)
			current = goes_on
		elseif #word == 1 and word:find("[%(%[]") then
			finish()
			put(word, false)
			glued = true
		elseif current then
			given = given + 1
			local font = current.font
			if name == "Pf" and given == 1 then
				put(word, false)
				glued = true
			elseif name == "Xr" and given == 2 then
				put("(" .. word .. ")", true)
			else
				-- An option is given without its dash, and a "|" between two isn't one.
				local before = (given == 1 or current.each) and word ~= "|" and current.before or ""
				local shown = before .. word .. (given == 1 and current.after or "")
				put(font == "R" and shown or "\\f" .. font .. shown .. "\\fR", false)
				if given == 1 and OPENS[name] then current = nil end
			end
		else
			put(word, false)
		end
	end
	finish()
	for index = #after, 1, -1 do put(after[index] or "", true) end
	return table.concat(out)
end

return M
