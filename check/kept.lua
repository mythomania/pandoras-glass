-- What earlier runs found of files without errors, so that a file is only walked if its result can be different.
-- docs/types.md, "Checking only what changed", says what a result depends on and why that is all.
--
-- kept(cache, resolve, results, renew) -> kept. cache: a store of cache.lua. resolve: of names.lua. results: those of
-- checker.lua, where each file that others require is found before them. renew(path): walks a file again whose entries
-- somebody deleted, and adds it
--   kept.requires(path, hash) -> key, requires, uses. hash: of its source. requires: the paths, in the order of the
--     source, or nil if it isn't known. uses: what it took of each when it was last walked, see `add`
--   kept.find(key, requires, uses) -> the result, or nil if it isn't known
--   kept.types(result) -> packed, as of interface.lua, or nil if somebody deleted it since then
--   kept.add(path, result, keep): of a file that was walked: gives it an identity and its units. keep: { key, modules,
--     requires, uses } if it has no error, and only then it is kept. modules: the names that it requires, as they are
--     written. uses[index]: false if it can depend on all of that file, or { fields, names }: the keys that it reads of
--     the table that the file returns, and the types of that file that it names, both sorted
--
-- The entries of a file:
--   what it requires and uses, by its path and its source: { modules, uses }
--   its result, by the same and the units that it depends on: { identity, known_files as a list }. Its types
--     { list, places, files, unit_keys, firsts, root } and its units, each with the hash of its stream and its edges,
--     are beside it. They are only read when a file that requires it is walked, or when one that it requires has changed
--   a way to its result, by the same and the identities of all that it requires: { identity, known_files, where }.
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

	-- Adds to `parts` what the units `roots` = { file, key }, flat, and all that they lead to are now.
	local function describe(parts, roots)
		local seen, found = {}, {}
		local function reach(file, key)
			local name = #file .. " " .. file .. key
			if not seen[name] then
				seen[name] = true
				roots[#roots + 1], roots[#roots + 2] = file, key
			end
		end
		local count = #roots
		for at = 1, count, 2 do
			seen[#roots[at] .. " " .. roots[at] .. roots[at + 1]] = true
		end
		local at = 0
		while at < #roots do
			local file, key = roots[at + 1], roots[at + 2]
			at = at + 2
			local units = units_of(file)
			local unit = units and units[key]
			found[#found + 1] = join({ file, key, not units and "none" or unit and unit[1] or "absent" })
			for edge = 2, unit and #unit or 0, 2 do
				reach(unit[edge] == "" and file or unit[edge], unit[edge + 1])
			end
		end
		table.sort(found)
		for _, one in ipairs(found) do
			parts[#parts + 1] = one
		end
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
		for index = 1, #roots do
			parts[#parts + 1] = roots[index]
		end
		describe(parts, roots)
		return cache.key("result", join(parts))
	end

	local function way_of(key, requires)
		local parts = { key }
		for _, other in ipairs(requires) do
			parts[#parts + 1] = other
			parts[#parts + 1] = results[other].identity or "none"
		end
		return cache.key("way", join(parts))
	end

	function kept.requires(path, hash)
		local key = cache.key("requires", path, hash)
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
		local at = found and found[3]
		if not found then
			at = place_of(key, requires, uses)
			found = cache.get(at)
		end
		local types_at, units_at = cache.key("types", at), cache.key("units", at)
		if not found or not cache.has(types_at) or not cache.has(units_at) then
			return nil
		elseif not found[3] then
			cache.put(way, { found[1], found[2], at })
		end
		local known_files = {}
		for _, other in ipairs(found[2]) do
			known_files[other] = true
		end
		return { is_checked = true, identity = found[1], known_files = known_files, types_at = types_at, units_at = units_at }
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
			local one = { cache.key("unit", cache.encode(unit.stream)) }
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
		local parts, roots = { #known }, { path, "*" }
		for _, other in ipairs(known) do
			parts[#parts + 1] = other
			roots[#roots + 1], roots[#roots + 2] = other, "+"
		end
		describe(parts, roots)
		result.identity = cache.key("identity", join(parts))
		if keep then
			local at = place_of(keep.key, keep.requires, keep.uses)
			cache.put(cache.key("types", at), { cache.encode(packed.list), cache.encode(packed.places), packed.files,
				packed.unit_keys, packed.firsts, packed.root })
			cache.put(cache.key("units", at), cache.encode(list))
			cache.put(at, { result.identity, known })
			cache.put(way_of(keep.key, keep.requires), { result.identity, known, at })
			cache.put(keep.key, { keep.modules, keep.uses })
		end
	end

	return kept
end
