-- What derive.lua tells core.lua about a library: data only, so it can be printed, compared, and kept in a file.
--
-- plan.param(how, label), plan.result(how, from), plan.field(name, how) -> a new one that says nothing yet
--
--: Param = { how = String, label = String, index = Number, type = String, lo = Number, hi = Number, masks = List(Number),
--:     required = Number, values = List(Number), of = Number, scale = Number, memory = String, least = Number,
--:     writes = Boolean, may_change = Boolean, nullable = Boolean, kind = String, keep = String, keeper = Number,
--:     after = String, leads = Boolean, during = Boolean, callback = Optional(Callback), reads_inside = List(String), wide = Boolean, is_new = Boolean,
--:     also = List(Number) }
--   how: what the wrapper passes to C:
--     "number": a whole one from lo to hi. "float": from lo to hi, or any. "flags": bits, only whole ones of `masks`, with all of `required`;
--       if there are `values`, the rest without `masks` has to be one of these. "choice": one of `values`. "boolean"
--     "constant": lo. "null"
--     "length": what the memory `of` holds, times `scale`
--     "string". "memory": the address of a memory of the layout `memory`, with at least `least` elements
--     "place": of a number or handle that C fills. "count": a place with the length of the memory `of`, which C lowers.
--       "exchange": a place that has a number at first
--     "handle": of the kind `kind`. "callback"
--   label: what messages call it. index: which argument in Lua, or 0 for none. type: the C type. of, keeper: indexes of
--     parameters. writes: whether C writes into the memory
--   keep: "nothing"; "result" or "param": as long as the result, or the parameter `keeper`, lives; "forever"; "release":
--     the call ends it
--   after: the C function that has to have worked with this handle before, or ""
--   leads: whether C writes to the descriptor. during: whether a callback may use it while the call runs
--   reads_inside: paths of memory inside of it that C only reads. also: indexes of memories that need the same length
--   In a callback, it's how C's argument becomes Lua's. Then keep may be "arguments": such an object needs all that the
--     running call was given. wide, is_new: as in a Result
--: Result = { how = String, from = Number, type = String, memory = String, kind = String, nullable = Boolean,
--:     length = Number, times = Number, size_field = String, release = String, needs = List(Number), always = Number, count = Number,
--:     is_new = Boolean, wide = Boolean, is_static = Boolean, zero = Boolean, is_always = Boolean }
--   how: "number", "boolean", "done" (true, as failure is the only other), "string", "handle"; "copy": the elements,
--     copied; "window": where they are, as long as what it points into lives; "none"
--   from: the index of the parameter whose place it is in, or 0 for C's result
--   length: the index of the parameter with the count, or 0: then `times` elements. size_field: of a struct whose size is
--     in it. release: the function that ends it, or "". needs: indexes of the parameters that have to live as long:
--     the first `always` in any case, and the others unless C counts references to the result for us.
--     count: of handles in a place. is_new: for a descriptor, that writing to it is harmless. wide: may exceed what a
--     Number can hold. is_always: C fills the place also when it fails
--: Failure = { how = String, value = Number, name = String, reason = String }
--   how: "never", "value", "null", "address" (value), "object": the one that the function `name` returns, "below": less
--     than `value`, which then is the reason, or "asked": if the C function `name` gives anything but 0 for it
--   reason: the C function that makes the reason of a result, or ""
--: Callback = { type = String, params = List(Param), results = List(Result), answer = Number, result = Optional(Param),
--:     lasts = String, keeper = Number }
--   params: how C's arguments become Lua's; results. answer: C's result after an error. lasts: "call" or "param"
--: Call = { name = String, symbol = String, c_name = String, params = List(Param), results = List(Result),
--:     failure = Failure, sets_errno = Boolean, calls_back = Boolean, arguments = Number,
--:     readies = String }
--   readies: its C name, if some Param is `after` it, or ""
--: Field = { name = String, path = String, how = String, offset = Number, lo = Number, hi = Number, wide = Boolean,
--:     can_set = Boolean, masks = List(Number), values = List(Number), count = Number, memory = String,
--:     length_path = String, scale = Number, nullable = Boolean, kind = String, reads = Boolean, is_static = Boolean }
--   how: "number", "float", "boolean", "numbers" (an array of `count`), "bytes" (`count` of them, as a String), "text"
--     (as bytes, up to the first zero), "memory" (an address that Lua sets by giving memory), "handle" (likewise), or
--     "owner" (an address that Lua reads as a handle)
--: Layout = { name = String, c_name = String, size = Number, fields = List(Field), element = String, lo = Number,
--:     hi = Number, wide = Boolean, has_addresses = Boolean, constants = List(Constant), handle_size = Number,
--:     size_path = String, kind = String, unset = Optional(String) }
--   element: "whole" or "float" for numbers, "struct", or "records": one struct, whose own size is in the field
--     `size_path`, and handles after it. constants: what its other fields have to be. unset: a field that nothing is known
--     about and that C could take for an address
--: Constant = { path = String, value = Number }
--: Kind = { name = String, is_number = Boolean, release = String }
--: Library = { declarations = List(String), layouts = Map(String, Layout), calls = Map(String, Call),
--:     kinds = Map(String, Kind), empties = Map(String, String) }
--   declarations: C, with "@" before each name of ours. empties: the C names of the functions that give the object that
--     stands for a failure
local plan = {}

function plan.param(how, label)
	--: is(how, String); is(label, String)
	return { how = how, label = label, index = 0, type = "", lo = 0, hi = 0, masks = {}, required = 0, values = {}, of = 0,
		scale = 1, memory = "", least = 0, writes = false, may_change = false, nullable = false, kind = "", keep = "nothing",
		keeper = 0, after = "", leads = false, during = false, reads_inside = {}, wide = false, is_new = false, also = {} }
end

function plan.result(how, from)
	--: is(how, String); is(from, Number)
	return { how = how, from = from, type = "", memory = "", kind = "", nullable = false, length = 0, times = 1,
		size_field = "", release = "", needs = {}, always = 0, count = 1, is_new = false, wide = false, is_static = false, zero = false,
		is_always = false }
end

function plan.field(name, how)
	--: is(name, String); is(how, String)
	return { name = name, path = name, how = how, offset = 0, lo = 0, hi = 0, wide = false, can_set = false, masks = {},
		values = {}, count = 1, memory = "", length_path = "", scale = 1, nullable = false, kind = "", reads = false,
		is_static = false }
end

return plan
