-- What derive.lua decides about a library: data only, so it can be printed and compared. wrappers.lua writes it as Lua.
--
-- plan.param(how, label), plan.result(how, from), plan.field(name, how) -> a new one that says nothing yet
--
--: Size = { of = Number, scale = Number }
--: Place = { of = Number, path = String, kind = String }
--   A value that C gets: the parameter `of`, or, with a path, that place in the struct that it leads to. kind: of an id, or ""
--: Ask = { how = String, call = String, through = String, type = String, place = Place, other = Place, value = Number, high = Number,
--:     fields = List(String), values = List(Number), message = String, is_not = Optional(Boolean) }
--   What has to be true before a call. `call` can also be an access of fields.lua. fields: numbers in the struct that is there, or its memories. message: for people
--   through: a function that is asked first, and `call` is asked about what that gives, or "". type: of the struct that
--     `call` takes as a value, or "". how:
--     "checked": `call` says yes for the place. "only": it gives one of `values`, or NULL if there are
--       none; with is_not, anything else. "holds": the same for a field that decides what is in a union, or NULL is on
--       the way. "below": the place is less than what it gives for `other`. "index": the same for a list in an object, or
--       NULL is on the way. "belongs": it gives the id `other`
--     "after": `call` was never called for the id. "finished": see is_unfinished_until in derive.lua
--     "another": the ids aren't the same. "most": the number isn't larger than `other`. "between": it's from `value` to
--       `high`. "truth": it's true if `value` is 1, and else false
--     "unit": the length of the vector of `fields` is 1, give or take `value`. "apart": the distance between two of them
--       is larger than `value`. "turn": the same for each of a memory and the next
--     "below_all": each number of a memory is less than the length of another one. "sum": the memories `fields` have
--       `value` to `high` elements in all
--: Piece = { type = String, offset = Number }
--   A number that C passes, and where in the struct its bytes are.
--: Param = { how = String, label = String, index = Number, type = String, lo = Number, hi = Number, masks = List(Number),
--:     part = String, part_of = Number, is_at = Boolean, required = Number, values = List(Number), sizes = List(Size), memory = String, least = Number, writes = Boolean,
--:     nullable = Boolean, kind = String, keep = String, keeper = Number, refers = Boolean, leads = Boolean,
--:     is_read = Boolean, callback = Optional(Callback), reads = List(String), wide = Boolean, is_new = Boolean,
--:     never = List(Number), pieces = List(Piece), threads = Number, origin = String, is_sealed = Boolean, is_on_stack = Boolean }
--   how: what the wrapper passes to C:
--     "number": a whole one from lo to hi. "float": from lo to hi, or any. "flags": bits, only whole ones of `masks`, with
--       all of `required`; if there are `values`, the rest without `masks` has to be one of these. "choice": one of
--       `values`. "boolean". "constant": lo. "null"
--     "length": for each of `sizes`, what the parameter `of` holds, times `scale`; all have to give the same number, from
--       lo to hi. "count": a place with that number, which C lowers to what it wrote
--     "string". "strings": a list of them, and NULL after the last. "memory": the address of a memory of the layout `memory`, with at least `least` elements
--     "place": for `least` numbers, handles or structs that C fills. "exchange": a place that has a number at first
--     "handle": of the kind `kind`. "callback"
--     "part": a field of the object that the parameter `part_of` has
--     "value": the first element of a memory of the layout `memory`. "id": of the kind `kind`. "bits": 64 of them, from two
--       Numbers. "handed": a whole Number in place of an address that C only hands back
--   part: an access of fields.lua: C gets this field of the object, or its place, and not the object, or "". is_at: C gets the address of the
--     object's address
--   never: numbers that "number" doesn't take, although they are between lo and hi
--   label: what messages call it. index: which argument in Lua, or 0 for none. type: the C type
--   writes: whether C may change what it leads to. is_read: whether C may read a struct, or a floating-point number, that it leads to
--   keep: "nothing"; "result" or "param": as long as the result, or the parameter `keeper`, lives; "release": the call
--     ends it. refers: what keeps it takes a reference of its own
--   pieces: in a callback, the numbers that a struct comes as. is_on_stack: after everything else. threads: above this number, the library starts threads, or -1
--   leads: whether C writes to where the descriptor leads
--   origin: only bytes that this function wrote, or "". is_sealed: C writes as many as it returns, and they can't be changed
--   reads: paths of memory inside of it that C only reads
--   In a callback, it's how C's argument becomes Lua's. is_new: the callback may use the object. wide: as in a Result
--: Result = { how = String, from = Number, type = String, memory = String, kind = String, nullable = Boolean,
--:     length = Number, times = Number, size_field = String, release = String, owners = List(Number), needs = List(Number),
--:     count = Number, is_new = Boolean, except = Number, wide = Boolean, is_own = Boolean, length_call = String, factor_call = String, less = Number,
--:     is_sealed = Boolean, freed = String }
--   freed: of a text that C made for us: the C function that ends it once it's copied, or ""
--   how: "number", "boolean", "done" (true, as failure is the only other), "string", "handle"; "copy": the elements,
--     copied; "window": where they are, as long as the owners live; "value": C returned the struct itself; "id"; "bits": 64 of
--     them, as two Numbers; "handed": a Number that C was given in place of an address
--   from: the index of the parameter whose place it is in, or 0 for C's result
--   length: the index of the parameter with the count, or 0: then `times` elements. length_call: the function that says the
--     count for that parameter, or "", or an access of fields.lua. factor_call: another access, or "". Then the count is the product of
--     both, with `less` taken off each. is_sealed: as in a Param. size_field: of a struct whose size is
--     in it. release: the C function that ends our reference to the object, or "" if there is none. owners: indexes of the
--     parameters that it lies in. needs: of those that it keeps. count: of values in a place. is_new: the call made it,
--     unless the parameter `except` has it, or 0.
--     wide: may exceed what a Number can hold. is_own: the object is a struct that we keep in our memory: the one that C
--     returned, or the one in the place
--: Failure = { how = String, value = Number, name = String }
--   how: "never", "value", "null", or "object": the one that the function `name` returns. "error": anything but 0, which is
--     then the reason. "below": less than `value`, which is likewise
--: Callback = { type = String, params = List(Param), answer = Number, result = Optional(Param), keeper = Number,
--:     is_through = Boolean, is_during = Boolean, has_threads = Boolean, unused = Number }
--   params: how C's arguments become Lua's. answer: C's result after an error. keeper: the parameter that keeps it.
--     is_through: C only calls it in calls that are given the keeper, or what is connected to that
--     is_during: only until this call returns, and nothing keeps it. has_threads: the library's own threads may call it.
--     unused: so many registers have nothing in them, and what is on the stack comes after them
--: Call = { name = String, symbol = String, c_name = String, params = List(Param), results = List(Result),
--:     failure = Failure, sets_errno = Boolean, arguments = Number, asks = List(Ask), remembers = Number,
--:     unfinished = Number, until_ = String, finisher = Number, access = String, is_set = Boolean }
--   access: of fields.lua, if it only reads or, with is_set, writes a field of an object, or "". symbol is its name then
--   remembers: the parameter whose id remembers that the function was called for it, or 0.
--   unfinished: the object that isn't finished before `until_` is called for the id `finisher`, or 0
--: Field = { name = String, path = String, how = String, offset = Number, lo = Number, hi = Number, wide = Boolean,
--:     can_set = Boolean, is_limited = Boolean, masks = List(Number), values = List(Number), never = List(Number), count = Number,
--:     memory = String, length_path = String, scale = Number, nullable = Boolean, kind = String, reads = Boolean,
--:     outer = String, outer_count = Number, outer_size = Number, float = Number, threads = Number, callback = Optional(Callback), is_copied = Boolean,
--:     is_fixed = Boolean, per = Number,
--:     factors = List(String), less = Number, nothing = String }
--   how: "number", "float", "flags", "choice", "boolean", "numbers" (an array of `count`), "bytes" (`count` of them, as a
--     String), "text" (as bytes, up to the first zero), "memory" (an address that Lua sets by giving memory), "handle" (a
--     number, likewise), "owner" (the address of a static object, which Lua reads as a handle), or "null": always NULL
--     "id", "bits" and "handed" are as in a Param. "string": the address of a text. "callback": of a function, for one call
--   float: how many bytes a floating-point number in it has, or 0
--   outer: the array of structs that it's in, which has outer_count of them of outer_size bytes, or "". is_copied: what C puts at the address is
--     copied when Lua gets the struct. is_fixed: only the library fills it.
--   per: so many elements count as one in the length. factors: the length is the product of these fields, each less `less`.
--   nothing: what is in the field of a handle if there is none
--   is_limited: C may not read every value that it can hold, so it's checked before each call
--: Layout = { name = String, c_name = String, size = Number, fields = List(Field), element = String, has_addresses = Boolean,
--:     constants = List(Constant), size_path = String, kind = String, release = String, unknown = String, starts = String,
--:     checks = List(Check), orders = List(Order) }
--   element: "struct", or "records": one struct, whose own size is in the field `size_path`, and handles after it. constants:
--     what its other fields have to be. unknown: why C can't be given one to read, or ""
--   starts: the function that gives what a new one has in it, or "". checks: what the library is asked before it reads one
--: Check = { call = String, type = String, path = String, outer = String, outer_count = Number }
--   path: of the struct in it that is asked about, or "" for the whole. type: what `call` takes, or "" for an address
--: Order = { low = String, high = String }
--   Paths of two numbers, the first of which can't be larger
--: Constant = { path = String, value = Number, offset = Number }
--: Kind = { name = String, is_number = Boolean }
--: Id = { name = String, type = String, struct = String, size = Number, check = String }
--   A struct that names something. type: what C passes it as; struct: its own type; check: the function that knows whether it's
--     still there
--: Library = { declarations = List(String), layouts = Map(String, Layout), calls = Map(String, Call),
--:     kinds = Map(String, Kind), releases = Map(String, String), empties = Map(String, String), ids = Map(String, Id) }
--   declarations: C, with "@" before each name of ours. releases: the C names of the functions that end something, by their
--     own. empties: likewise, of the functions that give the object that stands for a failure
local plan = {}

