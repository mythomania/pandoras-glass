-- A field, and what fits what is typed there: commands, things, or anything else that can be picked. ARIA's combobox with a listbox, and what Raycast and the palette of ~/git/interact
-- (packages/menus) are. The focus stays in the field; its keys are commands for ui.bindings, and it reads none itself.
--
--   palette.new({ kept, now_ms, label, look, nothing, help, ask, close, blank }) -> palette
--     ask(words, add) -> a Running, or nil: asked each time that something else is typed: add(items), any number of times, now or later. What still comes for the words before isn't heard any more
--     close(): something was picked, before it's done, or nothing is to be. nothing(words): what it says when there is nothing. help: what can be typed, there until something is
--   palette.page(), palette.pictures(name): for ui.shown. palette.commands(): "palette next", "palette before", "palette run", "palette close". palette.active() -> the item, or nil
--   palette.again(): asks for the same words once more
--   Item: key: no two have the same. is_first: it stands before all that aren't, whenever it comes. is_last: whoever shows them puts it after the others as long as nothing is typed. label. words: more words that it's found by, which aren't shown. note: what else there is to say of it, in pale. hint: how else it's called. small(): how it looks: a picture or a text, or nil; asked while drawing
local bindings = require("ui.bindings")
local changes = require("things.changes")
local controls = require("ui.control")
local fields = require("ui.field")
local keeping = require("ui.kept")
local lists = require("ui.list")
local looks = require("ui.looks")
local paints = require("draw.paint")
local results = require("results")
local things = require("ui.things")
local timers = require("ui.timer")

local M = {}

--: Small = { picture = Optional(paints.Image), text = Optional(String) }
--: Item = { is_first = Optional(Boolean), is_last = Optional(Boolean), key = String, label = String, words = Optional(String), note = Optional(String), hint = Optional(String), small = Optional(Function({}, { Optional(Small) })), run = Function({}, {}) }
--: Ask = Function({ String, Function({ List(Item) }, {}) }, { Optional(results.Running) })
--: Options = { kept = keeping.Kept, now_ms = Function({}, { Number }), label = String, look = Function({}, { looks.Sheet }), blank = paints.Image, help = String, nothing = Function({ String }, { String }), ask = Ask, close = Function({}, {}) }
--: Palette = { page = Function({}, { things.Page }), pictures = Function({ String }, { Optional(paints.Image) }), commands = Function({}, { bindings.Commands }), active = Function({}, { Optional(Item) }), text = Function({}, { String }), set_text = Function({ String }, {}), again = Function({}, {}), stop = Function({}, {}) }

-- After the last letter (ms): searching while somebody still types is work for nothing.
local PAUSE = 90
local NONE = {} --: is(NONE, looks.Rule)

