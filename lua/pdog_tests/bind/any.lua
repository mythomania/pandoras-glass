-- Random calls of all that can be called of a shipped library, with all that its claims allow: also the largest numbers, ids
-- of what is gone, and structs that nobody would fill so. A library that checks what it's given, as Box2D does, stops the
-- program at the first call that a claim should have refused.
--
--   luajit lua/pdog_tests/bind/run.lua any <library> <seed> <steps> <log> [wild] [without <function> ...]
--
-- wild: numbers up to the limits of the claims, instead of up to 100. log: a file that gets each call before it's made, as
-- nothing can be printed after a crash.
local outside = ...
local arguments = outside.arguments
local name, seed, steps, log = arguments[1], tonumber(arguments[2]), tonumber(arguments[3]), arguments[4]
local is_wild, left_out = arguments[5] == "wild", {}
for index = 5, #arguments do
	left_out[arguments[index]] = true
end
local entry = require("bind.libraries")(outside.root .. "/")[name]
local library = assert(require("bind.library")(entry, outside.read, outside.platform))
local names = library:callable()
local plans = library:derive(names).library
local bind = require("bind.core")(outside.for_bind())
local path = outside.root .. "/native/linux-" .. outside.architecture .. "/lib" .. name .. ".so"
local loaded = bind.load(require("bind.wrappers").describe(plans), assert(bind.open(path, name)), name)

-- Not math.random, so that a seed gives the same everywhere.
local state = seed * 7919 + 1
local function random(n)
	state = state * 48271 % (2 ^ 31 - 1)
	return math.floor(state / 65536) % n
end
for _ = 1, 5 do
	random(2)
end

local pools = {}
local function pool(kind)
	pools[kind] = pools[kind] or {}
	return pools[kind]
