-- Tabs: several windows of things (pdog.resource_window) in one window of the desktop, which shows one of them. A tab is what a window is otherwise: a thing with its view, its state and
-- its own Back and Forward. This says which ones share a window and in which order; the window itself is the presentation's (presentation.Window's add and come).
--
--   tabs.new(options) -> Tabs
--     open(at, name, state, into, told, wanted, spot): opens the thing with this state, in that presentation if there is one; told(its window), or told(nil, why). spot: where a window of its own should be
--     stands(): window.desktop_window_positions' DesktopWindowService, or nil: for where the pointer is when a tab is dropped on nothing
--     find(own): asks the person what to open as a new tab of that window. opens_in(thing, as_place): what the settings say about where it opens from another window; as_place: if it turns out to be gone through like a folder
--     own_of(id): the window with that id, if it's open. takes(given), take(given, own): whether files that are dragged can be opened, and opens them as tabs of that window
--     quietly(own): its tab closes next without the person closing it, as it goes elsewhere
--     put_out(text, own, spot): what was dragged from that window, as pdog.item_transfer wrote it, opens in windows of its own, there; nil: where new windows go
--     changed(): something is different that is to be there after a new start
--   Tabs: tabbing: what thing_window's Program has as `tabs`. open_at(at, name, own, steps): opens what is there as a new tab of that window, with the stepping of the place that it's opened from
--     join(new, with, index): `new`, opened in the window of `with` (Own.tab_here), is its tab from now on, at that place; nil: after `with`
--     left(own): it's closed. hold(own) -> its place, for take(place, new): `new` is shown there instead, as when a folder is gone to in the same tab
--     state(own, out) -> out with what a new start needs: which window it's in, where, and whether it's the one shown; and the window's place, which only the shown tab is told
--     ending(all): the program ends and closes these: what state() says of each stays as it is now, whichever is closed first
--     restoring(state, open), restored(state, own, is_in): at a start, or when a closed tab is opened again: open(into) is called once it's known whether the window that it was in is there (then `into` shows it there); is_in: it was opened in there
--   What is kept with a tab (`tabs` in its state): group: which window, the same for all its tabs. index: its place there. is_shown: it's the one that the window shows
local changes = require("object_store.change_tracking")
local handed = require("pdog.item_transfer")
local json = require("web.json")
local presentations = require("pdog.presentation")
local selections = require("window.data_exchange")
local stands = require("window.desktop_window_positions")
local thing = require("pdog.resource")
local stepping = require("pdog.neighbor_navigation")
local thing_window = require("pdog.resource_window")
local values = require("web.json_validation")

local M = {}

--: local Json = json.Json
--: local Own = thing_window.ResourceWindow
-- front: the one that was shown when its tabs were kept, until all of them are back. rank: where each was then, by the id of its window.
--: Group = {
--:   id = String,
--:   list = List(Own),
--:   front = Optional(Own),
--:   rank = Map(Number, Number),
--: }
--: Slot = { group = Group, index = Number }
-- first: the tab that is opened first of its window. waiting: what opens the others once that one is there.
--: Opening = {
--:   first = Optional(Own),
--:   is_done = Boolean,
--:   waiting = List(Function({ Optional(presentations.Presentation) }, {})),
--: }
--: Options = {
--:   open = Function({ String, String, Optional(Json), Optional(presentations.Presentation), Function({ Optional(Own), String }, {}), Optional(thing_window.ViewRequest), Optional(presentations.Spot) }, {}),
--:   get_desktop_window_service = Function({}, { Optional(stands.DesktopWindowService) }),
--:   prompt_for_new_tab = Function({ Own }, {}),
--:   quietly = Function({ Own }, {}),
--:   open_dragged_items_in_new_windows = Function({ String, Own, Optional(presentations.Spot) }, {}),
--:   find_window_by_id = Function({ Number }, { Optional(Own) }),
--:   find_accepted_media_type = Function({ selections.DataOffer }, { Optional(String) }),
--:   open_dropped_files_as_tabs = Function({ selections.DataOffer, Own }, {}),
--:   on_state_changed = Function({}, {}),
--:   now_ms = Function({}, { Number }),
--:   opens_in = Function({ thing.Resource, Optional(Boolean) }, { String }),
--: }
--: is_data_type(Options)
--: Tabs = {
--:   tabbing = thing_window.Tabbing,
--:   open_at = Function({ String, String, Own, Optional(stepping.Stepping) }, {}),
--:   join = Function({ Own, Own, Optional(Number) }, {}),
--:   remove_tab = Function({ Own }, {}),
--:   find_tab_slot = Function({ Own }, { Optional(Slot) }),
--:   place_tab_in_slot = Function({ Optional(Slot), Own }, {}),
--:   state = Function({ Own, Json }, { Json }),
--:   ending = Function({ List(Own) }, {}),
--:   restoring = Function({ Json, Function({ Optional(presentations.Presentation) }, {}) }, {}),
--:   finish_tab_restoration = Function({ Json, Optional(Own), Boolean }, {}),
--: }

