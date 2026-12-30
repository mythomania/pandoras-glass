-- A menu that another program draws: com.canonical.dbusmenu, version 3 (data/dbus/com.canonical.dbusmenu.xml).
--
--   dbus_menu.new(bus, path, items, chosen) -> interface, changed
--     items() -> List(tray.TrayItem), as they are now. chosen(id): one of them was pressed
--     interface: for dbus.served_object, at `path`. changed(): items() gives something else than it did
-- An item keeps its number for as long as this menu is there, so that a press on a menu that was drawn earlier still means the same.
local connections = require("dbus.connection")
local served_object = require("dbus.served_object")
local services = require("dbus.service")
local tray = require("tray.tray")
local values = require("dbus.variant_values")
local wire = require("dbus.marshaling")

local M = { INTERFACE = "com.canonical.dbusmenu" }

--: MenuRow = { row_number = Number, row_properties = Map(String, values.Variant) }

local ERROR = "org.freedesktop.DBus.Error."
local METHODS = '<method name="GetLayout"><arg type="i" direction="in"/><arg type="i" direction="in"/><arg type="as" direction="in"/><arg type="u" direction="out"/><arg type="(ia{sv}av)" direction="out"/></method>'
	.. '<method name="GetGroupProperties"><arg type="ai" direction="in"/><arg type="as" direction="in"/><arg type="a(ia{sv})" direction="out"/></method>'
	.. '<method name="GetProperty"><arg type="i" direction="in"/><arg type="s" direction="in"/><arg type="v" direction="out"/></method>'
	.. '<method name="Event"><arg type="i" direction="in"/><arg type="s" direction="in"/><arg type="v" direction="in"/><arg type="u" direction="in"/></method>'
	.. '<method name="EventGroup"><arg type="a(isvu)" direction="in"/><arg type="ai" direction="out"/></method>'
	.. '<method name="AboutToShow"><arg type="i" direction="in"/><arg type="b" direction="out"/></method>'
	.. '<method name="AboutToShowGroup"><arg type="ai" direction="in"/><arg type="ai" direction="out"/><arg type="ai" direction="out"/></method>'
	.. '<signal name="LayoutUpdated"><arg type="u"/><arg type="i"/></signal>'

local function read_number(from)
	--: is(from, wire.Reader)
	--: returns(Number)
	return from:i()
end
local function write_numbers(to, all)
	--: is(to, wire.Writer); is(all, List(Number))
	--: returns()
	wire.write_items(to, 4, all, function(writer, one) writer:i(one) end)
end
local function write_row(to, row)
	--: is(to, wire.Writer); is(row, MenuRow)
	--: returns()
	to:struct()
	to:i(row.row_number)
	wire.write_map(to, row.row_properties, function(writer, key) writer:s(key) end, function(writer, value) values.write_variant(writer, value) end)
end

