-- Reads typelibs: the descriptions that GObject Introspection makes of a library, and that are installed with it on every
-- system that has the library. They say what a header doesn't: who ends what, what may be NULL, which number is the length of
-- which array, how long a callback is called, and which functions can fail.
--
--   typelib.read(bytes) -> a Namespace, or nil and why not
--
-- The format: girepository/gitypelib-internal.h of GLib. The sizes of its parts are in the file, so parts that have
-- become longer since are read, too. What the file says can still be wrong: whoever wrote the notes in the library's comments
-- may have made a mistake.
--
--: Type = { tag = String, is_pointer = Boolean, name = String, of = List(Type), length = Number, count = Number, ends_with_zero = Boolean, array = String }
--   tag: "void", "boolean", "int8" to "uint64", "float", "double", "gtype", "utf8", "filename", "array", "interface", "glist",
--     "gslist", "ghash", "error" or "unichar". name: for "interface", as in "Gio.File". of: what is in an array, a list, or a
--     hash. length: which parameter has the length of an array, from 0, or -1. count: how many there always are, or -1.
--     array: "c", "array", "ptr_array" or "byte_array"
--: Parameter = { name = String, type = Type, is_in = Boolean, is_out = Boolean, is_place = Boolean, may_be_null = Boolean, is_optional = Boolean,
--:     gives = Boolean, gives_container = Boolean, scope = String, data = Number, destroy = Number, is_skipped = Boolean }
--   is_place: the caller has to have the memory for what comes out. gives: whoever gets it has to end it. scope: "", "call", "async",
--     "notified" or "forever". data, destroy: which parameters are a callback's data and what is called at its end, or -1
--: Function_ = { name = String, symbol = String, parameters = List(Parameter), result = Type, result_may_be_null = Boolean, result_is_given = Boolean,
--:     result_container_is_given = Boolean, takes_instance = Boolean, is_method = Boolean, is_constructor = Boolean, can_fail = Boolean, is_deprecated = Boolean }
--   takes_instance: the callee gets the instance's reference. For a signal, a callback and a virtual function, symbol is ""
--: Field = { name = String, type = Type, offset = Number, bits = Number, is_readable = Boolean, is_writable = Boolean }
--: Property = { name = String, type = Type, is_readable = Boolean, is_writable = Boolean, is_construct_only = Boolean, is_construct = Boolean, gives = Boolean }
--: Entry = { kind = String, name = String, is_deprecated = Boolean, gtype = String, init = String, size = Number, functions = List(Function_),
--:     fields = List(Field), properties = List(Property), signals = List(Function_), values = Map(String, Number), parent = String,
--:     interfaces = List(String), callback = Optional(Function_), value = Optional(String), type = Optional(Type), storage = String, domain = String, is_class_struct = Boolean,
--:     reference = String, unreference = String }
--   kind: "function", "callback", "struct", "boxed", "enum", "flags", "object", "interface", "constant" or "union". init: the function that gives its
--     GType, or "". value: the bytes of a constant. reference, unreference: for an object that is no GObject
--: Namespace = { name = String, version = String, libraries = List(String), needs = List(String), entries = Map(String, Entry), prefix = String }
--   needs: as in "GLib-2.0"
local typelib = {}

local TAGS = { [0] = "void", "boolean", "int8", "uint8", "int16", "uint16", "int32", "uint32", "int64", "uint64", "float", "double", "gtype",
	"utf8", "filename", "array", "interface", "glist", "gslist", "ghash", "error", "unichar" }
--: is(TAGS, Map(Number, String))
local KINDS = { "function", "callback", "struct", "boxed", "enum", "flags", "object", "interface", "constant", "", "union" }
--: is(KINDS, Map(Number, String))
local SCOPES = { [0] = "", "call", "async", "notified", "forever" }
--: is(SCOPES, Map(Number, String))
local ARRAYS = { [0] = "c", "array", "ptr_array", "byte_array" }
--: is(ARRAYS, Map(Number, String))
-- Where the header has the sizes of the parts, each with two bytes.
local SIZES_AT = 60
local SIZES = { "entry", "function", "callback", "signal", "vfunc", "arg", "property", "field", "value", "attribute", "constant", "error_domain",
	"signature", "enum", "struct", "object", "interface", "union" }

local Reader = {}
Reader.__index = Reader

