-- The steps of the type checker in a row, for a file and all that it requires, or for many files.
--
-- typecheck(check_names, read, find?) -> check, check_all. check_names: a checker of names.lua; read(path) -> the bytes
--   of a file; find: see unwritten.lua, in place of find.lua
-- check(path) -> program, errors. program: one of core.lua, or nil after errors in the syntax or the names
-- check_all(paths) -> errors, those of each file once
-- errors: of the form in source_file.lua. core: the core refused what the translation made of a program that it had
--   nothing against: a mistake in the checker, not in the program.
local core = require("core")
local locals = require("locals")
local syntax = require("syntax")
local translate = require("translate")

return function(check_names, read, find)
	-- { source, chunk, declarations, requires, errors } or { source, errors }
	local parsed = {}
	local function parse(path)
		if not parsed[path] then
			local source = read(path)
			local chunk, problem = syntax.parse(source)
			local result, found
			if chunk then
				result, found = check_names(path, chunk)
			else
				result, found = {}, { problem }
			end
			for _, one in ipairs(found) do
				one.file = path
			end
			parsed[path] = { source = source, chunk = chunk, declarations = result.declarations, requires = result.requires,
				errors = found }
		end
		return parsed[path]
	end

	-- A file and what it requires, directly or not: { [path] = one of parsed }, and the first in which nothing can be read
	local function collect(main)
		local files, waiting = {}, { main }
		while #waiting > 0 do
			local path = table.remove(waiting)
			if not files[path] then
				files[path] = parse(path)
				if not files[path].chunk then
					return files, files[path]
				end
				for _, required in ipairs(files[path].requires) do
					waiting[#waiting + 1] = required.file
				end
			end
		end
		return files
	end

	-- mains: paths of files. collected: these and all that they require, without errors in the syntax or the names
	local function check_types(mains, collected)
		local files = {}
		for path, one in pairs(collected) do
			files[path] = { source = one.source, chunk = one.chunk, declarations = one.declarations, requires = one.requires }
		end
		local program, errors = translate(files, mains, find)
		if #errors == 0 then
			for _, problem in ipairs(core.check(program)) do
				local at = problem.at or { file = mains[1], from = 1, to = 1 }
				errors[#errors + 1] = { file = at.file, from = at.from, to = at.to, message = problem.message, core = true }
			end
		end
		return program, errors
	end

	local function check(main)
		local collected, unreadable = collect(main)
		local errors = {}
		for _, one in pairs(unreadable and { unreadable } or collected) do
			for _, problem in ipairs(one.errors) do
				errors[#errors + 1] = problem
			end
		end
		if #errors > 0 then
			return nil, errors
		end
		return check_types({ main }, collected)
	end

	local function check_all(paths)
		local errors, seen = {}, {}
		local function add(problem)
			local key = problem.file .. " " .. problem.from .. " " .. problem.message
			if not seen[key] then
				seen[key] = true
				errors[#errors + 1] = problem
			end
		end
		-- What another of the files requires is checked with that one.
		local required, collected = {}, {}
		for _, path in ipairs(paths) do
			collected[path] = collect(path)
			for other in pairs(required[path] and {} or collected[path]) do
				required[other] = other ~= path or required[other]
			end
		end
		local together, all = {}, {}
		for _, path in ipairs(paths) do
			local is_good = true
			for _, one in pairs(collected[path]) do
				is_good = is_good and #one.errors == 0
				for _, problem in ipairs(one.errors) do
					add(problem)
				end
			end
			if is_good and not required[path] then
				if locals.returns_at_end(parsed[path].chunk) then
					together[#together + 1] = path
					for other, one in pairs(collected[path]) do
						all[other] = one
					end
				else
					for _, problem in ipairs(select(2, check_types({ path }, collected[path]))) do
						add(problem)
					end
				end
			end
		end
		for _, problem in ipairs(#together > 0 and select(2, check_types(together, all)) or {}) do
			add(problem)
		end
		return errors
	end
	return check, check_all
end
