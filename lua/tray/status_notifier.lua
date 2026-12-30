-- The tray of desktops on Linux: StatusNotifierItem on the bus of the session, as KDE, bars such as Waybar and Quickshell, and GNOME with an extension draw it.
-- Interface: data/dbus/org.kde.StatusNotifierItem.xml, with ProvideXdgActivationToken of KDE's (invent.kde.org/frameworks/kstatusnotifieritem). Without a watcher on the bus nothing is drawn.
--
--   status_notifier(open_bus, id, process_number, soon) -> tray.DesktopTray
--     open_bus(): a connection of its own to the bus of the session. id: the program's, the same each time. soon(f): runs f() once what happens now is over
local connections = require("dbus.connection")
local dbus_menu = require("tray.dbus_menu")
local served_object = require("dbus.served_object")
local services = require("dbus.service")
local tray = require("tray.tray")
local values = require("dbus.values")
local watcher_made = require("dbus.made.org_kde_StatusNotifierWatcher")

local ITEM = "org.kde.StatusNotifierItem"
local WATCHER, WATCHER_PATH = "org.kde.StatusNotifierWatcher", "/StatusNotifierWatcher"
-- A host that is told only the name of the program looks for the icon at this path.
local PATH, MENU_PATH = "/StatusNotifierItem", "/StatusNotifierItem/Menu"
local METHODS = '<method name="ProvideXdgActivationToken"><arg name="token" type="s" direction="in"/></method>'
	.. '<method name="ContextMenu"><arg name="x" type="i" direction="in"/><arg name="y" type="i" direction="in"/></method>'
	.. '<method name="Activate"><arg name="x" type="i" direction="in"/><arg name="y" type="i" direction="in"/></method>'
	.. '<method name="SecondaryActivate"><arg name="x" type="i" direction="in"/><arg name="y" type="i" direction="in"/></method>'
	.. '<method name="Scroll"><arg name="delta" type="i" direction="in"/><arg name="orientation" type="s" direction="in"/></method>'
	.. '<signal name="NewIcon"/><signal name="NewTitle"/><signal name="NewToolTip"/><signal name="NewStatus"><arg name="status" type="s"/></signal>'
local OPTIONS = { within = 10000 } --: is(OPTIONS, services.Options)

local function text(value)
	--: is(value, String)
	--: returns(values.Variant)
	return values.variant("s", values.text(value))
end

-- ARGB32 in the byte order of networks.
local function pixmap(picture)
	--: is(picture, tray.TrayPicture)
	--: returns(values.Value)
	local parts, floor = {}, math.floor --: is(parts, List(String))
	for i, pixel in ipairs(picture.argb_pixels) do parts[i] = string.char(floor(pixel / 2 ^ 24) % 256, floor(pixel / 65536) % 256, floor(pixel / 256) % 256, pixel % 256) end
	return values.items({ values.number(picture.picture_side), values.number(picture.picture_side), values.bytes(table.concat(parts)) })
end

return function(open_bus, id, process_number, soon)
	--: is(open_bus, Function({}, { services.Bus })); is(id, String); is(process_number, Number); is(soon, Function({ Function({}, {}) }, {}))
	--: returns(tray.DesktopTray)
	local shown_count = 0
	local own = { show_icon = function(what)
		shown_count = shown_count + 1
		local bus, is_over, token = open_bus(), false, nil --: is(token, Optional(String))
		local pixmaps = nil --: is(pixmaps, Optional(values.Value))
		-- Once the answer is on its way: what is asked for may remove the icon.
		local function later(f)
			--: is(f, Function({ Optional(String) }, {}))
			--: returns()
			local given = token
			token = nil
			soon(function() if not is_over then f(given) end end)
		end
		local menu, menu_changed = dbus_menu.new(bus, MENU_PATH, what.menu_items, function(item_id) later(function(given) what.item_chosen(item_id, given) end) end)
		local function done(call) call.answer("", function() end) end
		--: is(done, connections.Serve)
		local methods = {
			ProvideXdgActivationToken = function(call)
				local given = call.body:s()
				token = given ~= "" and given or nil
				done(call)
			end,
			Activate = function(call)
				done(call)
				later(what.icon_pressed)
			end,
			-- Whoever calls ContextMenu doesn't draw menus, and this one can't be drawn at a place that somebody else names.
			ContextMenu = done, SecondaryActivate = done, Scroll = done,
		} --: is(methods, Map(String, connections.Serve))
		local item = served_object({ { interface_name = ITEM, described_members = METHODS, served_methods = methods, served_properties = function()
			local all = pixmaps
			if not all then
				local each = {} --: is(each, List(values.Value))
				for i, picture in ipairs(what.icon_pictures()) do each[i] = pixmap(picture) end
				all = values.items(each)
				pixmaps = all
			end
			return { { served_name = "Category", served_value = text("ApplicationStatus") }, { served_name = "Id", served_value = text(id) }, { served_name = "Title", served_value = text(what.icon_title) }, { served_name = "Status", served_value = text("Active") },
				{ served_name = "WindowId", served_value = values.variant("i", values.number(0)) }, { served_name = "IconName", served_value = text("") }, { served_name = "IconPixmap", served_value = values.variant("a(iiay)", all) },
				{ served_name = "ToolTip", served_value = values.variant("(sa(iiay)ss)", values.items({ values.text(""), values.items({}), values.text(what.icon_title), values.text("") })) },
				{ served_name = "ItemIsMenu", served_value = values.variant("b", values.flag(false)) }, { served_name = "Menu", served_value = values.variant("o", values.text(MENU_PATH)) } }
		end } })
		local menu_object = served_object({ menu })
		local name = ("%s-%d-%d"):format(ITEM, process_number, shown_count)
		bus.offer(name, function(call)
			local path = call.message.path
			if path == PATH then return item(call) end
			if path == MENU_PATH then return menu_object(call) end
			call.refuse("org.freedesktop.DBus.Error.UnknownObject", "no such object")
		end, function() end)
		local watcher = bus.service(WATCHER)
		-- Each time there is another one: it has forgotten what it was told before.
		local stop = watcher.there(function(is_there)
			if is_there and not is_over then watcher_made.call.RegisterStatusNotifierItem(watcher.object(WATCHER_PATH), name, OPTIONS, function() end) end
		end)
		return { items_changed = function() if not is_over then menu_changed() end end, picture_changed = function()
			pixmaps = nil
			if not is_over then bus.signal(PATH, ITEM, "NewIcon", "", function() end) end
		end, remove_icon = function()
			if is_over then return end
			is_over = true
			stop()
			bus.close()
		end }
	end } --: is(own, tray.DesktopTray)
	return own
end
