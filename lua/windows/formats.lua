-- What the clipboard and dragging have on Windows, as MIME types and back (window.selections has only those).
-- https://learn.microsoft.com/en-us/windows/win32/dataxchg/standard-clipboard-formats
--
--   formats(c, memory) -> { offered, given }
--   offered(types) -> list of { format, mime, to(bytes) -> bytes or nil }: the best first, without those that have no meaning here
--   given(numbers) -> MIME type -> { format, from(bytes) -> bytes or nil }
local bit = require("bit")
local keysyms = require("input.keysyms")
local memories = require("bind.memory")
local texts_of = require("windows.texts")
local win = require("c.win")

--: Turned = Function({ String }, { Optional(String) })
--: Out = { format = Number, mime = String, to = Turned }
--: In = { format = Number, from = Turned }
--: Known = { mime = String, format = Number, to = Turned, from = Turned }

local CF_DIB, CF_UNICODETEXT, CF_HDROP = 8, 13, 15

local function u16(n) return string.char(n % 256, math.floor(n / 256) % 256) end
local function u32(n) return u16(n % 65536) .. u16(math.floor(n / 65536)) end
local function read_u16(s, at)
	--: is(s, String); is(at, Number)
	local a, b = s:byte(at, at + 1)
	return (a or 0) + (b or 0) * 256
end
--: is_function(read_u16, { String, Number }, { Number })
local function read_u32(s, at)
	--: is(s, String); is(at, Number)
	return read_u16(s, at) + read_u16(s, at + 2) * 65536
end
--: is_function(read_u32, { String, Number }, { Number })

