-- Random steps on a list, a select and a menu, and what they come to, as text. lua/annotated_lua/javascript/tests runs it in LuaJIT and in a
-- page, where it has to say the same.
local asking = require("ui.item_queries")
local choices = require("ui.choice")
local controls = require("ui.control")
local lists = require("ui.list")
local menus = require("ui.menu")
local selects = require("ui.select")
local timers = require("ui.timer")

local M = {}

local NAMES = { "Alpha", "alpine", "Älter", "日本語", "日本", "😀 smile", "！wide", "bravo", "Bb", "bbb", "b", "Zulu", "zebra", "", "a" }
local KEYS = { "home", "end", "enter", "escape", "down", "up", "tab", "a", "left", "right" }
local TEXTS = { "a", "b", "B", "z", "日", "😀", " ", "l", "Ä", "\t", "！" }

local function dice(seed)
	--: is(seed, Number)
	--: returns(Function({ Number }, { Number }))
	local state = seed
	-- A whole number from 1 to n.
	return function(n)
		--: is(n, Number)
		state = state * 16807 % 2147483647
		return state % n + 1
	end
end

local function text_of(is)
	--: is(is, controls.ControlProperties)
	--: returns(String)
	return is.role .. "/" .. (is.name or "-") .. "/" .. (is.value_text or "-") .. "/" .. (is.active_item_key or "-") .. "/" .. (is.is_selected and "yes" or "no")
end

