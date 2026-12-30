-- Reads what programs print for --help and the like: nothing but text, where only the columns say what belongs together.
--
--   plain(text) -> commands.blocks' Blocks
local blocks = require("commands.blocks")

-- Text is moved to the column where it begins; a tab goes to the next multiple of 8.
local function expand(line)
	--: is(line, String)
	--: returns(String)
	-- Underlined and bold as printers had it, and colors.
	line = line:gsub("\27%[[%d;:]*[A-Za-z]", ""):gsub(".\8", ""):gsub("%s+$", "")
	local out, column = {}, 0
	for piece, tab in line:gmatch("([^\t]*)(\t?)") do
		out[#out + 1] = piece
		column = column + #piece
		if tab ~= "" then
			local wide = 8 - column % 8
			out[#out + 1] = (" "):rep(wide)
			column = column + wide
		end
	end
	return table.concat(out)
end

return function(text)
	--: is(text, String)
	local found = {}
	--: is(found, blocks.Blocks)
	local open = false
	-- Lists of names stay as they are: what follows is one line for each.
	local lists_names = false
	-- The column of what explains the last head, and of the head itself.
	local beside, head_at = nil, nil
	--: is(beside, Optional(Number)); is(head_at, Optional(Number))
	for raw in (text:gsub("\r\n?", "\n") .. "\n"):gmatch("(.-)\n") do
		local line = expand(raw)
		local at = (line:find("%S") or 1) - 1
		local rest = line:sub(at + 1)
		local last = found[#found]
		if rest == "" then
			open = false
		elseif at <= 2 and rest:lower():find("^usage:%s+%S") or rest:find("^or:%s+%S") then
			found[#found + 1] = blocks.new("text", at, (rest:gsub("^(%S+)%s+", "%1 ")), "", false)
			beside, head_at, open = nil, at, false
		elseif rest:find("^[^%s%-].*:$") and #rest < 60 and at <= 2 or at == 0 and #rest > 3 and rest:find("^%u[%u%s%-]*$") then
			-- "Options:" and "OPTIONS"
			found[#found + 1] = blocks.new("heading", at, (rest:gsub(":$", "")), "", false)
			open, beside, head_at = false, nil, nil
			lists_names = rest:lower():find("commands") ~= nil or rest:lower():find("topic") ~= nil
		elseif lists_names and at > 0 and rest:find("^%l[%w%-_]*%s*%([%w%-_%?, ]+%)$") or lists_names and at >= 0 and not rest:find("[^%w%-_%s]") and not rest:find("%S%s%S") and not rest:find("%f[%w]%u") then
			found[#found + 1] = blocks.new("line", at, rest, "", false)
			open, beside, head_at = false, nil, nil
		else
			-- "-v,  --verbose  Print more" has two names. What comes after keeps its column.
			local moved = #rest
			rest = rest:gsub("^(%-%w,?)%s+(%-%-%w)", "%1 %2")
			moved = moved - #rest
			local gap, after = rest:find("%s%s+")
			if after then after = after + moved end
			-- Two columns, unless the wide space is only between words of a text that goes on.
			local is_pair = gap and after and not (open and beside and at >= beside) and (gap > 1)
			if open and last and beside and head_at and at > head_at and not rest:find("^%-") and not (is_pair and after and at + after == beside) then
				last.text = last.text .. (last.text == "" and "" or " ") .. rest
			elseif is_pair and gap and after and (rest:find("^[%-%+/%%]") or gap <= 40 and beside == at + after or gap <= 40 and not rest:sub(1, gap - 1):find("%s%l+%s%l+%s%l+")) then
				found[#found + 1] = blocks.new("text", at, rest:sub(1, gap - 1), "", true)
				found[#found + 1] = blocks.new("text", at + after, rest:sub(after - moved + 1), "", false)
				beside, head_at, open = at + after, at, true
			elseif rest:find("^%-") and open and last and last.kind == "text" and last.depth == at and not last.text:find("^%-") and rest:find("%s%l+%s%l+%s") then
				-- A sentence whose line happens to begin with an option.
				last.text = last.text .. " " .. rest
			elseif rest:find("^%-") then
				found[#found + 1] = blocks.new("text", at, rest, "", false)
				beside, head_at, open = nil, at, false
			elseif open and last and last.depth == at and last.kind == "text" then
				last.text = last.text .. " " .. rest
			else
				found[#found + 1] = blocks.new("text", at, rest, "", false)
				open = true
				if head_at and at <= head_at then beside, head_at = nil, nil end
			end
		end
	end
	return found
end
