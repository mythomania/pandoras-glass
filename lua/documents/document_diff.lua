-- What is different between two documents, of whatever format each is.
--
--   comparing.compare(before, after) -> a list of Differences, in the order of the text. before, after: blocks. Only texts are compared, those in lists, tables and notes too: not how blocks are nested, nor pictures
--     "same": both blocks have the same text, and are the same kind of block. "changed": they have much in common. parts: what stayed, went and came, by whole words. "removed", "added": the block is only in one of them
--   comparing.new_texts(differences) -> the changes that make the old texts of all that is "changed" into the new ones, for document.change or document.suggest. What was removed or added isn't in there
--   comparing.words(before, after) -> the same Parts for any two texts
--   comparing.pieces(text) -> the words of it, with what is between them. comparing.same_places(before, after) -> by the number of a piece in `before`: which one of `after` it still is
--   comparing.lost(before, after) -> what is in the blocks `before` and not in `after`, as Losses: words, looks, links, notes and so on, by how often each is there. Where it is doesn't count, nor
--     does what was added
local documents = require("documents.document")
local results = require("results")

local M = {}

--: local Block = documents.DocumentBlock
--: local TextBlock = documents.TextBlock
--: DifferentPart = { discriminator = OneOf("same", "removed", "added"), text = String }
--: Same = { discriminator = "same", before = TextBlock, after = TextBlock }
--: Changed = { discriminator = "changed", before = TextBlock, after = TextBlock, parts = List(DifferentPart) }
--: Removed = { discriminator = "removed", before = TextBlock }
--: Added = { discriminator = "added", after = TextBlock }
--: Difference = OneOf(Same, Changed, Removed, Added)

-- How many steps two texts may be apart before it's said that nothing between their equal ends is the same: the time and memory it takes grow with the square of it.
local MOST_STEPS = 2000