function Reader:u8(at)
	--: is(at, Number)
	--: returns(Number)
	return self.bytes:byte(at + 1) or 0
end
function Reader:u16(at)
	--: is(at, Number)
	--: returns(Number)
	local low, high = self.bytes:byte(at + 1, at + 2)
	return (low or 0) + (high or 0) * 256
end
function Reader:u32(at)
	--: is(at, Number)
	--: returns(Number)
	return self:u16(at) + self:u16(at + 2) * 65536
end
function Reader:i32(at)
	--: is(at, Number)
	--: returns(Number)
	local value = self:u32(at)
	return value >= 2 ^ 31 and value - 2 ^ 32 or value
end
-- The text whose place is at `at`, or "" if there is none.
function Reader:text(at)
	--: is(at, Number)
	--: returns(String)
	local place = self:u32(at)
	return place > 0 and self.bytes:match("^[^%z]*", place + 1) or ""
end
-- Bits `from` to `from + count - 1` of a number.
local function bits(value, from, count)
	--: is(value, Number); is(from, Number); is(count, Number)
	--: returns(Number)
	return math.floor(value / 2 ^ from) % 2 ^ count
end
local function bit_of(value, at)
	return bits(value, at, 1) == 1
end

-- "Gio.File" of the entry with this number, from 1.
function Reader:entry_name(index)
	--: is(index, Number)
	--: returns(String)
	if index < 1 or index > self.count then return "" end
	local at = self.directory + (index - 1) * self:size("entry")
	if bit_of(self:u16(at + 2), 0) then return self.name .. "." .. self:text(at + 4) end
	return (self.bytes:match("^[^%z]*", self:u32(at + 8) + 1) or "") .. "." .. self:text(at + 4)
end

function Reader:size(part)
	--: is(part, String)
	--: returns(Number)
	return self.sizes[part] or 0
end

function Reader:type(at, depth)
	--: is(at, Number); is(depth, Number)
	--: returns(Type)
	local word = self:u32(at)
	local type = { tag = "void", is_pointer = false, name = "", of = {}, length = -1, count = -1, ends_with_zero = false, array = "" }
	--: is(type, Type)
	if word % 2 ^ 24 == 0 then
		type.tag, type.is_pointer = TAGS[bits(word, 27, 5)] or "void", bit_of(word, 24)
		return type
	end
	local first = self:u8(word)
	type.tag, type.is_pointer = TAGS[bits(first, 3, 5)] or "void", bit_of(first, 0)
	-- No type that a compiler takes is nested this deeply, but a damaged file can go in circles.
	if depth > 8 then return type end
	if type.tag == "interface" then
		type.name = self:entry_name(self:u16(word + 2))
	elseif type.tag == "array" then
		local flags = self:u16(word)
		type.ends_with_zero, type.array = bit_of(flags, 8), ARRAYS[bits(flags, 11, 2)] or "c"
		if bit_of(flags, 9) then type.length = self:u16(word + 2) end
		if bit_of(flags, 10) then type.count = self:u16(word + 2) end
		type.of[1] = self:type(word + 4, depth + 1)
	elseif type.tag == "glist" or type.tag == "gslist" or type.tag == "ghash" then
		for index = 0, math.min(self:u16(word + 2), 2) - 1 do type.of[index + 1] = self:type(word + 4 + 4 * index, depth + 1) end
	end
	return type
end

function Reader:signature(at, fn)
	--: is(at, Number); is(fn, Function_)
	--: returns()
	local flags, count = self:u16(at + 4), self:u16(at + 6)
	fn.result = self:type(at, 0)
	fn.result_may_be_null, fn.result_is_given, fn.result_container_is_given = bit_of(flags, 0), bit_of(flags, 1), bit_of(flags, 2)
	fn.takes_instance = bit_of(flags, 4)
	fn.can_fail = fn.can_fail or bit_of(flags, 5)
	local function index(place)
		local value = self:u8(place)
		return value > 127 and value - 256 or value
	end
	for number = 0, count - 1 do
		local own = at + self:size("signature") + number * self:size("arg")
		local set = self:u32(own + 4)
		local parameter = { name = self:text(own), is_in = bit_of(set, 0), is_out = bit_of(set, 1), is_place = bit_of(set, 2), may_be_null = bit_of(set, 3),
			is_optional = bit_of(set, 4), gives = bit_of(set, 5), gives_container = bit_of(set, 6), scope = SCOPES[bits(set, 8, 3)] or "",
			is_skipped = bit_of(set, 11), data = index(own + 8), destroy = index(own + 9), type = self:type(own + 12, 0) }
		--: is(parameter, Parameter)
		fn.parameters[number + 1] = parameter
	end