end
local function put(kind, value)
	if value ~= nil then
		local own = pool(kind)
		own[#own < 40 and #own + 1 or random(40) + 1] = value
	end
	return value
end
-- Mostly one that is still there.
local function pick(kind)
	local own, value = pool(kind), nil
	for _ = 1, 4 do
		value = own[random(math.max(#own, 1)) + 1]
		local is_there, is_open = true, false
		if type(value) == "table" and value.is_open then
			is_there, is_open = pcall(value.is_open, value)
		end
		if not (is_there and is_open == false) or random(20) == 0 then
			break
		end
	end
	return value
end

local function float(lo, hi)
	local kind, value = random(20), 0
	if kind < 10 then
		value = random(2001) / 100 - 10
	elseif kind < 14 then
		value = random(3) - 1
	elseif kind < 18 or not is_wild then
		value = random(2001) / 10 - 100
	else
		value = (random(2) * 2 - 1) * 10 ^ (random(77) - 38)
	end
	return math.max(lo, math.min(hi, value))
end
local function whole(lo, hi)
	local kind = random(20)
	if kind < 14 or not is_wild then
		return math.min(hi, math.max(lo, random(12) - 1))
	elseif kind < 17 then
		return math.min(hi, lo + random(1000))
	end
	return kind == 17 and lo or kind == 18 and math.min(hi, 100000) or math.max(lo, math.min(hi, random(2 ^ 31 - 1)))
end

local make
local function callback(own)
	return function(...)
		local values = { ... }
		local at = 0
		for _, param in ipairs(own.params) do
			if param.index > 0 and (param.how == "id" or param.how == "handle") then
				put(param.kind, values[param.index])
			end
			at = at + 1
		end
		if random(50) == 0 then
			error("on purpose")
		end
		local result = own.result
		if not result then
			return
		end
		return result.how == "boolean" and random(2) == 0 or result.how == "float" and float(result.lo, result.hi)
			or result.how ~= "boolean" and whole(result.lo, result.hi)
	end
end

-- One value, or two for 64 bits.
local function value_for(param)
	local how = param.how
	if param.nullable and random(4) == 0 then
		return nil
	elseif how == "number" and param.threads >= 0 and seed % 4 > 0 then
		-- Lua's callbacks can't be used once there are threads.
		return whole(param.lo, math.max(param.lo, param.threads))
	elseif how == "number" then
		return whole(param.lo, param.hi)
	elseif how == "float" then
		return float(param.lo, param.hi)
	elseif how == "flags" then
		local value = param.required or 0
		for _, mask in ipairs(param.masks) do
			value = random(2) == 0 and require("bit").bor(value, mask) or value
		end
		return value
	elseif how == "choice" then
		return param.values[random(#param.values) + 1]
	elseif how == "boolean" then
		return random(4) > 0
	elseif how == "bits" then
		return random(4) == 0 and 0 or 4294967295 - random(3), random(3) == 0 and 0 or 4294967295
	elseif how == "handed" then
		return random(1000)
	elseif how == "string" then
		return ({ "", "name", ("long"):rep(50) })[random(3) + 1]
	elseif how == "id" or how == "handle" then
		return pick(param.kind)
	elseif how == "callback" then
		return callback(param.callback)
	elseif how == "exchange" then
		return whole(param.lo, param.hi)
	elseif param.origin and param.origin ~= "" then
		return pick("made by " .. param.origin)
	end
	local count = param.least == 1 and 1 or math.max(param.least or 0, random(5) == 0 and 200 or random(10))
	return param.memory and param.memory ~= "" and make(param.memory, count) or nil
end

-- What a field's name begins with. A quaternion's vector belongs to its scalar: both together have a length of 1.
local function group_of(field)
	return (("." .. field.path):match("^(.*)%.[^.]*$"):gsub("%.v$", ""))
end

function make(layout_name, count)
	local layout = plans.layouts[layout_name]
	local old = pick(layout_name)
	local is_filled = false
	for _, field in ipairs(layout and layout.fields or {}) do
		is_filled = is_filled or field.is_fixed
	end
	if old and random(is_filled and 50 or 3) > 0 and (count ~= 1 or old:size() >= 1) then
		return count == 1 and old.subarray and old:size() > 1 and old:subarray(random(old:size()), 1) or old
	end
	local memory = loaded.new[layout_name](count)
	for index = 0, (layout and count or 0) - 1 do
		-- What has to have a length of 1 never comes by chance: in every struct of numbers one is 1, and the others are 0.
		local is_unit, chosen, members = random(2) == 0, {}, {}
		for _, field in ipairs(layout.fields) do
			local group = group_of(field)
			members[group] = members[group] or {}
			table.insert(members[group], field)
		end
		-- In the order of the fields, so that a seed gives the same everywhere.
		for _, field in ipairs(layout.fields) do
			local group = group_of(field)
			chosen[group] = chosen[group] or members[group][random(#members[group]) + 1]
		end
		for _, field in ipairs(is_unit and layout.fields or {}) do
			if field.can_set and field.how == "float" and memory["set_" .. field.name] then
				local value = math.max(field.lo, math.min(field.hi, chosen[group_of(field)] == field and 1 or 0))
				if field.outer ~= "" then
					pcall(memory["set_" .. field.name], memory, index, random(field.outer_count), value)
				else
					pcall(memory["set_" .. field.name], memory, index, value)
				end
			end
		end
		for _, field in ipairs(layout.fields) do
			-- What isn't set has what the library starts with.
			if field.can_set and (random(2) == 0 or field.how == "id") and not (is_unit and field.how == "float") and memory["set_" .. field.name] then
				local one, two = value_for(field)
				if field.how == "memory" and field.per > 1 and field.memory ~= "" then
					one = make(field.memory, field.per * (random(5) + 1))
				elseif field.how == "memory" and field.factors[2] and field.memory ~= "" then
					-- Its length is what the other fields say, which come first.
					local product = 1
					for _, factor in ipairs(field.factors) do
						local get, set = memory["get_" .. factor:gsub("%.", "_")], memory["set_" .. factor:gsub("%.", "_")]
						if get(memory, index) < 2 then
							set(memory, index, random(9) + 2)
						end
						product = product * (get(memory, index) - field.less)
					end
					one = product <= 10000 and loaded.new[field.memory](product) or nil
				end
				if field.outer ~= "" then
					pcall(memory["set_" .. field.name], memory, index, random(field.outer_count), one, two)
				else
					pcall(memory["set_" .. field.name], memory, index, one, two)
				end
			end
		end
	end
	return memory
end

local function show(value)
	if type(value) == "table" then
		local layout, texts = nil, {}
		for _, own in pairs({ value.layout and plans.layouts[value.layout.name] }) do
			do
				layout = own.name
				for index = 0, math.min(value:size(), 9) - 1 do
					for _, field in ipairs(own.fields) do
						local get = value["get_" .. field.name]
						for j = 0, get and (field.outer ~= "" and field.outer_count or 1) - 1 or -1 do
							local ok, one, two = pcall(get, value, index, j)
							if ok and type(one) ~= "table" then
								texts[#texts + 1] = field.name .. "=" .. tostring(one) .. (two and "/" .. tostring(two) or "")
							end
						end
					end
				end
			end
		end
		return (layout or "object") .. (value.size and "[" .. value:size() .. "]" or "") .. "{" .. table.concat(texts, " ") .. "}"
	end
	return type(value) == "number" and ("%.9g"):format(value) or tostring(value)
end

table.sort(names)
local callable = {}
for _, own in ipairs(names) do
	callable[#callable + 1] = plans.calls[own] and not left_out[own] and own or nil
end
-- Functions that make something are called more often than those that end it, or there would never be much.
local weights = {}
for _, own in ipairs(callable) do
	local is_end, is_start = own:find("Destroy"), own:find("Create")
	for _ = 1, is_end and 2 or own:find("World$") and 10 or (is_start or own:find("_Step$")) and 40 or 4 do
		weights[#weights + 1] = own
	end
end
local file = assert(outside.open_log(log))
local worked, refusals = {}, {}
for step = 1, steps do
	local own = weights[random(#weights) + 1]
	-- What ends everything else is rare.
	while own:find("Destroy") and own:find("World$") and random(10) > 0 do
		own = weights[random(#weights) + 1]
	end
	local call, given, size, texts = plans.calls[own], {}, 0, {}
	for _, param in ipairs(call.params) do
		if param.index > 0 then
			local one, two = value_for(param)
			given[param.index] = one
			if param.how == "bits" then
				given[param.index + 1] = two
			end
			size = math.max(size, param.index + (param.how == "bits" and 1 or 0))
		end
	end
	for index = 1, size do
		texts[index] = show(given[index])
	end
	file:write(step, " ", own, "(", table.concat(texts, ", "), ")\n")
	file:flush()
	local results = { pcall(loaded.calls[own], unpack(given, 1, size)) }
	if results[1] then
		worked[own] = (worked[own] or 0) + 1
		-- What was good once is taken more often.
		for _, param in ipairs(call.params) do
			if param.memory ~= "" and not param.is_sealed and param.index > 0 then
				put(param.memory, given[param.index])
			end
		end
		local first = call.results[1]
		if first and (first.how == "id" or first.how == "handle") then
			put(first.kind, results[2])
		elseif first and first.memory ~= "" then
			put(first.is_sealed and "made by " .. own or first.memory, results[2])
		end
		for _, param in ipairs(call.params) do
			if param.is_sealed and param.index > 0 and given[param.index] then
				put("made by " .. own, given[param.index])
			end
		end
	else
		refusals[own] = tostring(results[2])
	end
	if step % 50 == 0 then
		outside.collectgarbage()
	end
end
file:close()
local count = 0
for _, own in ipairs(callable) do
	if worked[own] then
		count = count + 1
	else
		outside.print("never worked: " .. own .. ": " .. (refusals[own] or "not tried"))
	end
end
outside.print(count .. " of " .. #callable .. " functions worked")
