-- The elements of random descriptions, as text. lua/annotated_lua/javascript/tests runs it in LuaJIT and in a page, where it has to say
-- the same. Fields aren't in it: a page has one of its own. Whatever the keys are, each id is there once, what refers to one finds
-- it, and a thing that is made again alone has the same.
local controls = require("ui.control")
local looks = require("ui.looks")
local markup = require("ui.markup")
local things = require("ui.things")

local M = {}

local TEXTS = { "Save", "a & b", "<b>", "日本語", "", "two words", "\"so\"", "😀" }
local KEYS = { "ctrl+s", "shift+page_up", "f5", "alt+enter", "ctrl+shift+left" }
-- Whoever only puts them together, or takes some of what is in them out, gets the same id for different things.
local NAMES = { "a", "b", "a/b", "a-b", "a b", "a+b", "a:b", "a:menu", ":menu", "menu", "main:a", "main", "dialog:a", "a dialog", "a%2Fb", "%", "", "a\tb", "a\nb", "/", "é日" }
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

local REFERS = { popovertarget = true, commandfor = true }
--: is(REFERS, Map(String, Boolean))

local function id_of(piece)
	--: is(piece, Optional(markup.Piece))
	for _, a in ipairs(piece and piece.kind == "element" and piece.attributes or {}) do
		if a[1] == "id" then return a[2] end
	end
	return nil
end
--: is_function(id_of, { Optional(markup.Piece) }, { Optional(String) })

-- again: makes one of them alone, as it says it was made; nothing if it's none that can be.
local function check_ids(pieces, again)
	--: is(pieces, List(markup.Piece))
	--: is(again, Function({ markup.From }, { List(markup.Piece) }))
	local ids, refers = {}, {}
	--: is(ids, Map(String, Boolean))
	--: is(refers, List(String))
	local function look(piece)
		--: is(piece, markup.Piece)
		if piece.kind == "words" then return end
		local from, id = piece.from, id_of(piece)
		for _, a in ipairs(piece.attributes) do
			if REFERS[a[1]] then refers[#refers + 1] = a[2] end
		end
		if id then
			if ids[id] then error("twice in a page: " .. id, 0) end
			if id == "" or id:find("[ \t\n\r]") then error("no id: '" .. id .. "'", 0) end
			ids[id] = true
			local alone = from and again(from)[1]
			if alone then
				local other = id_of(alone)
				if other ~= id then error("another id when it's made alone: " .. id .. ", " .. (other or "none"), 0) end
			end
		end
		for _, child in ipairs(piece.children) do look(child) end
	end
	--: is_function(look, { markup.Piece }, {})
	for _, piece in ipairs(pieces) do look(piece) end
	for _, id in ipairs(refers) do
		if not ids[id] then error("nothing has the id " .. id, 0) end
	end
end
--: is_function(check_ids, { List(markup.Piece), Function({ markup.From }, { List(markup.Piece) }) }, {})

-- What `count` random things come to.
function M.run(seed, count, line)
	--: is(seed, Number)
	--: is(count, Number)
	--: is(line, Function({ String }, {}))
	local roll, made = dice(seed), 0
	local plain, looks_of_cell = { name = "plain" }, { name = "a/b" }
	--: is(plain, looks.Rule)
	--: is(looks_of_cell, looks.Rule)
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
	-- taken: the keys of those beside it.
	local function name(taken)
		--: is(taken, Map(String, Boolean))
		local key = NAMES[roll(#NAMES + 5)]
		if not key or taken[key] then
			made = made + 1
			key = ("%d of all"):format(made)
		end
		taken[key] = true
		return key
	end
	--: is_function(name, { Map(String, Boolean) }, { String })
	local function nobody()
		local taken = {}
		--: is(taken, Map(String, Boolean))
		return taken
	end
	--: is_function(nobody, {}, { Map(String, Boolean) })
	local function maybe(s)
		--: is(s, String)
		if roll(2) == 1 then return s end
		return nil
	end
	--: is_function(maybe, { String }, { Optional(String) })

	local function items(deep)
		--: is(deep, Number)
		local out, taken = {}, nobody()
		--: is(out, List(things.Item))
		for i = 1, roll(3) do
			local inner = deep < 2 and roll(3) == 1 and items(deep + 1) or nil
			out[i] = { key = name(taken), text = text(), press = nothing, off = roll(4) == 1, checked = maybe(roll(2) == 1 and "true" or "mixed"), line = roll(3) == 1,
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
		local keys, taken = {}, nobody()
		--: is(keys, List(String))
		for i = 1, roll(4) - 1 do keys[i] = name(taken) end
		return { count = function() return #keys end, key_at = function(i) return keys[i] end, index_of = function() return 1, false end, name = function(key) return key .. "!" end }
	end
	--: is_function(source, {}, { controls.Source })

	local function thing(deep, taken)
		--: is(deep, Number)
		--: is(taken, Map(String, Boolean))
		local kind = roll(deep > 3 and 7 or 10)
		if kind == 9 and roll(5) == 1 then
			local children = {}
			--: is(children, List(things.Thing))
			for i = 1, roll(4) - 1 do children[i] = thing(deep + 1, taken) end
			return { kind = "group", key = "", look = look(), states = states(), label = maybe(text()), children = children }
		end
		local key, own = name(taken), nobody()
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
		elseif kind == 8 then return { kind = "unfold", key = key, look = look(), text = text(), open = roll(2) == 1, set = nothing, inside = thing(deep + 1, own) }
		elseif kind == 9 then
			local children = {}
			--: is(children, List(things.Thing))
			for i = 1, roll(4) - 1 do children[i] = thing(deep + 1, own) end
			return { kind = "group", key = key ~= "" and key or "none", look = look(), states = states(), label = maybe(text()), children = children, menu = menu() }
		end
		local inner, other = thing(4, own), thing(4, nobody())
		local cell = { look = plain, states = states(), text = text() }
		--: is(cell, things.Cell)
		return { kind = "table", key = key, look = look(), row_look = look(), name = text(), columns = { { name = text() }, { name = text() } }, source = source(),
			row = function() return { cell, { look = cell.look, thing = inner }, { look = looks_of_cell, thing = other } } end, menu = menu(), keys = maybe("x") and { "f2" } or nil }
	end
	--: is_function(thing, { Number, Map(String, Boolean) }, { things.Thing })

	for _ = 1, count do
		local out = {}
		--: is(out, List(String))
		local taken = nobody()
		local beside = { thing(1, taken), thing(1, taken) }
		--: is(beside, List(things.Thing))
		local page = { title = "Things", look = sheet, top = beside, main = thing(1, nobody()),
			dialogs = { { kind = "dialog", key = "a dialog", name = text(), open = roll(2) == 1, close = nothing, children = { thing(2, nobody()) } } } }
		--: is(page, things.Page)
		local from, to = roll(2), roll(4)
		local options = { pictures = function() return { address = "cat.png", w = 32, h = 20 } end, rows = function() return from, to end }
		--: is(options, markup.Options)
		local pieces = markup.page(page, options)
		check_ids(pieces, function(made_from)
			if made_from.is == "thing" then return markup.thing(page, made_from.thing, options, made_from.before) end
			if made_from.is == "row" then return { markup.row(page, made_from.table, made_from.id, 1, options, made_from.before) } end
			return {}
		end)
		for _, piece in ipairs(pieces) do piece_text(piece, out, "") end
		for _, one in ipairs(out) do line(one) end
	end
end

return M