end

local function new_function(name, symbol)
	--: is(name, String); is(symbol, String)
	--: returns(Function_)
	local result = { tag = "void", is_pointer = false, name = "", of = {}, length = -1, count = -1, ends_with_zero = false, array = "" }
	--: is(result, Type)
	local fn = { name = name, symbol = symbol, parameters = {}, result = result, result_may_be_null = false, result_is_given = false, result_container_is_given = false,
		takes_instance = false, is_method = false, is_constructor = false, can_fail = false, is_deprecated = false }
	--: is(fn, Function_)
	return fn
end

-- is_static: it isn't in a type.
function Reader:fn(at, is_static)
	--: is(at, Number); is(is_static, Boolean)
	--: returns(Function_)
	local flags = self:u16(at + 2)
	local fn = new_function(self:text(at + 4), self:text(at + 8))
	fn.is_deprecated, fn.is_constructor, fn.can_fail = bit_of(flags, 0), bit_of(flags, 3), bit_of(flags, 5)
	fn.is_method = not is_static and not fn.is_constructor and not bit_of(self:u16(at + 16), 0)
	self:signature(self:u32(at + 12), fn)
	return fn
end

function Reader:callback(at)
	--: is(at, Number)
	--: returns(Function_)
	local fn = new_function(self:text(at + 4), "")
	self:signature(self:u32(at + 8), fn)
	return fn
end

