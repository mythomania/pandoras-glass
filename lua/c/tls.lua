-- Made by lua/bind/from_headers/write_bindings.lua from the headers and claims of tls 1: the types of all that can be
-- called, and of its constants, for the type checker. Why another function can't be called says
--   bin/luajit lua/bind/from_headers/write_bindings.lua why tls <function>...
--
-- types(library) -> library, as a Library. library: what bind.all gives
local memory = require("bind.memory")

--: local View = memory.View
--: local Bytes = memory.Bytes
--: local Int16s = memory.Int16s
--: local UInt16s = memory.UInt16s
--: local Int32s = memory.Int32s
--: local UInt32s = memory.UInt32s
--: local Int64s = memory.Int64s
--: local UInt64s = memory.UInt64s
--: local Floats = memory.Floats
--: local Doubles = memory.Doubles
--: tls_session = { is_open = Method({}, { Boolean }) }
--: tls_trust = { is_open = Method({}, { Boolean }) }
--: New = {  }
--: Library = { tls_came = Function({ tls_session, View }, { Optional(Number), Optional(Number) }),
--: 	tls_close = Function({ tls_session }, {}),
--: 	tls_end = Function({ tls_session }, { Optional(Number), Optional(Number) }),
--: 	tls_forget = Function({ tls_trust }, {}),
--: 	tls_is_ready = Function({ tls_session }, { Number }),
--: 	tls_leaves = Function({ tls_session, Bytes }, { Number }),
--: 	tls_open = Function({ tls_trust, String }, { Optional(tls_session) }),
--: 	tls_read = Function({ tls_session, Bytes }, { Optional(Number), Optional(Number) }),
--: 	tls_trust_these = Function({ View }, { Optional(tls_trust) }),
--: 	tls_version = Function({}, { Optional(String) }),
--: 	tls_why = Function({ tls_session, Bytes }, { Number }),
--: 	tls_write = Function({ tls_session, View }, { Optional(Number), Optional(Number) }),
--: 	TLS_ENDED = Number,
--: 	new = New }

return function(library)
	--: is(library, Library)
	return library
end
