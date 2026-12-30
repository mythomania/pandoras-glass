-- in_lua(outside, read) -> load(name): runs modules of lua/ and of this folder inside, for a comparison with what they do as
-- JavaScript. read(path): their source, or nil. `pairs` goes in another order each time, as nobody may count on one:
-- JavaScript's is not that of LuaJIT.
return function(outside, read)
	local loaded = {}
	local random = outside.random(1)

	local function shuffled(map)
		local keys = {}
		for key in pairs(map) do
			keys[#keys + 1] = key
		end
		for last = #keys, 2, -1 do
			local other = random(last)
			keys[last], keys[other] = keys[other], keys[last]
		end
		local at = 0
		return function()
			-- What was taken out on the way doesn't come any more.
			repeat
				at = at + 1
			until keys[at] == nil or map[keys[at]] ~= nil
			return keys[at], map[keys[at]]
		end
	end

	local function load_module(name)
		if loaded[name] == nil then
			local path = name:gsub("%.", "/") .. ".lua"
			local found = outside.globals()
			if found[name] then
				return found[name]
			end
			local source = read("lua/" .. path) or read("lua/annotated_lua/javascript/tests/" .. path)
			if not source then
				error("no module " .. name, 0)
			end
			found.require, found.pairs = load_module, shuffled
			-- What ends a program that takes too long goes through.
			function found.pcall(f)
				local worked, value_or_why = pcall(f)
				if not worked and value_or_why == "endless" then
					error(value_or_why, 0)
				end
				return worked, value_or_why
			end
			loaded[name] = outside.load_text(source, name, found)()
		end
		return loaded[name]
	end
	return load_module
end
