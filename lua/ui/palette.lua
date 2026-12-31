-- A search field with a list of matching commands, things or other items: ARIA's combobox with a listbox, similar to Raycast and the palette of ~/git/interact
-- (packages/menus). The focus stays in the field. Keys are available as commands for ui.input_bindings; the palette doesn't read any itself.
--
--   palette.new({ kept, now_ms, label, look, nothing, help, ask, close, blank }) -> palette
--     ask(words, add) -> a Running, or nil: called after each change of the text. add(items) can be called any number of times, now or later. Results for previous texts are ignored
--     close(): called before the selected item runs, or when the palette is dismissed. nothing(words): the message if there are no results. help: what can be typed, shown while the field is empty
--   palette.page(), palette.pictures(name): for ui.window_renderer. palette.commands(): "palette next", "palette before", "palette run", "palette run in tab", "palette run in window", "palette close". palette.active() -> the item, or nil. palette.items() -> all that are listed now, in their order: not to be changed
--     tokens(text): the parts of the text that the field shows as one thing each (ui.text_field's mark_tokens); nil: none
--   palette.caret() -> where the caret is in the text, in bytes from 0. palette.replace(from, to, text): puts this in place of these bytes, with the caret behind it, as
--     an item does that completes what is typed (ARIA's combobox: accepting a suggestion puts it in the field, with the caret behind it); the search runs for the new text
--   palette.again(): repeats the current search
--     key_button(item) -> what a press on the last column of the selected item does, which then says how; nil: that column only shows the hint. add_key: its words where there is no hint. hint(item): what is shown instead of the item's own hint, as it can change while the list is open. says(item): said in place of its note now, such as what to press
--   Item: key: of items with the same one, only the first is shown, or the one with `replaces`, whenever it's added; the better rank of both applies. stays: the palette stays open when it runs, such as for searching elsewhere, too. is_offer: something else than what was looked for, such as making it: not run by an Enter that was pressed before it was there. is_first: sorted before all items without it, whenever it's added. rank: those with a lower one come first, and before all without one. is_last: shown after the others while the field is empty. label. words: additional search terms that aren't shown. note: more information, shown in a muted color. hint: such as its key. small(): a picture or text to show next to it, or nil; called while drawing. Its `mark` stands before the label where a picture would, such as "✓" on the one that is set. run_in(where): for what opens something: runs it so that this opens in a "new_tab" or a "new_window"; nil: it has one place only
local bindings = require("ui.input_bindings")
local changes = require("object_store.change_tracking")
local controls = require("ui.control")
local editors = require("text.editor")
local fields = require("ui.text_field")
local keeping = require("ui.persistent_state")
local lists = require("ui.list")
local looks = require("ui.style_sheets")
local pixel_images = require("draw.pixel_image")
local results = require("results")
local things = require("ui.page_description")
local timers = require("ui.timer")

local M = {}

local DESTRUCTIVE = { "destructive" } --: is(DESTRUCTIVE, List(String))

--: ItemThumbnail = { picture = Optional(pixel_images.PixelImage), text = Optional(String), symbol_text = Optional(String) }
--: Item = {
--:   is_destructive = Optional(Boolean), replaces = Optional(Boolean), is_offer = Optional(Boolean),
--:   should_keep_palette_open = Optional(Boolean), is_first = Optional(Boolean), rank = Optional(Number), is_last = Optional(Boolean),
--:   key = String, label = String, search_terms = Optional(String), secondary_text = Optional(String), hint = Optional(String),
--:   get_thumbnail = Optional(Function({}, { Optional(ItemThumbnail) })), run = Function({}, {}),
--:   run_in = Optional(Function({ String }, {})),
--: }
-- Called with the text, add(items) and later(run). later: runs this once the person has paused typing, or at once if nothing was typed; not at all if there's another text by then.
--: SearchFunction = Function({ String, Function({ List(Item) }, {}), Function({ Function({}, {}) }, {}) }, { Optional(results.Operation) })
--: Options = {
--:   key_button = Optional(Function({ Item }, { Optional(Function({}, {})) })), add_key = Optional(String),
--:   hint = Optional(Function({ Item }, { Optional(String) })), get_details_override = Optional(Function({ Item }, { Optional(String) })),
--:   ui_state = keeping.UiState, now_ms = Function({}, { Number }), label = String, get_style_sheet = Function({}, { looks.Sheet }),
--:   blank = pixel_images.PixelImage, help = String, get_no_results_message = Function({ String }, { String }),
--:   status = Optional(Function({}, { Optional(String) })), ask = SearchFunction, close = Function({}, {}),
--:   tokens = Optional(Function({ String }, { List(editors.Token) })),
--: }
--: Palette = {
--:   page = Function({}, { things.Page }), pictures = Function({ String }, { Optional(pixel_images.PixelImage) }),
--:   commands = Function({}, { bindings.Commands }), active = Function({}, { Optional(Item) }), items = Function({}, { List(Item) }),
--:   text = Function({}, { String }), set_text = Function({ String }, {}), select_all = Function({}, {}), repeat_search = Function({}, {}),
--:   invalidate_page = Function({}, {}), cancel_search = Function({}, {}), caret = Function({}, { Number }),
--:   replace = Function({ Number, Number, String }, {}),
--: }

-- The delay after the last key (ms), to avoid searching while the user is still typing.
local PAUSE = 90
local NONE = {} --: is(NONE, looks.Rule)

local function rank_of(item)
	--: is(item, Item)
	--: returns(Number)
	return item.is_first and 0 or item.rank or math.huge
end

function M.new(o)
	--: is(o, Options)
	--: returns(Palette)
	local kept, noted, order, by_key, running, token, has_moved = o.ui_state, changes.new(), {}, {}, nil, 0, false
	--: is(order, List(Item)); is(by_key, Map(String, Number)); is(running, Optional(results.Operation)); is(token, Number)
	local function item_of(key)
		--: is(key, Optional(String))
		--: returns(Optional(Item))
		local index = by_key[key or ""]
		return index and order[index] or nil
	end
	local source = { count_items = function()
		noted:read("all")
		return #order
	end, find_key_at = function(i)
		local item = order[i]
		return item and item.key
	end, find_index_of = function(key)
		local at = by_key[key]
		return at or #order + 1, at ~= nil
	end, get_name = function(key)
		local item = item_of(key)
		return item and item.label or key
	end } --: is(source, controls.ItemSource)
	local choice = kept:get_list_selection("all")
	local function active()
		--: returns(Optional(Item))
		return item_of(choice.active_key) or order[1]
	end
	local function pick(item)
		--: is(item, Optional(Item))
		--: returns()
		if not item then return end
		if not item.should_keep_palette_open then o.close() end
		item.run()
	end
	-- Whether the item took it: one that opens in one place only isn't run.
	local function pick_in(item, where)
		--: is(item, Optional(Item)); is(where, String)
		--: returns(Boolean)
		local run = item and item.run_in
		if not item or not run then return false end
		if not item.should_keep_palette_open then o.close() end
		run(where)
		return true
	end
	local list = lists.new({ name = o.label, source = source, source_queries = kept:get_item_query_queue():create_queries_for_source(source), choice = choice, opens_at_once = true, open = function(keys) pick(item_of(keys[1])) end })
	local function stop()
		token = token + 1
		local before = running
		running = nil
		if before then before.cancel() end
	end
	-- is_current: whether the shown items match the current text. is_run: whether the first item is to be run as soon as they do.
	local is_current, is_run = true, false --: is(is_current, Boolean); is(is_run, Boolean)
	local timer, waiting = nil, {} --: is(timer, Optional(timers.Timer)); is(waiting, List(Function({}, {})))
	-- is_typed: the text is another one, so items for the one before it go at once, as somebody could pick them. Otherwise they stay until the first new ones arrive, to avoid flickering.
	local function ask(words, is_typed)
		--: is(words, String); is(is_typed, Boolean)
		--: returns()
		stop()
		local mine, is_first = token, true
		if is_typed then
			order, by_key, has_moved = {}, {}, false
			noted:record_change("all")
		end
		local new = o.ask(words, function(items)
			if mine ~= token then return end
			if is_first then order, by_key, is_first, has_moved = {}, {}, false, false end
			for _, item in ipairs(items) do
				local rank, known_at = rank_of(item), by_key[item.key]
				local before = known_at and order[known_at]
				if known_at and before then
					if not item.replaces or before.replaces then continue end
					table.remove(order, known_at)
					rank = math.min(rank, rank_of(before))
					item.is_first, item.rank = before.is_first or item.is_first, rank < math.huge and rank or nil
				end
				local index = #order + 1
				while index > 1 and rank_of(order[index - 1] or item) > rank do index = index - 1 end
				-- Among equal ranks, it stays where the one before it was.
				if known_at and index > known_at and rank_of(order[known_at] or item) >= rank then index = known_at end
				table.insert(order, index, item)
				for i = math.min(index, known_at or index), #order do by_key[(order[i] or item).key] = i end
			end
			local first = order[1]
			if first and not has_moved then choice:set_selected_keys_and_activate_first({ first.key }) end
			noted:record_change("all")
			-- With none yet, an Enter still waits.
			is_current = #order > 0
			if is_run and first then
				is_run = false
				-- Nobody has seen yet that nothing else was found.
				if not first.is_offer then pick(first) end
			end
		end, function(run)
			if not is_typed then return run() end
			local others = waiting
			others[#others + 1] = run
			if timer then return end
			timer = kept:get_timer_queue():schedule_after(PAUSE, function()
				timer, waiting = nil, {}
				for _, one in ipairs(others) do if mine == token then one() end end
			end)
		end)
		if mine == token then running = new end
	end
	local own = nil --: is(own, Optional(fields.Field))
	local field = kept:get_text_field("words", { now_ms = o.now_ms, on_text_changed = function(text)
		local before = timer
		if before then kept:get_timer_queue():cancel_timer(before) end
		timer, waiting = nil, {}
		is_current, is_run = false, false
		ask(text(), true)
	end })
	own = field
	field:mark_tokens(o.tokens)
	field:ask()
	ask(field:text(), false)
	local function go(by)
		--: is(by, Number)
		--: returns()
		if #order == 0 then return end
		local at = by_key[choice.active_key or ""] or 0
		local item = order[(at - 1 + by) % #order + 1]
		has_moved = true
		if item then choice:set_selected_keys_and_activate_first({ item.key }) end
	end
	local function small_of(key)
		--: is(key, String)
		--: returns(Optional(ItemThumbnail))
		local item = item_of(key)
		local ask_small = item and item.get_thumbnail
		return ask_small and ask_small() or nil
	end
	local function row(key)
		--: is(key, String)
		--: returns(List(things.Cell))
		noted:read("all")
		local item, small = item_of(key), small_of(key)
		local look = o.get_style_sheet()
		local cell = { style_rule = look.small or NONE, text = small and small.symbol_text or "" } --: is(cell, things.Cell)
		if small and small.picture then cell = { style_rule = look.small or NONE, page_element = { discriminator = "picture", key = "picture", style_rule = look.seen, picture = key, label = "" } } end
		local note = item and item.secondary_text or small and small.text and small.text:gsub("%s+", " ") or ""
		local beside, says = { style_rule = look.note or NONE, text = note }, item and o.get_details_override and o.get_details_override(item) --: is(beside, things.Cell)
		if says then beside = { style_rule = look.note or NONE, page_element = { discriminator = "text", key = "says", style_rule = look.says, text = says, live = "status" } } end
		local press = item and item == active() and o.key_button and o.key_button(item) or nil
		local said = item and item.hint --: is(said, Optional(String))
		if item and o.hint then said = o.hint(item) end
		local hint = { style_rule = look.hint or NONE, text = said or "" } --: is(hint, things.Cell)
		if item and press then hint = { style_rule = look.hint or NONE, page_element = { discriminator = "button", key = "key", style_rule = look.key, text = said or o.add_key or "", press = function()
			press()
			-- The keyboard stays with the text.
			field:ask()
		end } } end
		return { cell, { style_rule = look.label or NONE, states = item and item.is_destructive and DESTRUCTIVE or nil, text = item and item.label or "" }, beside, hint }
	end
	return { active = active, items = function() return order end, cancel_search = stop, text = function() return field:text() end, set_text = function(text)
		field.edited_text:set_text(text)
		field:touched()
	end, caret = function() return field.edited_text.caret end, replace = function(from, to, text)
		if field:replace(from, to, text) then field:ask() end
	end, select_all = function() field.edited_text:select_all() end, repeat_search = function() ask(field:text(), false) end, invalidate_page = function() noted:record_change("all") end, page = function()
		noted:read("all")
		local look = o.get_style_sheet()
		local like = { { style_rule = look.small or NONE, page_element = { discriminator = "picture", key = "picture", style_rule = look.seen, picture = "", label = "" } }, { style_rule = look.label or NONE, text = "" }, { style_rule = look.note or NONE, text = "" }, { style_rule = look.hint or NONE, text = "" } } --: is(like, List(things.Cell))
		local main = { discriminator = "table", key = "all", like = like, style_rule = look.table, row_look = look.row, name = o.label, columns = { { name = "Preview" }, { name = "Name" }, { name = "Details" }, { name = "Shortcut" } }, source = source, row = row, list = list } --: is(main, things.PageElement)
		if #order == 0 then main = { discriminator = "text", key = "nothing", style_rule = look.nothing, text = o.get_no_results_message(field:text()), live = "status" } end
		local top = { { discriminator = "field", key = "words", style_rule = look.words, label = o.label, field = field } } --: is(top, List(things.PageElement))
		if field:text() == "" then top[2] = { discriminator = "text", key = "help", style_rule = look.help, text = o.help } end
		-- Under the field while there are items: without any, `nothing` has the place for it.
		local status = #order > 0 and o.status and o.status() or nil
		if status then top[#top + 1] = { discriminator = "text", key = "status", style_rule = look.help, text = status, live = "status" } end
		return { title = o.label, style_sheet = look, top = top, main = main }
	end, pictures = function(name)
		local small = small_of(name)
		return small and small.picture or o.blank
	end, commands = function()
		return { ["palette next"] = bindings.command_from_function(function() go(1) end), ["palette before"] = bindings.command_from_function(function() go(-1) end), ["palette run"] = bindings.command_from_function(function() if is_current then pick(active()) else is_run = true end end),
			["palette close"] = bindings.command_from_function(o.close), ["palette run in tab"] = { run = function() return is_current and pick_in(active(), "new_tab") end }, ["palette run in window"] = { run = function() return is_current and pick_in(active(), "new_window") end } }
	end }
end

return M
