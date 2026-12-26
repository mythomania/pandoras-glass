-- The connection to programs on a bus (dbus.*), over a bus of its own, dbus-daemon, which itself refuses what isn't D-Bus.
local calls = require("dbus.calls")
local connections = require("dbus.connection")
local descriptions = require("dbus.description")
local live = require("dbus.live")
local messages = require("dbus.messages")
local notes = require("dbus.notes")
local player = require("dbus.made.org_mpris_MediaPlayer2_Player")
local services = require("dbus.service")
local types = require("dbus.types")
local values = require("dbus.values")
local walk = require("dbus.walk")
local wire = require("dbus.wire")

local support = ...
local eq, memory, c = support.eq, support.memory, support.libc
local M = {}

local PLAYER, PATH = "org.mpris.MediaPlayer2.Player", "/org/mpris/MediaPlayer2"
local ERROR = "org.freedesktop.DBus.Error."
-- Milliseconds, only for what doesn't come at all.
local PATIENCE = support.LONGEST * 1000

-- Runs f(bus) with a bus of its own. bus: connect() -> a connection; wait(done): until done() is true; stop(): ends the bus itself.
local function with_bus(f)
	local daemon = support.program("DBUS_DAEMON", "dbus-daemon")
	if not daemon then support.skip("no dbus-daemon") end
	local directory = support.directory()
	directory.write("config", [[<!DOCTYPE busconfig PUBLIC "-//freedesktop//DTD D-Bus Bus Configuration 1.0//EN" "http://www.freedesktop.org/standards/dbus/1.0/busconfig.dtd">
<busconfig><type>session</type><listen>unix:path=]] .. directory.path .. [[/bus</listen><policy context="default">
<allow send_destination="*"/><allow receive_sender="*"/><allow own="*"/><allow user="*"/></policy></busconfig>]])
	-- It stays, so it may not have what support.run reads to its end.
	local ok, why = support.run(support.LONGEST, "sh", "-c", '"$1" --config-file="$2/config" --fork --print-pid > "$2/pid" 2> "$2/errors" 9>&-', "sh", daemon, directory.path)
	assert(ok, why)
	local pid = assert(directory.read("pid"):match("%d+"))
	local logged = {}
	local sockets = require("linux.sockets")(c, memory, function(why) logged[#logged + 1] = why end)
	local connect = connections({ sockets = sockets, now_ms = support.now_ms, uid = require("linux.processes")(c).uid(), memory = memory,
		close = function(fd) c.close(fd) end, log = function(why) logged[#logged + 1] = why end })
	local is_running = true
	local bus = { logged = logged, address = "unix:path=" .. directory.path .. "/bus" }
	function bus.connect() return connect(bus.address) end
	function bus.wait(done)
		local stop = support.now_ms() + PATIENCE
		while not done() do
			assert(support.now_ms() < stop, "it never came")
			if #logged > 0 then error(table.concat(logged, "; "), 0) end
			sockets.wait(1000)
		end
	end
	-- What f(done) hands to done.
	function bus.result(f)
		local got = nil
		f(function(...) got = { ... } end)
		bus.wait(function() return got end)
		return got[1], got[2]
	end
	function bus.stop()
		if is_running then support.run(support.LONGEST, "kill", pid) end
		is_running = false
	end
	local went_well, trouble = xpcall(function() f(bus) end, support.traceback)
	bus.stop()
	directory.remove()
	if not went_well then error(trouble, 0) end
	eq(table.concat(logged, "; "), "", "what was logged")
end

-- A stand-in: serve[interface .. "." .. member](call) answers.
local function offer(bus, name, serve)
	local connection = bus.connect()
	local own = services(connection, notes)
	local problem = bus.result(function(done)
		own.offer(name, function(call)
			local f = serve[call.message.interface .. "." .. call.message.member]
			if f then return f(call) end
			call.refuse(ERROR .. "UnknownMethod", "no " .. call.message.member)
		end, function(trouble) done(trouble or false) end)
	end)
	eq(problem, false)
	return connection
end

local function property(name, signature, value) return { [name] = values.variant(signature, value) } end
local function write_properties(to, map) wire.write_map(to, map, to.s, values.write_variant) end

local function a_player(state)
	return {
		[PLAYER .. ".Next"] = function(call)
			state.nexts = (state.nexts or 0) + 1
			call.answer("", function() end)
		end,
		[PLAYER .. ".Pause"] = function() end,
		[PLAYER .. ".Play"] = function(call) call.refuse(ERROR .. "LimitsExceeded", "not now") end,
		[PLAYER .. ".Stop"] = function(call) call.answer("s", function(to) to:s("nobody said that this comes") end) end,
		["org.freedesktop.DBus.Properties.GetAll"] = function(call)
			state.asked = (state.asked or 0) + 1
			call.answer("a{sv}", function(to) write_properties(to, state.properties) end)
		end,
		["org.freedesktop.DBus.Properties.Get"] = function(call)
			call.body:s()
			call.answer("v", function(to) values.write_variant(to, state.properties[call.body:s()]) end)
		end,
		["org.freedesktop.DBus.Properties.Set"] = function(call)
			call.body:s()
			state.properties[call.body:s()] = values.read_variant(call.body)
			call.answer("", function() end)
		end,
	}
end

function M.a_player_is_used_with_types()
	with_bus(function(bus)
		local state = { properties = property("PlaybackStatus", "s", values.text("Playing")) }
		state.properties.CanSeek = values.variant("b", values.flag(false))
		state.properties.Volume = values.variant("s", values.text("loud"))
		local far = offer(bus, "org.mpris.MediaPlayer2.one", a_player(state))
		local object = services(bus.connect(), notes).service("org.mpris.MediaPlayer2.one").object(PATH)
		local answer, problem = bus.result(function(done) player.call.Next(object, {}, done) end)
		assert(answer, problem and problem.text)
		eq(state.nexts, 1)
		answer, problem = bus.result(function(done) player.call.Play(object, {}, done) end)
		eq(answer, nil)
		eq(problem.kind .. " " .. problem.text .. " " .. problem.is_done, "not_now not now no")
		answer, problem = bus.result(function(done) player.call.Previous(object, {}, done) end)
		eq(problem.kind, "missing")
		-- It never answers.
		answer, problem = bus.result(function(done) player.call.Pause(object, { within = 20 }, done) end)
		eq(problem.kind .. " " .. problem.is_done, "late unknown")
		answer, problem = bus.result(function(done) player.call.Stop(object, {}, done) end)
		eq(problem.kind, "unfit")
		answer, problem = bus.result(function(done) player.read.Volume(object, {}, done) end)
		eq(problem.kind, "unfit")
		eq(bus.result(function(done) player.read.PlaybackStatus(object, {}, done) end), "Playing")
		assert(bus.result(function(done) player.write.Rate(object, 1.5, {}, done) end))
		eq(state.properties.Rate.value.number, 1.5)
		-- A position that a Number can't hold.
		local heard
		player.hear.Seeked(object, function(got) heard = got end)
		bus.result(function(done) player.read.PlaybackStatus(object, {}, done) end)
		eq(far:signal(PATH, PLAYER, "Seeked", "x", function(to) to:x("-9007199254740993") end), nil)
		bus.wait(function() return heard end)
		eq(heard.Position, "-9007199254740993")
	end)
end

function M.properties_are_followed_while_it_comes_and_goes()
	with_bus(function(bus)
		local state = { properties = property("PlaybackStatus", "s", values.text("Playing")) }
		state.properties.CanSeek = values.variant("b", values.flag(true))
		local object = services(bus.connect(), notes).service("org.mpris.MediaPlayer2.one").object(PATH)
		local told = {}
		local following = player.follow(object, {}, function(now, problem)
			told[#told + 1] = now and tostring(now.PlaybackStatus) .. " " .. tostring(now.CanSeek) or problem.kind
		end)
		local function until_told(count, what)
			bus.wait(function() return #told >= count end)
			eq(told[count], what)
		end
		until_told(1, "absent")
		local far = offer(bus, "org.mpris.MediaPlayer2.one", a_player(state))
		until_told(2, "Playing true")
		local function say(changed, asked_for)
			for name, value in pairs(changed) do state.properties[name] = value end
			eq(far:signal(PATH, "org.freedesktop.DBus.Properties", "PropertiesChanged", "sa{sv}as", function(to)
				to:s(PLAYER)
				write_properties(to, changed)
				wire.write_items(to, 4, asked_for, to.s)
			end), nil)
		end
		say(property("CanSeek", "b", values.flag(false)), {})
		until_told(3, "Playing false")
		-- Only that it changed is said.
		state.properties.PlaybackStatus = values.variant("s", values.text("Paused"))
		say({}, { "PlaybackStatus" })
		until_told(4, "Paused false")
		far:close()
		until_told(5, "absent")
		offer(bus, "org.mpris.MediaPlayer2.one", a_player(state))
		until_told(6, "Paused false")
		following.stop()
		eq(#told, 6)
	end)
end

function M.a_call_ends_when_the_program_or_the_bus_does()
	with_bus(function(bus)
		local far = offer(bus, "org.example.Slow", { ["org.example.Slow.Wait"] = function() end })
		local connection = bus.connect()
		local object = services(connection, notes).service("org.example.Slow").object("/")
		local ask = { interface = "org.example.Slow", member = "Wait", signature = "", write = function() end }
		local got
		object.call(ask, function(_, problem) got = problem end)
		local stopped = false
		object.call(ask, function() stopped = true end)()
		bus.result(function(done) services(connection, notes).names(done) end)
		eq(got, nil)
		far:close()
		bus.wait(function() return got end)
		eq(got.kind .. " " .. got.is_done, "gone unknown")
		local _, absent = bus.result(function(done) object.call(ask, done) end)
		eq(absent.kind .. " " .. absent.is_done, "absent no")
		offer(bus, "org.example.Slow", { ["org.example.Slow.Wait"] = function() end })
		got = nil
		object.call(ask, function(_, problem) got = problem end)
		bus.result(function(done) services(connection, notes).names(done) end)
		local ended
		connection:state(function(what) ended = what end)
		bus.stop()
		bus.wait(function() return got and ended == "lost" end)
		eq(got.kind, "lost")
		_, got = bus.result(function(done) object.call(ask, done) end)
		eq(got.kind, "lost")
		eq(stopped, false)
		connection = connections({ sockets = require("linux.sockets")(c, memory, error), now_ms = support.now_ms, uid = 0, memory = memory, close = c.close, log = error })
		eq(connection("unix:path=/nowhere;tcp:host=x").why, "cannot connect to /nowhere: No such file or directory; no way to connect to tcp:host=x")
	end)
end

function M.what_was_handed_out_reaches_nothing_else()
	with_bus(function(bus)
		local state = { properties = property("PlaybackStatus", "s", values.text("Playing")) }
		state.properties.Rate = values.variant("d", values.number(1))
		local far = offer(bus, "org.mpris.MediaPlayer2.one", a_player(state))
		local whole = services(bus.connect(), notes).service("org.mpris.MediaPlayer2.one")
		local part = whole.only({ { interface = PLAYER, member = "Next", use = "call" }, { below = "/org/mpris", interface = PLAYER, member = "PlaybackStatus", use = "read" } })
		local object = part.object(PATH)
		assert(bus.result(function(done) player.call.Next(object, {}, done) end))
		eq(bus.result(function(done) player.read.PlaybackStatus(object, {}, done) end), "Playing")
		local function refused(f)
			local answer, problem = bus.result(f)
			eq(answer, nil)
			eq(problem.kind .. " " .. problem.is_done, "not_allowed no")
		end
		refused(function(done) player.call.Play(object, {}, done) end)
		refused(function(done) player.read.Rate(object, {}, done) end)
		refused(function(done) player.write.Rate(object, 2, {}, done) end)
		refused(function(done) object.read_all(PLAYER, {}, done) end)
		refused(function(done) object.hear(PLAYER, "Seeked", done) end)
		refused(function(done) player.read.PlaybackStatus(object.at("/org/mprisother"), {}, done) end)
		-- A property by the call that reads it.
		refused(function(done)
			object.call({ interface = "org.freedesktop.DBus.Properties", member = "Get", signature = "ss", write = function(to)
				to:s(PLAYER)
				to:s("Rate")
			end }, done)
		end)
		-- What was taken away can't be had again.
		refused(function(done) player.call.Play(part.only({ {} }).object(PATH), {}, done) end)
		-- Another program that sends the same signal isn't heard.
		local heard = 0
		player.hear.Seeked(whole.object(PATH), function() heard = heard + 1 end)
		bus.result(function(done) player.call.Next(whole.object(PATH), {}, done) end)
		bus.connect():signal(PATH, PLAYER, "Seeked", "x", function(to) to:x(1) end)
		far:signal(PATH, PLAYER, "Seeked", "x", function(to) to:x(2) end)
		bus.wait(function() return heard > 0 end)
		eq(heard, 1)
	end)
end

-- A value of a type, by a sequence of numbers that looks random.
local function some_value(one, dice)
	local code = one.code
	local function pick(list) return list[dice(#list)] end
	if code == "y" then return values.number(pick({ 0, 255, 7 })) end
	if code == "n" then return values.number(pick({ -32768, 32767, -1 })) end
	if code == "q" then return values.number(pick({ 0, 65535 })) end
	if code == "i" then return values.number(pick({ -2147483648, 2147483647, 0 })) end
	if code == "u" then return values.number(pick({ 0, 4294967295 })) end
	if code == "x" then return values.whole(pick({ 0, -1, 2 ^ 53 - 1, -(2 ^ 53 - 1), "9223372036854775807", "-9223372036854775808", "-9007199254740993" })) end
	if code == "t" then return values.whole(pick({ 0, 1, 2 ^ 32, "18446744073709551615", "9007199254740993" })) end
	if code == "d" then return values.number(pick({ 0.5, -1e300, 0, math.huge })) end
	if code == "b" then return values.flag(dice(2) == 1) end
	if code == "s" then return values.text(pick({ "", "a", "größer \240\159\142\181" })) end
	if code == "o" then return values.text(pick({ "/", "/a_1/B" })) end
	if code == "g" then return values.text(pick({ "", "a{sv}", "(ii)" })) end
	if code == "v" then
		local inside = pick({ "s", "ai", "(yd)", "v", "a{ys}" })
		return values.variant(inside, some_value(types.one(inside), dice))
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

function M.any_value_comes_back_as_it_was()
	with_bus(function(bus)
		offer(bus, "org.example.Echo", { ["org.example.Echo.Echo"] = function(call)
			local one = types.one(call.message.signature)
			local value = values.read(call.body, one)
			call.answer(call.message.signature, function(to) values.write(to, one, value) end)
		end })
		local object = services(bus.connect(), notes).service("org.example.Echo").object("/")
		local dice, count, back = dice_from(4711), 400, 0
		for each = 1, count do
			local signature = some_type(dice, 0)
			local value = some_value(types.one(signature), dice)
			local arg = { name = "", signature = signature, docs = "", notes = {} }
			calls.dynamic(object, "org.example.Echo", { name = "Echo", inputs = { arg }, outputs = { arg } }, { value }, {}, function(got, problem)
				assert(got, signature .. ": " .. (problem and problem.text or ""))
				eq(shown(got[1]), shown(value), signature)
				back = back + 1
			end)
			-- The bus lets a connection wait for only so many answers.
			if each % 100 == 0 then bus.wait(function() return back == each end) end
		end
		-- What isn't allowed is found here, and the connection stays.
		for signature, value in pairs({ s = values.text("\255"), o = values.text("a"), y = values.number(256), i = values.number(0.5), t = values.whole("18446744073709551616"),
			x = values.number(2 ^ 63), g = values.text("a"), ["(ss)"] = values.items({ values.text("") }), b = values.text("true") }) do
			local arg = { name = "", signature = signature, docs = "", notes = {} }
			local _, problem = bus.result(function(done) calls.dynamic(object, "org.example.Echo", { name = "Echo", inputs = { arg }, outputs = { arg } }, { value }, {}, done) end)
			eq(problem.kind, "misused", signature)
		end
		-- More than any buffer of a socket holds, both ways, while something else is asked.
		local large, small = ("x"):rep(20000000), nil
		local arg = { name = "", signature = "ay", docs = "", notes = {} }
		local function echo(value, done) calls.dynamic(object, "org.example.Echo", { name = "Echo", inputs = { arg }, outputs = { arg } }, { values.bytes(value) }, {}, done) end
		local got
		echo(large, function(list) got = list end)
		services(bus.connect(), notes).names(function(list) small = list end)
		bus.wait(function() return small end)
		eq(got, nil)
		bus.wait(function() return got end)
		eq(got[1].bytes == large, true)
	end)
end

function M.file_descriptors_go_along()
	with_bus(function(bus)
		offer(bus, "org.example.Files", { ["org.example.Files.Open"] = function(call)
			local near, far = support.socket_pair()
			near:send("from afar")
			near:close()
			call.answer("h", function(to) to:h(far.fd) end)
		end })
		local object = services(bus.connect(), notes).service("org.example.Files").object("/")
		local ask = { interface = "org.example.Files", member = "Open", signature = "", write = function() end }
		local fd = bus.result(function(done) calls.call(object, ask, "h", calls.reading.h, done) end)
		assert(support.is_close_on_exec(fd))
		local room = memory.Bytes(20)
		eq(room:text(0, (c.read(fd, room))), "from afar")
		c.close(fd)
		-- One that nobody took is closed.
		local kept
		bus.result(function(done)
			object.call(ask, function(got)
				kept = got.body.fds.list[1]
				done(true)
			end)
		end)
		bus.result(function(done) object.call(ask, done) end)
		eq(kept:is_open(), false)
	end)
end

function M.objects_are_followed()
	with_bus(function(bus)
		local MANAGER, THING = "org.freedesktop.DBus.ObjectManager", "org.example.Thing"
		local function write_interfaces(to, map) wire.write_map(to, map, to.s, write_properties) end
		local far = offer(bus, "org.example.Many", { [MANAGER .. ".GetManagedObjects"] = function(call)
			call.answer("a{oa{sa{sv}}}", function(to) wire.write_map(to, { ["/a"] = { [THING] = property("Size", "u", values.number(1)) } }, to.o, write_interfaces) end)
		end })
		local now
		live.objects(services(bus.connect(), notes).service("org.example.Many").object("/"), {}, function(objects) now = objects end)
		local function sizes()
			local parts = {}
			for path, interfaces in pairs(now or {}) do parts[#parts + 1] = path .. "=" .. tostring(values.as_number(values.get(interfaces[THING], "Size"))) end
			table.sort(parts)
			return table.concat(parts, " ")
		end
		bus.wait(function() return sizes() == "/a=1" end)
		far:signal("/", MANAGER, "InterfacesAdded", "oa{sa{sv}}", function(to)
			to:o("/b")
			write_interfaces(to, { [THING] = property("Size", "u", values.number(2)) })
		end)
		bus.wait(function() return sizes() == "/a=1 /b=2" end)
		far:signal("/b", "org.freedesktop.DBus.Properties", "PropertiesChanged", "sa{sv}as", function(to)
			to:s(THING)
			write_properties(to, property("Size", "u", values.number(3)))
			wire.write_items(to, 4, {}, to.s)
		end)
		far:signal("/", MANAGER, "InterfacesRemoved", "oas", function(to)
			to:o("/a")
			wire.write_items(to, 4, { THING }, to.s)
		end)
		bus.wait(function() return sizes() == "/b=3" end)
	end)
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

function M.objects_are_found_by_what_they_say()
	with_bus(function(bus)
		local below = { ["/"] = '<node name="a"/><node name="silent"/>', ["/a"] = '<node name="b"/><node name="/a/c"/>', ["/a/b"] = "", ["/a/c"] = "" }
		offer(bus, "org.example.Tree", { ["org.freedesktop.DBus.Introspectable.Introspect"] = function(call)
			local inside = below[call.message.path]
			if not inside then return call.refuse(ERROR .. "UnknownObject", "") end
			call.answer("s", function(to) to:s("<node>" .. inside .. "</node>") end)
		end })
		local found = {}
		bus.result(function(done)
			walk(services(bus.connect(), notes).service("org.example.Tree").object("/"), {}, function(path, _, problem)
				found[#found + 1] = path .. (problem and " " .. problem.kind or "")
				return true
			end, function() done(true) end)
		end)
		table.sort(found)
		eq(table.concat(found, ", "), "/, /a, /a/b, /a/c, /silent missing")
	end)
end

-- Whatever arrives, it's read or refused, and nothing else happens.
function M.broken_messages_are_refused()
	local message = messages(memory)
	local body = wire.writer(memory)
	local one = types.one("(sa{sv}ad(yv))")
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

-- In lua/dbus/made is what tools/dbus/write.lua makes of data/dbus.
function M.made_modules_are_what_the_descriptions_say()
	local module = support.made(support.root .. "/tools/dbus/module.lua")
	local ok, names = support.run(support.LONGEST, "ls", support.root .. "/data/dbus")
	assert(ok)
	local count = 0
	for name in names:gmatch("[^\n]+") do
		local interface = assert(descriptions.read(support.read(support.root .. "/data/dbus/" .. name))).interfaces[1]
		local own = interface.name:gsub("[^%w_]", "_")
		eq(support.read(support.root .. "/lua/dbus/made/" .. own .. ".lua") == module.write(interface, "data/dbus/" .. name), true, own)
		count = count + 1
	end
	local _, made = support.run(support.LONGEST, "ls", support.root .. "/lua/dbus/made")
	eq(select(2, made:gsub("[^\n]+", "")), count, "modules")
end

return M
