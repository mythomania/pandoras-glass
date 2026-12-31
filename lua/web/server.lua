-- Hands things to pages on other devices: the page and its files over HTTP, then the line (web.shared_object_server) over a WebSocket. A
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
--       a browser all of it lies in a path of the device's own (web.device_registry), so addresses in it have to be relative: "ui.js", "line".
--       keep: a browser may keep it for ever, as for web.page_files'; nothing of the person's is to be kept. first(asked): web.shared_object_server's line:first
--       for this device, for the page to bring along.
--       headers: instead of ours of the same name, for what a frame in the page shows (pages.sandboxed_iframe); such a page can only be in a frame if they say so.
--       status: 200 if it isn't said; 204 for an address that only tells us something, and leaves the browser where it is.
--       A body can't contain scripts that a browser would run: only files are allowed as such.
--     reached(device) -> what the device begins at, for web.resource_server; or nil: it reaches nothing. All that they give out can be reached from there, at "to/…"
--       The content of a file is also at "content/{at}?type=video/mp4", or "content/{at}?save=NAME" for a download, for elements and links that load it themselves. It's read as it's sent, and a part
--       of it can be asked for (Range). Only types that a browser runs nothing of are allowed there; anything else is a download
--     only_reads(device): whether the functions that change something are missing for it; nil: none are
--     things(device), stamp, records, is_going(): web.shared_object_server's. devices, keep(list): what web.device_registry has as `saved` and `keep`
--   server.origin(text) -> an address as a browser writes it, small and without the usual port, or nil if it isn't one of a whole name
--   server.is_here(link) -> whether it leads every device to itself, so that only what is on this computer gets here by it, or through a tunnel such as that of SSH
--   server.address(text) -> { origin, prefix }, or nil: the same, which may have a path; prefix: "" or as "/files"
--   handing:invite(gives, at) -> a link that lets one device in, once and for five minutes. gives: as for web.device_registry. at: the address that it begins with; nil: the first of origins
--   handing.troubles: why it doesn't listen at some of the places
--   handing:left(link) -> for how many ms it still lets somebody in, or nil
--   handing.devices: web.device_registry, to list them; handing:pages(id) -> how many pages it has open
--   handing:finish(id): ends a device, all of its pages at once
--   handing:stop(): ends all, and listens no more. Devices stay let in, for the next time
local deflate = require("deflate")
local call_registry = require("web.call_registry")
local device_registry = require("web.device_registry")
local dns = require("net.dns")
local create_sha256 = require("object_store.incremental_sha256")
local websocket_frames = require("web.websocket_frames")
local hash = require("web.hash")
local http = require("web.http")
local percent_encoding = require("web.percent_encoding")
local shared_object_server = require("web.shared_object_server")
local memories = require("bind.memory")
local json = require("web.json")
local resource_server = require("web.resource_server")
local results = require("results")
local event_stream = require("web.event_stream")

--: extends(shared_object_server.Connection, event_stream.ConnectionListener)
--: extends(event_stream.WebSocketConnection, shared_object_server.WebSocketConnection)

local M = {}

local max, min = math.max, math.min

-- A message (bytes): the ids of 100,000 things are 1.3 MB.
local MAX_MESSAGE_BYTES = 4 * 1024 * 1024
-- Read or written at once (bytes).
local MAX_TRANSFER_BYTES = 65536
-- With so many connections, further ones are closed at once.
local MAX_CONNECTIONS = 128
-- What a page can send at once, such as a file; larger ones go in pieces (bytes).
local MAX_CALL_BODY_BYTES = 32 * 1024 * 1024
-- How long a request may take to come, an answer without any progress, and the other side to close (ms).
local REQUEST_TIMEOUT_MS, WRITE_TIMEOUT_MS, CLOSE_TIMEOUT_MS = 10000, 30000, 2000
-- Of a content that is sent as it's read: read at once (bytes), and how long the other side may take nothing of it, as a player that is paused does (ms).
local CONTENT_CHUNK_BYTES, CONTENT_WRITE_TIMEOUT_MS = 2 ^ 18, 10 * 60 * 1000
-- How long something may take that was asked for, such as a folder of a far machine (ms).
local RESPONSE_TIMEOUT_MS = 10 * 60 * 1000
-- RFC 6455, section 1.3
local WEBSOCKET_HANDSHAKE_GUID = "258EAFA5-E914-47DA-95CA-C5AB0DC85B11"
-- As long as browsers allow (seconds).
local COOKIE_MAX_AGE_SECONDS = 400 * 24 * 3600
-- What is shorter fits into a packet as it is (bytes).
local MIN_COMPRESSED_BYTES = 1000
-- A browser keeps it, and asks each time whether it's still the same.
local REVALIDATED_CACHE_CONTROL = "private, no-cache"

--: local HttpHeader = http.HttpHeader
--: Connection = { read = Method({ Number }, { Optional(String), Optional(String) }), write = Method({ String }, { Optional(Number), Optional(String) }), watch = Method({ Optional(Function({}, {})), Optional(String) }, {}), close = Method({}, {}), drop = Method({}, {}) }
--: Listener = { port = Number, close = Method({}, {}) }
--: HttpContent = { media_type = String, body = String, is_cacheable = Optional(Boolean), header_overrides = Optional(Map(String, String)), status = Optional(Number) }
--: InitialValuesReader = Function({ List(String) }, { String })
--: WebServerOptions = { listen = Function({ Number, Function({ Connection }, {}), Optional(String) }, { Optional(Listener), Optional(String) }), schedule = Function({ Function({}, {}), Optional(Number) }, {}), memory = memories.Memory, now_ms = Function({}, { Number }), unix_time = Function({}, { Number }), random = Function({ Number }, { String }), log = Function({ String }, {}) }
--: BaseUrl = { origin = String, url_path_prefix = String }
--: SiteOptions = { site_name = String, port = Number, listen_addresses = Optional(List(String)), get_base_urls = Function({ Number }, { List(String) }), get_content = Function({ String, String, InitialValuesReader }, { Optional(HttpContent) }), get_root_writers = Optional(Function({ String }, { Optional(resource_server.RootWriters) })), is_device_read_only = Optional(Function({ String }, { Boolean })), get_shared_objects = Function({ String }, { shared_object_server.SharedObjects }), page_build_id = String, page_state_store = Optional(shared_object_server.PageStateStore), has_running_changes = Optional(Function({}, { Boolean })), saved_devices = Optional(device_registry.SavedDevices), save_devices = Optional(Function({ device_registry.SavedDevices }, {})) }

