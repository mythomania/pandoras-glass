-- A short text in Markdown as elements of the UI, such as the explanation of a name in a program (ui.help_popup).
--
--   marked_up.elements(text, { person, size, ink, line, halo, wide, most_bytes }) -> List(Element), below each other. size: of the letters. ink: their color, and line: that of lines (ARGB). wide: they take all of the width
--
-- documents.short_markdown has the same in words, for a screen reader.
-- Nothing is loaded: a picture is what is said instead of it, and a link is its text alone. HTML is left out.
local arrange = require("ui.arrange")
local code_colors = require("ui.code_colors")
local colorer = require("writing.colorer")
local documents = require("documents.document")
local elements = require("ui.elements")
local short_markdown = require("documents.short_markdown")
local display = require("draw.list")

local M = {}

local max, min = math.max, math.min

--: Options = { person = elements.Person, size = Number, ink = Number, line = Number, halo = Optional(display.Halo), wide = Boolean, most_bytes = Number }
--: Budget = { left = Number }

-- How the marks are called in code_colors.
local LOOKS = { emphasized = "text.emphasis", strong = "text.strong" } --: is(LOOKS, Map(String, String))
local BAR, STEP = 3, 1.5


local function cut(text, budget)
	--: is(text, String); is(budget, Budget)
	local most = budget.left
	budget.left = most - #text
	return short_markdown.cut(text, most)
end
--: is_function(cut, { String, Budget }, { String })

local function marks_of(all, length, name)
	--: is(all, List(documents.Mark)); is(length, Number); is(name, Optional(String))
	local out = {} --: is(out, List(colorer.Mark))
	if name then out[1] = { from_byte = 0, to_byte = length, name = name } return out end
	local sorted = {} --: is(sorted, List(documents.Mark))
	for i, one in ipairs(all) do sorted[i] = one end
	table.sort(sorted, function(a, b) return a.from_byte < b.from_byte end)
	local at = 0
	for _, one in ipairs(sorted) do
		local kind = one.is == "look" and LOOKS[one.look] or one.is == "code" and "text.literal" or one.is == "link" and "markup.link.url" or nil
		-- They don't overlap for whoever draws them: of several the outermost counts.
		if kind and one.from_byte >= at and one.from_byte < min(one.to_byte, length) then
			at = min(one.to_byte, length)
			out[#out + 1] = { from_byte = one.from_byte, to_byte = at, name = kind }
		end
	end
	return out
end
--: is_function(marks_of, { List(documents.Mark), Number, Optional(String) }, { List(colorer.Mark) })

local function bar(list, w, h, args) list:fill(0, 0, w, h, args[1] or 0) end
--: is(bar, elements.Draw)
-- The first child in a column of this width, and the second beside it.
local function beside(width, high)
	--: is(width, Number); is(high, Boolean)
	return { widths = function(children)
		local narrow, wide = children.at(2):widths()
		return narrow + width, wide + width
	end, place = function(children, room)
		local sign, inner = children.at(1), children.at(2)
		local w, h = inner:measure(max(1, room.w - width), nil)
		inner:put(width, 0)
		local _, sign_h = sign:measure(high and BAR or width, high and h or nil)
		sign:put(0, 0)
		return w + width, max(h, high and 0 or sign_h)
	end }
end
--: is_function(beside, { Number, Boolean }, { elements.Arrange })
local QUOTED, COLUMN, CLOSE = beside(12, true), arrange.column(6), arrange.column(2)
local LISTS = {} --: is(LISTS, Map(Number, elements.Arrange))

local described = nil --: is(described, Optional(Function({ List(documents.Block), Options, Budget }, { List(elements.Element) })))
local function group(blocks, o, budget, how)
	--: is(blocks, List(documents.Block)); is(o, Options); is(budget, Budget); is(how, elements.Arrange)
	local known = described
	return { kind = "group", arrange = how, children = known and known(blocks, o, budget) or {} }
end
--: is_function(group, { List(documents.Block), Options, Budget, elements.Arrange }, { elements.Element })

described = function(blocks, o, budget)
	local out, person = {}, o.person --: is(out, List(elements.Element))
	local function words(text, marks, name, size, letters)
		--: is(text, String); is(marks, List(documents.Mark)); is(name, Optional(String)); is(size, Number); is(letters, Optional(String))
		if not text:find("%S") then return end
		local lettered, shown = person.lettered, cut(text, budget)
		out[#out + 1] = { kind = "text", text = shown, style = letters and lettered and lettered(size, letters) or person.style(size), color = o.ink, halo = o.halo, wide = o.wide,
			marks = not letters and marks_of(marks, min(#text, #shown), name) or nil, colors = code_colors.on(o.ink) }
	end
	--: is_function(words, { String, List(documents.Mark), Optional(String), Number, Optional(String) }, {})
	for _, one in ipairs(blocks) do
		if budget.left <= 0 then break end
		if one.is == "paragraph" then words(one.text, one.marks, nil, o.size, nil)
		elseif one.is == "heading" then words(one.text, one.marks, "text.strong", o.size + max(0, 3 - one.level), nil)
		elseif one.is == "code" then words(one.text:gsub("\n+$", ""), one.marks, nil, o.size - 1, "fixed")
		elseif one.is == "line" then out[#out + 1] = { kind = "drawing", w = 0, h = 1, draw = bar, args = { o.line } }
		elseif one.is == "quote" then
			out[#out + 1] = { kind = "group", arrange = QUOTED, children = { { kind = "drawing", w = 0, h = 0, draw = bar, args = { o.line } }, group(one.blocks, o, budget, COLUMN) } }
		elseif one.is == "group" then out[#out + 1] = group(one.blocks, o, budget, COLUMN)
		elseif one.is == "list" then
			local width = o.size * (one.is_numbered and 1.5 + 0.5 * #tostring(one.first_number + #one.items) or STEP * 0.75)
			local how = LISTS[width] or beside(width, false)
			LISTS[width] = how
			local rows = {} --: is(rows, List(elements.Element))
			for i, item in ipairs(one.items) do
				if budget.left <= 0 then break end
				local sign = item.is_checked ~= nil and (item.is_checked and "☑" or "☐") or one.is_numbered and (one.first_number + i - 1) .. "." or "•"
				rows[i] = { kind = "group", arrange = how, children = { { kind = "text", text = sign, style = person.style(o.size), color = o.ink, halo = o.halo, whole = true }, group(item.blocks, o, budget, CLOSE) } }
			end
			out[#out + 1] = { kind = "group", arrange = CLOSE, children = rows }
		elseif one.is == "table" then
			-- A line for each row, as the popups that this is for are too narrow for more.
			for _, row in ipairs(one.rows) do
				local cells, is_heading = {}, false --: is(cells, List(String)); is(is_heading, Boolean)
				for i, cell in ipairs(row) do cells[i], is_heading = documents.plain(cell.blocks):gsub("\n", " "), is_heading or cell.is_heading end
				words(table.concat(cells, " · "), {}, is_heading and "text.strong" or nil, o.size, nil)
			end
		else end
	end
	return out
end

function M.elements(text, o)
	--: is(text, String); is(o, Options)
	local known = described
	return known and known(short_markdown.blocks(text), o, { left = o.most_bytes }) or {}
end
--: is_function(M.elements, { String, Options }, { List(elements.Element) })


return M
