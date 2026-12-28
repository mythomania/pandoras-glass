-- Everything outside of this computer and its programs.
--
--   Network:
--     to(host, port, is_allowed) -> the way there. is_allowed(address): whether an address that the host's name leads to may be asked, or nil: all of them
--     secure(host, port, is_allowed): the same with TLS, or nil and why. trust() -> what certificates are checked with, or nil and why there is nothing
--     program(path, arguments, environment) -> the way to a program that is started for it, such as `ssh`, through its input and output
local http = require("net.http")
local streams = require("net.streams")
local tls = require("net.tls")
local visiting = require("net.visiting")

--: Tools = { now_ms = Function({}, { Number }), unix_time = Function({}, { Number }), wake = Function({ Function({}, {}), Optional(Number) }, {}), decoder = Function({}, { http.Decoder }), random = Function({ Number }, { String }) }
--: extends(Tools, visiting.Tools)
--: Network = {
--:   to = Function({ String, Number, Optional(Function({ String }, { Boolean })) }, { streams.Reach }),
--:   secure = Function({ String, Number, Optional(Function({ String }, { Boolean })) }, { Optional(streams.Reach), Optional(String) }),
--:   trust = Function({}, { Optional(tls.Trust), Optional(String) }),
--:   program = Function({ String, List(String), List(String) }, { streams.Reach }),
--:   tools = Tools,
--: }

return {}
