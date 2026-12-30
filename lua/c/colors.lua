-- Made by lua/bind/from_headers/write_bindings.lua from the headers and claims of colors 2: the types of all that can be
-- called, and of its constants, for the type checker. Why another function can't be called says
--   bin/luajit lua/bind/from_headers/write_bindings.lua why colors <function>...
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
--: colors = { is_open = Method({}, { Boolean }) }
--: New = {  }
--: Library = { colors_edit = Function({ colors, Number, View }, { Optional(Number) }),
--: 	colors_find = Function({ colors, Number, Number, Bytes }, { Optional(Number) }),
--: 	colors_free = Function({ colors }, {}),
--: 	colors_language = Function({ colors, String, String, String }, { Optional(Number) }),
--: 	colors_missing = Function({ colors, Bytes }, { Optional(Number) }),
--: 	colors_names = Function({ colors, Number, Bytes }, { Number }),
--: 	colors_new = Function({}, { Optional(colors) }),
--: 	colors_query = Function({ colors, Number, Number, Number, View }, { Optional(Number), Optional(Number) }),
--: 	colors_read = Function({ colors }, { Optional(Number) }),
--: 	colors_shut = Function({ String }, { Optional(Number) }),
--: 	colors_text = Function({ colors, Number, View }, { Optional(Number) }),
--: 	colors_version = Function({}, { Optional(String) }),
--: 	COLORS_MISSING = Number,
--: 	new = New }

return function(library)
	--: is(library, Library)
	return library
end
