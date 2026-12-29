-- patterns_test.lua: what patterns.lua reads in formats and patterns against what LuaJIT does, for all short ones
local outside = ...
local types = require("annotated_lua.types")({ level = 0, assigned = require("annotated_lua.assigned")() })
local patterns = require("annotated_lua.patterns")(types)

local tried, failures = 0, 0
local function expect(condition, what, text)
	tried = tried + 1
	if not condition then
		failures = failures + 1
		if failures <= 5 then
			outside.print("FAIL " .. what .. " " .. text)
		end
	end
end
-- Calls visit with every row of up to `length` parts.
local function each(parts, length, visit, text)
	for _, part in ipairs(parts) do
		visit((text or "") .. part)
		if length > 1 then
			each(parts, length - 1, visit, (text or "") .. part)
		end
	end
end

each({ "%", "5", "0", ".", "d", "s", "-", "x" }, 5, function(text)
	local wanted = patterns.format(text)
	local works = pcall(string.format, text, 1, 1, 1, 1, 1)
	expect((wanted ~= nil) == works, "format", text)
	if wanted and #wanted > 0 then
		expect(not pcall(string.format, text, unpack({ 1, 1, 1, 1, 1 }, 1, #wanted - 1)), "arguments of", text)
	end
end)

each({ "%", "(", ")", "[", "]", "^", "a", "b", "-" }, 5, function(text)
	for _, subject in ipairs({ "", "a", "ab", "(a)", "]a", "^" }) do
		local found = { pcall(string.match, subject, text) }
		if found[1] and found[2] ~= nil then
			local results = patterns.signature("match", { pattern = text }).results
			expect(#results == #found - 1 and not results.rest, "captures of", text)
			for index, result in ipairs(results) do
				local is_number = false
				for _, member in ipairs(result.members or { result }) do
					is_number = is_number or member == types.NUMBER
				end
				expect(is_number == (type(found[index + 1]) == "number"), "a capture of", text)
			end
		end
	end
end)
outside.print(("%d formats and patterns, %d failures"):format(tried, failures))
return failures == 0
