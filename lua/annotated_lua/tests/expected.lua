-- The errors that programs are expected to have, kept in a file next to them, as rustc does for its UI tests: a program
-- can be refused for a wrong reason. expected(outside, file) -> check
-- check(name, outcome, sources) -> whether the errors are those in the file, and the ones of that name there as text.
--   With "fill" as the argument of the test it prints the file as it would be now, to be read before it is used.
return function(outside, file)
	local fill = outside.arguments[1] == "fill"
	local expected, name = {}, nil
	for line in outside.read(outside.directory .. "../../data/tests/annotated_lua/" .. file):gmatch("[^\n]+") do
		name = line:match("^== (.*)") or name
		expected[name] = expected[name] and expected[name] .. "\n" .. line or ""
	end
	return function(name, outcome, sources)
		local errors = {}
		for index, one in ipairs(outcome.errors) do
			local path = one.file:gsub("%.lua$", "")
			local _, breaks = sources[path]:sub(1, one.from - 1):gsub("\n", "")
			errors[index] = "\n" .. (path == "main" and "" or one.file .. ":") .. breaks + 1 .. ": " .. one.message
				.. (one.help and "\n   help: " .. one.help or "")
		end
		errors = table.concat(errors)
		if fill then
			if errors ~= "" then
				outside.print("== " .. name .. errors)
			end
			return true, ""
		end
		return errors == (expected[name] or ""), expected[name] or ""
	end
end
