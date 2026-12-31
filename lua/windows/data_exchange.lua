-- The clipboard, and what is dragged, on Windows: window.data_exchange' Offered and Given. Windows has no selection that middle click pastes, so "primary" is nothing here.
--
--   passing(c, memory, log) -> passing: one for all windows of the program, which hears what the desk has for no window (heard)
--   passing.offer(which, offered)
--   passing.given(which, later) -> Given or nil. later(fn): runs fn from within the poll of the window that wants it
--   passing.over(event, later) -> what, Given: of a WIN_DRAGGED_OVER; or nil
--   passing.drag(offered, along, ended) -> whether it begins; ended(): the window that goes along can be closed
--   passing.leave(): what is offered stays on the clipboard once the program ends, as far as it can be told at once
local desks = require("windows.window_events")
local formats_of = require("windows.formats")
local memories = require("bind.memory")
local selections = require("window.data_exchange")
local windows = require("window.window")
local win = require("c.win")

--: local Offered = selections.DataSource
--: local Given = selections.DataOffer
--: local Event = desks.Event
--: local Out = formats_of.Out
--: Later = Function({ Function({}, {}) }, {})
--: M = { heard = Function({ Event }, {}), offer = Function({ String, Optional(Offered) }, {}), given = Function({ String, Later }, { Optional(Given) }), over = Function({ Event, Later }, { Optional(windows.DragPhase), Optional(Given) }), drag = Function({ Offered, Optional(win.win_window), Function({ Boolean }, {}) }, { Boolean }), leave = Function({}, {}) }
--: Offer = { offered = Offered, formats = List(Out) }

local WHATS = { [0] = "enter", "move", "leave", "drop" } --: is(WHATS, Map(Number, windows.DragPhase))
local function nothing() end

