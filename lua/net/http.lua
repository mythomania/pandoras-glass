-- Requests over HTTP/1.1 (RFC 9110, 9112), one for each connection, and what comes back, in pieces as it arrives.
--
--   http.ask(tools, reach, request, hearing) -> stop(). It goes on while the program waits for something
--     tools: { now_ms, wake, decoder }: of the system; decoder: inflate's, for answers that come packed anyway
--     reach: a net.streams' Reach. Redirections aren't followed, as they can lead to where nobody allowed anything: they are answers
--     request: { method, target, headers, body, silent_ms }. target: begins with "/". headers: a list of { name, value }. Host, Content-Length
--       and Connection are added. silent_ms: how long nothing may happen before it's given up; nil: SILENT_MS
--   Hearing: head(Head): once, unless it fails before. body(piece): as it comes. sent(done, all): bytes of the body.
--     ended(Ending): once, always, but not after stop()
--   Head: { status, reason, headers }: headers by their names in small letters; one that comes twice is joined with ", "
--   Ending.is: "whole": all has arrived. "unreachable": nothing was sent, or not all of what is needed. "cut": it may have
--     arrived, but the answer didn't or not all of it. "odd": the answer isn't HTTP
--   http.escape(text, keep) -> with everything but letters, digits, "-._~" and what's in keep as %XX
--   http.links(value) -> what a Link header has, by relation: { next = "/items?page=2" } (RFC 8288)
--   http.seconds(date) -> since 1970, of a date as headers have it ("Sat, 03 Jan 2026 10:00:00 GMT"), or nil
--   http.after_ms(headers, unix_time) -> what Retry-After says, or nil
local streams = require("net.streams")

local M = {}

--: Header = { String, String }
--: Request = { method = String, target = String, headers = List(Header), body = String, silent_ms = Optional(Number) }
--: Head = { status = Number, reason = String, headers = Map(String, String) }
--: Ending = { is = OneOf("whole", "unreachable", "cut", "odd"), why = String }
--: Hearing = { head = Function({ Head }, {}), body = Function({ String }, {}), ended = Function({ Ending }, {}), sent = Optional(Function({ Number, Optional(Number) }, {})) }
--: Decoder = { push = Method({ String, Function({ String }, {}) }, { Optional(Boolean), Optional(String) }), finish = Method({}, { Optional(Boolean), Optional(String) }) }
--: Tools = { now_ms = Function({}, { Number }), wake = Function({ Function({}, {}), Optional(Number) }, {}), decoder = Function({}, { Decoder }) }

local SILENT_MS = 60000
M.SILENT_MS = SILENT_MS
-- Of a head, and of a line in a body in chunks (bytes).
local MOST_HEAD, MOST_LINE = 262144, 4096

function M.escape(text, keep)
	--: is(text, String)
	--: is(keep, Optional(String))
	local kept = keep or ""
	return (text:gsub("[^%w%-%._~]", function(one)
		--: is(one, String)
		if kept:find(one, 1, true) then return one end
		return ("%%%02X"):format(one:byte() or 0)
	end))
end
--: is_function(M.escape, { String, Optional(String) }, { String })

function M.unescape(text)
	--: is(text, String)
	return (text:gsub("%%(%x%x)", function(digits)
		--: is(digits, String)
		return string.char(tonumber(digits, 16) or 0)
	end))
end
--: is_function(M.unescape, { String }, { String })

function M.links(value)
	--: is(value, String)
	local found = {}
	--: is(found, Map(String, String))
	for target, rest in value:gmatch("<([^>]*)>([^<]*)") do
		local relations = rest:match('[Rr][Ee][Ll]%s*=%s*"([^"]*)"') or rest:match("[Rr][Ee][Ll]%s*=%s*([^%s;,]+)") or ""
		for relation in relations:gmatch("%S+") do
			if not found[relation] then found[relation] = target end
		end
	end
	return found
end
--: is_function(M.links, { String }, { Map(String, String) })

local MONTHS = { Jan = 1, Feb = 2, Mar = 3, Apr = 4, May = 5, Jun = 6, Jul = 7, Aug = 8, Sep = 9, Oct = 10, Nov = 11, Dec = 12 }
--: is(MONTHS, Map(String, Number))

-- Seconds since 1970 of a day of the Gregorian calendar.
function M.days(year, month, day)
	if month <= 2 then year = year - 1 month = month + 12 end
	return math.floor(365.25 * year) - math.floor(year / 100) + math.floor(year / 400) + math.floor(30.6001 * (month + 1)) + day - 719591
