-- Calls a library as its typelib says, in a process of its own: nothing here can know whether the typelib is right. What is wrong in it
-- ends this process, and never the program (library_process.libraries). It uses the FFI, so only names are checked in it, and nothing but library_process/child_start.lua may load it.
--
--   gir({ ffi, read, directories, ask, log }) -> library; directories: where typelibs are. ask(hearer, values, wants_answer) -> values or nil: calls a function
--     of the program, and waits only if it wants an answer
--   library.load(name, version, path) -> true, or raises. path: of the typelib, or nil
--   library.call(id, name, values, done) -> how to stop it, or nil. done(results) may come later. Raises { kind, text, domain, code }
--   library.describe(name), library.drop(id), library.step(fd, ms) -> whether there is something to read at fd
local ffi_, collect = ...
local typelib = require("library_process.typelib")
local values = require("library_process.protocol")

local NONE = values.NONE

ffi_.cdef([[
void *dlopen(const char *, int); void *dlsym(void *, const char *); char *dlerror(void);
typedef struct { uint32_t domain; int32_t code; char *message; } ApartError;
typedef struct { size_t type; union { int32_t v_int; uint32_t v_uint; int64_t v_int64; uint64_t v_uint64; float v_float; double v_double; void *v_pointer; } data[2]; } ApartValue;
typedef struct ApartList { void *data; struct ApartList *next; } ApartList;
typedef struct { void *type_instance; const char *name; uint32_t flags; size_t value_type; size_t owner_type; char *nick; char *blurb; } ApartSpec;
typedef struct { uint32_t id; const char *name; size_t type; uint32_t flags; size_t result; uint32_t count; const size_t *types; } ApartQuery;
typedef struct { int32_t value; const char *name; const char *nick; } ApartEnumValue;
typedef struct { size_t type; int32_t minimum, maximum; uint32_t count; ApartEnumValue *values; } ApartEnumClass;
typedef struct { size_t type; uint32_t mask; uint32_t count; ApartEnumValue *values; } ApartFlagsClass;
typedef struct { void *data; uint32_t len; } ApartArray;
typedef struct { int fd; short events; short revents; } ApartPoll;
int apart_poll(ApartPoll *, unsigned long, int) __asm__("poll");
typedef void (*ApartMarshal)(void *, ApartValue *, uint32_t, const ApartValue *, void *, void *);
typedef void (*ApartDestroy)(void *);
]])

-- What this needs of GLib, whichever library is loaded: every library with a typelib uses it.
local GLIB = {
	g_free = "void (*)(void *)", g_malloc0 = "void *(*)(size_t)", g_strdup = "char *(*)(const char *)", g_strfreev = "void (*)(char **)",
	g_error_free = "void (*)(ApartError *)", g_quark_to_string = "const char *(*)(uint32_t)",
	g_list_append = "ApartList *(*)(ApartList *, void *)", g_slist_append = "ApartList *(*)(ApartList *, void *)",
	g_list_free = "void (*)(ApartList *)", g_slist_free = "void (*)(ApartList *)", g_list_length = "uint32_t (*)(ApartList *)",
	g_hash_table_new_full = "void *(*)(void *, void *, void *, void *)", g_hash_table_insert = "int (*)(void *, void *, void *)",
	g_hash_table_get_keys = "ApartList *(*)(void *)", g_hash_table_lookup = "void *(*)(void *, const void *)", g_hash_table_unref = "void (*)(void *)",
	g_array_unref = "void (*)(void *)", g_ptr_array_unref = "void (*)(void *)", g_byte_array_unref = "void (*)(void *)",
	g_main_context_default = "void *(*)(void)", g_main_context_acquire = "int (*)(void *)", g_main_context_prepare = "int (*)(void *, int *)",
	g_main_context_query = "int (*)(void *, int, int *, ApartPoll *, int)", g_main_context_check = "int (*)(void *, int, ApartPoll *, int)",
	g_main_context_dispatch = "void (*)(void *)",
	g_variant_classify = "int (*)(void *)", g_variant_n_children = "size_t (*)(void *)", g_variant_get_child_value = "void *(*)(void *, size_t)",
	g_variant_get_int64 = "int64_t (*)(void *)", g_variant_get_uint64 = "uint64_t (*)(void *)", g_variant_get_int32 = "int32_t (*)(void *)",
	g_variant_get_uint32 = "uint32_t (*)(void *)", g_variant_get_int16 = "int16_t (*)(void *)", g_variant_get_uint16 = "uint16_t (*)(void *)",
	g_variant_get_byte = "uint8_t (*)(void *)", g_variant_get_boolean = "int (*)(void *)", g_variant_get_double = "double (*)(void *)",
	g_variant_get_handle = "int32_t (*)(void *)", g_variant_get_string = "const char *(*)(void *, size_t *)", g_variant_unref = "void (*)(void *)",
	g_variant_ref_sink = "void *(*)(void *)", g_variant_get_type_string = "const char *(*)(void *)",
}
local GOBJECT = {
	g_object_ref = "void *(*)(void *)", g_object_ref_sink = "void *(*)(void *)", g_object_unref = "void (*)(void *)", g_object_is_floating = "int (*)(void *)",
	g_object_new_with_properties = "void *(*)(size_t, uint32_t, const char **, const ApartValue *)",
	g_object_get_property = "void (*)(void *, const char *, ApartValue *)", g_object_set_property = "void (*)(void *, const char *, const ApartValue *)",
	g_object_class_find_property = "ApartSpec *(*)(void *, const char *)", g_object_class_list_properties = "ApartSpec **(*)(void *, uint32_t *)",
	g_param_spec_get_blurb = "const char *(*)(ApartSpec *)",
	g_type_name = "const char *(*)(size_t)", g_type_from_name = "size_t (*)(const char *)", g_type_parent = "size_t (*)(size_t)",
	g_type_fundamental = "size_t (*)(size_t)", g_type_is_a = "int (*)(size_t, size_t)", g_type_children = "size_t *(*)(size_t, uint32_t *)",
	g_type_class_ref = "void *(*)(size_t)", g_type_class_unref = "void (*)(void *)", g_type_test_flags = "int (*)(size_t, uint32_t)",
	g_type_check_instance_is_a = "int (*)(void *, size_t)", g_type_interfaces = "size_t *(*)(size_t, uint32_t *)",
	g_boxed_copy = "void *(*)(size_t, const void *)", g_boxed_free = "void (*)(size_t, void *)",
	g_value_init = "ApartValue *(*)(ApartValue *, size_t)", g_value_unset = "void (*)(ApartValue *)",
	g_value_set_string = "void (*)(ApartValue *, const char *)", g_value_set_object = "void (*)(ApartValue *, void *)", g_value_set_boxed = "void (*)(ApartValue *, const void *)",
	g_value_set_schar = "void (*)(ApartValue *, int8_t)", g_value_set_uchar = "void (*)(ApartValue *, uint8_t)", g_value_set_boolean = "void (*)(ApartValue *, int)",
	g_value_set_long = "void (*)(ApartValue *, long)", g_value_set_ulong = "void (*)(ApartValue *, unsigned long)",
	g_value_set_variant = "void (*)(ApartValue *, void *)", g_value_get_type = "size_t (*)(void)", g_strv_get_type = "size_t (*)(void)", g_gtype_get_type = "size_t (*)(void)",
	g_closure_new_simple = "void *(*)(uint32_t, void *)", g_closure_set_marshal = "void (*)(void *, ApartMarshal)", g_closure_sink = "void (*)(void *)", g_closure_ref = "void *(*)(void *)",
	g_closure_add_finalize_notifier = "void (*)(void *, void *, void (*)(void *, void *))",
	g_signal_connect_closure = "unsigned long (*)(void *, const char *, void *, int)", g_signal_handler_disconnect = "void (*)(void *, unsigned long)",
	g_signal_list_ids = "uint32_t *(*)(size_t, uint32_t *)", g_signal_query = "void (*)(uint32_t, ApartQuery *)",
	g_signal_parse_name = "int (*)(const char *, size_t, uint32_t *, uint32_t *, int)",
}

local C_TYPES = { boolean = "int32_t", int8 = "int8_t", uint8 = "uint8_t", int16 = "int16_t", uint16 = "uint16_t", int32 = "int32_t", uint32 = "uint32_t",
	int64 = "int64_t", uint64 = "uint64_t", float = "float", double = "double", gtype = "size_t", unichar = "uint32_t" }
local LIMITS = { int8 = { -2 ^ 7, 2 ^ 7 - 1 }, uint8 = { 0, 2 ^ 8 - 1 }, int16 = { -2 ^ 15, 2 ^ 15 - 1 }, uint16 = { 0, 2 ^ 16 - 1 },
	int32 = { -2 ^ 31, 2 ^ 31 - 1 }, uint32 = { 0, 2 ^ 32 - 1 }, unichar = { 0, 0x10FFFF } }
