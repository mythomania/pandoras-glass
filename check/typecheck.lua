-- The type checker, for whoever asks: it finds the errors of files and of all that they require. If it is asked again,
-- only what a change can concern is looked at again: section 5 of docs/types.md, "Checking again".
--
-- typecheck(check_names, read) -> check, check_all, use_names
--   check_names: a checker of names.lua. read(path) -> the bytes of a file; it is called once for each file that is
--     needed, each time that something is checked
-- check(path) -> program, errors: of one file, with those that it requires. program: { files = { [path] = file of
--   core.lua }, main = path, results = type[], types = { [path] = { [node] = type } } }, or nil after errors in the syntax
--   or the names
-- check_all(paths) -> errors, those of each file once
-- use_names(check_names): replaces it, which is needed when files were added, removed or renamed
-- errors: of the form in source_file.lua. core: the core refused what the translation made of a program that it had
--   nothing against: a mistake in the checker, not in the program.
local core = require("core")
local locals = require("locals")
local seal = require("seal")
local syntax = require("syntax")
local translate = require("translate")

-- What an error is sorted by. Only one that says the same at the same place is kept, so the rest decides which.
local function sort_keys(found)
	local keys = { found.file, found.from, found.to, found.message, found.text or "" }
	for index = 1, table.maxn(found.places or {}) do
		local place = found.places[index]
		if place then
			keys[#keys + 1] = ("%s %09d %09d %s"):format(place.file or place.line or found.file, place.from, place.to,
				place.text or "")
		end
	end
	return keys
end

