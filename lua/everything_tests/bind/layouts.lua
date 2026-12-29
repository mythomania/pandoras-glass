-- Writes C that compares what lua/bind reads from the headers with what a compiler makes of them: each function's type,
-- each struct's size and offsets, and each constant. The compiler complains about whatever differs.
--
--   luajit lua/everything_tests/bind/run.lua layouts <libc or harfbuzz> <x86_64 or aarch64> <file to write> [header ...]
--
-- Headers: instead of those of the library. `long long` is read as `long`, which is the same on these platforms, but the
-- compiler complains about it; lua/everything_tests/bind/one.lua knows that.
local outside = ...
local name, architecture, path = outside.arguments[1], outside.arguments[2], outside.arguments[3]
local expressions = require("bind.expressions")
local entry = {}
for key, value in pairs(require("bind.libraries")(outside.root .. "/")[name]) do
	entry[key] = value
end
entry.claims = {}
if outside.arguments[4] then
	entry.headers = {}
	for index = 4, #outside.arguments do
		entry.headers[index - 3] = outside.arguments[index]
	end
end
local library, trouble = require("bind.library")(entry, outside.read, "linux-" .. architecture)
if not library then
	outside.print(trouble.file .. ": " .. trouble.message)
	outside.exit(false)
end
local header = library.header
local resolve = expressions.resolve

local lines = {}
local function add(format, ...)
	lines[#lines + 1] = format:format(...)
end
for name, value in pairs(entry.defines) do
	add("#undef %s\n#define %s %s", name, name, value)
end
for _, one in ipairs(entry.headers) do
	add("#include <%s>", one)
end
add("#include <stddef.h>")
add("#define SAME(name, test) _Static_assert(test, name);")

-- The type as C, around `inner`; nil if it has no name.
local INTEGERS = { [1] = "char", [2] = "short", [4] = "int", [8] = "long" }
local function text_of(type, inner)
	local kind = type.kind
	local const = type.const and "const " or ""
	if kind == "name" then
		return const .. type.name .. " " .. inner
	elseif kind == "void" then
		return const .. "void " .. inner
	elseif kind == "boolean" then
		return const .. "_Bool " .. inner
	elseif kind == "integer" then
		local sign = type.name == "char" and "" or type.unsigned and "unsigned " or "signed "
		return const .. sign .. INTEGERS[type.size] .. " " .. inner
	elseif kind == "float" then
		return const .. (type.size == 4 and "float " or type.size == 8 and "double " or "long double ") .. inner
	elseif kind == "record" or kind == "enum" then
		return not type.record.tag:find("without") and const .. type.record.tag .. " " .. inner or nil
	elseif kind == "pointer" then
		local to = type.to
		local own = "*" .. const .. inner
		return text_of(to, (to.kind == "function" or to.kind == "array") and "(" .. own .. ")" or own)
	elseif kind == "array" then
		return text_of(type.to, inner .. "[" .. (type.count and ("%d"):format(type.count) or "") .. "]")
	elseif kind == "function" then
		local params = {}
		for index, param in ipairs(type.params) do
			local text = text_of(param.type, "")
			if not text then
				return nil
			end
			params[index] = text
		end
		if type.variadic then
			params[#params + 1] = "..."
		end
		return text_of(type.to, inner .. "(" .. (#params > 0 and table.concat(params, ", ") or "void") .. ")")
	end
	return nil
end

local counts = { functions = 0, structs = 0, offsets = 0, constants = 0 }
for own_name, fn in pairs(header.functions) do
	local text = text_of(fn.type, "(*)")
	if text then
		counts.functions = counts.functions + 1
		add("SAME(\"%s\", __builtin_types_compatible_p(__typeof__(&(%s)), %s))", own_name, own_name, text)
	end
end

local function add_struct(own_name, record)
	if record.is_enum or not record.is_complete or record.trouble then
		return
	end
	counts.structs = counts.structs + 1
	add("SAME(\"%s\", sizeof(%s) == %d && _Alignof(%s) == %d)", own_name, own_name, record.size, own_name, record.align)
	local function add_fields(inner, base)
		for _, field in ipairs(inner.fields) do
			if field.name and not field.bits then
				counts.offsets = counts.offsets + 1
				add("SAME(\"%s.%s\", offsetof(%s, %s) == %d)", own_name, field.name, own_name, field.name, base + field.offset)
			elseif not field.name and field.type.record then
				add_fields(field.type.record, base + field.offset)
			end
		end
	end
	add_fields(record, 0)
end
for tag, record in pairs(header.records) do
	if not tag:find("without") then
		add_struct(tag, record)
	end
end
for own_name, type in pairs(header.typedefs) do
	local target = resolve(type)
	if target.kind == "record" then
		add_struct(own_name, target.record)
	elseif target.kind == "integer" then
		add("SAME(\"%s\", sizeof(%s) == %d && ((%s) -1 > 0) == %d)", own_name, own_name, target.size, own_name,
			target.unsigned and 1 or 0)
	end
end

-- An enum's constants have a type that depends on the compiler.
local function add_constant(own_name, is_macro)
	local value = header:constant(own_name)
	if value and value.kind == "integer" then
		counts.constants = counts.constants + 1
		add("SAME(\"%s\", (unsigned long) (%s) == 0x%08x%08xull && (sizeof(%s) == %d || %d))", own_name, own_name, value.hi,
			value.lo, own_name, value.bits / 8, is_macro and 0 or 1)
	end
end
for own_name in pairs(header.macros) do
	add_constant(own_name, not header.constants[own_name])
end
for own_name in pairs(header.constants) do
	if not header.macros[own_name] then
		add_constant(own_name)
	end
end
outside.write(path, table.concat(lines, "\n") .. "\n")
outside.print(("%s, %s: %d functions, %d structs with %d offsets, %d constants"):format(name, architecture, counts.functions,
	counts.structs, counts.offsets, counts.constants))
