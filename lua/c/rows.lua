-- Made by tools/claims/keep.lua from the headers and claims of rows 4: the types of all that can be
-- called, and of its constants, for the type checker. Why another function can't be called says
--   bin/luajit tools/claims/keep.lua why rows <function>...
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
--: rows_db = { is_open = Method({}, { Boolean }) }
--: rows_query = { is_open = Method({}, { Boolean }) }
--: New = {  }
--: Library = { rows_ask = Function({ rows_query, View }, { Optional(Number), Optional(Number) }),
--: 	rows_close = Function({ rows_db }, {}),
--: 	rows_columns = Function({ rows_query }, { Number }),
--: 	rows_do = Function({ rows_db, String }, { Optional(Number), Optional(Number) }),
--: 	rows_end = Function({ rows_query }, {}),
--: 	rows_next = Function({ rows_query, Bytes }, { Optional(Number), Optional(Number) }),
--: 	rows_open = Function({ String }, { Optional(rows_db) }),
--: 	rows_open_to_read = Function({ String }, { Optional(rows_db) }),
--: 	rows_prepare = Function({ rows_db, String }, { Optional(rows_query) }),
--: 	rows_stop = Function({ rows_query }, {}),
--: 	rows_version = Function({}, { Optional(String) }),
--: 	rows_why = Function({ rows_db, Bytes }, { Number }),
--: 	ROWS_LARGER = Number,
--: 	new = New }

return function(library)
	--: is(library, Library)
	return library
end
