-- What leads out of this program, for the modules of net, as linux.network has it. Whoever has this can reach everything, so it's for the part of a program that decides who
-- may reach what.
--
--   network(opts) -> { to, secure, trust, tools, program, listen }; opts: as windows.system has them; tls: c.tls, or nil if the program was started without it
--     listen(port, on_connection) -> a Listener, or nil and why, as linux.listeners: from this computer only
-- Names are looked up by Windows, so all that it knows are found, also those of this network.
local c_tls = require("c.tls")
local memories = require("bind.memory")
local net_http = require("net.http")
local routes = require("net.routes")
local starting = require("windows.starting")
local streams = require("net.streams")
local streams_of = require("windows.streams")
local texts = require("windows.texts")
local tls = require("net.tls")
local turns_of = require("windows.turns")
local web = require("web.server")
local win = require("c.win")

-- When it's given up (ms), and what is kept of what a program writes to its standard error (bytes).
local GIVE_UP_MS, LEAVE_MS, LOOK_MS, MOST_SAID = 30000, 2000, 10, 4096

--: Options = { c = win.Library, memory = memories.Memory, turns = turns_of.M, now_ms = Function({}, { Number }), unix_time = Function({}, { Number }), certificates = Function({}, { Optional(String) }), random = Function({ Number }, { String }), decoder = Function({}, { net_http.Decoder }), tls = Optional(c_tls.Library), log = Function({ String }, {}) }
--: Tools = { now_ms = Function({}, { Number }), unix_time = Function({}, { Number }), wake = Function({ Function({}, {}), Optional(Number) }, {}), decoder = Function({}, { net_http.Decoder }), random = Function({ Number }, { String }) }
--: extends(streams_of.Stream, web.Connection)
--: extends(Tools, routes.Tools)
--: extends(Tools, tls.Tools)

