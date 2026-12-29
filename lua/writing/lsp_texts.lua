-- What both sides of the Language Server Protocol (3.17) need of texts: messages with their length before them, the addresses of files, and positions.
--
--   lsp_texts.framed(emit, fail) -> push(data): calls emit(message) for each whole message ("Base Protocol"), and fail() once if it isn't one, or is longer than MOST_BYTES: nothing is read after that. lsp_texts.frame(message) -> the bytes to send
--   lsp_texts.escaped(path) -> the path in an address. lsp_texts.plain(uri) -> the address without escapes: the same file has the same, however it was written
--   lsp_texts.lines(text) -> the first byte of each line, counted from 1. A line ends with "\n", "\r\n" or "\r" ("Text Documents")
--   lsp_texts.position_of(text, lines, byte, is_utf8) -> line, character, both from 0. byte: how many are before it. is_utf8: characters are bytes, otherwise halves of UTF-16
--   lsp_texts.byte_of(text, lines, line, character, is_utf8) -> the byte; the nearest one for what isn't in the line or the text
local M = {}

-- A longer message, or more than this before one, is that of a broken program.
local MOST_BYTES, MOST_HEAD = 32 * 2 ^ 20, 4096

function M.framed(emit, fail)
	--: is(emit, Function({ String }, {})); is(fail, Function({}, {}))
	-- wanted: how many bytes there have to be before there is anything to do.
	local parts, size, wanted, is_over = {}, 0, 0, false
	--: is(parts, List(String))
	local function give_up()
		parts, is_over = {}, true
		fail()
	end
	return function(data)
		--: is(data, String)
		if is_over then return end
		parts[#parts + 1], size = data, size + #data
		while size >= wanted do
			local kept = table.concat(parts)
			parts, wanted = { kept }, 0
			local head, at = kept:sub(1, MOST_HEAD):match("^(.-)\r\n\r\n()")
			if not head or not at then
				if size >= MOST_HEAD then give_up() end
				return
			end
			local length = tonumber(("\r\n" .. head:lower()):match("\r\ncontent%-length:%s*(%d+)") or "")
			if not length or length > MOST_BYTES then return give_up() end
			local whole = at + length - 1
			if size < whole then
				wanted = whole
				return
			end
			parts, size = { kept:sub(whole + 1) }, size - whole
			emit(kept:sub(at, whole))
		end
	end
end
--: is_function(M.framed, { Function({ String }, {}), Function({}, {}) }, { Function({ String }, {}) })

function M.frame(message) return "Content-Length: " .. #message .. "\r\n\r\n" .. message end
--: is_function(M.frame, { String }, { String })

function M.escaped(path) return (path:gsub("[^%w/._~-]", function(sign) return ("%%%02X"):format(sign:byte() or 0) end)) end
--: is_function(M.escaped, { String }, { String })

function M.plain(uri) return (uri:gsub("%%(%x%x)", function(digits) return string.char(tonumber(digits, 16) or 0) end)) end
--: is_function(M.plain, { String }, { String })

function M.lines(text)
	--: is(text, String)
	local starts, at = { 1 }, 1
	while true do
		local stop = text:find("[\r\n]", at)
		if not stop then return starts end
		at = text:sub(stop, stop + 1) == "\r\n" and stop + 2 or stop + 1
		starts[#starts + 1] = at
	end
end
--: is_function(M.lines, { String }, { List(Number) })

-- The last byte of a line, without its end.
local function end_of(text, lines, line)
	--: is(text, String); is(lines, List(Number)); is(line, Number)
	local following = lines[line + 1]
	if not following then return #text end
	return following - (text:sub(following - 2, following - 1) == "\r\n" and 3 or 2)
end
--: is_function(end_of, { String, List(Number), Number }, { Number })

function M.position_of(text, lines, byte, is_utf8)
	--: is(text, String); is(lines, List(Number)); is(byte, Number); is(is_utf8, Boolean)
	local low, high = 1, #lines
	while low < high do
		local middle = math.ceil((low + high) / 2)
		if (lines[middle] or 1) <= byte + 1 then low = middle else high = middle - 1 end
	end
	local before = text:sub(lines[low] or 1, math.min(byte, end_of(text, lines, low)))
	if is_utf8 then return low - 1, #before end
	local character = 0
	for first in before:gmatch("[%z\1-\127\194-\244][\128-\191]*") do if type(first) == "string" then character = character + (#first == 4 and 2 or 1) end end
	return low - 1, character
end
--: is_function(M.position_of, { String, List(Number), Number, Boolean }, { Number, Number })

function M.byte_of(text, lines, line, character, is_utf8)
	--: is(text, String); is(lines, List(Number)); is(line, Number); is(character, Number); is(is_utf8, Boolean)
	local start = lines[line + 1]
	if not start then return line < 0 and 0 or #text end
	local ends, left = end_of(text, lines, line + 1), math.max(0, character)
	if is_utf8 then return math.min(start - 1 + left, ends) end
	local at = start
	while left > 0 and at <= ends do
		local first = text:byte(at) or 0
		local size = first < 0x80 and 1 or first < 0xE0 and 2 or first < 0xF0 and 3 or 4
		at, left = at + size, left - (size == 4 and 2 or 1)
	end
	return math.min(at - 1, ends)
end
--: is_function(M.byte_of, { String, List(Number), Number, Number, Boolean }, { Number })

return M
