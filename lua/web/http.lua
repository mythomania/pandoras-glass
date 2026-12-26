-- Requests as a browser sends them (RFC 9112), and answers. Only what a page and its files need: one request for each
-- connection, no bodies in chunks. What could be understood in two ways is refused, as something else may stand in front.
--
--   http.read(text, most_of) -> request, or nil: more has to come. An error: this isn't one, or it's too long. rest: what came after it.
--     most_of(request) -> how many bytes its body may have. If that is more than usual, there is a second result: how many of them are still to come
--     request: { method, path (without what is after "?"), query (that), headers (names in small letters), body, rest }
--   http.answer(status, headers, body, without_body) -> text; headers: a list of { name, value }
--   http.decoded(text) -> a part of an address, without its percent signs
--   http.takes(request, encoding) -> whether the answer may be packed that way
--   http.cookies(request, name) -> all values of that name, as a stranger can add some
local M = {}

-- For all of a request (bytes).
local MOST = 16384
M.MOST = MOST

--: Header = { String, String }
--: Request = { method = String, path = String, query = String, headers = Map(String, String), body = String, rest = String }

local WORDS = { [101] = "Switching Protocols", [200] = "OK", [202] = "Accepted", [204] = "No Content", [304] = "Not Modified", [400] = "Bad Request", [403] = "Forbidden", [404] = "Not Found",
	[405] = "Method Not Allowed", [409] = "Conflict", [421] = "Misdirected Request", [422] = "Unprocessable Content", [502] = "Bad Gateway", [503] = "Service Unavailable" }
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

function M.answer(status, headers, body, without_body)
	--: is(status, Number)
	--: is(headers, List(Header))
	--: is(body, String)
	--: is(without_body, Optional(Boolean))
	local out = { ("HTTP/1.1 %d %s\r\n"):format(status, WORDS[status] or "") }
	--: is(out, List(String))
	for _, header in ipairs(headers) do
		if header[2]:find("[%z\1-\31\127]") then error("not a header's value", 0) end
		out[#out + 1] = header[1] .. ": " .. header[2] .. "\r\n"
	end
	-- "No Content" doesn't say how long it is, and a 304 only of what the browser has already (RFC 9110, section 8.6).
	if status == 204 or status == 304 then out[#out + 1] = "Connection: close\r\n"
	elseif status ~= 101 then out[#out + 1] = ("Content-Length: %d\r\nConnection: close\r\n"):format(#body) end
	return table.concat(out) .. "\r\n" .. (without_body and "" or body)
end

function M.decoded(text)
	--: is(text, String)
	return (text:gsub("%%(%x%x)", function(digits)
		--: is(digits, String)
		return string.char(tonumber(digits, 16) or 0)
	end))
end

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
