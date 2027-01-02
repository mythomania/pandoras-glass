-- order_test.lua <seed> <programs>: moves declarations of types and definitions of functions around in random programs
-- without some or all of their types. That must not change whether a program is accepted, nor what it does. The only
-- exception is a table that is made for a OneOf before anything says so: it needs a type.
local outside = ...
local run = require("annotated_lua.tests.runner")(outside)
local move = require("annotated_lua.tests.at_the_top")(outside)
local programs = require("annotated_lua.tests.programs")
local syntax = require("annotated_lua.syntax")
local written = require("annotated_lua.tests.written")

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
				-- A type that mentions a class or a module can only come after it, and an `extends` counts from where it is.
				kind = (statement.type == "Assign" or statement.type == "FunctionDecl") and not text:find("%f[%w]C%d") and not text:find("m%d%.")
					and kind or nil
			end
		elseif node.type == "LocalFunction" or node.type == "FunctionDecl" then
			kind, name = "function", text:match("^local function ([%w_]+)") or text:match("^function [%w_]+[.:]([%w_]+)")
		end
		local last = list[#list]
		if node.type == "Annotation" and not kind and last and not text:find("^%-%-: [%w]+ = ") and not text:find("^%-%-: function ") then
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

local tries, passes, failures = 0, 0, 0
-- program_versions: { title, sources }[], the programs that were compared
local function fail(number, why, program_versions)
	failures = failures + 1
	if failures <= 5 then
		outside.print("FAIL " .. number .. ": " .. why)
		for _, version in ipairs(program_versions) do
			outside.print("== " .. version[1])
			for _, name in ipairs({ "m1", "m2", "main" }) do
				if version[2][name] then outside.print("-- " .. name .. "\n" .. version[2][name]) end
			end
		end
	end
end

for number = seed, seed + count - 1 do
	local sources = programs(outside.random(number))(0)
	for name, one in pairs(sources) do
		sources[name] = move(one)
	end
	if #run(sources, true).errors > 0 then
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
	local before, after = run(sources), run(changed)
	local problem = after.errors[1] or before.errors[1]
	local program_versions = { { "before moving", sources }, { "after moving", changed } }
	if before.broken or after.broken then
		fail(number, before.broken or after.broken, program_versions)
	elseif (#before.errors == 0) ~= (#after.errors == 0) and not problem.message:find("as an E%d+, but isn.t declared as one") then
		fail(number, (#before.errors == 0 and "only after moving: " or "only before moving: ") .. problem.message, program_versions)
	elseif #before.errors == 0 then
		passes = passes + 1
		if before.crash or after.crash then
			fail(number, before.crash or after.crash, program_versions)
		elseif tostring(before.failed):gsub(":%d+:", "") ~= tostring(after.failed):gsub(":%d+:", "") then
			fail(number, "it ends with " .. tostring(before.failed) .. ", and with " .. tostring(after.failed) .. " after moving", program_versions)
		end
	end
	::next::
end
outside.print(("%d programs in another order: %d accepted, %d failures"):format(tries, passes, failures))
return failures == 0
