-- What earlier runs found of files without errors, so that a file is only walked if its result can be different.
--
-- kept(cache, resolve, results) -> kept. cache: a store of cache.lua. resolve: of names.lua. results: those of checker.lua, where
-- each file that others require is found before them
--   kept.requires(path, source) -> key, requires. requires: the paths, in the order of the source, or nil if it isn't known
--   kept.find(key, requires) -> at, result: where its result is, and the result itself, or nil if it isn't known
--   kept.types(result) -> packed, as of interface.lua, or nil if somebody deleted it since then
--   kept.add(path, result, keep): of a file that was walked: gives it an identity. keep: { key, at, modules } if it has no error, and
--     only then it is kept. modules: the names that it requires, as they are written
--
-- There are three entries for a file:
--   what it requires, by its path and its source: { module name }[]
--   its result, by the same and the identities of all that it requires: { identity, known_files as a list }
--   its types, by the same as its result: { list, places, files }. They are only read when a file is walked that requires it
-- The identity of a file stands for all that others can depend on: its types without their places, and the identities of the
-- files whose types are in it, or that add something to the types of others. So a file isn't walked again if only a comment or
-- the inside of a function changed in one that it requires.
local in_order = require("in_order")

return function(cache, resolve, results)
	local kept = {}

	-- parts gets the path of a file and its identity.
	local function add_identity(parts, path)
		parts[#parts + 1] = path
		-- One that can't be parsed has none, and gives nothing to others.
		parts[#parts + 1] = results[path].identity or "none"
	end

	function kept.requires(path, source)
		local key = cache.key("requires", path, source)
		local modules, requires = cache.get(key), {}
		for index, name in ipairs(modules or {}) do
			requires[index] = resolve(path, name)
			if not requires[index] then
				return key, nil
			end
		end
		return key, modules and requires
	end

	function kept.find(key, requires)
		local parts = { "result", key }
		for _, other in ipairs(requires) do
			add_identity(parts, other)
		end
		local at = cache.key(unpack(parts))
		local types_at = cache.key("types", at)
		local found = cache.get(at)
		if not found or not cache.has(types_at) then
			return at, nil
		end
		local known_files = {}
		for _, other in ipairs(found[2]) do
			known_files[other] = true
		end
		return at, { is_checked = true, identity = found[1], known_files = known_files, types_at = types_at }
	end

	function kept.types(result)
		local found = cache.get(result.types_at)
		return found and { list = cache.decode(found[1]), places = cache.decode(found[2]), files = found[3] }
	end

	function kept.add(path, result, keep)
		local list = cache.encode(result.packed.list)
		local parts, known_files = { "identity", list }, {}
		for _, other in ipairs(result.packed.files) do
			if other ~= "" then
				add_identity(parts, other)
			end
		end
		parts[#parts + 1] = ""
		for other in in_order(result.known_files) do
			known_files[#known_files + 1] = other
			if other == path then
				parts[#parts + 1] = "itself"
			else
				add_identity(parts, other)
			end
		end
		result.identity = cache.key(unpack(parts))
		if keep then
			cache.put(cache.key("types", keep.at), { list, cache.encode(result.packed.places), result.packed.files })
			cache.put(keep.at, { result.identity, known_files })
			cache.put(keep.key, keep.modules)
		end
	end

	return kept
end
