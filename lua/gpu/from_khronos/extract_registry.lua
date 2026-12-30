-- Takes from what Khronos publishes with the headers what write_bindings.lua and rules.lua need for the calls in allowed_calls.lua:
--
--   bin/luajit lua/gpu/from_khronos/extract_registry.lua <directory with vk.xml and validusage.json>
--
-- Writes data/vulkan/registry.lua (commands, structs, constants) and data/vulkan/usage (the rules, each with its id). Only
-- needed when allowed_calls.lua or the version of the headers changes. Both files are published at
-- https://github.com/KhronosGroup/Vulkan-Headers, in registry/, under Apache-2.0 OR MIT.
local ROOT = arg[0]:match("^(.*)/lua/gpu/from_khronos/[^/]*$") or "."
local formatted = loadfile(ROOT .. "/lua/pdog/formatted_text.lua")(ROOT)
local chosen = dofile(ROOT .. "/lua/gpu/from_khronos/allowed_calls.lua")
local directory = assert(arg[1], "the directory of vk.xml is missing"):gsub("/?$", "/")

local function read(path)
	local file = assert(io.open(path, "rb"))
	local text = file:read("*a")
	file:close()
	return text
end
local xml = read(directory .. "vk.xml"):gsub("<!%-%-.-%-%->", ""):gsub("<implicitexternsyncparams>.-</implicitexternsyncparams>", "")

local function attribute(tag, name) return tag:match("[%s]" .. name .. '="([^"]*)"') end
-- What is only for another API that the registry describes, too.
local function is_other(tag)
	local api = attribute(tag, "api")
	return api and not ("," .. api .. ","):find(",vulkan,", 1, true)
end

local out = { commands = {}, structs = {}, enums = {}, handles = {}, plain = {}, constants = {} }

-- One member or parameter: "const <type>T</type>* <name>n</name>[4]"
local function declared(tag, body)
	body = body:gsub("<comment>.-</comment>", "")
	local type, name = body:match("<type>(.-)</type>"), body:match("<name>(.-)</name>")
	local count = body:match("</name>%[<enum>(.-)</enum>%]") or body:match("</name>%[(%d+)%]")
	assert(not body:find("</name>%s*:"), "a field of bits")
	return { name = name, type = type, stars = select(2, body:gsub("%*", "")), const = body:find("^%s*const") ~= nil, count = count,
		len = (attribute(tag, "altlen") or attribute(tag, "len") or ""):gsub("&gt;", ">"):match("^.+$"), optional = attribute(tag, "optional"), sync = attribute(tag, "externsync"),
		value = attribute(tag, "values"), free = attribute(tag, "noautovalidity") and true or nil }
end

local structs = {}
for tag, body in xml:gmatch('<type(%s[^>]*category="struct"[^>/]*)>(.-)</type>\n') do
	-- Its members have <type>, too, but none ends a line.
	structs[attribute(tag, "name")] = { tag = tag, body = body }
end
-- An alias ends in its own tag, so that what follows it would be taken for its body.
xml = xml:gsub('<type%s[^>]*category="bitmask"[^>]*/>', "")
local bits_of, base = {}, { uint32_t = true, int32_t = true, uint64_t = true, float = true, char = true, uint8_t = true, void = true, size_t = true, int = true, int64_t = true }
for tag, body in xml:gmatch('<type(%s[^>]*category="bitmask"[^>]*)>(.-)</type>\n') do
	local name = body:match("<name>(.-)</name>")
	if name then bits_of[name] = attribute(tag, "requires") or attribute(tag, "bitvalues") or "" end
end
for body in xml:gmatch('<type[^>]*category="basetype"[^>]*>(typedef.-)</type>\n') do
	base[body:match("<name>(.-)</name>")] = body:match("<type>(.-)</type>")
end
local handles = {}
for tag, body in xml:gmatch('<type(%s[^>]*category="handle"[^>]*)>(.-)</type>\n') do
	handles[body:match("<name>(.-)</name>")] = attribute(tag, "parent") or ""
end

