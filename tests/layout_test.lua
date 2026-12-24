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
		parts[#parts + 1] = ("line %d-%d at %.17g %.17g, %.17g wide"):format(line.start, line.finish, line.x, line.top, line.width)
		for _, run in ipairs(line.runs) do
			for _, g in ipairs(run.glyphs) do
				parts[#parts + 1] = ("%d %.17g %.17g"):format(g.gid, run.x, g.adv)
			end
		end
	end
	return table.concat(parts, "\n")
end

local TEXTS = { "", "Hello", "The quick brown fox jumps", "one\ntwo words and more\n\nthree  ", "office שלום עולם fjord", "aaaaaaaaaaaaaaaaaaaaaaaa",
	"e\204\129 (3.5 km) 12:30" }

function T.another_width_gives_what_a_new_layout_has()
	for _, align in ipairs({ "start", "center", "end" }) do
		local wanted = { fonts = style.fonts, size = 16, align = align }
		for _, text in ipairs(TEXTS) do
			local one = layouts.new(text, wanted)
			for _, width in ipairs({ 1000, 200, 60, 61, 300, 10, 1000 }) do
				eq(shown(one:set_width(width)), shown(layouts.new(text, wanted):set_width(width)), text .. " at " .. width)
			end
			eq(shown(one:set_width(nil)), shown(layouts.new(text, wanted)), text)
		end
	end
end

-- Lists are used again from one text to the next.
function T.a_text_before_leaves_nothing_behind()
	local long = ("12:30 שלום (e\204\129) 🇯🇵🇯🇵 office-fjord "):rep(200)
	for _, text in ipairs(TEXTS) do
		local before = shown(layouts.new(text, style):set_width(60))
		layouts.new(long, style)
		eq(shown(layouts.new(text, style):set_width(60)), before, text)
	end
end

-- The collector's pauses are the longest frames, and grow with this: docs/ui.md, "The garbage collector". It was 27 KB.
function T.a_short_text_makes_little_garbage()
	local function lay_out(count)
		for i = 1, count do layouts.new("Northern Glass " .. i, style):set_width(300) end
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
