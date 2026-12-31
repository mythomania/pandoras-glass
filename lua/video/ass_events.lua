-- Parses the events of ASS subtitles into text and its style. FFmpeg converts all other text formats to ASS events. The format is described
-- in http://www.tcax.org/docs/ass-specs.htm. What it leaves open is done as in libass.

-- `color` is 0xAARRGGBB.
--: AssTextStyle = { bold = Boolean, italic = Boolean, underline = Boolean, strike = Boolean, color = Number }
--: AssStyle = { text_style = AssTextStyle, numpad_alignment = Number }
-- `are_soft_line_breaks_kept`: \n is a line break, not a space.
--: AssStyles = { styles_by_name = Map(String, AssStyle), are_soft_line_breaks_kept = Boolean }
--: SubtitleTextRun = { text = String, bold = Boolean, italic = Boolean, underline = Boolean, strike = Boolean, color = Number }
-- `text` is all `text_runs` together, with lines separated by "\n". `numpad_alignment` is the position in the frame as on a numeric keypad:
-- 1 to 3 at the bottom, 4 to 6 in the middle, 7 to 9 at the top, and 1, 4 and 7 at the left. `ass_event` is the event itself, which also
-- has what isn't parsed: fonts, sizes, exact positions and movements. Drawings aren't part of the text.
--: ParsedAssEvent = { text = String, text_runs = List(SubtitleTextRun), numpad_alignment = Number, ass_event = String }

local WHITE = 0xffffffff
local DEFAULT_STYLE = { text_style = { bold = false, italic = false, underline = false, strike = false, color = WHITE }, numpad_alignment = 2 }
--: is(DEFAULT_STYLE, AssStyle)

-- Colors in ASS start with the transparency and blue: "&HAABBGGRR", or the same number in decimal.
local function parse_color(color_text, replacement_alpha)
	--: is(color_text, String)
	--: is(replacement_alpha, Optional(Number))
	--: returns(Number)
	local hex_digits = color_text:match("^%s*&?[Hh](%x+)")
	local value = hex_digits and tonumber(hex_digits:sub(-8), 16) or tonumber(color_text:match("^%s*(%-?%d+)")) or 0xffffff
	value = value % 2 ^ 32
	local transparency, blue, green, red = math.floor(value / 2 ^ 24), math.floor(value / 65536) % 256, math.floor(value / 256) % 256, value % 256
	return (replacement_alpha or 255 - transparency) * 2 ^ 24 + red * 65536 + green * 256 + blue
end

-- SSA and the tag \a use 1 to 3 for the bottom, 5 to 7 for the top and 9 to 11 for the middle.
local function convert_ssa_alignment(ssa_alignment)
	--: is(ssa_alignment, Number)
	--: returns(Number)
	local column = ssa_alignment % 4
	if ssa_alignment < 1 or ssa_alignment > 11 or column == 0 then return 2 end
	return column + (ssa_alignment > 8 and 3 or ssa_alignment > 4 and 6 or 0)
end

