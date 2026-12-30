-- Edits that are proposed and not yet made: by replacing in many files, renaming, a patch, a change of settings. Whoever proposes them makes an EditSet; which of its entries are applied is chosen later.
--
--   EditedText: address: whose text it is. content: the text that the entries were made for
--   EditPart: text: the index in `texts`. from_byte, to_byte: from 0, and before to_byte, in `content` before any entry is applied
--   EditEntry: applied as a whole or not at all. label: for people, such as `services.web.image`; without one, the changed line is shown. Its parts can be in several texts
--   EditSet: parts of different entries mustn't overlap, so that any of them can be applied without the others: what only makes sense together is one entry. Parts that insert at the same byte are applied
--     in the order of `entries`, and within an entry in that of its parts. check(text, content) -> why a text mustn't become this, or nil: asked with the final text before anything is applied
--
--   edit_set.parts(set, chosen) -> by the index of a text, the parts for text.edit's change, in order; or nil and why not. chosen: by the index of an entry
--   edit_set.result(set, chosen) -> by the index of a text, what it becomes; or nil and why not, also if check says so
--   edit_set.moved(set, contents) -> the same set for the texts as they are now, by their index, and which entries are left out, as something else has changed in their lines: by their index in `set`.
--     entries of the new set are in the same order
--   edit_set.place(parts, at) -> where the byte `at` of a text is once these parts are applied: those of one text, as edit_set.parts returns them
--   edit_set.apply(set, chosen, texts) -> done; or nil, why not and the indices of the texts that it's about, and then nothing is changed. texts: by index, the text.edit's Text of each, as it is by now: entries whose
--     lines haven't changed since are moved along. It is one step in the history of each text. The caller tells the ui.text_field of each
--   done.back() -> done, or nil, why not and which: takes back all of it, in all texts, also if other places were edited since; the new `done` takes that back. A text that is as it was before is left as it is
local difference = require("text.difference")
local edits = require("text.edit")
local pieces = require("text.piece_tree")

local M = {}

--: EditedText = { address = String, content = String }
--: EditPart = { text = Number, from_byte = Number, to_byte = Number, replacement = String }
--: EditEntry = { label = Optional(String), edit_parts = List(EditPart) }
--: Check = Function({ Number, String }, { Optional(String) })
--: EditSet = { title = String, texts = List(EditedText), entries = List(EditEntry), validate_content = Optional(Check) }
--: SelectedEntryIndices = Set(Number)
--: Placed = { part = EditPart, order = Number }

