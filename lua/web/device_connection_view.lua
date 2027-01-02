-- The view for connecting devices to a site (web.server). Shows an invitation link, its QR code, and the connected devices with a button to
-- disconnect each one. Consists of elements of ui.page_description, for a window or a dialog.
--
-- A link that was used or has expired is replaced while the view is shown. An unused link stays valid until it expires even if the window
-- is closed, because the user may have copied it.
local changes = require("object_store.change_tracking")
local device_registry = require("web.device_registry")
local pixel_images = require("draw.pixel_image")
local style_sheets = require("ui.style_sheets")
local memories = require("bind.memory")
local qr_code = require("web.qr_code")
local web_server = require("web.server")
local page_description = require("ui.page_description")
local timers = require("ui.timer")

local M = {}

-- Approximate, in logical pixels. Each module of the QR code has a whole number of pixels, so that its edges are sharp.
local TARGET_IMAGE_WIDTH_PX = 264
-- The width of the light border that the standard for QR codes requires.
local QUIET_ZONE_MODULES = 4
local MINUTE_MS = 60000

-- create_custom_invitation_link(): Replaces HostedSite:create_invitation_link(), for example to grant access to one folder.
-- describe_access(device): Returns what the device has access to. The text is followed by a comma and when the device was connected.
-- access_description: A sentence about what a newly connected device can do.
--: DeviceConnectionViewOptions = { hosted_site = web_server.HostedSite, create_custom_invitation_link = Optional(Function({}, { String })), describe_access = Optional(Function({ device_registry.DeviceInfo }, { String })), access_description = String, copy_to_clipboard = Function({ String }, {}), timers = timers.TimerQueue, memory = memories.Memory }
--: is_data_type(DeviceConnectionViewOptions)

local DeviceConnectionView = {}
DeviceConnectionView.__index = DeviceConnectionView

function M.new(options)
	--: is(options, DeviceConnectionViewOptions)
	--: returns(DeviceConnectionView)
	return setmetatable({ options = options, invitation_link = "", qr_code_image = nil, copied_link = "", change_log = changes.create_change_log(), is_clock_scheduled = false, current_unix_seconds = 0 }, DeviceConnectionView)
end

-- Always dark on light, also in a dark theme, because some cameras can't read inverted codes.
local function create_qr_code_image(memory, link)
	--: is(memory, memories.Memory)
	--: is(link, String)
	--: returns(pixel_images.PixelImage)
	local encoded_link = qr_code.encode(link)
	local size_with_quiet_zone = encoded_link.size + 2 * QUIET_ZONE_MODULES
	local module_size_px = math.max(1, math.floor(TARGET_IMAGE_WIDTH_PX / size_with_quiet_zone))
	local image_size_px = size_with_quiet_zone * module_size_px
	local pixels = memory.UInt32s(image_size_px * image_size_px)
	pixels:fill(0, image_size_px * image_size_px, 0xffffffff)
	for index, module_value in ipairs(encoded_link.modules) do
		local x, y = ((index - 1) % encoded_link.size + QUIET_ZONE_MODULES) * module_size_px, (math.floor((index - 1) / encoded_link.size) + QUIET_ZONE_MODULES) * module_size_px
		if module_value == 1 then
			for pixel_row = y, y + module_size_px - 1 do pixels:fill(pixel_row * image_size_px + x, module_size_px, 0xff000000) end
		end
	end
	return { pixels = pixels, width = image_size_px, height = image_size_px }
end

local is_local_link = web_server.is_loopback_link
M.is_loopback_link = is_local_link

-- Returns a valid invitation link, and creates a new one if the last one was used or has expired.
local function get_current_link(self)
	--: is(self, DeviceConnectionView)
	--: returns(String)
	local options, change_log = self.options, self.change_log
	change_log:record_read("link")
	local remaining_ms = options.hosted_site:find_remaining_link_ms(self.invitation_link)
	if not remaining_ms then
		self.invitation_link = options.create_custom_invitation_link and options.create_custom_invitation_link() or options.hosted_site:create_invitation_link()
		self.qr_code_image = not is_local_link(self.invitation_link) and create_qr_code_image(options.memory, self.invitation_link) or nil
		remaining_ms = options.hosted_site:find_remaining_link_ms(self.invitation_link)
		options.timers:schedule_after(remaining_ms or 0, function() change_log:record_change("link") end)
	end
	return self.invitation_link
end

-- Parts of User-Agent headers and the names to show for them. The first match counts, because most browsers also include the names of
-- others.
local BROWSER_PATTERNS = { { "Edg", "Edge" }, { "OPR/", "Opera" }, { "SamsungBrowser/", "Samsung Internet" }, { "Firefox/", "Firefox" },
	{ "FxiOS/", "Firefox" }, { "CriOS/", "Chrome" }, { "Chrome/", "Chrome" }, { "Safari/", "Safari" } }
local SYSTEM_PATTERNS = { { "iPhone", "iPhone" }, { "iPad", "iPad" }, { "Android", "Android" }, { "CrOS", "ChromeOS" }, { "Windows", "Windows" },
	{ "Macintosh", "Mac" }, { "Linux", "Linux" } }
--: is(BROWSER_PATTERNS, List(List(String)))
--: is(SYSTEM_PATTERNS, List(List(String)))
local function find_name_in_user_agent(patterns, user_agent)
	--: is(patterns, List(List(String)))
	--: is(user_agent, String)
	--: returns(Optional(String))
	for _, pattern in ipairs(patterns) do
		if user_agent:find(pattern[1] or "", 1, true) then return pattern[2] end
	end
	return nil
