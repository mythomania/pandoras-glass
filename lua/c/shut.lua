-- Made by lua/bind/from_headers/write_bindings.lua from the headers and claims of shut 1: the types of all that can be
-- called, and of its constants, for the type checker. Why another function can't be called says
--   bin/luajit lua/bind/from_headers/write_bindings.lua why shut <function>...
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
--: New = {  }
--: Library = { shut_film_read = Function({ Number, Bytes }, { Optional(Number), Optional(Number) }),
--: 	shut_film_rewind = Function({}, { Optional(Number), Optional(Number) }),
--: 	shut_hear = Function({ Bytes }, { Optional(Number), Optional(Number) }),
--: 	shut_lock = Function({}, { Optional(Number), Optional(Number) }),
--: 	shut_now_ms = Function({}, { Number }),
--: 	shut_place = Function({ Number, View }, { Optional(Number), Optional(Number) }),
--: 	shut_say = Function({ View }, { Optional(Number), Optional(Number) }),
--: 	shut_version = Function({}, { Optional(String) }),
--: 	SHUT_ALL = Number,
--: 	SHUT_HAS_CHILDREN = Number,
--: 	SHUT_HAS_CODE = Number,
--: 	SHUT_HAS_NETWORK = Number,
--: 	SHUT_HAS_WINDOWS = Number,
--: 	SHUT_NO_CONTAINER = Number,
--: 	SHUT_NO_JOB = Number,
--: 	new = New }

return function(library)
	--: is(library, Library)
	return library
end
