-- What leads out of this program, for the modules of net, as linux.network has it. Whoever has this can reach everything, so it's for the
-- part of a program that decides who may reach what.
--
--   network(opts) -> { to, secure, trust, tools, program, listen }; opts: as windows.system has them; tls: c.tls, or nil if the program was
--   started without it
--     listen(port, on_connection) -> a Listener, or nil and why, as linux.listeners: from this computer only
-- Names are looked up by Windows, so all that it knows are found, also those of this network.
local c_tls = require("c.tls")
local memories = require("bind.memory")
local results = require("results")
local net_http = require("net.http")
local networks = require("net.network")
local routes = require("net.routes")
local starting = require("windows.starting")
local streams = require("net.streams")
local streams_of = require("windows.streams")
local texts = require("windows.buffer_strings")
local tls = require("net.tls")
local turns_of = require("windows.event_loop")
local web = require("web.server")
local win = require("c.win")

-- When it's given up (ms), and what is kept of what a program writes to its standard error (bytes).
local GIVE_UP_MS, LEAVE_MS, LOOK_MS, MOST_SAID = 30000, 2000, 10, 4096
local ADDRESS_FILTER_UNSUPPORTED_MESSAGE = "on Windows, the app can't check yet whether this leads into the local network, so it doesn't connect"

--: Options = { c = win.Library, memory = memories.Memory, event_loop = turns_of.WindowsEventLoop, now_ms = Function({}, { Number }), now_unix_seconds = Function({}, { Number }), certificates = Function({}, { Optional(String) }), random_bytes = Function({ Number }, { String }), decoder = Function({}, { net_http.ContentDecoder }), tls = Optional(c_tls.Library), log = Function({ String }, {}) }
--: is_data_type(Options)
--: local Tools = networks.NetworkClientDependencies
--: extends(streams_of.Stream, web.Connection)
--: extends(Tools, routes.HttpServiceDependencies)
--: extends(Tools, results.EventLoop)

