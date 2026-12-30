-- Made by lua/bind/from_headers/write_bindings.lua from the headers and claims of write 1: the types of all that can be
-- called, and of its constants, for the type checker. Why another function can't be called says
--   bin/luajit lua/bind/from_headers/write_bindings.lua why write <function>...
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
--: Library = { write_begin = Function({ String, Number, Number, Number, Number, Number }, { Optional(Number), Optional(Number) }),
--: 	write_end = Function({}, { Optional(Number), Optional(Number) }),
--: 	write_exif = Function({ View }, { Optional(Number), Optional(Number) }),
--: 	write_frame = Function({ View, Number }, { Optional(Number), Optional(Number) }),
--: 	write_has = Function({ String }, { Number }),
--: 	write_profile = Function({ View }, { Optional(Number), Optional(Number) }),
--: 	write_take = Function({ Bytes }, { Optional(Number), Optional(Number) }),
--: 	write_version = Function({}, { Optional(String) }),
--: 	write_xmp = Function({ View }, { Optional(Number), Optional(Number) }),
--: 	WRITE_FAILED = Number,
--: 	WRITE_MEMORY = Number,
--: 	WRITE_ORDER = Number,
--: 	WRITE_SIZE = Number,
--: 	WRITE_UNKNOWN = Number,
--: 	new = New }

return function(library)
	--: is(library, Library)
	return library
end
