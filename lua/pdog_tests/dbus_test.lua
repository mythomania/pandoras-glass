-- What programs on a bus say to each other (dbus.*): the messages, the descriptions of interfaces, and the modules made from these. No bus is needed for it.
local calls = require("dbus.calls")
local descriptions = require("dbus.description")
local messages = require("dbus.messages")
local types = require("dbus.signature_types")
local values = require("dbus.variant_values")
local wire = require("dbus.marshaling")

local support = ...
local eq, memory = support.eq, support.memory
local M = {}

-- A value of a type, by a sequence of numbers that looks random.
local function some_value(one, dice)
	local code = one.code
	local function pick(list) return list[dice(#list)] end
	if code == "y" then return values.number(pick({ 0, 255, 7 })) end
	if code == "n" then return values.number(pick({ -32768, 32767, -1 })) end
	if code == "q" then return values.number(pick({ 0, 65535 })) end
	if code == "i" then return values.number(pick({ -2147483648, 2147483647, 0 })) end
	if code == "u" then return values.number(pick({ 0, 4294967295 })) end
	if code == "x" then return values.integer64(pick({ 0, -1, 2 ^ 53 - 1, -(2 ^ 53 - 1), "9223372036854775807", "-9223372036854775808", "-9007199254740993" })) end
	if code == "t" then return values.integer64(pick({ 0, 1, 2 ^ 32, "18446744073709551615", "9007199254740993" })) end
	if code == "d" then return values.number(pick({ 0.5, -1e300, 0, math.huge })) end
	if code == "b" then return values.flag(dice(2) == 1) end
	if code == "s" then return values.text(pick({ "", "a", "größer \240\159\142\181" })) end
	if code == "o" then return values.text(pick({ "/", "/a_1/B" })) end
	if code == "g" then return values.text(pick({ "", "a{sv}", "(ii)" })) end
	if code == "v" then
		local inside = pick({ "s", "ai", "(yd)", "v", "a{ys}" })
		return values.variant(inside, some_value(types.parse_single_type(inside), dice))
	end
	if one.text == "ay" then return values.bytes(pick({ "", "\0\255", "abc" })) end
	local list = {}
	for place = 1, code == "a" and dice(4) - 1 or #one.of do list[place] = some_value(code == "a" and one.of[1] or one.of[place], dice) end
	return values.items(list)
end
local function some_type(dice, depth)
	local basic = "ybnqiuxtdsogv"
	local kind = depth > 3 and 1 or dice(5)
	if kind <= 2 then
		local place = dice(#basic)
		return basic:sub(place, place)
	elseif kind == 3 then
		return "a" .. some_type(dice, depth + 1)
	elseif kind == 4 then
		local place = dice(#basic - 1)
		return "a{" .. basic:sub(place, place) .. some_type(dice, depth + 1) .. "}"
	end
	local parts = {}
	for place = 1, dice(3) do parts[place] = some_type(dice, depth + 1) end
	return "(" .. table.concat(parts) .. ")"
end
local function dice_from(seed)
	return function(sides)
		-- Lehmer's generator with the numbers of Park and Miller.
		seed = seed * 16807 % 2147483647
		return seed % sides + 1
	end
end
local function shown(value)
	if type(value) ~= "table" then return type(value) .. ":" .. tostring(value) end
	local parts = {}
	for key, each in pairs(value) do parts[#parts + 1] = tostring(key) .. "=" .. shown(each) end
	table.sort(parts)
	return "{" .. table.concat(parts, ",") .. "}"
end

local XML = [[<!DOCTYPE node PUBLIC "x" "http://nowhere/x.dtd">
<node xmlns:doc="x"><!-- Lights:

     On and off. -->
 <interface name="org.example.Lights">
  <!--
    Set:
    @on: whether it is &on;
      from now on
    @options: more

    * ``fade`` (``u``)

      How long it takes.

    The following results get returned via the signal:

    * ``was`` (``b``)
  -->
  <method name="Set"><arg name="on" type="b" direction="in"/><arg name="options" type="a{sv}"/><arg type="s" direction="out"/></method>
  <method name="Quick"><annotation name="org.freedesktop.DBus.Method.NoReply" value="true"/></method>
  <method name="Broken"><arg type="a" direction="in"/></method>
  <signal name="Changed"><arg name="is_on" type="b"/><doc:doc><doc:para>Said &amp; done</doc:para></doc:doc></signal>
  <property name="Brightness" type="u" access="readwrite"/>
  <property name="Id" type="s" access="read"><annotation name="org.freedesktop.DBus.Property.EmitsChangedSignal" value="const"/></property>
 </interface>
 <node name="lamp"/>
</node>]]

function M.descriptions_are_read()
	local found = assert(descriptions.read(XML))
	local lights = found.interfaces[1]
	eq(#found.problems .. found.problems[1], '1org.example.Lights.Broken: "a" isn\'t a signature: it ends too early')
	eq(found.children[1], "lamp")
	eq(lights.docs, "Lights:\n\nOn and off.")
	local set = descriptions.member(lights, "Set")
	eq(calls.signature_of(set.inputs) .. " " .. calls.signature_of(set.outputs), "ba{sv} s")
	eq(set.inputs[1].docs, "whether it is &on; from now on")
	eq(#set.keys, 2)
	eq(set.keys[1].name .. set.keys[1].signature .. set.keys[1].docs .. tostring(set.keys[1].is_result), "fadeuHow long it takes.false")
	eq(set.keys[2].name .. tostring(set.keys[2].is_result), "wastrue")
	eq(descriptions.member(lights, "Quick").is_silent, true)
	eq(lights.signals[1].docs, "Said & done")
	local brightness, id = lights.properties[1], lights.properties[2]
	eq(brightness.tells .. tostring(brightness.is_said) .. tostring(brightness.can_write), "valuefalsetrue")
	eq(id.tells .. tostring(id.is_said) .. tostring(id.can_write), "constanttruefalse")
	-- What the object says holds; a file only adds words.
	local alone = assert(descriptions.read('<node><interface name="org.example.Lights"><method name="Set"><arg type="i"/><arg type="a{sv}"/></method></interface></node>'))
	local both = descriptions.with_docs(alone, found.interfaces).interfaces[1]
	eq(#both.methods, 1)
	eq(both.methods[1].inputs[1].signature .. both.methods[1].inputs[1].name, "i")
	eq(both.methods[1].inputs[2].name, "options")
	for _, broken in ipairs({ "", "<node>", "<node></x>", "<a/>", "<node a=>", "<node><!--</node>", ("<node>"):rep(1000), "<node/><node/>" }) do
		local nothing, why = descriptions.read(broken)
		assert(nothing == nil and why, broken)
	end
end

-- Whatever arrives, it's read or refused, and nothing else happens.
function M.broken_messages_are_refused()
	local message = messages(memory)
	local body = wire.writer(memory)
	local one = types.parse_single_type("(sa{sv}ad(yv))")
	local dice = dice_from(99)
	values.write(body, one, some_value(one, dice))
	local whole = message.write({ kind = 4, flags = 1, path = "/a", interface = "a.b", member = "C", signature = one.text }, body, 7)
	eq(message.size(whole), #whole)
	local read = 0
	for _ = 1, 3000 do
		local at = dice(#whole)
		local broken = whole:sub(1, at - 1) .. string.char(dice(256) - 1) .. whole:sub(at + 1)
		if dice(4) == 1 then broken = broken:sub(1, dice(#broken)) end
		local ok, why = pcall(function()
			message.size(broken)
			local got = message.read(broken, function() return {} end)
			for _, each in ipairs(assert(types.parse(got.message.signature))) do values.read(got.body, each) end
		end)
		if ok then read = read + 1 else eq(type(why), "string") end
		assert(ok or not why:find("attempt to", 1, true), why)
	end
	assert(read > 0 and read < 3000)
end

-- In lua/dbus/made is what lua/dbus/from_descriptions/write_modules.lua makes of data/dbus.
function M.made_modules_are_what_the_descriptions_say()
	local module = support.load("../../lua/dbus/from_descriptions/generate_module.lua")
	local ok, names = support.run(60, "ls", support.root .. "/data/dbus")
	assert(ok)
	local count = 0
	for name in names:gmatch("[^\n]+") do
		local interface = assert(descriptions.read(support.read(support.root .. "/data/dbus/" .. name))).interfaces[1]
		local own = interface.name:gsub("[^%w_]", "_")
		eq(support.read(support.root .. "/lua/dbus/made/" .. own .. ".lua") == module.write(interface, "data/dbus/" .. name), true, own)
		count = count + 1
	end
	local _, made = support.run(60, "ls", support.root .. "/lua/dbus/made")
	eq(select(2, made:gsub("[^\n]+", "")), count, "modules")
end

return M