end

function M.seconds(date)
	--: is(date, String)
	local day, month, year, hour, minute, second = date:match("(%d%d) (%a%a%a) (%d%d%d%d) (%d%d):(%d%d):(%d%d) GMT")
	if not day or not month or not year or not hour or not minute or not second then return nil end
	local days = M.days(tonumber(year) or 1970, MONTHS[month] or 1, tonumber(day) or 1)
	return days * 86400 + (tonumber(hour) or 0) * 3600 + (tonumber(minute) or 0) * 60 + (tonumber(second) or 0)
end
--: is_function(M.seconds, { String }, { Optional(Number) })

function M.after_ms(headers, unix_time)
	--: is(headers, Map(String, String))
	--: is(unix_time, Number)
	local said = headers["retry-after"]
	if not said then return nil end
	if said:find("^%d+$") then return (tonumber(said) or 0) * 1000 end
	local at = M.seconds(said)
	return at and math.max(0, at - unix_time) * 1000
end
--: is_function(M.after_ms, { Map(String, String), Number }, { Optional(Number) })

-- The head that text begins with, and where the body begins; nil: more has to come. An error: it isn't one.
local function read_head(text)
	--: is(text, String)
	local _, stop = text:find("\r?\n\r?\n")
	if not stop then
		if #text > MOST_HEAD then error("a head without an end", 0) end
		return nil, 0
	end
	local status, reason, after = text:match("^HTTP/1%.%d (%d%d%d) ?([^\r\n]*)\r?\n()")
	if not status or not reason or not after then error("it isn't HTTP/1: " .. text:sub(1, 40):gsub("[^ -~]", "?"), 0) end
	local headers = {}
	--: is(headers, Map(String, String))
	for line in text:sub(after, stop):gmatch("([^\r\n]+)") do
		--: is(line, String)
		local name, value = line:match("^([^%s:]+)%s*:%s*(.-)%s*$")
		if name and value then
			name = name:lower()
			local before = headers[name]
			headers[name] = before and before .. ", " .. value or value
		end
	end
	return { status = tonumber(status) or 0, reason = reason, headers = headers }, stop + 1
end
--: is_function(read_head, { String }, { Optional(Head), Number })