-- Of a window's state, what is the window's and not the tab's: only the tab that is shown hears of it.
local OF_WINDOW = { "session", "place" } --: is(OF_WINDOW, List(String))
-- In the state of a tab that moves to another window: its view goes on with what it was doing (way.Around's goes_on). Never kept.
local GOES_ON = "goes_on"
-- What a dragged tab is offered as, only within this program: the id of its window, in digits.
local TAB = "application/x-pdog-tab"
-- "Go to tab 1" to "Go to tab 9".
local NUMBERED = 9

-- The id of a window in what a dragged tab is offered as; -1: it's none. Read digit by digit, as a page has no tonumber.
local DIGITS = { ["0"] = 0, ["1"] = 1, ["2"] = 2, ["3"] = 3, ["4"] = 4, ["5"] = 5, ["6"] = 6, ["7"] = 7, ["8"] = 8, ["9"] = 9 } --: is(DIGITS, Map(String, Number))
local function id_in(text)
	--: is(text, String)
	--: returns(Number)
	if not text:find("^%d+$") then return -1 end
	local id = 0
	for digit in text:gmatch("%d") do id = id * 10 + (DIGITS[digit] or 0) end
	return id
end

local function kept_of(state)
	--: is(state, Optional(Json))
	--: returns(Optional(String), Number, Boolean)
	if type(state) ~= "table" or state.discriminator ~= "object" then return nil, 0, false end
	local kept = state.fields.tabs
	if type(kept) ~= "table" or kept.discriminator ~= "object" then return nil, 0, false end
	local group, index = kept.fields.group, kept.fields.index
	if type(group) ~= "string" then return nil, 0, false end
	return group, type(index) == "number" and index or 0, kept.fields.is_shown == true
end

function M.new(o)
	--: is(o, Options)
	--: returns(Tabs)
	-- by_own: by the id of a tab's window. by_id: by what is kept as `group`.
	local by_own, by_id, count = {}, {}, 0 --: is(by_own, Map(Number, Group)); is(by_id, Map(String, Group))
	local opening = {} --: is(opening, Map(String, Opening))
	local noted = changes.create_change_log()
	local function wrote()
		noted:record_change("tabs")
		o.on_state_changed()
	end
	local function place_of(own)
		--: is(own, Own)
		--: returns(Optional(Group), Number)
		local group = by_own[own.id]
		if not group then return nil, 0 end
		for i, one in ipairs(group.list) do if one == own then return group, i end end
		return nil, 0
	end
	local function group_of(own, id)
		--: is(own, Own); is(id, Optional(String))
		--: returns(Group)
		local group = by_own[own.id]
		if group then return group end
		count = count + 1
		local new = { id = id or ("%d.%d"):format(o.now_ms(), count), list = { own }, front = nil, rank = {} } --: is(new, Group)
		by_own[own.id], by_id[new.id] = new, new
		return new
	end
	local function all_of(own)
		--: is(own, Own)
		--: returns(List(Own))
		local group = by_own[own.id]
		return group and group.list or { own }
	end
	local function show(own)
		--: is(own, Own)
		--: returns()
		local group = by_own[own.id]
		if group then group.front = nil end
		own.show_tab()
		wrote()
	end
	local function join(new, with, index)
		--: is(new, Own); is(with, Own); is(index, Optional(Number))
		--: returns()
		local group = group_of(with, nil)
		local _, at = place_of(with)
		local to = math.max(1, math.min(#group.list + 1, index or at + 1))
		table.insert(group.list, to, new)
		by_own[new.id] = group
		wrote()
	end
	local function left(own)
		--: is(own, Own)
		--: returns()
		local group, at = place_of(own)
		by_own[own.id] = nil
		if not group then return end
		table.remove(group.list, at)
		group.rank[own.id] = nil
		if group.front == own then group.front = nil end
		if #group.list == 0 then by_id[group.id] = nil end
		wrote()
	end
	-- The tab that the window shows once this one is closed: the next one, as browsers have it, or the one before the last.
	-- What state() adds for each tab, by the id of its window, from when the program began to end.
	local ended = nil --: is(ended, Optional(Map(Number, Map(String, Json))))
	local function closes(own)
		--: is(own, Own)
		--: returns()
		local group, at = place_of(own)
		if ended or not group or #group.list < 2 or not own.is_shown_tab() then return end
		local next = group.list[at + 1] or group.list[at - 1]
		if next then show(next) end
	end
	local function step(own, by)
		--: is(own, Own); is(by, Number)
		--: returns()
		local group, at = place_of(own)
		if not group then return end
		local to = group.list[(at - 1 + by) % #group.list + 1]
		if to and to ~= own then show(to) end
	end
	-- In a window of its own from now on, as it is. spot: where; nil: where new windows go.
	local function move_out(own, spot)
		--: is(own, Own); is(spot, Optional(presentations.Spot))
		--: returns()
		local out = {} --: is(out, Map(String, Json))
		for name, one in pairs(values.expect_fields(own.serialize_state())) do out[name] = one end
		for _, name in ipairs(OF_WINDOW) do out[name] = nil end
		out.tabs, out[GOES_ON] = nil, true
		closes(own)
		o.quietly(own)
		local at, name = own.resource.address, own.resource.name
		own.close()
		o.open(at, name, { discriminator = "object", fields = out }, nil, function(_, why) if why ~= "" then o.on_state_changed() end end, nil, spot)
	end
	-- Where the pointer is, on desktops that tell (Hyprland): Wayland doesn't say where a drag ended that nothing took.
	local function find_pointer(told)
		--: is(told, Function({ Optional(presentations.Spot) }, {}))
		--: returns()
		local desktop = o.get_desktop_window_service()
		local point = desktop and desktop.read_pointer_position
		if not desktop or not point then return told(nil) end
		point(function(x, y)
			if not x then return told(nil) end
			desktop.read_desktop_snapshot(function(standing)
				for _, screen in ipairs(standing and standing.screens or {}) do
					if x >= screen.x and y >= screen.y and x < screen.x + screen.width and y < screen.y + screen.height then return told({ monitor_connector_name = screen.name, x = x - screen.x, y = y - screen.y }) end
				end
				told(nil)
			end)
		end)
	end
	-- A tab goes to the window of `onto`, at that place there; nil: after `onto`. Within its window it only changes its place.
	local function move_to(own, onto, index)
		--: is(own, Own); is(onto, Own); is(index, Optional(Number))
		--: returns()
		if own == onto and not index then return end
		local group, at = place_of(own)
		if group and group == group_of(onto, nil) then
			local _, by = place_of(onto)
			local to = math.max(1, math.min(#group.list, index or by))
			table.remove(group.list, at)
			table.insert(group.list, to, own)
			return wrote()
		end
		if own == onto then return end
		local into = onto.tab_here()
		if not into then return end
		local out = {} --: is(out, Map(String, Json))
		for name, one in pairs(values.expect_fields(own.serialize_state())) do out[name] = one end
		for _, name in ipairs(OF_WINDOW) do out[name] = nil end
		out.tabs, out[GOES_ON] = nil, true
		closes(own)
		o.quietly(own)
		local where, name = own.resource.address, own.resource.name
		own.close()
		o.open(where, name, { discriminator = "object", fields = out }, into, function(new, why)
			if new then join(new, onto, index) elseif why ~= "" then onto.show_message(why) end
		end)
	end
	local function drag(own)
		--: is(own, Own)
		--: returns()
		local shown = own
		for _, one in ipairs(all_of(own)) do if one.is_shown_tab() then shown = one end end
		shown.drag_tab({ media_types = { TAB }, provide_data = function(_, give) give(tostring(own.id)) end, on_offer_ended = function(reason)
			-- Dropped where nothing takes a tab: it becomes a window, at the pointer if the desktop tells where that is.
			if reason ~= "accepted" and #all_of(own) > 1 then find_pointer(function(spot) if place_of(own) and #all_of(own) > 1 then move_out(own, spot) end end) end
		end, allows_move = nil --[=[ it's no file ]=], media_types_to_store = nil --[=[ never on the clipboard ]=] })
	end
	-- steps: of the place that it's opened from (pdog.neighbor_navigation). view: as thing_window's Wanted has it.
	local function open_in(at, name, own, steps, view)
		--: is(at, String); is(name, String); is(own, Own); is(steps, Optional(stepping.Stepping)); is(view, Optional(String))
		--: returns()
		local into = own.tab_here()
		o.open(at, name, nil, into, function(new, why)
			if new and steps then new.hand(steps) end
			if new and into then join(new, own, nil) elseif not new and why ~= "" then own.show_message(why) end
		end, view and { view = view } or nil)
	end
	-- What a tab's state has besides its own: its place among the tabs, and the window's place.
	local function added_for(own)
		--: is(own, Own)
		--: returns(Optional(Map(String, Json)))
		local group, at = place_of(own)
		if not group then return nil end
		local fields, is_shown = {}, own.is_shown_tab() --: is(fields, Map(String, Json))
		for _, other in ipairs(group.list) do
			if other.is_shown_tab() then
				local its = values.expect_fields(other.serialize_state())
				for _, name in ipairs(OF_WINDOW) do fields[name] = its[name] end
			end
		end
		fields.tabs = { discriminator = "object", fields = { group = group.id, index = at, is_shown = is_shown } }
		return fields
	end
	local tabbing = { list = function(own)
		noted:record_read("tabs")
		local all = all_of(own)
		if #all < 2 then return nil end
		local out = {} --: is(out, List(presentations.Tab))
		for i, one in ipairs(all) do
			out[i] = { label = one.resource.name, is_active = one.is_shown_tab(), is_unsaved = one.is_unsaved(), activate = function() show(one) end, close = one.close, drag = function() drag(one) end }
		end
		return out
	end, takes = function(given) return given.media_types[TAB] and TAB or o.find_accepted_media_type(given) end, joins = function(given) return given.media_types[TAB] == true end, carries = function(own, offered)
		local types = { TAB } --: is(types, List(String))
		for _, one in ipairs(offered.media_types) do types[#types + 1] = one end
		return { media_types = types, provide_data = function(type_, give) if type_ == TAB then give(tostring(own.id)) else offered.provide_data(type_, give) end end, on_offer_ended = offered.on_offer_ended, allows_move = offered.allows_move, media_types_to_store = offered.media_types_to_store }
	end, let_go = function(own, offered)
		find_pointer(function(spot) offered.provide_data(handed.OWN, function(text) if text then o.open_dragged_items_in_new_windows(text, own, spot) end end) end)
	end, take = function(given, onto, index)
		if not given.media_types[TAB] then return o.open_dropped_files_as_tabs(given, onto) end
		given.read(TAB, function(text)
			local own = text and o.find_window_by_id(id_in(text))
			-- A window's thing that was dragged from something that is no window of its own (a preview beside a folder) is opened as a file.
			if not own and o.find_accepted_media_type(given) then return o.open_dropped_files_as_tabs(given, onto) end
			given.finish_reading()
			if own then move_to(own, onto, index) end
		end)
	end, show = show, opens_in = o.opens_in, closes = closes, open = function(one, own, steps, view) open_in(one.address, one.name, own, steps, view) end, actions = function(own)
		local out, all = {}, all_of(own) --: is(out, List(thing_window.TabAction))
		local function add(id, run)
			--: is(id, String); is(run, Function({}, {}))
			--: returns()
			out[#out + 1] = { id = id, run = run }
		end
		if own.tab_here() then add("new_tab", function() o.prompt_for_new_tab(own) end) end
		if #all < 2 then return out end
		add("next_tab", function() step(own, 1) end)
		add("previous_tab", function() step(own, -1) end)
		for i = 1, math.min(NUMBERED, #all) do
			local to = all[i]
			if to then add("go_to_tab_" .. i, function() show(to) end) end
		end
		add("move_tab_to_new_window", function() move_out(own, nil) end)
		add("close_window", function()
			-- The one that is shown goes last, so that no other one is shown in between.
			for _, one in ipairs(all_of(own)) do if one ~= own then one.close() end end
			own.close()
		end)
		return out
	end } --: is(tabbing, thing_window.Tabbing)
	return { tabbing = tabbing, open_at = function(at, name, own, steps) open_in(at, name, own, steps, nil) end, join = join, remove_tab = left, find_tab_slot = function(own)
		local group, at = place_of(own)
		return group and { group = group, index = at } or nil
	end, place_tab_in_slot = function(slot, new)
		if not slot then return end
		local group = slot.group
		by_id[group.id] = group
		table.insert(group.list, math.max(1, math.min(#group.list + 1, slot.index)), new)
		by_own[new.id] = group
		wrote()
	end, state = function(own, out)
		local added = ended and ended[own.id] or added_for(own)
		if not added then return out end
		local fields = {} --: is(fields, Map(String, Json))
		for name, one in pairs(values.expect_fields(out)) do fields[name] = one end
		for name, one in pairs(added) do fields[name] = one end
		return { discriminator = "object", fields = fields }
	end, ending = function(all)
		local now = {} --: is(now, Map(Number, Map(String, Json)))
		for _, own in ipairs(all) do now[own.id] = added_for(own) end
		ended = now
	end, restoring = function(state, open)
		local id = kept_of(state)
		if not id then return open(nil) end
		local group = by_id[id]
		local there = group and group.list[1]
		if there then return open(there.tab_here()) end
		local now = opening[id]
		if now and not now.is_done then
			now.waiting[#now.waiting + 1] = open
			return
		end
		opening[id] = { first = nil, is_done = false, waiting = {} }
		open(nil)
	end, finish_tab_restoration = function(state, own, is_in)
		local id, index, is_shown = kept_of(state)
		if not id then return end
		local group, now = by_id[id], opening[id]
		if own then
			local there = group and group.list[1]
			if group and there and there ~= own and is_in then
				-- Where it was: before the first one that was further right then, or that is there now.
				local to = #group.list + 1
				for i, one in ipairs(group.list) do
					if (group.rank[one.id] or i) >= index then
						to = i
						break
					end
				end
				join(own, there, to)
			else group = group_of(own, by_id[id] == nil and id or nil) end
			if group then
				group.rank[own.id] = index
				if is_shown then group.front = own end
				local front = group.front
				if front and not front.is_shown_tab() then front.show_tab() end
			end
		end
		if now and not now.is_done then
			-- The first of its window is there, or isn't to be had: the others go into it, or the next one is the first.
			now.is_done = true
			local waiting = now.waiting
			opening[id] = nil
			for i, open in ipairs(waiting) do
				local first = by_id[id] and by_id[id].list[1]
				if first then open(first.tab_here())
				else
					local again = { first = nil, is_done = false, waiting = {} } --: is(again, Opening)
					for k = i + 1, #waiting do again.waiting[#again.waiting + 1] = waiting[k] end
					opening[id] = again
					return open(nil)
				end
			end
		end
	end }
end

return M
