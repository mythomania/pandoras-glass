-- Merges two texts that were both made from the same original.
local document_diff = require("documents.document_diff")

local M = {}

-- What each text has for the same section of the original, in whole lines.
--: MergeConflict = { original = String, mine = String, theirs = String }

local function split_lines(text)
	--: is(text, String)
	--: returns(List(String))
	local lines = {}
	--: is(lines, List(String))
	for line in text:gmatch("[^\n]*\n?") do if line ~= "" then lines[#lines + 1] = line end end
	return lines
end

-- Splits the texts at the items that both kept. resolve_conflict(original, mine, theirs): Called for a section that both changed. Returns
-- nil for a conflict.
local function merge_items(original, mine, theirs, resolve_conflict)
	--: is(original, List(String)); is(mine, List(String)); is(theirs, List(String)); is(resolve_conflict, Function({ String, String, String }, { Optional(String) }))
	--: returns(Optional(String), List(MergeConflict))
	local mine_index_by_original, theirs_index_by_original = document_diff.map_unchanged_items(original, mine), document_diff.map_unchanged_items(original, theirs)
	local merged_items, conflicts = {}, {}
	--: is(merged_items, List(String)); is(conflicts, List(MergeConflict))
	local original_start_index, mine_start_index, theirs_start_index = 1, 1, 1
	local function merge_section(end_index, mine_end_index, theirs_end_index)
		--: is(end_index, Number); is(mine_end_index, Number); is(theirs_end_index, Number)
		--: returns()
		local original_section, mine_section, theirs_section = table.concat(original, "", original_start_index, end_index - 1), table.concat(mine, "", mine_start_index, mine_end_index - 1), table.concat(theirs, "", theirs_start_index, theirs_end_index - 1)
		if mine_section == original_section or mine_section == theirs_section then merged_items[#merged_items + 1] = theirs_section elseif theirs_section == original_section then merged_items[#merged_items + 1] = mine_section
		else
			local resolved_section = resolve_conflict(original_section, mine_section, theirs_section)
			if resolved_section then merged_items[#merged_items + 1] = resolved_section else conflicts[#conflicts + 1] = { original = original_section, mine = mine_section, theirs = theirs_section } end
		end
	end
	for i = 1, #original do
		local mine_index, theirs_index = mine_index_by_original[i], theirs_index_by_original[i]
		if mine_index and theirs_index then
			merge_section(i, mine_index, theirs_index)
			merged_items[#merged_items + 1] = original[i] or ""
			original_start_index, mine_start_index, theirs_start_index = i + 1, mine_index + 1, theirs_index + 1
		end
	end
	merge_section(#original + 1, #mine + 1, #theirs + 1)
	if #conflicts > 0 then return nil, conflicts end
	return table.concat(merged_items), conflicts
end

-- Keeps changes in different lines, or in different words of the same lines, from both. If both only added text at the same place, theirs
-- comes first. Returns nil and the conflicts if there are any.
function M.merge_texts(original, mine, theirs)
	--: is(original, String); is(mine, String); is(theirs, String)
	--: returns(Optional(String), List(MergeConflict))
	return merge_items(split_lines(original), split_lines(mine), split_lines(theirs), function(original_section, mine_section, theirs_section)
		if original_section == "" then return theirs_section .. (theirs_section:find("\n$") and "" or "\n") .. mine_section end
		-- Both added lines after a last line without a line break. The break that they added to it isn't a conflict.
		if not original_section:find("\n$") and mine_section:sub(1, #original_section + 1) == original_section .. "\n" and theirs_section:sub(1, #original_section + 1) == original_section .. "\n" then return theirs_section .. (theirs_section:find("\n$") and "" or "\n") .. mine_section:sub(#original_section + 2) end
		return (merge_items(document_diff.tokenize(original_section), document_diff.tokenize(mine_section), document_diff.tokenize(theirs_section), function() return nil end))
	end)
end

return M
