-- A world of its own for the tests of net: its time only goes on when nothing is left to do, and a place in it is a function.
--
--   new(tools) -> { tools, reach, run, now }. tools: of a world whose time is the real one; then run and now aren't for it
--     tools: as linux.network has them, without what unpacks
--     reach(serve) -> a Reach (net.streams). serve(received, send, leave, times): called when it's opened with "", and then with all that has come and wasn't
--       taken yet; it returns what is left of that. send(text); leave(why): it ends the connection, "closed" if why is nil. times: which opening this is.
--       If serve is a text, it can't be reached, and that is why
--     run(is_done): until that is true. An error if nothing would ever happen again
local M = {}

function M.new(real)
	local now, waiting, turn = 0, {}, 0
	local function wake(f, time)
		if time then turn = turn + 1 end
		waiting[f] = time and { time = time, turn = turn } or nil
	end
	local tools = { now_ms = function() return now end, now_unix_seconds = function() return 1767225600 + now / 1000 end, schedule = wake, decoder = function() error("nothing is packed here") end }
	if real then tools, wake = real, real.schedule end
	local function run(is_done)
		while not is_done() do
			local first, at
			for f, one in pairs(waiting) do
				if not at or one.time < at.time or one.time == at.time and one.turn < at.turn then first, at = f, one end
			end
			if not first then error("nothing happens any more", 2) end
			now, waiting[first] = math.max(now, at.time), nil
			first()
		end
	end
	local times = 0
	local function reach(serve)
		return { name = "stand-in", open = function(done)
			local is_over = false
			wake(function()
				if is_over then return end
				if type(serve) == "string" then return done(nil, serve) end
				times = times + 1
				local own_times, received, coming, ending, handler = times, "", "", nil, nil
				local function tell() if handler then wake(function() if handler then handler() end end, tools.now_ms()) end end
				local function send(text) coming = coming .. text tell() end
				local function leave(why) ending = why or "closed" tell() end
				received = serve("", send, leave, own_times) or ""
				done({ read = function(_, most)
					if coming == "" then
						if ending then return nil, ending end
						return ""
					end
					local piece = coming:sub(1, most)
					coming = coming:sub(most + 1)
					if coming ~= "" or ending then tell() end
					return piece
				end, write = function(_, data)
					if ending then return nil, ending end
					received = serve(received .. data, send, leave, own_times) or ""
					return #data
				end, watch = function(_, own, mode)
					handler = own
					if own and (coming ~= "" or ending or mode ~= "read") then tell() end
				end, close = function() handler, ending = nil, "closed" end })
			end, tools.now_ms())
			return function() is_over = true end
		end }
	end
	return { tools = tools, reach = reach, run = run, now = function() return now end }
end

-- A serve for `reach` that answers each request with what answer(method, target, body, headers, times) returns, or leaves if that's nil.
function M.http(answer)
	return function(received, send, leave, times)
		while true do
			local head, stop = received:match("^(.-)\r\n\r\n()")
			if not head then return received end
			local length = tonumber(head:lower():match("\r\ncontent%-length: *(%d+)") or 0)
			if #received - stop + 1 < length then return received end
			local method, target = head:match("^(%S+) (%S+)")
			local text = answer(method, target, received:sub(stop, stop + length - 1), head, times)
			received = received:sub(stop + length)
			if not text then return leave() end
			send(text)
		end
	end
end
function M.answer(status, media, body, more)
	return ("HTTP/1.1 %s\r\nContent-Type: %s\r\nContent-Length: %d\r\n%s\r\n%s"):format(status, media, #body, more or "", body)
end

return M