end

-- Only helps users to recognize a device. The header isn't trustworthy, because the device can send anything.
local function device_name_from_user_agent(user_agent)
	--: is(user_agent, String)
	--: returns(String)
	local browser, system = find_name_in_user_agent(BROWSER_PATTERNS, user_agent), find_name_in_user_agent(SYSTEM_PATTERNS, user_agent)
	-- Safari on iPads identifies itself as Safari on a Mac.
	if browser == "Safari" and system == "Mac" then system = "Mac or iPad" end
	return (browser or "Unknown browser") .. (system and " on " .. system or "")
end
M.device_name_from_user_agent = device_name_from_user_agent

local function format_elapsed_time(seconds)
	--: is(seconds, Number)
	--: returns(String)
	local minutes = math.floor(seconds / 60)
	if minutes < 1 then return "just now" end
	local count, unit = minutes, "minute"
	if minutes >= 1440 then count, unit = math.floor(minutes / 1440), "day" elseif minutes >= 60 then count, unit = math.floor(minutes / 60), "hour" end
	return ("%d %s%s ago"):format(count, unit, count == 1 and "" or "s")
end
M.format_elapsed_time = format_elapsed_time

-- Returns the time for the elapsed times in the view. It is updated once a minute while the view is shown.
local function get_displayed_unix_seconds(self)
	--: is(self, DeviceConnectionView)
	--: returns(Number)
	self.change_log:record_read("time")
	if not self.is_clock_scheduled then
		self.is_clock_scheduled, self.current_unix_seconds = true, self.options.hosted_site.device_registry.unix_time()
		self.options.timers:schedule_after(MINUTE_MS, function()
			self.is_clock_scheduled = false
			self.change_log:record_change("time")
		end)
	end
	return self.current_unix_seconds
end

-- Returns the elements of the view. style_sheet: Its rules "scan" (the group of the QR code and everything about the link), "code" (the QR
-- code), "address" (the link), "actions" (the group of the copy button), "device" and "about" (the details of a device) are used. There is
-- no QR code for a link to localhost, because it would lead another device to itself.
function DeviceConnectionView:create_elements(style_sheet)
	--: is(style_sheet, style_sheets.StyleSheet)
	--: returns(List(page_description.PageElement))
	local options, change_log = self.options, self.change_log
	local connected_devices, invitation_link = options.hosted_site.device_registry:list_devices(), get_current_link(self)
	change_log:record_read("copied")
	local link_elements = {
		{ discriminator = "text", key = "how", text = self.qr_code_image and "Scan the code or open the link on the other device. The link works once and expires after 5 minutes."
			or "Open this link in a browser on this computer. It works once and expires after 5 minutes. Other devices can't reach this address." },
		{ discriminator = "text", key = "address", style_rule = style_sheet.address, text = invitation_link },
		{ discriminator = "group", key = "actions", style_rule = style_sheet.actions, children = { { discriminator = "button", key = "copy", text = self.copied_link == invitation_link and "Copied" or "Copy link", press = function()
			options.copy_to_clipboard(invitation_link)
			self.copied_link = invitation_link
			change_log:record_change("copied")
		end } } },
	}
	--: is(link_elements, List(page_description.PageElement))
	if self.qr_code_image then table.insert(link_elements, 1, { discriminator = "picture", key = "code", style_rule = style_sheet.code, picture_name = "code", alternative_text = "QR code of the link" }) end
	local elements = {
		{ discriminator = "heading", key = "title", text = "Connect a device" },
		{ discriminator = "text", key = "gives", text = options.access_description },
		{ discriminator = "group", key = "scan", style_rule = style_sheet.scan, children = link_elements },
		{ discriminator = "heading", key = "devices", text = #connected_devices == 0 and "No devices connected" or #connected_devices == 1 and "1 device" or ("%d devices"):format(#connected_devices) },
	}
	--: is(elements, List(page_description.PageElement))
	for _, device in ipairs(connected_devices) do
		local name, connected_page_count = device_name_from_user_agent(device.reported_user_agent), options.hosted_site:count_connected_pages(device.id)
		local access_text = options.describe_access and options.describe_access(device) .. ", " or ""
		elements[#elements + 1] = { discriminator = "group", key = device.id, style_rule = style_sheet.device, accessible_name = name, children = {
			{ discriminator = "text", key = "name", text = name },
			{ discriminator = "text", key = "about", style_rule = style_sheet.about, text = access_text .. (access_text == "" and "Connected " or "connected ") .. format_elapsed_time(get_displayed_unix_seconds(self) - device.registered_since_unix_seconds) .. (connected_page_count > 0 and ", open now" or "") },
			{ discriminator = "button", key = "end", text = "Disconnect", accessible_name = "Disconnect " .. name, press = function() options.hosted_site:remove_device(device.id) end },
		} }
	end
	return elements
end

-- Returns the image that an element of the view refers to by name, for ui.window_renderer.
function DeviceConnectionView:find_image(image_name)
	--: is(image_name, String)
	--: returns(Optional(pixel_images.PixelImage))
	return image_name == "code" and self.qr_code_image or nil
end

M.DeviceConnectionView = DeviceConnectionView

return M
