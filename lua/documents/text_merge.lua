-- Two texts that both came from the same one, as one that has the changes of both.
--
--   joining.join(was, mine, theirs) -> the text, or nil and Conflicts: what each made of the same place, by lines
--     Changes in different lines or in different words of a line are kept from both. Where both only added whole lines at the same place, both are in it, theirs first
local comparing = require("documents.document_diff")

local M = {}

--: Conflict = { was = String, mine = String, theirs = String }

local function lines_of(text)
	--: is(text, String)
	--: returns(List(String))
	local all = {}
	--: is(all, List(String))
	for line in text:gmatch("[^\n]*\n?") do if line ~= "" then all[#all + 1] = line end end
	return all
end

-- The pieces that both kept hold the rest apart. clash(was, mine, theirs): what to take where both changed something, or nil.
local function join(was, mine, theirs, clash)
	--: is(was, List(String)); is(mine, List(String)); is(theirs, List(String)); is(clash, Function({ String, String, String }, { Optional(String) }))
	--: returns(Optional(String), List(Conflict))
	local in_mine, in_theirs = comparing.same_places(was, mine), comparing.same_places(was, theirs)
	local out, conflicts = {}, {}
	--: is(out, List(String)); is(conflicts, List(Conflict))
	local first, first_mine, first_theirs = 1, 1, 1
	local function settle(stop, stop_mine, stop_theirs)
		--: is(stop, Number); is(stop_mine, Number); is(stop_theirs, Number)
		--: returns()
		local old, a, b = table.concat(was, "", first, stop - 1), table.concat(mine, "", first_mine, stop_mine - 1), table.concat(theirs, "", first_theirs, stop_theirs - 1)
		if a == old or a == b then out[#out + 1] = b elseif b == old then out[#out + 1] = a
		else
			local both = clash(old, a, b)
			if both then out[#out + 1] = both else conflicts[#conflicts + 1] = { was = old, mine = a, theirs = b } end
		end
	end
	for i = 1, #was do
		local a, b = in_mine[i], in_theirs[i]
		if a and b then
			settle(i, a, b)
			out[#out + 1] = was[i] or ""
			first, first_mine, first_theirs = i + 1, a + 1, b + 1
		end
	end
	settle(#was + 1, #mine + 1, #theirs + 1)
	if #conflicts > 0 then return nil, conflicts end
	return table.concat(out), conflicts
end

function M.join(was, mine, theirs)
	--: is(was, String); is(mine, String); is(theirs, String)
	--: returns(Optional(String), List(Conflict))
	return join(lines_of(was), lines_of(mine), lines_of(theirs), function(old, a, b)
		if old == "" then return b .. (b:find("\n$") and "" or "\n") .. a end
		-- What was the last line has got an end only because something came after it.
		if not old:find("\n$") and a:sub(1, #old + 1) == old .. "\n" and b:sub(1, #old + 1) == old .. "\n" then return b .. (b:find("\n$") and "" or "\n") .. a:sub(#old + 2) end
		return (join(comparing.tokenize(old), comparing.tokenize(a), comparing.tokenize(b), function() return nil end))
	end)
end

return M
