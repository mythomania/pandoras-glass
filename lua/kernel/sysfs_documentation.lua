-- What the kernel's documentation says of the files in /sys and /proc: data/kernel/facts.tsv, which lua/kernel/from_documentation.lua took out of it.
--
--   facts(text) -> { of, stat }. text: of that file
--   of(path) -> a Fact of a file in /sys, by the path that the documentation uses, as below /sys/class or /sys/bus; or nil if it says nothing
--   stat: the names of the fields in /proc/PID/stat, in their order
--: Fact = { can_read = Boolean, can_write = Boolean, factor = Number, unit = String }
--   The number in the file times factor is in that unit, or "" if nothing says one. can_read, can_write: whether it's for that; both false if nothing says it
--: Pattern = { pattern = String, fact = Fact, length = Number }

-- What the documentation has for "any": <name>, X in hwmonX, [1-*], *, ... .
local function to_pattern(path)
	--: is(path, String)
	--: returns(String)
	local text = path:gsub("%b<>", "\1"):gsub("%[[^%]]*%]", "\1"):gsub("%.%.%.", "\2"):gsub("%*", "\1")
	-- A capital X, Y, Z, N or M stands for a number behind small letters.
	text = text:gsub("(%l)[XYZNM]%f[%W_]", "%1\3"):gsub("/[XYZNM]%f[/%z]", "/\1")
	text = text:gsub("[%^%$%(%)%%%.%[%]%+%-%?]", "%%%0")
	return "^" .. text:gsub("\1", "[^/]*"):gsub("\2", ".*"):gsub("\3", "%%d+") .. "$"
end

return function(text)
	--: is(text, String)
	-- By the last letters of the path, since most patterns have the file's own name in full.
	local by_end, stat = {}, {}
	--: is(by_end, Map(String, List(Pattern))); is(stat, List(String))
	for kind, first, second, third in text:gmatch("(%l+)\t([^\t\n]*)\t([^\t\n]*)\t([^\n]*)") do
		if kind == "stat" then
			stat[tonumber(first) or 0] = second
		elseif first and second and third then
			local factor, unit = third:match("^(%S+) (.+)$")
			local fact = { can_read = second:find("r", 1, true) ~= nil, can_write = second:find("w", 1, true) ~= nil, factor = tonumber(factor or "") or 1, unit = unit or "" }
			--: is(fact, Fact)
			local key = first:sub(-3)
			key = key:find("^[%l_]+$") and key or ""
			local list = by_end[key] ?? {}
			list[#list + 1] = { pattern = to_pattern(first), fact = fact, length = #first }
			by_end[key] = list
		end
	end
	local function of(path)
		--: is(path, String)
		--: returns(Optional(Fact))
		local best = nil
		--: is(best, Optional(Pattern))
		for _, key in ipairs({ path:sub(-3), "" }) do
			for _, one in ipairs(by_end[key] ?? {}) do
				-- The longest says the most.
				if (not best or one.length > best.length) and path:find(one.pattern) then best = one end
			end
		end
		return best and best.fact or nil
	end
	return { of = of, stat = stat }
end