-- UTF-8 to UTF-16 and back. What isn't UTF-8 comes out as U+FFFD; the text ends at a zero.
local function to_utf16(s)
	--: is(s, String)
	local out, at = {}, 1
	while at <= #s do
		local lead = s:byte(at) or 0
		local more = lead < 0x80 and 0 or lead >= 0xF0 and lead < 0xF8 and 3 or lead >= 0xE0 and lead < 0xF0 and 2 or lead >= 0xC2 and lead < 0xE0 and 1 or nil
		local code = more and (more == 0 and lead or bit.band(lead, bit.rshift(0x3F, more))) or 0xFFFD
		local is_whole = more ~= nil
		for next_ = at + 1, at + (more or 0) do
			local byte = s:byte(next_) or 0
			if byte < 0x80 or byte >= 0xC0 then is_whole = false end
			code = code * 64 + byte % 64
		end
		if not is_whole then code, more = 0xFFFD, 0 end
		if code >= 0x10000 then
			code = code - 0x10000
			out[#out + 1] = u16(0xD800 + math.floor(code / 1024)) .. u16(0xDC00 + code % 1024)
		else out[#out + 1] = u16(code) end
		at = at + 1 + (more or 0)
	end
	return table.concat(out)
end
--: is_function(to_utf16, { String }, { String })

local function from_utf16(s)
	--: is(s, String)
	local out, at = {}, 1
	while at < #s do
		local code = read_u16(s, at)
		if code == 0 then break end
		at = at + 2
		if code >= 0xD800 and code < 0xE000 then
			local low = read_u16(s, at)
			if code < 0xDC00 and low >= 0xDC00 and low < 0xE000 then
				code, at = 0x10000 + (code - 0xD800) * 1024 + low - 0xDC00, at + 2
			else code = 0xFFFD end
		end
		out[#out + 1] = keysyms.utf8(code)
	end
	return table.concat(out), at + 2
end
--: is_function(from_utf16, { String }, { String, Number })

local function same(s) return s end
--: is(same, Turned)

local function text_to(s) return to_utf16((s:gsub("\r\n", "\n"):gsub("\n", "\r\n"))) .. "\0\0" end
--: is(text_to, Turned)
local function text_from(s) return ((from_utf16(s)):gsub("\r\n", "\n")) end
--: is(text_from, Turned)

-- https://learn.microsoft.com/en-us/windows/win32/dataxchg/html-clipboard-format: where things begin and end is written at the top, in 10 digits each.
local function html_to(s)
	--: is(s, String)
	local function head(start, finish, first, last)
		--: is(start, Number); is(finish, Number); is(first, Number); is(last, Number)
		return ("Version:0.9\r\nStartHTML:%010d\r\nEndHTML:%010d\r\nStartFragment:%010d\r\nEndFragment:%010d\r\n"):format(start, finish, first, last)
	end
	local before, after = "<html><body>\r\n<!--StartFragment-->", "<!--EndFragment-->\r\n</body></html>"
	local start = #head(0, 0, 0, 0)
	local first = start + #before
	return head(start, first + #s + #after, first, first + #s) .. before .. s .. after .. "\0"
end
--: is(html_to, Turned)
local function html_from(s)
	--: is(s, String)
	local first, last = tonumber(s:match("StartFragment:(%d+)") or ""), tonumber(s:match("EndFragment:(%d+)") or "")
	if not first or not last or first > last or last > #s then return nil end
	return s:sub(first + 1, last)
end
--: is(html_from, Turned)

-- DROPFILES: where the names begin, a point, whether that's in the title bar, whether they're UTF-16; then the names, each with a zero, and one more.
local function files_to(s)
	--: is(s, String)
	local names = {}
	for line in s:gmatch("[^\r\n]+") do
		local path = line:match("^file://localhost(/.*)$") or line:match("^file://(/.*)$")
		if path then
			path = path:gsub("%%(%x%x)", function(digits) return string.char(tonumber(digits, 16) or 0) end)
			names[#names + 1] = to_utf16((path:gsub("^/UNC/", "//"):gsub("^/(%a:)", "%1"):gsub("/", "\\"))) .. "\0\0"
		elseif line:sub(1, 1) ~= "#" then return nil end
	end
	if #names == 0 then return nil end
	return u32(20) .. u32(0) .. u32(0) .. u32(0) .. u32(1) .. table.concat(names) .. "\0\0"
end
--: is(files_to, Turned)
local function files_from(s)
	--: is(s, String)
	local at, lines = read_u32(s, 1) + 1, {}
	-- Those without UTF-16 are from programs for Windows 98.
	if read_u32(s, 17) == 0 then return nil end
	while at < #s do
		local name, used = from_utf16(s:sub(at))
		if name == "" then break end
		at = at + used - 1
		local path = name:gsub("\\", "/"):gsub("^//", "/UNC/"):gsub("^(%a:)", "/%1")
		lines[#lines + 1] = "file://" .. path:gsub("[^%w%-%._~/:]", function(char) return ("%%%02X"):format(char:byte() or 0) end) .. "\r\n"
	end
	return #lines > 0 and table.concat(lines) or nil
end
--: is(files_from, Turned)

-- A picture there is a .bmp without its first 14 bytes. The last four of them say where the pixels begin: after the head, three masks if it has some beside it, and the palette.
local function bitmap_to(s)
	--: is(s, String)
	return s:sub(1, 2) == "BM" and s:sub(15) or nil
end
--: is(bitmap_to, Turned)
local function bitmap_from(s)
	--: is(s, String)
	if #s < 40 then return nil end
	local head, depth, how, colors = read_u32(s, 1), read_u16(s, 15), read_u32(s, 17), read_u32(s, 33)
	if colors == 0 and depth <= 8 then colors = 2 ^ depth end
	return "BM" .. u32(14 + #s) .. u32(0) .. u32(14 + head + (head == 40 and how == 3 and 12 or 0) + 4 * colors) .. s
end
--: is(bitmap_from, Turned)

local function address_from(s) return (from_utf16(s)) .. "\r\n" end
--: is(address_from, Turned)
local function nothing_to() return nil end
--: is(nothing_to, Turned)

return function(c, memory)
	--: is(c, win.Library)
	--: is(memory, memories.Memory)
	local texts = texts_of(c, memory)
	local function named(name)
		--: is(name, String)
		return c.win_format(name) or 0
	end
	--: is_function(named, { String }, { Number })
	local all = nil
	--: is(all, Optional(List(Known)))
	local function known()
		if all then return all end
		local list = {
			{ mime = "text/plain;charset=utf-8", format = CF_UNICODETEXT, to = text_to, from = text_from },
			{ mime = "text/html", format = named("HTML Format"), to = html_to, from = html_from },
			{ mime = "text/rtf", format = named("Rich Text Format"), to = same, from = same },
			{ mime = "image/png", format = named("PNG"), to = same, from = same },
			{ mime = "image/jpeg", format = named("JFIF"), to = same, from = same },
			{ mime = "image/gif", format = named("GIF"), to = same, from = same },
			{ mime = "image/bmp", format = CF_DIB, to = bitmap_to, from = bitmap_from },
			{ mime = "text/uri-list", format = CF_HDROP, to = files_to, from = files_from },
			{ mime = "text/uri-list", format = named("UniformResourceLocatorW"), to = nothing_to, from = address_from },
		}
		--: is(list, List(Known))
		all = list
		return list
	end
	--: is_function(known, {}, { List(Known) })

	local function offered(types)
		--: is(types, List(String))
		local list, has = {}, {}
		--: is(list, List(Out)); is(has, Map(Number, Boolean))
		local function add(format, mime, to)
			--: is(format, Number); is(mime, String); is(to, Turned)
			if format == 0 or has[format] then return end
			has[format] = true
			list[#list + 1] = { format = format, mime = mime, to = to }
		end
		for _, mime in ipairs(types) do
			local is_known = false
			for _, one in ipairs(known()) do
				if one.mime == mime and one.to ~= nothing_to then
					add(one.format, mime, one.to)
					is_known = true
				end
			end
			-- Others go by their own name, as browsers do it, too. One without "/" is of X11.
			if not is_known and mime:find("/", 1, true) and not mime:find("^x%-special/") and not mime:find("^text/plain") then add(named(mime), mime, same) end
		end
		return list
	end
	--: is_function(offered, { List(String) }, { List(Out) })

	local function given(numbers)
		--: is(numbers, List(Number))
		local by_type, has = {}, {}
		--: is(by_type, Map(String, In)); is(has, Map(Number, Boolean))
		for _, format in ipairs(numbers) do has[format] = true end
		for _, one in ipairs(known()) do
			if has[one.format] and not by_type[one.mime] then by_type[one.mime] = { format = one.format, from = one.from } end
		end
		for _, format in ipairs(numbers) do
			local name = format >= 0xC000 and texts.take(function(room) return c.win_format_name(format, room) end)
			if name and name:find("^%l[%w%-%.]*/[%w%-%.%+;=]+$") and not by_type[name] then by_type[name] = { format = format, from = same } end
		end
		return by_type
	end
	--: is_function(given, { List(Number) }, { Map(String, In) })

	return { offered = offered, given = given }
end
