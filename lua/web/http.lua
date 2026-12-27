-- Requests as a browser sends them (RFC 9112), and answers. Only what a page and its files need: one request for each
-- connection, no bodies in chunks. What could be understood in two ways is refused, as something else may stand in front.
--
--   http.read(text, most_of) -> request, or nil: more has to come. An error: this isn't one, or it's too long. rest: what came after it.
--     most_of(request) -> how many bytes its body may have. If that is more than usual, there is a second result: how many of them are still to come
--     request: { method, path (without what is after "?"), query (that), headers (names in small letters), body, rest }
--   http.answer(status, headers, body, without_body) -> text; headers: a list of { name, value }
--   http.head(status, headers, size) -> the text before a body that comes in parts. size: how many bytes that has; nil: nobody knows yet, so each part is written with http.chunk, and http.LAST_CHUNK ends it
--   http.range(request, size, tag) -> the first byte that is wanted, and the one after the last, counted from 0; nil: all of it; nil and true: nothing of it is there (416).
--     tag: that of what is there now, without which only a part of something else may be asked for (If-Range)
--   http.takes(request, encoding) -> whether the answer may be packed that way
--   http.cookies(request, name) -> all values of that name, as a stranger can add some
local M = {}

-- For all of a request (bytes).
local MOST = 16384
M.MOST = MOST

--: Header = { String, String }
--: Request = { method = String, path = String, query = String, headers = Map(String, String), body = String, rest = String }

local WORDS = { [101] = "Switching Protocols", [200] = "OK", [202] = "Accepted", [204] = "No Content", [206] = "Partial Content", [304] = "Not Modified", [400] = "Bad Request", [403] = "Forbidden", [404] = "Not Found",
	[405] = "Method Not Allowed", [409] = "Conflict", [416] = "Range Not Satisfiable", [421] = "Misdirected Request", [422] = "Unprocessable Content", [502] = "Bad Gateway", [503] = "Service Unavailable" }
--: is(WORDS, Map(Number, String))

function M.read(text, most_of)
	--: is(text, String)
	--: is(most_of, Optional(Function({ Request }, { Number })))
	local stop = text:find("\r\n\r\n", 1, true)
	if not stop then
		if #text > MOST then error("a request that is too long", 0) end
		return nil
	end
	if stop > MOST then error("a request that is too long", 0) end
	local head = text:sub(1, stop + 1)
	local method, target, after = head:match("^(%u+) (/[!-~]*) HTTP/1%.1\r\n()")
	if not method or not target or not after then error("not a request", 0) end
	local headers, at = {}, after
	--: is(headers, Map(String, String))
	while at <= #head do
		local name, value, next_line = head:match("^([%w!#$%%&'*+.^_`|~-]+):[ \t]*([^%z\1-\8\10-\31\127]*)\r\n()", at)
		if not name or not value or not next_line then error("not a header", 0) end
		name, value = name:lower(), (value:gsub("[ \t]+$", ""))
		local before = headers[name]
		if before and name ~= "cookie" and (name == "host" or name == "content-length" or name == "origin") then error("a header twice", 0) end
		headers[name] = before and before .. (name == "cookie" and "; " or ", ") .. value or value
		at = next_line
	end
	if headers["transfer-encoding"] then error("a body in chunks", 0) end
	local length = 0
	local said = headers["content-length"]
	if said then length = said:find("^%d%d?%d?%d?%d?%d?%d?%d?$") and tonumber(said) or error("not a length", 0) end
	local missing = stop + 3 + length - #text
	local request = { method = method, path = target:match("^[^?]*") or "/", query = target:match("%?(.*)$") or "", headers = headers, body = text:sub(stop + 4, stop + 3 + length),
		rest = text:sub(stop + 4 + length) } --: is(request, Request)
	if stop + 3 + length > MOST then
		if not most_of or length > most_of(request) then error("a request that is too long", 0) end
		return request, math.max(0, missing)
	end
	if missing > 0 then return nil end
	return request, 0