-- Takes a body in chunks apart. push(data) -> whether it's done; emit gets the pieces. An error: it isn't one.
local function chunks(emit)
	--: is(emit, Function({ String }, {}))
	local input, left, step = "", 0, "size"
	return function(data)
		--: is(data, String)
		input = input .. data
		while true do
			if step == "data" then
				local piece = input:sub(1, left)
				if #piece > 0 then emit(piece) end
				input, left = input:sub(#piece + 1), left - #piece
				if left > 0 then return false end
				step = "after"
			end
			local line, at = input:match("^([^\r\n]*)\r?\n()")
			if not line or not at then
				if #input > MOST_LINE then error("a chunk without a length", 0) end
				return false
			end
			input = input:sub(at)
			if step == "size" then
				left = tonumber(line:match("^%x+") or "", 16) or error("a chunk without a length", 0)
				step = left == 0 and "trailer" or "data"
			elseif step == "after" then
				step = "size"
			elseif line == "" then
				return true
			end
		end
	end
end
--: is_function(chunks, { Function({ String }, {}) }, { Function({ String }, { Boolean }) })

function M.ask(tools, reach, request, hearing)
	--: is(tools, Tools)
	--: is(reach, streams.Reach)
	--: is(request, Request)
	--: is(hearing, Hearing)
	local link, is_over, is_sent = nil, false, false
	--: is(link, Optional(streams.Link))
	local silent_ms = request.silent_ms or SILENT_MS
	local cancel = function() end
	local on_silence

	local function finish(kind, why)
		--: is(kind, OneOf("whole", "unreachable", "cut", "odd"))
		--: is(why, String)
		if is_over then return end
		is_over = true
		tools.wake(on_silence, nil)
		if link then link:close() end
		hearing.ended({ is = kind, why = why })
	end
	function on_silence()
		if not link then cancel() end
		finish(is_sent and "cut" or "unreachable", "nothing happened for " .. silent_ms / 1000 .. " s")
	end
	local function alive() tools.wake(on_silence, tools.now_ms() + silent_ms) end

	local head_text, head, left, push = "", nil, nil, nil
	--: is(head, Optional(Head))
	--: is(left, Optional(Number))
	--: is(push, Optional(Function({ String }, { Boolean })))
	local unpacked = nil
	--: is(unpacked, Optional(Decoder))

	local function piece(data)
		--: is(data, String)
		if is_over or data == "" then return end
		if not unpacked then return hearing.body(data) end
		local ok, why = unpacked:push(data, function(part)
			if not is_over then hearing.body(part) end
		end)
		if not ok then error(why or "it can't be unpacked", 0) end
	end
	local function whole()
		if unpacked then
			local ok, why = unpacked:finish()
			if not ok then return finish("cut", why or "") end
		end
		finish("whole", "")
	end
	local function take_body(data)
		--: is(data, String)
		if push then
			if push(data) then whole() end
		elseif left then
			local due = left
			local own = data:sub(1, due)
			local still = due - #own
			left = still
			piece(own)
			if still == 0 then whole() end
		else
			piece(data)
		end
	end
	local function take_head()
		while not head and not is_over do
			local own, body_at = read_head(head_text)
			if not own then return end
			head_text = head_text:sub(body_at)
			-- 1xx come before the real one (RFC 9110, section 15.2).
			if own.status >= 200 then
				head = own
				local headers = own.headers
				local packing = (headers["content-encoding"] or "identity"):lower()
				if packing == "gzip" or packing == "x-gzip" or packing == "deflate" then unpacked = tools.decoder()
				elseif packing ~= "identity" then error("packed as " .. packing, 0) end
				-- RFC 9112, section 6.3.
				if request.method == "HEAD" or own.status == 204 or own.status == 304 then left = 0 unpacked = nil
				elseif (headers["transfer-encoding"] or ""):lower():find("chunked", 1, true) then push = chunks(piece)
				else left = tonumber(headers["content-length"]) end
				hearing.head(own)
				if is_over then return end
				local rest = head_text
				head_text = ""
				if left == 0 then return whole() end
				if rest ~= "" then take_body(rest) end
			end
		end
	end

	cancel = reach.open(function(stream, why)
		if is_over then return end
		if not stream then return finish("unreachable", why or "") end
		local parts = { request.method .. " " .. request.target .. " HTTP/1.1\r\nHost: " .. reach.name:gsub(":80$", ""):gsub(":443$", "") .. "\r\n" }
		--: is(parts, List(String))
		for _, header in ipairs(request.headers) do
			if header[1]:find("[^%w!#$%%&'*+.^_`|~-]") or header[2]:find("[%z\r\n]") then return finish("unreachable", "not a header: " .. header[1]) end
			parts[#parts + 1] = header[1] .. ": " .. header[2] .. "\r\n"
		end
		if request.body ~= "" or request.method == "POST" or request.method == "PUT" or request.method == "PATCH" then
			parts[#parts + 1] = "Content-Length: " .. #request.body .. "\r\n"
		end
		parts[#parts + 1] = "Connection: close\r\n\r\n"
		local start = table.concat(parts)
		local sent = 0
		local own_link = streams.link(stream, {
			got = function(data)
				if is_over then return end
				alive()
				local ok, trouble = attempt(function()
					if head then take_body(data) else head_text = head_text .. data take_head() end
					return true
				end)
				-- One after the end isn't about the answer, but of whoever heard it.
				if not ok and is_over then error(trouble or "", 0) end
				if not ok then finish("odd", trouble or "") end
			end,
			ended = function(reason)
				if is_over then return end
				-- Without a length, the end is that of the connection.
				if head and not left and not push and reason == "closed" then return whole() end
				finish(is_sent and "cut" or "unreachable", reason == "closed" and "the connection ended early" or reason)
			end,
			sent = function(count)
				alive()
				sent = sent + count
				-- With the first byte of a body, something can already happen.
				if sent >= #start then is_sent = true end
				local told = hearing.sent
				if told and request.body ~= "" then told(math.max(0, sent - #start), #request.body) end
			end,
		})
		link = own_link
		own_link:send(start)
		own_link:send(request.body)
	end)
	alive()
	return function()
		if is_over then return is_sent end
		is_over = true
		tools.wake(on_silence, nil)
		if link then link:close() else cancel() end
		return is_sent
	end
end
--: is_function(M.ask, { Tools, streams.Reach, Request, Hearing }, { Function({}, { Boolean }) })

return M