function M.new(o)
	--: is(o, Options)
	local kept, noted, order, by_key, running, token, has_moved = o.kept, changes.new(), {}, {}, nil, 0, false
	--: is(order, List(Item)); is(by_key, Map(String, Number)); is(running, Optional(results.Running)); is(token, Number)
	local function item_of(key)
		--: is(key, Optional(String))
		local at = by_key[key or ""]
		return at and order[at] or nil
	end
	--: is_function(item_of, { Optional(String) }, { Optional(Item) })
	local source = { count = function()
		noted:read("all")
		return #order
	end, key_at = function(i)
		local item = order[i]
		return item and item.key
	end, index_of = function(key)
		local at = by_key[key]
		return at or #order + 1, at ~= nil
	end, name = function(key)
		local item = item_of(key)
		return item and item.label or key
	end } --: is(source, controls.Source)
	local choice = kept:choice("all")
	local function active() return item_of(choice.active) or order[1] end
	--: is_function(active, {}, { Optional(Item) })
	local function pick(item)
		--: is(item, Optional(Item))
		if not item then return end
		o.close()
		item.run()
	end
	--: is_function(pick, { Optional(Item) }, {})
	local list = lists.new({ name = o.label, source = source, asked = kept:asking():of(source), choice = choice, opens_at_once = true, open = function(keys) pick(item_of(keys[1])) end })
	local function stop()
		token = token + 1
		local before = running
		running = nil
		if before then before.stop() end
	end
	-- Whether what is there is about what is typed by now; and whether the first of that is to be run once it's there.
	local is_current, is_run = true, false --: is(is_current, Boolean); is(is_run, Boolean)
	local function ask(words)
		--: is(words, String)
		stop()
		local mine, is_first = token, true
		-- What was there stays until something else is, so that nothing flickers.
		local new = o.ask(words, function(items)
			if mine ~= token then return end
			if is_first then order, by_key, is_first, has_moved = {}, {}, false, false end
			for _, item in ipairs(items) do
				if by_key[item.key] then continue end
				local at = #order + 1
				if item.is_first then while at > 1 and not (order[at - 1] or item).is_first do at = at - 1 end end
				table.insert(order, at, item)
				for i = at, #order do by_key[(order[i] or item).key] = i end
			end
			local first = order[1]
			if first and not has_moved then choice:only({ first.key }) end
			noted:wrote("all")
			is_current = true
			if is_run and first then
				is_run = false
				pick(first)
			end
		end)
		if mine == token then running = new end
	end
	local timer = nil --: is(timer, Optional(timers.Timer))
	local own = nil --: is(own, Optional(fields.Field))
	local field = kept:field("words", { now_ms = o.now_ms, changed = function(text)
		local before = timer
		if before then kept:timers():stop(before) end
		is_current, is_run = false, false
		timer = kept:timers():after(PAUSE, function()
			timer = nil
			ask(text())
		end)
	end })
	own = field
	field:ask()
	ask(field:text())
	local function go(by)
		--: is(by, Number)
		if #order == 0 then return end
		local at = by_key[choice.active or ""] or 0
		local item = order[(at - 1 + by) % #order + 1]
		has_moved = true
		if item then choice:only({ item.key }) end
	end
	local function small_of(key)
		--: is(key, String)
		local item = item_of(key)
		local ask_small = item and item.small
		return ask_small and ask_small() or nil
	end
	--: is_function(small_of, { String }, { Optional(Small) })
	local function row(key)
		--: is(key, String)
		local item, small = item_of(key), small_of(key)
		local look = o.look()
		local seen = { look = look.small or NONE, text = "" } --: is(seen, things.Cell)
		if small and small.picture then seen = { look = look.small or NONE, thing = { kind = "picture", key = "picture", look = look.seen, picture = key, label = "" } } end
		local note = item and item.note or small and small.text and small.text:gsub("%s+", " ") or ""
		return { seen, { look = look.label or NONE, text = item and item.label or "" }, { look = look.note or NONE, text = note }, { look = look.hint or NONE, text = item and item.hint or "" } }
	end
	--: is_function(row, { String }, { List(things.Cell) })
	return { active = active, stop = stop, text = function() return field:text() end, set_text = function(text)
		field.on:set_text(text)
		field:touched()
	end, again = function() ask(field:text()) end, page = function()
		noted:read("all")
		local look = o.look()
		local main = { kind = "table", key = "all", look = look.table, row_look = look.row, name = o.label, columns = { { name = "Preview" }, { name = "Name" }, { name = "Details" }, { name = "Shortcut" } }, source = source, row = row, list = list } --: is(main, things.Thing)
		if #order == 0 then main = { kind = "text", key = "nothing", look = look.nothing, text = o.nothing(field:text()), live = "status" } end
		local top = { { kind = "field", key = "words", look = look.words, label = o.label, field = field } } --: is(top, List(things.Thing))
		if field:text() == "" then top[2] = { kind = "text", key = "help", look = look.help, text = o.help } end
		return { title = o.label, look = look, top = top, main = main }
	end, pictures = function(name)
		local small = small_of(name)
		return small and small.picture or o.blank
	end, commands = function()
		return { ["palette next"] = bindings.does(function() go(1) end), ["palette before"] = bindings.does(function() go(-1) end), ["palette run"] = bindings.does(function() if is_current then pick(active()) else is_run = true end end),
			["palette close"] = bindings.does(o.close) }
	end }
end
--: is_function(M.new, { Options }, { Palette })

return M