return function(opts)
	--: is(opts, Options)
	local c, turns = opts.c, opts.event_loop
	local stream, why_of = streams_of(c, opts.memory, turns), texts(c, opts.memory).error_message_from_code
	local start = starting(c, opts.memory, turns).start_process
	local tools = { now_ms = opts.now_ms, now_unix_seconds = opts.now_unix_seconds, schedule = turns.schedule, decoder = opts.decoder, random_bytes = opts.random_bytes }
	--: is(tools, Tools)

	local function open(host, port, done)
		--: is(host, String); is(port, Number); is(done, streams.StreamCallback)
		--: returns(Function({}, {}))
		local own, code = nil, nil
		--: is(own, Optional(win.win_stream)); is(code, Optional(Number))
		local is_over, stop = false, function() end
		local function give_up() end
		local function finish(why)
			--: is(why, Optional(String))
			if is_over then return end
			is_over = true
			stop()
			turns.schedule(give_up, nil)
			local this = own
			if why == nil and this then return done(stream(this)) end
			if this then c.win_stream_close(this) end
			done(nil, why)
		end
		function give_up() finish("no response within " .. GIVE_UP_MS / 1000 .. " s") end
		-- From the next turn on, so that done never runs before this has returned.
		local function begin()
			if host:find("%z") then return finish("invalid host name") end
			own, code = c.win_connect(host, port)
			local this = own
			if not this then return finish(why_of(code)) end
			turns.schedule(give_up, opts.now_ms() + GIVE_UP_MS)
			stop = turns.watch(function() return c.win_is_connected(this) ~= 0 end, function()
				local _, reason = c.win_is_connected(this)
				finish(reason and why_of(reason) or nil)
			end)
		end
		turns.schedule(begin, opts.now_ms())
		return function()
			done = function() end
			turns.schedule(begin, nil)
			finish("it was stopped")
		end
	end
	-- Connections with an address filter are refused. win_connect resolves the name and connects on a thread of its own, so the addresses
	-- never get here, and a lookup before it could give other addresses than its own.
	-- TODO: Give win.dll a function that resolves a name and one that connects to an address, and filter between them as linux.tcp_client
	-- does.
	local function to(host, port, is_allowed)
		--: is(host, String); is(port, Number); is(is_allowed, Optional(Function({ String }, { Boolean })))
		--: returns(streams.Connector)
		assert(port > 0 and port <= 65535 and port % 1 == 0, "a port is a whole number up to 65535")
		if is_allowed then
			return { name = host .. ":" .. port, open = function(done)
				--: is(done, streams.StreamCallback)
				local function refuse() done(nil, ADDRESS_FILTER_UNSUPPORTED_MESSAGE) end
				turns.schedule(refuse, opts.now_ms())
				return function() turns.schedule(refuse, nil) end
			end }
		end
		return { name = host .. ":" .. port, open = function(done) return open(host, port, done) end }
	end

	local trusted = nil
	--: is(trusted, Optional(tls.TrustStore))
	local function trust()
		--: returns(Optional(tls.TrustStore), Optional(String))
		local library = opts.tls
		if not library then return nil, "this app was started without TLS" end
		if trusted then return trusted, nil end
		local pem = opts.certificates()
		if pem and pem ~= "" then trusted = tls.trust_store_from_pem(library, opts.memory, pem) end
		if trusted then return trusted, nil end
		return nil, "this system has no trusted root certificates"
	end

	local Program = {}
	Program.__index = Program
	function Program:read(max)
		--: is(max, Number)
		local data, why = self.program.output:read(max)
		-- Its last words say more than that it ended.
		if not data and why == "closed" then
			local words = (self.said .. (self.program.stderr:read(MOST_SAID) or "")):match("([^\r\n]*[^%s][^\r\n]*)%s*$")
			if words then why = "it ended: " .. words end
		end
		return data, why
	end
	function Program:write(data)
		--: is(data, String)
		return self.program.input:write(data)
	end
	function Program:watch(handler, mode)
		--: is(handler, Optional(Function({}, {}))); is(mode, Optional(String))
		--: returns()
		self.program.output:watch(mode ~= "write" and handler or nil, "read")
		self.program.input:watch((mode == "write" or mode == "both") and handler or nil, "write")
	end
	function Program:close()
		if not self.is_open then return end
		self.is_open = false
		local program, leave_at = self.program, opts.now_ms() + LEAVE_MS
		program.output:close()
		program.input:close()
		local function look()
			if c.win_program_result(program.win_program) < 0 and opts.now_ms() < leave_at then return turns.schedule(look, opts.now_ms() + LOOK_MS) end
			program.close()
		end
		look()
	end
	--: extends(Program, streams.Stream)
	local function program(path, arguments, environment)
		--: is(path, String); is(arguments, List(String)); is(environment, List(String))
		--: returns(streams.Connector)
		return { name = path, open = function(done)
			--: is(done, streams.StreamCallback)
			local is_wanted = true
			turns.schedule(function()
				if not is_wanted then return end
				local made, why = start({ program_path = path, arguments = arguments, working_directory_path = path:match("^(.*)/[^/]*$") or path, environment = environment, container = nil, max_memory_bytes = nil, pipe_mode = c.WIN_USUAL_PIPES })
				if not made then return done(nil, why) end
				local own = setmetatable({ program = made, said = "", is_open = true }, Program)
				-- Always read, as the program would stand still once nothing more fits.
				made.stderr:watch(function()
					local text = made.stderr:read(MOST_SAID)
					if not text then return made.stderr:close() end
					own.said = (own.said .. text):sub(-MOST_SAID)
				end)
				done(own)
			end, opts.now_ms())
			return function() is_wanted = false end
		end }
	end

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
		--: returns(Optional(web.Listener), Optional(String))
		assert(port >= 0 and port <= 65535 and port % 1 == 0, "a port is a whole number up to 65535")
		if place and place ~= "localhost" then return nil, "On Windows, only apps on this computer can connect." end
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
			local ok, trouble = pcall(function()
				on_connection(one)
			end)
			if not ok then
				one:close()
				opts.log(trouble)
			end
		end)
		return self, nil
	end
	--: extends(Listener, web.Listener)

	local network = { create_tcp_connector = to, load_trust_store = trust, dependencies = tools, create_program_connector = program, create_tls_connector = function(host, port, is_allowed)
		--: is(host, String); is(port, Number); is(is_allowed, Optional(Function({ String }, { Boolean })))
		local own, why = trust()
		if not own then return nil, why end
		return tls.create_tls_connector(tools, own, to(host, port, is_allowed), host), nil
	end } --: is(network, networks.Network)
	return network, listen
end
