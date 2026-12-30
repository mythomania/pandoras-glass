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
local MAX_REQUEST_BYTES = 16384
M.MAX_REQUEST_BYTES = MAX_REQUEST_BYTES

--: HttpHeader = { String, String }
--: HttpRequest = { method = String, path = String, query = String, headers = Map(String, String), body = String, bytes_after_request = String }

local REASON_PHRASES = { [101] = "Switching Protocols", [200] = "OK", [202] = "Accepted", [204] = "No Content", [206] = "Partial Content", [304] = "Not Modified", [400] = "Bad Request", [403] = "Forbidden", [404] = "Not Found",
	[405] = "Method Not Allowed", [409] = "Conflict", [416] = "Range Not Satisfiable", [421] = "Misdirected Request", [422] = "Unprocessable Content", [502] = "Bad Gateway", [503] = "Service Unavailable" }
--: is(REASON_PHRASES, Map(Number, String))

function M.parse_request(text, get_max_body_bytes)
	--: is(text, String)
	--: is(get_max_body_bytes, Optional(Function({ HttpRequest }, { Number })))
	--: returns(Optional(HttpRequest), Optional(Number))
	local header_end_position = text:find("\r\n\r\n", 1, true)
	if not header_end_position then
		if #text > MAX_REQUEST_BYTES then error("a request that is too long", 0) end
		return nil
	end
	if header_end_position > MAX_REQUEST_BYTES then error("a request that is too long", 0) end
	local header_text = text:sub(1, header_end_position + 1)
	local method, target, headers_position = header_text:match("^(%u+) (/[!-~]*) HTTP/1%.1\r\n()")
	if not method or not target or not headers_position then error("not a request", 0) end
	local headers, position = {}, headers_position
	--: is(headers, Map(String, String))
	while position <= #header_text do
		local name, value, next_position = header_text:match("^([%w!#$%%&'*+.^_`|~-]+):[ \t]*([^%z\1-\8\10-\31\127]*)\r\n()", position)
		if not name or not value or not next_position then error("not a header", 0) end
		name, value = name:lower(), (value:gsub("[ \t]+$", ""))
		local previous_value = headers[name]
		if previous_value and name ~= "cookie" and (name == "host" or name == "content-length" or name == "origin") then error("a header twice", 0) end
		headers[name] = previous_value and previous_value .. (name == "cookie" and "; " or ", ") .. value or value
		position = next_position
	end
	if headers["transfer-encoding"] then error("a body in chunks", 0) end
	local body_length = 0
	local content_length_text = headers["content-length"]
	if content_length_text then body_length = content_length_text:find("^%d%d?%d?%d?%d?%d?%d?%d?$") and tonumber(content_length_text) or error("not a length", 0) end
	local missing_byte_count = header_end_position + 3 + body_length - #text
	local request = { method = method, path = target:match("^[^?]*") or "/", query = target:match("%?(.*)$") or "", headers = headers, body = text:sub(header_end_position + 4, header_end_position + 3 + body_length),
		bytes_after_request = text:sub(header_end_position + 4 + body_length) } --: is(request, HttpRequest)
	if header_end_position + 3 + body_length > MAX_REQUEST_BYTES then
		if not get_max_body_bytes or body_length > get_max_body_bytes(request) then error("a request that is too long", 0) end
		return request, math.max(0, missing_byte_count)
	end
	if missing_byte_count > 0 then return nil end
	return request, 0
end

local function serialize_head(status, headers, final_headers)
	--: is(status, Number)
	--: is(headers, List(HttpHeader))
	--: is(final_headers, String)
	--: returns(String)
	local parts = { ("HTTP/1.1 %d %s\r\n"):format(status, REASON_PHRASES[status] or "") }
	--: is(parts, List(String))
	for _, header in ipairs(headers) do
		if header[2]:find("[%z\1-\31\127]") then error("not a header's value", 0) end
		parts[#parts + 1] = header[1] .. ": " .. header[2] .. "\r\n"
	end
	parts[#parts + 1] = final_headers .. "\r\n"
	return table.concat(parts)
end

function M.serialize_response(status, headers, body, without_body)
	--: is(status, Number)
	--: is(headers, List(HttpHeader))
	--: is(body, String)
	--: is(without_body, Optional(Boolean))
	--: returns(String)
	local final_headers = ("Content-Length: %d\r\nConnection: close\r\n"):format(#body)
	-- "No Content" doesn't say how long it is, and a 304 only of what the browser has already (RFC 9110, section 8.6).
	if status == 204 or status == 304 then final_headers = "Connection: close\r\n" elseif status == 101 then final_headers = "" end
	return serialize_head(status, headers, final_headers) .. (without_body and "" or body)
end

function M.serialize_response_head(status, headers, content_length)
	--: is(status, Number); is(headers, List(HttpHeader)); is(content_length, Optional(Number))
	--: returns(String)
	return serialize_head(status, headers, (content_length and ("Content-Length: %.0f"):format(content_length) or "Transfer-Encoding: chunked") .. "\r\nConnection: close\r\n")
end

M.LAST_CHUNK = "0\r\n\r\n"
-- One without anything in it would end the body.
function M.encode_chunk(bytes)
	--: is(bytes, String)
	--: returns(String)
	return bytes == "" and "" or ("%x\r\n"):format(#bytes) .. bytes .. "\r\n"
end

function M.parse_range(request, content_length, entity_tag)
	--: is(request, HttpRequest); is(content_length, Number); is(entity_tag, Optional(String))
	--: returns(Optional(Number), Optional(OneOf(Number, Boolean)))
	local range_header, if_range_header = request.headers.range, request.headers["if-range"]
	if not range_header or if_range_header and if_range_header ~= entity_tag then return nil end
	-- Several at once may be answered with all of it (RFC 9110, section 14.2).
	local start_text, end_text = range_header:match("^bytes=(%d*)%-(%d*)$")
	if not start_text or not end_text or #start_text > 15 or #end_text > 15 then return nil end
	local start_offset, last_offset = tonumber(start_text), tonumber(end_text)
	if not start_offset then
		if not last_offset then return nil end
		-- So many at the end.
		if last_offset == 0 or content_length == 0 then return nil, true end
		return math.max(0, content_length - last_offset), content_length
	end
	if last_offset and last_offset < start_offset then return nil end
	if start_offset >= content_length then return nil, true end
	return start_offset, last_offset and math.min(content_length, last_offset + 1) or content_length
end

function M.accepts_encoding(request, encoding)
	--: is(request, HttpRequest)
	--: is(encoding, String)
	--: returns(Boolean)
	for encoding_entry in (request.headers["accept-encoding"] or ""):lower():gmatch("[^,]+") do
		if encoding_entry:match("^%s*([^;%s]*)") == encoding then return (tonumber(encoding_entry:match(";%s*q=([%d.]*)") or "1") or 0) > 0 end
	end
	return false
end

function M.list_cookie_values(request, cookie_name)
	--: is(request, HttpRequest)
	--: is(cookie_name, String)
	--: returns(List(String))
	local values = {}
	--: is(values, List(String))
	for cookie_pair in (request.headers.cookie or ""):gmatch("[^;]+") do
		local key_name, value = cookie_pair:match("^ *([^= ]+)=([^ ]*) *$")
		if key_name == cookie_name and value then values[#values + 1] = value end
	end
	return values
end

return M