local function sorted(keys)
	--: is(keys, Optional(List(String)))
	--: returns(String)
	if not keys then return "all" end
	local copy = {}
	--: is(copy, List(String))
	for _, key in ipairs(keys) do copy[#copy + 1] = key end
	table.sort(copy)
	return table.concat(copy, ",")
end

function M.run(seed, count, line)
	--: is(seed, Number)
	--: is(count, Number)
	--: is(line, Function({ String }, {}))
	--: returns()
	local roll = dice(seed)
	local ids, name_of = {}, {}
	--: is(ids, List(String))
	--: is(name_of, Map(String, String))
	for i = 1, 20 do
		local id = i == 7 and "" or (NAMES[roll(#NAMES)] or "?") .. "#" .. i
		ids[#ids + 1], name_of[id] = id, NAMES[roll(#NAMES)] or "?"
	end
	local gone = {}
	--: is(gone, List(String))
	local source = {
		count_items = function() return #ids end,
		find_key_at = function(i) return ids[i] end,
		find_index_of = function(id)
			for i, other in ipairs(ids) do if other == id then return i, true end end
			return 1, false
		end,
		get_name = function(id) return name_of[id] or "" end,
	}
	--: is(source, controls.ItemSource)
	local now = 0
	local said, asks = "-", asking.new()
	local choice, asked = choices.new(nil), asks:create_queries_for_source(source)
	local list = lists.new({ name = "list", source = source, source_queries = asked, choice = choice,
		open = function(keys) said = "open " .. sorted(keys) end, key = nil })
	local value = nil
	--: is(value, Optional(String))
	local select = selects.new({ name = "select", source = source, asked = asked, value = function() return value end,
		set = function(key) value = key end })
	local items = {}
	--: is(items, List(menus.Item))
	for i, name in ipairs(NAMES) do
		items[#items + 1] = { key = "m" .. i, name = name, disabled = i % 4 == 0, run = function() said = "ran " .. name end,
			items = nil, checked_state = nil, line = nil }
	end
	local function none() return items end
	items[#items + 1] = { key = "sub", name = "More", items = none, run = nil, checked_state = nil, disabled = nil, line = nil }
	local later = timers.new()
	local menu = menus.new({ name = "menu", items = function() return items end, item_queries = asks, timers = later, rtl = false })

	for step = 1, count do
		now = now + roll(700)
		local before = { choice.changes.version, select.changes.version, menu.changes.version }
		--: is(before, List(Number))
		local what, taken = roll(16), "-"
		local key = nil
		--: is(key, Optional(String))
		local text, by = nil, nil
		--: is(text, Optional(String))
		--: is(by, Optional(Number))
		if roll(2) == 1 then text = TEXTS[roll(#TEXTS)] else key = KEYS[roll(#KEYS)] end
		if key == "down" then by = 1 elseif key == "up" then by = -1 elseif roll(12) == 1 then by = roll(9) - 5 end
		local e = { item_delta = by, key_name = key, text = text, is_shift_pressed = roll(4) == 1, is_ctrl_pressed = roll(5) == 1, is_alt_pressed = roll(12) == 1, is_super_pressed = false,
			is_repeat = roll(8) == 1, time_ms = now }
		--: is(e, controls.Key)
		local one = ids[roll(20)] or "nothing"
		if what <= 4 then
			local is = list:is()
			taken = is.on_key and is.on_key(e) and "taken" or "left"
		elseif what == 5 then
			local press = list:option(one).press
			if press then
				press({ x = 1, y = 1, element_width = 9, element_height = 9, press_count = roll(2), is_shift_pressed = roll(3) == 1, is_ctrl_pressed = roll(3) == 1, device = "mouse" })
			end
		elseif what == 6 and #ids > 1 then
			local at = roll(#ids)
			gone[#gone + 1] = ids[at]
			table.remove(ids, at)
		elseif what == 7 and #gone > 0 then
			local back = table.remove(gone)
			if back then table.insert(ids, roll(#ids + 1), back) end
		elseif what <= 9 then
			local is = select:opened() and select:list() or select:is()
			taken = is.on_key and is.on_key(e) and "taken" or "left"
		elseif what == 10 then
			local press = select:option(one).press
			if press and select:opened() then
				press({ x = 1, y = 1, element_width = 9, element_height = 9, press_count = 1, is_shift_pressed = false, is_ctrl_pressed = false, device = "mouse" })
			end
		elseif what >= 13 and menu:opened() then
			-- The innermost that is open, or the one around it.
			local at, sub = menu, items[#items]
			while sub and roll(3) > 1 and at:get_submenu(sub):opened() do at = at:get_submenu(sub) end
			local item = items[roll(#items)]
			local is = item and at:item(item)
			local entered, left, press = is and is.on_pointer_enter, is and is.on_pointer_leave, is and is.press
			if what <= 14 and entered then
				entered({ x = roll(100), y = roll(100), element_x = 0, element_y = 0, open_overlay_boxes = { { x = 100, y = roll(100), width = 50, height = roll(90) }, { x = -50, y = 0, width = 50 - roll(9), height = 60 } }, was_over_element = roll(2) == 1 })
			elseif what == 15 and left then left()
			elseif press then
				press({ x = 1, y = 1, element_width = 9, element_height = 9, press_count = 1, is_shift_pressed = false, is_ctrl_pressed = false, device = ({ "mouse", "touch", "reader" })[roll(3)] or "pen" })
			end
		else
			local is = menu:is()
			if menu:opened() then taken = is.on_key and is.on_key(e) and "taken" or "left"
			else menu:show_menu(roll(2) == 1) end
		end
		asks:process_queries()
		local next_ms, inner, open = later:run_due_timers(now), menu, ""
		for _ = 1, 9 do
			local sub = items[#items]
			if inner:opened() and sub then inner, open = inner:get_submenu(sub), open .. "/" .. (inner.active or "-") end
		end
		local saved = choice:create_saved_state()
		local parts = { tostring(step), taken, said, table.concat(saved.selected_keys, ","), saved.active_key or "-", saved.range_start_key or "-",
			("%d"):format(choice.selected_count), sorted(list:list_selected_keys()), text_of(list:is()), text_of(list:option(ids[1] or "nothing")), value or "-",
			text_of(select:is()), text_of(select:list()), menu:opened() and "menu" or "-", open, ("%d"):format(next_ms or -1),
			sorted(choice.changes:since(before[1] or 0)), sorted(select.changes:since(before[2] or 0)),
			sorted(menu.changes:since(before[3] or 0)) }
		--: is(parts, List(String))
		line(table.concat(parts, "|"))
	end
end

return M