-- Parses the header of an ASS file (the sections "Script Info" and "V4+ Styles"), which can be empty.
local function parse_styles(ass_header)
	--: is(ass_header, String)
	--: returns(AssStyles)
	local styles_by_name, are_soft_line_breaks_kept, section_name, field_names = {}, false, "", {}
	--: is(styles_by_name, Map(String, AssStyle))
	--: is(field_names, List(String))
	for line in ass_header:gmatch("[^\r\n]+") do
		local section_title = line:match("^%s*%[(.-)%]")
		local key, value_text = line:match("^%s*(%w+)%s*:%s*(.*)$")
		if section_title then
			section_name = section_title:lower()
		elseif not key or not value_text then
			-- A comment, or a line that only another program understands.
		elseif section_name == "script info" then
			if key:lower() == "wrapstyle" then are_soft_line_breaks_kept = value_text:match("^2") ~= nil end
		elseif section_name == "v4+ styles" or section_name == "v4 styles" then
			local values = {}
			--: is(values, List(String))
			for value in (value_text .. ","):gmatch("%s*([^,]-)%s*,") do values[#values + 1] = value end
			if key:lower() == "format" then
				field_names = {}
				for i, value in ipairs(values) do field_names[i] = value:lower() end
			elseif key:lower() == "style" then
				local value_by_field = {}
				--: is(value_by_field, Map(String, String))
				for i, value in ipairs(values) do value_by_field[field_names[i] or ""] = value end
				local function is_on(field_name)
					--: is(field_name, String)
					--: returns(Boolean)
					return (tonumber(value_by_field[field_name]) or 0) ~= 0
				end
				local alignment = tonumber(value_by_field.alignment) or 2
				local style = { numpad_alignment = alignment % 1 == 0 and alignment >= 1 and alignment <= 9 and alignment or 2, text_style = { bold = is_on("bold"), italic = is_on("italic"),
					underline = is_on("underline"), strike = is_on("strikeout"), color = parse_color(value_by_field.primarycolour or "", nil) } }
				--: is(style, AssStyle)
				if section_name == "v4 styles" then
					style.numpad_alignment = convert_ssa_alignment(alignment)
					-- The colors of SSA have no transparency.
					style.text_style.color = parse_color(value_by_field.primarycolour or "", 255)
				end
				styles_by_name[value_by_field.name or ""] = style
			end
		end
	end
	return { styles_by_name = styles_by_name, are_soft_line_breaks_kept = are_soft_line_breaks_kept }
end

local function find_style(ass_styles, style_name)
	--: is(ass_styles, AssStyles)
	--: is(style_name, String)
	--: returns(AssStyle)
	return ass_styles.styles_by_name[style_name] or ass_styles.styles_by_name[style_name:gsub("^%*+", "")] or ass_styles.styles_by_name.Default or DEFAULT_STYLE
end

local function copy_text_style(text_style)
	--: is(text_style, AssTextStyle)
	--: returns(AssTextStyle)
	return { bold = text_style.bold, italic = text_style.italic, underline = text_style.underline, strike = text_style.strike, color = text_style.color }
end

-- Parses an event in the form that FFmpeg returns: "order,layer,style,name,left,right,vertical,effect,text" (libavcodec/ass.h,
-- ff_ass_get_dialog).
local function parse_event(ass_event, ass_styles)
	--: is(ass_event, String)
	--: is(ass_styles, AssStyles)
	--: returns(ParsedAssEvent)
	local style_name, event_text = ass_event:match("^[^,]*,[^,]*,([^,]*),[^,]*,[^,]*,[^,]*,[^,]*,[^,]*,(.*)$")
	local style = find_style(ass_styles, style_name or "")
	local text_style, numpad_alignment, has_alignment_tag, is_drawing = copy_text_style(style.text_style), style.numpad_alignment, false, false
	local text_runs, run_parts = {}, {}
	--: is(text_runs, List(SubtitleTextRun))
	--: is(run_parts, List(String))

	local function finish_run()
		local run_text = table.concat(run_parts)
		run_parts = {}
		if run_text == "" then return end
		local last_run = text_runs[#text_runs]
		if last_run and last_run.bold == text_style.bold and last_run.italic == text_style.italic and last_run.underline == text_style.underline and last_run.strike == text_style.strike
			and last_run.color == text_style.color then
			last_run.text = last_run.text .. run_text
			return
		end
		text_runs[#text_runs + 1] = { text = run_text, bold = text_style.bold, italic = text_style.italic, underline = text_style.underline, strike = text_style.strike, color = text_style.color }
	end

	-- Applies one of the tags between { and }. A tag without a value restores the value of the style.
	local function apply_tag(tag_text)
		--: is(tag_text, String)
		--: returns()
		local style_defaults = style.text_style
		local letter, value_text = tag_text:match("^([bius])%s*(%d*)%s*$")
		local color_text = tag_text:match("^1?c%s*(.*)$")
		if letter then
			local value = tonumber(value_text)
			if letter == "b" then
				-- The value can also be a font weight from 100 to 900.
				if value then text_style.bold = value == 1 or value >= 600 else text_style.bold = style_defaults.bold end
			elseif letter == "i" then
				if value then text_style.italic = value ~= 0 else text_style.italic = style_defaults.italic end
			elseif letter == "u" then
				if value then text_style.underline = value ~= 0 else text_style.underline = style_defaults.underline end
			elseif value then
				text_style.strike = value ~= 0
			else
				text_style.strike = style_defaults.strike
			end
		elseif color_text and not color_text:match("^l") then
			local alpha = math.floor(text_style.color / 2 ^ 24)
			text_style.color = color_text == "" and style_defaults.color or parse_color(color_text, alpha)
		elseif tag_text:match("^an?%s*%d") then
			-- Only the first alignment tag counts.
			local new_syntax_letter, alignment_text = tag_text:match("^a(n?)%s*(%d+)")
			local value = tonumber(alignment_text) or 0
			if not has_alignment_tag then numpad_alignment = new_syntax_letter == "n" and (value >= 1 and value <= 9 and value or numpad_alignment) or new_syntax_letter == "" and convert_ssa_alignment(value) or numpad_alignment end
			has_alignment_tag = true
		elseif tag_text:match("^p%s*%d") then
			is_drawing = tonumber(tag_text:match("^p%s*(%d+)")) ~= 0
		elseif tag_text:match("^r") then
			local other_style_name = tag_text:match("^r%s*(.-)%s*$") or ""
			text_style = copy_text_style((other_style_name ~= "" and ass_styles.styles_by_name[other_style_name] or style).text_style)
		else
			-- Other tags are only kept in `ass_event`.
		end
	end

	local remaining_text = event_text or ass_event
	local position = 1
	while position <= #remaining_text do
		local plain_text = remaining_text:match("^[^\\{]+", position)
		if plain_text then
			if not is_drawing then run_parts[#run_parts + 1] = plain_text end
			position = position + #plain_text
		else
			local tag_block = remaining_text:match("^{([^}]*)}", position)
			local escape_sequence = remaining_text:sub(position, position + 1)
			if tag_block then
				finish_run()
				-- Tags for movement and animation have other tags in their parentheses, which are left out.
				for tag_text in tag_block:gsub("%b()", "()"):gmatch("\\([^\\]*)") do apply_tag(tag_text) end
				position = position + #tag_block + 2
			else
				local character, consumed_bytes = remaining_text:sub(position, position), 1
				if escape_sequence == "\\N" then
					character, consumed_bytes = "\n", 2
				elseif escape_sequence == "\\n" then
					character, consumed_bytes = ass_styles.are_soft_line_breaks_kept and "\n" or " ", 2
				elseif escape_sequence == "\\h" then
					character, consumed_bytes = "\194\160", 2
				elseif escape_sequence == "\\{" or escape_sequence == "\\}" then
					character, consumed_bytes = escape_sequence:sub(2), 2
				elseif remaining_text:sub(position, position + 3) == "\\\226\129\160" then
					-- FFmpeg writes a word joiner after a backslash so that it isn't taken for a tag (ff_ass_bprint_text_event).
					consumed_bytes = 4
				end
				if not is_drawing then run_parts[#run_parts + 1] = character end
				position = position + consumed_bytes
			end
		end
	end
	finish_run()
	local texts = {}
	--: is(texts, List(String))
	for i, text_run in ipairs(text_runs) do texts[i] = text_run.text end
	return { text = table.concat(texts), text_runs = text_runs, numpad_alignment = numpad_alignment, ass_event = ass_event }
end

return { parse_styles = parse_styles, parse_event = parse_event }
