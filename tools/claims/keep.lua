-- Derives everything that can be called from a library, for lua/bind/kept.lua, into data/c/kept:
--
--   bin/luajit tools/claims/keep.lua
--
-- Needed after each change of a header, a claim, a library, or lua/bind. tests/bind_test.lua says when it was forgotten.
--
--   bin/luajit tools/claims/keep.lua compare       only says whether they would be the same
--
-- For a library of one's own: returns function(root, modules, core, entry, architecture, path, read) -> the text. core: of
-- lua/bind; path: of the library's file, or nil for the C library
local function sorted(map)
	local keys = {}
	for key in pairs(map) do
		keys[#keys + 1] = key
	end
	table.sort(keys)
	return keys
end

local function make(root, modules, core, entry, architecture, path, read)
	local wrappers = modules.require("bind.wrappers")
	local inputs = {}
	local library, trouble = modules.require("bind.library")(entry, function(name)
		inputs[name] = true
		return read(name)
	end, architecture)
	assert(library, trouble and trouble.file .. ": " .. trouble.message)
	for _, name in ipairs({ "cells", "checks", "claims", "comments", "core", "declarations", "derive", "expressions", "integers", "kept",
		"library", "plan", "preprocess", "records", "tokens", "wrappers" }) do
		inputs[root .. "lua/bind/" .. name .. ".lua"] = true
	end
	inputs[root .. "tools/claims/keep.lua"] = true
	local lines = { "Made by tools/claims/keep.lua. docs/c.md, \"What is kept between starts\"" }
	local function add(...)
		lines[#lines + 1] = table.concat({ ... })
	end
	add("version ", entry.version)
	add("entry ", modules.require("bind.kept").describe(entry, architecture))
	local file = ""
	if path then
		local opened = assert(core.open(path, entry.name), path)
		file = opened.digest
		-- What is kept isn't asked for its version any more, so that has to be right here. The library can be for another
		-- architecture, so it isn't run: what it would say has to be in it.
		local known = (entry.builds[architecture] or {})[file]
		local name, before = library:teller()
		local says = name and before .. (entry.version:match(" (.*)$") or "") .. "\0"
		if known ~= entry.version and not (says and opened.bytes():find(says, 1, true)) then
			error(path .. " doesn't say that it is " .. entry.version, 0)
		end
		opened.close()
	else
		for build, version in pairs(entry.builds[architecture]) do
			assert(version == entry.version)
			file = build
		end
	end
	add("file ", file)
	for _, name in ipairs(sorted(inputs)) do
		local digest = core.digest(name)
		assert(name:sub(1, #root) == root, name)
		add("input ", digest == "" and "-" or digest, " ", name:sub(#root + 1))
	end

	local names = {}
	for name in pairs(library.header.functions) do
		names[name] = true
	end
	for _, claim in ipairs(library.claims) do
		if claim.subject:find(".", 1, true) then
			names[claim.subject] = true
		end
	end
	local texts, needs, constants = {}, {}, {}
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
		local list = {}
		for _, text in ipairs(own.declarations) do
			local label = text:match("@([%w_]+)")
			note("declare", label, text)
			list[#list + 1] = "declare " .. label .. ";"
		end
		local kinds = {}
		for key, kind in pairs(own.kinds) do
			kinds[key] = kind.is_number and "number" or "address"
		end
		for _, one in ipairs({ { "layout", own.layouts }, { "kind", kinds }, { "release", own.releases },
			{ "empty", own.empties } }) do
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
			elseif derived.strings[name] and not derived.strings[name]:find("\n", 1, true) then
				constants[#constants + 1] = "string " .. name .. "\t" .. derived.strings[name]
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
	return table.concat(lines, "\n") .. "\n\n" .. table.concat(body) .. "\n" .. table.concat(constants, "\n") .. "\n"
end

if not arg or not arg[0]:find("keep%.lua$") then
	return make
end

local ROOT = arg[0]:match("^(.*)/tools/claims/[^/]*$") or "."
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
for name, entry in pairs(libraries) do
	for _, architecture in ipairs({ "x86_64", "aarch64" }) do
		local path = name ~= "libc" and ROOT .. "/native/linux-" .. architecture .. "/lib" .. name .. ".so" or nil
		local text = make(ROOT .. "/", modules, core, entry, architecture, path, read)
		local target = entry.kept:gsub("ARCH", architecture)
		if arg[1] == "compare" then
			assert(text == read(target), target .. " would be another")
		else
			local file = assert(io.open(target, "wb"))
			file:write(text)
			file:close()
		end
		print(target, #text)
	end
end
