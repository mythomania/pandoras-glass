-- Markdown as elements (ui.marked_up): what is shown, and that nothing in it can be loaded.
local marked_up = require("ui.marked_up")
local support = ...

local eq = support.eq
local T = {}

local function texts_of(text, most)
	local out = {}
	local style = support.style(14)
	local function look(all)
		for _, one in ipairs(all) do
			assert(one.kind == "text" or one.kind == "group" or one.kind == "drawing", one.kind)
			if one.kind == "text" then
				local marks = {}
				for i, mark in ipairs(one.marks or {}) do marks[i] = mark.name .. " " .. one.text:sub(mark.from_byte + 1, mark.to_byte) end
				out[#out + 1] = one.text .. (#marks > 0 and " [" .. table.concat(marks, ", ") .. "]" or "")
			elseif one.kind == "group" then look(one.children) end
		end
	end
	look(marked_up.elements(text, { person = { style = function() return style end, rtl = false }, size = 14, ink = 0xff000000, line = 0xff888888, wide = true, most_bytes = most or 1000 }))
	return table.concat(out, "\n")
end

function T.what_is_shown()
	eq(texts_of("# A\n\nSome **bold** and *italic* `code`.\n\n- one\n- [ ] two"), "A [text.strong A]\nSome bold and italic code. [text.strong bold, text.emphasis italic, text.literal code]\n•\none\n☐\ntwo")
	eq(texts_of("```lua\nlocal a\n```"), "local a")
	eq(texts_of("| a | b |\n|---|---|\n| 1 | 2 |"), "a · b [text.strong a · b]\n1 · 2")
end

function T.nothing_is_loaded()
	eq(texts_of("![a picture](https://example.com/a.png) and [a link](https://example.com)"), "a picture and a link [markup.link.url a link]")
	eq(texts_of('<img src="https://example.com/a.png">'), "")
end

function T.long_ones_are_cut()
	eq(texts_of("ééé\n\nmore", 5), "éé…")
	eq(texts_of("ééé", 6), "ééé")
	eq(require("documents.short_markdown").plain("a **b**\n\nc", 100), "a b\nc")
end

return T
