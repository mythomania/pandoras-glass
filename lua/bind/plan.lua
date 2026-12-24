-- What derive.lua decides about a library: data only, so it can be printed and compared. wrappers.lua writes it as Lua.
--
-- plan.param(how, label), plan.result(how, from), plan.field(name, how) -> a new one that says nothing yet
--
--: Size = { of = Number, scale = Number }
--: Param = { how = String, label = String, index = Number, type = String, lo = Number, hi = Number, masks = List(Number),
--:     required = Number, values = List(Number), sizes = List(Size), memory = String, least = Number, writes = Boolean,
--:     nullable = Boolean, kind = String, keep = String, keeper = Number, refers = Boolean, leads = Boolean,
--:     is_read = Boolean, callback = Optional(Callback), reads = List(String), wide = Boolean, is_new = Boolean }
--   how: what the wrapper passes to C:
--     "number": a whole one from lo to hi. "float": from lo to hi, or any. "flags": bits, only whole ones of `masks`, with
--       all of `required`; if there are `values`, the rest without `masks` has to be one of these. "choice": one of
--       `values`. "boolean". "constant": lo. "null"
--     "length": for each of `sizes`, what the parameter `of` holds, times `scale`; all have to give the same number, from
--       lo to hi. "count": a place with that number, which C lowers to what it wrote
--     "string". "memory": the address of a memory of the layout `memory`, with at least `least` elements
--     "place": for `least` numbers or handles that C fills. "exchange": a place that has a number at first
--     "handle": of the kind `kind`. "callback"
--   label: what messages call it. index: which argument in Lua, or 0 for none. type: the C type
--   writes: whether C may change what it leads to. is_read: whether C may read a struct that it leads to
--   keep: "nothing"; "result" or "param": as long as the result, or the parameter `keeper`, lives; "release": the call
--     ends it. refers: what keeps it takes a reference of its own
--   leads: whether C writes to where the descriptor leads
--   reads: paths of memory inside of it that C only reads
--   In a callback, it's how C's argument becomes Lua's. is_new: the callback may use the object. wide: as in a Result
--: Result = { how = String, from = Number, type = String, memory = String, kind = String, nullable = Boolean,
--:     length = Number, times = Number, size_field = String, release = String, owners = List(Number), needs = List(Number),
--:     count = Number, is_new = Boolean, except = Number, wide = Boolean }
--   how: "number", "boolean", "done" (true, as failure is the only other), "string", "handle"; "copy": the elements,
--     copied; "window": where they are, as long as the owners live
--   from: the index of the parameter whose place it is in, or 0 for C's result
--   length: the index of the parameter with the count, or 0: then `times` elements. size_field: of a struct whose size is
--     in it. release: the C function that ends our reference to the object, or "" if there is none. owners: indexes of the
--     parameters that it lies in. needs: of those that it keeps. count: of values in a place. is_new: the call made it,
--     unless the parameter `except` has it, or 0.
--     wide: may exceed what a Number can hold
--: Failure = { how = String, value = Number, name = String }
--   how: "never", "value", "null", or "object": the one that the function `name` returns
--: Callback = { type = String, params = List(Param), answer = Number, result = Optional(Param), keeper = Number,
--:     is_through = Boolean }
--   params: how C's arguments become Lua's. answer: C's result after an error. keeper: the parameter that keeps it.
--     is_through: C only calls it in calls that are given the keeper, or what is connected to that
--: Call = { name = String, symbol = String, c_name = String, params = List(Param), results = List(Result),
--:     failure = Failure, sets_errno = Boolean, arguments = Number }
--: Field = { name = String, path = String, how = String, offset = Number, lo = Number, hi = Number, wide = Boolean,
--:     can_set = Boolean, is_limited = Boolean, masks = List(Number), values = List(Number), count = Number,
--:     memory = String, length_path = String, scale = Number, nullable = Boolean, kind = String, reads = Boolean }
--   how: "number", "float", "flags", "choice", "boolean", "numbers" (an array of `count`), "bytes" (`count` of them, as a
--     String), "text" (as bytes, up to the first zero), "memory" (an address that Lua sets by giving memory), "handle" (a
--     number, likewise), "owner" (the address of a static object, which Lua reads as a handle), or "null": always NULL
--   is_limited: C may not read every value that it can hold, so it's checked before each call
--: Layout = { name = String, c_name = String, size = Number, fields = List(Field), element = String, has_addresses = Boolean,
--:     constants = List(Constant), size_path = String, kind = String, release = String, unknown = String }
--   element: "struct", or "records": one struct, whose own size is in the field `size_path`, and handles after it. constants:
--     what its other fields have to be. unknown: why C can't be given one to read, or ""
--: Constant = { path = String, value = Number, offset = Number }
--: Kind = { name = String, is_number = Boolean }
--: Library = { declarations = List(String), layouts = Map(String, Layout), calls = Map(String, Call),
--:     kinds = Map(String, Kind), releases = Map(String, String), empties = Map(String, String) }
--   declarations: C, with "@" before each name of ours. releases: the C names of the functions that end something, by their
--     own. empties: likewise, of the functions that give the object that stands for a failure
local plan = {}

function plan.param(how, label)
	--: is(how, String); is(label, String)
	return { how = how, label = label, index = 0, type = "", lo = 0, hi = 0, masks = {}, required = 0, values = {}, sizes = {},
		memory = "", least = 0, writes = false, nullable = false, kind = "", keep = "nothing", keeper = 0, refers = false,
		leads = false, is_read = false, reads = {}, wide = false, is_new = false }
end
--: is_function(plan.param, { String, String }, { Param })

function plan.result(how, from)
	--: is(how, String); is(from, Number)
	return { how = how, from = from, type = "", memory = "", kind = "", nullable = false, length = 0, times = 1,
		size_field = "", release = "", owners = {}, needs = {}, count = 1, is_new = false, except = 0, wide = false }
end
--: is_function(plan.result, { String, Number }, { Result })

function plan.field(name, how)
	--: is(name, String); is(how, String)
	return { name = name, path = name, how = how, offset = 0, lo = 0, hi = 0, wide = false, can_set = false, is_limited = false,
		masks = {}, values = {}, count = 1, memory = "", length_path = "", scale = 1, nullable = false, kind = "",
		reads = false }
end
--: is_function(plan.field, { String, String }, { Field })

return plan