-- The fundamental types: gobject/gtype.h, G_TYPE_MAKE_FUNDAMENTAL.
local F = { INTERFACE = 2 * 4, CHAR = 3 * 4, UCHAR = 4 * 4, BOOLEAN = 5 * 4, INT = 6 * 4, UINT = 7 * 4, LONG = 8 * 4, ULONG = 9 * 4, INT64 = 10 * 4, UINT64 = 11 * 4, ENUM = 12 * 4, FLAGS = 13 * 4,
	FLOAT = 14 * 4, DOUBLE = 15 * 4, STRING = 16 * 4, POINTER = 17 * 4, BOXED = 18 * 4, PARAM = 19 * 4, OBJECT = 20 * 4, VARIANT = 21 * 4 }

return function(outside)
	local ffi, C = outside.ffi, outside.ffi.C
	local library = {}
	local G = {}
	local spaces, handles, order = {}, {}, {}
	local by_gtype = {}
	local function fail(kind, text, domain, code) error({ kind = kind, text = text, domain = domain, code = code }, 0) end
	local function wrong(text) fail("wrong", text) end
	local NULL = ffi.new("void *")
	-- Finding a function of C asks the loader too, which forgets the last error then: so before there is any.
	local _ = C.dlerror()
	local function address(pointer) return tonumber(ffi.cast("uintptr_t", pointer)) end
	local function text_of(pointer) return pointer ~= NULL and ffi.string(ffi.cast("const char *", pointer)) or nil end

	local function symbol(name)
		for _, handle in ipairs(order) do
			local found = C.dlsym(handle, name)
			if found ~= NULL then return found end
		end
		return nil
	end

	local function open(name)
		-- One that is loaded already, wherever from: two GLibs in one process don't know each other's types. RTLD_LAZY + RTLD_NOLOAD
		local handle = C.dlopen(name:match("[^/]*$"), 0x5)
		-- RTLD_LAZY + RTLD_GLOBAL: some libraries' modules expect to find what others have.
		if handle == NULL then handle = C.dlopen(name, 0x101) end
		if handle == NULL then fail("missing", "cannot load " .. name .. ": " .. (text_of(C.dlerror()) or "unknown error")) end
		return handle
	end

	-- Typelibs -------------------------------------------------------------------------------------------------------

	local function directories()
		local list, seen = {}, {}
		local function add(directory)
			if not seen[directory] then seen[directory], list[#list + 1] = true, directory end
		end
		for _, directory in ipairs(outside.directories) do add(directory) end
		-- Beside the libraries that are loaded: that's the version that fits.
		for path in (outside.read("/proc/self/maps") or ""):gmatch("(/%S+)/[^/\n]+%.so[^/\n]*") do add(path .. "/girepository-1.0") end
		return list
	end

	-- What is known of the entries and functions of typelib.lua besides what it read: the name of their space, the functions of an entry by name, and what `signature` worked out.
	local space_name_of, functions_by_name, plans = {}, {}, {}
	local function space_of(name, path)
		local bare = name:match("^(.-)%-") or name
		if spaces[bare] then return spaces[bare] end
		local bytes = path and outside.read(path)
		if not bytes and not path then
			local places = directories()
			for _, directory in ipairs(places) do
				bytes = outside.read(directory .. "/" .. name .. ".typelib")
				if bytes then break end
			end
		end
		if not bytes then fail("missing", "there's no typelib of " .. name) end
		local space, why = typelib.read(bytes)
		if not space then fail("missing", name .. ": " .. why) end
		return space
	end

	local function load(name, path)
		local bare = name:match("^(.-)%-") or name
		if spaces[bare] then return spaces[bare] end
		local space = space_of(name, path)
		spaces[bare] = space
		for _, file in ipairs(space.libraries) do
			local handle = open(file)
			if not handles[address(handle)] then
				handles[address(handle)] = true
				order[#order + 1] = handle
			end
		end
		for _, entry in pairs(space.entries) do
			space_name_of[entry] = bare
			if entry.gtype ~= "" and not entry.is_class_struct then by_gtype[entry.gtype] = entry end
			local by_name = {}
			functions_by_name[entry] = by_name
			for _, fn in ipairs(entry.functions) do by_name[fn.name], space_name_of[fn] = fn, bare end
		end
		for _, need in ipairs(space.needs) do
			-- Some name typelibs for which nothing is installed, such as those for types of X11. Only what uses them is missing then.
			local ok, why = pcall(load, need)
			if not ok then outside.log(name .. ": " .. tostring(type(why) == "table" and why.text or why)) end
		end
		return space
	end

	local function entry_of(name)
		local space, bare = name:match("^([^.]+)%.(.+)$")
		return spaces[space] and spaces[space].entries[bare]
	end

	local function gtype_of(entry)
		if not entry or entry.init == "" then return 0 end
		if entry.init == "intern" then return tonumber(G.g_type_from_name(entry.gtype)) end
		if not entry.known then
			local init = symbol(entry.init)
			entry.known = init and tonumber(ffi.cast("size_t (*)(void)", init)()) or 0
		end
		return entry.known
	end

	-- The entry that says most of a GType: its own, or that of what it's made from.
	local function entry_of_gtype(gtype)
		while gtype ~= 0 do
			local entry = by_gtype[text_of(G.g_type_name(gtype))]
			if entry then return entry end
			gtype = tonumber(G.g_type_parent(gtype))
		end
		return nil
	end

	local function gtype_named(name)
		local entry = entry_of(name)
		local gtype = entry and gtype_of(entry) or 0
		if gtype == 0 then gtype = tonumber(G.g_type_from_name(name)) end
		if gtype == 0 then wrong("there's no type " .. name) end
		return gtype
	end

	-- Things ---------------------------------------------------------------------------------------------------------

	-- By number: { id, pointer, type (as in "Gio.File"), free, keeps }. free(pointer): what ends it. keeps: what has to stay as long as this.
	local things, by_address, last = {}, {}, 0
	local wrap

	local function thing_of(value, what)
		local thing = type(value) == "table" and value.discriminator == "thing" and things[value.id]
		if not thing then wrong(what .. ": " .. (type(value) == "table" and value.discriminator == "thing" and "it was already released" or "a " .. type(value) .. " wasn't created by this library")) end
		return thing
	end

	local function name_of(entry) return space_name_of[entry] .. "." .. entry.name end

	function wrap(pointer, type_name, free, keeps, key)
		if key and by_address[key] then
			-- It has one reference of ours already.
			if free then free(pointer) end
			local thing = by_address[key]
			thing.sent = thing.sent + 1
			return { discriminator = "thing", id = thing.id, type = thing.type }
		end
		last = last + 1
		things[last] = { id = last, pointer = pointer, type = type_name, free = free, keeps = keeps, key = key, sent = 1 }
		if key then by_address[key] = things[last] end
		return { discriminator = "thing", id = last, type = type_name }
	end

	-- count: how often the program got it, before it gave all of that up. It may be on its way to it once more.
	function library.drop(id, count)
		local thing = things[id]
		if not thing then return end
		thing.sent = thing.sent - (count or thing.sent)
		if thing.sent > 0 then return end
		things[id] = nil
		if thing.key then by_address[thing.key] = nil end
		if thing.free then thing.free(thing.pointer) end
	end

	local function wrap_object(pointer, is_given)
		if pointer == NULL then return NONE end
		local gtype = tonumber(ffi.cast("size_t **", pointer)[0][0])
		if not is_given or G.g_object_is_floating(pointer) ~= 0 then G.g_object_ref_sink(pointer) end
		local entry = entry_of_gtype(gtype)
		return wrap(pointer, entry and name_of(entry) or text_of(G.g_type_name(gtype)), G.g_object_unref, nil, address(pointer))
	end

	-- Some objects are no GObjects, such as GStreamer's messages, and have functions of their own to count who has them.
	local function counting(entry)
		while entry and entry.kind == "object" do
			if entry.unreference ~= "" then return symbol(entry.reference), symbol(entry.unreference) end
			entry = entry_of(entry.parent)
		end
	end

	local from_variant

	local function wrap_struct(entry, pointer, is_given, keeps)
		if pointer == NULL then return NONE end
		local name = name_of(entry)
		if name == "GLib.Variant" then
			local value = from_variant(pointer)
			if is_given then G.g_variant_unref(pointer) end
			return value
		end
		if entry.kind == "object" then
			local reference, unreference = counting(entry)
			if reference and not is_given then ffi.cast("void *(*)(void *)", reference)(pointer) end
			return wrap(pointer, name, unreference and ffi.cast("void (*)(void *)", unreference), keeps)
		end
		local gtype = gtype_of(entry)
		if gtype ~= 0 and tonumber(G.g_type_fundamental(gtype)) == F.BOXED then
			if not is_given then pointer = G.g_boxed_copy(gtype, pointer) end
			return wrap(pointer, name, function(it) G.g_boxed_free(gtype, it) end)
		end
		local free
		if is_given then
			local fn = functions_by_name[entry].unref or functions_by_name[entry].free
			free = fn and #fn.parameters == 0 and ffi.cast("void (*)(void *)", symbol(fn.symbol)) or nil
		end
		return wrap(pointer, name, free, keeps)
	end

	-- Values from C --------------------------------------------------------------------------------------------------

	local function whole(number)
		local plain = tonumber(number)
		if plain >= -2 ^ 53 and plain <= 2 ^ 53 then return plain end
		local unsigned = ffi.cast("uint64_t", number)
		local high, low = tonumber(unsigned / 2 ^ 32), tonumber(unsigned % 2 ^ 32)
		if ffi.istype("int64_t", number) and high >= 2 ^ 31 then high = high - 2 ^ 32 end
		return { discriminator = "whole", high_32_bits = math.floor(high), low_32_bits = low }
	end

	function from_variant(variant)
		local class = string.char(G.g_variant_classify(variant))
		if class == "b" then return G.g_variant_get_boolean(variant) ~= 0
		elseif class == "s" or class == "o" or class == "g" then return text_of(G.g_variant_get_string(variant, nil))
		elseif class == "x" then return whole(G.g_variant_get_int64(variant))
		elseif class == "t" then return whole(G.g_variant_get_uint64(variant)) end
		local number = ({ y = "byte", n = "int16", q = "uint16", i = "int32", u = "uint32", h = "handle", d = "double" })[class]
		if number then return tonumber(G["g_variant_get_" .. number](variant)) end
		local items, is_map = {}, text_of(G.g_variant_get_type_string(variant)):sub(1, 3) == "a{s"
		for index = 0, tonumber(G.g_variant_n_children(variant)) - 1 do
			local child = G.g_variant_get_child_value(variant, index)
			items[index + 1] = from_variant(child)
			G.g_variant_unref(child)
		end
		if class == "v" then return items[1] end
		if class == "m" then return items[1] or NONE end
		if not is_map then return { discriminator = "items", items = items } end
		local fields = {}
		for _, pair in ipairs(items) do fields[pair.items[1]] = pair.items[2] end
		return { discriminator = "fields", fields = fields }
	end

	local function enum_name(entry, number)
		for name, value in pairs(entry.values) do
			if value == number then return name end
		end
		return number
	end

	local from_c

	local function from_value(value)
		local gtype = tonumber(value.type)
		if gtype == 0 then return NONE end
		local fundamental, data = tonumber(G.g_type_fundamental(gtype)), value.data[0]
		if fundamental == F.BOOLEAN then return data.v_int ~= 0
		elseif fundamental == F.CHAR or fundamental == F.INT then return data.v_int
		elseif fundamental == F.ENUM then
			local class = ffi.cast("ApartEnumClass *", G.g_type_class_ref(gtype))
			for index = 0, class.count - 1 do
				if class.values[index].value == data.v_int then return text_of(class.values[index].nick) end
			end
			return data.v_int
		elseif fundamental == F.UCHAR or fundamental == F.UINT or fundamental == F.FLAGS then return data.v_uint
		elseif fundamental == F.LONG or fundamental == F.INT64 then return whole(data.v_int64)
		elseif fundamental == F.ULONG or fundamental == F.UINT64 then return whole(data.v_uint64)
		elseif fundamental == F.FLOAT then return data.v_float
		elseif fundamental == F.DOUBLE then return data.v_double end
		local pointer = data.v_pointer
		if pointer == NULL then return NONE
		elseif fundamental == F.STRING then return text_of(pointer)
		elseif fundamental == F.VARIANT then return from_variant(pointer)
		elseif fundamental == F.OBJECT or fundamental == F.INTERFACE then return wrap_object(pointer, false)
		elseif gtype == tonumber(G.g_strv_get_type()) then return from_c({ tag = "array", array = "c", ends_with_zero = true, count = -1, length = -1, of = { { tag = "utf8", of = {} } } }, pointer, false, false)
		elseif fundamental == F.BOXED then
			local entry = entry_of_gtype(gtype)
			if entry then return wrap_struct(entry, pointer, false) end
			return wrap(G.g_boxed_copy(gtype, pointer), text_of(G.g_type_name(gtype)), function(it) G.g_boxed_free(gtype, it) end)
		end
		local entry = entry_of_gtype(gtype)
		if entry and entry.kind == "object" then return wrap_struct(entry, pointer, false) end
		-- An address that nothing is known about would be a number that only harms.
		return { discriminator = "fields", fields = { unknown = text_of(G.g_type_name(gtype)) } }
	end

	-- What an array has as elements in C: the type, and whether each is an address.
	local function element(type_)
		if C_TYPES[type_.tag] and not type_.is_pointer then return C_TYPES[type_.tag] end
		if type_.tag == "interface" and not type_.is_pointer then
			local entry = entry_of(type_.name)
			if entry and (entry.kind == "enum" or entry.kind == "flags") then return C_TYPES[entry.storage] end
			if entry and (entry.kind == "struct" or entry.kind == "union") and entry.size > 0 then return nil, entry end
			if entry and entry.kind == "struct" then return nil end
		end
		return "void *"
	end

	-- count: of an array whose length is another parameter.
	function from_c(type_, value, is_given, container_is_given, count, keeps)
		local tag = type_.tag
		if tag == "boolean" then return value ~= 0
		elseif tag == "gtype" then return text_of(G.g_type_name(value)) or NONE
		elseif tag == "int64" or tag == "uint64" then return whole(value)
		elseif C_TYPES[tag] then return tonumber(value) end
		if tag == "interface" then
			local entry = entry_of(type_.name)
			if entry.kind == "enum" then return enum_name(entry, tonumber(value))
			elseif entry.kind == "flags" then return tonumber(value) end
			value = ffi.cast("void *", value)
			if value == NULL then return NONE end
			if type_.name == "GObject.Value" then
				local content = from_value(ffi.cast("ApartValue *", value))
				if is_given then G.g_value_unset(ffi.cast("ApartValue *", value)) G.g_free(value) end
				return content
			end
			if (entry.kind == "object" or entry.kind == "interface") and not counting(entry) then return wrap_object(value, is_given) end
			return wrap_struct(entry, value, is_given, keeps)
		end
		value = ffi.cast("void *", value)
		if value == NULL then return NONE end
		if tag == "utf8" or tag == "filename" then
			local text = text_of(value)
			if is_given then G.g_free(value) end
			return text
		elseif tag == "glist" or tag == "gslist" then
			local items, at = {}, ffi.cast("ApartList *", value)
			while at ~= NULL do
				items[#items + 1] = from_c(type_.of[1], at.data, is_given, is_given, nil, keeps)
				at = at.next
			end
			if container_is_given or is_given then G[tag == "glist" and "g_list_free" or "g_slist_free"](ffi.cast("ApartList *", value)) end
			return { discriminator = "items", items = items }
		elseif tag == "ghash" then
			local fields, keys = {}, G.g_hash_table_get_keys(value)
			local at = keys
			while at ~= NULL do
				fields[tostring(from_c(type_.of[1], at.data, false, false))] = from_c(type_.of[2], G.g_hash_table_lookup(value, at.data), false, false, nil, keeps)
				at = at.next
			end
			G.g_list_free(keys)
			if container_is_given or is_given then G.g_hash_table_unref(value) end
			return { discriminator = "fields", fields = fields }
		elseif tag == "error" then
			local it = ffi.cast("ApartError *", value)
			return { discriminator = "fields", fields = { domain = text_of(G.g_quark_to_string(it.domain)) or "", code = it.code, text = text_of(it.message) or "" } }
		elseif tag == "array" then
			local of, data = type_.of[1], value
			if type_.array ~= "c" then
				local array = ffi.cast("ApartArray *", value)
				data, count = array.data, tonumber(array.len)
			end
			local c_type, entry = element(of)
			if not c_type and not entry then wrong("the size of the list's elements is unknown") end
			local many = entry and ffi.cast("char *", data) or ffi.cast(ffi.typeof("$ *", ffi.typeof(c_type)), data)
			if not count and type_.count >= 0 then count = type_.count end
			if not count then
				count = 0
				if entry then wrong("the length of the list is unknown") end
				while many[count] ~= (c_type == "void *" and NULL or 0) do count = count + 1 end
			end
			local result
			if data == NULL then
				result = { discriminator = "items", items = {} }
			elseif of.tag == "uint8" or of.tag == "int8" or of.tag == "void" and not of.is_pointer then
				result = ffi.string(data, count)
			else
				local items = {}
				for index = 0, count - 1 do
					if entry then
						-- Copied, as each lies inside of the list.
						local copy = G.g_malloc0(entry.size)
						ffi.copy(copy, many + index * entry.size, entry.size)
						items[index + 1] = wrap(copy, name_of(entry), G.g_free, keeps)
					else
						items[index + 1] = from_c(of, many[index], is_given, is_given, nil, keeps)
					end
				end
				result = { discriminator = "items", items = items }
			end
			if container_is_given or is_given then
				local free = type_.array == "array" and "g_array_unref" or type_.array == "ptr_array" and "g_ptr_array_unref" or type_.array == "byte_array" and "g_byte_array_unref" or "g_free"
				G[free](value)
			end
			return result
		end
		return { discriminator = "fields", fields = { unknown = "void *" } }
	end

	-- Values to C ----------------------------------------------------------------------------------------------------

	local function integer(tag, value, what)
		if type(value) == "table" and value.discriminator == "whole" and (tag == "int64" or tag == "uint64") then
			return ffi.cast(C_TYPES[tag], ffi.cast("int64_t", value.high_32_bits) * 4294967296LL + ffi.cast("int64_t", value.low_32_bits))
		end
		if type(value) ~= "number" then wrong(what .. " has to be a number, and not a " .. (type(value) == "table" and value.discriminator or type(value))) end
		if tag == "float" or tag == "double" then return value end
		local limits = LIMITS[tag] or tag == "int64" and { -2 ^ 63, 2 ^ 63 - 1024 } or { 0, 2 ^ 64 - 2048 }
		if value % 1 ~= 0 or value < limits[1] or value > limits[2] then wrong(what .. " has to be a whole number from " .. limits[1] .. " to " .. limits[2] .. ", and not " .. value) end
		return value
	end

	local function enum_value(entry, value, what)
		if type(value) == "table" and value.discriminator == "items" and entry.kind == "flags" then
			local sum, seen = 0, {}
			for _, one in ipairs(value.items) do
				if not seen[one] then sum, seen[one] = sum + enum_value(entry, one, what), true end
			end
			return sum
		elseif type(value) == "string" then
			local number = entry.values[(value:gsub("-", "_"))]
			if not number then
				local names = {}
				for name in pairs(entry.values) do names[#names + 1] = name end
				table.sort(names)
				wrong(what .. " can't be " .. value .. ", only " .. table.concat(names, ", "))
			end
			return number
		end
		return integer(entry.storage, value, what)
	end

	-- hearers: what the program's functions are called with. Kept here as long as C may call them.
	local callbacks, to_c, signature, answer_of, unused = {}, nil, nil, nil, {}
	local invoke

	local function string_to_c(value, what, is_given, keep)
		if type(value) ~= "string" then wrong(what .. " has to be a string, not a " .. (type(value) == "table" and value.discriminator or type(value))) end
		if value:find("\0", 1, true) then wrong(what .. " contains a zero byte, which would cut off the text in C") end
		keep[#keep + 1] = value
		local pointer = ffi.cast("const char *", value)
		return ffi.cast("void *", is_given and G.g_strdup(pointer) or pointer)
	end

	local to_value

	local function struct_from_fields(entry, value, what, keep)
		if entry.size == 0 then wrong(what .. ": only the library can make a " .. name_of(entry)) end
		local memory = ffi.cast("char *", G.g_malloc0(entry.size))
		local known = {}
		for _, field in ipairs(entry.fields) do known[field.name] = field end
		for name, one in pairs(value.fields) do
			local field = known[name]
			local c_type = field and element(field.type)
			if not field or not c_type or c_type == "void *" and field.type.tag ~= "utf8" then wrong(what .. ": " .. name .. " can't be set in a " .. name_of(entry)) end
			ffi.cast(ffi.typeof("$ *", ffi.typeof(c_type)), memory + field.offset)[0] = to_c(field.type, one, what .. "." .. name, true, keep)
		end
		return memory
	end

	function to_c(type_, value, what, is_given, keep, scope)
		local tag = type_.tag
		if tag == "boolean" then
			if type(value) ~= "boolean" then wrong(what .. " has to be true or false") end
			return value and 1 or 0
		elseif tag == "gtype" then
			if type(value) ~= "string" then wrong(what .. " has to be the name of a type") end
			return gtype_named(value)
		elseif C_TYPES[tag] then return integer(tag, value, what)
		elseif tag == "utf8" or tag == "filename" then return string_to_c(value, what, is_given, keep)
		elseif tag == "interface" then
			local entry = entry_of(type_.name)
			if entry.kind == "enum" or entry.kind == "flags" then return enum_value(entry, value, what) end
			if type_.name == "GObject.Value" then
				local own = to_value(value, 0, what, keep)
				keep[#keep + 1] = own
				return ffi.cast("void *", own)
			elseif type_.name == "GObject.Closure" then
				return library.closure(value, what)
			elseif type(value) == "table" and value.discriminator == "fields" and entry.kind == "struct" then
				local memory = struct_from_fields(entry, value, what, keep)
				if not is_given then keep[#keep + 1] = ffi.gc(memory, G.g_free) end
				return ffi.cast("void *", memory)
			end
			local made = entry.kind ~= "object" and entry.kind ~= "interface" and library.make(entry, value)
			local thing = made and things[made.id] or thing_of(value, what)
			local gtype = gtype_of(entry)
			if entry.kind == "object" or entry.kind == "interface" then
				if not (thing.key and gtype ~= 0 and G.g_type_check_instance_is_a(thing.pointer, gtype) ~= 0) and thing.type ~= type_.name then
					local own = entry_of(thing.type)
					while own and name_of(own) ~= type_.name do own = own.parent and entry_of(own.parent) end
					if not own then wrong(what .. " has to be a " .. type_.name .. ", and not a " .. thing.type) end
				end
				if is_given then
					local reference = not thing.key and counting(entry)
					if reference then ffi.cast("void *(*)(void *)", reference)(thing.pointer) else G.g_object_ref(thing.pointer) end
				end
			elseif thing.type ~= type_.name then
				wrong(what .. " has to be a " .. type_.name .. ", and not a " .. thing.type)
			elseif is_given then
				if gtype ~= 0 and tonumber(G.g_type_fundamental(gtype)) == F.BOXED then return G.g_boxed_copy(gtype, thing.pointer) end
				-- There is only this one, and the library ends it from now on.
				things[thing.id] = nil
			end
			keep[#keep + 1] = thing
			return thing.pointer
		elseif tag == "glist" or tag == "gslist" then
			if type(value) ~= "table" or value.discriminator ~= "items" then wrong(what .. " has to be a list") end
			local list = ffi.cast("ApartList *", nil)
			local append = G[tag == "glist" and "g_list_append" or "g_slist_append"]
			for index, one in ipairs(value.items) do list = append(list, ffi.cast("void *", to_c(type_.of[1], one, what .. "[" .. index .. "]", is_given, keep))) end
			return ffi.cast("void *", list)
		elseif tag == "ghash" then
			if type(value) ~= "table" or value.discriminator ~= "fields" then wrong(what .. " has to be a table with names and values") end
			local free = ffi.cast("void *", G.g_free)
			local hash = G.g_hash_table_new_full(symbol("g_str_hash"), symbol("g_str_equal"), free, free)
			for name, one in pairs(value.fields) do G.g_hash_table_insert(hash, to_c(type_.of[1], name, what, true, keep), to_c(type_.of[2], one, what .. "." .. name, true, keep)) end
			if not is_given then keep[#keep + 1] = ffi.gc(ffi.cast("char *", hash), G.g_hash_table_unref) end
			return hash
		elseif tag == "array" then
			local of = type_.of[1]
			local c_type = element(of) or "uint8_t"
			local count, memory
			if type(value) == "string" and (of.tag == "uint8" or of.tag == "int8" or of.tag == "void") then
				count, c_type = #value, "uint8_t"
				memory = ffi.cast("uint8_t *", G.g_malloc0(count + 1))
				ffi.copy(memory, value, count)
			else
				if type(value) ~= "table" or value.discriminator ~= "items" then wrong(what .. " has to be a list" .. (of.tag == "uint8" and ", or data" or "")) end
				count = #value.items
				local c = ffi.typeof(c_type)
				memory = ffi.cast(ffi.typeof("$ *", c), G.g_malloc0((count + 1) * ffi.sizeof(c)))
				for index, one in ipairs(value.items) do memory[index - 1] = to_c(of, one, what .. "[" .. index .. "]", is_given, keep) end
			end
			if type_.count >= 0 and count ~= type_.count then wrong(what .. " always has " .. type_.count .. ", and not " .. count) end
			if not is_given then keep[#keep + 1] = ffi.gc(memory, G.g_free) end
			return ffi.cast("void *", memory), count
		end
		wrong(what .. " has an unsupported type")
	end

	-- gtype: 0 for the one that fits what is given best.
	function to_value(value, gtype, what, keep)
		if gtype == 0 then
			if type(value) == "string" then gtype = F.STRING elseif type(value) == "boolean" then gtype = F.BOOLEAN
			elseif type(value) == "number" then gtype = value % 1 == 0 and math.abs(value) < 2 ^ 31 and F.INT or F.DOUBLE
			else gtype = tonumber(ffi.cast("size_t **", thing_of(value, what).pointer)[0][0]) end
		end
		local own = ffi.gc(ffi.new("ApartValue"), G.g_value_unset)
		G.g_value_init(own, gtype)
		local fundamental, data = tonumber(G.g_type_fundamental(gtype)), own.data[0]
		if type(value) == "table" and value.discriminator == "none" and fundamental >= F.STRING then return own end
		if fundamental == F.STRING then G.g_value_set_string(own, ffi.cast("const char *", string_to_c(value, what, false, keep)))
		elseif fundamental == F.BOOLEAN then G.g_value_set_boolean(own, to_c({ tag = "boolean" }, value, what))
		elseif fundamental == F.INT then data.v_int = integer("int32", value, what)
		elseif fundamental == F.UINT then data.v_uint = integer("uint32", value, what)
		elseif fundamental == F.CHAR then data.v_int = integer("int8", value, what)
		elseif fundamental == F.UCHAR then data.v_uint = integer("uint8", value, what)
		elseif fundamental == F.LONG or fundamental == F.INT64 then data.v_int64 = integer("int64", value, what)
		elseif fundamental == F.ULONG or fundamental == F.UINT64 then data.v_uint64 = integer("uint64", value, what)
		elseif fundamental == F.FLOAT then data.v_float = integer("float", value, what)
		elseif fundamental == F.DOUBLE then data.v_double = integer("double", value, what)
		elseif fundamental == F.ENUM or fundamental == F.FLAGS then
			local class = ffi.cast(fundamental == F.ENUM and "ApartEnumClass *" or "ApartFlagsClass *", G.g_type_class_ref(gtype))
			local known = { kind = fundamental == F.ENUM and "enum" or "flags", storage = fundamental == F.ENUM and "int32" or "uint32", values = {} }
			for index = 0, class.count - 1 do known.values[(text_of(class.values[index].nick):gsub("-", "_"))] = class.values[index].value end
			data[fundamental == F.ENUM and "v_int" or "v_uint"] = enum_value(known, value, what)
		elseif fundamental == F.OBJECT or fundamental == F.INTERFACE then
			local thing = thing_of(value, what)
			if not thing.key or G.g_type_check_instance_is_a(thing.pointer, gtype) == 0 then wrong(what .. " has to be a " .. text_of(G.g_type_name(gtype)) .. ", and not a " .. thing.type) end
			G.g_value_set_object(own, thing.pointer)
		elseif gtype == tonumber(G.g_strv_get_type()) then
			G.g_value_set_boxed(own, (to_c({ tag = "array", array = "c", count = -1, of = { { tag = "utf8" } } }, value, what, false, keep)))
		elseif fundamental == F.BOXED then
			local thing, entry = nil, entry_of_gtype(gtype)
			local made = entry and library.make(entry, value)
			if made then
				thing = things[made.id]
			else
				thing = thing_of(value, what)
			end
			if entry and thing.type ~= name_of(entry) and thing.type ~= text_of(G.g_type_name(gtype)) then wrong(what .. " has to be a " .. name_of(entry) .. ", and not a " .. thing.type) end
			G.g_value_set_boxed(own, thing.pointer)
			if made then library.drop(made.id) end
		else
			wrong(what .. " has the type " .. text_of(G.g_type_name(gtype)) .. ", which isn't supported")
		end
		return own
	end

	-- Functions of the program ---------------------------------------------------------------------------------------

	-- One callback for all closures: LuaJIT has room for some hundred, and a signal needs one for each that listens.
	local closures = {}
	local function no_error(text) outside.log("a callback failed: " .. tostring(type(text) == "table" and text.text or text)) end

	local marshal, finalize
	function library.closure(hearer, what)
		if type(hearer) ~= "table" or hearer.discriminator ~= "hearer" then wrong(what .. " has to be a function") end
		if not marshal then
			marshal = ffi.cast("ApartMarshal", function(closure, result, count, parameters)
				local ok, why = pcall(function()
					local own = closures[address(closure)]
					if not own then return end
					local list = {}
					for index = 0, tonumber(count) - 1 do list[index + 1] = from_value(parameters[index]) end
					local wants = result ~= NULL and tonumber(result.type) ~= 0
					local got = outside.ask(own, list, wants)
					if wants and got and got[1] ~= nil then
						local keep = {}
						local value = to_value(got[1], tonumber(result.type), "the answer", keep)
						ffi.copy(result.data, value.data, ffi.sizeof(value.data))
						-- What it holds is the result's now.
						ffi.gc(value, nil)
					end
				end)
				if not ok then no_error(why) end
			end)
			finalize = ffi.cast("void (*)(void *, void *)", function(_, closure) closures[address(closure)] = nil end)
		end
		local closure = G.g_closure_new_simple(ffi.sizeof("void *") * 4, nil)
		G.g_closure_set_marshal(closure, marshal)
		G.g_closure_add_finalize_notifier(closure, nil, finalize)
		closures[address(closure)] = hearer.id
		return closure
	end

	-- The C type of a parameter, or nil and why there's none.
	local function c_type_of(type_, is_out)
		if type_.tag == "interface" then
			local entry = entry_of(type_.name)
			if not entry then return nil, type_.name .. " has no description" end
			if entry.kind == "enum" or entry.kind == "flags" then return type_.is_pointer and not is_out and "void *" or C_TYPES[entry.storage] end
			if entry.kind == "callback" then return "void *" end
			if not type_.is_pointer and (entry.kind == "struct" or entry.kind == "union") and not is_out then return nil, "it takes a " .. type_.name .. " as a value" end
			return "void *"
		end
		if type_.tag == "void" and not type_.is_pointer then return "void" end
		if type_.is_pointer and not is_out then return "void *" end
		return C_TYPES[type_.tag] or "void *"
	end

	-- What stands in the way of a type that goes in or comes out, or nil.
	local function trouble(type_, comes_out, depth)
		local tag = type_.tag
		if tag == "void" and type_.is_pointer then return "the type behind a pointer is unknown" end
		if tag == "error" and not comes_out then return "it takes an error" end
		if tag == "interface" then
			local entry = entry_of(type_.name)
			if not entry then return type_.name .. " has no description" end
			if entry.kind == "callback" and (comes_out or depth > 0) then return "it returns a function" end
			if entry.is_class_struct then return "it's for defining classes in C" end
		end
		for _, of in ipairs(type_.of) do
			if of.tag == "void" and tag == "array" then return nil end
			local why = trouble(of, comes_out, depth + 1)
			if why then return why end
		end
		if tag == "array" and not element(type_.of[1]) and not select(2, element(type_.of[1])) then return "the size of a list's elements is unknown" end
		if tag == "array" and type_.array == "c" and comes_out and type_.length < 0 and type_.count < 0 and not type_.ends_with_zero then return "the length of a list is unknown" end
		if tag == "array" and type_.array ~= "c" and not comes_out then return "it takes a GArray" end
		if tag == "ghash" and not comes_out and (type_.of[1].tag ~= "utf8" or type_.of[2].tag ~= "utf8" and type_.of[2].tag ~= "filename") then return "it takes a table that doesn't only contain strings" end
		return nil
	end

	-- Which C parameters the program doesn't give, and what is asked before each call. Works it out once for each function.
	function signature(fn, instance)
		if plans[fn] then return plans[fn] end
		local plan = { hidden = {}, given = {}, instance = instance }
		plans[fn] = plan
		local list = {}
		local function why(text) plan.why = plan.why or text end
		if instance then list[1] = "void *" end
		local result, bad = c_type_of(fn.result, false)
		if bad then why(bad) end
		if fn.result.tag ~= "void" or fn.result.is_pointer then bad = trouble(fn.result, true, 0) end
		if bad then why("result: " .. bad) end
		if fn.result.length >= 0 then plan.hidden[fn.result.length + 1] = "length" end
		for _, parameter in ipairs(fn.parameters) do
			if parameter.type.tag == "array" and parameter.type.length >= 0 then plan.hidden[parameter.type.length + 1] = "length" end
			if parameter.type.tag == "interface" and (entry_of(parameter.type.name) or {}).kind == "callback" then
				if parameter.data >= 0 then plan.hidden[parameter.data + 1] = "data" end
				if parameter.destroy >= 0 then plan.hidden[parameter.destroy + 1] = "destroy" end
			end
		end
		for index, parameter in ipairs(fn.parameters) do
			local c, wrong_ = c_type_of(parameter.type, parameter.is_out)
			if wrong_ then why(parameter.name .. ": " .. wrong_) end
			list[#list + 1] = parameter.is_out and "void *" or c or "void *"
			if not plan.hidden[index] then
				local bad_ = trouble(parameter.type, parameter.is_out, 0)
				-- An address that nothing is known about can still be left out.
				if bad_ and parameter.type.tag == "void" and parameter.may_be_null and not parameter.is_out then
					plan.hidden[index] = "nothing"
				elseif bad_ then
					why(parameter.name .. ": " .. bad_)
				elseif parameter.is_in then
					plan.given[#plan.given + 1] = index
				end
			end
			if parameter.is_out and parameter.is_place and parameter.type.tag == "interface" then
				local entry = entry_of(parameter.type.name)
				if entry and (entry.kind == "struct" or entry.kind == "union") and entry.size == 0 then why(parameter.name .. ": the size of " .. parameter.type.name .. " is unknown") end
				if entry and (entry.kind == "object" or entry.kind == "interface") then why(parameter.name .. ": it fills an object") end
			elseif parameter.is_place and parameter.type.tag == "array" and not (parameter.type.length >= 0 or parameter.type.count >= 0) then
				why(parameter.name .. ": the size of the memory that it needs is unknown")
			end
		end
		if fn.can_fail then list[#list + 1] = "void *" end
		plan.c = (result or "void") .. " (*)(" .. (#list > 0 and table.concat(list, ", ") or "void") .. ")"
		return plan
	end

	local function make_callback(type_, value, scope, what)
		if type(value) ~= "table" or value.discriminator ~= "hearer" then wrong(what .. " has to be a function") end
		local callback = entry_of(type_.name).callback
		local plan = signature(callback, false)
		if plan.why then wrong(what .. " can't be a function of the program: " .. plan.why) end
		local own = { scope = scope }
		own.pointer = ffi.cast(plan.c, function(...)
			local arguments = { ... }
			local ok, result = pcall(function()
				local list = {}
				for index, parameter in ipairs(callback.parameters) do
					if not plan.hidden[index] and not parameter.is_out then
						local length = parameter.type.length
						list[#list + 1] = from_c(parameter.type, arguments[index], parameter.gives, parameter.gives_container, length >= 0 and tonumber(arguments[length + 1]) or nil)
					end
				end
				local wants = plan.c:sub(1, 6) ~= "void ("
				local got = outside.ask(value.id, list, wants)
				if wants then return answer_of(callback, got) end
			end)
			if scope == "async" then unused[#unused + 1] = own end
			if ok then return result end
			no_error(result)
			if plan.c:sub(1, 6) ~= "void (" then return callback.result.is_pointer and NULL or 0 end
		end)
		callbacks[own] = true
		return own
	end

	function answer_of(callback, got)
		local type_ = callback.result
		if got == nil or got[1] == nil or type(got[1]) == "table" and got[1].discriminator == "none" then return C_TYPES[type_.tag] and 0 or type_.tag == "interface" and c_type_of(type_) ~= "void *" and 0 or NULL end
		local keep = {}
		local value = to_c(type_, got[1], "the answer", callback.result_is_given, keep)
		-- Nobody says how long C uses it, so it stays.
		if #keep > 0 then callbacks[keep] = true end
		return value
	end

	local destroy = nil
	local waiting_for_end = {}
	local function destroyer()
		destroy = destroy or ffi.cast("ApartDestroy", function(data)
			local own = waiting_for_end[address(data)]
			waiting_for_end[address(data)] = nil
			if own then unused[#unused + 1] = own end
		end)
		return ffi.cast("void *", destroy)
	end

	-- Callbacks that nobody calls any more. Not while they run.
	local function sweep()
		for _, own in ipairs(unused) do
			callbacks[own] = nil
			own.pointer:free()
		end
		unused = {}
	end

	-- Calls ----------------------------------------------------------------------------------------------------------

	local function raise(place, fallback)
		local it = place[0]
		if it == NULL then return end
		local domain, code, text = text_of(G.g_quark_to_string(it.domain)) or "", it.code, text_of(it.message) or fallback
		G.g_error_free(it)
		fail(domain == "g-io-error-quark" and code == 19 and "stopped" or "failed", text, domain, code)
	end

	function invoke(fn, instance, given, finished)
		local plan = signature(fn, instance ~= nil)
		if plan.why then fail("impossible", fn.symbol .. " can't be called: " .. plan.why) end
		if not plan.fn then
			local found = symbol(fn.symbol)
			if not found then fail("missing", "the library that is there has no " .. fn.symbol) end
			plan.fn = ffi.cast(plan.c, found)
		end
		if #given > #plan.given then wrong(fn.symbol .. " takes " .. #plan.given .. ", and not " .. #given) end
		local keep, arguments, places, lengths, after, stop, short = {}, {}, {}, {}, {}, nil, {}
		local offset = instance and 1 or 0
		if instance then
			arguments[1] = instance.pointer
			if fn.takes_instance then
				if instance.key then G.g_object_ref(instance.pointer) else things[instance.id] = nil end
			end
		end
		local at = 0
		for index, parameter in ipairs(fn.parameters) do
			local value = nil
			if not plan.hidden[index] and parameter.is_in then
				at = at + 1
				value = given[at]
				if type(value) == "table" and value.discriminator == "none" then value = nil end
			end
			local type_, pointer, count = parameter.type, nil, nil
			local entry = type_.tag == "interface" and entry_of(type_.name)
			if parameter.is_in and not plan.hidden[index] then
				if value == nil and type_.name == "Gio.Cancellable" and type_.tag == "interface" then
					local cancellable = G.g_cancellable_new()
					pointer = cancellable
					keep[#keep + 1] = ffi.gc(ffi.cast("char *", cancellable), G.g_object_unref)
					stop = function() G.g_cancellable_cancel(cancellable) end
				elseif entry and entry.kind == "callback" then
					local scope, data = parameter.scope, 0
					if value == nil and finished and scope == "async" then
						-- What it calls when it's done, see library.call.
						pointer, data = finished.pointer, finished.id
					elseif value == nil then
						if not parameter.may_be_null then wrong(parameter.name .. " is missing") end
						pointer = NULL
					else
						local own = make_callback(type_, value, scope, parameter.name)
						pointer = ffi.cast("void *", own.pointer)
						data = address(pointer)
						if scope == "call" or scope == "" then short[#short + 1] = own end
						if parameter.destroy >= 0 then waiting_for_end[data] = own end
					end
					if parameter.data >= 0 then after[parameter.data + 1] = ffi.cast("void *", data) end
					if parameter.destroy >= 0 and value ~= nil then after[parameter.destroy + 1] = destroyer() end
				elseif value == nil then
					if not (parameter.may_be_null or parameter.is_optional) then wrong(parameter.name .. " is missing, and has to be a " .. (type_.name ~= "" and type_.name or type_.tag)) end
					pointer = C_TYPES[type_.tag] and not type_.is_pointer and 0 or NULL
					count = 0
				else
					pointer, count = to_c(type_, value, parameter.name, parameter.gives, keep)
				end
				if type_.tag == "array" and type_.length >= 0 then lengths[type_.length + 1] = count or 0 end
			end
			arguments[index + offset] = pointer
		end
		for index, parameter in ipairs(fn.parameters) do
			local type_ = parameter.type
			if plan.hidden[index] == "length" then arguments[index + offset] = lengths[index] or 0 end
			if after[index] then arguments[index + offset] = after[index] end
			if parameter.is_out then
				local entry = type_.tag == "interface" and entry_of(type_.name)
				local place
				if parameter.is_place and entry and (entry.kind == "struct" or entry.kind == "union") then
					place = ffi.cast("char *", G.g_malloc0(entry.size))
					places[index] = { memory = place, entry = entry }
				elseif parameter.is_place and type_.tag == "array" then
					local room = type_.count
					if type_.length >= 0 then
						local own = fn.parameters[type_.length + 1]
						-- How much there is room for, which the program says by the length, if the function takes one.
						room = own.is_in and tonumber(given[#plan.given + 1] or 0) or 0
						if room == 0 then room = 65536 end
						lengths[type_.length + 1] = room
						if not own.is_out then arguments[type_.length + 1 + offset] = room end
					end
					local c = ffi.typeof(element(type_.of[1]) or "uint8_t")
					place = ffi.new(ffi.typeof("$ [?]", c), room + 1)
					places[index] = { memory = place, is_array = true, room = room }
				else
					local c = c_type_of(type_, true)
					place = ffi.new(ffi.typeof("$ [1]", ffi.typeof(c == "void" and "void *" or c)))
					if arguments[index + offset] ~= nil then place[0] = arguments[index + offset] end
					places[index] = { memory = place }
				end
				arguments[index + offset] = ffi.cast("void *", place)
			elseif arguments[index + offset] == nil then
				arguments[index + offset] = 0
				if c_type_of(type_, false) == "void *" then arguments[index + offset] = NULL end
			end
		end
		-- Lengths that C also writes.
		for index in pairs(lengths) do
			if places[index] then places[index].memory[0] = lengths[index] end
		end
		local count, trouble_ = #fn.parameters + offset, nil
		if fn.can_fail then
			trouble_ = ffi.new("ApartError *[1]")
			count = count + 1
			arguments[count] = ffi.cast("void *", trouble_)
		end
		local result = plan.fn(unpack(arguments, 1, count))
		for _, own in ipairs(short) do unused[#unused + 1] = own end
		if fn.can_fail then raise(trouble_, fn.symbol .. " failed") end

		-- What a library says of its failures without GError, see library_process/library_metadata.lua.
		local own = space_name_of[fn] and outside.kinds[space_name_of[fn]] and outside.kinds[space_name_of[fn]].fails
		if own and not library.is_asking and (fn.result.tag == "int32" and result < 0 or fn.result.tag == "interface" and c_type_of(fn.result) == "void *" and result == NULL) then
			library.is_asking = true
			local ok, said = pcall(function() return library.ask(own.text)[1] end)
			library.is_asking = false
			local text = ok and type(said) == "string" and said:gsub("%s+$", "") or ""
			fail("failed", text ~= "" and text or fn.symbol .. " failed, and doesn't say why", space_name_of[fn], tonumber(fn.result.tag == "int32" and result or 0))
		end

		local results = {}
		local function count_of(type_)
			if type_.length < 0 then return nil end
			local place = places[type_.length + 1]
			return place and tonumber(place.memory[0]) or lengths[type_.length + 1]
		end
		local is_void = fn.result.tag == "void" and not fn.result.is_pointer
		if not is_void and not (fn.can_fail and fn.result.tag == "boolean") then
			results[1] = from_c(fn.result, result, fn.result_is_given, fn.result_container_is_given, count_of(fn.result), instance)
			local thing = type(results[1]) == "table" and results[1].discriminator == "thing" and things[results[1].id]
			-- Whether C keeps what it was given isn't always said, so what it made keeps it.
			if thing and #keep > 0 then thing.keeps = { thing.keeps, keep } end
		end
		for index, parameter in ipairs(fn.parameters) do
			local place = places[index]
			if place and plan.hidden[index] ~= "length" then
				if place.entry then
					local name = name_of(place.entry)
					if name == "GObject.Value" then
						results[#results + 1] = from_value(ffi.cast("ApartValue *", place.memory))
						if tonumber(ffi.cast("ApartValue *", place.memory).type) ~= 0 then G.g_value_unset(ffi.cast("ApartValue *", place.memory)) end
						G.g_free(place.memory)
					else
						results[#results + 1] = wrap(ffi.cast("void *", place.memory), name, G.g_free)
					end
				elseif place.is_array then
					local many = count_of(parameter.type) or place.room
					results[#results + 1] = from_c(parameter.type, place.memory, false, false, math.min(many, place.room))
				else
					results[#results + 1] = from_c(parameter.type, place.memory[0], parameter.gives, parameter.gives_container, count_of(parameter.type), instance)
				end
			end
		end
		return results, stop, keep
	end

	-- A list, a text or data where a struct is wanted: the type's own function that makes one of just that, or nil.
	function library.make(entry, value)
		if type(value) ~= "string" and not (type(value) == "table" and value.discriminator == "items") then return nil end
		for _, fn in ipairs(entry.functions) do
			if not fn.is_method and fn.result.tag == "interface" and fn.result.name == name_of(entry) then
				local plan = signature(fn, false)
				local only = #plan.given == 1 and fn.parameters[plan.given[1]].type
				if not plan.why and only and (only.tag == "array" or type(value) == "string" and only.tag == "utf8") then return invoke(fn, nil, { value })[1] end
			end
		end
		return nil
	end

	-- name: "Vips.Image.new_from_file" or "GLib.get_host_name". Also a method that the type of its first value has from another.
	local function find(name)
		local type_name, method = name:match("^([^.]+%.[^.]+)%.(.+)$")
		if not type_name then
			local entry = entry_of(name)
			if not entry or not entry.functions[1] or entry.kind ~= "function" then return nil end
			return entry.functions[1], nil
		end
		local entry = entry_of(type_name)
		local seen = {}
		local function search(one)
			if not one or seen[one] then return nil end
			seen[one] = true
			if functions_by_name[one][method] then return functions_by_name[one][method], one end
			for _, interface in ipairs(one.interfaces) do
				local fn, owner = search(entry_of(interface))
				if fn then return fn, owner end
			end
			return search(entry_of(one.parent))
		end
		return search(entry)
	end

	function library.ask(name, ...)
		return (invoke(find(name), nil, { ... }))
	end

	local function pspec(thing, name)
		if not thing.key then return nil end
		local spec = G.g_object_class_find_property(ffi.cast("void **", thing.pointer)[0], name)
		return spec ~= NULL and spec or nil
	end

	local function get(thing, name)
		local spec = pspec(thing, name)
		if spec then
			if spec.flags % 2 == 0 then fail("impossible", name .. " can't be read") end
			local value = ffi.new("ApartValue")
			G.g_value_init(value, spec.value_type)
			G.g_object_get_property(thing.pointer, name, value)
			local result = from_value(value)
			G.g_value_unset(value)
			return result
		end
		local entry = entry_of(thing.type)
		for _, field in ipairs(entry and entry.fields or {}) do
			if field.name == name then
				if not field.is_readable or field.bits > 0 then fail("impossible", name .. " can't be read") end
				local why = trouble(field.type, true, 0)
				if why then fail("impossible", name .. " can't be read: " .. why) end
				local c, inner = element(field.type)
				local at = ffi.cast("char *", thing.pointer) + field.offset
				if inner then return wrap(ffi.cast("void *", at), name_of(inner), nil, thing) end
				return from_c(field.type, ffi.cast(ffi.typeof("$ *", ffi.typeof(c or "void *")), at)[0], false, false, nil, thing)
			end
		end
		wrong("a " .. thing.type .. " has no " .. name)
	end

	local function set(thing, name, value)
		local spec = pspec(thing, name)
		if not spec then wrong("a " .. thing.type .. " has no " .. name .. " that can be set") end
		-- G_PARAM_WRITABLE, G_PARAM_CONSTRUCT_ONLY
		if spec.flags % 4 < 2 or spec.flags % 16 >= 8 then fail("impossible", name .. " can't be set") end
		local keep = {}
		G.g_object_set_property(thing.pointer, name, to_value(value, tonumber(spec.value_type), name, keep))
	end

	local function new(name, fields)
		local gtype = gtype_named(name)
		if not (tonumber(G.g_type_fundamental(gtype)) == F.OBJECT) then wrong("a " .. name .. " is made by a function of its own") end
		-- G_TYPE_FLAG_ABSTRACT
		if G.g_type_test_flags(gtype, 16) ~= 0 then fail("impossible", name .. " is only what others are made from") end
		local class = G.g_type_class_ref(gtype)
		local names, count, keep = {}, 0, {}
		for one in pairs(fields) do names[#names + 1] = one end
		local texts, list = ffi.new("const char *[?]", #names + 1), ffi.new("ApartValue[?]", #names + 1)
		for _, one in ipairs(names) do
			local spec = G.g_object_class_find_property(class, one)
			if spec == NULL then wrong("a " .. name .. " has no " .. one) end
			keep[#keep + 1] = to_value(fields[one], tonumber(spec.value_type), one, keep)
			texts[count], list[count] = one, keep[#keep]
			count = count + 1
		end
		local object = G.g_object_new_with_properties(gtype, count, texts, list)
		G.g_type_class_unref(class)
		-- One that is floating is ours all the same.
		if G.g_object_is_floating(object) ~= 0 then G.g_object_ref_sink(object) end
		return wrap_object(object, true)
	end

	-- What a program can ask besides the library's own functions. Names in brackets can't be functions of C.
	local OWN = {
		["(get)"] = function(v) return { get(thing_of(v[1], "the first"), v[2]) } end,
		["(set)"] = function(v) set(thing_of(v[1], "the first"), v[2], v[3]) return {} end,
		["(new)"] = function(v) return { new(v[1], v[2] and v[2].fields or {}) } end,
		["(watch)"] = function(v)
			local thing = thing_of(v[1], "the first")
			if not thing.key then wrong("a " .. thing.type .. " doesn't send any signals") end
			local id, detail = ffi.new("uint32_t[1]"), ffi.new("uint32_t[1]")
			if G.g_signal_parse_name(v[2], ffi.cast("size_t **", thing.pointer)[0][0], id, detail, 1) == 0 then wrong("a " .. thing.type .. " has no signal " .. tostring(v[2])) end
			return { tonumber(G.g_signal_connect_closure(thing.pointer, v[2], library.closure(v[3], "the last"), 0)) }
		end,
		["(unwatch)"] = function(v) G.g_signal_handler_disconnect(thing_of(v[1], "the first").pointer, v[2]) return {} end,
		["(is a)"] = function(v)
			local thing = thing_of(v[1], "the first")
			return { thing.key ~= nil and G.g_type_check_instance_is_a(thing.pointer, gtype_named(v[2])) ~= 0 or thing.type == v[2] }
		end,
		-- What was made from a type, also what no typelib has, as libraries make types while they run.
		["(kinds)"] = function(v)
			local names = {}
			local function add(gtype)
				local count = ffi.new("uint32_t[1]")
				local list = G.g_type_children(gtype, count)
				for index = 0, count[0] - 1 do
					names[#names + 1] = text_of(G.g_type_name(list[index]))
					add(list[index])
				end
				G.g_free(list)
			end
			add(gtype_named(v[1]))
			return { { discriminator = "items", items = names } }
		end,
		-- What an object or a type has, as it is now. Also for types that no typelib has.
		["(describe)"] = function(v)
			local gtype = type(v[1]) == "string" and gtype_named(v[1]) or tonumber(ffi.cast("size_t **", thing_of(v[1], "the first").pointer)[0][0])
			local class = G.g_type_class_ref(gtype)
			local properties, signals, count = {}, {}, ffi.new("uint32_t[1]")
			if tonumber(G.g_type_fundamental(gtype)) == F.OBJECT then
				local list = G.g_object_class_list_properties(class, count)
				for index = 0, count[0] - 1 do
					local spec = list[index]
					properties[text_of(spec.name)] = { discriminator = "fields", fields = { type = text_of(G.g_type_name(spec.value_type)), text = text_of(G.g_param_spec_get_blurb(spec)) or "",
						flags = spec.flags, can_read = spec.flags % 2 == 1, can_set = spec.flags % 4 >= 2, only_when_made = spec.flags % 16 >= 8 } }
				end
				G.g_free(list)
			end
			local at = gtype
			while at ~= 0 do
				local list = G.g_signal_list_ids(at, count)
				for index = 0, count[0] - 1 do
					local query = ffi.new("ApartQuery")
					G.g_signal_query(list[index], query)
					local types = {}
					for i = 0, query.count - 1 do types[i + 1] = text_of(G.g_type_name(query.types[i])) end
					signals[text_of(query.name)] = { discriminator = "items", items = types }
				end
				G.g_free(list)
				at = tonumber(G.g_type_parent(at))
			end
			G.g_type_class_unref(class)
			return { { discriminator = "fields", fields = { properties = { discriminator = "fields", fields = properties }, signals = { discriminator = "fields", fields = signals } } } }
		end,
	}

	local finishing, finish_pointer = {}, nil
	function library.call(id, name, given, done)
		sweep()
		local own = OWN[name]
		if own then return done(own(given)) end
		local fn, owner = find(name)
		if not fn then wrong("there's no function " .. name) end
		local instance = nil
		if fn.is_method then
			local values_ = {}
			for index = 2, #given do values_[index - 1] = given[index] end
			instance = thing_of(given[1], "the first")
			-- As any parameter is looked at.
			to_c({ tag = "interface", name = name_of(owner), of = {} }, given[1], "the first", false, {})
			given = values_
		end
		-- What only starts something, and says later that it's done: the answer is what it has then.
		local finish = name:match("_async$") and find((name:gsub("_async$", "_finish"))) or name:match("[^_]$") and find(name .. "_finish")
		local callback = nil
		for _, parameter in ipairs(fn.parameters) do
			if parameter.scope == "async" and parameter.type.name == "Gio.AsyncReadyCallback" then callback = parameter end
		end
		local plan = signature(fn, instance ~= nil)
		local gives_own = false
		for _, value in ipairs(given) do gives_own = gives_own or type(value) == "table" and value.discriminator == "hearer" end
		if not finish or not callback or gives_own or plan.why then
			local results, stop = invoke(fn, instance, given)
			return done(results), stop
		end
		finish_pointer = finish_pointer or ffi.cast("void (*)(void *, void *, void *)", function(_, result, data)
			local waiting = finishing[address(data)]
			finishing[address(data)] = nil
			local ok, why = pcall(function() waiting(result) end)
			if not ok then no_error(why) end
		end)
		-- The number of the call is the callback's data.
		finishing[id] = function(result)
			local ok, results = pcall(function()
				local thing = wrap_object(result, false)
				local values_ = { thing }
				local got = invoke(finish, finish.is_method and instance or nil, values_)
				library.drop(thing.id)
				return got
			end)
			done(ok and results or nil, not ok and results or nil)
		end
		-- keep: what C may use until it's done.
		local ok, results, stop, keep = pcall(invoke, fn, instance, given, { pointer = ffi.cast("void *", finish_pointer), id = id })
		if not ok then
			finishing[id] = nil
			error(results, 0)
		end
		local inner = finishing[id]
		finishing[id] = inner and function(result)
			inner(result)
			keep = nil
		end
		return nil, stop
	end

	-- What the typelib says of a name: a namespace, a type or a function.
	local function type_text(type_)
		if type_.tag == "interface" then return type_.name end
		local inside = {}
		for index, of in ipairs(type_.of) do inside[index] = type_text(of) end
		if type_.tag == "void" and type_.is_pointer then return "address" end
		return type_.tag .. (#inside > 0 and "(" .. table.concat(inside, ", ") .. ")" or "")
	end
	local function items(list) return { discriminator = "items", items = list } end
	local function describe_function(fn, instance)
		local plan = signature(fn, instance)
		local takes, gives = {}, {}
		for _, index in ipairs(plan.given) do
			local parameter = fn.parameters[index]
			takes[#takes + 1] = { discriminator = "fields", fields = { name = parameter.name, type = type_text(parameter.type), may_be_nil = parameter.may_be_null } }
		end
		if (fn.result.tag ~= "void" or fn.result.is_pointer) and not (fn.can_fail and fn.result.tag == "boolean") then
			gives[1] = { discriminator = "fields", fields = { name = "result", type = type_text(fn.result), may_be_nil = fn.result_may_be_null } }
		end
		for index, parameter in ipairs(fn.parameters) do
			if parameter.is_out and not plan.hidden[index] then gives[#gives + 1] = { discriminator = "fields", fields = { name = parameter.name, type = type_text(parameter.type), may_be_nil = parameter.may_be_null } } end
		end
		return { discriminator = "fields", fields = { takes = items(takes), gives = items(gives), can_fail = fn.can_fail, on_a_thing = instance or false, is_old = fn.is_deprecated, why_not = plan.why or "" } }
	end
	function library.describe(name)
		local fields = {}
		if spaces[name] then
			for one, entry in pairs(spaces[name].entries) do fields[one] = entry.kind end
			return { discriminator = "fields", fields = fields }
		end
		local fn = find(name)
		if fn then return describe_function(fn, fn.is_method) end
		local entry = entry_of(name)
		if not entry then wrong("there's no " .. name) end
		local functions, properties, signals, known = {}, {}, {}, {}
		for _, one in ipairs(entry.functions) do functions[one.name] = describe_function(one, one.is_method) end
		for _, one in ipairs(entry.properties) do properties[one.name] = { discriminator = "fields", fields = { type = type_text(one.type), can_read = one.is_readable, can_set = one.is_writable and not one.is_construct_only } } end
		for _, one in ipairs(entry.signals) do signals[one.name] = describe_function(one, true) end
		for one, value in pairs(entry.values) do known[one] = value end
		for _, one in ipairs(entry.fields) do fields[one.name] = type_text(one.type) end
		return { discriminator = "fields", fields = { kind = entry.kind, parent = entry.parent, interfaces = items(entry.interfaces), functions = { discriminator = "fields", fields = functions },
			properties = { discriminator = "fields", fields = properties }, signals = { discriminator = "fields", fields = signals }, values = { discriminator = "fields", fields = known }, fields = { discriminator = "fields", fields = fields } } }
	end

	-- For counting: all functions, each with what stands in its way or nil. Calls nothing.
	function library.each(name, visit)
		for _, entry in pairs(spaces[name].entries) do
			for _, fn in ipairs(entry.functions) do
				local why = signature(fn, fn.is_method).why
				if not why and not symbol(fn.symbol) then why = "the library has no such function" end
				visit(fn, why, entry)
			end
		end
	end
	library.spaces = spaces

	function library.load(name, version, path)
		load(name .. "-" .. version, path)
		-- Most typelibs' libraries bring it along.
		if not symbol("g_object_ref") then order[#order + 1] = open("libgobject-2.0.so.0") end
		for _, group in ipairs({ GLIB, GOBJECT }) do
			for one, c in pairs(group) do G[one] = ffi.cast(c, symbol(one) or fail("missing", "GLib has no " .. one)) end
		end
		local cancel = symbol("g_cancellable_cancel")
		if cancel then
			G.g_cancellable_new = ffi.cast("void *(*)(void)", symbol("g_cancellable_new"))
			G.g_cancellable_cancel = ffi.cast("void (*)(void *)", cancel)
		end
		outside.lock()
		for space, own in pairs(outside.kinds) do
			for _, start in ipairs(spaces[space] and own.start or {}) do library.ask(unpack(start)) end
		end
		return true
	end

	-- Lets the library work until there is something to read at fd, or for so many ms (-1: without an end).
	local polls, priority, wait = ffi.new("ApartPoll[?]", 256), ffi.new("int[1]"), ffi.new("int[1]")
	function library.step(fd, ms)
		sweep()
		local context = G.g_main_context_default()
		G.g_main_context_acquire(context)
		G.g_main_context_prepare(context, priority)
		local count = G.g_main_context_query(context, priority[0], wait, polls, 255)
		if count > 255 then count = 255 end
		polls[count].fd, polls[count].events, polls[count].revents = fd, 1, 0
		local most = wait[0]
		if most < 0 or ms >= 0 and ms < most then most = ms end
		C.apart_poll(polls, count + 1, most)
		local is_heard = polls[count].revents ~= 0
		if G.g_main_context_check(context, priority[0], polls, count) ~= 0 then G.g_main_context_dispatch(context) end
		return is_heard
	end

	return library
end