return function(c, memory, log)
	--: is(c, win.Library)
	--: is(memory, memories.Memory)
	--: is(log, Function({ String }, {}))
	local formats = formats_of(c, memory)
	-- ours: what is on the clipboard from here; dragged: what is dragged from here; over: what is over a window of ours
	local ours, dragged, over, drag_ended = nil, nil, nil, nothing
	--: is(ours, Optional(Offer)); is(dragged, Optional(Offer)); is(over, Optional(Given)); is(drag_ended, Function({ Boolean }, {}))
	local reads = {}
	--: is(reads, Map(Number, Function({ Optional(String) }, {})))

	local function numbers_of(list)
		--: is(list, List(Out))
		--: returns(memories.Doubles)
		local numbers = memory.Doubles(#list)
		for index, one in ipairs(list) do numbers:set(index - 1, one.format) end
		return numbers
	end

	-- give(bytes or nil) is called once, now or later.
	local function make(offer, format, give)
		--: is(offer, Optional(Offer)); is(format, Number); is(give, Function({ Optional(String) }, {}))
		--: returns()
		for _, one in ipairs(offer and offer.formats or {}) do
			if offer and one.format == format then
				local is_over = false
				return offer.offered.provide_data(one.mime, function(bytes)
					if is_over then return end
					is_over = true
					give(bytes and one.to(bytes))
				end)
			end
		end
		give(nil)
	end

	-- Read within this program: with all its types, and as they are.
	local function own_given(offered, later)
		--: is(offered, Offered); is(later, Later)
		--: returns(Given)
		local types = {}
		--: is(types, Map(String, Boolean))
		for _, mime in ipairs(offered.media_types) do types[mime] = true end
		return { media_types = types, read = function(mime, fn)
			if not types[mime] then return later(function() fn(nil) end) end
			offered.provide_data(mime, function(bytes) later(function() fn(bytes) end) end)
		end, set_accepted_type = nothing, finish_reading = nothing }
	end

	local function given_of(numbers, is_dragged, later)
		--: is(numbers, List(Number)); is(is_dragged, Boolean); is(later, Later)
		--: returns(Given)
		local by_type, types = formats.given(numbers), {}
		--: is(types, Map(String, Boolean))
		for mime in pairs(by_type) do types[mime] = true end
		return { media_types = types, read = function(mime, fn)
			local known = by_type[mime]
			local ask = known and c.win_ask(known.format, is_dragged and 1 or 0)
			if not known or not ask then return later(function() fn(nil) end) end
			reads[ask] = function(bytes) later(function() fn(bytes and known.from(bytes)) end) end
		end, set_accepted_type = nothing, finish_reading = nothing }
	end

	local function heard(event)
		--: is(event, Event)
		--: returns()
		local kind, numbers = event.kind, event.numbers
		if kind == c.WIN_ASKED then
			local ask, format, is_dragged = numbers[1], numbers[2], numbers[3] == 1
			if not ask or not format then return end
			make(is_dragged and dragged or not is_dragged and ours or nil, format, function(bytes) c.win_answer(ask, memory.view(bytes or ""), bytes and 1 or 0) end)
		elseif kind == c.WIN_GIVEN then
			local ask, size = numbers[1] or 0, numbers[2] or -1
			local fn = reads[ask]
			reads[ask] = nil
			local bytes = nil
			if size >= 0 then
				local room = memory.Bytes(size)
				local length = c.win_take(ask, room)
				bytes = length and room:text(0, length)
			end
			if fn then fn(bytes) end
		elseif kind == c.WIN_OFFER_GONE then ours = nil
		elseif kind == c.WIN_DRAG_ENDED then
			local offer, ended = dragged, drag_ended
			dragged, drag_ended = nil, nothing
			ended(numbers[1] == 1)
			local tell = offer and offer.offered.on_offer_ended
			if tell then tell(numbers[1] == 1 and "accepted" or "canceled") end
		end
	end

	local passing = {
		heard = heard,
		offer = function(which, offered)
			--: is(which, String); is(offered, Optional(Offered))
			if which ~= "clipboard" or not offered and not ours then return end
			local offer = nil
			--: is(offer, Optional(Offer))
			if offered then offer = { offered = offered, formats = formats.offered(offered.media_types) } end
			local ok = c.win_offer(numbers_of(offer and offer.formats or {}))
			if ok then ours = offer else log("another program holds on to the clipboard") end
		end,
		given = function(which, later)
			--: is(which, String); is(later, Later)
			if which ~= "clipboard" then return nil end
			if ours then return own_given(ours.offered, later) end
			local size = 64
			while true do
				local room = memory.Doubles(size)
				local count = c.win_offered(room)
				if not count or count == 0 then return nil end
				if count <= size then
					local numbers = {}
					--: is(numbers, List(Number))
					for index = 1, count do numbers[index] = room:get(index - 1) end
					return given_of(numbers, false, later)
				end
				size = count
			end
		end,
		over = function(event, later)
			--: is(event, Event); is(later, Later)
			local what = WHATS[event.numbers[3] or 0]
			if what == "enter" then
				local numbers = {}
				--: is(numbers, List(Number))
				for number in event.text:gmatch("%d+") do numbers[#numbers + 1] = tonumber(number) end
				local offer = dragged
				local given = offer and event.numbers[4] == 1 and own_given(offer.offered, later) or given_of(numbers, true, later)
				given.set_accepted_type = function(mime) c.win_drag_take(mime and 1 or 0) end
				given.finish_reading = function() c.win_drag_done() end
				over = given
			end
			local given = over
			if what == "leave" or what == "drop" then over = nil end
			if given and what then return what, given end
			return nil, nil
		end,
		drag = function(offered, along, ended)
			--: is(offered, Offered); is(along, Optional(win.win_window)); is(ended, Function({ Boolean }, {}))
			local offer = { offered = offered, formats = formats.offered(offered.media_types) } --: is(offer, Offer)
			if dragged or #offer.formats == 0 or not c.win_drag(numbers_of(offer.formats), along) then return false end
			dragged, drag_ended = offer, ended
			return true
		end,
		leave = function()
			local offer = ours
			for _, one in ipairs(offer and offer.formats or {}) do
				make(offer, one.format, function(bytes) if bytes then c.win_leave(one.format, memory.view(bytes)) end end)
			end
		end,
	}
	--: is(passing, M)
	return passing
end
