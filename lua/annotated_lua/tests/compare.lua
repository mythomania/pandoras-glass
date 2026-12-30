-- Compares the parser with LuaJIT on a source, and prints and counts the differences. compare(outside) -> compare;
-- outside: what starting.lua hands to a program
local syntax = require("annotated_lua.syntax")
local tree = require("annotated_lua.tests.tree")
local checker = require("annotated_lua.names")

local nothing = { globals = {}, modules = {} }
local check_names = checker({ provided = nothing, annotation_names = {}, module_roots = {}, unrestricted_files = {} }, nothing, {})

return function(outside)
	local compare = { failures = 0, code_limits = 0 }
	-- `original`: what `source` was made from; what is printed starts shortly before their first difference.
	function compare.report(name, message, source, original)
		compare.failures = compare.failures + 1
		if compare.failures <= 20 then
			outside.print("FAIL " .. name .. ": " .. message)
			if original then
				local at = 1
				while source:byte(at) == original:byte(at) and at <= #source do
					at = at + 1
				end
				outside.print(("%q"):format(source:sub(math.max(at - 60, 1), at + 120)))
			end
		end
	end

	-- What cannot be known without generating LuaJIT's bytecode.
	local function is_code_limit(message)
		return message:find("too many registers") or message:find("too complex") or message:find("control structure too long")
			or message:find("too many constants") or message:find("has more than %d+ constants")
	end

	-- Whether both accept the source, or nothing when they differ.
	function compare.verdict(name, source, original)
		local ran, chunk, problem = pcall(syntax.parse, source)
		if not ran then
			compare.report(name, "the parser failed: " .. tostring(chunk), source, original)
			return nil
		end
		local compiled, message = outside.compile(source)
		if compiled and not chunk then
			compare.report(name, "only LuaJIT accepts: " .. problem.message .. " at " .. problem.from, source, original)
			return nil
		elseif chunk and not compiled then
			if is_code_limit(message) then
				compare.code_limits = compare.code_limits + 1
				return nil
			end
			compare.report(name, "only the parser accepts: " .. message, source, original)
			return nil
		elseif not chunk then
			if not (problem.from >= 1 and problem.from <= #source + 1 and problem.to <= #source) then
				compare.report(name, "error outside of the source: " .. problem.message, source, original)
			end
			return false
		end
		local sound, difference = pcall(tree.check, chunk, source, outside.evaluate)
		if not sound then
			compare.report(name, difference, source, original)
		end
		return true, chunk
	end

	function compare.code(name, source, chunk, original)
		local same, message = tree.same_code(chunk, source, outside.compile)
		if not same then
			compare.report(name, message, source, original)
		end
		-- With a name of its own for each variable, the code is the same only if every name led to the right one.
		local result = check_names(name, chunk)
		local names, count = {}, 0
		for node, declaration in pairs(result.declarations) do
			-- LuaJIT compiles `for ... in` otherwise when what is called there has one of these names.
			if declaration.type == "Id" and declaration.name ~= "pairs" and declaration.name ~= "next" then
				if not names[declaration] then
					count = count + 1
					names[declaration] = "variable_" .. count
				end
				names[node] = names[declaration]
			end
		end
		same, message = tree.same_code(chunk, source, outside.compile, names)
		if not same then
			compare.report(name, "names lead to other variables: " .. message, source, original)
		end
	end

	return compare
end
