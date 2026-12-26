-- The window with the link that lets a device in: the picture to scan, and what there is to see and to do.
local connecting = require("web.connecting")
local hash = require("web.hash")
local images = require("text.glyphs")
local keeping = require("ui.kept")
local layouts = require("text.layout")
local lines = require("web.line")
local looks = require("ui.looks")
local memory = require("bind.memory")
local paints = require("draw.paint")
local persons = require("ui.person")
local qr = require("web.qr")
local servers = require("web.server")
local shown = require("ui.shown")
local things = require("ui.things")
local trials = require("ui.trial")

--: Support = { style = Function({ Number }, { layouts.Wanted }), glyphs = Function({}, { images.M }), memory = memory.Memory }
local support = ... or error("tests/run.lua runs this", 0)
--: is(support, Support)

local function eq(got, want, what)
	--: is(what, Optional(String))
	if got ~= want then error((what or "") .. ": expected " .. tostring(want) .. ", got " .. tostring(got), 2) end
end

local T = {}

-- Written by zxing-cpp 3.1.1 (ZXing_CreateBarcodeFromText, ecLevel=L) for the first so many bytes of TEXT: how many cells wide, and
-- the SHA-256 of all cells as "0" and "1". One for each version from 2 to 11, where it takes the same of the eight masks; which
-- one is free. It also read ours, of every length up to 321 bytes, and with ten cells wrong.
local TEXT = "https://songs.example-tailnet.ts.net:8443/#" .. ("7f3a9c5e1b2d4068"):rep(20)
--: Written = { bytes = Number, size = Number, hash = String }
local WRITTEN = {
	{ bytes = 19, size = 25, hash = "fb958ade39320230b1c93e76d5e0f6f06186e063c4473df311bc695d393d1582" },
	{ bytes = 33, size = 29, hash = "935d1e0741d401a0aa69db0c3611986f946a95554f8e233961094a187a5cd43c" },
	{ bytes = 55, size = 33, hash = "826f687412e229b5c304e30c5fcd8be5ddc133781d530e514912607c2f8c7b7c" },
	{ bytes = 79, size = 37, hash = "a51337cc11773357c5c31f402d2c607f4e6a991c4b685d1c7e63dcd324c2995c" },
	{ bytes = 109, size = 41, hash = "9978efcecc0c510dc20a261fa362ce0d570e8a725f1ab3a53bc91a1401c81948" },
	{ bytes = 135, size = 45, hash = "ba53f8411fabe5dd7f330e5fb82e5d90afa68c2af2b4c94e5a9a4f0721505cc7" },
	{ bytes = 157, size = 49, hash = "84fbf0a376829c8a0b19820c0bc752643e7aa8a1bf7a00c58a4481e3d3863eb3" },
	{ bytes = 193, size = 53, hash = "3a764148b6edadfdf4f2699ea145029b9a6bd032a72a43da88a5287fcd433223" },
	{ bytes = 231, size = 57, hash = "c6a37576ab64c95177f25f2ce87f20a3a78a355c6efaba78019a3b39322453c0" },
	{ bytes = 272, size = 61, hash = "7486c58d30e8587d6ab97f7904228d9198774c4a577c9930e6b88389b66aac5b" },
}
--: is(WRITTEN, List(Written))
function T.codes_are_those_that_another_program_writes()
	for _, one in ipairs(WRITTEN) do
		local code = qr.encode(TEXT:sub(1, one.bytes))
		eq(code.size, one.size) eq(#code.cells, code.size * code.size)
		eq(hash.hex(hash.sha256(table.concat(code.cells))), one.hash, one.bytes .. " bytes")
	end
	eq(qr.encode(TEXT:sub(1, 321)).size, 61)
	local ok, why = attempt(function()
		qr.encode(TEXT:sub(1, 322))
		return true
	end)
	eq(ok == true, false) eq(why, "too long for a QR code: 322 bytes")
end

local FIREFOX = "Mozilla/5.0 (Android 16; Mobile; rv:160.0) Gecko/160.0 Firefox/160.0"
function T.what_a_device_is_called()
	eq(connecting.name_of(FIREFOX), "Firefox on Android")
	eq(connecting.name_of("Mozilla/5.0 (iPhone; CPU iPhone OS 18_7 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/26.0 Mobile/15E148 Safari/604.1"), "Safari on an iPhone")
	eq(connecting.name_of("Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/26.0 Safari/605.1.15"), "Safari on a Mac or iPad")
	eq(connecting.name_of("Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/158.0.0.0 Safari/537.36 Edg/158.0.0.0"), "Edge on Windows")
	eq(connecting.name_of("Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/158.0.0.0 Safari/537.36"), "Chrome on Linux")
	eq(connecting.name_of(""), "Unknown browser")
	eq(connecting.ago(-5), "just now") eq(connecting.ago(59), "just now") eq(connecting.ago(60), "1 minute ago") eq(connecting.ago(3599), "59 minutes ago")
	eq(connecting.ago(7200), "2 hours ago") eq(connecting.ago(86400), "1 day ago")
end

-- time: unix_time's
--: Started = { trial = trials.Trial, handing = servers.Handing, copied = List(String), picture = Function({}, { Optional(paints.Image) }), time = { now = Number } }
local function start(origin)
	--: is(origin, Optional(String))
	local clock, time, copied, count = { now = 0 }, { now = 1766600000 }, {}, 0
	--: is(clock, trials.Clock)
	--: is(copied, List(String))
	local function now_ms() return clock.now end
	local function unix_time() return time.now end
	local function nothing() end
	local server = servers.new({ listen = function(port) return { port = port, close = nothing }, nil end, wake = nothing, memory = support.memory,
		now_ms = now_ms, unix_time = unix_time, log = function(message) error(message, 0) end, random = function(bytes)
			count = count + 1
			return (string.char(count % 256)):rep(bytes)
		end })
	local none = {}
	--: is(none, lines.Things)
	local handing = server:hand_out({ name = "songs", port = 8443, origins = function() return { origin or "https://songs.example" } end,
		content = function() return nil end, things = function() return none end, stamp = "1" }) or error("nothing is handed out", 0)
	local kept, person = keeping.new(nil), persons.new(support.style(16).fonts, 1, false)
	local view = connecting.new({ handing = handing, gives = "Whoever is connected can see and change your songs.", copy = function(text) copied[#copied + 1] = text end,
		timers = kept:timers(), memory = support.memory })
	local look = looks.sheet({ page = { lay = { kind = "down", gap = 0.5 } }, scan = { lay = { kind = "down", gap = 0.5 } }, device = { lay = { kind = "across", gap = 0.5 } } })
	local function page()
		local group = { kind = "group", key = "all", children = view:things(look) }
		--: is(group, things.Group)
		local all = { title = "Connect a device", look = look, top = {}, main = group }
		--: is(all, things.Page)
		return all
	end
	local function picture() return view:picture("code") end
	local trial = trials.new({ person = person, glyphs = support.glyphs(), memory = support.memory, kept = kept, w = 640, h = 900, clock = clock,
		root = shown.new({ person = person, kept = kept, page = page, pictures = function(name) return view:picture(name) end }) })
	return { trial = trial, handing = handing, copied = copied, picture = picture, time = time }
end
--: is_function(start, { Optional(String) }, { Started })

local function word_of(link)
	--: is(link, String)
	return link:match("#(%x+)$") or ""
end

function T.a_link_is_there_until_it_was_used_or_is_too_old()
	local one = start()
	local t, handing, copied = one.trial, one.handing, one.copied
	t:need("heading", "No devices connected") t:need("img", "QR code of the link")
	t:press("button", "Copy link") t:need("button", "Copied")
	local first, picture = copied[1] or "", one.picture()
	assert(first:find("^https://songs%.example/#%x+$"))
	-- A press takes a second.
	eq(handing:left(first), 299000)
	-- Too old: another one, and another picture.
	t:wait(298999) t:need("button", "Copied") eq(one.picture(), picture)
	t:wait(1) eq(t:find("button", "Copied"), nil) eq(handing:left(first), nil) eq(one.picture() ~= picture, true)
	t:press("button", "Copy link")
	local second = copied[2] or ""
	eq(second ~= first, true)
	-- Used: it is gone at once, and the device is there.
	eq(handing.devices:enter(word_of(first), FIREFOX), nil)
	assert(handing.devices:enter(word_of(second), FIREFOX)) t:settle()
	t:need("heading", "1 device") t:need("button", "Disconnect Firefox on Android") t:press("button", "Copy link")
	eq(copied[3] ~= second, true) eq(handing:left(second), nil) eq(handing:left(copied[3] or ""), 299000)
	-- The timer of the one that was used changes nothing for its successor.
	t:wait(200000) eq(handing:left(copied[3] or ""), 99000) t:need("button", "Copied")
end

-- A picture to scan would lead a phone to itself.
function T.a_link_for_this_computer_only_says_so()
	for link, is in pairs({ ["http://localhost:80/#a"] = true, ["https://songs.localhost/#a"] = true, ["http://127.0.0.1:80/#a"] = true, ["http://127.1.2.3/#a"] = true,
		["http://[::1]:80/#a"] = true, ["https://machine.example.ts.net/#a"] = false, ["http://localhost.example/#a"] = false, ["http://127.0.0.1.example/#a"] = false,
		["http://192.168.1.5:80/#a"] = false, ["http://[fd7a::1]:80/#a"] = false }) do
		eq(connecting.is_here(link), is, link)
	end
	local one = start("http://localhost:8443")
	local t = one.trial
	eq(t:find("img", "QR code of the link"), nil) eq(one.picture(), nil)
	t:press("button", "Copy link")
	assert((one.copied[1] or ""):find("^http://localhost:8443/#%x+$"))
	-- The next one, too.
	t:wait(300000) t:need("button", "Copy link") eq(t:find("img", "QR code of the link"), nil) eq(one.picture(), nil)
end

local function says(t, id)
	--: is(t, trials.Trial)
	--: is(id, String)
	for path, node in pairs(t.ui.hub.by_path) do
		local el = node.el
		if path:find(id .. "/about", 1, true) and el.kind == "text" then return el.text end
	end
	return ""
end

function T.who_is_connected_can_be_ended()
	local one = start()
	local t, handing = one.trial, one.handing
	for _, name in ipairs({ FIREFOX, "curl" }) do
		handing.devices:enter(word_of(handing:invite()), name)
	end
	t:settle() t:need("heading", "2 devices") t:need("group", "Unknown browser")
	local device = handing.devices:list()[1] or error("nobody", 0)
	eq(says(t, device.id), "Connected just now")
	t:settle() one.time.now = one.time.now + 60 t:wait(60000) eq(says(t, device.id), "Connected 1 minute ago")
	-- Its page opens and closes.
	local ended = {}
	--: is(ended, List(Number))
	local wire = { next = function() return nil end, send = function() end, unsent = function() return 0 end, close = function(code) ended[#ended + 1] = code end }
	--: is(wire, lines.Wire)
	local page = handing.line:connect(device.id, wire) t:settle() eq(says(t, device.id), "Connected 1 minute ago, open now")
	page:gone() t:settle() eq(says(t, device.id), "Connected 1 minute ago")
	handing.line:connect(device.id, wire) t:settle()
	t:press("button", "Disconnect Firefox on Android")
	eq(ended[1], 4001) eq(#handing.devices:list(), 1) t:need("heading", "1 device") eq(t:find("button", "Disconnect Firefox on Android"), nil)
	t:press("button", "Disconnect Unknown browser") t:need("heading", "No devices connected")
end

return T