end
--: is_function(M.read, { String, Optional(Function({ Request }, { Number })) }, { Optional(Request), Optional(Number) })

local function head(status, headers, last)
	--: is(status, Number)
	--: is(headers, List(Header))
	--: is(last, String)
	local out = { ("HTTP/1.1 %d %s\r\n"):format(status, WORDS[status] or "") }
	--: is(out, List(String))
	for _, header in ipairs(headers) do
		if header[2]:find("[%z\1-\31\127]") then error("not a header's value", 0) end
		out[#out + 1] = header[1] .. ": " .. header[2] .. "\r\n"
	end
	out[#out + 1] = last .. "\r\n"
	return table.concat(out)
end
--: is_function(head, { Number, List(Header), String }, { String })

function M.answer(status, headers, body, without_body)
	--: is(status, Number)
	--: is(headers, List(Header))
	--: is(body, String)
	--: is(without_body, Optional(Boolean))
	local last = ("Content-Length: %d\r\nConnection: close\r\n"):format(#body)
	-- "No Content" doesn't say how long it is, and a 304 only of what the browser has already (RFC 9110, section 8.6).
	if status == 204 or status == 304 then last = "Connection: close\r\n" elseif status == 101 then last = "" end
	return head(status, headers, last) .. (without_body and "" or body)
end

function M.head(status, headers, size)
	--: is(status, Number); is(headers, List(Header)); is(size, Optional(Number))
	return head(status, headers, (size and ("Content-Length: %.0f"):format(size) or "Transfer-Encoding: chunked") .. "\r\nConnection: close\r\n")
end
--: is_function(M.head, { Number, List(Header), Optional(Number) }, { String })

M.LAST_CHUNK = "0\r\n\r\n"
-- One without anything in it would end the body.
function M.chunk(bytes)
	--: is(bytes, String)
	return bytes == "" and "" or ("%x\r\n"):format(#bytes) .. bytes .. "\r\n"
end
--: is_function(M.chunk, { String }, { String })

function M.range(request, size, tag)
	--: is(request, Request); is(size, Number); is(tag, Optional(String))
	local said, only_if = request.headers.range, request.headers["if-range"]
	if not said or only_if and only_if ~= tag then return nil end
	-- Several at once may be answered with all of it (RFC 9110, section 14.2).
	local from, to = said:match("^bytes=(%d*)%-(%d*)$")
	if not from or not to or #from > 15 or #to > 15 then return nil end
	local first, last = tonumber(from), tonumber(to)
	if not first then
		if not last then return nil end
		-- So many at the end.
		if last == 0 or size == 0 then return nil, true end
		return math.max(0, size - last), size
	end
	if last and last < first then return nil end
	if first >= size then return nil, true end
	return first, last and math.min(size, last + 1) or size
end
--: is_function(M.range, { Request, Number, Optional(String) }, { Optional(Number), Optional(OneOf(Number, Boolean)) })

function M.takes(request, encoding)
	--: is(request, Request)
	--: is(encoding, String)
	for part in (request.headers["accept-encoding"] or ""):lower():gmatch("[^,]+") do
		if part:match("^%s*([^;%s]*)") == encoding then return (tonumber(part:match(";%s*q=([%d.]*)") or "1") or 0) > 0 end
	end
	return false
end
--: is_function(M.takes, { Request, String }, { Boolean })

function M.cookies(request, name)
	--: is(request, Request)
	--: is(name, String)
	local values = {}
	--: is(values, List(String))
	for part in (request.headers.cookie or ""):gmatch("[^;]+") do
		local key, value = part:match("^ *([^= ]+)=([^ ]*) *$")
		if key == name and value then values[#values + 1] = value end
	end
	return values
end
--: is_function(M.cookies, { Request, String }, { List(String) })

return M
