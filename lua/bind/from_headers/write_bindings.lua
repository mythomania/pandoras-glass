-- Derives everything that can be called from a library, for lua/bind/binding_cache.lua, into data/c/kept, and its types, for the type
-- checker, into lua/c:
--
--   bin/luajit lua/bind/from_headers/write_bindings.lua
--
-- Needed after each change of a header, a claim, a library, or lua/bind. lua/pdog_tests/bind_test.lua says when it was forgotten.
--
--   bin/luajit lua/bind/from_headers/write_bindings.lua compare       only says whether they would be the same
--   bin/luajit lua/bind/from_headers/write_bindings.lua why <library> <function>...       says what is missing to call these
--
-- For a library of one's own: returns make and make_types. make(root, modules, core, entry, platform, path, read) ->
-- the text to keep, a Shape. core: of lua/bind; path: of the library's file, or nil for the C library
-- make_types(entry, shapes) -> the file of types. shapes: one for each platform
--   A Shape has what the types are made from: signatures and texts are call_plan_builder.lua's, constants: { [name] = value }
local function sorted(map)
	local keys = {}
	for key in pairs(map) do
		keys[#keys + 1] = key
	end
	table.sort(keys)
	return keys
end

local function make(root, modules, core, entry, platform, path, read)
	local wrappers = modules.require("bind.wrappers")
	local inputs = {}
	local library, trouble = modules.require("bind.library")(entry, function(name)
		inputs[name] = true
		return read(name)
	end, platform)
	assert(library, trouble and trouble.file .. ": " .. trouble.message)
	for _, name in ipairs({ "lifetimes", "argument_checks", "claims", "comments", "core", "declarations", "call_plan_builder", "binding_generator", "expressions", "fields", "handle_ids", "integers", "binding_cache",
		"library", "struct_calling_convention", "call_plan", "c_platform", "preprocess", "raw", "raw_linux", "raw_windows", "records", "tokens", "wrappers" }) do
		inputs[root .. "lua/bind/" .. name .. ".lua"] = true
	end
	inputs[root .. "lua/bind/from_headers/write_bindings.lua"] = true
	local lines = { "Made by lua/bind/from_headers/write_bindings.lua. docs/c.md, \"What is kept between starts\"" }
	local function add(...)
		lines[#lines + 1] = table.concat({ ... })
	end
	add("version ", entry.version)
	add("entry ", modules.require("bind.binding_cache").describe(entry, platform))
	local file = ""
	if path then
		local opened = assert(core.open(path, entry.name), path)
		file = opened.digest
		-- What is kept isn't asked for its version any more, so that has to be right here. The library can be for another
		-- platform, so it isn't run: what it would say has to be in it.
		local known = (entry.builds[platform] or {})[file]
		local teller = library:teller()
		local says = teller and teller.before .. (entry.version:match(" (.*)$") or "") .. "\0"
		if known ~= entry.version and not (says and opened.bytes():find(says, 1, true)) then
			error(path .. " doesn't say that it is " .. entry.version, 0)
		end
		opened.close()
	else
		for build, version in pairs(assert(entry.builds[platform], entry.name)) do
			assert(version == entry.version)
			file = build
		end
	end
	add("file ", file)
	local also = entry.also and entry.also[platform]
	if also then
		add("also ", table.concat(also, " "))
	end
	for _, name in ipairs(sorted(inputs)) do
		local digest = core.digest(name)
		assert(name:sub(1, #root) == root, name)
		add("input ", digest == "" and "-" or digest, " ", name:sub(#root + 1))
	end

	local names = {}
	for _, name in ipairs(library:names()) do
		names[name] = true
	end
	local texts, needs, constants = {}, {}, {}
	local shape = { signatures = {}, texts = {}, constants = {} }
	local function note(kind, name, text)
		local key = kind .. " " .. name
		assert(not texts[key] or texts[key] == text, key)
		texts[key] = text
	end
	local function keep(name)
		-- Alone, so that everything it needs is there, and nothing else.
		local derived = library:derive({ name })
		if #derived.missing > 0 then
			return {}
		end
		local own = wrappers.describe(derived.library)
		for _, part in ipairs({ "signatures", "texts" }) do
			for key, text in pairs(derived[part]) do
				shape[part][key] = text
			end
		end
		local list = {}
		for _, text in ipairs(own.declarations) do
			local label = modules.require("bind.binding_cache").label(text)
			note("declare", label, text)
			list[#list + 1] = "declare " .. label .. ";"
		end
		local kinds = {}
		for key, kind in pairs(own.kinds) do
			kinds[key] = kind.is_number and "number" or "address"
		end
		local ids = {}
		for key, id in pairs(own.ids) do
			ids[key] = table.concat({ id.type, id.struct, id.size, id.check }, " ")
		end
		for _, one in ipairs({ { "id", ids }, { "layout", own.layouts }, { "kind", kinds }, { "release", own.releases },
			{ "empty", own.empties }, { "start", own.starts } }) do
			for _, key in ipairs(sorted(one[2])) do
				note(one[1], key, one[2][key])
				list[#list + 1] = one[1] .. " " .. key .. ";"
			end
		end
		if own.calls[name] then
			note("call", name, own.calls[name])
		end
		needs[name] = table.concat(list)
		return own.layouts
	end
	for _, name in ipairs(sorted(names)) do
		for layout in pairs(keep(name)) do
			if not needs[layout] then
				keep(layout)
			end
		end
	end
	for name in pairs(library.header.macros) do
		names[name] = true
	end
	for name in pairs(library.header.constants) do
		names[name] = true
	end
	for _, name in ipairs(sorted(names)) do
		if not library.header.functions[name] and not needs[name] and not name:find("^_") and not name:find(".", 1, true) then
			local derived = library:derive({ name })
			if #derived.missing > 0 then
				-- Not every macro is a value.
			elseif derived.constants[name] then
				constants[#constants + 1] = ("constant %s\t%.17g"):format(name, derived.constants[name])
				shape.constants[name] = derived.constants[name]
			elseif derived.strings[name] and not derived.strings[name]:find("\n", 1, true) then
				constants[#constants + 1] = "string " .. name .. "\t" .. derived.strings[name]
				shape.constants[name] = derived.strings[name]
			end
		end
	end
	for name in ("Bytes Int16s UInt16s Int32s UInt32s Int64s UInt64s Floats Doubles"):gmatch("%S+") do
		needs[name] = ""
	end
	for _, name in ipairs(sorted(needs)) do
		add("needs ", name, "\t", needs[name])
	end
	local body, offset = {}, 0
	for _, key in ipairs(sorted(texts)) do
		local text = texts[key]
		if key:find("^call ") or key:find("^layout ") then
			add(key, "\t", offset, " ", #text)
			body[#body + 1] = text .. "\n"
			offset = offset + #text + 1
		else
			add(key, "\t", text)
		end
	end
	add("values ", offset)
	return table.concat(lines, "\n") .. "\n\n" .. table.concat(body) .. "\n" .. table.concat(constants, "\n") .. "\n", shape
end

-- What is the same everywhere, so that a program that fits these types fits on each platform.
local function make_types(entry, shapes)
	local first = shapes[1]
	local function everywhere(part, name, is_same)
		for _, shape in ipairs(shapes) do
			local other = shape[part][name]
			if other == nil or is_same and other ~= first[part][name] or type(other) ~= type(first[part][name]) then
				return false
			end
		end
		return true
	end
	local lines = { "-- Made by lua/bind/from_headers/write_bindings.lua from the headers and claims of " .. entry.version .. ": the types of all that can be",
		"-- called, and of its constants, for the type checker. Why another function can't be called says",
		"--   bin/luajit lua/bind/from_headers/write_bindings.lua why " .. entry.name .. " <function>...", "--",
		"-- types(library) -> library, as a Library. library: what bind.all gives", "local memory = require(\"bind.memory\")", "" }
	local function add(line)
		lines[#lines + 1] = "--: " .. line
	end
	for name in ("View Bytes Int16s UInt16s Int32s UInt32s Int64s UInt64s Floats Doubles"):gmatch("%S+") do
		add("local " .. name .. " = memory." .. name)
	end
	local fields, makers = {}, {}
	for _, name in ipairs(sorted(first.texts)) do
		if everywhere("texts", name) then
			-- A field of a struct is a line.
			local own = {}
			for line in first.texts[name]:gmatch("[^\n]+") do
				local is_common = true
				for _, shape in ipairs(shapes) do
					is_common = is_common and (("\n" .. shape.texts[name] .. "\n"):find("\n" .. line .. "\n", 1, true) ~= nil)
				end
				if is_common then
					own[#own + 1] = line
				end
			end
			add((table.concat(own, "\n--: ")))
			if first.texts[name]:find("size = Method", 1, true) then
				makers[#makers + 1] = name .. " = Function({ Number }, { " .. name .. " })"
			end
		end
	end
	add("New = { " .. table.concat(makers, ",\n--: \t") .. " }")
	for _, name in ipairs(sorted(first.signatures)) do
		if everywhere("signatures", name, true) then
			fields[#fields + 1] = name:gsub("%.", "_") .. " = " .. first.signatures[name]:gsub("{  }", "{}")
		end
	end
	for _, name in ipairs(sorted(first.constants)) do
		if everywhere("constants", name) then
			-- <stdbool.h> has `true` and `false`, which Lua only takes as a name in quotes.
			local is_word = name == "true" or name == "false"
			fields[#fields + 1] = (is_word and '["' .. name .. '"]' or name) .. " = " .. (type(first.constants[name]) == "number" and "Number" or "String")
		end
	end
	fields[#fields + 1] = "new = New"
	add("Library = { " .. table.concat(fields, ",\n--: \t") .. " }")
	lines[#lines + 1] = "\nreturn function(library)\n\t--: is(library, Library)\n\treturn library\nend\n"
	return table.concat(lines, "\n")
end

if not arg or not arg[0]:find("write_bindings%.lua$") then
	return make, make_types
end

local ROOT = arg[0]:match("^(.*)/lua/bind/from_headers/[^/]*$") or "."
local formatted = loadfile(ROOT .. "/lua/pdog/formatted_text.lua")(ROOT)
local modules = dofile(ROOT .. "/lua/sandbox.lua").modules(ROOT .. "/lua/")
local function read(path)
	local file = io.open(path, "rb")
	local text = file and file:read("*a")
	if file then
		file:close()
	end
	return text
end
local core = modules.require("bind.core")({ ffi = require("ffi"), uncompiled = jit.off, compile = loadstring,
	require = modules.require })
local libraries = modules.require("bind.libraries")(ROOT .. "/")
if arg[1] == "why" then
	local library, trouble = modules.require("bind.library")(assert(libraries[arg[2]], "no such library"), read, (libraries[arg[2]].platforms or { "linux-x86_64" })[1])
	assert(library, trouble and trouble.file .. ": " .. trouble.message)
	local names = { unpack(arg, 3) }
	for _, problem in ipairs(library:problems(library:derive(names), "", {})) do
		print(problem.message)
		for _, place in ipairs(problem.places) do
			print("  " .. (place.text or "see") .. (place.file and "  (" .. place.file .. ")" or ""))
		end
		print("  " .. problem.text)
	end
	return
end
local function put(target, text)
	if arg[1] == "compare" then
		assert(text == read(target), target .. " would be another")
	else
		local file = assert(io.open(target, "wb"))
		file:write(text)
		file:close()
	end
	print(target, #text)
end
for name, entry in pairs(libraries) do
	local shapes = {}
	for _, platform in ipairs(entry.platforms or { "linux-x86_64", "linux-aarch64" }) do
		-- PDFium isn't in native/: lua/bind/libraries.lua has the digests of what pdf.libraries downloads. Nor are webp and avif, which lua/built_from_source/image_encoder_build.lua builds on the person's computer.
		local path = name ~= "libc" and name ~= "windows" and name ~= "pdfium" and name ~= "webp" and name ~= "avif" and ROOT .. "/native/" .. platform .. "/" .. (platform:find("^windows") and name .. ".dll" or "lib" .. name .. ".so") or nil
		local text, shape = make(ROOT .. "/", modules, core, entry, platform, path, read)
		shapes[#shapes + 1] = shape
		put((entry.kept:gsub("PLATFORM", platform)), text)
	end
	put(ROOT .. "/lua/c/" .. name .. ".lua", formatted(make_types(entry, shapes)))
end
