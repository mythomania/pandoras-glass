-- Network access for the modules in lua/net (net.network). Whoever has this can connect to any computer, so only the part of the program
-- that decides who may connect where gets it. Other parts get Connectors, or what was created with one.
local c_tls = require("c.tls")
local libc = require("c.libc")
local memories = require("bind.memory")
local net_http = require("net.http")
local net_network = require("net.network")
local results = require("results")
local routes = require("net.routes")
local socket_event_loops = require("linux.socket_event_loop")
local stdio_stream = require("linux.stdio_stream")
local tcp_client = require("linux.tcp_client")
local tls = require("net.tls")

-- Debian, Arch, NixOS and Alpine; Fedora; openSUSE; others.
local CERTIFICATE_PATHS = { "/etc/ssl/certs/ca-certificates.crt", "/etc/pki/tls/certs/ca-bundle.crt", "/etc/ssl/ca-bundle.pem", "/etc/ssl/cert.pem" }

-- tls_library: nil if the program was started without it. Then no TLS connector can be created.
--: NetworkDependencies = { c = libc.Library, memory = memories.Memory, socket_event_loop = socket_event_loops.SocketEventLoop, now_ms = Function({}, { Number }), now_unix_seconds = Function({}, { Number }), read_file = Function({ String }, { Optional(String) }), random_bytes = Function({ Number }, { String }), create_content_decoder = Function({}, { net_http.ContentDecoder }), tls_library = Optional(c_tls.Library) }
--: is_data_type(NetworkDependencies)

--: local NetworkClientDependencies = net_network.NetworkClientDependencies
--: extends(NetworkClientDependencies, routes.HttpServiceDependencies)
--: extends(NetworkClientDependencies, results.EventLoop)

local M = {}

function M.create_network(dependencies)
	--: is(dependencies, NetworkDependencies)
	--: returns(net_network.Network)
	local c, memory, socket_event_loop, now_ms = dependencies.c, dependencies.memory, dependencies.socket_event_loop, dependencies.now_ms
	local client_dependencies = { now_ms = now_ms, now_unix_seconds = dependencies.now_unix_seconds, schedule = socket_event_loop.schedule, decoder = dependencies.create_content_decoder, random_bytes = dependencies.random_bytes }
	--: is(client_dependencies, NetworkClientDependencies)
	local create_tcp_connector = tcp_client.create_tcp_client({ c = c, memory = memory, socket_event_loop = socket_event_loop, now_ms = now_ms, read_file = dependencies.read_file, random_bytes = dependencies.random_bytes })
	local loaded_trust_store = nil
	--: is(loaded_trust_store, Optional(tls.TrustStore))
	local function load_trust_store()
		--: returns(Optional(tls.TrustStore), Optional(String))
		local tls_library = dependencies.tls_library
		if not tls_library then return nil, "this app was started without TLS" end
		if loaded_trust_store then return loaded_trust_store, nil end
		for _, path in ipairs(CERTIFICATE_PATHS) do
			local pem = dependencies.read_file(path)
			if pem then loaded_trust_store = tls.trust_store_from_pem(tls_library, memory, pem) end
			if loaded_trust_store then return loaded_trust_store, nil end
		end
		return nil, "this system has no trusted root certificates"
	end
	return { create_tcp_connector = create_tcp_connector, load_trust_store = load_trust_store, dependencies = client_dependencies, create_program_connector = stdio_stream.create_program_connector_factory({ c = c, memory = memory, socket_event_loop = socket_event_loop, now_ms = now_ms }),
		create_tls_connector = function(host, port, is_allowed)
			--: is(host, String)
			--: is(port, Number)
			--: is(is_allowed, Optional(Function({ String }, { Boolean })))
			local trust_store, error_message = load_trust_store()
			if not trust_store then return nil, error_message end
			return tls.create_tls_connector(client_dependencies, trust_store, create_tcp_connector(host, port, is_allowed), host), nil
		end }
end

return M