local SECURITY_HEADERS = {
	{ "Content-Security-Policy", "default-src 'none'; script-src 'self'; style-src 'self'; img-src 'self' blob:; media-src 'self'; font-src 'self'; connect-src 'self'; base-uri 'none'; form-action 'none'; frame-ancestors 'none'; frame-src 'self'" },
	{ "X-Content-Type-Options", "nosniff" }, { "Referrer-Policy", "no-referrer" }, { "Cross-Origin-Resource-Policy", "same-origin" },
	{ "Cross-Origin-Opener-Policy", "same-origin" },
}
--: is(SECURITY_HEADERS, List(HttpHeader))

-- For what only the page's own program reads, and nobody opens. It's paid for with each of them.
local DATA_SECURITY_HEADERS = { { "X-Content-Type-Options", "nosniff" }, { "Cross-Origin-Resource-Policy", "same-origin" } }
--: is(DATA_SECURITY_HEADERS, List(HttpHeader))

-- What a device gets that isn't let in. The word of a link stands after "#", which a browser sends to nobody, so it takes a script.
-- prefix: what comes before all of our paths.
local function create_entry_page(path_prefix)
	--: is(path_prefix, String)
	--: returns(String)
	return [[<!DOCTYPE html>
<html lang="en">
<meta charset="utf-8">
<meta name="viewport" content="width=device-width">
<title>Not connected</title>
<p id="says">This device isn't connected. Create a new link on the computer and open it here.</p>
<script src="]] .. path_prefix .. [[/enter.js"></script>
</html>
]]
end
-- The path of the device is kept for this origin, port included; a cookie would tell it to other ports.
local ENTRY_SCRIPT = [[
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
--: ContentTransfer = { read_byte_range = Function({ Number, Number, results.ResultCallback(String) }, { results.Operation }), next_offset = Number, end_offset = Optional(Number), is_chunk_requested = Boolean }
--: IncompleteRequest = { request = http.HttpRequest, parts = List(String), missing_byte_count = Number }

local function is_local_link(link)
	--: is(link, String)
	--: returns(Boolean)
	local host = link:match("^%l+://(%[[^%]]*%])") or link:match("^%l+://([^:/]+)") or ""
	return host == "localhost" or host:sub(-10) == ".localhost" or host == "[::1]" or host:find("^127%.%d+%.%d+%.%d+$") ~= nil
end
M.is_local_link = is_local_link

local HostedSite = {}
HostedSite.__index = HostedSite

-- One connection. As a request comes; "asked", while what it asked for is on its way; "giving", while a content is read and sent; as "line", a WebSocket; or "ending": what is still to be sent goes out, and then
-- the other side closes.
local HttpConnection = {}
HttpConnection.__index = HttpConnection

local function get_watch_mode(self)
	--: is(self, HttpConnection)
	--: returns(Optional(String))
	local content_transfer = self.content_transfer
	local wants_write, wants_read = #self.unsent_chunks > 0 or content_transfer ~= nil and not content_transfer.is_chunk_requested, not self.is_reading_paused
	return wants_write and (wants_read and "both" or "write") or wants_read and "read" or nil
end

-- is_cut: what was sent and hasn't arrived isn't to arrive any more.
local function close_connection(self, discards_unsent)
	--: is(self, HttpConnection)
	--: is(discards_unsent, Optional(Boolean))
	--: returns()
	local websocket_listener, stop_waiting = self.websocket_listener, self.stop_waiting
	self.unsent_chunks, self.unsent_byte_count, self.content_transfer = {}, 0, nil
	self.connection_state = "over"
	if stop_waiting then
		self.stop_waiting = nil
		stop_waiting()
	end
	if websocket_listener then
		self.websocket_listener = nil
		websocket_listener:on_connection_closed()
	end
	if discards_unsent then self.connection:drop() else self.connection:close() end
	local http_connections = self.hosted_site.http_connections
	for index, http_connection in ipairs(http_connections) do
		if http_connection == self then
			table.remove(http_connections, index)
			break
		end
	end
end

local function update_watch(self)
	--: is(self, HttpConnection)
	--: returns()
	if self.connection_state == "over" then return end
	local mode = get_watch_mode(self)
	if mode == self.watch_mode then return end
	self.watch_mode = mode
	self.connection:watch(mode and function() self:on_ready() end or nil, mode)
end

-- Sends what there's room for.
local function write_pending(self)
	--: is(self, HttpConnection)
	--: returns()
	while true do
		local first_chunk = self.unsent_chunks[1]
		if not first_chunk then break end
		local written_count = self.connection:write((first_chunk:sub(self.written_offset + 1, self.written_offset + MAX_TRANSFER_BYTES)))
		if not written_count then return close_connection(self) end
		if written_count == 0 then break end
		self.written_offset, self.unsent_byte_count, self.last_progress_at_ms = self.written_offset + written_count, self.unsent_byte_count - written_count, self.now_ms()
		if self.written_offset == #first_chunk then
			table.remove(self.unsent_chunks, 1)
			self.written_offset = 0
		end
	end
	update_watch(self)
end

local function queue_bytes(self, bytes)
	--: is(self, HttpConnection)
	--: is(bytes, String)
	--: returns()
	if #self.unsent_chunks == 0 then self.last_progress_at_ms = self.now_ms() end
	self.unsent_chunks[#self.unsent_chunks + 1] = bytes
	self.unsent_byte_count = self.unsent_byte_count + #bytes
	write_pending(self)
end

local function close_after_write(self)
	--: is(self, HttpConnection)
	--: returns()
	if self.connection_state == "over" then return end
	self.connection_state, self.is_reading_paused, self.deadline_ms = "ending", false, self.now_ms() + CLOSE_TIMEOUT_MS
	update_watch(self)
	self.hosted_site:schedule_processing()
end

-- Ends a WebSocket. What hasn't left yet doesn't leave any more; if a frame has left in part, not even the reason can.
local function close_websocket(self, close_code)
	--: is(self, HttpConnection)
	--: is(close_code, Number)
	--: returns()
	if self.connection_state ~= "line" then return end
	if self.written_offset > 0 then return close_connection(self) end
	self.unsent_chunks, self.unsent_byte_count, self.websocket_listener = {}, 0, nil
	self.connection_state = "ending"
	queue_bytes(self, websocket_frames.encode_close_frame(close_code))
	close_after_write(self)
end

-- own: instead of ours of the same name. keep: whether a browser may for a year, without asking whether it's still the same; or how it may. Only the browser, not what stands between.
local function send_response(self, status, extra_headers, body, without_body, cache_policy, header_overrides, security_headers)
	--: is(self, HttpConnection)
	--: is(status, Number)
	--: is(extra_headers, List(HttpHeader))
	--: is(body, String)
	--: is(without_body, Optional(Boolean))
	--: is(cache_policy, Optional(OneOf(Boolean, String)))
	--: is(header_overrides, Optional(Map(String, String)))
	--: is(security_headers, Optional(List(HttpHeader)))
	--: returns()
	local headers = { { "Cache-Control", type(cache_policy) == "string" and cache_policy or cache_policy and "private, max-age=31536000, immutable" or "no-store" } }
	--: is(headers, List(HttpHeader))
	for _, header in ipairs(security_headers or SECURITY_HEADERS) do headers[#headers + 1] = { header[1], header_overrides and header_overrides[header[1]] or header[2] } end
	for _, header in ipairs(extra_headers) do headers[#headers + 1] = header end
	self.connection_state = "ending"
	queue_bytes(self, http.serialize_response(status, headers, body, without_body))
	close_after_write(self)
end

local function send_plain_text(self, status, text)
	--: is(self, HttpConnection)
	--: is(status, Number)
	--: is(text, String)
	--: returns()
	local headers = { { "Content-Type", "text/plain; charset=utf-8" } }
	--: is(headers, List(HttpHeader))
	send_response(self, status, headers, text)
end

-- The next message for the line; whatever else a browser says is dealt with here.
local function read_next_message(self)
	--: is(self, HttpConnection)
	--: returns(Optional(String))
	local frame_reader, pong_payload = self.frame_reader, nil
	--: is(pong_payload, Optional(String))
	while self.connection_state == "line" do
		local message, error_message = nil, nil
		local is_success, caught_error_message = pcall(function()
			message = frame_reader:read_next_message()
		end)
		--: is(message, Optional(websocket_frames.WebSocketMessage))
		if not is_success then error_message = caught_error_message end
		if error_message then
			self.log("a page was refused: " .. error_message)
			local websocket_listener = self.websocket_listener
			if websocket_listener then websocket_listener:on_connection_closed() end
			close_websocket(self, 4000)
			return nil
		end
		-- Of many pings, only the last wants an answer (RFC 6455, section 5.5.3).
		if message and message.discriminator == "ping" then
			pong_payload = message.data
		elseif message and message.discriminator == "close" then
			local websocket_listener = self.websocket_listener
			if websocket_listener then websocket_listener:on_connection_closed() end
			close_websocket(self, 1000)
			return nil
		else
			local text = message and message.discriminator == "text" and message.text or nil
			if text or not message then
				if pong_payload then queue_bytes(self, websocket_frames.encode_pong_frame(pong_payload)) end
				if text and self.connection_state == "line" then return text end
				if not message then
					self.is_reading_paused = false
					update_watch(self)
					return nil
				end
			end
		end
	end
	return nil
end

-- connect(device, wire): who listens from then on, or nil
local function open_websocket(self, request, device_id, connect_listener)
	--: is(connect_listener, Function({ String, event_stream.WebSocketConnection }, { Optional(event_stream.ConnectionListener) }))
	--: is(self, HttpConnection)
	--: is(request, http.HttpRequest)
	--: is(device_id, Optional(String))
	--: returns()
	local headers, hosted_site = request.headers, self.hosted_site
	local websocket_key = headers["sec-websocket-key"] or ""
	if request.method ~= "GET" or (headers.upgrade or ""):lower() ~= "websocket" or not (headers.connection or ""):lower():find("upgrade", 1, true)
		or headers["sec-websocket-version"] ~= "13" or #websocket_key ~= 24 or not websocket_key:find("^[%w+/]+==$") then
		return send_plain_text(self, 400, "Not a valid WebSocket request.")
	end
	self.connection_state, self.is_websocket = "line", true
	local upgrade_headers = { { "Upgrade", "websocket" }, { "Connection", "Upgrade" }, { "Sec-WebSocket-Accept", hash.base64_from_bytes(hash.sha1(websocket_key .. WEBSOCKET_HANDSHAKE_GUID)) } }
	--: is(upgrade_headers, List(HttpHeader))
	queue_bytes(self, http.serialize_response(101, upgrade_headers, ""))
	if self.connection_state ~= "line" then return end
	-- A page can't see why a request was refused, only why a connection ended.
	if not device_id then
		-- The answer has to leave as a whole, else the reason can't follow it.
		if #self.unsent_chunks > 0 then return close_connection(self) end
		return close_websocket(self, 4001)
	end
	self.frame_reader:add_bytes(request.bytes_after_request)
	self.is_reading_paused = true
	local websocket = {
		read_message = function() return read_next_message(self) end,
		send = function(text) queue_bytes(self, websocket_frames.encode_text_frame(text)) end,
		get_unsent_byte_count = function() return self.unsent_byte_count end,
		close = function(close_code) close_websocket(self, close_code) end,
	}
	--: is(websocket, event_stream.WebSocketConnection)
	local websocket_listener = connect_listener(device_id, websocket)
	self.websocket_listener = websocket_listener
	if not websocket_listener then return close_websocket(self, 1001) end
	hosted_site:schedule_processing()
end

-- The address by which a request came, by its Host; nil: it isn't one of ours.
local function find_base_url(self, request)
	--: is(self, HostedSite)
	--: is(request, http.HttpRequest)
	--: returns(Optional(BaseUrl))
	local host = request.headers.host or ""
	for _, base_url in ipairs(self.base_urls) do
		if base_url.origin:match("//(.*)$") == host then return base_url end
	end
	-- No other site can have a number as its name, so these are safe from DNS rebinding.
	local ip_address = host:match("^%[([%x:.]+)%]") or host:match("^(%d+%.%d+%.%d+%.%d+)")
	local port = host:match("[%]%d]:(%d+)$") or "80"
	if self.is_reachable_from_network and ip_address and dns.address(ip_address) and port == ("%d"):format(self.port) then return { origin = "http://" .. host, url_path_prefix = "" } end
	return nil
end

-- Reads the next piece of a content once the one before has left. Called at most once in a turn of the program, so that a large file doesn't keep everything else waiting.
local function send_next_chunk(self)
	--: is(self, HttpConnection)
	--: returns()
	local content_transfer = self.content_transfer
	if not content_transfer or content_transfer.is_chunk_requested or #self.unsent_chunks > 0 then return end
	local end_offset = content_transfer.end_offset
	local byte_count = end_offset and min(CONTENT_CHUNK_BYTES, end_offset - content_transfer.next_offset) or CONTENT_CHUNK_BYTES
	content_transfer.is_chunk_requested = true
	local operation = content_transfer.read_byte_range(content_transfer.next_offset, byte_count, function(result)
		--: is(result, results.Result(String))
		if self.content_transfer ~= content_transfer then return end
		self.stop_waiting = nil
		content_transfer.is_chunk_requested = false
		-- The browser sees that it's incomplete, as the size was said before, or the end of the last part is missing.
		if result.discriminator ~= "done" or end_offset and #result.value < byte_count then
			self.log("a file couldn't be sent to its end: " .. (result.discriminator ~= "done" and result.discriminator ~= "stopped" and result.error_message or "it's shorter than expected"))
			return close_connection(self, true)
		end
		local bytes = result.value
		content_transfer.next_offset = content_transfer.next_offset + #bytes
		local is_last_chunk = end_offset and content_transfer.next_offset >= end_offset or not end_offset and #bytes < byte_count
		if is_last_chunk then self.content_transfer = nil end
		queue_bytes(self, end_offset and bytes or http.encode_chunk(bytes) .. (is_last_chunk and http.LAST_CHUNK or ""))
		if is_last_chunk then close_after_write(self) end
	end)
	if self.content_transfer == content_transfer and content_transfer.is_chunk_requested then
		self.stop_waiting = operation.cancel
		update_watch(self)
	end
end

-- Browsers show it with a viewer of their own, whose scripts reach nothing of ours. No viewer begins in a sandbox.
local PDF_MEDIA_TYPE = "application/pdf"

-- An <img> runs none of its scripts and loads nothing from outside. Opened by its address, it's a page: in a sandbox of its own, without scripts, and only with what is in the file.
local SVG_MEDIA_TYPE, SVG_CONTENT_SECURITY_POLICY = "image/svg+xml", "default-src 'none'; style-src 'unsafe-inline'; img-src data:; font-src data:; sandbox"

-- Whether a browser may be told that it's of this type. Of others, such as HTML, it could run scripts, which would have all that the page has.
local function is_displayable(media_type)
	--: is(media_type, String)
	--: returns(Boolean)
	return media_type == PDF_MEDIA_TYPE or media_type == SVG_MEDIA_TYPE or media_type:find("^video/[%w.+-]+$") ~= nil or media_type:find("^audio/[%w.+-]+$") ~= nil or media_type:find("^image/[%w.+-]+$") ~= nil and not media_type:find("svg", 1, true) and not media_type:find("xml", 1, true)
end

-- A content, or the part of it that was asked for.
local function send_content(self, request, content_reader)
	--: is(self, HttpConnection); is(request, http.HttpRequest); is(content_reader, resource_server.ContentReader)
	--: returns()
	local query, size_bytes, entity_tag = "&" .. request.query, content_reader.size_bytes, content_reader.content_tag and '"' .. content_reader.content_tag .. '"'
	local media_type, download_name = percent_encoding.decode(query:match("&type=([^&]*)") or ""):lower(), percent_encoding.decode(query:match("&save=([^&]*)") or "")
	local headers = { { "Cache-Control", REVALIDATED_CACHE_CONTROL }, { "Content-Type", is_displayable(media_type) and media_type or "application/octet-stream" }, { "Content-Security-Policy", media_type == SVG_MEDIA_TYPE and SVG_CONTENT_SECURITY_POLICY or "default-src 'none'; " .. (media_type == PDF_MEDIA_TYPE and "frame-ancestors 'self'" or "sandbox") } } --: is(headers, List(HttpHeader))
	for _, header in ipairs(DATA_SECURITY_HEADERS) do headers[#headers + 1] = header end
	if download_name ~= "" or not is_displayable(media_type) then
		-- RFC 6266, section 4.3
		headers[#headers + 1] = { "Content-Disposition", "attachment" .. (download_name ~= "" and "; filename*=UTF-8''" .. download_name:gsub("[^%w._-]", function(character) return ("%%%02X"):format(character:byte() or 0) end) or "") }
	end
	if entity_tag then headers[#headers + 1] = { "ETag", entity_tag } end
	local status, start_offset, end_offset = 200, 0, size_bytes
	if size_bytes then
		headers[#headers + 1] = { "Accept-Ranges", "bytes" }
		local range_start, range_end = http.parse_range(request, size_bytes, entity_tag)
		if range_end == true then
			headers[#headers + 1] = { "Content-Range", ("bytes */%.0f"):format(size_bytes) }
			queue_bytes(self, http.serialize_response(416, headers, ""))
			return close_after_write(self)
		end
		if range_start and type(range_end) == "number" then
			status, start_offset, end_offset = 206, range_start, range_end
			headers[#headers + 1] = { "Content-Range", ("bytes %.0f-%.0f/%.0f"):format(start_offset, range_end - 1, size_bytes) }
		end
	end
	if entity_tag and status == 200 and request.headers["if-none-match"] == entity_tag then
		queue_bytes(self, http.serialize_response(304, headers, ""))
		return close_after_write(self)
	end
	self.connection_state, self.is_content_response, self.last_progress_at_ms = "giving", true, self.now_ms()
	local is_empty = request.method == "HEAD" or end_offset ~= nil and start_offset >= end_offset
	if not is_empty then
		local content_transfer = { read_byte_range = content_reader.read_byte_range, next_offset = start_offset, end_offset = end_offset, is_chunk_requested = false } --: is(content_transfer, ContentTransfer)
		self.content_transfer = content_transfer
	end
	queue_bytes(self, http.serialize_response_head(status, headers, end_offset and end_offset - start_offset))
	if is_empty and self.connection_state ~= "over" then close_after_write(self) end
end

-- The path without what comes before all of ours, which a proxy may have left there.
local function path_without_prefix(self, request)
	--: is(self, HostedSite)
	--: is(request, http.HttpRequest)
	--: returns(String)
	local base_url, path = find_base_url(self, request), request.path
	local path_prefix = base_url and base_url.url_path_prefix or ""
	if path_prefix == "" then return path end
	if path == path_prefix then return "/" end
	return path:sub(1, #path_prefix + 1) == path_prefix .. "/" and path:sub(#path_prefix + 1) or path
end

-- What was asked for at "to/…", when it's there.
local function send_resource_response(self, request, response, is_cacheable)
	--: is(self, HttpConnection)
	--: is(request, http.HttpRequest)
	--: is(response, resource_server.HttpResponse)
	--: is(is_cacheable, Boolean)
	--: returns()
	local headers, body = { { "Content-Type", response.response_content_type } }, response.body
	--: is(headers, List(HttpHeader))
	if response.retry_after_seconds then headers[2] = { "Retry-After", ("%d"):format(response.retry_after_seconds) } end
	if not is_cacheable then
		if #body >= MIN_COMPRESSED_BYTES and response.response_content_type == "application/json" and http.accepts_encoding(request, "gzip") then
			headers[#headers + 1] = { "Content-Encoding", "gzip" }
			body = self.hosted_site.gzip(body)
		end
		return send_response(self, response.status, headers, body, nil, nil, nil, DATA_SECURITY_HEADERS)
	end
	local cache_policy = response.is_response_immutable or REVALIDATED_CACHE_CONTROL
	-- Of what is in it, however it's packed.
	local entity_tag = 'W/"' .. hash.hex_from_bytes(self.hosted_site.calculate_sha256(body)):sub(1, 32) .. '"'
	headers[#headers + 1] = { "ETag", entity_tag }
	-- What a 304 leaves out stays as it was (RFC 9111, section 3.2).
	if request.headers["if-none-match"] == entity_tag then return send_response(self, 304, headers, "", nil, cache_policy, nil, {}) end
	headers[#headers + 1] = { "Vary", "Accept-Encoding" }
	if #body >= MIN_COMPRESSED_BYTES and response.response_content_type == "application/json" and http.accepts_encoding(request, "gzip") then
		headers[#headers + 1] = { "Content-Encoding", "gzip" }
		body = self.hosted_site.gzip(body)
	end
	send_response(self, response.status, headers, body, nil, cache_policy, nil, DATA_SECURITY_HEADERS)
end

local function get_call_registry(self, device_id)
	--: is(self, HostedSite)
	--: is(device_id, String)
	--: returns(Optional(call_registry.CallRegistry))
	local get_root_writers, is_device_read_only, device_calls = self.get_root_writers, self.is_device_read_only, self.registries_by_device[device_id]
	if not device_calls then
		local root_writers = get_root_writers and get_root_writers(device_id)
		if not root_writers then return nil end
		device_calls = call_registry.new({ now_ms = self.now_ms, random = self.random, program_started_at_ms = self.started_at_ms, schedule_processing = function() self:schedule_processing() end,
			resource_server = resource_server.new({ root_writers = root_writers, log = self.log, create_change_key = not (is_device_read_only and is_device_read_only(device_id)) and function() return hash.hex_from_bytes(self.random(16)) end or nil }) })
		self.registries_by_device[device_id] = device_calls
	end
	device_calls:mark_used()
	return device_calls
end

-- What is asked for at "to/{at}/{function}" and "calls/{key}". path: without the device's own
local function handle_resource_request(self, request, device_id, path)
	--: is(self, HttpConnection)
	--: is(request, http.HttpRequest)
	--: is(device_id, String)
	--: is(path, String)
	--: returns()
	local headers, is_change = request.headers, request.method == "POST"
	local device_calls = get_call_registry(self.hosted_site, device_id)
	if not device_calls then return send_plain_text(self, 404, "Not found.") end
	local encoded_address, method_name = path:match("^/to/([^/]+)/?([%w_]*)$")
	local call_key, path_suffix = path:match("^/calls/(%x+)(.*)$")
	local is_patient = not (headers.prefer or ""):find("respond-async", 1, true)
	local on_response = function(response)
		self.stop_waiting = nil
		if self.connection_state == "asked" then send_resource_response(self, request, response, response.status == 200 and response.response_sensitivity ~= "a password" and not is_change) end
	end --: is(on_response, call_registry.HttpResponseCallback)
	self.connection_state, self.deadline_ms = "asked", self.now_ms() + RESPONSE_TIMEOUT_MS
	local stop_waiting = nil
	--: is(stop_waiting, Optional(Function({}, {})))
	if call_key and #call_key == 32 and path_suffix == "/stop" and is_change then
		device_calls:cancel_call(call_key)
		return send_response(self, 204, {}, "", nil, nil, nil, DATA_SECURITY_HEADERS)
	elseif call_key and #call_key == 32 and path_suffix == "" and not is_change then stop_waiting = device_calls:find_response(call_key, is_patient, function(response)
			-- A change's result isn't what is at this address for good.
			self.stop_waiting = nil
			if self.connection_state == "asked" then send_resource_response(self, request, response, false) end
		end)
	elseif not encoded_address or not method_name then return send_plain_text(self, 404, "Not found.")
	elseif is_change then
		local change_key, argument, parse_error_message = headers["idempotency-key"], nil, nil
		--: is(argument, Optional(json.Json))
		if change_key and not (change_key:find("^%x+$") and #change_key == 32) then return send_plain_text(self, 400, "Invalid key.") end
		-- A text that is all of what a function takes comes as it is.
		if headers["content-type"] == "application/octet-stream" then argument = request.body
		elseif request.body ~= "" then argument, parse_error_message = json.parse_surrogateescape(request.body) end
		if parse_error_message then return send_plain_text(self, 400, "Invalid JSON.") end
		stop_waiting = device_calls:handle_change(change_key or hash.hex_from_bytes(self.hosted_site.random(16)), percent_encoding.decode(encoded_address), method_name, argument, is_patient, on_response)
	else stop_waiting = device_calls:handle_read(percent_encoding.decode(encoded_address), method_name, request.query, is_patient, on_response) end
	if self.connection_state == "asked" then self.stop_waiting = stop_waiting end
end

-- What is at "content/{at}". It's found again for each request, by the same way as all that the device asks for.
local function handle_content_request(self, request, device_id, path)
	--: is(self, HttpConnection); is(request, http.HttpRequest); is(device_id, String); is(path, String)
	--: returns()
	local device_calls, encoded_address = get_call_registry(self.hosted_site, device_id), path:match("^/content/([^/]+)$")
	if not device_calls or not encoded_address then return send_plain_text(self, 404, "Not found.") end
	self.connection_state, self.deadline_ms = "asked", self.now_ms() + RESPONSE_TIMEOUT_MS
	local operation = device_calls:open_content(percent_encoding.decode(encoded_address), function(result)
		self.stop_waiting = nil
		if self.connection_state ~= "asked" then return end
		if result.discriminator ~= "done" then return send_plain_text(self, result.discriminator == "not now" and 503 or 404, result.discriminator ~= "stopped" and result.error_message or "It was stopped.") end
		send_content(self, request, result.value)
	end)
	if self.connection_state == "asked" then self.stop_waiting = operation.cancel end
end

-- The device that a request comes from, or nil; its own path; and the rest of the address, which is all of it if it has none.
-- What devices were given before the program's name changed. They keep it as long as any other.
local PREVIOUS_COOKIE_NAME = "key-everything"

local function identify_device(self, request)

	--: is(self, HttpConnection)
	--: is(request, http.HttpRequest)
	--: returns(Optional(String), String, String)
	local hosted_site, device_id = self.hosted_site, nil
	--: is(device_id, Optional(String))
	local full_path = path_without_prefix(hosted_site, request)
	local device_path, path = full_path:match("^/(%x+)(/.*)$")
	if not device_path or not path or #device_path ~= 32 then device_path, path = "", full_path end
	for _, cookie_name in ipairs({ hosted_site.cookie_name, PREVIOUS_COOKIE_NAME }) do for _, secret_key in ipairs(http.list_cookie_values(request, cookie_name)) do
		-- As a stranger can send any number of them.
		if not device_id and #secret_key == 64 then device_id = hosted_site.device_registry:find_device_id(device_path, secret_key) end
	end end
	return device_id, device_path, path
end

local function handle_request(self, request)
	--: is(self, HttpConnection)
	--: is(request, http.HttpRequest)
	--: returns()
	local hosted_site, headers = self.hosted_site, request.headers
	-- Any web page can give a name of its own this machine's address, and would then count as this page (DNS rebinding).
	local base_url = find_base_url(hosted_site, request)
	if not base_url then return send_plain_text(self, 421, "Unknown host name.") end
	local is_same_origin = false
	for _, known_base_url in ipairs(hosted_site.base_urls) do if known_base_url.origin == headers.origin then is_same_origin = true end end
	is_same_origin = headers.origin == base_url.origin or is_same_origin and (headers.origin or ""):match("//(.*)$") == headers.host
	local full_path, entry_html = path_without_prefix(hosted_site, request), create_entry_page(base_url.url_path_prefix)
	if headers.origin and not is_same_origin then return send_plain_text(self, 403, "Requests from other sites aren't allowed.") end
	local device_id, device_path, path = identify_device(self, request)
	self.device_id = device_id
	if path == "/line" then
		if not is_same_origin then return send_plain_text(self, 403, "Requests from other sites aren't allowed.") end
		return open_websocket(self, request, device_id, function(connected_device_id, websocket) return hosted_site.shared_object_server:connect(connected_device_id, websocket) end)
	end
	if path == "/told" then
		if not is_same_origin then return send_plain_text(self, 403, "Requests from other sites aren't allowed.") end
		return open_websocket(self, request, device_id, function(connected_device_id, websocket) return hosted_site.event_stream:connect(connected_device_id, websocket) end)
	end
	if full_path == "/enter" then
		if not is_same_origin then return send_plain_text(self, 403, "Requests from other sites aren't allowed.") end
		if request.method ~= "POST" then return send_plain_text(self, 405, "Only POST is allowed.") end
		local is_secure = (headers.origin or ""):sub(1, 6) == "https:"
		-- The cookie stays with this address, and a browser sends one that is Secure only over HTTPS. So whoever got it like that never sends it where others can read it.
		local new_device_path, secret_key = hosted_site.device_registry:register_device(request.body, headers["user-agent"] or "", is_secure or is_local_link(headers.origin or ""))
		if not new_device_path or not secret_key then return send_plain_text(self, 403, "This link has expired or was already used.") end
		new_device_path = base_url.url_path_prefix .. "/" .. new_device_path .. "/"
		local extra_headers = { { "Content-Type", "text/plain; charset=utf-8" },
			{ "Set-Cookie", hosted_site.cookie_name .. "=" .. secret_key .. ("; Max-Age=%d; Path=%s; HttpOnly; SameSite=Lax"):format(COOKIE_MAX_AGE_SECONDS, new_device_path) .. (is_secure and "; Secure" or "") } }
		--: is(extra_headers, List(HttpHeader))
		return send_response(self, 200, extra_headers, new_device_path)
	end
	if device_id and (path:find("^/to/") or path:find("^/calls/")) and (request.method == "GET" or request.method == "POST" and is_same_origin) then return handle_resource_request(self, request, device_id, path) end
	if device_id and path:find("^/content/") and (request.method == "GET" or request.method == "HEAD") then return handle_content_request(self, request, device_id, path) end
	if request.method ~= "GET" and request.method ~= "HEAD" then return send_plain_text(self, 405, "Only GET and HEAD are allowed.") end
	local without_body = request.method == "HEAD"
	local function send_page_content(status, media_type, body, is_immutable, header_overrides)
		--: is(status, Number)
		--: is(media_type, String)
		--: is(body, String)
		--: is(is_immutable, Optional(Boolean))
		--: is(header_overrides, Optional(Map(String, String)))
		--: returns()
		local content_headers = { { "Content-Type", media_type } }
		--: is(content_headers, List(HttpHeader))
		if (media_type:find("^text/") or media_type == "application/json") and #body >= MIN_COMPRESSED_BYTES then
			content_headers[2] = { "Vary", "Accept-Encoding" }
			if http.accepts_encoding(request, "gzip") then
				content_headers[3] = { "Content-Encoding", "gzip" }
				-- What is kept is the same for all.
				local compressed_body = hosted_site.compressed_bodies[body] or hosted_site.gzip(body)
				if is_immutable then hosted_site.compressed_bodies[body] = compressed_body end
				body = compressed_body
			end
		end
		send_response(self, status, content_headers, body, without_body, is_immutable, header_overrides)
	end
	if full_path == "/enter.js" then return send_page_content(200, "text/javascript; charset=utf-8", ENTRY_SCRIPT) end
	if full_path == "/" then return send_page_content(200, "text/html; charset=utf-8", entry_html) end
	-- The same for a path that a device has and for one that nobody has.
	if not device_id then
		-- What it has kept from before it was ended goes.
		if device_path ~= "" then return send_response(self, 403, { { "Content-Type", "text/html; charset=utf-8" }, { "Clear-Site-Data", '"cache"' } }, entry_html, without_body) end
		return send_page_content(403, "text/html; charset=utf-8", entry_html)
	end
	local known_device_id = device_id
	local content = hosted_site.get_content(path, known_device_id, function(requested_readings) return hosted_site.shared_object_server:read_initial_values(known_device_id, requested_readings) end)
	-- What gave it may have ended the device.
	if self.connection_state == "over" then return end
	if not content then return send_plain_text(self, 404, "Not found.") end
	send_page_content(content.status or 200, content.media_type, content.body, content.is_cacheable, content.header_overrides)
end

-- A request that is whole.
local function process_request(self, request)
	--: is(self, HttpConnection)
	--: is(request, http.HttpRequest)
	--: returns()
	self.received_text, self.incomplete_request = "", nil
	local is_success, error_message = pcall(function()
		handle_request(self, request)
	end)
	if not is_success then
		self.log("a request failed: " .. error_message)
		close_connection(self)
	end
end

function HttpConnection:on_ready()
	local previous_unsent_byte_count = self.unsent_byte_count
	write_pending(self)
	-- The line may have held back until there is room.
	if self.connection_state == "line" and self.unsent_byte_count < previous_unsent_byte_count then self.hosted_site:schedule_processing() end
	send_next_chunk(self)
	if self.connection_state == "over" or self.is_reading_paused then return end
	local bytes = self.connection:read(MAX_TRANSFER_BYTES)
	-- Closed, or lost on the way, as happens with each phone. Its page tries again.
	if not bytes then return close_connection(self) end
	if bytes == "" then return end
	-- One request for each connection, so what comes after it isn't one.
	if self.connection_state == "asked" or self.connection_state == "giving" then return end
	if self.connection_state == "line" then
		self.frame_reader:add_bytes(bytes)
		-- Nothing more is read until the line has taken what is here.
		self.is_reading_paused = true
		update_watch(self)
		local websocket_listener = self.websocket_listener
		if websocket_listener then websocket_listener:on_data_received() end
		self.hosted_site:schedule_processing()
	elseif self.incomplete_request then
		local incomplete_request = self.incomplete_request
		if not incomplete_request then return end
		incomplete_request.parts[#incomplete_request.parts + 1] = bytes
		incomplete_request.missing_byte_count, self.deadline_ms = incomplete_request.missing_byte_count - #bytes, self.now_ms() + REQUEST_TIMEOUT_MS
		if incomplete_request.missing_byte_count > 0 then return end
		local request = incomplete_request.request
		request.body = table.concat(incomplete_request.parts)
		if incomplete_request.missing_byte_count < 0 then request.body = request.body:sub(1, incomplete_request.missing_byte_count - 1) end
		process_request(self, request)
	elseif self.connection_state == "request" then
		self.received_text = self.received_text .. bytes
		local request, missing_byte_count, error_message = nil, nil, nil
		--: is(missing_byte_count, Optional(Number))
		local is_success, caught_error_message = pcall(function()
			-- Nobody else can make us keep that much.
			request, missing_byte_count = http.parse_request(self.received_text, function(partial_request)
				local device_id, _, path = identify_device(self, partial_request)
				return device_id and partial_request.method == "POST" and path:find("^/to/") and MAX_CALL_BODY_BYTES or 0
			end)
		end)
		--: is(request, Optional(http.HttpRequest))
		if not is_success then error_message = caught_error_message end
		if error_message then return send_plain_text(self, 400, "Invalid request.") end
		local parsed_request = request
		if parsed_request and missing_byte_count and missing_byte_count > 0 then
			local incomplete_request = { request = parsed_request, parts = { parsed_request.body }, missing_byte_count = missing_byte_count } --: is(incomplete_request, IncompleteRequest)
			self.incomplete_request, self.received_text, self.deadline_ms = incomplete_request, "", self.now_ms() + REQUEST_TIMEOUT_MS
			self.hosted_site:schedule_processing()
		elseif parsed_request then process_request(self, parsed_request) end
	end
end

-- In a turn that is going on, it says when the next one is; that must not forget this one.
function HostedSite:schedule_processing()
	self.is_processing_scheduled = true
	self.schedule(self.on_timer, self.now_ms())
end

local function accept_connection(self, connection)
	--: is(self, HostedSite)
	--: is(connection, Connection)
	--: returns()
	if #self.http_connections >= MAX_CONNECTIONS then return connection:close() end
	local now_ms, unsent_chunks = self.now_ms(), {}
	--: is(unsent_chunks, List(String))
	local http_connection = setmetatable({ hosted_site = self, connection = connection, connection_state = "request", received_text = "", frame_reader = websocket_frames.new(self.memory, MAX_MESSAGE_BYTES), websocket_listener = nil, stop_waiting = nil, incomplete_request = nil, content_transfer = nil, is_content_response = false,
		device_id = nil, unsent_chunks = unsent_chunks, written_offset = 0, unsent_byte_count = 0, last_progress_at_ms = now_ms, is_websocket = false, is_reading_paused = false, deadline_ms = now_ms + REQUEST_TIMEOUT_MS, watch_mode = nil,
		now_ms = self.now_ms, log = self.log }, HttpConnection)
	--: is(http_connection.websocket_listener, Optional(event_stream.ConnectionListener))
	--: is(http_connection.stop_waiting, Optional(Function({}, {})))
	--: is(http_connection.incomplete_request, Optional(IncompleteRequest)); is(http_connection.content_transfer, Optional(ContentTransfer))
	--: is(http_connection.device_id, Optional(String))
	--: is(http_connection.watch_mode, Optional(String))
	self.http_connections[#self.http_connections + 1] = http_connection
	update_watch(http_connection)
	self:schedule_processing()
end

local function copy_http_connections(self)
	--: is(self, HostedSite)
	--: returns(List(HttpConnection))
	local http_connections = {}
	--: is(http_connections, List(HttpConnection))
	for index, http_connection in ipairs(self.http_connections) do http_connections[index] = http_connection end
	return http_connections
end

local function process_pending_work(self)
	--: is(self, HostedSite)
	--: returns()
	if self.is_stopped then return end
	self.is_processing_scheduled = false
	local objects_wait_ms = self.shared_object_server:process_pending_work()
	local now_ms, next_time_ms = self.now_ms(), nil
	--: is(next_time_ms, Optional(Number))
	if objects_wait_ms then next_time_ms = now_ms + objects_wait_ms end
	local events_wait_ms = self.event_stream:process_pending_work()
	if events_wait_ms then next_time_ms = next_time_ms and min(next_time_ms, now_ms + events_wait_ms) or now_ms + events_wait_ms end
	local registries_by_device = {}
	--: is(registries_by_device, Map(String, call_registry.CallRegistry))
	for device_id, device_calls in pairs(self.registries_by_device) do registries_by_device[device_id] = device_calls end
	for device_id, device_calls in pairs(registries_by_device) do
		if device_calls:is_expired() then
			self.registries_by_device[device_id] = nil
			device_calls:close()
		else
			local calls_wait_ms = device_calls:process_pending_work()
			if calls_wait_ms then next_time_ms = next_time_ms and min(next_time_ms, now_ms + calls_wait_ms) or now_ms + calls_wait_ms end
		end
	end
	for _, http_connection in ipairs(copy_http_connections(self)) do
		local deadline_ms = nil
		--: is(deadline_ms, Optional(Number))
		if http_connection.connection_state ~= "line" then deadline_ms = http_connection.deadline_ms end
		if http_connection.is_content_response and (http_connection.content_transfer or #http_connection.unsent_chunks > 0) then deadline_ms = http_connection.last_progress_at_ms + CONTENT_WRITE_TIMEOUT_MS
		elseif #http_connection.unsent_chunks > 0 then deadline_ms = http_connection.connection_state == "line" and http_connection.last_progress_at_ms + WRITE_TIMEOUT_MS or max(http_connection.deadline_ms, http_connection.last_progress_at_ms + WRITE_TIMEOUT_MS) end
		if deadline_ms then
			if deadline_ms <= now_ms then close_connection(http_connection) else next_time_ms = next_time_ms and min(next_time_ms, deadline_ms) or deadline_ms end
		end
	end
	self.schedule(self.on_timer, self.is_processing_scheduled and now_ms or next_time_ms)
end

local function parse_origin(text)
	--: is(text, String)
	--: returns(Optional(String))
	local scheme, host = text:lower():match("^(https?)://([%w._:%[%]-]+)/?$")
	if not scheme or not host then return nil end
	return scheme .. "://" .. (host:gsub(scheme == "https" and ":443$" or ":80$", ""))
end
M.parse_origin = parse_origin

local function parse_base_url(text)
	--: is(text, String)
	--: returns(Optional(BaseUrl))
	local origin_text, path = text:match("^(%a+://[^/]+)(.*)$")
	local origin = origin_text and parse_origin(origin_text)
	local path_prefix = (path or ""):gsub("/+$", "")
	-- What needs no writing otherwise in an address, a cookie and HTML.
	if not origin or path_prefix ~= "" and not path_prefix:find("^/[%w._~/-]+$") then return nil end
	return { origin = origin, url_path_prefix = path_prefix }
end
M.parse_base_url = parse_base_url

local WebServer = {}
WebServer.__index = WebServer

function M.new(options)
	--: is(options, WebServerOptions)
	--: returns(WebServer)
	return setmetatable({ options = options }, WebServer)
end

function WebServer:host_site(site)
	--: is(site, SiteOptions)
	--: returns(Optional(HostedSite), Optional(String))
	local options = self.options
	if not site.site_name:find("^[a-z][a-z0-9-]*$") then error("not a name for a cookie: " .. site.site_name, 0) end
	local on_connection = function() end
	--: is(on_connection, Function({ Connection }, {}))
	local listeners, error_messages, port, is_reachable_from_network = {}, {}, site.port, false
	--: is(listeners, List(Listener))
	--: is(error_messages, List(String))
	for _, listen_address in ipairs(site.listen_addresses or { "localhost" }) do
		local listener, error_message = options.listen(port, function(connection) on_connection(connection) end, listen_address)
		if listener then
			listeners[#listeners + 1] = listener
			-- All have the same one, so that it's the same address.
			if listener.port > 0 then port = listener.port end
			if listen_address ~= "localhost" and listen_address:sub(1, 1) ~= "/" then is_reachable_from_network = true end
		else error_messages[#error_messages + 1] = error_message or "Can't listen on " .. listen_address end
	end
	if #listeners == 0 then return nil, error_messages[1] or "No address to listen on." end
	local base_urls, http_connections = {}, {}
	--: is(base_urls, List(BaseUrl))
	--: is(http_connections, List(HttpConnection))
	for index, base_url_text in ipairs(site.get_base_urls(port)) do
		base_urls[index] = parse_base_url(base_url_text) or error("not an address: " .. base_url_text, 0)
	end
	local devices_of_site = device_registry.new({ random = options.random, now_ms = options.now_ms, unix_time = options.unix_time, initial_devices = site.saved_devices, on_devices_changed = site.save_devices })
	local compressed_bodies = {}
	--: is(compressed_bodies, Map(String, String))
	local registries_by_device = {}
	--: is(registries_by_device, Map(String, call_registry.CallRegistry))
	local function calculate_sha256(text)
		--: is(text, String)
		--: returns(String)
		local bytes, sha256_digest = options.memory.Bytes(max(1, #text)), create_sha256(options.memory)
		bytes:write_string(0, text)
		sha256_digest.add(bytes, #text)
		return sha256_digest.finish()
	end
	local process_work, schedule_processing = function() end, function() end
	--: is(process_work, Function({}, {}))
	--: is(schedule_processing, Function({}, {}))
	local function on_timer() process_work() end
	local object_server = shared_object_server.new({ create_shared_objects = site.get_shared_objects, page_build_id = site.page_build_id, now_ms = options.now_ms, log = options.log, schedule_processing = function() schedule_processing() end, page_state_store = site.page_state_store, has_running_changes = site.has_running_changes })
	local find_call_registry = function() return nil end
	--: is(find_call_registry, Function({ String }, { Optional(call_registry.CallRegistry) }))
	local site_event_stream = event_stream.new({ find_call_registry = function(device_id) return find_call_registry(device_id) end, now_ms = options.now_ms, log = options.log, schedule_processing = function() schedule_processing() end })
	local hosted_site = setmetatable({ event_stream = site_event_stream, listeners = listeners, error_messages = error_messages, base_urls = base_urls, is_reachable_from_network = is_reachable_from_network, http_connections = http_connections, device_registry = devices_of_site, shared_object_server = object_server, get_content = site.get_content, gzip = deflate(options.memory).gzip, calculate_sha256 = calculate_sha256, get_root_writers = site.get_root_writers, is_device_read_only = site.is_device_read_only, registries_by_device = registries_by_device, random = options.random, started_at_ms = options.now_ms(), compressed_bodies = compressed_bodies,
		cookie_name = "key-" .. site.site_name, port = port, is_stopped = false, is_processing_scheduled = false, on_timer = on_timer, schedule = options.schedule, memory = options.memory, now_ms = options.now_ms,
		log = options.log }, HostedSite)
	process_work, schedule_processing = function() process_pending_work(hosted_site) end, function() hosted_site:schedule_processing() end
	find_call_registry = function(device_id) return get_call_registry(hosted_site, device_id) end
	on_connection = function(connection) accept_connection(hosted_site, connection) end
	return hosted_site
end

function HostedSite:create_invitation_link(access_to_grant, base_url_text)
	--: is(access_to_grant, Optional(String))
	--: is(base_url_text, Optional(String))
	--: returns(String)
	local first_base_url, requested_base_url = self.base_urls[1], base_url_text and parse_base_url(base_url_text)
	local base_url = requested_base_url or first_base_url
	return (base_url and base_url.origin .. base_url.url_path_prefix or "") .. "/#" .. self.device_registry:create_invitation_token(access_to_grant)
end

function HostedSite:get_remaining_link_ms(link)
	--: is(link, String)
	--: returns(Optional(Number))
	return self.device_registry:get_remaining_token_ms(link:match("#(%x+)$") or "")
end

function HostedSite:count_connected_pages(device_id)
	--: is(device_id, String)
	return self.shared_object_server:count_connected_pages(device_id)
end

function HostedSite:disconnect_device(device_id)
	--: is(device_id, String)
	--: returns()
	self.device_registry:remove_device(device_id)
	self.shared_object_server:remove_device(device_id)
	self.event_stream:disconnect_device(device_id)
	local device_calls = self.registries_by_device[device_id]
	self.registries_by_device[device_id] = nil
	if device_calls then device_calls:close() end
	-- Also a page or a file that is on its way.
	for _, http_connection in ipairs(copy_http_connections(self)) do
		if http_connection.device_id == device_id and not http_connection.is_websocket then close_connection(http_connection, true) end
	end
end

function HostedSite:stop()
	if self.is_stopped then return end
	self.is_stopped = true
	self.schedule(self.on_timer, nil)
	for _, listener in ipairs(self.listeners) do listener:close() end
	self.device_registry:revoke_invitations()
	self.shared_object_server:stop()
	self.event_stream:stop()
	for _, device_calls in pairs(self.registries_by_device) do device_calls:close() end
	self.registries_by_device = {}
	for _, http_connection in ipairs(copy_http_connections(self)) do close_connection(http_connection) end
end

M.HostedSite = HostedSite
M.WebServer = WebServer

return M
