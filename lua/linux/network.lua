-- What leads out of this program, for the modules of net. Whoever has this can reach everything, so it's for the part of a program that decides who
-- may reach what; the others get a Reach, or a Connection made with one.
--
--   network(opts) -> { to, secure, program, tools }; opts: { c, memory, socket, now_ms, now_unix_seconds, read_file, random, decoder, tls }: as linux.system has
--     them; tls: c.tls, or nil if the program was started without it
--   to(host, port, is_allowed) -> a Reach (net.streams): what is said can be read on the way
--   secure(host, port, is_allowed) -> a Reach inside TLS, with the certificates that this system trusts; or nil and why there can't be one
--   program(path, arguments, environment) -> a Reach, as linux.stdio_stream has it
--   tools: what the connect functions of net.* take as their first
--   trust() -> a Trust (net.tls), for those that begin in the open and go on inside TLS (net.smtp), or nil and why
local c_tls = require("c.tls")
local dialing = require("linux.tcp_client")
local libc = require("c.libc")
local memories = require("bind.memory")
local results = require("results")
local net_http = require("net.http")
local networks = require("net.network")
local routes = require("net.routes")
local sockets = require("linux.sockets")
local speaking = require("linux.stdio_stream")
local tls = require("net.tls")

-- Debian and its kin, Arch, NixOS, Alpine; Fedora and its kin; openSUSE.
local CERTIFICATES = { "/etc/ssl/certs/ca-certificates.crt", "/etc/pki/tls/certs/ca-bundle.crt", "/etc/ssl/ca-bundle.pem", "/etc/ssl/cert.pem" }

--: Options = { c = libc.Library, memory = memories.Memory, socket = sockets.SocketEventLoop, now_ms = Function({}, { Number }), now_unix_seconds = Function({}, { Number }), read_file = Function({ String }, { Optional(String) }), random_bytes = Function({ Number }, { String }), decoder = Function({}, { net_http.ContentDecoder }), tls = Optional(c_tls.Library) }

--: local Tools = networks.NetworkClientDependencies
--: extends(Tools, routes.HttpServiceDependencies)
--: extends(Tools, results.EventLoop)

return function(opts)
	--: is(opts, Options)
	local tools = { now_ms = opts.now_ms, now_unix_seconds = opts.now_unix_seconds, schedule = opts.socket.schedule, decoder = opts.decoder, random_bytes = opts.random_bytes }
	--: is(tools, Tools)
	local to = dialing({ c = opts.c, memory = opts.memory, socket = opts.socket, now_ms = opts.now_ms, read_file = opts.read_file, random_bytes = opts.random_bytes })
	local trusted = nil
	--: is(trusted, Optional(tls.TrustStore))
	local function trust()
		--: returns(Optional(tls.TrustStore), Optional(String))
		local library = opts.tls
		if not library then return nil, "this app was started without TLS" end
		if trusted then return trusted, nil end
		for _, path in ipairs(CERTIFICATES) do
			local pem = opts.read_file(path)
			if pem then trusted = tls.trust_store_from_pem(library, opts.memory, pem) end
			if trusted then return trusted, nil end
		end
		return nil, "this system has no trusted root certificates"
	end
	local network = { create_tcp_connector = to, load_trust_store = trust, dependencies = tools, create_program_connector = speaking.create_program_connector_factory({ c = opts.c, memory = opts.memory, socket = opts.socket, now_ms = opts.now_ms }),
		create_tls_connector = function(host, port, is_allowed)
			--: is(host, String)
			--: is(port, Number)
			--: is(is_allowed, Optional(Function({ String }, { Boolean })))
			local own, why = trust()
			if not own then return nil, why end
			return tls.create_tls_connector(tools, own, to(host, port, is_allowed), host), nil
		end } --: is(network, networks.Network)
	return network
end
