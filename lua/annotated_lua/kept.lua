-- What earlier runs found of files without errors, so that a file is only walked if its result can be different.
-- docs/types.md, "Checking only what changed", says what a result depends on and why that is all.
--
-- kept(cache, resolve, results, renew) -> kept. cache: a store of cache.lua. resolve: of names.lua. results: those of
-- checker.lua, where each file that others require is found before them. renew(path): walks a file again whose entries
-- somebody deleted, and adds it
--   kept.requires(path, hash) -> key, requires, uses. hash: of its source. requires: the paths, in the order of the
--     source, or nil if it isn't known. uses: what it took of each when it was last walked, see `add`
--   kept.find(key, requires, uses) -> the result, or nil if it isn't known. at: the key that it is kept by, which `add` also gives to one
--   kept.types(result) -> packed, as of interface.lua, or nil if somebody deleted it since then
--   kept.add(path, result, keep): of a file that was walked: gives it an identity and its units. keep: { key, modules,
--     requires, uses } if it has no error, and only then it is kept. modules: the names that it requires, as they are
--     written. uses[index]: false if it can depend on all of that file, or { fields, names }: the keys that it reads of
--     the table that the file returns, and the types of that file that it names, both sorted
--   kept.forget(path): its result can be another one from now on. Only for a file that no other one requires
--
-- The entries of a file:
--   what it requires and uses, by its path and its source: { modules, uses }
--   its result, by the same and the units that it depends on: { identity, known_files as a list, undeclared_functions }. Its types
--     { list, places, files, unit_keys, firsts, root } and its units, each with the hash of its stream and its edges,
--     are beside it. They are only read when a file that requires it is walked, or when one that it requires has changed
--   a way to its result, by the same and the identities of all that it requires: { identity, known_files, undeclared_functions, where }.
--     When nothing has changed, this is all that is read
-- The identity of a file stands for all that others can depend on: its units and all units that those lead to.
return function(cache, resolve, results, renew)
	local kept = {}

	-- Texts as one, so that those which differ in where one ends and the next begins stay different.
	local function join(parts)
		for index = 1, #parts do
			local part = tostring(parts[index])
			parts[index] = #part .. " " .. part
		end
		return table.concat(parts)
	end

	-- The units of a checked file, or nil if it has none: it can't be parsed.
	local function units_of(path)
		local result = results[path]
		if not result.identity then
			return nil
		elseif not result.units then
			local found = cache.get(result.units_at)
			if not found then
				renew(path)
				return results[path].units
			end
			local list, at = cache.decode(found), 1
			result.units = {}
			while at < #list do
				local unit = {}
				for index = 1, 1 + list[at + 1] do
					unit[index] = list[at + 1 + index]
				end
				result.units[list[at]], at = unit, at + 3 + list[at + 1]
			end
		end
		return result.units
	end

	local function known_of(result)
		local list = {}
		for other in pairs(result.known_files or {}) do
			list[#list + 1] = other
		end
		table.sort(list)
		return list
	end

	-- reaches[file][key]: what a unit and all that it leads to are now, as one hash: of the units of its file that it
	-- leads to, each with its key and the hash of its stream, and of what the units of other files that those name
	-- reach. A stream names the units that it leads to, so two that reach the same have the same edges. It is "none" for
	-- a file without units and "absent" for a unit that its file doesn't have. A file only names units of files that
	-- were finished before it, so this ends. It is worked out once in a run: the units of a file don't change in it.
	local reaches = {}
	local function reach_of(file, key)
		local known = reaches[file]
		if not known then
			known = {}
			reaches[file] = known
		end
		if known[key] then
			return known[key]
		end
		local units = units_of(file)
		local unit = units and units[key]
		if not unit then
			known[key] = units and "absent" or "none"
			return known[key]
		end
		local own, seen, others, seen_others = { key }, { [key] = true }, {}, {}
		local at = 0
		while at < #own do
			at = at + 1
			local one = units[own[at]]
			for edge = 2, one and #one or 0, 2 do
				local other, name = one[edge], one[edge + 1]
				if other == "" then
					if not seen[name] then
						seen[name] = true
						own[#own + 1] = name
					end
				else
					local names = seen_others[other]
					if not names then
						names = {}
						seen_others[other] = names
					end
					if not names[name] then
						names[name] = true
						others[#others + 1] = { other, name }
					end
				end
			end
		end
		table.sort(own)
		table.sort(others, function(a, b)
			if a[1] ~= b[1] then
				return a[1] < b[1]
			end
			return a[2] < b[2]
		end)
		local parts = { #own }
		for _, name in ipairs(own) do
			parts[#parts + 1], parts[#parts + 2] = name, units[name] and units[name][1] or "absent"
		end
		for _, one in ipairs(others) do
			parts[#parts + 1], parts[#parts + 2], parts[#parts + 3] = one[1], one[2], reach_of(one[1], one[2])
		end
		known[key] = cache.key("reach", join(parts))
		return known[key]
	end

	-- What the result of a file is kept by: all that it took of those it requires.
	local function place_of(key, requires, uses)
		local parts, roots = { key }, {}
		for index, other in ipairs(requires) do
			local result, use = results[other], uses[index]
			parts[#parts + 1] = other
			if not result.identity then
				-- One that can't be parsed gives nothing to others.
				parts[#parts + 1] = "none"
			else
				-- What it knows of the types of others, the file that requires it knows too.
				local known = known_of(result)
				parts[#parts + 1] = #known
				for _, one in ipairs(known) do
					parts[#parts + 1] = one
					roots[#roots + 1], roots[#roots + 2] = one, "+"
				end
				parts[#parts + 1] = use and "some" or "all"
				roots[#roots + 1], roots[#roots + 2] = other, use and "=" or "*"
				for _, field in ipairs(use and use.fields or {}) do
					roots[#roots + 1], roots[#roots + 2] = other, "." .. field
				end
				for _, name in ipairs(use and use.names or {}) do
					roots[#roots + 1], roots[#roots + 2] = other, ":" .. name
				end
			end
		end
		-- The roots say which fields and names they are.
		parts[#parts + 1] = #roots
		for at = 1, #roots, 2 do
			parts[#parts + 1], parts[#parts + 2], parts[#parts + 3] = roots[at], roots[at + 1], reach_of(roots[at], roots[at + 1])
		end
		return cache.beside(key, "result", join(parts))
	end

	local function way_of(key, requires)
		local parts = { key }
		for _, other in ipairs(requires) do
			parts[#parts + 1] = other
			parts[#parts + 1] = results[other].identity or "none"
		end
		return cache.beside(key, "way", join(parts))
	end

	function kept.requires(path, hash)
		local key = cache.entry_key("checked " .. path, "requires", path, hash)
		local found, requires = cache.get(key), {}
		for index, name in ipairs(found and found[1] or {}) do
			requires[index] = resolve(path, name)
			if not requires[index] then
				return key, nil
			end
		end
		return key, found and requires, found and found[2]
	end

	function kept.find(key, requires, uses)
		local way = way_of(key, requires)
		local found = cache.get(way)
		local at = found and found[4]
		if not found then
			at = place_of(key, requires, uses)
			found = cache.get(at)
		end
		local types_at, units_at = cache.beside(at, "types"), cache.beside(at, "units")
		-- `at` is used even if the way led past it: it has to stay for when a file that this one requires has changed.
		if not found or not cache.has(at, types_at, units_at) then
			return nil
		elseif not found[4] then
			cache.put(way, { found[1], found[2], found[3], at })
		end
		local known_files = {}
		for _, other in ipairs(found[2]) do
			known_files[other] = true
		end
		return { is_checked = true, identity = found[1], known_files = known_files, undeclared_functions = found[3], types_at = types_at, units_at = units_at, at = at }
	end

	function kept.types(result)
		local found = cache.get(result.types_at)
		return found and { list = cache.decode(found[1]), places = cache.decode(found[2]), files = found[3],
			unit_keys = found[4], firsts = found[5], root = found[6] }
	end

	function kept.add(path, result, keep)
		-- list: of each unit its key, the number of values in its edges, its hash and the edges
		local packed, units, list = result.packed, {}, {}
		for _, unit in ipairs(packed.units) do
			local one = { unit.hash }
			for index, value in ipairs(unit.edges) do
				one[index + 1] = value
			end
			units[unit.key] = one
			list[#list + 1], list[#list + 2] = unit.key, #unit.edges
			for _, value in ipairs(one) do
				list[#list + 1] = value
			end
		end
		packed.units = nil
		-- An identity while its own is made, so that it counts as one that has units.
		result.units, result.identity = units, ""
		local known = known_of(result)
		reaches[path] = nil
		local parts = { reach_of(path, "*"), #known }
		for _, other in ipairs(known) do
			parts[#parts + 1], parts[#parts + 2] = other, reach_of(other, "+")
		end
		result.identity = cache.key("identity", join(parts))
		if keep then
			local at = place_of(keep.key, keep.requires, keep.uses)
			cache.put(cache.beside(at, "types"), { cache.encode(packed.list), cache.encode(packed.places), packed.files,
				packed.unit_keys, packed.firsts, packed.root })
			cache.put(cache.beside(at, "units"), cache.encode(list))
			local undeclared_functions = result.undeclared_functions or {}
			cache.put(at, { result.identity, known, undeclared_functions })
			cache.put(way_of(keep.key, keep.requires), { result.identity, known, undeclared_functions, at })
			cache.put(keep.key, { keep.modules, keep.uses })
			result.at = at
		end
	end

	function kept.forget(path)
		reaches[path] = nil
	end

	return kept
end