function M.compute_replacements_by_text(set, chosen)
	--: is(set, EditSet); is(chosen, SelectedEntryIndices)
	--: returns(Optional(List(List(edits.TextReplacement))), Optional(String))
	local placed, order = {}, 0 --: is(placed, List(List(Placed)))
	for i in ipairs(set.texts) do placed[i] = {} end
	for i, entry in ipairs(set.entries) do
		if chosen[i] then
			for _, part in ipairs(entry.edit_parts) do
				local list, text = placed[part.text], set.texts[part.text]
				if not list or not text or part.from_byte < 0 or part.from_byte > part.to_byte or part.to_byte > #text.content then return nil, "An edit is outside its text." end
				order = order + 1
				list[#list + 1] = { part = part, order = order }
			end
		end
	end
	local out = {} --: is(out, List(List(edits.TextReplacement)))
	for i, list in ipairs(placed) do
		table.sort(list, function(a, b)
			--: is(a, Placed); is(b, Placed)
			local x, y = a.part, b.part
			if x.from_byte ~= y.from_byte then return x.from_byte < y.from_byte end
			-- What is inserted at the start of something that is replaced stands before it.
			local is_x, is_y = x.from_byte == x.to_byte, y.from_byte == y.to_byte
			if is_x ~= is_y then return is_x end
			return a.order < b.order
		end)
		local parts, text, at = {}, set.texts[i], 0 --: is(parts, List(edits.TextReplacement))
		for _, one in ipairs(list) do
			local part, last = one.part, parts[#parts]
			if part.from_byte < at then return nil, "Two edits overlap." end
			local removed = text and text.content:sub(part.from_byte + 1, part.to_byte) or ""
			-- text.edit takes one part for each place.
			if last and last.pos + #last.removed == part.from_byte then
				parts[#parts] = { pos = last.pos, removed = last.removed .. removed, inserted = last.inserted .. part.replacement }
			elseif removed ~= part.replacement then parts[#parts + 1] = { pos = part.from_byte, removed = removed, inserted = part.replacement } end
			at = part.to_byte
		end
		out[i] = parts
	end
	return out, nil
end

function M.compute_resulting_contents(set, chosen)
	--: is(set, EditSet); is(chosen, SelectedEntryIndices)
	--: returns(Optional(List(String)), Optional(String))
	local all, why = M.compute_replacements_by_text(set, chosen)
	if not all then return nil, why end
	local out, check = {}, set.validate_content --: is(out, List(String))
	for i, text in ipairs(set.texts) do
		local pieces_of, at = {}, 0 --: is(pieces_of, List(String))
		local parts = all[i] or {} --: is(parts, List(edits.TextReplacement))
		for _, one in ipairs(parts) do
			pieces_of[#pieces_of + 1], pieces_of[#pieces_of + 2] = text.content:sub(at + 1, one.pos), one.inserted
			at = one.pos + #one.removed
		end
		pieces_of[#pieces_of + 1] = text.content:sub(at + 1)
		local content = table.concat(pieces_of)
		local wrong = check and #parts > 0 and check(i, content) or nil
		if wrong then return nil, wrong end
		out[i] = content
	end
	return out, nil
end

function M.rebase(set, contents)
	--: is(set, EditSet); is(contents, List(String))
	--: returns(EditSet, List(Number))
	local all, texts = {}, {} --: is(all, List(List(difference.Region))); is(texts, List(EditedText))
	for i, text in ipairs(set.texts) do
		local content = contents[i] or text.content
		local work = difference.new(pieces.from_text(text.content), pieces.from_text(content), { ignores_space = false })
		while content ~= text.content and not work:run_next_step(1e9) do end
		all[i], texts[i] = work.regions, { address = text.address, content = content }
	end
	local function place_of(part)
		--: is(part, EditPart)
		--: returns(Optional(EditPart))
		local by = 0
		for _, one in ipairs(all[part.text] or {}) do
			if part.from_byte < one.before_end_byte and part.to_byte > one.from_before then return nil end
			if one.before_end_byte <= part.from_byte then by = one.after_end_byte - one.before_end_byte end
		end
		return { text = part.text, from_byte = part.from_byte + by, to_byte = part.to_byte + by, replacement = part.replacement }
	end
	local entries, left_out = {}, {} --: is(entries, List(EditEntry)); is(left_out, List(Number))
	for i, entry in ipairs(set.entries) do
		local parts = {} --: is(parts, List(EditPart))
		for _, part in ipairs(entry.edit_parts) do
			local now = place_of(part)
			if now then parts[#parts + 1] = now end
		end
		if #parts == #entry.edit_parts then entries[#entries + 1] = { label = entry.label, edit_parts = parts } else left_out[#left_out + 1] = i end
	end
	local new = { title = set.title, texts = texts, entries = entries, validate_content = set.validate_content } --: is(new, EditSet)
	return new, left_out
end

function M.map_position(parts, at)
	--: is(parts, List(edits.TextReplacement)); is(at, Number)
	--: returns(Number)
	local by = 0
	for _, one in ipairs(parts) do
		if at < one.pos then break end
		if at < one.pos + #one.removed then return one.pos + by + math.min(at - one.pos, #one.inserted) end
		by = by + #one.inserted - #one.removed
	end
	return at + by
end

--: Step = Function({}, { Optional(Done), Optional(String), List(Number) })
--: Done = { undo = Step }

local function every(entries)
	--: is(entries, List(EditEntry))
	--: returns(SelectedEntryIndices)
	local out = {} --: is(out, SelectedEntryIndices)
	for i in ipairs(entries) do out[i] = true end
	return out
end

function M.apply(set, chosen, texts)
	--: is(set, EditSet); is(chosen, SelectedEntryIndices); is(texts, List(edits.Text))
	--: returns(Optional(Done), Optional(String), List(Number))
	local contents, is_other = {}, false --: is(contents, List(String))
	for i, text in ipairs(set.texts) do
		local on = texts[i]
		contents[i] = on and on:text() or text.content
		is_other = is_other or contents[i] ~= text.content
	end
	if is_other then
		local now, left_out = M.rebase(set, contents)
		local is_left_out, bad, seen, kept = {}, {}, {}, {} --: is(is_left_out, Set(Number)); is(bad, List(Number)); is(seen, Set(Number)); is(kept, SelectedEntryIndices)
		for _, index in ipairs(left_out) do is_left_out[index] = true end
		local index = 0
		for i, entry in ipairs(set.entries) do
			if not is_left_out[i] then
				index = index + 1
				if chosen[i] then kept[index] = true end
			elseif chosen[i] then
				for _, part in ipairs(entry.edit_parts) do
					local text = set.texts[part.text]
					if text and contents[part.text] ~= text.content and not seen[part.text] then bad[#bad + 1], seen[part.text] = part.text, true end
				end
			end
		end
		if #bad > 0 then return nil, "The text has changed since.", bad end
		set, chosen = now, kept
	end
	local all, why = M.compute_replacements_by_text(set, chosen)
	if not all then return nil, why, {} end
	local result, wrong = M.compute_resulting_contents(set, chosen)
	if not result then return nil, wrong, {} end
	local locked = {} --: is(locked, List(Number))
	for i, parts in ipairs(all) do
		local on = texts[i]
		if #parts > 0 and (not on or on.is_fixed) then locked[#locked + 1] = i end
	end
	if #locked > 0 then return nil, "The text is read-only.", locked end
	local after, entries = {}, {} --: is(after, List(EditedText)); is(entries, List(EditEntry))
	for i, text in ipairs(set.texts) do
		local parts, on, by = all[i] or {}, texts[i], 0
		--: is(parts, List(edits.TextReplacement))
		if on and #parts > 0 then
			local selected = {} --: is(selected, List(edits.Selection))
			for k, one in ipairs(on.selected) do selected[k] = { anchor = M.map_position(parts, one.anchor), caret = M.map_position(parts, one.caret), affinity = one.affinity } end
			on:change(parts, "set", selected)
		end
		after[i] = { address = text.address, content = result[i] or text.content }
		for _, one in ipairs(parts) do
			entries[#entries + 1] = { label = nil, edit_parts = { { text = i, from_byte = one.pos + by, to_byte = one.pos + by + #one.inserted, replacement = one.removed } } }
			by = by + #one.inserted - #one.removed
		end
	end
	local reverse, before = { title = set.title, texts = after, entries = entries, validate_content = nil }, set.texts --: is(reverse, EditSet)
	local done = { undo = function()
		local wanted = every(entries)
		-- Somebody has taken it back in a text by itself already.
		for i, entry in ipairs(entries) do
			local part = entry.edit_parts[1]
			local on, text = part and texts[part.text], part and before[part.text]
			if on and text and on:text() == text.content then wanted[i] = nil end
		end
		return M.apply(reverse, wanted, texts)
	end }
	--: is(done, Done)
	return done, nil, {}
end

return M
