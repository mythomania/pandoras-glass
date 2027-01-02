-- Markdown as elements (pdog.startup.markdown_elements): what is shown, and that nothing in it can be loaded.
local handed = require("pdog_tests.handed")
local elements = require("ui.elements")
local create_markdown_elements = require("pdog.startup.markdown_elements").create_markdown_elements
local support = ... or error("lua/pdog_tests/run.lua runs this", 0)
--: is(support, handed.Support)

local eq = support.eq
local T = {}

local function texts_of(text, most)
	local out = {}
	local style = support.style(14)
	local function look(all)
		--: is(all, List(elements.Element))
		--: returns()
		for _, one in ipairs(all) do
			if one.discriminator == "text" then
				local marks = {}
				for i, mark in ipairs(one.highlighted_ranges or {}) do marks[i] = mark.highlight_name .. " " .. one.text:sub(mark.start_byte + 1, mark.end_byte) end
				out[#out + 1] = one.text .. (#marks > 0 and " [" .. table.concat(marks, ", ") .. "]" or "")
			elseif one.discriminator == "group" then look(one.children)
			else assert(one.discriminator == "drawing", one.discriminator) end
		end
	end
	look(create_markdown_elements(text, { user_preferences = { get_text_style = function() return style end, is_right_to_left = false }, text_size_px = 14, text_color = 0xff000000, line_color = 0xff888888, should_fill_width = true, max_bytes = most or 1000 }))
	return table.concat(out, "\n")
end

function T.nothing_is_loaded()
	eq(texts_of("![a picture](https://example.com/a.png) and [a link](https://example.com)"), "a picture and a link [markup.link.url a link]")
	eq(texts_of('<img src="https://example.com/a.png">'), "")
end

function T.long_ones_are_cut()
	eq(texts_of("ééé\n\nmore", 5), "éé…")
	eq(texts_of("ééé", 6), "ééé")
	eq(require("documents.short_markdown").get_plain_text("a **b**\n\nc", 100), "a b\nc")
end

return T