local function sort_by_place(errors)
	local keys = {}
	for _, found in ipairs(errors) do
		keys[found] = sort_keys(found)
	end
	table.sort(errors, function(a, b)
		a, b = keys[a], keys[b]
		for index = 1, math.max(#a, #b) do
			if a[index] ~= b[index] then
				return a[index] == nil or b[index] ~= nil and a[index] < b[index]
			end
		end
		return false
	end)
end

-- One error for each mistake, of a sorted list. Those of a file are kept for the next time, so they don't change.
local function one_for_each(list)
	local distinct, first_of = {}, {}
	for _, found in ipairs(list) do
		local last, first = distinct[#distinct], found.cause and first_of[found.cause]
		if first then
			if found.beside then
				first.places[#first.places + 1] = { file = found.file, from = found.from, to = found.to, text = found.beside }
			elseif found.from ~= first.from or found.file ~= first.file then
				first.also = first.also or {}
				first.also[#first.also + 1] = { file = found.file, from = found.from, to = found.to }
			end
		elseif not last or last.file ~= found.file or last.from ~= found.from or last.message ~= found.message then
			local one = { file = found.file, from = found.from, to = found.to, message = found.message, text = found.text,
				places = {} }
			for index, place in pairs(found.places or {}) do
				one.places[index] = place
			end
			distinct[#distinct + 1] = one
			if found.cause then
				first_of[found.cause] = one
			end
		end
	end
	return distinct
end

return function(check_names, read)
	-- Text and names -----------------------------------------------------------------------------------------------

	-- [path]: { source, chunk?, declarations, requires = { file, call }[], errors, check_names }. It is another object
	-- if and only if something in it is different.
	local parsed = {}
	local is_fresh = {}  -- [path]: whether it was read since somebody asked

	local function same_names(a, b)
		if #a.requires ~= #b.requires or #a.errors > 0 or #b.errors > 0 then
			return false
		end
		for index, one in ipairs(a.requires) do
			local other = b.requires[index]
			if one.file ~= other.file or one.call ~= other.call then
				return false
			end
		end
		return true
	end

	local function parse(path)
		local before = parsed[path]
		if is_fresh[path] then
			return before
		end
		is_fresh[path] = true
		local source = read(path)
		local is_same = before and before.source == source
		if is_same and before.check_names == check_names then
			return before
		end
		local chunk, problem
		if is_same then
			chunk, problem = before.chunk, before.problem
		else
			chunk, problem = syntax.parse(source)
		end
		local result, found = { requires = {} }, { problem }
		if chunk then
			result, found = check_names(path, chunk)
		end
		for _, one in ipairs(found) do
			one.file = path
		end
		local now = { source = source, chunk = chunk, problem = problem, declarations = result.declarations,
			requires = result.requires, errors = found, check_names = check_names }
		if is_same and chunk and same_names(before, now) then
			before.check_names = check_names
			return before
		end
		parsed[path] = now
		return now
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

	-- Types of one file --------------------------------------------------------------------------------------------

	-- [path]: what was found for a file in each role the last times, the latest first: { file, result, parsed, required,
	-- refused_key, shows, has_looked }[], at most MOST_ENTRIES. file, result: see translate.lua. required:
	-- { path, entry? }[], what it was checked with.
	-- shows: a number that is the same as before if what others see of the file is the same.
	-- An entry stays valid when a file that it was checked with is replaced by one that shows the same, unless it has
	-- looked inside: see seal.lua. But it still refers to the one from before. So before a file is checked again, all that
	-- it requires is made to refer to what is there now, as a type is only equal to itself.
	local entries = {}
	local last_shown = 0
	-- A file with a `require` that isn't possible is checked twice: before that is known, and then with it refused. So is
	-- whatever requires it. The next time, the same happens again.
	local MOST_ENTRIES = 2
	local function kept(path, role)
		entries[path] = entries[path] or {}
		entries[path][role] = entries[path][role] or {}
		return entries[path][role]
	end

	local function key_of(refused)
		local texts = {}
		for call, message in pairs(refused) do
			texts[#texts + 1] = call.from .. " " .. message
		end
		table.sort(texts)
		return table.concat(texts, "\n")
	end

	local check_file

	-- Whether an entry only refers to what is there now, directly or not. found: { [path] = entry }
	local function is_up_to_date(entry, found, seen)
		seen = seen or {}
		if seen[entry] == nil then
			seen[entry] = true
			for _, one in ipairs(entry.required) do
				if one.entry and (one.entry ~= found[one.path] or not is_up_to_date(one.entry, found, seen)) then
					seen[entry] = false
				end
			end
		end
		return seen[entry]
	end

	-- Whether what was found for a file is what would be found now. required: { path, entry? }[]
	local function is_valid(entry, required, refused_key, found)
		if entry.parsed ~= parsed[entry.path] or entry.refused_key ~= refused_key or #entry.required ~= #required then
			return false
		end
		for index, one in ipairs(required) do
			local before = entry.required[index]
			if before.path ~= one.path or (before.entry and before.entry.shows) ~= (one.entry and one.entry.shows) then
				return false
			end
		end
		return not entry.has_looked or is_up_to_date(entry, found)
	end

	-- role, refused: see translate.lua. required: what the file requires, in the order of its text, without an entry for
	-- one that comes later in a circle
	local function check_file(path, role, required, refused)
		local earlier, refused_key = kept(path, role), key_of(refused)
		local requires = {}
		for index, one in ipairs(parsed[path].requires) do
			requires[one.call] = required[index].entry and required[index].entry.file or { path = one.file }
		end
		local watch = {}
		local entry = { path = path, parsed = parsed[path], required = required, refused_key = refused_key }
		seal.reading(watch, function()
			entry.file, entry.result = translate(path, parsed[path], requires, role, refused)
		end)
		entry.has_looked = watch.has_looked
		for _, before in ipairs(role ~= "main" and earlier or {}) do
			if not entry.shows and seal.same(before.file, entry.file) then
				entry.shows = before.shows
			end
		end
		if not entry.shows then
			last_shown = last_shown + 1
			entry.shows = last_shown
		end
		table.insert(earlier, 1, entry)
		for index = #earlier, 2, -1 do
			-- One of an older text can't be valid again.
			if index > MOST_ENTRIES or earlier[index].parsed ~= entry.parsed then
				table.remove(earlier, index)
			end
		end
		return entry
	end

	-- What the core says about a file, and what the file provides. That is only asked if nothing else is wrong.
	local function check_core(entry)
		if not entry.core_errors then
			local checked = {}
			for _, one in ipairs(entry.required) do
				if one.entry then
					checked[one.path] = select(2, check_core(one.entry))
				end
			end
			entry.core_errors, entry.provided = core.check(entry.result.core, checked)
		end
		return entry.core_errors, entry.provided
	end

	-- Programs ----------------------------------------------------------------------------------------------------

	-- mains: the paths of files that run one after the other, or of one. All that they require can be read.
	local function check_types(mains)
		local refused = {}  -- [path]: { [Call] = message }
		-- { [path] = entry }, the paths, each after what it requires, and { [path] = its place there }
		local found, in_order, place

		-- The entries of what a file requires. In a circle, one that comes later has none.
		local function entries_for(path)
			local required = {}
			for index, one in ipairs(parsed[path].requires) do
				local comes_before = place[one.file] and (not place[path] or place[one.file] < place[path])
				required[index] = { path = one.file, entry = comes_before and found[one.file] or nil }
			end
			return required
		end

		-- Makes what a file requires refer to what is there now, and then the file, if it doesn't.
		local bring_up_to_date
		local function bring_required_up_to_date(path)
			for _, one in ipairs(entries_for(path)) do
				if one.entry then
					bring_up_to_date(one.path)
				end
			end
		end
		function bring_up_to_date(path)
			if not is_up_to_date(found[path], found) then
				bring_required_up_to_date(path)
				found[path] = check_file(path, "required", entries_for(path), refused[path] or {})
			end
		end

		local function check_with_required(path, role)
			if found[path] ~= nil then
				return
			end
			found[path] = false
			for _, one in ipairs(parsed[path].requires) do
				check_with_required(one.file, "required")
			end
			local required, refused_key = entries_for(path), key_of(refused[path] or {})
			for _, entry in ipairs(kept(path, role)) do
				-- One that refers to what is there now is better: it doesn't have to be brought up to date for others.
				if (not found[path] or not is_up_to_date(found[path], found))
					and is_valid(entry, required, refused_key, found) then
					found[path] = entry
				end
			end
			if not found[path] then
				bring_required_up_to_date(path)
				found[path] = check_file(path, role, entries_for(path), refused[path] or {})
			end
			in_order[#in_order + 1] = path
			place[path] = #in_order
		end

		-- Which calls of `require` aren't possible, in the order in which the program comes to them.
		local function find_refused()
			local all, state = {}, {}
			local function run(path)
				state[path] = "running"
				all[path] = {}
				for _, call in ipairs(found[path].result.calls) do
					if state[call.path] == "running" then
						all[path][call.node] = "'" .. call.path .. "' requires itself"
					elseif not state[call.path] and not call.is_first then
						all[path][call.node] = "'" .. call.path .. "' would run here for the first time: require it at the top of the file"
					elseif not state[call.path] then
						run(call.path)
					end
				end
				state[path] = "done"
			end
			for _, path in ipairs(mains) do
				if not state[path] then
					run(path)
				end
			end
			return all
		end

		local is_same
		repeat
			found, in_order, place = {}, {}, {}
			for _, path in ipairs(mains) do
				check_with_required(path, #mains == 1 and "main" or "part")
			end
			local now = find_refused()
			is_same = true
			for path in pairs(found) do
				is_same = is_same and key_of(refused[path] or {}) == key_of(now[path] or {})
			end
			refused = now
		until is_same

		local errors = {}
		for index, path in ipairs(in_order) do
			in_order[index] = found[path]
			for _, problem in ipairs(found[path].result.errors) do
				errors[#errors + 1] = problem
			end
		end
		sort_by_place(errors)
		errors = one_for_each(errors)
		for _, entry in ipairs(#errors == 0 and in_order or {}) do
			for _, problem in ipairs(check_core(entry)) do
				local at = problem.at or { file = entry.path, from = 1, to = 1 }
				errors[#errors + 1] = { file = at.file, from = at.from, to = at.to, message = problem.message, core = true }
			end
		end
		return in_order, errors
	end

	-- Asking ------------------------------------------------------------------------------------------------------

	local function check(main)
		is_fresh = {}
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
		local in_order, found = check_types({ main })
		local program = { files = {}, main = main, types = {} }
		for _, entry in ipairs(in_order) do
			program.files[entry.path], program.types[entry.path] = entry.result.core, entry.result.types
		end
		program.results = program.files[main].results
		return program, found
	end

	local function check_all(paths)
		is_fresh = {}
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
		local together = {}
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
				else
					for _, problem in ipairs(select(2, check_types({ path }))) do
						add(problem)
					end
				end
			end
		end
		for _, problem in ipairs(#together > 0 and select(2, check_types(together)) or {}) do
			add(problem)
		end
		return errors
	end

	local function use_names(now)
		check_names = now
	end
	return check, check_all, use_names
end
