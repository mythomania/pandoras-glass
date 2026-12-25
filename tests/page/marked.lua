-- The elements of random descriptions, as text. check/javascript/tests runs it in LuaJIT and in a page, where it has to say
-- the same. Fields aren't in it: a page has one of its own.
local elements = require("ui.elements")
local looks = require("ui.looks")
local markup = require("ui.markup")
local things = require("ui.things")

local M = {}

local TEXTS = { "Save", "a & b", "<b>", "日本語", "", "two words", "\"so\"", "😀" }
local KEYS = { "ctrl+s", "shift+page_up", "f5", "alt+enter", "ctrl+shift+left" }
local STATES = { "warm", "late" }

local function dice(seed)
	--: is(seed, Number)
	local state = seed
	-- A whole number from 1 to n.
	return function(n)
		--: is(n, Number)
		state = state * 16807 % 2147483647
		return state % n + 1
	end
end
--: is_function(dice, { Number }, { Function({ Number }, { Number }) })

local function nothing() end
--: is_function(nothing, {}, {})

local function piece_text(piece, out, deep)
	--: is(piece, markup.Piece)
	--: is(out, List(String))
	--: is(deep, String)
	if piece.kind == "words" then
		out[#out + 1] = deep .. "'" .. piece.text
		return
	end
	local line, from = deep .. piece.tag, piece.from
	for _, a in ipairs(piece.attributes) do line = line .. " " .. a[1] .. "=" .. a[2] end
	out[#out + 1] = line .. (from and " from " .. from.is or "")
	for _, child in ipairs(piece.children) do piece_text(child, out, deep .. " ") end
end
--: is_function(piece_text, { markup.Piece, List(String), String }, {})

-- What `count` random things come to.
function M.run(seed, count, line)
	--: is(seed, Number)
	--: is(count, Number)
	--: is(line, Function({ String }, {}))
	local roll, made = dice(seed), 0
	local plain = { name = "plain" }
	--: is(plain, looks.Rule)
	local sheet = { several = { name = "several", spread = true }, plain = plain }
	--: is(sheet, looks.Sheet)
	local function text() return TEXTS[roll(#TEXTS)] or "" end
	--: is_function(text, {}, { String })
	local function look()
		local n = roll(3)
		if n == 1 then return sheet.several elseif n == 2 then return sheet.plain end
		return nil
	end
	--: is_function(look, {}, { Optional(looks.Rule) })
	local function states()
		if roll(2) == 1 then return nil end
		local out = {}
		--: is(out, List(String))
		for i = 1, roll(2) do out[i] = STATES[i] or "" end
		return out
	end
	--: is_function(states, {}, { Optional(List(String)) })
	local function name()
		made = made + 1
		return ("%d of all"):format(made)
	end
	--: is_function(name, {}, { String })
	local function maybe(s)
		--: is(s, String)
		if roll(2) == 1 then return s end
		return nil
	end
	--: is_function(maybe, { String }, { Optional(String) })

	local function items(deep)
		--: is(deep, Number)
		local out = {}
		--: is(out, List(things.Item))
		for i = 1, roll(3) do
			local inner = deep < 2 and roll(3) == 1 and items(deep + 1) or nil
			out[i] = { key = name(), text = text(), press = nothing, off = roll(4) == 1, checked = maybe(roll(2) == 1 and "true" or "mixed"), line = roll(3) == 1,
				items = inner and function() return inner end or nil, opens = roll(5) == 1 and "a dialog" or nil }
		end
		return out
	end
	--: is_function(items, { Number }, { List(things.Item) })
	local function menu()
		if roll(2) == 1 then return nil end
		local all = items(1)
		return function() return all end
	end
	--: is_function(menu, {}, { Optional(Function({}, { List(things.Item) })) })
	local function source()
		local keys = {}
		--: is(keys, List(String))
		for i = 1, roll(4) - 1 do keys[i] = name() end
		return { count = function() return #keys end, key_at = function(i) return keys[i] end, index_of = function() return 1, false end, name = function(key) return key .. "!" end }
	end
	--: is_function(source, {}, { elements.Source })

	local function thing(deep)
		--: is(deep, Number)
		local kind, key = roll(deep > 3 and 7 or 10), name()
		if kind == 1 then return { kind = "heading", key = key, look = look(), states = states(), text = text() }
		elseif kind == 2 then return { kind = "text", key = key, look = look(), states = states(), text = text() }
		elseif kind == 3 then return { kind = "picture", key = key, look = look(), picture = "cat", label = text() }
		elseif kind == 4 then return { kind = "link", key = key, look = look(), text = text(), label = maybe(text()), picture = maybe("cat"), to = "https://example.org/?a&b" }
		elseif kind == 5 then
			return { kind = "button", key = key, look = look(), states = states(), text = text(), label = maybe(text()), picture = maybe("cat"), press = nothing,
				off = roll(3) == 1, keys = roll(2) == 1 and { KEYS[roll(#KEYS)] or "", "delete" } or nil, menu = menu(), opens = maybe("a dialog"), closes = maybe("a dialog") }
		elseif kind == 6 then
			local checked = ({ "true", "false", "mixed" })[roll(3)] or ""
			return { kind = "check", key = key, look = look(), states = states(), text = text(), checked = checked, set = nothing, off = roll(3) == 1 }
		elseif kind == 7 then
			local all = source()
			return { kind = "one_of", key = key, look = look(), label = text(), source = all, value = all.key_at(roll(3)), set = nothing, off = roll(3) == 1 }
		elseif kind == 8 then return { kind = "unfold", key = key, look = look(), text = text(), open = roll(2) == 1, set = nothing, inside = thing(deep + 1) }
		elseif kind == 9 then
			local children = {}
			--: is(children, List(things.Thing))
			for i = 1, roll(4) - 1 do children[i] = thing(deep + 1) end
			return { kind = "group", key = key, look = look(), states = states(), label = maybe(text()), children = children, menu = menu() }
		end
		local inner = thing(4)
		local cell = { look = plain, states = states(), text = text() }
		--: is(cell, things.Cell)
		return { kind = "table", key = key, look = look(), row_look = look(), name = text(), columns = { { name = text() }, { name = text() } }, source = source(),
			row = function() return { cell, { look = cell.look, thing = inner } } end, menu = menu(), keys = maybe("x") and { "f2" } or nil }
	end
	--: is_function(thing, { Number }, { things.Thing })

	for _ = 1, count do
		local out = {}
		--: is(out, List(String))
		local page = { title = "Things", look = sheet, top = { thing(1) }, main = thing(1),
			dialogs = { { kind = "dialog", key = "a dialog", name = text(), open = roll(2) == 1, close = nothing, children = { thing(2) } } } }
		--: is(page, things.Page)
		local from, to = roll(2), roll(4)
		local pieces = markup.page(page, { pictures = function() return { address = "cat.png", w = 32, h = 20 } end, rows = function() return from, to end })
		for _, piece in ipairs(pieces) do piece_text(piece, out, "") end
		for _, one in ipairs(out) do line(one) end
	end
end

return M
