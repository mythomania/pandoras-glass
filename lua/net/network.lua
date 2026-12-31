-- Access to everything outside of this computer, implemented by linux.network and windows.network.
--
-- create_tcp_connector(host, port, is_allowed): is_allowed(address): Whether to connect to an address that the host name resolved to. Nil
-- allows all. windows.network can't check addresses yet, so it refuses every connection that comes with this function.
-- create_tls_connector: The same inside TLS. Returns nil and an error message if the app was started without TLS or the system has no
-- trusted root certificates.
-- load_trust_store: Returns the trusted root certificates, or nil and an error message for the same reasons.
-- create_program_connector(path, arguments, environment): Starts a program for each connection, such as `ssh`, and talks to it through its
-- standard input and output.
local http = require("net.http")
local streams = require("net.streams")
local tls = require("net.tls")
local visiting = require("net.url_fetcher")

--: NetworkClientDependencies = { now_ms = Function({}, { Number }), now_unix_seconds = Function({}, { Number }), schedule = Function({ Function({}, {}), Optional(Number) }, {}), decoder = Function({}, { http.ContentDecoder }), random_bytes = Function({ Number }, { String }) }
--: extends(NetworkClientDependencies, visiting.UrlFetcherDependencies)
--: Network = {
--:   create_tcp_connector = Function({ String, Number, Optional(Function({ String }, { Boolean })) }, { streams.Connector }),
--:   create_tls_connector = Function({ String, Number, Optional(Function({ String }, { Boolean })) }, { Optional(streams.Connector), Optional(String) }),
--:   load_trust_store = Function({}, { Optional(tls.TrustStore), Optional(String) }),
--:   create_program_connector = Function({ String, List(String), List(String) }, { streams.Connector }),
--:   dependencies = NetworkClientDependencies,
--: }

return {}