-- Fields from `at`, and where they end. A callback can be in between.
function Reader:fields(at, count, into)
	--: is(at, Number); is(count, Number); is(into, List(Field))
	--: returns(Number)
	for _ = 1, count do
		local flags = self:u8(at + 4)
		local has_callback = bit_of(flags, 2)
		local field = { name = self:text(at), is_readable = bit_of(flags, 0), is_writable = bit_of(flags, 1), bits = self:u8(at + 5), offset = self:u16(at + 6), type = self:type(at + 12, 0) }
		--: is(field, Field)
		if has_callback then field.type.tag, field.type.name, field.is_readable = "void", "", false end
		into[#into + 1] = field
		at = at + self:size("field") + (has_callback and self:size("callback") or 0)
	end
	return at
end

function Reader:functions(at, count, into)
	--: is(at, Number); is(count, Number); is(into, List(Function_))
	--: returns(Number)
	for _ = 1, count do
		into[#into + 1] = self:fn(at, false)
		at = at + self:size("function")
	end
	return at
end

function Reader:properties(at, count, into)
	--: is(at, Number); is(count, Number); is(into, List(Property))
	--: returns(Number)
	for _ = 1, count do
		local flags = self:u32(at + 4)
		local property = { name = self:text(at), is_readable = bit_of(flags, 1), is_writable = bit_of(flags, 2), is_construct = bit_of(flags, 3), is_construct_only = bit_of(flags, 4), gives = bit_of(flags, 5), type = self:type(at + 12, 0) }
		--: is(property, Property)
		into[#into + 1] = property
		at = at + self:size("property")
	end
	return at
end

function Reader:signals(at, count, into)
	--: is(at, Number); is(count, Number); is(into, List(Function_))
	--: returns(Number)
	for _ = 1, count do
		local fn = new_function(self:text(at + 4), "")
		self:signature(self:u32(at + 12), fn)
		into[#into + 1] = fn
		at = at + self:size("signal")
	end
	return at
end

-- Numbers of entries with two bytes each, and where what follows them starts.
function Reader:names(at, count, into)
	--: is(at, Number); is(count, Number); is(into, List(String))
	--: returns(Number)
	for index = 0, count - 1 do into[#into + 1] = self:entry_name(self:u16(at + 2 * index)) end
	return at + 2 * (count + count % 2)
end

function Reader:entry(kind, at)
	--: is(kind, String); is(at, Number)
	--: returns(Entry)
	local flags = self:u16(at + 2)
	local entry = { kind = kind, name = self:text(at + 4), is_deprecated = bit_of(flags, 0), gtype = "", init = "", size = 0, functions = {}, fields = {}, properties = {},
		signals = {}, values = {}, parent = "", interfaces = {}, callback = nil, value = nil, type = nil, storage = "", domain = "", is_class_struct = false, reference = "", unreference = "" }
	--: is(entry, Entry)
	if kind == "function" then
		entry.functions[1] = self:fn(at, true)
		return entry
	elseif kind == "callback" then
		entry.callback = self:callback(at)
		return entry
	elseif kind == "constant" then
		entry.type = self:type(at + 8, 0)
		entry.value = self.bytes:sub(self:u32(at + 16) + 1, self:u32(at + 16) + self:u32(at + 12))
		return entry
	end
	entry.gtype, entry.init = self:text(at + 8), self:text(at + 12)
	if kind == "struct" or kind == "boxed" or kind == "union" then
		entry.size, entry.is_class_struct = self:u32(at + 16), kind ~= "union" and bit_of(flags, 2)
		local next_ = self:fields(at + self:size(kind == "union" and "union" or "struct"), self:u16(at + 20), entry.fields)
		self:functions(next_, self:u16(at + 22), entry.functions)
	elseif kind == "enum" or kind == "flags" then
		entry.storage = TAGS[bits(flags, 2, 5)] or "int32"
		entry.domain = self:text(at + 20)
		local place = at + self:size("enum")
		for _ = 1, self:u16(at + 16) do
			local value = self:i32(place + 8)
			if bit_of(self:u32(place), 1) and value < 0 then value = value + 2 ^ 32 end
			entry.values[self:text(place + 4)] = value
			place = place + self:size("value")
		end
		self:functions(place, self:u16(at + 18), entry.functions)
	elseif kind == "object" then
		entry.parent = self:entry_name(self:u16(at + 16))
		entry.reference, entry.unreference = self:text(at + 40), self:text(at + 44)
		local place = self:names(at + self:size("object"), self:u16(at + 20), entry.interfaces)
		place = self:fields(place, self:u16(at + 22), entry.fields)
		place = self:properties(place, self:u16(at + 24), entry.properties)
		place = self:functions(place, self:u16(at + 26), entry.functions)
		self:signals(place, self:u16(at + 28), entry.signals)
	elseif kind == "interface" then
		local place = self:names(at + self:size("interface"), self:u16(at + 18), entry.interfaces)
		place = self:properties(place, self:u16(at + 20), entry.properties)
		place = self:functions(place, self:u16(at + 22), entry.functions)
		self:signals(place, self:u16(at + 24), entry.signals)
	end
	return entry
end

function typelib.read(bytes)
	--: is(bytes, String)
	--: returns(Optional(Namespace), Optional(String))
	if bytes:sub(1, 16) ~= "GOBJ\nMETADATA\r\n\26" then return nil, "it's no typelib" end
	local reader = setmetatable({ bytes = bytes, sizes = {}, name = "", directory = 0, count = 0 }, Reader)
	--: is(reader.sizes, Map(String, Number))
	if reader:u8(16) ~= 4 then return nil, "it has version " .. reader:u8(16) .. " of the format, and this reads version 4" end
	if reader:u32(40) ~= #bytes then return nil, "it isn't whole" end
	for index, part in ipairs(SIZES) do reader.sizes[part] = reader:u16(SIZES_AT + 2 * (index - 1)) end
	reader.name, reader.directory, reader.count = reader:text(44), reader:u32(24), reader:u16(20)
	local space = { name = reader.name, version = reader:text(48), prefix = reader:text(56), libraries = {}, needs = {}, entries = {} }
	--: is(space, Namespace)
	for name in reader:text(52):gmatch("[^,]+") do space.libraries[#space.libraries + 1] = name end
	for name in reader:text(36):gmatch("[^|]+") do space.needs[#space.needs + 1] = name end
	for index = 0, reader:u16(22) - 1 do
		local at = reader.directory + index * reader:size("entry")
		local kind = KINDS[reader:u16(at)] or ""
		if kind ~= "" and bit_of(reader:u16(at + 2), 0) then space.entries[reader:text(at + 4)] = reader:entry(kind, reader:u32(at + 8)) end
	end
	return space
end

return typelib
