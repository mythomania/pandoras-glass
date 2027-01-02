-- The states that the program's windows are in, for which the settings can say another look (pdog.appearance_layers): not focused, and over another window. Where the
-- desktop tells where windows are (window.desktop_window_positions), and nowhere else, a window knows that it's over another one, and which of the program's windows are under it.
--
--   window_states.new({ stands, wake, now_ms }) -> States
--     join(tag, member): the window with that tag (window.window) takes part, with what it shows now. leave(tag, member): no more
--       member.covers() -> Cover: rects: where it shows something that needs a readable background, in its own logical pixels; fade: how much of the program's windows below is taken
--         away there, 0 to 1
--     focus(tag, is_focused): it has the keyboard, or not
--     of(tag) -> State. Who reads it (object_store.change_tracking) is told when it's another one
--     look(): windows may be elsewhere now. move(): one may be moving, so it looks again and again until they have been still for STILL_MS
--   State: names: the states it's in, as pdog.settings_schema names them, in that order. is_over: another window, of any program, is behind some of it. holes: where it's under a window of the program that takes something away from it, in its own logical pixels
--
-- Nothing looks while nothing happens: a look follows what the desktop tells (DesktopWindowService's `subscribe_to_window_changes`), and what the program's own windows hear.
local changes = require("object_store.change_tracking")
local faded = require("ui.window_fade")
local stands = require("window.desktop_window_positions")

local M = {}

local max, min = math.max, math.min

--: Rect = { x = Number, y = Number, w = Number, h = Number }
--: Cover = { rects = List(Rect), fade = Number }
local Member = {} --: is_interface(Member)
function Member.covers()
	--: returns(Cover)
end

--: local Hole = faded.FadedArea
--: State = { names = List(String), is_unfocused = Boolean, is_over = Boolean, holes = List(Hole), key = String }
--: Options = { stands = Function({}, { Optional(stands.DesktopWindowService) }), wake = Function({ Function({}, {}), Optional(Number) }, {}), now_ms = Function({}, { Number }) }
--: is_data_type(Options)
--: States = {
--:     join = Function({ String, Member }, {}),
--:     leave = Function({ String, Member }, {}),
--:     focus = Function({ String, Boolean }, {}),
--:     of = Function({ String }, { State }),
--:     look = Function({}, {}),
--:     move = Function({}, {}),
--: }

-- STILL_MS: how long windows haven't moved when a move counts as over. AGAIN_MS: between two looks during a move. UNTOLD_MS: a window that hasn't heard of the keyboard for so long after
-- it opened doesn't have it.
local STILL_MS, AGAIN_MS, UNTOLD_MS = 1000, 33, 500

M.NONE = { names = {}, is_unfocused = false, is_over = false, holes = {}, key = "" } --: is(M.NONE, State)

function M.new(o)
	--: is(o, Options)
	--: returns(States)
	local noted, members, states, focused = changes.create_change_log(), {}, {}, {}
	--: is(members, Map(String, Member)); is(states, Map(String, State)); is(focused, Map(String, Boolean))
	-- is_wanted: another look follows the one under way. until_ms: a move goes on until then; 0: none. last: where all windows were at the last look.
	local is_looking, is_wanted, is_waiting, is_heard, until_ms, last = false, false, false, false, 0, ""

	local function set(tag, is_over, holes)
		--: is(tag, String); is(is_over, Boolean); is(holes, List(Hole))
		--: returns()
		local parts = { focused[tag] == false and "u" or "", is_over and "o" or "" } --: is(parts, List(String))
		for _, hole in ipairs(holes) do parts[#parts + 1] = ("%g %g %g %g %g"):format(hole.x, hole.y, hole.width, hole.height, hole.fade_amount) end
		local key, before = table.concat(parts, ";"), states[tag]
		if before and before.key == key or not before and key == ";" then return end
		local names = {} --: is(names, List(String))
		if focused[tag] == false then names[#names + 1] = "unfocused" end
		if is_over then names[#names + 1] = "over_window" end
		states[tag] = { names = names, is_unfocused = focused[tag] == false, is_over = is_over, holes = holes, key = key }
		noted:record_change(tag)
	end

	-- Takes the states from where the windows are, and returns that as a text.
	local function apply(standing)
		--: is(standing, Optional(stands.DesktopSnapshot))
		--: returns(String)
		local windows, places, overs, holes = standing and standing.windows or {}, {}, {}, {}
		--: is(places, List(String)); is(overs, Set(String)); is(holes, Map(String, List(Hole)))
		for i, win in ipairs(windows) do
			places[i] = ("%g %g %g %g"):format(win.x, win.y, win.width, win.height)
			local tag = win.tag
			local member = tag and members[tag]
			if tag and member then
				local cover = nil --: is(cover, Optional(Cover))
				for j = 1, i - 1 do
					local under = windows[j]
					if under and win.x < under.x + under.width and under.x < win.x + win.width and win.y < under.y + under.height and under.y < win.y + win.height then
						overs[tag] = true
						local below = under.tag
						if below and members[below] then
							cover = cover or member.covers()
							for _, rect in ipairs(cover.fade > 0 and cover.rects or {}) do
								local x0, y0 = max(win.x + max(0, rect.x), under.x), max(win.y + max(0, rect.y), under.y)
								local x1, y1 = min(win.x + min(win.width, rect.x + rect.w), under.x + under.width), min(win.y + min(win.height, rect.y + rect.h), under.y + under.height)
								local list = holes[below] or {}
								local hole = { x = x0 - under.x, y = y0 - under.y, width = x1 - x0, height = y1 - y0, fade_amount = cover.fade } --: is(hole, Hole)
								if x0 < x1 and y0 < y1 then list[#list + 1] = hole end
								holes[below] = list
							end
						end
					end
				end
			end
		end
		for tag in pairs(members) do set(tag, overs[tag] == true, holes[tag] or {}) end
		return table.concat(places, ";")
	end

	local look = function() end --: is(look, Function({}, {}))
	look = function()
		if next(members) == nil then return end
		if is_looking then
			is_wanted = true
			return
		end
		local desk = o.stands()
		if not desk then return end
		local hear = desk.subscribe_to_window_changes
		if hear and not is_heard then
			is_heard = true
			-- What the desktop tells may be the beginning of a move, which it doesn't tell: a window that gets the keyboard by a press is often dragged then.
			hear(function()
				until_ms = o.now_ms() + STILL_MS
				look()
			end)
		end
		is_looking = true
		desk.read_desktop_snapshot(function(standing)
			is_looking = false
			local now, places = o.now_ms(), apply(standing)
			if places ~= last then
				last = places
				if until_ms > 0 then until_ms = now + STILL_MS end
			end
			if is_wanted then
				is_wanted = false
				return look()
			end
			if now >= until_ms then
				until_ms = 0
			elseif not is_waiting then
				is_waiting = true
				o.wake(function()
					is_waiting = false
					look()
				end, now + AGAIN_MS)
			end
		end)
	end

	local function focus(tag, is_focused)
		--: is(tag, String); is(is_focused, Boolean)
		--: returns()
		if focused[tag] == is_focused then return end
		focused[tag] = is_focused
		-- What a window shows may join after the window has heard of the keyboard.
		if not members[tag] then return end
		local before = states[tag]
		set(tag, before ~= nil and before.is_over, before and before.holes or {})
		look()
	end

	return { join = function(tag, member)
		if members[tag] == member then return end
		members[tag] = member
		o.wake(function() if members[tag] == member and focused[tag] == nil then focus(tag, false) end end, o.now_ms() + UNTOLD_MS)
		look()
	end, leave = function(tag, member)
		if members[tag] ~= member then return end
		members[tag], states[tag] = nil, nil
		noted:record_change(tag)
		look()
	end, focus = focus, of = function(tag)
		noted:record_read(tag)
		return states[tag] or M.NONE
	end, look = look, move = function()
		until_ms = o.now_ms() + STILL_MS
		look()
	end }
end

return M
