-- Functions that use each other, in circles or not, defined in any order: fields of a table, methods of a class, or locals.
--
-- circles(random, name, is_number?) -> source, calls, wrong. name(prefix) -> a new name
--   calls: how to call each from the outside, as formats for its second argument. It gives that back, whatever it is
--   is_number: that has to be a number, and some use the result of another as one. wrong: the same with one of these uses
--     as a string, or nil if there is none
local function circles(random, name, is_number)
	--: is(random, Function({ Number }, { Number })); is(name, Function({ String }, { String }))
	--: is(is_number, Optional(Boolean))
	--: returns(String, List(String), Optional(String))
	local kind, count = random(3), 1 + random(4)
	local owner, functions = name(kind == 2 and "C" or "M"), {}
	for index = 1, count do
		functions[index] = name("c")
	end
	local lines, definitions, calls = {}, {}, {}
	if kind < 3 then
		lines[1] = "local " .. owner .. " = {}"
	end
	if kind == 2 then
		lines[2] = owner .. ".__index = " .. owner
		definitions[1] = "function " .. owner .. ".new() return setmetatable({}, " .. owner .. ") end"
	end
	-- The last local one is a `local function`, the others are declared before all.
	if kind == 3 then
		lines[1] = "local " .. table.concat(functions, ", ", 1, count - 1)
	end
	for index, own in ipairs(functions) do
		-- How this one calls another.
		local function call(other)
			local target = assert(functions[other])
			return (kind == 1 and owner .. "." .. target or kind == 2 and "self:" .. target or target) .. "(n - 1, x)"
		end
		-- A local can't be used above its declaration.
		local others = kind == 3 and index < count and count - 1 or count
		local body = "(n, x) if n <= 0 then return x elseif n % 2 == 0 then return " .. call(random(others)) .. " end return "
			.. call(random(others)) .. " end"
		-- What this one gives, it only has from others. Each uses one before it here, so they end at one that has it.
		if index > 1 and random(2) == 1 then
			body = "(n, x) return " .. call(random(index - 1)) .. " end"
		end
		if is_number and random(2) == 1 then
			body = body:gsub("^%(n, x%)", function(params)
				return params .. " if n > 0 then local _ = " .. call(random(others)) .. " + 1 end"
			end)
		end
		if kind == 3 and index == count then
			lines[#lines + 1] = random(2) == 1 and "" or "local function between" .. own .. "() return 1 end"
			definitions[#definitions + 1] = "local function " .. own .. body
		elseif kind == 3 then
			definitions[#definitions + 1] = random(2) == 1 and "function " .. own .. body or own .. " = function" .. body
		elseif kind == 2 then
			definitions[#definitions + 1] = "function " .. owner .. ":" .. own .. body
		else
			definitions[#definitions + 1] = random(2) == 1 and "function " .. owner .. "." .. own .. body
				or owner .. "." .. own .. " = function" .. body
		end
		calls[index] = (kind == 1 and owner .. "." or kind == 2 and owner .. ".new():" or "") .. own .. "(" .. random(6) .. ", %s)"
	end
	for index = #definitions, 2, -1 do
		local other = random(index)
		definitions[index], definitions[other] = definitions[other], definitions[index]
	end
	for index, definition in ipairs(definitions) do
		lines[#lines + 1] = definition
		if random(4) == 1 and index < #definitions then
			lines[#lines + 1] = "local " .. name("step") .. " = " .. random(9)
		end
	end
	for _, call in ipairs(is_number and calls or {}) do
		lines[#lines + 1] = "local _ = " .. call:gsub("%%s", "1")
	end
	local source = table.concat(lines, "\n")
	local wrong, found = source:gsub("%) %+ 1 end", "):upper() end", 1)
	return source, calls, found == 1 and wrong or nil
end
return circles
