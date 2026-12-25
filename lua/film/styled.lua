-- What a line of subtitles says and how it looks, from an event of ASS, to which FFmpeg converts every other format.
--
--   styles(head) -> Styles; head: that of a file of ASS (its sections "Script Info" and "V4+ Styles"), or ""
--   styled(event, styles) -> Styled; event: "order,layer,style,name,left,right,vertical,effect,text", as FFmpeg gives it
--     (libavcodec/ass.h, ff_ass_get_dialog)
--   Styled:
--     text: UTF-8, its lines separated by "\n"
--     parts: a list of { text, bold, italic, underline, strike, color }, which together are the text. color: 0xAARRGGBB
--     place: where on the picture, as the keys of a number pad: 1 to 3 below, 4 to 6 in the middle, 7 to 9 above; 1,
--       4 and 7 left
--     event: all of it, with what isn't taken over: fonts, sizes, exact places, movements. Drawings are left out of the text
--
-- The format is in http://www.tcax.org/docs/ass-specs.htm; what that leaves open is done as libass does it.

--: Look = { bold = Boolean, italic = Boolean, underline = Boolean, strike = Boolean, color = Number }
--: Style = { look = Look, place = Number }
--: Styles = { named = Map(String, Style), breaks = Boolean }
--: Part = { text = String, bold = Boolean, italic = Boolean, underline = Boolean, strike = Boolean, color = Number }
--: Styled = { text = String, parts = List(Part), place = Number, event = String }

local WHITE = 0xffffffff
local PLAIN = { look = { bold = false, italic = false, underline = false, strike = false, color = WHITE }, place = 2 }
--: is(PLAIN, Style)

-- The colors of ASS have blue first and say how transparent they are: "&HAABBGGRR", or the same number in tens.
local function color_of(text, alpha)
	--: is(text, String)
	--: is(alpha, Optional(Number))
	local hex = text:match("^%s*&?[Hh](%x+)")
	local value = hex and tonumber(hex:sub(-8), 16) or tonumber(text:match("^%s*(%-?%d+)")) or 0xffffff
	value = value % 2 ^ 32
	local clear, blue, green, red = math.floor(value / 2 ^ 24), math.floor(value / 65536) % 256, math.floor(value / 256) % 256, value % 256
	return (alpha or 255 - clear) * 2 ^ 24 + red * 65536 + green * 256 + blue
end
--: is_function(color_of, { String, Optional(Number) }, { Number })

-- SSA, and \a, count 1 to 3 below, from 5 on above and from 9 on in the middle.
local function old_place(n)
	--: is(n, Number)
	local column = n % 4
	if n < 1 or n > 11 or column == 0 then return 2 end
	return column + (n > 8 and 3 or n > 4 and 6 or 0)
end

