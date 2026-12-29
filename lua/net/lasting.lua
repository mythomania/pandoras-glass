-- Messages (things.messages) over a way that is opened when something is wanted, and again whenever it breaks while something still is.
--
--   lasting(tools, reach, uses, gone) -> a LastingWay. gone: how it's said that the other side has just closed it
--   LastingUses: needs_way(): whether anybody does now
--     heard_framed(message): an error means that it can't be understood, and breaks the way
--     way_broke(why): or there was none. It isn't open by then
--   LastingWay: open_way(): unless it's open already or nobody needs it
--     send_framed(framed): nothing happens when it isn't open. way_is_good(): the other side is the right one, so the next try after a break comes soon again
--     close_way(): for good. Nothing is told after it
local messages = require("things.messages")
local results = require("results")
local streams = require("net.streams")

--: LastingUses = { needs_way = Function({}, { Boolean }), heard_framed = Function({ String }, {}), way_broke = Function({ String }, {}) }
--: LastingWay = { open_way = Function({}, {}), is_way_open = Function({}, { Boolean }), send_framed = Function({ String }, {}), way_is_good = Function({}, {}), close_way = Function({}, {}) }

-- Until the next try (ms), twice as long each time.
local FIRST_MS, LONGEST_MS = 50, 5000

return function(tools, reach, uses, gone)
	--: is(tools, results.Tools); is(reach, streams.Reach); is(uses, LastingUses); is(gone, String)
	local link, cancel, is_opening, is_closed, pause = nil, nil, false, false, FIRST_MS
	--: is(link, Optional(streams.Link)); is(cancel, Optional(Function({}, {}))); is(is_opening, Boolean); is(is_closed, Boolean)
	local open

	local function broke(why)
		--: is(why, String)
		if link then link:close() end
		link, is_opening = nil, false
		if is_closed then return end
		uses.way_broke(why)
		if is_closed or not uses.needs_way() then return end
		tools.wake(open, tools.now_ms() + pause)
		pause = math.min(LONGEST_MS, pause * 2)
	end

	function open()
		if link or is_opening or is_closed or not uses.needs_way() then return end
		is_opening = true
		cancel = reach.open(function(stream, why)
			cancel = nil
			if not stream then return broke(why or "nobody is there") end
			is_opening = false
			local read = messages.reader()
			local own = nil --: is(own, Optional(streams.Link))
			own = streams.link(stream, { got = function(data)
				for _, message in ipairs(read(data)) do
					if link ~= own then return end
					local ok, trouble = attempt(function()
						uses.heard_framed(message)
						return true
					end)
					if not ok then return broke(trouble or "what came isn't understood") end
				end
			end, ended = function(ended_why) if link == own then broke(ended_why == "closed" and gone or ended_why) end end, sent = nil })
			link = own
		end)
	end
	--: is_function(open, {}, {})

	local way = { open_way = open, is_way_open = function() return link ~= nil end, send_framed = function(framed)
		local own = link
		if own then own:send(framed) end
	end, way_is_good = function() pause = FIRST_MS end, close_way = function()
		is_closed = true
		if cancel then cancel() end
		if link then link:close() end
		link = nil
	end }
	--: is(way, LastingWay)
	return way
end
