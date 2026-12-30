-- What there is to see where something is handed out (web.server): a link for one more device, the same as a picture to scan,
-- and which devices were let in, each with a button that ends it. It is a description (ui.page_description), for a window or a dialog.
--
--   connecting.new(options) -> connecting; options: { handing: web.server's, invite(): the link, instead of the handing's own; about(device): what one of web.devices' list can reach; gives, copy(text), timers: those of the UI, from
--     its ui.persistent_state, memory }
--     gives: what others can do then, as a sentence, such as "Whoever is connected can see and change your songs."
--   connecting:things(look) -> a list of things. look: the rules named "scan", "code", "address", "actions", "device" and "about" in
--     it are for the picture with all that belongs to it, the picture, the link, the button that copies it, a device, and what is
--     said about that. There is no picture if the link only leads a device to itself, as one to "localhost" does.
--   connecting:picture(name) -> the picture of that name, for ui.window_renderer
--
-- A link that was used or is too old is replaced by a new one, as long as somebody looks. One that nobody used stays good
-- for its few minutes also when the window is closed, as it may have been copied.
local changes = require("object_store.change_tracking")
local devices = require("web.devices")
local looks = require("ui.style_sheets")
local memories = require("bind.memory")
local paints = require("draw.gradients_and_images")
local qr = require("web.qr")
local servers = require("web.server")
local things = require("ui.page_description")
local timers = require("ui.timer")

local M = {}

-- About how wide the picture is, in logical pixels. The cells are whole ones, so that they are sharp.
local WIDE = 264
-- The standard wants so many light cells around it.
local QUIET = 4
local MINUTE_MS = 60000

--: Options = { hosted_site = servers.Handing, invite = Optional(Function({}, { String })), describe_access = Optional(Function({ devices.Listed }, { String })), access_description = String, copy = Function({ String }, {}), timers = timers.Timers, memory = memories.Memory }

local Connecting = {}
Connecting.__index = Connecting

function M.new(o)
	--: is(o, Options)
	--: returns(Connecting)
	return setmetatable({ o = o, link = "", code = nil, copied = "", noted = changes.new(), ticks = false, at = 0 }, Connecting)
end

-- Always dark on light, also where everything else is light on dark: some cameras read only that.
local function code_of(memory, link)
	--: is(memory, memories.Memory)
	--: is(link, String)
	--: returns(paints.Image)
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

local is_here = servers.is_here
M.is_here = is_here

-- The link that works at the moment.
local function current(self)
	--: is(self, Connecting)
	--: returns(String)
	local o, noted = self.o, self.noted
	noted:read("link")
	local left = o.hosted_site:left(self.link)
	if not left then
		self.link = o.invite and o.invite() or o.hosted_site:invite()
		self.code = not is_here(self.link) and code_of(o.memory, self.link) or nil
		left = o.hosted_site:left(self.link)
		o.timers:schedule_after(left or 0, function() noted:record_change("link") end)
	end
	return self.link
end

-- Names that browsers give themselves, by what is in the User-Agent. The first that fits: most also name others.
local BROWSERS = { { "Edg", "Edge" }, { "OPR/", "Opera" }, { "SamsungBrowser/", "Samsung Internet" }, { "Firefox/", "Firefox" },
	{ "FxiOS/", "Firefox" }, { "CriOS/", "Chrome" }, { "Chrome/", "Chrome" }, { "Safari/", "Safari" } }
local SYSTEMS = { { "iPhone", "iPhone" }, { "iPad", "iPad" }, { "Android", "Android" }, { "CrOS", "ChromeOS" }, { "Windows", "Windows" },
	{ "Macintosh", "Mac" }, { "Linux", "Linux" } }
--: is(BROWSERS, List(List(String)))
--: is(SYSTEMS, List(List(String)))
local function found(list, says)
	--: is(list, List(List(String)))
	--: is(says, String)
	--: returns(Optional(String))
	for _, one in ipairs(list) do
		if says:find(one[1] or "", 1, true) then return one[2] end
	end
	return nil
end

-- It says what it wants, so this is a help for people and nothing to rely on.
local function name_of(says)
	--: is(says, String)
	--: returns(String)
	local browser, system = found(BROWSERS, says), found(SYSTEMS, says)
	-- iPads call themselves Macs.
	if browser == "Safari" and system == "Mac" then system = "Mac or iPad" end
	return (browser or "Unknown browser") .. (system and " on " .. system or "")
end
M.name_of = name_of

local function ago(seconds)
	--: is(seconds, Number)
	--: returns(String)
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
	--: returns(Number)
	self.noted:read("time")
	if not self.ticks then
		self.ticks, self.at = true, self.o.hosted_site.devices.unix_time()
		self.o.timers:schedule_after(MINUTE_MS, function()
			self.ticks = false
			self.noted:record_change("time")
		end)
	end
	return self.at
end

function Connecting:create_elements(look)
	--: is(look, looks.Sheet)
	--: returns(List(things.PageElement))
	local o, noted = self.o, self.noted
	local connected, link = o.hosted_site.devices:list(), current(self)
	noted:read("copied")
	local scan = {
		{ discriminator = "text", key = "how", text = self.code and "Scan the code or open the link on the other device. The link works once and expires after 5 minutes."
			or "Open this link in a browser on this computer. It works once and expires after 5 minutes. Other devices can't reach this address." },
		{ discriminator = "text", key = "address", style_rule = look.address, text = link },
		{ discriminator = "group", key = "actions", style_rule = look.actions, children = { { discriminator = "button", key = "copy", text = self.copied == link and "Copied" or "Copy link", press = function()
			o.copy(link)
			self.copied = link
			noted:record_change("copied")
		end } } },
	}
	--: is(scan, List(things.PageElement))
	if self.code then table.insert(scan, 1, { discriminator = "picture", key = "code", style_rule = look.code, picture = "code", label = "QR code of the link" }) end
	local all = {
		{ discriminator = "heading", key = "title", text = "Connect a device" },
		{ discriminator = "text", key = "gives", text = o.access_description },
		{ discriminator = "group", key = "scan", style_rule = look.scan, children = scan },
		{ discriminator = "heading", key = "devices", text = #connected == 0 and "No devices connected" or #connected == 1 and "1 device" or ("%d devices"):format(#connected) },
	}
	--: is(all, List(things.PageElement))
	for _, device in ipairs(connected) do
		local name, pages = name_of(device.says), o.hosted_site:pages(device.id)
		local reaches = o.describe_access and o.describe_access(device) .. ", " or ""
		all[#all + 1] = { discriminator = "group", key = device.id, style_rule = look.device, label = name, children = {
			{ discriminator = "text", key = "name", text = name },
			{ discriminator = "text", key = "about", style_rule = look.about, text = reaches .. (reaches == "" and "Connected " or "connected ") .. ago(now(self) - device.since) .. (pages > 0 and ", open now" or "") },
			{ discriminator = "button", key = "end", text = "Disconnect", label = "Disconnect " .. name, press = function() o.hosted_site:finish(device.id) end },
		} }
	end
	return all
end

function Connecting:picture(name)
	--: is(name, String)
	--: returns(Optional(paints.Image))
	return name == "code" and self.code or nil
end

M.Connecting = Connecting

return M
