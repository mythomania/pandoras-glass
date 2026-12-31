-- Text layout (text.layout): what it keeps, and what it leaves for the garbage collector.
local layouts = require("text.layout")
local support = ...

local eq = support.eq
local style = support.style(16)

local T = {}

-- All that is drawn, and where.
local function shown(layout)
	local parts = { layout.width, layout.height }
	for _, line in ipairs(layout.lines) do
		parts[#parts + 1] = ("line %d-%d at %.17g %.17g, %.17g wide"):format(line.start_byte, line.end_byte, line.x, line.top, line.width)
		for _, run in ipairs(line.glyph_runs) do
			for _, g in ipairs(run.glyphs) do
				parts[#parts + 1] = ("%d %.17g %.17g"):format(g.glyph_id, run.x, g.advance)
			end
		end
	end
	return table.concat(parts, "\n")
end

local TEXTS = { "", "Hello", "The quick brown fox jumps", "one\ntwo words and more\n\nthree  ", "office שלום עולם fjord", "aaaaaaaaaaaaaaaaaaaaaaaa",
	"e\204\129 (3.5 km) 12:30" }

function T.another_width_gives_what_a_new_layout_has()
	for _, align in ipairs({ "start", "center", "end", "left", "right" }) do
		local wanted = { fonts = style.fonts, size = 16, alignment = align }
		for _, text in ipairs(TEXTS) do
			local one = layouts.create_layout(text, wanted)
			for _, width in ipairs({ 1000, 200, 60, 61, 300, 10, 1000 }) do
				eq(shown(one:set_width(width)), shown(layouts.create_layout(text, wanted):set_width(width)), text .. " at " .. width)
			end
			eq(shown(one:set_width(nil)), shown(layouts.create_layout(text, wanted)), text)
		end
	end
end

-- A tab goes to the next stop from the beginning of its line, whatever is before it, also where a line was broken, and none is narrower than half a digit.
function T.tabs_go_to_stops()
	local tabbed = { fonts = style.fonts, size = 16, alignment = "left", tab_spaces = 4 }
	local function x_of(text, pos, width)
		local x, y = layouts.create_layout(text, tabbed):set_width(width):get_caret_rectangle(pos, "down")
		return x, y
	end
	local step = x_of("\ta", 1)
	assert(math.abs(step - 4 * x_of(" a", 1)) < 1e-6, "four spaces")
	eq(x_of("\ta", 0), 0)
	for _, text in ipairs({ "i\ta", " \ta" }) do eq(x_of(text, 2), step, text) end
	eq(x_of("\t\ta", 2), 2 * step)
	local long = "WWWWWWWWWW"
	local after = x_of(long .. "\ta", #long + 1)
	assert(after % step < 1e-6 or step - after % step < 1e-6, "at a stop")
	assert(after >= x_of(long .. "a", #long) + x_of("0a", 1) / 2 - 1e-6)
	-- After the break, the line begins anew.
	local broken, y = x_of("word word\ta", 10, x_of("word wor", 8))
	assert(y > 0, "broken") eq(broken, x_of("word\ta", 5))
	-- Typed, it's the same as if it had been there.
	local typed = layouts.create_layout("\tab\tc", tabbed)
	typed:replace_text_range(1, 1, "WW")
	eq(shown(typed), shown(layouts.create_layout("\tWWab\tc", tabbed)))
end

-- What Chromium 158 gives for `unicode-bidi: plaintext` in 120 pixels, with this font at 16: where lines begin. There,
-- too, "start" is that of the text, so what is around it has to say "left" or "right".
function T.lines_at_an_edge()
	local two, hebrew, neutral, wide = "one two three four five six", "שלום עולם שלום עולם שלום", "12:30",
		"Donaudampfschifffahrtsgesellschaft"
	local function begins(text, align, width, box)
		local layout, out = layouts.create_layout(text, { fonts = style.fonts, size = 16, alignment = align }), {}
		for i, line in ipairs(layout:set_width(width, box).lines) do out[i] = ("%.1f"):format(line.x) end
		return table.concat(out, " ")
	end
	-- Chromium rounds to a 64th of a pixel, so in the middle it says 14.1.
	eq(begins(two, "left", 120), "0.0 0.0") eq(begins(two, "right", 120), "11.5 28.3")
	eq(begins(two, "start", 120), "0.0 0.0") eq(begins(two, "end", 120), "11.5 28.3")
	eq(begins(two, "center", 120), "5.7 14.2")
	-- The font has no Hebrew, so its widths aren't those of the browser.
	local function rest(text, width, box)
		local out = {}
		for i, line in ipairs(layouts.create_layout(text, style):set_width(width).lines) do out[i] = ("%.1f"):format(box - line.width) end
		return table.concat(out, " ")
	end
	local right = rest(hebrew, 120, 120)
	eq(begins(hebrew, "right", 120), right) eq(begins(hebrew, "start", 120), right)
	eq(begins(hebrew, "left", 120), (right:gsub("%S+", "0.0"))) eq(begins(hebrew, "end", 120), begins(hebrew, "left", 120))
	eq(begins(neutral, "right", 120), "74.5") eq(begins(neutral, "start", 120), "0.0")
	-- A word that nothing breaks: only the box is that narrow here, as a layout breaks words.
	for _, align in ipairs({ "left", "right", "center", "start", "end" }) do
		eq(begins(wide, align, nil, 120), "0.0", align)
		eq(begins(("שלום"):rep(8), align, nil, 20), rest(("שלום"):rep(8), nil, 20), align)
	end
	-- A box as narrow as the widest line, and one that is wider than where lines break.
	local layout = layouts.create_layout(two, { fonts = style.fonts, size = 16, alignment = "right" }):set_width(120)
	local ink = layout:get_ink_box().x0
	layout:set_width(120, layout.width)
	eq(layout.lines[1].x, 0) eq(("%.1f"):format(layout.lines[2].x), "16.8")
	assert(layout:get_ink_box().x0 < ink, "the ink moves along")
	eq(begins("", "right", 120), "120.0", "the caret of an empty field")
	eq(begins(neutral, "right", nil, 120), "74.5")
	assert(not pcall(layouts.create_layout, two, { fonts = style.fonts, size = 16, alignment = "top" }))
end

-- A letter can stand closer to the next one than it is wide, as "V" to "A". At the end of a line there is no next one.
function T.no_piece_of_a_broken_word_is_too_wide()
	for _, text in ipairs({ "AVAVAVAVAV", "TaToTeTyVaVoWaWoYa", "WAVE WAVEWAVE  AVATAR", "fjordLTLYLV" }) do
		for width = 12, 120, 0.75 do
			for _, line in ipairs(layouts.create_layout(text, style):set_width(width).lines) do
				local _, letters = text:sub(line.start_byte + 1, line.end_byte):gsub("%S", "")
				assert(letters == 1 or line.width <= width + 0.02, ("%s at %g: %g"):format(text, width, line.width))
				assert(letters > 0, "a line of nothing but spaces")
			end
		end
	end
end

-- Lists are used again from one text to the next.
function T.a_text_before_leaves_nothing_behind()
	local long = ("12:30 שלום (e\204\129) 🇯🇵🇯🇵 office-fjord "):rep(200)
	for _, text in ipairs(TEXTS) do
		local before = shown(layouts.create_layout(text, style):set_width(60))
		layouts.create_layout(long, style)
		eq(shown(layouts.create_layout(text, style):set_width(60)), before, text)
	end
end

-- The collector's pauses are the longest frames, and grow with this: docs/ui.md, "The garbage collector". It was 27 KB.
function T.a_short_text_makes_little_garbage()
	local function lay_out(count)
		for i = 1, count do layouts.create_layout("Northern Glass " .. i, style):set_width(300) end
	end
	lay_out(200)
	support.collectgarbage()
	support.collectgarbage("stop")
	local before = support.collectgarbage("count")
	lay_out(200)
	local each = (support.collectgarbage("count") - before) / 200
	support.collectgarbage("restart")
	assert(each < 20, ("%.1f KB"):format(each))
end

return T
