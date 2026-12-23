-- Keyboard input's files and input methods over D-Bus.
local compose = require("input.compose")
local compose_files = require("input.compose_files")
local dbus = require("input.dbus")
local ibus_address = require("input.ibus_address")
local input_method = require("input.input_method")
local keysyms = require("input.keysyms")
local support = require("support")

local eq = support.eq

local T = {}

local function feed(table_, ...)
	local s = compose.state(table_)
	local status, text
	for _, name in ipairs({ ... }) do status, text = s:feed(assert(keysyms.from_name(name), name)) end
	return status, text
end

-- The Compose table found among files ({ [path] = text }) and the copy of
-- libX11's in data/.
local function load(files, vars, locale)
	local copy = support.root .. "/data/x11-locale"
	return compose_files({
		getenv = function(name) return vars[name] end, locale = locale, copy = copy, decompress = support.zlib.decompress,
		read_file = function(p)
			if p:sub(1, #copy) == copy then return (support.files.read_file(p)) end
			return files[p]
		end,
	}).load()
end

function T.the_locales_compose_file_from_the_copy()
	local t = assert(load({}, {}, "en_US.UTF-8"))
	local status, text = feed(t, "Multi_key", "o", "c")
	eq(status, "composed") eq(text, "©")
	eq(select(2, feed(t, "dead_acute", "e")), "é")
	eq(feed(t, "Multi_key", "c"), "composing") eq(feed(t, "Multi_key", "c", "F1"), "canceled") eq(feed(t, "a"), "nothing")
	-- Another locale has its own, and one compose.dir lacks has the default.
	eq(select(2, feed(assert(load({}, {}, "pt_BR.UTF-8")), "dead_acute", "c")), "ç")
	eq(select(2, feed(assert(load({}, {}, "xx_YY.UTF-8")), "dead_acute", "c")), "ć")
end

function T.the_persons_compose_file_comes_first()
	local files = {
		["/c/XCompose"] = 'include "%L"\n<Multi_key> <a> <a> : "mine"\ninclude "%H/more"\n',
		["/h/more"] = '<Multi_key> <b> <b> : "more"\n', ["/h/.XCompose"] = '<Multi_key> <a> <a> : "other"\n',
	}
	local t = assert(load(files, { HOME = "/h", XDG_CONFIG_HOME = "/c" }, "en_US.UTF-8"))
	eq(select(2, feed(t, "Multi_key", "a", "a")), "mine") eq(select(2, feed(t, "Multi_key", "b", "b")), "more")
	eq(select(2, feed(t, "Multi_key", "o", "c")), "©")
	t = assert(load(files, { HOME = "/h" }, "en_US.UTF-8"))
	eq(select(2, feed(t, "Multi_key", "a", "a")), "other")
	-- The system's directory before the copy.
	files["/usr/share/X11/locale/compose.dir"] = "en_US.UTF-8/Compose: en_US.UTF-8\n"
	files["/usr/share/X11/locale/en_US.UTF-8/Compose"] = '<Multi_key> <o> <c> : "system"\n'
	eq(select(2, feed(assert(load(files, {}, "en_US.UTF-8")), "Multi_key", "o", "c")), "system")
end

function T.dead_keys_without_a_table()
	eq(select(2, feed(nil, "dead_acute", "e")), "é")
	eq(select(2, feed(nil, "dead_acute", "dead_circumflex", "a")), "ấ")
	eq(select(2, feed(nil, "dead_acute", "space")), "´")
end

function T.where_ibus_is()
	local file = "IBUS_ADDRESS=unix:path=/run/ibus,guid=1\nIBUS_DAEMON_PID=77\n"
	local files = { ["/etc/machine-id"] = "abc\n", ["/h/.config/ibus/bus/abc-unix-wayland-1"] = file }
	local vars = { HOME = "/h", WAYLAND_DISPLAY = "wayland-1" }
	local function find(running)
		return ibus_address(function(name) return vars[name] end, function(p) return files[p] end,
			function(pid) return running and pid == 77 end)
	end
	eq(find(true), "unix:path=/run/ibus,guid=1") eq(find(false), nil)
	vars.IBUS_ADDRESS = "unix:path=/other"
	eq(find(false), "unix:path=/other")
end

function T.a_bus_that_refuses_or_is_silent()
	local now, answer = 0, nil
	local closed = 0
	local bus = dbus({ uid = 1000, memory = support.memory, watch = function() end, now_ms = function() return now end,
		connect = function(path, abstract)
			if path == "/none" then return nil, "no such socket" end
			eq(abstract, path == "name")
			return { fd = -1, send = function() return true end, close = function() closed = closed + 1 end,
				recv = function(_, timeout)
					now = now + timeout
					return answer
				end }
		end })
	answer = "REJECTED EXTERNAL\r\n"
	local conn, why = bus.connect("unix:path=/none;unix:abstract=name", 100)
	eq(conn, nil) assert(why:find("no such socket", 1, true) and why:find("REJECTED", 1, true), why)
	answer = ""
	conn, why = bus.connect("unix:path=/a%2fb", 100)
	eq(conn, nil) eq(why, "no answer to authentication") eq(closed, 2)
	eq(bus.connect("tcp:host=x", 100), nil)
end

-- A bus connection of input.dbus' shape whose calls answer(member, args)
-- answers, or nothing does while it returns nil.
local function fake_bus(answer)
	local bus = { calls = {}, signals = {} }
	function bus:call(_, _, _, member, _, args, on_reply)
		self.calls[#self.calls + 1] = { member = member, args = args, reply = on_reply }
		local body = answer(member, args)
		if on_reply and body then on_reply(body) end
	end
	function bus:last(member)
		for i = #self.calls, 1, -1 do
			if self.calls[i].member == member then return self.calls[i] end
		end
	end
	function bus:subscribe(match, fn)
		self.signals[match.member] = fn
		return match
	end
	function bus:unsubscribe(match) self.signals[match.member] = nil end
	function bus:watch(handler) self.handler = handler end
	function bus.pump() end
	function bus:close() self.dead = "closed" end
	return bus
end

local STATE = { text = "né", cursor = 3, anchor = 3, rect = { x = 1.5, y = 2, w = 1, h = 20, scale = 1.5 } }

local function open(session, ibus)
	local got = { events = {}, forwarded = {}, now = 0 }
	local im = input_method.new({ program = "org.example.Test", now_ms = function() return got.now end,
		session_bus = function() return session end, ibus = function() return ibus end },
		{ on_ime = function(e) table.insert(got.events, e) end, on_forward = function(...) table.insert(got.forwarded, { ... }) end })
	im:focus(true)
	im:set_state(STATE)
	return im, got
end

function T.fcitx()
	local bus = fake_bus(function(member)
		if member == "GetNameOwner" then return { ok = true, body = { ":1.5" } } end
		if member == "CreateInputContext" then return { ok = true, body = { "/ic" } } end
	end)
	local im, got = open(bus)
	eq(bus:last("CreateInputContext").args[1][1][2], "org.example.Test")
	local surrounding = bus:last("SetSurroundingText").args
	eq(surrounding[1], "né") eq(surrounding[2], 2, "in code points")
	eq(bus:last("SetCursorRectV2").args[1], 1) eq(bus:last("SetCursorRectV2").args[5], 1.5)
	-- What comes together makes one event.
	bus.signals.CommitString({ "日" })
	bus.signals.UpdateFormattedPreedit({ { { "本", 16 }, { "x", 8 } }, 3 })
	eq(#got.events, 0) bus.handler()
	eq(#got.events, 1)
	local e = got.events[1]
	eq(e.commit, "日") eq(e.preedit.text, "本x") eq(e.preedit.cursor_begin, 3)
	eq(e.preedit.segments[1].style, "highlight") eq(e.preedit.segments[1].finish, 3)
	bus.signals.DeleteSurroundingText({ -1, 1 }) bus.handler()
	eq(got.events[2].delete.before, 2, "in bytes") eq(got.events[2].delete.after, 0)
	-- Keys wait for the answer, in order.
	local typed = {}
	im:key({ keysym = 0x61, keycode = 38, state = 0 }, function() typed[#typed + 1] = "a" end)
	im:key({ keysym = 0x62, keycode = 56, state = 0 }, function() typed[#typed + 1] = "b" end)
	bus.calls[#bus.calls].reply({ ok = true, body = { false } })
	eq(#typed, 0) bus.calls[#bus.calls - 1].reply({ ok = true, body = { true } })
	eq(table.concat(typed), "b", "a was handled")
	-- An input method that hangs doesn't take the typing with it.
	im:key({ keysym = 0x63, keycode = 54, state = 0 }, function() typed[#typed + 1] = "c" end)
	got.now = im:deadline()
	im:tick(got.now)
	eq(table.concat(typed), "bc")
end

function T.ibus()
	local bus = fake_bus(function(member)
		if member == "CreateInputContext" then return { ok = true, body = { "/ic" } } end
		if member == "GetNameOwner" then return { ok = true, body = { ":1.1" } } end
	end)
	local _, got = open(nil, bus)
	eq(bus:last("CreateInputContext").args[1], "org.example.Test")
	bus.signals.CommitText({ { "(sa{sv}sv)", { "IBusText", {}, "é", { "s", "" } } } })
	bus.handler()
	eq(got.events[1].commit, "é")
	assert(bus:last("SetCursorLocationRelative"))
	bus.signals.ForwardKeyEvent({ 0x61, 30, 2 ^ 30 + 4 })
	eq(got.forwarded[1][1], 0x61) eq(got.forwarded[1][2], 4) eq(got.forwarded[1][3], true)
end

return T