function plan.param(how, label)
	--: is(how, String); is(label, String)
	return { how = how, label = label, index = 0, type = "", lo = 0, hi = 0, masks = {}, required = 0, values = {}, never = {}, sizes = {}, part = "", part_of = 0, is_at = false,
		memory = "", least = 0, writes = false, nullable = false, kind = "", keep = "nothing", keeper = 0, refers = false,
		leads = false, is_read = false, reads = {}, wide = false, is_new = false, pieces = {}, threads = -1, origin = "", is_sealed = false,
		is_on_stack = false }
end
--: is_function(plan.param, { String, String }, { Param })

function plan.result(how, from)
	--: is(how, String); is(from, Number)
	return { how = how, from = from, type = "", memory = "", kind = "", nullable = false, length = 0, times = 1,
		size_field = "", release = "", owners = {}, needs = {}, count = 1, is_new = false, except = 0, wide = false, is_own = false,
		length_call = "", factor_call = "", less = 0, is_sealed = false, freed = "" }
end
--: is_function(plan.result, { String, Number }, { Result })

function plan.field(name, how)
	--: is(name, String); is(how, String)
	return { name = name, path = name, how = how, offset = 0, lo = 0, hi = 0, wide = false, can_set = false, is_limited = false,
		masks = {}, values = {}, never = {}, count = 1, memory = "", length_path = "", scale = 1, nullable = false, kind = "",
		reads = false, outer = "", outer_count = 0, outer_size = 0, float = 0, threads = -1, is_copied = false, is_fixed = false, per = 1, factors = {}, less = 0, nothing = "nil" }
end
--: is_function(plan.field, { String, String }, { Field })

return plan
