-- A store of cache.lua for a program that stays: what it used lately is in memory, and the one on the disk only gets what follows from saved files, so that not
-- every letter that somebody types is written.
--
-- recent(cache, most_bytes, is_saved) -> store. most_bytes: what was used last stays, up to twice as much. is_saved(): whether what is
--   put or used now follows from what is in files
return function(cache, most_bytes, is_saved)
	local store = {}
	for name, field in pairs(cache) do
		store[name] = field
	end
	-- Each entry is { value, is_kept }: whether the disk has it, too.
	local new, old, size = {}, {}, 0

	local function size_of(value)
		local kind = type(value)
		if kind == "string" then
			return #value + 24
		elseif kind ~= "table" then
			return 16
		end
		local sum = 40
		for key, one in pairs(value) do
			sum = sum + size_of(key) + size_of(one)
		end
		return sum
	end
	local function keep(key, entry)
		new[key], size = entry, size + size_of(entry[1]) + #key
		if size > most_bytes then
			old, new, size = new, {}, 0
		end
	end
	local function find(key)
		local entry = new[key]
		if not entry then
			entry = old[key]
			if entry then
				old[key] = nil
			else
				local value = cache.get(key)
				entry = value ~= nil and { value, true } or nil
			end
			if entry then
				keep(key, entry)
			end
		end
		if entry and not entry[2] and is_saved() then
			cache.put(key, entry[1])
			entry[2] = true
		end
		return entry
	end

	function store.get(key)
		local entry = find(key)
		return entry and entry[1]
	end
	function store.has(...)
		for _, key in ipairs({ ... }) do
			if new[key] == nil and old[key] == nil and not cache.has(key) then
				return false
			end
		end
		return true
	end
	function store.put(key, value)
		local is_kept = is_saved()
		if is_kept then
			cache.put(key, value)
		end
		keep(key, { value, is_kept })
	end
	return store
end
