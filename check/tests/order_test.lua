-- order_test.lua <seed> <programs>: moves declarations of types and definitions of functions around in random programs
-- without some or all of their types. That must not change whether a program passes, nor any type that is found, nor
-- what an importer finds in a file.
local outside = ...
local both = require("tests.both")(outside)
local core = require("core")
local programs = require("tests.programs")
local syntax = require("syntax")
local written = require("tests.written")

local seed, count = tonumber(outside.arguments[1]), tonumber(outside.arguments[2])

-- The statements of a file as { text, kind?, name? }[]. kind: "types" for what can be anywhere, "function" for what can
-- change places with another one next to it
local function pieces(source)
	local list, chunk = {}, assert(syntax.parse(source))
	for index, node in ipairs(chunk.body) do
		local following = chunk.body[index + 1]
		local text = source:sub(node.from, following and following.from - 1 or #source)
		local kind, name
		if node.type == "Annotation" then
			kind = "types"
			for _, statement in ipairs(node.statements) do
				local is_extends = statement.type == "CallStatement" and statement.call.callee.name == "extends"
				-- A type that mentions a class or a module can only come after it.
				kind = (statement.type == "Assign" or is_extends) and not text:find("%f[%w]C%d") and not text:find("m%d%.")
					and kind or nil
			end
		elseif node.type == "LocalFunction" or node.type == "FunctionStatement" or node.type == "Function" then
			kind, name = "function", text:match("^local function ([%w_]+)") or text:match("^function [%w_]+[.:]([%w_]+)")
		end
		local last = list[#list]
		if node.type == "Annotation" and not kind and last and not text:find("^%-%-: [%w]+ = ") then
			-- What is said about the statement before it.
			last.text = last.text .. text
		else
			list[#list + 1] = { text = text, kind = name and kind or kind == "types" and kind or nil, name = name }
		end
	end
	return list
end

local function moved(source, random)
	local rest, types = {}, {}
	for _, piece in ipairs(pieces(source)) do
		local list = piece.kind == "types" and types or rest
		list[#list + 1] = piece
	end
	for _ = 1, 3 do
		for index = 1, #rest - 1 do
			local a, b = rest[index], rest[index + 1]
			if a.kind and b.kind and random(2) == 1 and not a.text:find("%f[%w_]" .. b.name .. "%f[^%w_]")
				and not b.text:find("%f[%w_]" .. a.name .. "%f[^%w_]") then
				rest[index], rest[index + 1] = b, a
			end
		end
	end
	local last = #rest
	if last > 0 and rest[last].text:find("^return") then
		last = last - 1
	end
	for _, piece in ipairs(types) do
		last = last + 1
		table.insert(rest, random(last), piece)
	end
	local texts = {}
	for index, piece in ipairs(rest) do
		texts[index] = piece.text:gsub("%s*$", "\n")
	end
	return table.concat(texts)
end

-- { [path and name of a local or a function's parameters] = type }. All names in these programs are different
local function types_of(program, only)
	local found = {}
	for path, types in pairs(program.types) do
		for node, one in pairs(types) do
			if node.name and (not only or path == only) then
				local key = path .. " " .. node.name
				local text = core.show(one)
				if not found[key] or text < found[key] then
					found[key] = text
				end
			end
		end
	end
	return found
end

local function difference(a, b)
	for key, text in pairs(a) do
		if b[key] ~= text then
			return key .. " is " .. text .. ", then " .. tostring(b[key])
		end
	end
	return nil
end

local tries, passes, failures = 0, 0, 0
local function fail(number, why)
	failures = failures + 1
	if failures <= 5 then
		outside.print("FAIL " .. number .. ": " .. why)
	end
end

for number = seed, seed + count - 1 do
	local sources = programs(outside.random(number))(0)
	if not both(sources).passed then
		goto next
	end
	local list = written.find(sources)
	local random = outside.random(number)
	local left_out = {}
	for _, one in ipairs(list) do
		left_out[#left_out + 1] = random(4) > number % 5 and one or nil
	end
	sources = written.without(sources, left_out)
	local changed = {}
	for name, source in pairs(sources) do
		changed[name] = source
	end
	for _, name in ipairs({ "m1", "m2", "main" }) do
		changed[name] = sources[name] and moved(sources[name], random)
	end
	tries = tries + 1
	local before, after = both(sources), both(changed)
	if before.broken or after.broken then
		fail(number, before.broken or after.broken)
	elseif before.passed ~= after.passed then
		fail(number, "without moving: " .. tostring(before.text or "passes") .. "; then: " .. tostring(after.text or "passes"))
	elseif before.passed then
		passes = passes + 1
		local why = difference(types_of(before.program), types_of(after.program))
		if why then
			fail(number, why)
		end
	end
	if sources.m1 and before.program then
		local alone = both({ main = sources.m1, m1 = sources.m2 and sources.m2, m2 = sources.m2 })
		if alone.program and not sources.m1:find("require", 1, true) then
			local as_module, as_main = types_of(before.program, "m1.lua"), types_of(alone.program, "main.lua")
			for key, text in pairs(as_module) do
				local other = as_main[(key:gsub("^m1%.lua", "main.lua"))]
				if other ~= text then
					fail(number, key .. " is " .. text .. ", and " .. tostring(other) .. " without an importer")
					if count == 1 then
						outside.print("---- m1\n" .. sources.m1 .. "---- main\n" .. sources.main)
						for _, problem in ipairs(before.errors) do
							outside.print(problem.file .. " " .. problem.message)
						end
					end
					break
				end
			end
		end
	end
	::next::
end
outside.print(("%d programs in another order: %d pass, %d failures"):format(tries, passes, failures))
return failures == 0
