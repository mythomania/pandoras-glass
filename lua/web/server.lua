-- Hands things to pages on other devices: the page and its files over HTTP, then the line (web.page_connection) over a WebSocket. A
-- program is handed it like a window. Nothing listens until something is handed out, and then only on this machine,
-- unless other places are named. TLS is up to a proxy in front, such as `tailscale serve`.
--
--   server.new(opts) -> server; opts: { listen (linux.listeners'), wake (linux.sockets'), memory, now_ms(), unix_time(), random(count), log(message) }
--     now_ms(): never goes back; all that ends after a while is measured by it. unix_time() -> seconds since 1970, only
--       for people to read; random(count) -> as many bytes that nobody can guess
--   server:hand_out(what) -> handing, or nil and why; what:
--     name: a word of small letters, for the cookie: programs under one name of a machine would otherwise share it
--     port: 0 for any that is free. places: where it listens, as linux.listeners has it; nil: only on this machine. It goes on if some of them don't work (handing.troubles)
--     origins(port) -> list: under which addresses the page is reached, as "https://machine.example.ts.net" or "https://example.org/files/". Requests
--       for any other are refused, except for IP addresses where others than this machine can connect. The first is used for links. What stands in front has to hand on
--       the Host that the browser sent; the path before ours, "/files", it can hand on or leave out.
--     content(path, device, first) -> { type, body, keep, headers, status }, or nil: the page, "/", and its files. Only devices that were let in get any. For
--       a browser all of it lies in a path of the device's own (web.devices), so addresses in it have to be relative: "ui.js", "line".
--       keep: a browser may keep it for ever, as for web.files'; nothing of the person's is to be kept. first(asked): web.page_connection's line:first
--       for this device, for the page to bring along.
--       headers: instead of ours of the same name, for what a frame in the page shows (pages.sandboxed_iframe); such a page can only be in a frame if they say so.
--       status: 200 if it isn't said; 204 for an address that only tells us something, and leaves the browser where it is.
--       A body can't contain scripts that a browser would run: only files are allowed as such.
--     reached(device) -> what the device begins at, for web.resource_server; or nil: it reaches nothing. All that they give out can be reached from there, at "to/…"
--       The content of a file is also at "content/{at}?type=video/mp4", or "content/{at}?save=NAME" for a download, for elements and links that load it themselves. It's read as it's sent, and a part
--       of it can be asked for (Range). Only types that a browser runs nothing of are allowed there; anything else is a download
--     only_reads(device): whether the functions that change something are missing for it; nil: none are
--     things(device), stamp, records, is_going(): web.page_connection's. devices, keep(list): what web.devices has as `saved` and `keep`
--   server.origin(text) -> an address as a browser writes it, small and without the usual port, or nil if it isn't one of a whole name
--   server.is_here(link) -> whether it leads every device to itself, so that only what is on this computer gets here by it, or through a tunnel such as that of SSH
--   server.address(text) -> { origin, prefix }, or nil: the same, which may have a path; prefix: "" or as "/files"
--   handing:invite(gives, at) -> a link that lets one device in, once and for five minutes. gives: as for web.devices. at: the address that it begins with; nil: the first of origins
--   handing.troubles: why it doesn't listen at some of the places
--   handing:left(link) -> for how many ms it still lets somebody in, or nil
--   handing.devices: web.devices, to list them; handing:pages(id) -> how many pages it has open
--   handing:finish(id): ends a device, all of its pages at once
--   handing:stop(): ends all, and listens no more. Devices stay let in, for the next time
local deflate = require("deflate")
local calls_module = require("web.calls")
local devices_of = require("web.devices")
local dns = require("net.dns")
local digests = require("object_store.incremental_sha256")
local frames = require("web.frames")
local hash = require("web.hash")
local http = require("web.http")
local percent = require("web.percent")
local lines = require("web.page_connection")
local memories = require("bind.memory")
local json = require("web.json")
local reaching = require("web.resource_server")
local results = require("results")
local telling = require("web.event_stream")

--: extends(lines.Connection, telling.Listening)
--: extends(telling.Wire, lines.Wire)

local M = {}

local max, min = math.max, math.min

-- A message (bytes): the ids of 100,000 things are 1.3 MB.
local MOST = 4 * 1024 * 1024
-- Read or written at once (bytes).
local READ = 65536
-- With so many connections, further ones are closed at once.
local MOST_CONNECTIONS = 128
-- What a page can send at once, such as a file; larger ones go in pieces (bytes).
local MOST_SENT = 32 * 1024 * 1024
-- How long a request may take to come, an answer without any progress, and the other side to close (ms).
local REQUEST_MS, STUCK_MS, CLOSE_MS = 10000, 30000, 2000
-- Of a content that is sent as it's read: read at once (bytes), and how long the other side may take nothing of it, as a player that is paused does (ms).
local PIECE, PAUSED_MS = 2 ^ 18, 10 * 60 * 1000
-- How long something may take that was asked for, such as a folder of a far machine (ms).
local ASKED_MS = 10 * 60 * 1000
-- RFC 6455, section 1.3
local HANDSHAKE = "258EAFA5-E914-47DA-95CA-C5AB0DC85B11"
-- As long as browsers allow (seconds).
local COOKIE_AGE = 400 * 24 * 3600
-- What is shorter fits into a packet as it is (bytes).
local PACKED_FROM = 1000
-- A browser keeps it, and asks each time whether it's still the same.
local KEPT = "private, no-cache"

