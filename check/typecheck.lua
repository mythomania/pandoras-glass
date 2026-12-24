-- The steps of the type checker in a row, for one file and all that it requires.
--
-- typecheck(check_names, read, find?) -> check. check_names: a checker of names.lua; read(path) -> the bytes of a file;
--   find: see unwritten.lua
-- check(path) -> program, errors. program: one of core.lua, or nil after errors in the syntax or the names
-- errors: { file, from, to, message, core? }[]. core: the core refused what the translation made of a program that it
--   had nothing against: a mistake in the checker, not in the program.
local core = require("core")
local syntax = require("syntax")
local translate = require("translate")

return function(check_names, read, find)
	return function(main)
		local files, errors, waiting = {}, {}, { main }
		while #waiting > 0 do
			local path = table.remove(waiting)
			if not files[path] then
				local chunk, problem = syntax.parse(read(path))
				if not chunk then
					problem.file = path
					return nil, { problem }
				end
				local result, found = check_names(path, chunk)
				files[path] = { chunk = chunk, declarations = result.declarations, requires = result.requires }
				for _, one in ipairs(found) do
					one.file = path
					errors[#errors + 1] = one
				end
				for _, required in ipairs(result.requires) do
					waiting[#waiting + 1] = required.file
				end
			end
		end
		if #errors > 0 then
			return nil, errors
		end
		local program
		program, errors = translate(files, main, find)
		if #errors == 0 then
			for _, problem in ipairs(core.check(program)) do
				local at = problem.at or { file = main, from = 1, to = 1 }
				errors[#errors + 1] = { file = at.file, from = at.from, to = at.to, message = problem.message, core = true }
			end
		end
		return program, errors
	end
end
