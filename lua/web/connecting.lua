-- What there is to see where something is handed out (web.server): a link for one more device, the same as a picture to scan,
-- and which devices were let in, each with a button that ends it. It is a description (ui.things), for a window or a dialog.
--
--   connecting.new(options) -> connecting; options: { handing: web.server's, invite(): the link, instead of the handing's own; about(gives): what a device can reach, by what web.devices has of it; gives, copy(text), timers: those of the UI, from
--     its ui.kept, memory }
--     gives: what others can do then, as a sentence, such as "Whoever is connected can see and change your songs."
--   connecting:things(look) -> a list of things. look: the rules named "scan", "code", "address", "actions", "device" and "about" in
--     it are for the picture with all that belongs to it, the picture, the link, the button that copies it, a device, and what is
--     said about that. There is no picture if the link only leads a device to itself, as one to "localhost" does.
--   connecting:picture(name) -> the picture of that name, for ui.shown
--
-- A link that was used or is too old is replaced by a new one, as long as somebody looks. One that nobody used stays good
-- for its few minutes also when the window is closed, as it may have been copied.
local changes = require("things.changes")
local looks = require("ui.looks")
local memories = require("bind.memory")
local paints = require("draw.paint")
local qr = require("web.qr")
local servers = require("web.server")
local things = require("ui.things")
local timers = require("ui.timer")

local M = {}

-- About how wide the picture is, in logical pixels. The cells are whole ones, so that they are sharp.
local WIDE = 264
-- The standard wants so many light cells around it.
local QUIET = 4
local MINUTE_MS = 60000

--: Options = { handing = servers.Handing, invite = Optional(Function({}, { String })), about = Optional(Function({ String }, { String })), gives = String, copy = Function({ String }, {}), timers = timers.Timers, memory = memories.Memory }

local Connecting = {}
Connecting.__index = Connecting

function M.new(o)
	--: is(o, Options)
	return setmetatable({ o = o, link = "", code = nil, copied = "", noted = changes.new(), ticks = false, at = 0 }, Connecting)
end

-- Always dark on light, also where everything else is light on dark: some cameras read only that.
local function code_of(memory, link)
	--: is(memory, memories.Memory)
	--: is(link, String)
	local code = qr.encode(link)
	local all = code.size + 2 * QUIET
	local cell = math.max(1, math.floor(WIDE / all))
	local w = all * cell
	local px = memory.UInt32s(w * w)
	px:fill(0, w * w, 0xffffffff)
	for i, dark in ipairs(code.cells) do
		local x, y = ((i - 1) % code.size + QUIET) * cell, (math.floor((i - 1) / code.size) + QUIET) * cell
		if dark == 1 then
			for line = y, y + cell - 1 do px:fill(line * w + x, cell, 0xff000000) end
		end
	end
	return { px = px, w = w, h = w }
end
--: is_function(code_of, { memories.Memory, String }, { paints.Image })

-- Whether a link leads every device to itself, so that only a browser on this computer gets here by it.
local function is_here(link)
	--: is(link, String)
	local host = link:match("^%l+://(%[[^%]]*%])") or link:match("^%l+://([^:/]+)") or ""
	return host == "localhost" or host:sub(-10) == ".localhost" or host == "[::1]" or host:find("^127%.%d+%.%d+%.%d+$") ~= nil
end
M.is_here = is_here

-- The link that works at the moment.
local function current(self)
	--: is(self, Connecting)
	local o, noted = self.o, self.noted
	noted:read("link")
	local left = o.handing:left(self.link)
	if not left then
		self.link = o.invite and o.invite() or o.handing:invite()
		self.code = not is_here(self.link) and code_of(o.memory, self.link) or nil
		left = o.handing:left(self.link)
		o.timers:after(left or 0, function() noted:wrote("link") end)
	end
	return self.link
end

-- Names that browsers give themselves, by what is in the User-Agent. The first that fits: most also name others.
local BROWSERS = { { "Edg", "Edge" }, { "OPR/", "Opera" }, { "SamsungBrowser/", "Samsung Internet" }, { "Firefox/", "Firefox" },
	{ "FxiOS/", "Firefox" }, { "CriOS/", "Chrome" }, { "Chrome/", "Chrome" }, { "Safari/", "Safari" } }