return function(opts)
	--: is(opts, Options)
	local c, turns = opts.c, opts.turns
	local stream, why_of = streams_of(c, opts.memory, turns), texts(c, opts.memory).why
	local start = starting(c, opts.memory, turns).program
	local tools = { now_ms = opts.now_ms, unix_time = opts.unix_time, wake = turns.wake, decoder = opts.decoder, random = opts.random }
	--: is(tools, Tools)

	local function open(host, port, done)
		--: is(host, String); is(port, Number); is(done, streams.Opened)
		local own, code = nil, nil
		--: is(own, Optional(win.win_stream)); is(code, Optional(Number))
		local is_over, stop = false, function() end
		local function give_up() end
		local function finish(why)
			--: is(why, Optional(String))
			if is_over then return end
			is_over = true
			stop()
			turns.wake(give_up, nil)
			local this = own
			if why == nil and this then return done(stream(this)) end
			if this then c.win_stream_close(this) end
			done(nil, why)
		end
		function give_up() finish("nothing answered within " .. GIVE_UP_MS / 1000 .. " s") end
		-- From the next turn on, so that done never runs before this has returned.
		local function begin()
			if host:find("%z") then return finish("that is no name of a host") end
			own, code = c.win_connect(host, port)
			local this = own
			if not this then return finish(why_of(code)) end
			turns.wake(give_up, opts.now_ms() + GIVE_UP_MS)
			stop = turns.watch(function() return c.win_is_connected(this) ~= 0 end, function()
				local _, reason = c.win_is_connected(this)
				finish(reason and why_of(reason) or nil)
			end)
		end
		turns.wake(begin, opts.now_ms())
		return function()
			done = function() end
			turns.wake(begin, nil)
			finish("it was stopped")
		end
	end
	--: is_function(open, { String, Number, streams.Opened }, { Function({}, {}) })
	local function to(host, port)
		--: is(host, String); is(port, Number)
		assert(port > 0 and port <= 65535 and port % 1 == 0, "a port is a whole number up to 65535")
		return { name = host .. ":" .. port, open = function(done) return open(host, port, done) end }
	end
	--: is_function(to, { String, Number }, { streams.Reach })

	local trusted = nil
	--: is(trusted, Optional(tls.Trust))
	local function trust()
		local library = opts.tls
		if not library then return nil, "this program was started without TLS" end
		if trusted then return trusted, nil end
		local pem = opts.certificates()
		if pem and pem ~= "" then trusted = tls.trust(library, opts.memory, pem) end
		if trusted then return trusted, nil end
		return nil, "this system has no certificates to trust"
	end
	--: is_function(trust, {}, { Optional(tls.Trust), Optional(String) })

	local Program = {}
	Program.__index = Program
	function Program:read(max)
		--: is(max, Number)
		local data, why = self.program.from:read(max)
		-- Its last words say more than that it ended.
		if not data and why == "closed" then
			local words = (self.said .. (self.program.said:read(MOST_SAID) or "")):match("([^\r\n]*[^%s][^\r\n]*)%s*$")
			if words then why = "it ended: " .. words end
		end
		return data, why
	end
	function Program:write(data)
		--: is(data, String)
		return self.program.to:write(data)
	end
	function Program:watch(handler, mode)
		--: is(handler, Optional(Function({}, {}))); is(mode, Optional(String))
		self.program.from:watch(mode ~= "write" and handler or nil, "read")
		self.program.to:watch((mode == "write" or mode == "both") and handler or nil, "write")
	end
	function Program:close()
		if not self.is_open then return end
		self.is_open = false
		local program, leave_at = self.program, opts.now_ms() + LEAVE_MS
		program.from:close()
		program.to:close()
		local function look()
			if c.win_program_result(program.own) < 0 and opts.now_ms() < leave_at then return turns.wake(look, opts.now_ms() + LOOK_MS) end
			program.close()
		end
		look()
	end
	--: extends(Program, streams.Stream)
	local function program(path, arguments, environment)
		--: is(path, String); is(arguments, List(String)); is(environment, List(String))
		return { name = path, open = function(done)
			--: is(done, streams.Opened)
			local is_wanted = true
			turns.wake(function()
				if not is_wanted then return end
				local made, why = start({ path = path, words = arguments, directory = path:match("^(.*)/[^/]*$") or path, environment = environment, container = nil, most_bytes = nil, pipes = c.WIN_USUAL_PIPES })
				if not made then return done(nil, why) end
				local own = setmetatable({ program = made, said = "", is_open = true }, Program)
				-- Always read, as the program would stand still once nothing more fits.
				made.said:watch(function()
					local text = made.said:read(MOST_SAID)
					if not text then return made.said:close() end
					own.said = (own.said .. text):sub(-MOST_SAID)
				end)
				done(own)
			end, opts.now_ms())
			return function() is_wanted = false end
		end }
	end
	--: is_function(program, { String, List(String), List(String) }, { streams.Reach })

	local Listener = {}
	Listener.__index = Listener
	function Listener:close()
		local own = self.own
		self.own = nil
		self.stop()
		if own then c.win_listener_close(own) end
	end
	local function listen(port, on_connection, place)
		--: is(place, Optional(String))
		--: is(port, Number); is(on_connection, Function({ web.Connection }, {}))
		assert(port >= 0 and port <= 65535 and port % 1 == 0, "a port is a whole number up to 65535")
		if place and place ~= "localhost" then return nil, "On Windows, only programs on this computer can connect so far." end
		local own, code = c.win_listen(port)
		if not own then return nil, "cannot take connections: " .. why_of(code) end
		local came = nil
		--: is(came, Optional(win.win_stream))
		local self = setmetatable({ own = own, port = c.win_listener_port(own), stop = function() end }, Listener)
		--: is(self.own, Optional(win.win_listener))
		self.stop = turns.watch(function()
			if not came then came = (c.win_accept(own)) end
			return came ~= nil
		end, function()
			local new = came
			came = nil
			if not new then return end
			local one = stream(new)
			local ok, trouble = attempt(function()
				on_connection(one)
				return true
			end)
			if not ok then
				one:close()
				opts.log(trouble or "")
			end
		end)
		return self, nil
	end
	--: extends(Listener, web.Listener)
	--: is_function(listen, { Number, Function({ web.Connection }, {}), Optional(String) }, { Optional(web.Listener), Optional(String) })

	return { to = to, trust = trust, tools = tools, program = program, listen = listen, secure = function(host, port)
		--: is(host, String); is(port, Number)
		local own, why = trust()
		if not own then return nil, why end
		return tls.over(tools, own, to(host, port), host), nil
	end }
end
