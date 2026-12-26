-- What leads out of this program, for the modules of net. Whoever has this can reach everything, so it's for the part of a program that decides who
-- may reach what; the others get a Reach, or a Connection made with one.
--
--   network(opts) -> { to, secure, program, tools }; opts: { c, memory, socket, now_ms, unix_time, read_file, random, decoder, tls }: as linux.system has
--     them; tls: c.tls, or nil if the program was started without it
--   to(host, port, is_allowed) -> a Reach (net.streams): what is said can be read on the way
--   secure(host, port, is_allowed) -> a Reach inside TLS, with the certificates that this system trusts; or nil and why there can't be one
--   program(path, arguments, environment) -> a Reach, as linux.speaking has it
--   tools: what the connect functions of net.* take as their first
--   trust() -> a Trust (net.tls), for those that begin in the open and go on inside TLS (net.smtp), or nil and why
local c_tls = require("c.tls")
local dialing = require("linux.dialing")
local libc = require("c.libc")
local memories = require("bind.memory")
local net_http = require("net.http")
local routes = require("net.routes")
local sockets = require("linux.sockets")
local speaking = require("linux.speaking")
local tls = require("net.tls")

-- Debian and its kin, Arch, NixOS, Alpine; Fedora and its kin; openSUSE.
local CERTIFICATES = { "/etc/ssl/certs/ca-certificates.crt", "/etc/pki/tls/certs/ca-bundle.crt", "/etc/ssl/ca-bundle.pem", "/etc/ssl/cert.pem" }

--: Options = { c = libc.Library, memory = memories.Memory, socket = sockets.M, now_ms = Function({}, { Number }), unix_time = Function({}, { Number }), read_file = Function({ String }, { Optional(String) }), random = Function({ Number }, { String }), decoder = Function({}, { net_http.Decoder }), tls = Optional(c_tls.Library) }

--: Tools = { now_ms = Function({}, { Number }), unix_time = Function({}, { Number }), wake = Function({ Function({}, {}), Optional(Number) }, {}), decoder = Function({}, { net_http.Decoder }), random = Function({ Number }, { String }) }
--: extends(Tools, routes.Tools)
--: extends(Tools, tls.Tools)

return function(opts)
	--: is(opts, Options)
	local tools = { now_ms = opts.now_ms, unix_time = opts.unix_time, wake = opts.socket.wake, decoder = opts.decoder, random = opts.random }
	--: is(tools, Tools)
	local to = dialing({ c = opts.c, memory = opts.memory, socket = opts.socket, now_ms = opts.now_ms, read_file = opts.read_file, random = opts.random })
	local trusted = nil
	--: is(trusted, Optional(tls.Trust))
	local function trust()
		local library = opts.tls
		if not library then return nil, "this program was started without TLS" end
		if trusted then return trusted, nil end
		for _, path in ipairs(CERTIFICATES) do
			local pem = opts.read_file(path)
			if pem then trusted = tls.trust(library, opts.memory, pem) end
			if trusted then return trusted, nil end
		end
		return nil, "this system has no certificates to trust"
	end
	--: is_function(trust, {}, { Optional(tls.Trust), Optional(String) })
	return { to = to, trust = trust, tools = tools, program = speaking({ c = opts.c, memory = opts.memory, socket = opts.socket, now_ms = opts.now_ms }),
		secure = function(host, port, is_allowed)
			--: is(host, String)
			--: is(port, Number)
			--: is(is_allowed, Optional(Function({ String }, { Boolean })))
			local own, why = trust()
			if not own then return nil, why end
			return tls.over(tools, own, to(host, port, is_allowed), host), nil
		end }
end
