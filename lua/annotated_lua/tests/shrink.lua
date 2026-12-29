-- shrink(sources, holds) -> sources: leaves out lines and parts of lines as long as holds(sources) is true.
return function(sources, holds)
	local function copy_with(name, text)
		local result = {}
		for key, value in pairs(sources) do
			result[key] = value
		end
		result[name] = text
		return result
	end

	-- Leaves out runs of the pieces that `split` finds, shorter and shorter ones.
	local function pass(name, split, glue)
		local changed = false
		local pieces = split(sources[name])
		local size = #pieces
		while size >= 1 do
			local from = 1
			while from <= #pieces do
				local rest = {}
				for index, piece in ipairs(pieces) do
					if index < from or index >= from + size then
						rest[#rest + 1] = piece
					end
				end
				local tried = copy_with(name, table.concat(rest, glue))
				if tried[name] ~= sources[name] and holds(tried) then
					sources, pieces, changed = tried, rest, true
				else
					from = from + size
				end
			end
			size = math.floor(size / 2)
		end
		return changed
	end

	local function lines(text)
		local list = {}
		for line in (text .. "\n"):gmatch("(.-)\n") do
			list[#list + 1] = line
		end
		return list
	end
	local function tokens(text)
		local list = {}
		local position = 1
		while position <= #text do
			local _, to = text:find("^%s*[%w_]+", position)
			if not to then
				_, to = text:find("^%s*.", position)
			end
			to = to or #text
			list[#list + 1] = text:sub(position, to)
			position = to + 1
		end
		return list
	end

	local changed
	repeat
		changed = false
		local names = {}
		for name in pairs(sources) do
			names[#names + 1] = name
		end
		for _, name in ipairs(names) do
			changed = pass(name, lines, "\n") or changed
		end
		for _, name in ipairs(names) do
			if #sources[name] < 1500 then
				changed = pass(name, tokens, "") or changed
			end
		end
	until not changed
	return sources
end