--: Step = { discriminator = OneOf("same", "removed", "added"), before = Number, after = Number }
-- The shortest way from one list to the other (E. W. Myers, An O(ND) difference algorithm and its variations, 1986). before, after: which one of each list a step is about.
local function steps_between(before, after)
	--: is(before, List(String)); is(after, List(String))
	--: returns(List(Step))
	local first, last_before, last_after = 1, #before, #after
	while first <= last_before and first <= last_after and before[first] == after[first] do first = first + 1 end
	while last_before >= first and last_after >= first and before[last_before] == after[last_after] do last_before, last_after = last_before - 1, last_after - 1 end
	local n, m = last_before - first + 1, last_after - first + 1
	local reached, seen, found = { [1] = 0 }, {}, nil
	--: is(reached, Map(Number, Number)); is(seen, List(Map(Number, Number))); is(found, Optional(Number))
	for steps = 0, math.min(n + m, MOST_STEPS) do
		local copy = {}
		--: is(copy, Map(Number, Number))
		for k = -steps - 1, steps + 1 do copy[k] = reached[k] end
		seen[steps + 1] = copy
		for k = -steps, steps, 2 do
			local x = 0
			if k == -steps or k ~= steps and (reached[k - 1] or 0) < (reached[k + 1] or 0) then x = reached[k + 1] or 0 else x = (reached[k - 1] or 0) + 1 end
			while x < n and x - k < m and before[first + x] == after[first + x - k] do x = x + 1 end
			reached[k] = x
			if x >= n and x - k >= m then
				found = steps
				break
			end
		end
		if found then break end
	end
	local back = {}
	--: is(back, List(Step))
	local x, y = n, m
	if found then
		for steps = found, 1, -1 do
			local k, old = x - y, seen[steps + 1] or {}
			local from = k + 1
			if k ~= -steps and (k == steps or (old[k - 1] or 0) >= (old[k + 1] or 0)) then from = k - 1 end
			local old_x = old[from] or 0
			local old_y = old_x - from
			local after_x = from == k - 1 and old_x + 1 or old_x
			while x > after_x do
				back[#back + 1] = { discriminator = "same", before = first + x - 1, after = first + y - 1 }
				x, y = x - 1, y - 1
			end
			if from == k - 1 then back[#back + 1] = { discriminator = "removed", before = first + old_x, after = 0 } else back[#back + 1] = { discriminator = "added", before = 0, after = first + old_y } end
			x, y = old_x, old_y
		end
		while x > 0 do
			back[#back + 1] = { discriminator = "same", before = first + x - 1, after = first + y - 1 }
			x, y = x - 1, y - 1
		end
	else
		for i = m, 1, -1 do back[#back + 1] = { discriminator = "added", before = 0, after = first + i - 1 } end
		for i = n, 1, -1 do back[#back + 1] = { discriminator = "removed", before = first + i - 1, after = 0 } end
	end
	local all = {}
	--: is(all, List(Step))
	for i = 1, first - 1 do all[#all + 1] = { discriminator = "same", before = i, after = i } end
	for i = #back, 1, -1 do local one = back[i] if one then all[#all + 1] = one end end
	for i = 1, #before - last_before do all[#all + 1] = { discriminator = "same", before = last_before + i, after = last_after + i } end
	return all
end

-- Words, what is between them, and each letter of scripts that have no such things.
function M.tokenize(text)
	--: is(text, String)
	--: returns(List(String))
	local all, at = {}, 1
	--: is(all, List(String))
	while at <= #text do
		local piece = text:match("^%s+", at) or text:match("^[%w_\195-\223\128-\191]+", at) or text:match("^[%z\1-\127\194-\244][\128-\191]*", at) or text:sub(at, at)
		all[#all + 1] = piece
		at = at + #piece
	end
	return all
end

function M.same_places(before, after)
	--: is(before, List(String)); is(after, List(String))
	--: returns(Map(Number, Number))
	local all = {}
	--: is(all, Map(Number, Number))
	for _, step in ipairs(steps_between(before, after)) do if step.discriminator == "same" then all[step.before] = step.after end end
	return all
end

function M.diff_words(before, after)
	--: is(before, String); is(after, String)
	--: returns(List(DifferentPart))
	local a, b, parts = M.tokenize(before), M.tokenize(after), {}
	--: is(parts, List(DifferentPart))
	local gone, new = {}, {}
	--: is(gone, List(String)); is(new, List(String))
	-- What went stands before what came instead of it.
	local function flush()
		if #gone > 0 then parts[#parts + 1] = { discriminator = "removed", text = table.concat(gone) } end
		if #new > 0 then parts[#parts + 1] = { discriminator = "added", text = table.concat(new) } end
		gone, new = {}, {}
	end
	for _, step in ipairs(steps_between(a, b)) do
		if step.discriminator == "removed" then gone[#gone + 1] = a[step.before] or ""
		elseif step.discriminator == "added" then new[#new + 1] = b[step.after] or ""
		else
			flush()
			local text, last = a[step.before] or "", parts[#parts]
			if last and last.discriminator == "same" then parts[#parts] = { discriminator = "same", text = last.text .. text } else parts[#parts + 1] = { discriminator = "same", text = text } end
		end
	end
	flush()
	return parts
end

local function kind_of(block)
	--: is(block, TextBlock)
	--: returns(String)
	if block.discriminator == "heading" then return "heading " .. block.level else return block.discriminator end
end

-- How much of both is the same, from 0 to 1.
local function likeness(parts)
	--: is(parts, List(DifferentPart))
	--: returns(Number)
	local same, all = 0, 0
	for _, one in ipairs(parts) do
		local count = #one.text:gsub("%s", "")
		all = all + count
		if one.discriminator == "same" then same = same + count end
	end
	return all == 0 and 0 or same / all
end

function M.compare(before, after)
	--: is(before, List(Block)); is(after, List(Block))
	--: returns(List(Difference))
	local a, b = documents.list_text_blocks(before), documents.list_text_blocks(after)
	local function keys(list)
		--: is(list, List(TextBlock))
		--: returns(List(String))
		local all = {}
		--: is(all, List(String))
		for i, one in ipairs(list) do all[i] = kind_of(one) .. "\0" .. one.text end
		return all
	end
	local all, gone, new = {}, {}, {}
	--: is(all, List(Difference)); is(gone, List(TextBlock)); is(new, List(TextBlock))
	-- Of those between two that are the same, the ones that are alike belong together, in their order.
	local function flush()
		local at = 1
		for _, old in ipairs(gone) do
			local best, most, best_parts = nil, 0.4, nil
			--: is(best, Optional(Number)); is(best_parts, Optional(List(DifferentPart)))
			for i = at, math.min(#new, at + 20) do
				local other = new[i]
				if other then
					local parts = M.diff_words(old.text, other.text)
					local how = likeness(parts)
					if how > most then best, most, best_parts = i, how, parts end
				end
			end
			local other = best and new[best]
			if best and other and best_parts then
				for i = at, best - 1 do local one = new[i] if one then all[#all + 1] = { discriminator = "added", after = one } end end
				all[#all + 1] = { discriminator = "changed", before = old, after = other, parts = best_parts }
				at = best + 1
			else all[#all + 1] = { discriminator = "removed", before = old } end
		end
		for i = at, #new do local one = new[i] if one then all[#all + 1] = { discriminator = "added", after = one } end end
		gone, new = {}, {}
	end
	for _, step in ipairs(steps_between(keys(a), keys(b))) do
		local old, one = a[step.before], b[step.after]
		if old and one then
			flush()
			all[#all + 1] = { discriminator = "same", before = old, after = one }
		elseif old then gone[#gone + 1] = old
		elseif one then new[#new + 1] = one end
	end
	flush()
	return all
end

function M.new_texts(differences)
	--: is(differences, List(Difference))
	--: returns(List(documents.ReplaceTextChange))
	local all = {}
	--: is(all, List(documents.ReplaceTextChange))
	for _, one in ipairs(differences) do
		if one.discriminator == "changed" then
			local at, last = 0, nil
			--: is(last, Optional(documents.ReplaceTextChange))
			for _, part in ipairs(one.parts) do
				if part.discriminator == "same" then at, last = at + #part.text, nil
				elseif part.discriminator == "removed" then
					local new = { discriminator = "replace text", block = one.before, start_byte = at, end_byte = at + #part.text, replacement_text = "" }
					--: is(new, documents.ReplaceTextChange)
					all[#all + 1], at = new, at + #part.text
					last = all[#all]
				elseif last then last.replacement_text = part.text
				else all[#all + 1] = { discriminator = "replace text", block = one.before, start_byte = at, end_byte = at, replacement_text = part.text } end
			end
		else continue end
	end
	return all
end

--: Counts = { order = List(String), count = Map(String, Number), named = Map(String, String), content = Map(String, String) }
local function counts_of(blocks)
	--: is(blocks, List(Block))
	--: returns(Counts, Counts)
	local own, words = { order = {}, count = {}, named = {}, content = {} }, { order = {}, count = {}, named = {}, content = {} }
	--: is(own, Counts); is(words, Counts)
	local function add(to, key, name, content)
		--: is(to, Counts); is(key, String); is(name, String); is(content, Optional(String))
		--: returns()
		if not to.count[key] then to.order[#to.order + 1], to.named[key], to.content[key] = key, name, content end
		to.count[key] = (to.count[key] or 0) + 1
	end
	local look = nil
	--: is(look, Optional(Function({ List(Block) }, {})))
	local function text_of(block)
		--: is(block, TextBlock)
		--: returns()
		for word in documents.get_text_with_suggestions_accepted(block):gmatch("%S+") do add(words, word, word) end
		if block.discriminator == "heading" then add(own, "heading " .. block.level .. block.text, ("a heading of level %d"):format(block.level), block.text)
		elseif block.discriminator == "code" then
			add(own, "code " .. block.text:gsub("\n$", ""), "that something is code", block.text:sub(1, 60))
			if block.language then add(own, "language " .. block.language, "that the code is in " .. block.language) end
		else end
		for _, mark in ipairs(block.marks) do
			local under = block.text:sub(mark.start_byte + 1, mark.end_byte)
			local short = under:sub(1, 60)
			if mark.discriminator == "style" then for word in under:gmatch("%S+") do add(own, mark.text_style .. word, "that something is " .. mark.text_style, word) end
			elseif mark.discriminator == "code" then add(own, "inline" .. under, "that something is code", short)
			elseif mark.discriminator == "link" then
				add(own, "link" .. mark.destination, "a link", mark.destination)
				if mark.title then add(own, "title" .. mark.title, "the title of a link", mark.title) end
			elseif mark.discriminator == "image" then
				add(own, "picture", "a picture")
				if mark.html_width or mark.html_height then add(own, "picture size", "the size of a picture") end
			elseif mark.discriminator == "formula" then add(own, "formula", "a formula")
			elseif mark.discriminator == "footnote" then
				add(own, "note", "a note")
				if look then look(mark.blocks) end
			elseif mark.discriminator == "citation" then for _, one in ipairs(mark.cited_sources) do add(own, "cited" .. one.key, "that something is cited", one.key) end
			elseif mark.discriminator == "insertion" then add(own, "insertion" .. under, "that something is only suggested", short)
			elseif mark.discriminator == "deletion" then add(own, "deletion" .. under, "that something is suggested to go", short)
			elseif mark.discriminator == "comment" then add(own, "comment" .. mark.text, "a comment", mark.text)
			elseif mark.discriminator == "tag" then add(own, "tag" .. mark.name, "that something is a tag", mark.name)
			elseif mark.discriminator == "embed" then add(own, "embedded" .. mark.destination, "embedded content", mark.destination)
			else continue end
		end
	end
	look = function(list)
		for _, block in ipairs(list) do
			local text = documents.text_block_from_block(block)
			if text then text_of(text)
			else
				local inner = documents.list_child_blocks(block)
				if block.discriminator == "list" then
					for _, item in ipairs(block.items) do
						add(own, "item " .. tostring(block.is_ordered), block.is_ordered and "an item of a numbered list" or "an item of a list")
						if item.is_checked ~= nil then add(own, "checked " .. tostring(item.is_checked), "whether an item is checked") end
					end
				elseif block.discriminator == "table" then for _, row in ipairs(block.rows) do for _ in ipairs(row) do add(own, "cell", "a cell of a table") end end
				elseif block.discriminator == "quote" then add(own, "quote", "that something is a quote")
				elseif block.discriminator == "thematic break" then add(own, "line", "a line across")
				else end
				local go = look
				if go then go(inner) end
			end
		end
	end
	look(blocks)
	return own, words
end

function M.find_data_losses(before, after)
	--: is(before, List(Block)); is(after, List(Block))
	--: returns(List(results.DataLoss))
	local own, words = counts_of(before)
	local new, new_words = counts_of(after)
	local losses, gone = {}, {}
	--: is(losses, List(results.DataLoss)); is(gone, List(String))
	for _, word in ipairs(words.order) do for _ = 1, (words.count[word] or 0) - (new_words.count[word] or 0) do gone[#gone + 1] = word end end
	if #gone > 0 then losses[1] = { lost_item_description = #gone == 1 and "a word" or #gone .. " words", identifying_content = table.concat(gone, " ", 1, math.min(#gone, 20)) .. (#gone > 20 and " ..." or ""), reason = "the new document doesn't have it" } end
	for _, key in ipairs(own.order) do
		local count = (own.count[key] or 0) - (new.count[key] or 0)
		if count > 0 then losses[#losses + 1] = { lost_item_description = (own.named[key] or key) .. (count > 1 and ", " .. count .. " times" or ""), identifying_content = own.content[key], reason = "the new document doesn't have it" } end
	end
	return losses
end

return M
