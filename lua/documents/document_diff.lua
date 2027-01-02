-- Compares two documents, whose formats can be different.
local documents = require("documents.document")
local results = require("results")

local M = {}

--: local Block = documents.DocumentBlock
--: local TextBlock = documents.TextBlock
--: TextDifference = { discriminator = OneOf("same", "removed", "added"), text = String }
--: UnchangedBlock = { discriminator = "same", before = TextBlock, after = TextBlock }
--: ChangedBlock = { discriminator = "changed", before = TextBlock, after = TextBlock, parts = List(TextDifference) }
--: RemovedTextBlock = { discriminator = "removed", before = TextBlock }
--: AddedBlock = { discriminator = "added", after = TextBlock }
--: BlockDifference = OneOf(UnchangedBlock, ChangedBlock, RemovedTextBlock, AddedBlock)

-- Time and memory grow with the square of the number of steps. If two lists differ by more, everything between their equal ends counts as
-- changed.
local MAX_STEP_COUNT = 2000

-- The index in the list that doesn't have the item is 0.
--: EditStep = { discriminator = OneOf("same", "removed", "added"), before_index = Number, after_index = Number }
-- Finds the shortest list of steps from one list to the other (E. W. Myers, An O(ND) difference algorithm and its variations, 1986).
local function find_edit_steps(before, after)
	--: is(before, List(String)); is(after, List(String))
	--: returns(List(EditStep))
	local first, last_before, last_after = 1, #before, #after
	while first <= last_before and first <= last_after and before[first] == after[first] do first = first + 1 end
	while last_before >= first and last_after >= first and before[last_before] == after[last_after] do last_before, last_after = last_before - 1, last_after - 1 end
	local before_count, after_count = last_before - first + 1, last_after - first + 1
	local furthest_by_diagonal, earlier_furthest, step_count = { [1] = 0 }, {}, nil
	--: is(furthest_by_diagonal, Map(Number, Number)); is(earlier_furthest, List(Map(Number, Number))); is(step_count, Optional(Number))
	for steps = 0, math.min(before_count + after_count, MAX_STEP_COUNT) do
		local furthest_copy = {}
		--: is(furthest_copy, Map(Number, Number))
		for k = -steps - 1, steps + 1 do furthest_copy[k] = furthest_by_diagonal[k] end
		earlier_furthest[steps + 1] = furthest_copy
		for k = -steps, steps, 2 do
			local x = 0
			if k == -steps or k ~= steps and (furthest_by_diagonal[k - 1] or 0) < (furthest_by_diagonal[k + 1] or 0) then x = furthest_by_diagonal[k + 1] or 0 else x = (furthest_by_diagonal[k - 1] or 0) + 1 end
			while x < before_count and x - k < after_count and before[first + x] == after[first + x - k] do x = x + 1 end
			furthest_by_diagonal[k] = x
			if x >= before_count and x - k >= after_count then
				step_count = steps
				break
			end
		end
		if step_count then break end
	end
	local reversed_steps = {}
	--: is(reversed_steps, List(EditStep))
	local x, y = before_count, after_count
	if step_count then
		for steps = step_count, 1, -1 do
			local diagonal, earlier = x - y, earlier_furthest[steps + 1] or {}
			local previous_diagonal = diagonal + 1
			if diagonal ~= -steps and (diagonal == steps or (earlier[diagonal - 1] or 0) >= (earlier[diagonal + 1] or 0)) then previous_diagonal = diagonal - 1 end
			local previous_x = earlier[previous_diagonal] or 0
			local previous_y = previous_x - previous_diagonal
			local x_after_step = previous_diagonal == diagonal - 1 and previous_x + 1 or previous_x
			while x > x_after_step do
				reversed_steps[#reversed_steps + 1] = { discriminator = "same", before_index = first + x - 1, after_index = first + y - 1 }
				x, y = x - 1, y - 1
			end
			if previous_diagonal == diagonal - 1 then reversed_steps[#reversed_steps + 1] = { discriminator = "removed", before_index = first + previous_x, after_index = 0 } else reversed_steps[#reversed_steps + 1] = { discriminator = "added", before_index = 0, after_index = first + previous_y } end
			x, y = previous_x, previous_y
		end
		while x > 0 do
			reversed_steps[#reversed_steps + 1] = { discriminator = "same", before_index = first + x - 1, after_index = first + y - 1 }
			x, y = x - 1, y - 1
		end
	else
		for i = after_count, 1, -1 do reversed_steps[#reversed_steps + 1] = { discriminator = "added", before_index = 0, after_index = first + i - 1 } end
		for i = before_count, 1, -1 do reversed_steps[#reversed_steps + 1] = { discriminator = "removed", before_index = first + i - 1, after_index = 0 } end
	end
	local edit_steps = {}
	--: is(edit_steps, List(EditStep))
	for i = 1, first - 1 do edit_steps[#edit_steps + 1] = { discriminator = "same", before_index = i, after_index = i } end
	for i = #reversed_steps, 1, -1 do local step = reversed_steps[i] if step then edit_steps[#edit_steps + 1] = step end end
	for i = 1, #before - last_before do edit_steps[#edit_steps + 1] = { discriminator = "same", before_index = last_before + i, after_index = last_after + i } end
	return edit_steps
end

-- Splits a text into words, spaces and single other characters. Joining them gives the text.
function M.tokenize(text)
	--: is(text, String)
	--: returns(List(String))
	local tokens, position = {}, 1
	--: is(tokens, List(String))
	while position <= #text do
		local token = text:match("^%s+", position) or text:match("^[%w_\195-\223\128-\191]+", position) or text:match("^[%z\1-\127\194-\244][\128-\191]*", position) or text:sub(position, position)
		tokens[#tokens + 1] = token
		position = position + #token
	end
	return tokens
end

-- Maps the index of each unchanged item in `before` to its index in `after`.
function M.map_unchanged_items(before, after)
	--: is(before, List(String)); is(after, List(String))
	--: returns(Map(Number, Number))
	local after_index_by_before_index = {}
	--: is(after_index_by_before_index, Map(Number, Number))
	for _, step in ipairs(find_edit_steps(before, after)) do if step.discriminator == "same" then after_index_by_before_index[step.before_index] = step.after_index end end
	return after_index_by_before_index
end

function M.diff_words(before, after)
	--: is(before, String); is(after, String)
	--: returns(List(TextDifference))
	local before_tokens, after_tokens, text_differences = M.tokenize(before), M.tokenize(after), {}
	--: is(text_differences, List(TextDifference))
	local removed_tokens, added_tokens = {}, {}
	--: is(removed_tokens, List(String)); is(added_tokens, List(String))
	-- Removed text comes before the text that replaces it.
	local function add_collected()
		if #removed_tokens > 0 then text_differences[#text_differences + 1] = { discriminator = "removed", text = table.concat(removed_tokens) } end
		if #added_tokens > 0 then text_differences[#text_differences + 1] = { discriminator = "added", text = table.concat(added_tokens) } end
		removed_tokens, added_tokens = {}, {}
	end
	for _, step in ipairs(find_edit_steps(before_tokens, after_tokens)) do
		if step.discriminator == "removed" then removed_tokens[#removed_tokens + 1] = before_tokens[step.before_index] or ""
		elseif step.discriminator == "added" then added_tokens[#added_tokens + 1] = after_tokens[step.after_index] or ""
		else
			add_collected()
			local text, last_difference = before_tokens[step.before_index] or "", text_differences[#text_differences]
			if last_difference and last_difference.discriminator == "same" then text_differences[#text_differences] = { discriminator = "same", text = last_difference.text .. text } else text_differences[#text_differences + 1] = { discriminator = "same", text = text } end
		end
	end
	add_collected()
	return text_differences
end

local function get_kind_key(block)
	--: is(block, TextBlock)
	--: returns(String)
	if block.discriminator == "heading" then return "heading " .. block.level else return block.discriminator end
end

-- Returns the share of bytes that are the same, from 0 to 1. Spaces don't count.
local function calculate_similarity(text_differences)
	--: is(text_differences, List(TextDifference))
	--: returns(Number)
	local unchanged_byte_count, total_byte_count = 0, 0
	for _, text_difference in ipairs(text_differences) do
		local byte_count = #text_difference.text:gsub("%s", "")
		total_byte_count = total_byte_count + byte_count
		if text_difference.discriminator == "same" then unchanged_byte_count = unchanged_byte_count + byte_count end
	end
	return total_byte_count == 0 and 0 or unchanged_byte_count / total_byte_count
end

-- Compares only text blocks and their types, including those in lists, tables and footnotes, in the order of the text. Nesting and images
-- don't count. Blocks with similar text are "changed".
function M.compare_blocks(before, after)
	--: is(before, List(Block)); is(after, List(Block))
	--: returns(List(BlockDifference))
	local before_blocks, after_blocks = documents.list_text_blocks(before), documents.list_text_blocks(after)
	local function list_block_keys(text_blocks)
		--: is(text_blocks, List(TextBlock))
		--: returns(List(String))
		local block_keys = {}
		--: is(block_keys, List(String))
		for i, text_block in ipairs(text_blocks) do block_keys[i] = get_kind_key(text_block) .. "\0" .. text_block.text end
		return block_keys
	end
	local differences, removed_blocks, added_blocks = {}, {}, {}
	--: is(differences, List(BlockDifference)); is(removed_blocks, List(TextBlock)); is(added_blocks, List(TextBlock))
	-- Pairs similar blocks between two unchanged ones, in their order.
	local function add_collected()
		local next_added_index = 1
		for _, removed_block in ipairs(removed_blocks) do
			local best_index, best_similarity, best_parts = nil, 0.4, nil
			--: is(best_index, Optional(Number)); is(best_parts, Optional(List(TextDifference)))
			for i = next_added_index, math.min(#added_blocks, next_added_index + 20) do
				local added_block = added_blocks[i]
				if added_block then
					local text_differences = M.diff_words(removed_block.text, added_block.text)
					local similarity = calculate_similarity(text_differences)
					if similarity > best_similarity then best_index, best_similarity, best_parts = i, similarity, text_differences end
				end
			end
			local best_block = best_index and added_blocks[best_index]
			if best_index and best_block and best_parts then
				for i = next_added_index, best_index - 1 do local added_block = added_blocks[i] if added_block then differences[#differences + 1] = { discriminator = "added", after = added_block } end end
				differences[#differences + 1] = { discriminator = "changed", before = removed_block, after = best_block, parts = best_parts }
				next_added_index = best_index + 1
			else differences[#differences + 1] = { discriminator = "removed", before = removed_block } end
		end
		for i = next_added_index, #added_blocks do local added_block = added_blocks[i] if added_block then differences[#differences + 1] = { discriminator = "added", after = added_block } end end
		removed_blocks, added_blocks = {}, {}
	end
	for _, step in ipairs(find_edit_steps(list_block_keys(before_blocks), list_block_keys(after_blocks))) do
		local before_block, after_block = before_blocks[step.before_index], after_blocks[step.after_index]
		if before_block and after_block then
			add_collected()
			differences[#differences + 1] = { discriminator = "same", before = before_block, after = after_block }
		elseif before_block then removed_blocks[#removed_blocks + 1] = before_block
		elseif after_block then added_blocks[#added_blocks + 1] = after_block end
	end
	add_collected()
	return differences
end

-- Creates the changes that turn the old text of each changed block into the new one. Removed and added blocks aren't included.
function M.create_text_changes(block_differences)
	--: is(block_differences, List(BlockDifference))
	--: returns(List(documents.ReplaceTextChange))
	local text_changes = {}
	--: is(text_changes, List(documents.ReplaceTextChange))
	for _, block_difference in ipairs(block_differences) do
		if block_difference.discriminator == "changed" then
			local byte_position, removal = 0, nil
			--: is(removal, Optional(documents.ReplaceTextChange))
			for _, text_difference in ipairs(block_difference.parts) do
				if text_difference.discriminator == "same" then byte_position, removal = byte_position + #text_difference.text, nil
				elseif text_difference.discriminator == "removed" then
					local text_change = { discriminator = "replace text", block = block_difference.before, start_byte = byte_position, end_byte = byte_position + #text_difference.text, replacement_text = "" }
					--: is(text_change, documents.ReplaceTextChange)
					text_changes[#text_changes + 1], byte_position = text_change, byte_position + #text_difference.text
					removal = text_changes[#text_changes]
				elseif removal then removal.replacement_text = text_difference.text
				else text_changes[#text_changes + 1] = { discriminator = "replace text", block = block_difference.before, start_byte = byte_position, end_byte = byte_position, replacement_text = text_difference.text } end
			end
		else continue end
	end
	return text_changes
end

-- keys: In the order in which they were first found.
--: FeatureCounts = { keys = List(String), count_by_key = Map(String, Number), description_by_key = Map(String, String), content_by_key = Map(String, String) }
local function count_features(blocks)
	--: is(blocks, List(Block))
	--: returns(FeatureCounts, FeatureCounts)
	local features, word_counts = { keys = {}, count_by_key = {}, description_by_key = {}, content_by_key = {} }, { keys = {}, count_by_key = {}, description_by_key = {}, content_by_key = {} }
	--: is(features, FeatureCounts); is(word_counts, FeatureCounts)
	local function add(counts, key, name, content)
		--: is(counts, FeatureCounts); is(key, String); is(name, String); is(content, Optional(String))
		--: returns()
		if not counts.count_by_key[key] then counts.keys[#counts.keys + 1], counts.description_by_key[key], counts.content_by_key[key] = key, name, content end
		counts.count_by_key[key] = (counts.count_by_key[key] or 0) + 1
	end
	local count_blocks = nil
	--: is(count_blocks, Optional(Function({ List(Block) }, {})))
	local function count_text_block(block)
		--: is(block, TextBlock)
		--: returns()
		for word in documents.get_text_with_suggestions_accepted(block):gmatch("%S+") do add(word_counts, word, word) end
		if block.discriminator == "heading" then add(features, "heading " .. block.level .. block.text, ("a heading of level %d"):format(block.level), block.text)
		elseif block.discriminator == "code" then
			add(features, "code " .. block.text:gsub("\n$", ""), "that something is code", block.text:sub(1, 60))
			if block.language then add(features, "language " .. block.language, "that the code is in " .. block.language) end
		else end
		for _, mark in ipairs(block.marks) do
			local marked_text = block.text:sub(mark.start_byte + 1, mark.end_byte)
			local shortened_text = marked_text:sub(1, 60)
			if mark.discriminator == "style" then for word in marked_text:gmatch("%S+") do add(features, mark.text_style .. word, "that something is " .. mark.text_style, word) end
			elseif mark.discriminator == "code" then add(features, "inline" .. marked_text, "that something is code", shortened_text)
			elseif mark.discriminator == "link" then
				add(features, "link" .. mark.destination, "a link", mark.destination)
				if mark.title then add(features, "title" .. mark.title, "the title of a link", mark.title) end
			elseif mark.discriminator == "image" then
				add(features, "picture", "a picture")
				if mark.html_width or mark.html_height then add(features, "picture size", "the size of a picture") end
			elseif mark.discriminator == "formula" then add(features, "formula", "a formula")
			elseif mark.discriminator == "footnote" then
				add(features, "note", "a note")
				if count_blocks then count_blocks(mark.blocks) end
			elseif mark.discriminator == "citation" then for _, cited_source in ipairs(mark.cited_sources) do add(features, "cited" .. cited_source.key, "that something is cited", cited_source.key) end
			elseif mark.discriminator == "insertion" then add(features, "insertion" .. marked_text, "that something is only suggested", shortened_text)
			elseif mark.discriminator == "deletion" then add(features, "deletion" .. marked_text, "that something is suggested to go", shortened_text)
			elseif mark.discriminator == "comment" then add(features, "comment" .. mark.text, "a comment", mark.text)
			elseif mark.discriminator == "tag" then add(features, "tag" .. mark.name, "that something is a tag", mark.name)
			elseif mark.discriminator == "embed" then add(features, "embedded" .. mark.destination, "embedded content", mark.destination)
			else continue end
		end
	end
	count_blocks = function(blocks_to_count)
		for _, block in ipairs(blocks_to_count) do
			local text_block = documents.text_block_from_block(block)
			if text_block then count_text_block(text_block)
			else
				local child_blocks = documents.list_child_blocks(block)
				if block.discriminator == "list" then
					for _, item in ipairs(block.items) do
						add(features, "item " .. tostring(block.is_ordered), block.is_ordered and "an item of a numbered list" or "an item of a list")
						if item.is_checked ~= nil then add(features, "checked " .. tostring(item.is_checked), "whether an item is checked") end
					end
				elseif block.discriminator == "table" then for _, row in ipairs(block.rows) do for _ in ipairs(row) do add(features, "cell", "a cell of a table") end end
				elseif block.discriminator == "quote" then add(features, "quote", "that something is a quote")
				elseif block.discriminator == "thematic break" then add(features, "line", "a line across")
				else end
				local count_child_blocks = count_blocks
				if count_child_blocks then count_child_blocks(child_blocks) end
			end
		end
	end
	count_blocks(blocks)
	return features, word_counts
end

-- Lists what `before` has more of than `after`: words, styles, links, notes and so on. Positions and additions don't count.
function M.find_data_losses(before, after)
	--: is(before, List(Block)); is(after, List(Block))
	--: returns(List(results.DataLoss))
	local before_features, before_words = count_features(before)
	local after_features, after_words = count_features(after)
	local data_losses, missing_words = {}, {}
	--: is(data_losses, List(results.DataLoss)); is(missing_words, List(String))
	for _, word in ipairs(before_words.keys) do for _ = 1, (before_words.count_by_key[word] or 0) - (after_words.count_by_key[word] or 0) do missing_words[#missing_words + 1] = word end end
	if #missing_words > 0 then data_losses[1] = { lost_item_description = #missing_words == 1 and "a word" or #missing_words .. " words", identifying_content = table.concat(missing_words, " ", 1, math.min(#missing_words, 20)) .. (#missing_words > 20 and " ..." or ""), reason = "the new document doesn't have it" } end
	for _, key in ipairs(before_features.keys) do
		local missing_count = (before_features.count_by_key[key] or 0) - (after_features.count_by_key[key] or 0)
		if missing_count > 0 then data_losses[#data_losses + 1] = { lost_item_description = (before_features.description_by_key[key] or key) .. (missing_count > 1 and ", " .. missing_count .. " times" or ""), identifying_content = before_features.content_by_key[key], reason = "the new document doesn't have it" } end
	end
	return data_losses
end

return M