--: local Header = http.Header
--: Connection = { read = Method({ Number }, { Optional(String), Optional(String) }), write = Method({ String }, { Optional(Number), Optional(String) }), watch = Method({ Optional(Function({}, {})), Optional(String) }, {}), close = Method({}, {}), drop = Method({}, {}) }
--: Listener = { port = Number, close = Method({}, {}) }
--: Content = { media_type = String, body = String, keep = Optional(Boolean), headers = Optional(Map(String, String)), status = Optional(Number) }
--: First = Function({ List(String) }, { String })
--: Options = { listen = Function({ Number, Function({ Connection }, {}), Optional(String) }, { Optional(Listener), Optional(String) }), schedule = Function({ Function({}, {}), Optional(Number) }, {}), memory = memories.Memory, now_ms = Function({}, { Number }), unix_time = Function({}, { Number }), random = Function({ Number }, { String }), log = Function({ String }, {}) }
--: Address = { origin = String, prefix = String }
--: What = { name = String, port = Number, listen_addresses = Optional(List(String)), origins = Function({ Number }, { List(String) }), content = Function({ String, String, First }, { Optional(Content) }), get_root_writers = Optional(Function({ String }, { Optional(reaching.RootWriters) })), only_reads = Optional(Function({ String }, { Boolean })), get_shared_objects = Function({ String }, { lines.Things }), stamp = String, records = Optional(lines.Records), is_going = Optional(Function({}, { Boolean })), devices = Optional(devices_of.Saved), save_devices = Optional(Function({ devices_of.Saved }, {})) }

local SAFE = {
	{ "Content-Security-Policy", "default-src 'none'; script-src 'self'; style-src 'self'; img-src 'self' blob:; media-src 'self'; font-src 'self'; connect-src 'self'; base-uri 'none'; form-action 'none'; frame-ancestors 'none'; frame-src 'self'" },
	{ "X-Content-Type-Options", "nosniff" }, { "Referrer-Policy", "no-referrer" }, { "Cross-Origin-Resource-Policy", "same-origin" },
	{ "Cross-Origin-Opener-Policy", "same-origin" },
}
--: is(SAFE, List(Header))

-- For what only the page's own program reads, and nobody opens. It's paid for with each of them.
local SAFE_DATA = { { "X-Content-Type-Options", "nosniff" }, { "Cross-Origin-Resource-Policy", "same-origin" } }
--: is(SAFE_DATA, List(Header))

-- What a device gets that isn't let in. The word of a link stands after "#", which a browser sends to nobody, so it takes a script.
-- prefix: what comes before all of our paths.
local function entry_page(prefix)
	--: is(prefix, String)
	--: returns(String)
	return [[<!DOCTYPE html>
<html lang="en">
<meta charset="utf-8">
<meta name="viewport" content="width=device-width">
<title>Not connected</title>
<p id="says">This device isn't connected. Create a new link on the computer and open it here.</p>
<script src="]] .. prefix .. [[/enter.js"></script>
</html>
]]
end
-- The path of the device is kept for this origin, port included; a cookie would tell it to other ports.
local ENTER = [[
const says = document.getElementById("says"), word = location.hash.slice(1), here = location.pathname;
const base = new URL(".", document.currentScript.src).pathname, name = base === "/" ? "path" : `path of ${base}`;
let kept = null;
try { kept = localStorage.getItem(name); } catch {}
const keep = (path) => { try { if (path) localStorage.setItem(name, path); else localStorage.removeItem(name); } catch {} };
const enter = async () => {
	says.textContent = "Connecting…";
	const answer = await fetch(`${base}enter`, { method: "POST", body: word });
	// The same link again, such as from the history.
	if (!answer.ok && kept && (await fetch(kept, { method: "HEAD" })).ok) return location.replace(kept);
	if (!answer.ok) return says.textContent = "This link has expired or was already used. Create a new one on the computer.";
	const path = await answer.text();
	keep(path);
	location.replace(path);
};
if (word) enter().catch(() => { says.textContent = "Can't reach the computer."; });
else if (kept && here === base) location.replace(kept);
else if (kept && here.startsWith(kept)) keep(null);
]]

-- to: the byte after the last one; nil: as many as there are.
--: Giving = { read = Function({ Number, Number, results.ResultCallback(String) }, { results.Operation }), at = Number, to = Optional(Number), is_reading = Boolean }
--: Coming = { request = http.Request, parts = List(String), missing = Number }

local function is_here(link)
	--: is(link, String)
	--: returns(Boolean)
	local host = link:match("^%l+://(%[[^%]]*%])") or link:match("^%l+://([^:/]+)") or ""
	return host == "localhost" or host:sub(-10) == ".localhost" or host == "[::1]" or host:find("^127%.%d+%.%d+%.%d+$") ~= nil
end
M.is_here = is_here

local Handing = {}
Handing.__index = Handing

-- One connection. As a request comes; "asked", while what it asked for is on its way; "giving", while a content is read and sent; as "line", a WebSocket; or "ending": what is still to be sent goes out, and then
-- the other side closes.
local Visitor = {}
Visitor.__index = Visitor

local function mode_of(self)
	--: is(self, Visitor)
	--: returns(Optional(String))
	local giving = self.giving
	local writes, reads = #self.out > 0 or giving ~= nil and not giving.is_reading, not self.is_full
	return writes and (reads and "both" or "write") or reads and "read" or nil
end

-- is_cut: what was sent and hasn't arrived isn't to arrive any more.
local function close(self, is_cut)
	--: is(self, Visitor)
	--: is(is_cut, Optional(Boolean))
	--: returns()
	local line, leave = self.line, self.leave
	self.out, self.unsent, self.giving = {}, 0, nil
	self.state = "over"
	if leave then
		self.leave = nil
		leave()
	end
	if line then
		self.line = nil
		line:gone()
	end
	if is_cut then self.connection:drop() else self.connection:close() end
	local visitors = self.handing.visitors
	for i, one in ipairs(visitors) do
		if one == self then
			table.remove(visitors, i)
			break
		end
	end