function M.new(bus, path, items, chosen)
	--: is(bus, services.Bus); is(path, String); is(items, Function({}, { List(tray.TrayItem) })); is(chosen, Function({ String }, {}))
	--: returns(served_object.ServedInterface, Function({}, {}))
	-- number_of: by an item's id, and for the line above it by "-" and that. The menu itself is 0.
	local number_of, id_of, last, revision, told = {}, {}, 0, 1, nil
	--: is(number_of, Map(String, Number)); is(id_of, Map(Number, String)); is(told, Optional(String))
	local function number_for(key)
		--: is(key, String)
		--: returns(Number)
		local known = number_of[key]
		if known then return known end
		last = last + 1
		number_of[key] = last
		return last
	end
	local function rows()
		--: returns(List(MenuRow), String)
		local out, all = {}, {} --: is(out, List(MenuRow)); is(all, List(String))
		for _, item in ipairs(items()) do
			if item.begins_group then out[#out + 1] = { row_number = number_for("-" .. item.item_id), row_properties = { type = values.variant("s", values.text("separator")) } } end
			local number = number_for(item.item_id)
			id_of[number] = item.item_id
			-- One "_" marks the letter after it, two are one that is shown.
			out[#out + 1] = { row_number = number, row_properties = { label = values.variant("s", values.text((item.item_label:gsub("_", "__")))) } }
			all[#all + 1] = item.item_id .. "\0" .. item.item_label .. (item.begins_group and "\0-" or "")
		end
		return out, table.concat(all, "\0\0")
	end
	-- Whether whoever drew the menu has to ask for it again.
	local function is_other()
		--: returns(Boolean)
		local _, now = rows()
		if told == nil or told == now then return false end
		told, revision = now, revision + 1
		return true
	end
	local function top()
		--: returns(MenuRow)
		return { row_number = 0, row_properties = { ["children-display"] = values.variant("s", values.text("submenu")) } }
	end
	-- "clicked" is what this menu has a use for; "opened", "closed" and "hovered" come as well.
	local function happened(number, what)
		--: is(number, Number); is(what, String)
		--: returns(Boolean)
		local id = id_of[number]
		if id and what == "clicked" then chosen(id) end
		return id ~= nil or number == 0
	end
	local methods = {
		GetLayout = function(call)
			local parent, depth = call.body:i(), call.body:i()
			local all, now = rows()
			local own, below = top(), all
			if parent ~= 0 then
				below = {}
				local found = nil --: is(found, Optional(MenuRow))
				for _, row in ipairs(all) do if row.row_number == parent then found = row end end
				if not found then return call.refuse(ERROR .. "InvalidArgs", "no such item") end
				own = found
			end
			if depth == 0 then below = {} end
			if parent == 0 and depth ~= 0 then told = now end
			call.reply("u(ia{sv}av)", function(to)
				to:u(revision)
				write_row(to, own)
				wire.write_items(to, 1, below, function(writer, row)
					writer:g("(ia{sv}av)")
					write_row(writer, row)
					wire.write_items(writer, 1, {}, function() end)
				end)
			end)
		end,
		GetGroupProperties = function(call)
			local wanted, is_wanted, out = wire.items(call.body, 4, read_number), {}, {} --: is(is_wanted, Set(Number)); is(out, List(MenuRow))
			for _, number in ipairs(wanted) do is_wanted[number] = true end
			local all = rows()
			table.insert(all, 1, top())
			for _, row in ipairs(all) do if #wanted == 0 or is_wanted[row.row_number] then out[#out + 1] = row end end
			call.reply("a(ia{sv})", function(to) wire.write_items(to, 8, out, write_row) end)
		end,
		GetProperty = function(call)
			local number, name = call.body:i(), call.body:s()
			local all = rows()
			table.insert(all, 1, top())
			for _, row in ipairs(all) do
				local value = row.row_number == number and row.row_properties[name]
				if value then return call.reply("v", function(to) values.write_variant(to, value) end) end
			end
			call.refuse(ERROR .. "InvalidArgs", "no such item or property")
		end,
		Event = function(call)
			local is_known = happened(call.body:i(), call.body:s())
			if is_known then call.reply("", function() end) else call.refuse(ERROR .. "InvalidArgs", "no such item") end
		end,
		EventGroup = function(call)
			local unknown = {} --: is(unknown, List(Number))
			for _, one in ipairs(wire.items(call.body, 8, function(from)
				from:struct()
				local number, what = from:i(), from:s()
				values.read_variant(from)
				from:u()
				return { number = number, what = what }
			end)) do
				if not happened(one.number, one.what) then unknown[#unknown + 1] = one.number end
			end
			call.reply("ai", function(to) write_numbers(to, unknown) end)
		end,
		AboutToShow = function(call)
			local needs = is_other()
			call.reply("b", function(to) to:b(needs) end)
		end,
		AboutToShowGroup = function(call)
			local needs = is_other()
			call.reply("aiai", function(to)
				write_numbers(to, needs and { 0 } or {})
				write_numbers(to, {})
			end)
		end,
	} --: is(methods, Map(String, connections.Serve))
	return { interface_name = M.INTERFACE, described_members = METHODS, served_methods = methods, served_properties = function()
		return { { served_name = "Version", served_value = values.variant("u", values.number(3)) }, { served_name = "TextDirection", served_value = values.variant("s", values.text("ltr")) },
			{ served_name = "Status", served_value = values.variant("s", values.text("normal")) }, { served_name = "IconThemePath", served_value = values.variant("as", values.items({})) } }
	end }, function()
		if not is_other() then return end
		bus.signal(path, M.INTERFACE, "LayoutUpdated", "ui", function(to)
			to:u(revision)
			to:i(0)
		end)
	end
end

return M