local SYSTEMS = { { "iPhone", "an iPhone" }, { "iPad", "an iPad" }, { "Android", "Android" }, { "CrOS", "ChromeOS" }, { "Windows", "Windows" },
	{ "Macintosh", "a Mac" }, { "Linux", "Linux" } }
--: is(BROWSERS, List(List(String)))
--: is(SYSTEMS, List(List(String)))
local function found(list, says)
	--: is(list, List(List(String)))
	--: is(says, String)
	for _, one in ipairs(list) do
		if says:find(one[1] or "", 1, true) then return one[2] end
	end
	return nil
end
--: is_function(found, { List(List(String)), String }, { Optional(String) })

-- It says what it wants, so this is a help for people and nothing to rely on.
local function name_of(says)
	--: is(says, String)
	local browser, system = found(BROWSERS, says), found(SYSTEMS, says)
	-- iPads call themselves Macs.
	if browser == "Safari" and system == "a Mac" then system = "a Mac or iPad" end
	return (browser or "Unknown browser") .. (system and " on " .. system or "")
end
M.name_of = name_of

local function ago(seconds)
	--: is(seconds, Number)
	local minutes = math.floor(seconds / 60)
	if minutes < 1 then return "just now" end
	local count, unit = minutes, "minute"
	if minutes >= 1440 then count, unit = math.floor(minutes / 1440), "day" elseif minutes >= 60 then count, unit = math.floor(minutes / 60), "hour" end
	return ("%d %s%s ago"):format(count, unit, count == 1 and "" or "s")
end
M.ago = ago

-- The time as it is shown: it goes on once a minute, as long as somebody looks.
local function now(self)
	--: is(self, Connecting)
	self.noted:read("time")
	if not self.ticks then
		self.ticks, self.at = true, self.o.handing.devices.unix_time()
		self.o.timers:after(MINUTE_MS, function()
			self.ticks = false
			self.noted:wrote("time")
		end)
	end
	return self.at
end

function Connecting:things(look)
	--: is(look, looks.Sheet)
	local o, noted = self.o, self.noted
	local devices, link = o.handing.devices:list(), current(self)
	noted:read("copied")
	local scan = {
		{ kind = "text", key = "how", text = self.code and "Scan this code with the other device, or open the link there. The link connects one device and expires after five minutes."
			or "Open this link in a browser on this computer. The link connects one browser and expires after five minutes. It doesn't work on phones or other computers, because they can't reach this address." },
		{ kind = "text", key = "address", look = look.address, text = link },
		{ kind = "group", key = "actions", look = look.actions, children = { { kind = "button", key = "copy", text = self.copied == link and "Copied" or "Copy link", press = function()
			o.copy(link)
			self.copied = link
			noted:wrote("copied")
		end } } },
	}
	--: is(scan, List(things.Thing))
	if self.code then table.insert(scan, 1, { kind = "picture", key = "code", look = look.code, picture = "code", label = "QR code of the link" }) end
	local all = {
		{ kind = "heading", key = "title", text = "Connect a device" },
		{ kind = "text", key = "gives", text = o.gives },
		{ kind = "group", key = "scan", look = look.scan, children = scan },
		{ kind = "heading", key = "devices", text = #devices == 0 and "No devices connected" or #devices == 1 and "1 device" or ("%d devices"):format(#devices) },
	}
	--: is(all, List(things.Thing))
	for _, device in ipairs(devices) do
		local name, pages = name_of(device.says), o.handing:pages(device.id)
		local reaches = o.about and device.gives and o.about(device.gives) .. ", " or ""
		all[#all + 1] = { kind = "group", key = device.id, look = look.device, label = name, children = {
			{ kind = "text", key = "name", text = name },
			{ kind = "text", key = "about", look = look.about, text = reaches .. (reaches == "" and "Connected " or "connected ") .. ago(now(self) - device.since) .. (pages > 0 and ", open now" or "") },
			{ kind = "button", key = "end", text = "Disconnect", label = "Disconnect " .. name, press = function() o.handing:finish(device.id) end },
		} }
	end
	return all
end
--: is_function(Connecting.things, { Connecting, looks.Sheet }, { List(things.Thing) })

function Connecting:picture(name)
	--: is(name, String)
	return name == "code" and self.code or nil
end
--: is_function(Connecting.picture, { Connecting, String }, { Optional(paints.Image) })

M.Connecting = Connecting

return M