local use
local function use_struct(name)
	local found = structs[name]
	if out.structs[name] then return end
	local members = {}
	out.structs[name] = { members = members, given_back = attribute(found.tag, "returnedonly") and true or nil }
	for tag, body in found.body:gmatch("<member([^>]*)>(.-)</member>") do
		if not is_other(tag) then members[#members + 1] = declared(tag, body) end
	end
	-- Those of what is left out aren't needed.
	local own = chosen.structs[name] or {}
	local words = " " .. ((own.given or "") .. " " .. (own.inner or "")):gsub(">0", ""):gsub("%s+", " ") .. " "
	for next in (own.next or ""):gmatch("%S+") do use(next) end
	for _, member in ipairs(members) do
		if words:find(" " .. member.name .. " ", 1, true) or member.stars == 0 then use(member.type) end
	end
end
function use(name)
	if base[name] then
		if type(base[name]) == "string" then out.plain[name] = base[name] end
	elseif handles[name] then
		out.handles[name] = handles[name]
	elseif bits_of[name] then
		out.plain[name] = "VkFlags"
		out.enums[name] = { bits = bits_of[name] }
	elseif structs[name] then
		use_struct(name)
	else
		out.enums[name] = out.enums[name] or {}
	end
end

local UNUSED = { VkAllocationCallbacks = true, VkMemoryBarrier = true, VkCopyDescriptorSet = true, VkPipelineCache = true }
for tag, body in xml:gmatch("<command(%s?[^>]*)>(.-)</command>") do
	local name = body:match("<proto>.-<name>(.-)</name>")
	if name and chosen.commands[name] and not is_other(tag) then
		local command = { result = body:match("<proto><type>(.-)</type>"), params = {}, good = attribute(tag, "successcodes"),
			renderpass = attribute(tag, "renderpass") }
		for own, text in body:gmatch("<param([^>]*)>(.-)</param>") do
			if not is_other(own) then
				local param = declared(own, text)
				command.params[#command.params + 1] = param
				if not UNUSED[param.type] then use(param.type) end
			end
		end
		out.commands[name] = command
	end
end
for name in pairs(chosen.commands) do assert(out.commands[name], name) end
for name in pairs(chosen.structs) do assert(out.structs[name], name) end

-- Constants, by the enum that they belong to.
local owner, value_of = {}, {}
for tag, body in xml:gmatch("<enums(%s[^>]*)>(.-)</enums>") do
	local group = attribute(tag, "name")
	for one in body:gmatch("<enum(%s[^>]*)/>") do
		local name, value, place = attribute(one, "name"), attribute(one, "value"), attribute(one, "bitpos")
		local without = (value or ""):match("^%(~(%d+)U%)$")
		if without then value = 2 ^ 32 - 1 - without elseif value == "(~0ULL)" then value = "whole" end
		value = place and 2 ^ tonumber(place) or value ~= "whole" and tonumber(value) or value
		if value and not value_of[name] then value_of[name], owner[name] = value, group end
	end
end
-- Bits that came with a later version than the first.
for one in xml:gmatch("<enum(%s[^>]*)/>") do
	local name, group, place = attribute(one, "name"), attribute(one, "extends"), attribute(one, "bitpos")
	if group and place and not value_of[name] then value_of[name], owner[name] = 2 ^ tonumber(place), group end
end
-- The values that extensions add to an enum: https://registry.khronos.org/vulkan/specs/latest/styleguide.html#_assigning_extension_token_values
local function added(body, number)
	for one in body:gmatch("<enum(%s[^>]*)/>") do
		local name, group, offset = attribute(one, "name"), attribute(one, "extends"), attribute(one, "offset")
		local own = tonumber(attribute(one, "extnumber") or number)
		if group and offset and own and not value_of[name] then
			value_of[name], owner[name] = (1e9 + (own - 1) * 1000 + offset) * (attribute(one, "dir") and -1 or 1), group
		end
	end
end
for tag, body in xml:gmatch("<feature(%s[^>]*)>(.-)</feature>") do
	if not is_other(tag) then added(body) end
end
for tag, body in xml:gmatch("<extension(%s[^>]*)>(.-)</extension>") do added(body, attribute(tag, "number")) end
local wanted = {}
for group, names in pairs(chosen.values) do
	for name in names:gmatch("%S+") do
		assert(owner[name] == group, name .. " isn't one of " .. group)
		wanted[name] = true
	end
end
for _, list in ipairs({ chosen.commands, chosen.structs }) do
	for _, one in pairs(list) do
		for _, value in pairs(one.fixed or {}) do
			for name in tostring(value):gmatch("VK_[%w_]+") do wanted[name] = true end
		end
	end
end
for _, struct in pairs(out.structs) do
	for _, member in ipairs(struct.members) do
		if member.value then wanted[member.value] = true end
		if member.count and member.count:find("^VK_") then wanted[member.count] = true end
	end
end
for name in pairs(wanted) do out.constants[name] = { assert(value_of[name], name), owner[name] } end

local function sorted(map)
	local keys = {}
	for key in pairs(map) do
		if type(key) == "string" then keys[#keys + 1] = key end
	end
	table.sort(keys)
	return keys
end
local function show(value, depth)
	if type(value) ~= "table" then return type(value) == "string" and ("%q"):format(value) or tostring(value) end
	local parts = {}
	for _, one in ipairs(value) do parts[#parts + 1] = show(one, depth + 1) end
	for _, key in ipairs(sorted(value)) do parts[#parts + 1] = key .. " = " .. show(value[key], depth + 1) end
	if depth < 3 then return "{\n" .. ("\t"):rep(depth + 1) .. table.concat(parts, ",\n" .. ("\t"):rep(depth + 1)) .. " }" end
	return "{ " .. table.concat(parts, ", ") .. " }"
end
local usage = read(directory .. "validusage.json")
out.version = assert(usage:match('"api version": "([^"]*)"'))
local file = assert(io.open(ROOT .. "/data/vulkan/registry.lua", "wb"))
file:write(formatted(table.concat({ "-- Made by lua/gpu/from_khronos/extract_registry.lua from Khronos' vk.xml of Vulkan ", out.version, ".\n",
	"-- Copyright 2015-2026 The Khronos Group Inc. SPDX-License-Identifier: Apache-2.0 OR MIT\nreturn ", show(out, 0), "\n" })))
file:close()

local SIGNS = { ["&lt;"] = "<", ["&gt;"] = ">", ["&#8230;"] = "...", ["&#8217;"] = "'", ["&#8804;"] = "<=", ["&#8805;"] = ">=",
	["&#215;"] = "x", ["&#8968;"] = "ceil(", ["&#8969;"] = ")", ["&#8970;"] = "floor(", ["&#8971;"] = ")", ["&amp;"] = "&", ["&nbsp;"] = " " }
local lines, seen, position = {}, {}, 1
while true do
	-- "VkBufferCopy": { "core": [ { "vuid": ..., "text": ... }, ...
	local from, to, name = usage:find('\n    "([%w_]+)": {\n', position)
	if not from then break end
	position = to
	if out.commands[name] or out.structs[name] then
		local stop = usage:find("\n    }", to, true)
		for id, text in usage:sub(to, stop):gmatch('"vuid": "([^"]*)",%s*"text": "(.-)",\n') do
			text = text:gsub("<[^>]*>", ""):gsub("\\n", " "):gsub('\\"', '"'):gsub("&#?%w+;", SIGNS):gsub("%s+", " ")
			if not seen[id] then
				seen[id] = true
				lines[#lines + 1] = id .. "\t" .. text
			end
		end
	end
end
table.sort(lines)
file = assert(io.open(ROOT .. "/data/vulkan/usage", "wb"))
file:write("Made by lua/gpu/from_khronos/extract_registry.lua from Khronos' validusage.json of Vulkan ", out.version,
	". Copyright 2015-2026 The Khronos Group Inc. SPDX-License-Identifier: Apache-2.0 OR MIT\n", table.concat(lines, "\n"), "\n")
file:close()
print(#lines .. " rules")
