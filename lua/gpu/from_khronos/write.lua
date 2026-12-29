-- Writes the functions that call Vulkan, from data/vulkan/registry.lua and chosen.lua: data/c/kept/vulkan.lua, with one text of
-- Lua for each, which lua/bind/core.lua loads like those that wrappers.lua writes for other libraries; and lua/c/vulkan.lua, with
-- their types for the checker.
--
--   bin/luajit lua/gpu/from_khronos/write.lua            writes both
--   bin/luajit lua/gpu/from_khronos/write.lua compare    only says whether they would be the same
--
-- Why not lua/bind/derive.lua: claims say one by one what isn't written down anywhere else. Khronos publishes these facts for all
-- of Vulkan in one form: which number is the length of which array, what may be left out, what each struct begins with, which
-- function ends what. So they are read from there.
--
-- What each function sees to, besides types:
--   * What C gets is a copy that is only there during the call. Vulkan reads such memory before it returns, and never later:
--     "Application-owned memory is immediately consumed by any Vulkan command it is passed into" (the specification, "Object
--     Lifetime").
--   * An object needs all that it was made with or that was given to it, more than Vulkan asks for. So nothing ends while
--     something that may use it is there.
--   * What a command buffer was given is needed by it, and it by the fence it was handed over with. Before a fence ends, it's
--     waited for. So nothing ends while the card may use it, whatever the callers do.
local ROOT = arg[0]:match("^(.*)/lua/gpu/from_khronos/[^/]*$") or "."
local formatted = loadfile(ROOT .. "/lua/everything/formatted_text.lua")(ROOT)
local registry = dofile(ROOT .. "/data/vulkan/registry.lua")
local chosen = dofile(ROOT .. "/lua/gpu/from_khronos/chosen.lua")

-- 64 bits, of which a Number can't hold all.
for _, struct in pairs(registry.structs) do
	for _, member in ipairs(struct.members) do
		if member.type == "uint64_t" and member.name:find("^p?[dD]rmFormatModifiers?$") then member.type = "Modifier" end
	end
end

local function sorted(map)
	local keys = {}
	for key in pairs(map) do keys[#keys + 1] = key end
	table.sort(keys)
	return keys
end
local function has(words, name)
	return (" " .. (words or ""):gsub("%s+", " ") .. " "):find(" " .. name .. " ", 1, true) ~= nil
end

-- What of a struct or command is given, by name: 0 or 1, the least that a number may be; and their order.
local function given_of(one)
	local given, order = {}, {}
	for word in (one.given or ""):gmatch("%S+") do
		local name, least = word:match("^([^>]+)>?(%d*)$")
		given[name] = least == "0" and 1 or 0
		order[#order + 1] = name
	end
	return given, order
end

local function constant(name)
	return assert(registry.constants[name], name)[1]
end
local function fixed_value(value)
	if type(value) == "number" then return tostring(value) end
	if value == "VK_WHOLE_SIZE" then return "core.bits(4294967295, 4294967295)" end
	local sum = 0
	for name in value:gmatch("[^|]+") do sum = sum + constant(name) end
	return ("%.0f"):format(sum)
end

local PLAIN = { uint32_t = "u32", int32_t = "i32", uint64_t = "u64", float = "f32", char = "char", void = "bytes", uint8_t = "u8", size_t = "u64", Modifier = "wide", int = "i32",
	int64_t = "i64" }
local function kind_of(name)
	-- Only ever NULL here, so excerpt.lua leaves it out.
	if registry.handles[name] or name == "VkPipelineCache" then return "handle" end
	if registry.structs[name] then return "struct" end
	if name == "VkBool32" then return "bool" end
	if registry.enums[name] then return registry.enums[name].bits and "flags" or "enum" end
	return PLAIN[registry.plain[name] or name] or "nothing"
end
local C_TYPES = { handle = "void *", enum = "int32_t", flags = "uint32_t", bool = "uint32_t", u32 = "uint32_t", i32 = "int32_t", u64 = "uint64_t",
	f32 = "float", char = "char", u8 = "uint8_t", wide = "uint64_t", i64 = "int64_t" }
local function c_type(name)
	local kind = kind_of(name)
	return kind == "struct" and "@" .. name or C_TYPES[kind]
end

-- Declarations, each after those that it needs --------------------------------------------------------------------------

local declarations, is_declared = {}, {}
local function declare(name)
	if is_declared[name] then return end
	is_declared[name] = true
	local lines = {}
	for _, member in ipairs(registry.structs[name].members) do
		if member.stars > 0 then
			lines[#lines + 1] = "const void *" .. member.name .. ";"
		else
			if kind_of(member.type) == "struct" then declare(member.type) end
			local count = member.count and (tonumber(member.count) or constant(member.count))
			lines[#lines + 1] = c_type(member.type) .. " " .. member.name .. (count and "[" .. count .. "]" or "") .. ";"
		end
	end
	declarations[#declarations + 1] = "typedef struct { " .. table.concat(lines, " ") .. " } @" .. name .. ";"
end

-- Types for the checker ---------------------------------------------------------------------------------------------------

local types = {}
local LUA_TYPES = { wide = "Modifier", i64 = "Number", u32 = "Number", i32 = "Number", u64 = "Number", f32 = "Number", enum = "Number", flags = "Number", bool = "Boolean" }

local function describe(name)
	if types[name] then return name end
	types[name] = ""
	local _, order = given_of(chosen.structs[name])
	local of, fields = {}, {}
	for _, member in ipairs(registry.structs[name].members) do of[member.name] = member end
	for _, own in ipairs(order) do
		local member = assert(of[own], name .. "." .. own)
		local kind = kind_of(member.type)
		local text = kind == "struct" and describe(member.type) or kind == "handle" and member.type or LUA_TYPES[kind] or "String"
		if own == "pCode" then
			text = "View"
		elseif member.len and member.len ~= "null-terminated" then
			text = "List(" .. text .. ")"
		end
		-- Which of the two is there depends on the type of the descriptor.
		if name == "VkWriteDescriptorSet" and member.stars > 0 then text = "Optional(" .. text .. ")" end
		if has(chosen.structs[name].may, own) then text = "Optional(" .. text .. ")" end
		fields[#fields + 1] = own .. " = " .. text
	end
	for next in (chosen.structs[name].next or ""):gmatch("%S+") do
		local text = describe(next)
		-- What Vulkan fills is always there.
		fields[#fields + 1] = next .. " = " .. (registry.structs[name].given_back and text or "Optional(" .. text .. ")")
	end
	types[name] = name .. " = { " .. table.concat(fields, ", ") .. " }"
	return name
end

-- Writing a function ------------------------------------------------------------------------------------------------------

local function new_writer()
	local writer = { head = {}, body = {}, depth = 1, seen = {} }
	function writer.add(text) writer.body[#writer.body + 1] = ("\t"):rep(writer.depth) .. text end
	function writer.open(text)
		writer.add(text)
		writer.depth = writer.depth + 1
	end
	function writer.close(text)
		writer.depth = writer.depth - 1
		writer.add(text or "end")
	end
	-- A line of the head that is needed once.
	function writer.once(name, value)
		if not writer.seen[name] then
			writer.seen[name] = true
			writer.head[#writer.head + 1] = "local " .. name .. " = " .. value
		end
		return name
	end
	return writer
end

local function numbers_of(name, form)
	local values = {}
	for one in (chosen.values[name] or ""):gmatch("%S+") do values[#values + 1] = form:format(constant(one)) end
	assert(#values > 0, name .. " has no values in chosen.lua")
	return "{ " .. table.concat(values, ", ") .. " }"
end
local function kind_in(writer, type) return writer.once("kind_" .. type, "library.kinds." .. type) end
local function struct_in(writer, type)
	return writer.once("type_" .. (type == "void *" and "address" or type:gsub("%W", "")), "core.struct(library, \"" .. type .. "\")")
end

local put_struct

-- The lines that check one value and put it into a place. type: a member's or parameter's, without its stars
local function put_plain(writer, type, target, value, full, least)
	local kind, label = kind_of(type), "(\"" .. full .. "\", "
	if kind == "handle" then
		writer.add("core.handle" .. label .. kind_in(writer, type) .. ", " .. value .. ")")
		-- That image needs this memory from then on, so it would never end.
		if full ~= "VkMemoryDedicatedAllocateInfo.image" then writer.add("held[#held + 1] = " .. value .. ".cell") end
		writer.add(target .. " = " .. value .. ".cell.pointer")
	elseif kind == "struct" then
		put_struct(writer, type)
		writer.add("put_" .. type .. "(" .. target .. ", " .. value .. ", held)")
	elseif kind == "flags" then
		local masks = writer.once("masks_" .. type, numbers_of(registry.enums[type].bits, "%.0f"))
		writer.add("core.flags" .. label .. value .. ", " .. masks .. ", 0, " .. writer.once("only_those", "{ [0] = true }") .. ")")
		-- What a barrier waits for or lets through can be nothing; Vulkan has no such exception for the others.
		if not full:find("AccessMask$") then
			writer.add("core.right(" .. value .. " ~= 0, \"" .. full .. "\", \"it needs at least one flag\")")
		end
		writer.add(target .. " = " .. value)
	elseif kind == "enum" then
		writer.add("core.choice" .. label .. value .. ", " .. writer.once("values_" .. type, numbers_of(type, "[%d] = true")) .. ")")
		writer.add(target .. " = " .. value)
	elseif kind == "bool" then
		writer.add("core.boolean" .. label .. value .. ")")
		writer.add(target .. " = " .. value .. " and 1 or 0")
	elseif kind == "f32" then
		writer.add("core.float" .. label .. value .. ", " .. least .. ", 16777216)")
		writer.add(target .. " = " .. value)
	elseif kind == "wide" then
		writer.add("if type(" .. value .. ") ~= \"table\" then core.refuse(\"" .. full .. "\", \"a record\", " .. value .. ") end")
		for _, half in ipairs({ "low", "high" }) do writer.add("core.whole" .. label .. value .. "." .. half .. ", 0, 4294967295)") end
		writer.add(target .. " = core.bits(" .. value .. ".low, " .. value .. ".high)")
	else
		local high = ({ i32 = "2147483647", u32 = "4294967295", u64 = "9007199254740991" })[kind]
		writer.add("core.whole" .. label .. value .. ", " .. (kind == "i32" and "-2147483648" or least) .. ", " .. assert(high, full) .. ")")
		writer.add(target .. " = " .. value)
	end
end

-- The same for a member or parameter that may be an address, of one or of several.
local function put_value(writer, member, target, value, full, least, count_place)
	if member.stars == 0 then
		put_plain(writer, member.type, target, value, full, least)
	elseif member.len then
		if kind_of(member.type) == "struct" then declare(member.type) end
		writer.open("do")
		writer.add("local list, count = core.scratch(" .. struct_in(writer, c_type(member.type)) .. ", #" .. value .. "), #" .. value)
		writer.open("for i = 1, count do")
		put_plain(writer, member.type, "list[i - 1]", value .. "[i]", full, 0)
		writer.close()
		writer.add(target .. " = list")
		if count_place then writer.add(count_place .. " = count") end
		writer.close()
	else
		put_struct(writer, member.type)
		writer.open("do")
		writer.add("local one = core.scratch(" .. struct_in(writer, "@" .. member.type) .. ", 1)")
		writer.add("put_" .. member.type .. "(one[0], " .. value .. ", held)")
		writer.add(target .. " = one")
		writer.close()
	end
end

-- Writes `put_NAME(p, v, held)`, which fills one struct from a record. held: gets the cells of all handles
function put_struct(writer, name)
	declare(name)
	if writer.seen["put_" .. name] then return end
	writer.seen["put_" .. name] = true
	local own = assert(chosen.structs[name], name .. " isn't in chosen.lua")
	local given = given_of(own)
	local inner = new_writer()
	inner.head, inner.seen = writer.head, writer.seen
	-- An array may be NULL if there may be none of it.
	local empty = {}
	for _, member in ipairs(registry.structs[name].members) do empty[member.name] = member.optional end
	local lengths, known = {}, {}
	for _, member in ipairs(registry.structs[name].members) do
		known[member.name] = true
		if member.len and given[member.name] then lengths[member.len:match("^[%w_]+")] = true end
	end
	for _, words in ipairs({ own.zero or "", own.inner or "" }) do
		for one in words:gmatch("%S+") do assert(known[one], name .. " has no " .. one) end
	end
	for _, list in ipairs({ own.fixed or {}, given }) do
		for one in pairs(list) do assert(known[one], name .. " has no " .. one) end
	end
	if next(given) or own.next then
		inner.add("if type(v) ~= \"table\" then core.refuse(\"" .. name .. "\", \"a record\", v) end")
	end
	for _, member in ipairs(registry.structs[name].members) do
		local full, target, value = name .. "." .. member.name, "p." .. member.name, "v." .. member.name
		local fixed = own.fixed and own.fixed[member.name]
		if member.value then
			inner.add(target .. " = " .. fixed_value(member.value))
		elseif fixed and kind_of(member.type) == "char" then
			inner.add(target .. " = core.scratch_text(\"" .. fixed .. "\")")
		elseif fixed then
			inner.add(target .. " = " .. fixed_value(fixed))
		elseif member.name == "pCode" then
			-- Words, whose length is given in bytes.
			inner.add("core.memory(\"" .. full .. "\", library.layouts.Bytes, " .. value .. ", 20)")
			inner.add("core.right(" .. value .. ":size() % 4 == 0, \"" .. full .. "\", \"its size has to be a multiple of 4 bytes\")")
			inner.add("p.codeSize = " .. value .. ":size()")
			inner.add(target .. " = core.scratch_bytes(" .. value .. ")")
		elseif member.name == "ppEnabledExtensionNames" and given[member.name] then
			local allowed = {}
			for one in chosen.extensions:gmatch("%S+") do allowed[#allowed + 1] = one .. " = true" end
			inner.add("core.some(\"" .. full .. "\", " .. value .. ", 0, 64)")
			inner.add("local names = core.scratch(" .. struct_in(writer, "void *") .. ", #" .. value .. ")")
			inner.open("for i, one in ipairs(" .. value .. ") do")
			inner.add("core.right(" .. writer.once("extensions", "{ " .. table.concat(allowed, ", ") .. " }") .. "[one], \"" .. full .. "\", \"it isn't one of chosen.lua's\")")
			inner.add("names[i - 1] = core.scratch_text(one)")
			inner.close()
			inner.add(target .. " = names")
			inner.add("p.enabledExtensionCount = #" .. value)
		elseif name == "VkWriteDescriptorSet" and given[member.name] and member.stars > 0 then
			inner.open("if " .. value .. " ~= nil then")
			inner.add("core.some(\"" .. full .. "\", " .. value .. ", 1, 1)")
			put_value(inner, member, target, value, full, 0)
			inner.close()
		elseif given[member.name] and has(own.may, member.name) then
			assert(member.stars > 0 and (member.optional or member.len and empty[member.len]), full .. " may not be left out")
			inner.open("if " .. value .. " ~= nil then")
			if member.len then inner.add("core.some(\"" .. full .. "\", " .. value .. ", 1, 64)") end
			put_value(inner, member, target, value, full, 0, member.len and "p." .. member.len)
			inner.close()
		elseif given[member.name] then
			if member.len then inner.add("core.some(\"" .. full .. "\", " .. value .. ", 1, 64)") end
			put_value(inner, member, target, value, full, given[member.name], member.len and "p." .. member.len)
		elseif has(own.inner, member.name) then
			put_struct(writer, member.type)
			inner.add("put_" .. member.type .. "(" .. target .. ", nil, held)")
		else
			assert(lengths[member.name] or has(own.zero, member.name) or member.optional or member.free
				or member.stars > 0 and member.len and empty[member.len:match("^[%w_]+")] or name == "VkPhysicalDeviceFeatures",
				full .. " is neither given nor fixed")
		end
	end
	for next in (own.next or ""):gmatch("%S+") do
		put_struct(writer, next)
		inner.open("if v." .. next .. " ~= nil then")
		inner.add("local one = core.scratch(" .. struct_in(writer, "@" .. next) .. ", 1)")
		inner.add("put_" .. next .. "(one[0], v." .. next .. ", held)")
		inner.add("one[0].pNext, p.pNext = p.pNext, one")
		inner.close()
	end
	writer.head[#writer.head + 1] = "local function put_" .. name .. "(p, v, held)\n" .. table.concat(inner.body, "\n") .. "\nend"
end

-- Writes `get_NAME(p)`, which reads what Vulkan filled into a record.
local function get_struct(writer, name)
	declare(name)
	describe(name)
	if writer.seen["get_" .. name] then return end
	writer.seen["get_" .. name] = true
	local _, order = given_of(chosen.structs[name])
	local of, lines = {}, {}
	for _, member in ipairs(registry.structs[name].members) do of[member.name] = member end
	for _, own in ipairs(order) do
		local member = of[own]
		local kind, place = kind_of(member.type), "p." .. own
		if kind == "struct" then get_struct(writer, member.type) end
		if member.count and kind == "char" then
			lines[#lines + 1] = "r." .. own .. " = core.string_at(" .. place .. ")"
		elseif member.count then
			lines[#lines + 1] = "r." .. own .. " = {}\n\tfor i = 0, math.min(" .. constant(member.count) .. ", p." .. member.len
				.. ") - 1 do r." .. own .. "[i + 1] = get_" .. member.type .. "(" .. place .. "[i]) end"
		elseif member.stars > 0 then
			lines[#lines + 1] = "r." .. own .. " = {}\n\tfor i = 0, p." .. member.len .. " - 1 do r." .. own .. "[i + 1] = get_" .. member.type .. "("
				.. "core.structs(" .. struct_in(writer, "@" .. member.type) .. ", " .. place .. ")[i]) end"
		elseif kind == "struct" then
			lines[#lines + 1] = "r." .. own .. " = get_" .. member.type .. "(" .. place .. ")"
		elseif kind == "wide" then
			lines[#lines + 1] = "r." .. own .. " = { low = core.low(" .. place .. "), high = core.high(" .. place .. ") }"
		elseif kind == "bool" then
			lines[#lines + 1] = "r." .. own .. " = " .. place .. " ~= 0"
		else
			-- Limits can be larger than a Number is exact for, and then only their size matters.
			lines[#lines + 1] = "r." .. own .. " = tonumber(" .. place .. ")"
		end
	end
	writer.head[#writer.head + 1] = "local function get_" .. name .. "(p)\n\tlocal r = {}\n\t" .. table.concat(lines, "\n\t") .. "\n\treturn r\nend"
end

local function through(writer, command)
	local one = registry.commands[command]
	local params = {}
	for index, param in ipairs(one.params) do params[index] = param.stars > 0 and "const void *" or c_type(param.type) end
	return writer.once("call_" .. command, "core.through(library, \"" .. command .. "\", \"" .. (one.result == "void" and "void" or "int32_t")
		.. " (*)(" .. table.concat(params, ", ") .. ")\")")
end

-- Which command ends an object, or nil if it ends with what it's in.
local function ender_of(handle)
	if handle == "VkDescriptorSet" or handle == "VkQueue" or handle == "VkPhysicalDevice" then return nil end
	local name = handle == "VkDeviceMemory" and "vkFreeMemory" or handle == "VkCommandBuffer" and "vkFreeCommandBuffers" or "vkDestroy" .. handle:sub(3)
	assert(registry.commands[name], name)
	return name
end

local calls, signatures = {}, {}

local function write_ender(command)
	local params = registry.commands[command].params
	local handle = params[#params].type
	if handle == "VkAllocationCallbacks" then handle = params[#params - 1].type end
	assert(ender_of(handle) == command, command)
	-- It only says that the caller doesn't need it any more: it ends when nothing else does either.
	calls[command] = table.concat({ "local core, library = ...", "local kind = library.kinds." .. handle, "return function(object)",
		"	core.handle(\"" .. command .. "\", kind, object)", "	core.let_go(object)", "end", "" }, "\n")
	signatures[command] = "Function({ " .. handle .. " }, {})"
end

-- What the callers see to for the rest is checked here, as our memory or what the card still uses depends on it.
local BEFORE = {
	-- Each card allows as many at least.
	vkAllocateMemory = 'core.right(core.card.memories < 4096, "vkAllocateMemory", "there are too many already")',
	vkMapMemory = 'core.right(size == core.card.sizes[memory.cell], "vkMapMemory.size", "all of the memory has to be mapped, and only once")',
	vkQueueSubmit = [[core.right(not core.card.pending[fence.cell], "vkQueueSubmit.fence", "it was used before")
	for _, one in ipairs(pSubmits[1].pSignalSemaphores or {}) do
		core.right(core.card.pending[one.cell] == nil, "vkQueueSubmit.pSignalSemaphores", "it was used before")
		core.card.pending[one.cell] = false
	end]],
	-- pending: of a semaphore: nil: no order signals it; true: one does; false: it was exported, or that order failed
	vkGetSemaphoreFdKHR = [[core.right(core.card.pending[pGetFdInfo.semaphore.cell], "vkGetSemaphoreFdKHR.semaphore", "no order signals it")
	core.card.pending[pGetFdInfo.semaphore.cell] = false]],
	vkUpdateDescriptorSets = [[for i = 2, #pDescriptorWrites do
		core.right(pDescriptorWrites[i].dstSet == pDescriptorWrites[1].dstSet, "vkUpdateDescriptorSets", "one set at a time")
	end]],
	vkWaitForFences = 'core.right(core.card.pending[pFences[1].cell], "vkWaitForFences.pFences", "nothing would ever signal it")',
}
-- Which parameter needs the others from then on, if the result isn't new.
local KEEPERS = { vkBindBufferMemory = "buffer", vkBindImageMemory = "image", vkQueueSubmit = "fence", vkUpdateDescriptorSets = "pDescriptorWrites[1].dstSet" }
-- Of these lists, exactly one.
local SINGLE = { vkCreateGraphicsPipelines = true, vkQueueSubmit = true, vkWaitForFences = true }

local function write_call(name)
	local command, own = registry.commands[name], chosen.commands[name]
	local given = given_of(own)
	local writer = new_writer()
	writer.head = { "local core, library = ..." }
	local lengths, known = {}, {}
	for _, param in ipairs(command.params) do
		known[param.name] = true
		if param.len and given[param.name] then lengths[param.len] = param.name end
	end
	for _, list in ipairs({ own.fixed or {}, given }) do
		for one in pairs(list) do assert(known[one], name .. " has no " .. one) end
	end
	writer.add("core.sweep()")
	writer.add("core.scratch_start()")
	writer.add("local held = {}")
	local arguments, parameters, texts, outs = {}, {}, {}, {}
	for index, param in ipairs(command.params) do
		local place, full, kind = "a" .. index, name .. "." .. param.name, kind_of(param.type)
		local fixed = own.fixed and own.fixed[param.name]
		arguments[index] = place
		if given[param.name] then
			parameters[#parameters + 1] = param.name
			writer.add("local " .. place)
			local text = kind == "handle" and param.type or LUA_TYPES[kind] or param.type
			if kind == "bytes" then
				writer.add("core.memory(\"" .. full .. "\", library.layouts.Bytes, " .. param.name .. ", 4)")
				writer.add(place .. " = core.scratch_bytes(" .. param.name .. ")")
				text = "View"
			else
				if kind == "struct" then describe(param.type) end
				if param.len then
					-- There can be no barriers of one kind.
					writer.add("core.some(\"" .. full .. "\", " .. param.name .. ", " .. (name == "vkCmdPipelineBarrier" and 0 or 1) .. ", "
						.. (SINGLE[name] and 1 or 1024) .. ")")
					text = "List(" .. text .. ")"
				end
				put_value(writer, param, place, param.name, full, given[param.name])
			end
			texts[#texts + 1] = text
		elseif fixed then
			writer.add("local " .. place .. " = " .. fixed_value(fixed))
		elseif lengths[param.name] then
			writer.add("local " .. place .. " = " .. (name == "vkCmdPushConstants" and "pValues:size()" or "#" .. lengths[param.name]))
		elseif param.stars > 0 and not param.const and param.type ~= "VkAllocationCallbacks" then
			if kind == "struct" then declare(param.type) end
			outs[#outs + 1] = { type = param.type, place = place, kind = kind, full = full }
			writer.add("local " .. place .. " = core.scratch(" .. struct_in(writer, kind == "bytes" and "void *" or c_type(param.type)) .. ", 1)")
		else
			assert(has(own.zero, param.name) or param.optional or param.stars > 0 and param.len, full .. " is neither given nor fixed")
			writer.add("local " .. place .. " = " .. ((param.stars > 0 or kind == "handle") and "nil" or "0"))
		end
	end
	writer.add("local whose = core.card.whose(\"" .. name .. "\", held)")
	if BEFORE[name] then writer.add(BEFORE[name]) end
	local call = through(writer, name) .. "(" .. table.concat(arguments, ", ") .. ")"
	local has_code = command.result == "VkResult"
	local last, count = outs[#outs], outs[#outs - 1]
	local results = {}
	local function run(first)
		writer.add((has_code and (first and "local code = " or "code = ") or "") .. call)
		if has_code and last then writer.add("if code < 0 then return nil, code end") end
	end
	if count then
		-- How many there are, and then these.
		writer.add(last.place .. " = nil")
		run(true)
		writer.add("core.whole(\"" .. count.full .. "\", " .. count.place .. "[0], 0, 1024)")
		writer.add(last.place .. " = core.scratch(" .. struct_in(writer, c_type(last.type)) .. ", " .. count.place .. "[0])")
		run(false)
		writer.add("local list = {}")
		writer.open("for i = 0, " .. count.place .. "[0] - 1 do")
		if last.kind == "handle" then
			writer.add("list[i + 1] = core.object(" .. kind_in(writer, last.type) .. ", " .. last.place .. "[i], nil, false, held, core.none)")
		else
			get_struct(writer, last.type)
			writer.add("list[i + 1] = get_" .. last.type .. "(" .. last.place .. "[i])")
		end
		writer.close()
		writer.add("return list")
		results[1] = "List(" .. last.type .. ")"
	else
		-- What Vulkan fills says what it is and what follows it. How long a list is that follows is asked first.
		local chain, twice = {}, nil
		if last and last.kind == "struct" then
			for _, member in ipairs(registry.structs[last.type].members) do
				if member.value then writer.add(last.place .. "[0]." .. member.name .. " = " .. fixed_value(member.value)) end
			end
			for next in (chosen.structs[last.type].next or ""):gmatch("%S+") do
				get_struct(writer, next)
				local place = "next" .. #chain + 1
				chain[#chain + 1] = next
				writer.add("local " .. place .. " = core.scratch(" .. struct_in(writer, "@" .. next) .. ", 1)")
				for _, member in ipairs(registry.structs[next].members) do
					if member.value then writer.add(place .. "[0]." .. member.name .. " = " .. fixed_value(member.value)) end
					if member.len and given_of(chosen.structs[next])[member.name] then twice = { place = place, member = member, full = next .. "." .. member.len } end
				end
				writer.add(place .. "[0].pNext, " .. last.place .. "[0].pNext = " .. last.place .. "[0].pNext, " .. place)
			end
		end
		run(true)
		if twice then
			local length = twice.place .. "[0]." .. twice.member.len
			writer.add("core.whole(\"" .. twice.full .. "\", " .. length .. ", 0, 1024)")
			writer.add(twice.place .. "[0]." .. twice.member.name .. " = core.scratch(" .. struct_in(writer, "@" .. twice.member.type) .. ", " .. length .. ")")
			run(false)
		end
		if name == "vkQueueSubmit" then
			-- A card that was lost may have got it.
			writer.add("if code >= 0 or code == " .. constant("VK_ERROR_DEVICE_LOST") .. " then core.card.pending[fence.cell] = true end")
			writer.open("if code >= 0 then")
			writer.add("for _, one in ipairs(pSubmits[1].pSignalSemaphores or {}) do core.card.pending[one.cell] = true end")
			writer.close()
		end
		if not last then
			local keeper = KEEPERS[name] or parameters[1] == "commandBuffer" and "commandBuffer"
			if keeper then writer.add("for i = 1, #held do core.needs(" .. keeper .. ".cell, held[i]) end") end
			if has_code then
				writer.add("return code")
				results[1] = "Number"
			end
		elseif name == "vkMapMemory" then
			writer.add("core.card.sizes[memory.cell] = nil")
			writer.add("return core.mapping(library.layouts.Bytes, " .. last.place .. "[0], size, memory.cell)")
			results[1] = "Bytes"
		elseif last.kind == "struct" then
			get_struct(writer, last.type)
			writer.add("local result = get_" .. last.type .. "(" .. last.place .. "[0])")
			for index, next in ipairs(chain) do writer.add("result." .. next .. " = get_" .. next .. "(next" .. index .. "[0])") end
			writer.add("return result")
			results[1] = last.type
		elseif last.kind == "i32" then
			-- A descriptor, which is the caller's to close.
			writer.add("return " .. last.place .. "[0]")
			results[1] = "Number"
		else
			assert(last.kind == "handle", name)
			local type, ender = last.type, ender_of(last.type)
			local kind = kind_in(writer, type)
			results[1] = type
			if name == "vkCreateInstance" then writer.add("library.root = " .. last.place .. "[0]") end
			if not ender then
				if type == "VkDescriptorSet" then
					writer.add("return core.card.belongs(core.made(" .. kind .. ", " .. last.place .. "[0], nil, held), whose)")
				else
					writer.add("return core.card.belongs(core.object(" .. kind .. ", " .. last.place .. "[0], nil, false, held, core.none), whose)")
				end
			else
				local finish = through(writer, ender)
				if type == "VkInstance" or type == "VkDevice" then
					finish = finish .. "(object, nil)"
				elseif type == "VkCommandBuffer" then
					writer.add("local pool = pAllocateInfo.commandPool.cell.pointer")
					finish = finish .. "(a1, pool, 1, core.placed(object))"
				else
					finish = finish .. "(a1, object, nil)"
				end
				if type == "VkFence" then writer.add("local cell") end
				writer.open("local ending = { symbol = \"" .. ender .. "\", call = function(object)")
				if type == "VkFence" then
					-- What was handed over with it may be in use until then. A card that is lost answers at once.
					writer.add("if core.card.pending[cell] then " .. through(writer, "vkWaitForFences")
						.. "(a1, 1, core.placed(object), 1, core.bits(4294967295, 4294967295)) end")
				end
				writer.add(finish)
				if type == "VkDeviceMemory" then writer.add("core.card.memories = core.card.memories - 1") end
				writer.close("end }")
				writer.add("local result = core.made(" .. kind .. ", " .. last.place .. "[0], ending, held)")
				-- What a device makes is its own; an instance has none.
				if type ~= "VkInstance" then writer.add("core.card.belongs(result, whose)") end
				if type == "VkFence" then writer.add("cell = result.cell") end
				if type == "VkDeviceMemory" then writer.add("core.card.sizes[result.cell] = pAllocateInfo.allocationSize core.card.memories = core.card.memories + 1") end
				writer.add("return result")
			end
		end
	end
	if has_code and last then results = { "Optional(" .. results[1] .. ")", "Optional(Number)" } end
	calls[name] = table.concat(writer.head, "\n") .. "\nreturn function(" .. table.concat(parameters, ", ") .. ")\n" .. table.concat(writer.body, "\n") .. "\nend\n"
	signatures[name] = "Function({ " .. table.concat(texts, ", ") .. " }, { " .. table.concat(results, ", ") .. " })"
end

for _, name in ipairs(sorted(chosen.commands)) do
	if name:find("^vkDestroy") or name:find("^vkFree") then write_ender(name) else write_call(name) end
end

-- What a driver itself has (vk_icd.h), and what Vulkan's loader has, which only tests use.
table.insert(declarations, 1, 'int32_t @agree_on_version(uint32_t *version) __asm__("vk_icdNegotiateLoaderICDInterfaceVersion");')
table.insert(declarations, 1, 'void *@get_from_driver(void *instance, const char *name) __asm__("vk_icdGetInstanceProcAddr");')
table.insert(declarations, 1, 'void *@get_from_loader(void *instance, const char *name) __asm__("vkGetInstanceProcAddr");')

-- Files ----------------------------------------------------------------------------------------------------------------------

local kept = { "-- Made by lua/gpu/from_khronos/write.lua from Khronos' description of Vulkan " .. registry.version .. " and lua/gpu/from_khronos/chosen.lua: a",
	"-- Description, as lua/bind/core.lua takes it, and the constants.", "return { description = {", "declarations = {" }
local function keep(text) kept[#kept + 1] = text end
for _, text in ipairs(declarations) do keep(("%q,"):format(text)) end
keep("}, layouts = {}, releases = {}, empties = {}, ids = {}, starts = {},\nkinds = {")
for _, name in ipairs(sorted(registry.handles)) do keep(name .. " = { name = \"" .. name .. "\", is_number = false },") end
keep("},\ncalls = {")
for _, name in ipairs(sorted(calls)) do keep(name .. " = [==[\n" .. calls[name] .. "]==],") end
keep("} },\nconstants = {")
local constants = {}
for _, name in ipairs(sorted(registry.constants)) do
	local one = registry.constants[name]
	if has(chosen.values[one[2]], name) then
		keep(("%s = %d,"):format(name, one[1]))
		constants[#constants + 1] = name .. " = Number"
	end
end
keep("} }\n")

local lines = { "-- Made by lua/gpu/from_khronos/write.lua from Khronos' description of Vulkan " .. registry.version .. " and lua/gpu/from_khronos/chosen.lua: the types of all of",
	"-- it that can be called. A function whose result can be nil gives VkResult's number after it. Those that end something only say",
	"-- that it isn't needed any more: it ends as soon as nothing needs it, the card included.", "--",
	"-- types(library) -> library, as a Library", "local memory = require(\"bind.memory\")", "", "--: local Bytes = memory.Bytes",
	"--: local View = memory.View",
	"-- How a picture lies in memory, in the two halves of 64 bits.", "--: Modifier = { high = Number, low = Number }" }
for _, name in ipairs(sorted(registry.handles)) do lines[#lines + 1] = "--: " .. name .. " = { is_open = Method({}, { Boolean }) }" end
for _, name in ipairs(sorted(types)) do lines[#lines + 1] = "--: " .. types[name]:gsub("{  }", "{}") end
local fields = {}
for _, name in ipairs(sorted(signatures)) do fields[#fields + 1] = name .. " = " .. signatures[name]:gsub("{  }", "{}") end
for _, field in ipairs(constants) do fields[#fields + 1] = field end
lines[#lines + 1] = "--: Library = { " .. table.concat(fields, ",\n--: \t") .. " }"
lines[#lines + 1] = "\nreturn function(library)\n\t--: is(library, Library)\n\treturn library\nend\n"

for target, text in pairs({ ["data/c/kept/vulkan.lua"] = formatted(table.concat(kept, "\n")), ["lua/c/vulkan.lua"] = formatted(table.concat(lines, "\n")) }) do
	if arg[1] == "compare" then
		local file = assert(io.open(ROOT .. "/" .. target, "rb"))
		assert(file:read("*a") == text, target .. " would be another")
		file:close()
	else
		local file = assert(io.open(ROOT .. "/" .. target, "wb"))
		file:write(text)
		file:close()
	end
	print(target, #text)
end