local function styles(head)
	--: is(head, String)
	local named, breaks, section, names = {}, false, "", {}
	--: is(named, Map(String, Style))
	--: is(names, List(String))
	for line in head:gmatch("[^\r\n]+") do
		local title = line:match("^%s*%[(.-)%]")
		local key, rest = line:match("^%s*(%w+)%s*:%s*(.*)$")
		if title then
			section = title:lower()
		elseif not key or not rest then
			-- A comment, or something of another program.
		elseif section == "script info" then
			if key:lower() == "wrapstyle" then breaks = rest:match("^2") ~= nil end
		elseif section == "v4+ styles" or section == "v4 styles" then
			local values = {}
			--: is(values, List(String))
			for value in (rest .. ","):gmatch("%s*([^,]-)%s*,") do values[#values + 1] = value end
			if key:lower() == "format" then
				names = {}
				for i, value in ipairs(values) do names[i] = value:lower() end
			elseif key:lower() == "style" then
				local by_name = {}
				--: is(by_name, Map(String, String))
				for i, value in ipairs(values) do by_name[names[i] or ""] = value end
				local function is_on(name)
					--: is(name, String)
					return (tonumber(by_name[name]) or 0) ~= 0
				end
				local n = tonumber(by_name.alignment) or 2
				local style = { place = n % 1 == 0 and n >= 1 and n <= 9 and n or 2, look = { bold = is_on("bold"), italic = is_on("italic"),
					underline = is_on("underline"), strike = is_on("strikeout"), color = color_of(by_name.primarycolour or "", nil) } }
				--: is(style, Style)
				if section == "v4 styles" then
					style.place = old_place(n)
					-- SSA's colors don't say how transparent they are.
					style.look.color = color_of(by_name.primarycolour or "", 255)
				end
				named[by_name.name or ""] = style
			end
		end
	end
	return { named = named, breaks = breaks }
end
--: is_function(styles, { String }, { Styles })

local function style_of(all, name)
	--: is(all, Styles)
	--: is(name, String)
	return all.named[name] or all.named[name:gsub("^%*+", "")] or all.named.Default or PLAIN
end
--: is_function(style_of, { Styles, String }, { Style })

local function copy(look)
	--: is(look, Look)
	return { bold = look.bold, italic = look.italic, underline = look.underline, strike = look.strike, color = look.color }
end
--: is_function(copy, { Look }, { Look })

local function styled(event, all)
	--: is(event, String)
	--: is(all, Styles)
	local name, said = event:match("^[^,]*,[^,]*,([^,]*),[^,]*,[^,]*,[^,]*,[^,]*,[^,]*,(.*)$")
	local style = style_of(all, name or "")
	local look, place, has_place, draws = copy(style.look), style.place, false, false
	local parts, part = {}, {}
	--: is(parts, List(Part))
	--: is(part, List(String))

	local function finish()
		local text = table.concat(part)
		part = {}
		if text == "" then return end
		local last = parts[#parts]
		if last and last.bold == look.bold and last.italic == look.italic and last.underline == look.underline and last.strike == look.strike
			and last.color == look.color then
			last.text = last.text .. text
			return
		end
		parts[#parts + 1] = { text = text, bold = look.bold, italic = look.italic, underline = look.underline, strike = look.strike, color = look.color }
	end

	-- One of the tags between { and }. Without a value, it's the style's again.
	local function tag(what)
		--: is(what, String)
		local own = style.look
		local letter, on = what:match("^([bius])%s*(%d*)%s*$")
		local color = what:match("^1?c%s*(.*)$")
		if letter then
			local value = tonumber(on)
			if letter == "b" then
				-- Or a weight from 100 to 900.
				if value then look.bold = value == 1 or value >= 600 else look.bold = own.bold end
			elseif letter == "i" then
				if value then look.italic = value ~= 0 else look.italic = own.italic end
			elseif letter == "u" then
				if value then look.underline = value ~= 0 else look.underline = own.underline end
			elseif value then
				look.strike = value ~= 0
			else
				look.strike = own.strike
			end
		elseif color and not color:match("^l") then
			local alpha = math.floor(look.color / 2 ^ 24)
			look.color = color == "" and own.color or color_of(color, alpha)
		elseif what:match("^an?%s*%d") then
			-- The first one counts.
			local is_new, n = what:match("^a(n?)%s*(%d+)")
			local value = tonumber(n) or 0
			if not has_place then place = is_new == "n" and (value >= 1 and value <= 9 and value or place) or is_new == "" and old_place(value) or place end
			has_place = true
		elseif what:match("^p%s*%d") then
			draws = tonumber(what:match("^p%s*(%d+)")) ~= 0
		elseif what:match("^r") then
			local other = what:match("^r%s*(.-)%s*$") or ""
			look = copy((other ~= "" and all.named[other] or style).look)
		else
			-- What `event` still has.
		end
	end

	local text = said or event
	local at = 1
	while at <= #text do
		local plain = text:match("^[^\\{]+", at)
		if plain then
			if not draws then part[#part + 1] = plain end
			at = at + #plain
		else
			local block = text:match("^{([^}]*)}", at)
			local two = text:sub(at, at + 1)
			if block then
				finish()
				-- What moves or changes with time says so in parentheses, with tags in them.
				for what in block:gsub("%b()", "()"):gmatch("\\([^\\]*)") do tag(what) end
				at = at + #block + 2
			else
				local sign, size = text:sub(at, at), 1
				if two == "\\N" then
					sign, size = "\n", 2
				elseif two == "\\n" then
					sign, size = all.breaks and "\n" or " ", 2
				elseif two == "\\h" then
					sign, size = "\194\160", 2
				elseif two == "\\{" or two == "\\}" then
					sign, size = two:sub(2), 2
				elseif text:sub(at, at + 3) == "\\\226\129\160" then
					-- FFmpeg's word joiner after a backslash, so that nobody takes it for a tag (ff_ass_bprint_text_event).
					size = 4
				end
				if not draws then part[#part + 1] = sign end
				at = at + size
			end
		end
	end
	finish()
	local all_text = {}
	--: is(all_text, List(String))
	for i, one in ipairs(parts) do all_text[i] = one.text end
	return { text = table.concat(all_text), parts = parts, place = place, event = event }
end
--: is_function(styled, { String, Styles }, { Styled })

return { styles = styles, styled = styled }
