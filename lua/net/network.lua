-- Everything outside of this computer and its programs.
--
--   Network:
--     to(host, port, is_allowed) -> the way there. is_allowed(address): whether an address that the host's name leads to may be asked, or nil: all of them
--     secure(host, port, is_allowed): the same with TLS, or nil and why. trust() -> what certificates are checked with, or nil and why there is nothing
--     program(path, arguments, environment) -> the way to a program that is started for it, such as `ssh`, through its input and output
local http = require("net.http")
local streams = require("net.streams")
local tls = require("net.tls")
local visiting = require("net.fetch_url")

--: NetworkClientDependencies = { now_ms = Function({}, { Number }), now_unix_seconds = Function({}, { Number }), schedule = Function({ Function({}, {}), Optional(Number) }, {}), decoder = Function({}, { http.Decoder }), random_bytes = Function({ Number }, { String }) }
--: extends(NetworkClientDependencies, visiting.UrlFetcherDependencies)
--: Network = {
--:   create_tcp_connector = Function({ String, Number, Optional(Function({ String }, { Boolean })) }, { streams.Connector }),
--:   secure = Function({ String, Number, Optional(Function({ String }, { Boolean })) }, { Optional(streams.Connector), Optional(String) }),
--:   load_trust_store = Function({}, { Optional(tls.Trust), Optional(String) }),
--:   program = Function({ String, List(String), List(String) }, { streams.Connector }),
--:   dependencies = NetworkClientDependencies,
--: }

return {}
