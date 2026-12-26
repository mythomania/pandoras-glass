-- What happens to the windows of this program, told to whom it concerns, and the screens they are on.
--
--   desk(c, memory, turns, log) -> desk
--   desk.own(number, heard): heard gets what has that number from now on, by win_window_number; 0: what concerns no window alone. nil: nobody does
--   desk.screens() -> list of Screens, the first one of Windows first
--   desk.screen_at(x, y) -> the one that this is on, or the closest
local memories = require("bind.memory")
local popups = require("window.popup")
local turns_of = require("windows.turns")
local texts_of = require("windows.texts")
local win = require("c.win")

--: local Rect = popups.Rect
-- kind and numbers: as win.h has them for win_next_event; shift and so on: what was held then
--: Event = { kind = Number, time = Number, shift = Boolean, ctrl = Boolean, alt = Boolean, super = Boolean, numbers = List(Number), text = String }
--: Heard = Function({ Event }, {})
-- about: which monitor it is; "": nobody knows. free: without what bars keep for themselves
--: Screen = { name = String, about = String, all = Rect, free = Rect, scale = Number }
--: Desk = { own = Function({ Number, Optional(Heard) }, {}), screens = Function({}, { List(Screen) }), screen_at = Function({ Number, Number }, { Optional(Screen) }) }

return function(c, memory, turns, log)
	--: is(c, win.Library)
	--: is(memory, memories.Memory)
	--: is(turns, turns_of.M)
	--: is(log, Function({ String }, {}))
	local take = texts_of(c, memory).take
	local heard, is_watching = {}, false
	--: is(heard, Map(Number, Heard))
	local numbers, room = memory.Doubles(c.WIN_EVENT), memory.Bytes(4096)

	local function next_event()
		local length = c.win_next_event(numbers, room) - 1
		if length > room:size() then
			room = memory.Bytes(length)
			length = c.win_next_event(numbers, room) - 1
		end
		if length < 0 then return nil, 0 end
		local held, own = numbers:get(3), {}
		for index = 4, c.WIN_EVENT - 1 do own[#own + 1] = numbers:get(index) end
		local event = { kind = numbers:get(0), time = numbers:get(2), shift = held % 2 >= 1, ctrl = held % 4 >= 2, alt = held % 8 >= 4, super = held >= 8, numbers = own,
			text = room:text(0, length) }
		--: is(event, Event)
		return event, numbers:get(1)
	end
	--: is_function(next_event, {}, { Optional(Event), Number })

	local function serve()
		while true do
			local event, number = next_event()
			if not event then return end
			local one = heard[number]
			-- What fails for one window mustn't take the input of all.
			if one then
				local ok, err = attempt(function()
					one(event)
					return true
				end)
				if not ok then log(err or "a window's event failed") end
			end
		end
	end

	local function screens()
		local list, about, index = {}, memory.Doubles(c.WIN_SCREEN), 0
		--: is(list, List(Screen))
		while true do
			local called = take(function(into)
				local length = c.win_screen(index, about, into)
				return length > 0 and length or nil, nil
			end)
			if not called then return list end
			local name, about_it = called:match("^([^\n]*)\n?(.*)$")
			local function rect(at) return { x = about:get(at), y = about:get(at + 1), w = about:get(at + 2), h = about:get(at + 3) } end
			--: is_function(rect, { Number }, { Rect })
			local one = { name = name or called, about = about_it or "", all = rect(0), free = rect(4), scale = about:get(8) }
			--: is(one, Screen)
			table.insert(list, about:get(9) == 1 and 1 or #list + 1, one)
			index = index + 1
		end
	end
	--: is_function(screens, {}, { List(Screen) })

	local desk = { own = function(number, one)
		--: is(number, Number); is(one, Optional(Heard))
		heard[number] = one
		if not is_watching then
			is_watching = true
			turns.watch(function() return c.win_has_event() ~= 0 end, serve)
		end
	end, screens = screens, screen_at = function(x, y)
		--: is(x, Number); is(y, Number)
		local best, least = nil, math.huge
		--: is(best, Optional(Screen))
		for _, one in ipairs(screens()) do
			local r = one.all
			local dx, dy = math.max(r.x - x, 0, x - r.x - r.w + 1), math.max(r.y - y, 0, y - r.y - r.h + 1)
			local far = dx * dx + dy * dy
			if far < least then best, least = one, far end
		end
		return best
	end }
	--: is(desk, Desk)
	return desk
end