end

local function watch(self)
	--: is(self, Visitor)
	--: returns()
	if self.state == "over" then return end
	local mode = mode_of(self)
	if mode == self.mode then return end
	self.mode = mode
	self.connection:watch(mode and function() self:ready() end or nil, mode)
end

-- Sends what there's room for.
local function push(self)
	--: is(self, Visitor)
	--: returns()
	while true do
		local first = self.out[1]
		if not first then break end
		local n = self.connection:write((first:sub(self.at + 1, self.at + READ)))
		if not n then return close(self) end
		if n == 0 then break end
		self.at, self.unsent, self.moved = self.at + n, self.unsent - n, self.now_ms()
		if self.at == #first then
			table.remove(self.out, 1)
			self.at = 0
		end
	end
	watch(self)
end

local function send(self, text)
	--: is(self, Visitor)
	--: is(text, String)
	--: returns()
	if #self.out == 0 then self.moved = self.now_ms() end
	self.out[#self.out + 1] = text
	self.unsent = self.unsent + #text
	push(self)
end

local function finish(self)
	--: is(self, Visitor)
	--: returns()
	if self.state == "over" then return end
	self.state, self.is_full, self.ends = "ending", false, self.now_ms() + CLOSE_MS
	watch(self)
	self.handing:soon()
end

-- Ends a WebSocket. What hasn't left yet doesn't leave any more; if a frame has left in part, not even the reason can.
local function hang_up(self, code)
	--: is(self, Visitor)
	--: is(code, Number)
	--: returns()
	if self.state ~= "line" then return end
	if self.at > 0 then return close(self) end
	self.out, self.unsent, self.line = {}, 0, nil
	self.state = "ending"
	send(self, frames.close(code))
	finish(self)
end

-- own: instead of ours of the same name. keep: whether a browser may for a year, without asking whether it's still the same; or how it may. Only the browser, not what stands between.
local function answer(self, status, more, body, without_body, keep, own, safe)
	--: is(self, Visitor)
	--: is(status, Number)
	--: is(more, List(Header))
	--: is(body, String)
	--: is(without_body, Optional(Boolean))
	--: is(keep, Optional(OneOf(Boolean, String)))
	--: is(own, Optional(Map(String, String)))
	--: is(safe, Optional(List(Header)))
	--: returns()
	local headers = { { "Cache-Control", type(keep) == "string" and keep or keep and "private, max-age=31536000, immutable" or "no-store" } }
	--: is(headers, List(Header))
	for _, header in ipairs(safe or SAFE) do headers[#headers + 1] = { header[1], own and own[header[1]] or header[2] } end
	for _, header in ipairs(more) do headers[#headers + 1] = header end
	self.state = "ending"
	send(self, http.serialize_response(status, headers, body, without_body))
	finish(self)
end

local function plain(self, status, text)
	--: is(self, Visitor)
	--: is(status, Number)
	--: is(text, String)
	--: returns()
	local headers = { { "Content-Type", "text/plain; charset=utf-8" } }
	--: is(headers, List(Header))
	answer(self, status, headers, text)
end

-- The next message for the line; whatever else a browser says is dealt with here.
local function next_message(self)
	--: is(self, Visitor)
	--: returns(Optional(String))
	local reader, pong = self.reader, nil
	--: is(pong, Optional(String))
	while self.state == "line" do
		local got, why = nil, nil
		local ok, reason = pcall(function()
			got = reader:next()
		end)
		--: is(got, Optional(frames.Got))
		if not ok then why = reason end
		if why then
			self.log("a page was refused: " .. why)
			local line = self.line
			if line then line:gone() end
			hang_up(self, 4000)
			return nil
		end
		-- Of many pings, only the last wants an answer (RFC 6455, section 5.5.3).
		if got and got.discriminator == "ping" then
			pong = got.data
		elseif got and got.discriminator == "close" then
			local line = self.line
			if line then line:gone() end
			hang_up(self, 1000)
			return nil
		else
			local text = got and got.discriminator == "text" and got.text or nil
			if text or not got then
				if pong then send(self, frames.pong(pong)) end
				if text and self.state == "line" then return text end
				if not got then
					self.is_full = false
					watch(self)
					return nil
				end
			end
		end
	end
	return nil
end

-- connect(device, wire): who listens from then on, or nil
local function open_line(self, request, device, connect)
	--: is(connect, Function({ String, telling.Wire }, { Optional(telling.Listening) }))
	--: is(self, Visitor)
	--: is(request, http.Request)
	--: is(device, Optional(String))
	--: returns()
	local headers, handing = request.headers, self.handing
	local key = headers["sec-websocket-key"] or ""
	if request.method ~= "GET" or (headers.upgrade or ""):lower() ~= "websocket" or not (headers.connection or ""):lower():find("upgrade", 1, true)
		or headers["sec-websocket-version"] ~= "13" or #key ~= 24 or not key:find("^[%w+/]+==$") then
		return plain(self, 400, "Not a valid WebSocket request.")
	end
	self.state, self.is_line = "line", true
	local upgrade = { { "Upgrade", "websocket" }, { "Connection", "Upgrade" }, { "Sec-WebSocket-Accept", hash.base64(hash.sha1(key .. HANDSHAKE)) } }
	--: is(upgrade, List(Header))
	send(self, http.serialize_response(101, upgrade, ""))
	if self.state ~= "line" then return end
	-- A page can't see why a request was refused, only why a connection ended.
	if not device then
		-- The answer has to leave as a whole, else the reason can't follow it.
		if #self.out > 0 then return close(self) end
		return hang_up(self, 4001)
	end
	self.reader:add(request.rest)
	self.is_full = true
	local wire = {
		next = function() return next_message(self) end,
		send = function(text) send(self, frames.text(text)) end,
		unsent = function() return self.unsent end,
		close = function(code) hang_up(self, code) end,
	}
	--: is(wire, telling.Wire)
	local line = connect(device, wire)
	self.line = line
	if not line then return hang_up(self, 1001) end
	handing:soon()
end

-- The address by which a request came, by its Host; nil: it isn't one of ours.
local function address_of(self, request)
	--: is(self, Handing)
	--: is(request, http.Request)
	--: returns(Optional(Address))
	local host = request.headers.host or ""
	for _, one in ipairs(self.addresses) do
		if one.origin:match("//(.*)$") == host then return one end
	end
	-- No other site can have a number as its name, so these are safe from DNS rebinding.
	local number = host:match("^%[([%x:.]+)%]") or host:match("^(%d+%.%d+%.%d+%.%d+)")
	local port = host:match("[%]%d]:(%d+)$") or "80"
	if self.is_open and number and dns.address(number) and port == ("%d"):format(self.port) then return { origin = "http://" .. host, prefix = "" } end
	return nil
end

-- Reads the next piece of a content once the one before has left. Called at most once in a turn of the program, so that a large file doesn't keep everything else waiting.
local function pour(self)
	--: is(self, Visitor)
	--: returns()
	local giving = self.giving
	if not giving or giving.is_reading or #self.out > 0 then return end
	local to = giving.to
	local count = to and min(PIECE, to - giving.at) or PIECE
	giving.is_reading = true
	local running = giving.read(giving.at, count, function(part)
		--: is(part, results.Result(String))
		if self.giving ~= giving then return end
		self.leave = nil
		giving.is_reading = false
		-- The browser sees that it's incomplete, as the size was said before, or the end of the last part is missing.
		if part.discriminator ~= "done" or to and #part.value < count then
			self.log("a file couldn't be sent to its end: " .. (part.discriminator ~= "done" and part.discriminator ~= "stopped" and part.error_message or "it's shorter than expected"))
			return close(self, true)
		end
		local bytes = part.value
		giving.at = giving.at + #bytes
		local is_last = to and giving.at >= to or not to and #bytes < count
		if is_last then self.giving = nil end
		send(self, to and bytes or http.chunk(bytes) .. (is_last and http.LAST_CHUNK or ""))
		if is_last then finish(self) end
	end)
	if self.giving == giving and giving.is_reading then
		self.leave = running.cancel
		watch(self)
	end
end

-- Browsers show it with a viewer of their own, whose scripts reach nothing of ours. No viewer begins in a sandbox.
local PDF = "application/pdf"

-- An <img> runs none of its scripts and loads nothing from outside. Opened by its address, it's a page: in a sandbox of its own, without scripts, and only with what is in the file.
local SVG, OF_SVG = "image/svg+xml", "default-src 'none'; style-src 'unsafe-inline'; img-src data:; font-src data:; sandbox"

-- Whether a browser may be told that it's of this type. Of others, such as HTML, it could run scripts, which would have all that the page has.
local function is_shown(kind)
	--: is(kind, String)
	--: returns(Boolean)
	return kind == PDF or kind == SVG or kind:find("^video/[%w.+-]+$") ~= nil or kind:find("^audio/[%w.+-]+$") ~= nil or kind:find("^image/[%w.+-]+$") ~= nil and not kind:find("svg", 1, true) and not kind:find("xml", 1, true)
end

-- A content, or the part of it that was asked for.
local function give_content(self, request, stream)
	--: is(self, Visitor); is(request, http.Request); is(stream, reaching.Stream)
	--: returns()
	local query, size, tag = "&" .. request.query, stream.size_bytes, stream.tag and '"' .. stream.tag .. '"'
	local kind, name = percent.decoded(query:match("&type=([^&]*)") or ""):lower(), percent.decoded(query:match("&save=([^&]*)") or "")
	local headers = { { "Cache-Control", KEPT }, { "Content-Type", is_shown(kind) and kind or "application/octet-stream" }, { "Content-Security-Policy", kind == SVG and OF_SVG or "default-src 'none'; " .. (kind == PDF and "frame-ancestors 'self'" or "sandbox") } } --: is(headers, List(Header))
	for _, header in ipairs(SAFE_DATA) do headers[#headers + 1] = header end
	if name ~= "" or not is_shown(kind) then
		-- RFC 6266, section 4.3
		headers[#headers + 1] = { "Content-Disposition", "attachment" .. (name ~= "" and "; filename*=UTF-8''" .. name:gsub("[^%w._-]", function(c) return ("%%%02X"):format(c:byte() or 0) end) or "") }
	end
	if tag then headers[#headers + 1] = { "ETag", tag } end
	local status, from, to = 200, 0, size
	if size then
		headers[#headers + 1] = { "Accept-Ranges", "bytes" }
		local first, last = http.range(request, size, tag)
		if last == true then
			headers[#headers + 1] = { "Content-Range", ("bytes */%.0f"):format(size) }
			send(self, http.serialize_response(416, headers, ""))
			return finish(self)
		end
		if first and type(last) == "number" then
			status, from, to = 206, first, last
			headers[#headers + 1] = { "Content-Range", ("bytes %.0f-%.0f/%.0f"):format(from, last - 1, size) }
		end
	end
	if tag and status == 200 and request.headers["if-none-match"] == tag then
		send(self, http.serialize_response(304, headers, ""))
		return finish(self)
	end
	self.state, self.is_content, self.moved = "giving", true, self.now_ms()
	local is_empty = request.method == "HEAD" or to ~= nil and from >= to
	if not is_empty then
		local giving = { read = stream.read, at = from, to = to, is_reading = false } --: is(giving, Giving)
		self.giving = giving
	end
	send(self, http.head(status, headers, to and to - from))
	if is_empty and self.state ~= "over" then finish(self) end
end

-- The path without what comes before all of ours, which a proxy may have left there.
local function path_of(self, request)
	--: is(self, Handing)
	--: is(request, http.Request)
	--: returns(String)
	local address, path = address_of(self, request), request.path
	local prefix = address and address.prefix or ""
	if prefix == "" then return path end
	if path == prefix then return "/" end
	return path:sub(1, #prefix + 1) == prefix .. "/" and path:sub(#prefix + 1) or path
end

-- What was asked for at "to/…", when it's there.
local function give_reached(self, request, heard, may_keep)
	--: is(self, Visitor)
	--: is(request, http.Request)
	--: is(heard, reaching.Answer)
	--: is(may_keep, Boolean)
	--: returns()
	local headers, body = { { "Content-Type", heard.type } }, heard.body
	--: is(headers, List(Header))
	if heard.again_in_seconds then headers[2] = { "Retry-After", ("%d"):format(heard.again_in_seconds) } end
	if not may_keep then
		if #body >= PACKED_FROM and heard.type == "application/json" and http.accepts_encoding(request, "gzip") then
			headers[#headers + 1] = { "Content-Encoding", "gzip" }
			body = self.handing.gzip(body)
		end
		return answer(self, heard.status, headers, body, nil, nil, nil, SAFE_DATA)
	end
	local keep = heard.lasts or KEPT
	-- Of what is in it, however it's packed.
	local tag = 'W/"' .. hash.hex(self.handing.digest(body)):sub(1, 32) .. '"'
	headers[#headers + 1] = { "ETag", tag }
	-- What a 304 leaves out stays as it was (RFC 9111, section 3.2).
	if request.headers["if-none-match"] == tag then return answer(self, 304, headers, "", nil, keep, nil, {}) end
	headers[#headers + 1] = { "Vary", "Accept-Encoding" }
	if #body >= PACKED_FROM and heard.type == "application/json" and http.accepts_encoding(request, "gzip") then
		headers[#headers + 1] = { "Content-Encoding", "gzip" }
		body = self.handing.gzip(body)
	end
	answer(self, heard.status, headers, body, nil, keep, nil, SAFE_DATA)
end

local function calls_of(self, device)
	--: is(self, Handing)
	--: is(device, String)
	--: returns(Optional(calls_module.Calls))
	local beginnings, reads, calls = self.beginnings, self.only_reads, self.calls[device]
	if not calls then
		local begins = beginnings and beginnings(device)
		if not begins then return nil end
		calls = calls_module.new({ now_ms = self.now_ms, random = self.random, began_ms = self.began_ms, soon = function() self:soon() end,
			reached = reaching.new({ root_writers = begins, log = self.log, change_key = not (reads and reads(device)) and function() return hash.hex(self.random(16)) end or nil }) })
		self.calls[device] = calls
	end
	calls:used()
	return calls
end

-- What is asked for at "to/{at}/{function}" and "calls/{key}". path: without the device's own
local function reach(self, request, device, path)
	--: is(self, Visitor)
	--: is(request, http.Request)
	--: is(device, String)
	--: is(path, String)
	--: returns()
	local headers, is_change = request.headers, request.method == "POST"
	local calls = calls_of(self.handing, device)
	if not calls then return plain(self, 404, "Not found.") end
	local at, name = path:match("^/to/([^/]+)/?([%w_]*)$")
	local key, stop = path:match("^/calls/(%x+)(.*)$")
	local is_patient = not (headers.prefer or ""):find("respond-async", 1, true)
	local hear = function(heard)
		self.leave = nil
		if self.state == "asked" then give_reached(self, request, heard, heard.status == 200 and heard.holds ~= "a password" and not is_change) end
	end --: is(hear, calls_module.Hear)
	self.state, self.ends = "asked", self.now_ms() + ASKED_MS
	local leave = nil
	--: is(leave, Optional(Function({}, {})))
	if key and #key == 32 and stop == "/stop" and is_change then
		calls:stop(key)
		return answer(self, 204, {}, "", nil, nil, nil, SAFE_DATA)
	elseif key and #key == 32 and stop == "" and not is_change then leave = calls:find(key, is_patient, function(heard)
			-- A change's result isn't what is at this address for good.
			self.leave = nil
			if self.state == "asked" then give_reached(self, request, heard, false) end
		end)
	elseif not at or not name then return plain(self, 404, "Not found.")
	elseif is_change then
		local change_key, given, wrong = headers["idempotency-key"], nil, nil
		--: is(given, Optional(json.Json))
		if change_key and not (change_key:find("^%x+$") and #change_key == 32) then return plain(self, 400, "Invalid key.") end
		-- A text that is all of what a function takes comes as it is.
		if headers["content-type"] == "application/octet-stream" then given = request.body
		elseif request.body ~= "" then given, wrong = json.read_any(request.body) end
		if wrong then return plain(self, 400, "Invalid JSON.") end
		leave = calls:change(change_key or hash.hex(self.handing.random(16)), percent.decoded(at), name, given, is_patient, hear)
	else leave = calls:read(percent.decoded(at), name, request.query, is_patient, hear) end
	if self.state == "asked" then self.leave = leave end
end

-- What is at "content/{at}". It's found again for each request, by the same way as all that the device asks for.
local function reach_content(self, request, device, path)
	--: is(self, Visitor); is(request, http.Request); is(device, String); is(path, String)
	--: returns()
	local calls, at = calls_of(self.handing, device), path:match("^/content/([^/]+)$")
	if not calls or not at then return plain(self, 404, "Not found.") end
	self.state, self.ends = "asked", self.now_ms() + ASKED_MS
	local running = calls:content(percent.decoded(at), function(found)
		self.leave = nil
		if self.state ~= "asked" then return end
		if found.discriminator ~= "done" then return plain(self, found.discriminator == "not now" and 503 or 404, found.discriminator ~= "stopped" and found.error_message or "It was stopped.") end
		give_content(self, request, found.value)
	end)
	if self.state == "asked" then self.leave = running.cancel end
end

-- The device that a request comes from, or nil; its own path; and the rest of the address, which is all of it if it has none.
-- What devices were given before the program's name changed. They keep it as long as any other.
local EARLIER_COOKIE = "key-everything"

local function device_of(self, request)

	--: is(self, Visitor)
	--: is(request, http.Request)
	--: returns(Optional(String), String, String)
	local handing, device = self.handing, nil
	--: is(device, Optional(String))
	local all = path_of(handing, request)
	local own, path = all:match("^/(%x+)(/.*)$")
	if not own or not path or #own ~= 32 then own, path = "", all end
	for _, name in ipairs({ handing.cookie, EARLIER_COOKIE }) do for _, key in ipairs(http.cookies(request, name)) do
		-- As a stranger can send any number of them.
		if not device and #key == 64 then device = handing.devices:of(own, key) end
	end end
	return device, own, path
end

local function respond(self, request)
	--: is(self, Visitor)
	--: is(request, http.Request)
	--: returns()
	local handing, headers = self.handing, request.headers
	-- Any web page can give a name of its own this machine's address, and would then count as this page (DNS rebinding).
	local address = address_of(handing, request)
	if not address then return plain(self, 421, "Unknown host name.") end
	local is_own = false
	for _, one in ipairs(handing.addresses) do if one.origin == headers.origin then is_own = true end end
	is_own = headers.origin == address.origin or is_own and (headers.origin or ""):match("//(.*)$") == headers.host
	local whole, entry = path_of(handing, request), entry_page(address.prefix)
	if headers.origin and not is_own then return plain(self, 403, "Requests from other sites aren't allowed.") end
	local device, own, path = device_of(self, request)
	self.device = device
	if path == "/line" then
		if not is_own then return plain(self, 403, "Requests from other sites aren't allowed.") end
		return open_line(self, request, device, function(id, wire) return handing.line:connect(id, wire) end)
	end
	if path == "/told" then
		if not is_own then return plain(self, 403, "Requests from other sites aren't allowed.") end
		return open_line(self, request, device, function(id, wire) return handing.telling:connect(id, wire) end)
	end
	if whole == "/enter" then
		if not is_own then return plain(self, 403, "Requests from other sites aren't allowed.") end
		if request.method ~= "POST" then return plain(self, 405, "Only POST is allowed.") end
		local is_secure = (headers.origin or ""):sub(1, 6) == "https:"
		-- The cookie stays with this address, and a browser sends one that is Secure only over HTTPS. So whoever got it like that never sends it where others can read it.
		local way, key = handing.devices:enter(request.body, headers["user-agent"] or "", is_secure or is_here(headers.origin or ""))
		if not way or not key then return plain(self, 403, "This link has expired or was already used.") end
		way = address.prefix .. "/" .. way .. "/"
		local more = { { "Content-Type", "text/plain; charset=utf-8" },
			{ "Set-Cookie", handing.cookie .. "=" .. key .. ("; Max-Age=%d; Path=%s; HttpOnly; SameSite=Lax"):format(COOKIE_AGE, way) .. (is_secure and "; Secure" or "") } }
		--: is(more, List(Header))
		return answer(self, 200, more, way)
	end
	if device and (path:find("^/to/") or path:find("^/calls/")) and (request.method == "GET" or request.method == "POST" and is_own) then return reach(self, request, device, path) end
	if device and path:find("^/content/") and (request.method == "GET" or request.method == "HEAD") then return reach_content(self, request, device, path) end
	if request.method ~= "GET" and request.method ~= "HEAD" then return plain(self, 405, "Only GET and HEAD are allowed.") end
	local without_body = request.method == "HEAD"
	local function give(status, kind, body, keep, own)
		--: is(status, Number)
		--: is(kind, String)
		--: is(body, String)
		--: is(keep, Optional(Boolean))
		--: is(own, Optional(Map(String, String)))
		--: returns()
		local about = { { "Content-Type", kind } }
		--: is(about, List(Header))
		if (kind:find("^text/") or kind == "application/json") and #body >= PACKED_FROM then
			about[2] = { "Vary", "Accept-Encoding" }
			if http.accepts_encoding(request, "gzip") then
				about[3] = { "Content-Encoding", "gzip" }
				-- What is kept is the same for all.
				local packed = handing.packed[body] or handing.gzip(body)
				if keep then handing.packed[body] = packed end
				body = packed
			end
		end
		answer(self, status, about, body, without_body, keep, own)
	end
	if whole == "/enter.js" then return give(200, "text/javascript; charset=utf-8", ENTER) end
	if whole == "/" then return give(200, "text/html; charset=utf-8", entry) end
	-- The same for a path that a device has and for one that nobody has.
	if not device then
		-- What it has kept from before it was ended goes.
		if own ~= "" then return answer(self, 403, { { "Content-Type", "text/html; charset=utf-8" }, { "Clear-Site-Data", '"cache"' } }, entry, without_body) end
		return give(403, "text/html; charset=utf-8", entry)
	end
	local id = device
	local content = handing.content(path, id, function(asked) return handing.line:first(id, asked) end)
	-- What gave it may have ended the device.
	if self.state == "over" then return end
	if not content then return plain(self, 404, "Not found.") end
	give(content.status or 200, content.media_type, content.body, content.keep, content.headers)
end

-- A request that is whole.
local function take(self, request)
	--: is(self, Visitor)
	--: is(request, http.Request)
	--: returns()
	self.text, self.coming = "", nil
	local done, mistake = pcall(function()
		respond(self, request)
	end)
	if not done then
		self.log("a request failed: " .. mistake)
		close(self)
	end
end

function Visitor:ready()
	local before = self.unsent
	push(self)
	-- The line may have held back until there is room.
	if self.state == "line" and self.unsent < before then self.handing:soon() end
	pour(self)
	if self.state == "over" or self.is_full then return end
	local got = self.connection:read(READ)
	-- Closed, or lost on the way, as happens with each phone. Its page tries again.
	if not got then return close(self) end
	if got == "" then return end
	-- One request for each connection, so what comes after it isn't one.
	if self.state == "asked" or self.state == "giving" then return end
	if self.state == "line" then
		self.reader:add(got)
		-- Nothing more is read until the line has taken what is here.
		self.is_full = true
		watch(self)
		local line = self.line
		if line then line:alive() end
		self.handing:soon()
	elseif self.coming then
		local coming = self.coming
		if not coming then return end
		coming.parts[#coming.parts + 1] = got
		coming.missing, self.ends = coming.missing - #got, self.now_ms() + REQUEST_MS
		if coming.missing > 0 then return end
		local request = coming.request
		request.body = table.concat(coming.parts)
		if coming.missing < 0 then request.body = request.body:sub(1, coming.missing - 1) end
		take(self, request)
	elseif self.state == "request" then
		self.text = self.text .. got
		local request, missing, reason = nil, nil, nil
		--: is(missing, Optional(Number))
		local ok, problem = pcall(function()
			-- Nobody else can make us keep that much.
			request, missing = http.read(self.text, function(asked)
				local device, _, path = device_of(self, asked)
				return device and asked.method == "POST" and path:find("^/to/") and MOST_SENT or 0
			end)
		end)
		--: is(request, Optional(http.Request))
		if not ok then reason = problem end
		if reason then return plain(self, 400, "Invalid request.") end
		local whole = request
		if whole and missing and missing > 0 then
			local coming = { request = whole, parts = { whole.body }, missing = missing } --: is(coming, Coming)
			self.coming, self.text, self.ends = coming, "", self.now_ms() + REQUEST_MS
			self.handing:soon()
		elseif whole then take(self, whole) end
	end
end

-- In a turn that is going on, it says when the next one is; that must not forget this one.
function Handing:soon()
	self.is_soon = true
	self.wake(self.turn, self.now_ms())
end

local function accept(self, connection)
	--: is(self, Handing)
	--: is(connection, Connection)
	--: returns()
	if #self.visitors >= MOST_CONNECTIONS then return connection:close() end
	local now, out = self.now_ms(), {}
	--: is(out, List(String))
	local one = setmetatable({ handing = self, connection = connection, state = "request", text = "", reader = frames.new(self.memory, MOST), line = nil, leave = nil, coming = nil, giving = nil, is_content = false,
		device = nil, out = out, at = 0, unsent = 0, moved = now, is_line = false, is_full = false, ends = now + REQUEST_MS, mode = nil,
		now_ms = self.now_ms, log = self.log }, Visitor)
	--: is(one.line, Optional(telling.Listening))
	--: is(one.leave, Optional(Function({}, {})))
	--: is(one.coming, Optional(Coming)); is(one.giving, Optional(Giving))
	--: is(one.device, Optional(String))
	--: is(one.mode, Optional(String))
	self.visitors[#self.visitors + 1] = one
	watch(one)
	self:soon()
end

local function visitors_of(self)
	--: is(self, Handing)
	--: returns(List(Visitor))
	local some = {}
	--: is(some, List(Visitor))
	for i, one in ipairs(self.visitors) do some[i] = one end
	return some
end

local function turn(self)
	--: is(self, Handing)
	--: returns()
	if self.is_over then return end
	self.is_soon = false
	local wait = self.line:turn()
	local now, next_time = self.now_ms(), nil
	--: is(next_time, Optional(Number))
	if wait then next_time = now + wait end
	local telling_wait = self.telling:turn()
	if telling_wait then next_time = next_time and min(next_time, now + telling_wait) or now + telling_wait end
	local called = {}
	--: is(called, Map(String, calls_module.Calls))
	for device, calls in pairs(self.calls) do called[device] = calls end
	for device, calls in pairs(called) do
		if calls:is_gone() then
			self.calls[device] = nil
			calls:close()
		else
			local calls_wait = calls:turn()
			if calls_wait then next_time = next_time and min(next_time, now + calls_wait) or now + calls_wait end
		end
	end
	for _, one in ipairs(visitors_of(self)) do
		local ends = nil
		--: is(ends, Optional(Number))
		if one.state ~= "line" then ends = one.ends end
		if one.is_content and (one.giving or #one.out > 0) then ends = one.moved + PAUSED_MS
		elseif #one.out > 0 then ends = one.state == "line" and one.moved + STUCK_MS or max(one.ends, one.moved + STUCK_MS) end
		if ends then
			if ends <= now then close(one) else next_time = next_time and min(next_time, ends) or ends end
		end
	end
	self.wake(self.turn, self.is_soon and now or next_time)
end

local function origin_of(text)
	--: is(text, String)
	--: returns(Optional(String))
	local scheme, host = text:lower():match("^(https?)://([%w._:%[%]-]+)/?$")
	if not scheme or not host then return nil end
	return scheme .. "://" .. (host:gsub(scheme == "https" and ":443$" or ":80$", ""))
end
M.origin = origin_of

local function address_in(text)
	--: is(text, String)
	--: returns(Optional(Address))
	local start, path = text:match("^(%a+://[^/]+)(.*)$")
	local origin = start and origin_of(start)
	local prefix = (path or ""):gsub("/+$", "")
	-- What needs no writing otherwise in an address, a cookie and HTML.
	if not origin or prefix ~= "" and not prefix:find("^/[%w._~/-]+$") then return nil end
	return { origin = origin, prefix = prefix }
end
M.address = address_in

local Server = {}
Server.__index = Server

function M.new(o)
	--: is(o, Options)
	--: returns(Server)
	return setmetatable({ o = o }, Server)
end

function Server:hand_out(what)
	--: is(what, What)
	--: returns(Optional(Handing), Optional(String))
	local o = self.o
	if not what.name:find("^[a-z][a-z0-9-]*$") then error("not a name for a cookie: " .. what.name, 0) end
	local came = function() end
	--: is(came, Function({ Connection }, {}))
	local listeners, troubles, port, is_open = {}, {}, what.port, false
	--: is(listeners, List(Listener))
	--: is(troubles, List(String))
	for _, place in ipairs(what.listen_addresses or { "localhost" }) do
		local listener, why = o.listen(port, function(connection) came(connection) end, place)
		if listener then
			listeners[#listeners + 1] = listener
			-- All have the same one, so that it's the same address.
			if listener.port > 0 then port = listener.port end
			if place ~= "localhost" and place:sub(1, 1) ~= "/" then is_open = true end
		else troubles[#troubles + 1] = why or "Can't listen on " .. place end
	end
	if #listeners == 0 then return nil, troubles[1] or "No address to listen on." end
	local addresses, visitors = {}, {}
	--: is(addresses, List(Address))
	--: is(visitors, List(Visitor))
	for i, text in ipairs(what.origins(port)) do
		addresses[i] = address_in(text) or error("not an address: " .. text, 0)
	end
	local devices = devices_of.new({ random = o.random, now_ms = o.now_ms, unix_time = o.unix_time, saved = what.devices, keep = what.save_devices })
	local packed = {}
	--: is(packed, Map(String, String))
	local calls = {}
	--: is(calls, Map(String, calls_module.Calls))
	local function digest(text)
		--: is(text, String)
		--: returns(String)
		local bytes, sum = o.memory.Bytes(max(1, #text)), digests(o.memory)
		bytes:write_string(0, text)
		sum.add(bytes, #text)
		return sum.finish()
	end
	local run, soon = function() end, function() end
	--: is(run, Function({}, {}))
	--: is(soon, Function({}, {}))
	local function on_time() run() end
	local line = lines.new({ things = what.get_shared_objects, stamp = what.stamp, now_ms = o.now_ms, log = o.log, soon = function() soon() end, records = what.records, is_going = what.is_going })
	local find_calls = function() return nil end
	--: is(find_calls, Function({ String }, { Optional(calls_module.Calls) }))
	local tells = telling.new({ calls = function(device) return find_calls(device) end, now_ms = o.now_ms, log = o.log, soon = function() soon() end })
	local one = setmetatable({ telling = tells, listeners = listeners, troubles = troubles, addresses = addresses, is_open = is_open, visitors = visitors, devices = devices, line = line, content = what.content, gzip = deflate(o.memory).gzip, digest = digest, beginnings = what.get_root_writers, only_reads = what.only_reads, calls = calls, random = o.random, began_ms = o.now_ms(), packed = packed,
		cookie = "key-" .. what.name, port = port, is_over = false, is_soon = false, turn = on_time, wake = o.schedule, memory = o.memory, now_ms = o.now_ms,
		log = o.log }, Handing)
	run, soon = function() turn(one) end, function() one:soon() end
	find_calls = function(device) return calls_of(one, device) end
	came = function(connection) accept(one, connection) end
	return one
end

function Handing:invite(gives, at)
	--: is(gives, Optional(String))
	--: is(at, Optional(String))
	--: returns(String)
	local first, own = self.addresses[1], at and address_in(at)
	local address = own or first
	return (address and address.origin .. address.prefix or "") .. "/#" .. self.devices:invite(gives)
end

function Handing:left(link)
	--: is(link, String)
	--: returns(Optional(Number))
	return self.devices:left(link:match("#(%x+)$") or "")
end

function Handing:pages(id)
	--: is(id, String)
	return self.line:pages(id)
end

function Handing:finish(id)
	--: is(id, String)
	--: returns()
	self.devices:finish(id)
	self.line:forget(id)
	self.telling:forget(id)
	local calls = self.calls[id]
	self.calls[id] = nil
	if calls then calls:close() end
	-- Also a page or a file that is on its way.
	for _, one in ipairs(visitors_of(self)) do
		if one.device == id and not one.is_line then close(one, true) end
	end
end

function Handing:stop()
	if self.is_over then return end
	self.is_over = true
	self.wake(self.turn, nil)
	for _, one in ipairs(self.listeners) do one:close() end
	self.devices:close()
	self.line:stop()
	self.telling:stop()
	for _, calls in pairs(self.calls) do calls:close() end
	self.calls = {}
	for _, one in ipairs(visitors_of(self)) do close(one) end
end

M.Handing = Handing
M.Server = Server

return M
