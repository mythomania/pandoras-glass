-- The icon in the tray over D-Bus (tray.status_notifier), without a bus, and the app's entry in the applications menu (applications.own_entry), without a disk.
local entries = require("programs.desktop_entry")
local icon_file = require("pdog.icon_file")
local own_entries = require("applications.own_entry")
local status_notifier = require("tray.status_notifier")
local types = require("dbus.signature_types")
local values = require("dbus.variant_values")
local wire = require("dbus.marshaling")

local support = ...
local eq, memory = support.eq, support.memory
local function eq_all(got, wanted) eq(table.concat(got, "\n"), table.concat(wanted, "\n")) end
local M = {}

-- A bus with a watcher that comes and goes. call(path, interface, member, signature, value...) -> the values of the answer, or nil and the name of the error
local function made_up_bus()
	local serve, there, registered, signals = nil, nil, {}, {}
	local own = { registered = registered, signals = signals }
	own.bus = { offer = function(name, answer) serve, own.name = answer, name end, close = function() own.is_closed = true end,
		signal = function(path, _, member) signals[#signals + 1] = path .. " " .. member end,
		service = function() return { subscribe_to_availability = function(tell) there = tell return function() there = nil end end, object = function()
			return { call = function(ask)
				local to = wire.writer(memory)
				ask.write(to)
				registered[#registered + 1] = ask.member .. " " .. wire.reader(memory, to:bytes(), true, {}):s()
				return function() end
			end }
		end } end }
	function own.watcher(is_there) if there then there(is_there) end end
	function own.call(path, interface, member, signature, ...)
		local to, given, out, trouble = wire.writer(memory), { ... }, {}, nil
		for i, one in ipairs(types.parse(signature)) do values.write(to, one, given[i]) end
		serve({ message = { path = path, interface = interface, member = member }, body = wire.reader(memory, to:bytes(), true, {}), refuse = function(name) trouble = name end, reply = function(sent, write)
			local back = wire.writer(memory)
			write(back)
			local from = wire.reader(memory, back:bytes(), true, {})
			for i, one in ipairs(types.parse(sent)) do out[i] = values.read(from, one) end
			assert(from:is_done(), "more was answered than its signature says")
		end })
		if trouble then return nil, trouble end
		return out
	end
	return own
end

local ITEM, MENU = "/StatusNotifierItem", "/StatusNotifierItem/Menu"
local function shown(items)
	local made, heard, waiting = made_up_bus(), {}, {}
	local icon = status_notifier(function() return made.bus end, "pdog", 7, function(f) waiting[#waiting + 1] = f end).show_icon({ icon_title = "T", menu_items = function() return items end,
		icon_pictures = { { picture_side = 1, unmultiplied_argb_pixels = { 0x80010203 } } },
		icon_pressed = function(token) heard[#heard + 1] = "pressed " .. tostring(token) end, item_chosen = function(id, token) heard[#heard + 1] = id .. " " .. tostring(token) end })
	return made, icon, heard, function()
		local now = waiting
		waiting = {}
		for _, f in ipairs(now) do f() end
	end
end
local function layout(made)
	local got = made.call(MENU, "com.canonical.dbusmenu", "GetLayout", "iias", values.number(0), values.number(-1), values.items({}))
	local out = {}
	for i, one in ipairs(got[2].items[3].items) do
		local parts = one.value.items
		local pair = parts[2].items[1].items
		out[i] = { number = parts[1].number, text = pair[1].text .. "=" .. pair[2].value.text }
	end
	return out, got[1].number
end

function M.is_registered_with_each_watcher()
	local made, icon = shown({})
	eq(#made.registered, 0)
	made.watcher(true)
	made.watcher(false)
	made.watcher(true)
	eq_all(made.registered, { "RegisterStatusNotifierItem org.kde.StatusNotifierItem-7-1", "RegisterStatusNotifierItem org.kde.StatusNotifierItem-7-1" })
	icon.remove_icon()
	made.watcher(true)
	eq(#made.registered, 2)
	eq(made.is_closed, true)
end

function M.the_picture_is_in_the_byte_order_of_networks()
	local made = shown({})
	local got = made.call(ITEM, "org.freedesktop.DBus.Properties", "Get", "ss", values.text("org.kde.StatusNotifierItem"), values.text("IconPixmap"))
	eq(got[1].value.items[1].items[3].bytes, "\128\1\2\3")
	assert(made.call(ITEM, "org.freedesktop.DBus.Properties", "GetAll", "s", values.text("org.kde.StatusNotifierItem")))
	assert(made.call(ITEM, "org.freedesktop.DBus.Introspectable", "Introspect", "")[1].text:find('name="IconPixmap" type="a(iiay)"', 1, true))
end

function M.a_press_has_the_token_that_came_before_it()
	local made, icon, heard, go_on = shown({})
	made.call(ITEM, "org.kde.StatusNotifierItem", "ProvideXdgActivationToken", "s", values.text("abc"))
	made.call(ITEM, "org.kde.StatusNotifierItem", "Activate", "ii", values.number(0), values.number(0))
	eq(#heard, 0)
	go_on()
	made.call(ITEM, "org.kde.StatusNotifierItem", "Activate", "ii", values.number(0), values.number(0))
	go_on()
	eq_all(heard, { "pressed abc", "pressed nil" })
	made.call(ITEM, "org.kde.StatusNotifierItem", "Activate", "ii", values.number(0), values.number(0))
	icon.remove_icon()
	go_on()
	eq(#heard, 2)
end

function M.the_menu_keeps_its_numbers()
	local items = { { item_id = "a", item_label = "A_b", begins_group = false }, { item_id = "c", item_label = "C", begins_group = true } }
	local made, icon, heard, go_on = shown(items)
	local all, revision = layout(made)
	eq_all({ all[1].text, all[2].text, all[3].text }, { "label=A__b", "type=separator", "label=C" })
	icon.items_changed()
	eq(#made.signals, 0)
	table.remove(items, 1)
	icon.items_changed()
	eq_all(made.signals, { MENU .. " LayoutUpdated" })
	local now, later = layout(made)
	eq(later, revision + 1)
	eq(now[2].number, all[3].number)
	made.call(MENU, "com.canonical.dbusmenu", "Event", "isvu", values.number(all[3].number), values.text("clicked"), values.variant("s", values.text("")), values.number(0))
	made.call(MENU, "com.canonical.dbusmenu", "Event", "isvu", values.number(all[3].number), values.text("hovered"), values.variant("s", values.text("")), values.number(0))
	local unknown = made.call(MENU, "com.canonical.dbusmenu", "EventGroup", "a(isvu)", values.items({ values.items({ values.number(99), values.text("clicked"), values.variant("i", values.number(1)), values.number(0) }) }))
	eq(unknown[1].items[1].number, 99)
	go_on()
	eq_all(heard, { "c nil" })
	local _, trouble = made.call(MENU, "com.canonical.dbusmenu", "GetLayout", "iias", values.number(50), values.number(-1), values.items({}))
	eq(trouble, "org.freedesktop.DBus.Error.InvalidArgs")
end

local function icon_bytes(bits)
	local function number(value, size)
		local out = {}
		for i = 1, size do out[i], value = string.char(value % 256), math.floor(value / 256) end
		return table.concat(out)
	end
	local rows = "\5\6\7\8\9\10\11\12" .. "\1\2\3\128\0\0\0\0"
	local bitmap = number(40, 4) .. number(2, 4) .. number(4, 4) .. number(1, 2) .. number(bits, 2) .. ("\0"):rep(24) .. rows .. ("\0"):rep(8)
	return number(65536, 4) .. number(2, 2) .. ("\0"):rep(12) .. number(38, 4) .. ("\0"):rep(12) .. number(38 + #bitmap, 4) .. bitmap .. "\137PNG"
end

function M.the_pictures_come_from_the_icon_file()
	local all = icon_file(icon_bytes(32))
	eq(#all, 1)
	eq(all[1].picture_side, 2)
	eq_all(all[1].unmultiplied_argb_pixels, { 0x80030201, 0, 0x08070605, 0x0C0B0A09 })
	for _, broken in ipairs({ "", "x", icon_bytes(24), icon_bytes(32):sub(1, 80) }) do
		local none, why = icon_file(broken)
		eq(none, nil)
		assert(why)
	end
end

local function made_up_disk(there)
	return { find_file_type = function(path) return there[path] and "file" or nil end, is_link = function() return false end, read_file = function(path) return there[path] end,
		replace_file = function(path, bytes) there[path] = bytes return true end, remove_file_or_link = function(path) there[path] = nil return true end }
end
local function entry(there, folder)
	return own_entries.new(made_up_disk(there), "/apps", "pdog", "T", folder .. "/run", folder .. "/icon")
end
local FILE = "/apps/pdog.desktop"

local function started(bytes)
	local follow, own = nil, { shown = 0, removed = 0, said = {} }
	own.start = require("pdog.startup.tray")({ show_icon = function()
		own.shown = own.shown + 1
		return { items_changed = function() end, remove_icon = function() own.removed = own.removed + 1 end }
	end }, { follow = function(told) follow = told end, change = function() own.set(true) end }, "T", function() return bytes, not bytes and "no such file" or nil end, function(text) own.said[#own.said + 1] = text end,
		function() return {} end, function() end, function() end)
	function own.set(is_on) follow({ desktop = { tray_icon = { value = is_on } } }) end
	return own
end

function M.the_setting_takes_it_away()
	local own = started(icon_bytes(32))
	own.set(true)
	eq(own.shown, 0)
	own.start.begin_showing()
	eq(own.shown, 1)
	own.set(false)
	eq(own.removed, 1)
	eq(#own.said, 0)
end

function M.without_its_file_there_is_none_and_the_log_says_why()
	local own = started(nil)
	own.set(true)
	own.start.begin_showing()
	eq(own.shown, 0)
	eq_all(own.said, { "Can't show the tray icon: no such file" })
	eq(own.start.icon_switch.change_to(true), own.said[1])
end

function M.the_entry_follows_a_folder_that_was_moved()
	local there = { ["/old/run"] = "", ["/old/icon"] = "" }
	eq(entry(there, "/old").follow_program(), nil)
	eq(there[FILE], nil)
	eq(entry(there, "/old").set_added(true), nil)
	local before = there[FILE]
	there['/a $"\\ b/run'], there['/a $"\\ b/icon'] = "", ""
	eq(entry(there, '/a $"\\ b').follow_program(), nil)
	eq(there[FILE], before)
	there["/old/run"], there["/old/icon"] = nil, nil
	eq(entry(there, '/a $"\\ b').follow_program(), nil)
	local keys = entries.read(there[FILE])
	eq_all(entries.parse_exec_without_field_codes(keys.Exec), { '/a $"\\ b/run' })
	eq_all({ keys.TryExec, keys.Icon }, { '/a $"\\ b/run', '/a $"\\ b/icon' })
	eq(entry(there, "/new").set_added(false), nil)
	eq(there[FILE], nil)
end

function M.an_entry_of_somebody_else_stays()
	local there = { [FILE] = "[Desktop Entry]\nTryExec=/gone\n" }
	eq(entry(there, "/new").entry_state(), "foreign")
	eq(entry(there, "/new").follow_program(), nil)
	eq(entry(there, "/new").set_added(false), nil)
	assert(entry(there, "/new").set_added(true))
	eq(there[FILE], "[Desktop Entry]\nTryExec=/gone\n")
	assert(entry({}, "/100%").set_added(true))
end

return M
