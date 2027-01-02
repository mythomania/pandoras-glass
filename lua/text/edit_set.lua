-- Edits that are proposed but not made yet, such as by replacing in many files, renaming, a patch or a change of settings. The person
-- selects which entries to apply.
--
-- EditedText: address: Identifies the text. content: The text that the entries were made for.
-- EditPart: text: The index in `texts`. from_byte, to_byte: The replaced bytes, from 0 and before to_byte, in `content` before any entry is
-- applied.
-- EditEntry: Is applied as a whole or not at all, and can have parts in several texts. label: For people, such as `services.web.image`.
--   Without it, the changed line is shown.
-- EditSet: Parts of different entries can't overlap, so that each entry can be applied without the others. Parts that insert at the same
--   position are applied in the order of the entries and of their parts. validate_content(text_index, content): Returns an error message if
--   a text must not get this content, or nil. Is called with the final content before anything is applied.
local difference = require("text.difference")
local edits = require("text.edit")
local pieces = require("text.piece_tree")

local M = {}

--: EditedText = { address = String, content = String }
--: EditPart = { text = Number, from_byte = Number, to_byte = Number, replacement = String }
--: EditEntry = { label = Optional(String), edit_parts = List(EditPart) }
--: ContentValidator = Function({ Number, String }, { Optional(String) })
--: EditSet = { title = String, texts = List(EditedText), entries = List(EditEntry), validate_content = Optional(ContentValidator) }
--: is_data_type(EditSet)
--: SelectedEntryIndices = Set(Number)
--: OrderedEditPart = { part = EditPart, order = Number }

-- Returns the replacements for each text, in its order, or nil and an error message.
function M.compute_replacements_by_text(set, selected_entries)
	--: is(set, EditSet); is(selected_entries, SelectedEntryIndices)
	--: returns(Optional(List(List(edits.TextReplacement))), Optional(String))
	local ordered_parts_by_text, part_count = {}, 0 --: is(ordered_parts_by_text, List(List(OrderedEditPart)))
	for i in ipairs(set.texts) do ordered_parts_by_text[i] = {} end
	for i, entry in ipairs(set.entries) do
		if selected_entries[i] then
			for _, part in ipairs(entry.edit_parts) do
				local ordered_parts, text = ordered_parts_by_text[part.text], set.texts[part.text]
				if not ordered_parts or not text or part.from_byte < 0 or part.from_byte > part.to_byte or part.to_byte > #text.content then return nil, "An edit is outside its text." end
				part_count = part_count + 1
				ordered_parts[#ordered_parts + 1] = { part = part, order = part_count }
			end
		end
	end
	local replacements_by_text = {} --: is(replacements_by_text, List(List(edits.TextReplacement)))
	for i, list in ipairs(ordered_parts_by_text) do
		table.sort(list, function(a, b)
			--: is(a, OrderedEditPart); is(b, OrderedEditPart)
			local first_part, second_part = a.part, b.part
			if first_part.from_byte ~= second_part.from_byte then return first_part.from_byte < second_part.from_byte end
			-- An insertion at the start of a replaced range goes before it.
			local is_first_insertion, is_second_insertion = first_part.from_byte == first_part.to_byte, second_part.from_byte == second_part.to_byte
			if is_first_insertion ~= is_second_insertion then return is_first_insertion end
			return a.order < b.order
		end)
		local replacements, text, end_byte = {}, set.texts[i], 0 --: is(replacements, List(edits.TextReplacement))
		for _, one in ipairs(list) do
			local part, last_replacement = one.part, replacements[#replacements]
			if part.from_byte < end_byte then return nil, "Two edits overlap." end
			local removed = text and text.content:sub(part.from_byte + 1, part.to_byte) or ""
			-- text.edit expects one replacement for each position.
			if last_replacement and last_replacement.pos + #last_replacement.removed == part.from_byte then
				replacements[#replacements] = { pos = last_replacement.pos, removed = last_replacement.removed .. removed, inserted = last_replacement.inserted .. part.replacement }
			elseif removed ~= part.replacement then replacements[#replacements + 1] = { pos = part.from_byte, removed = removed, inserted = part.replacement } end
			end_byte = part.to_byte
		end
		replacements_by_text[i] = replacements
	end
	return replacements_by_text, nil
end

-- Returns the content of each text with the selected entries, or nil and an error message, also if validate_content returns one.
function M.compute_resulting_contents(set, selected_entries)
	--: is(set, EditSet); is(selected_entries, SelectedEntryIndices)
	--: returns(Optional(List(String)), Optional(String))
	local replacements_by_text, error_message = M.compute_replacements_by_text(set, selected_entries)
	if not replacements_by_text then return nil, error_message end
	local resulting_contents, validate_content = {}, set.validate_content --: is(resulting_contents, List(String))
	for i, text in ipairs(set.texts) do
		local content_parts, end_byte = {}, 0 --: is(content_parts, List(String))
		local replacements = replacements_by_text[i] or {} --: is(replacements, List(edits.TextReplacement))
		for _, one in ipairs(replacements) do
			content_parts[#content_parts + 1], content_parts[#content_parts + 2] = text.content:sub(end_byte + 1, one.pos), one.inserted
			end_byte = one.pos + #one.removed
		end
		content_parts[#content_parts + 1] = text.content:sub(end_byte + 1)
		local content = table.concat(content_parts)
		local validation_error = validate_content and #replacements > 0 and validate_content(i, content) or nil
		if validation_error then return nil, validation_error end
		resulting_contents[i] = content
	end
	return resulting_contents, nil
end

-- Returns the set for the current contents, and the indices of the entries that were left out because something else changed in their
-- lines. The other entries keep their order.
function M.rebase(set, contents)
	--: is(set, EditSet); is(contents, List(String))
	--: returns(EditSet, List(Number))
	local regions_by_text, texts = {}, {} --: is(regions_by_text, List(List(difference.Region))); is(texts, List(EditedText))
	for i, text in ipairs(set.texts) do
		local content = contents[i] or text.content
		local comparison = difference.new(pieces.from_text(text.content), pieces.from_text(content), { ignores_space = false })
		while content ~= text.content and not comparison:run_next_step(1e9) do end
		regions_by_text[i], texts[i] = comparison.regions, { address = text.address, content = content }
	end
	local function rebase_part(part)
		--: is(part, EditPart)
		--: returns(Optional(EditPart))
		local offset_shift = 0
		for _, one in ipairs(regions_by_text[part.text] or {}) do
			if part.from_byte < one.before_end_byte and part.to_byte > one.before_start_byte then return nil end
			if one.before_end_byte <= part.from_byte then offset_shift = one.after_end_byte - one.before_end_byte end
		end
		return { text = part.text, from_byte = part.from_byte + offset_shift, to_byte = part.to_byte + offset_shift, replacement = part.replacement }
	end
	local entries, left_out_entry_indices = {}, {} --: is(entries, List(EditEntry)); is(left_out_entry_indices, List(Number))
	for i, entry in ipairs(set.entries) do
		local rebased_parts = {} --: is(rebased_parts, List(EditPart))
		for _, part in ipairs(entry.edit_parts) do
			local rebased_part = rebase_part(part)
			if rebased_part then rebased_parts[#rebased_parts + 1] = rebased_part end
		end
		if #rebased_parts == #entry.edit_parts then entries[#entries + 1] = { label = entry.label, edit_parts = rebased_parts } else left_out_entry_indices[#left_out_entry_indices + 1] = i end
	end
	local rebased_set = { title = set.title, texts = texts, entries = entries, validate_content = set.validate_content } --: is(rebased_set, EditSet)
	return rebased_set, left_out_entry_indices
end

-- Returns where a position of a text is after these replacements, which are those of one text.
function M.map_position(replacements, position)
	--: is(replacements, List(edits.TextReplacement)); is(position, Number)
	--: returns(Number)
	local offset_shift = 0
	for _, one in ipairs(replacements) do
		if position < one.pos then break end
		if position < one.pos + #one.removed then return one.pos + offset_shift + math.min(position - one.pos, #one.inserted) end
		offset_shift = offset_shift + #one.inserted - #one.removed
	end
	return position + offset_shift
end

-- Undoes everything that was applied, in all texts, also if other positions were edited since. Texts that are already as they were before
-- stay as they are. Returns the same as apply, so that this can be undone, too.
--: UndoFunction = Function({}, { Optional(AppliedEditSet), Optional(String), List(Number) })
--: AppliedEditSet = { undo = UndoFunction }

local function select_all_entries(entries)
	--: is(entries, List(EditEntry))
	--: returns(SelectedEntryIndices)
	local selected_entries = {} --: is(selected_entries, SelectedEntryIndices)
	for i in ipairs(entries) do selected_entries[i] = true end
	return selected_entries
end

-- Applies the selected entries as one undo step of each text. edited_texts: By the index of the text. Entries whose lines haven't changed
-- since the set was made are moved along with other edits. If something fails, nothing is changed, and this returns nil, an error message
-- and the indices of the texts that it is about. The caller has to notify the ui.text_field of each text.
function M.apply(set, selected_entries, edited_texts)
	--: is(set, EditSet); is(selected_entries, SelectedEntryIndices); is(edited_texts, List(edits.Text))
	--: returns(Optional(AppliedEditSet), Optional(String), List(Number))
	local contents, has_changed_text = {}, false --: is(contents, List(String))
	for i, text in ipairs(set.texts) do
		local edited_text = edited_texts[i]
		contents[i] = edited_text and edited_text:text() or text.content
		has_changed_text = has_changed_text or contents[i] ~= text.content
	end
	if has_changed_text then
		local rebased_set, left_out_entry_indices = M.rebase(set, contents)
		local is_left_out, changed_text_indices, is_text_listed, rebased_selected_entries = {}, {}, {}, {} --: is(is_left_out, Set(Number)); is(changed_text_indices, List(Number)); is(is_text_listed, Set(Number)); is(rebased_selected_entries, SelectedEntryIndices)
		for _, index in ipairs(left_out_entry_indices) do is_left_out[index] = true end
		local rebased_index = 0
		for i, entry in ipairs(set.entries) do
			if not is_left_out[i] then
				rebased_index = rebased_index + 1
				if selected_entries[i] then rebased_selected_entries[rebased_index] = true end
			elseif selected_entries[i] then
				for _, part in ipairs(entry.edit_parts) do
					local text = set.texts[part.text]
					if text and contents[part.text] ~= text.content and not is_text_listed[part.text] then changed_text_indices[#changed_text_indices + 1], is_text_listed[part.text] = part.text, true end
				end
			end
		end
		if #changed_text_indices > 0 then return nil, "The text has changed since.", changed_text_indices end
		set, selected_entries = rebased_set, rebased_selected_entries
	end
	local replacements_by_text, error_message = M.compute_replacements_by_text(set, selected_entries)
	if not replacements_by_text then return nil, error_message, {} end
	local resulting_contents, validation_error = M.compute_resulting_contents(set, selected_entries)
	if not resulting_contents then return nil, validation_error, {} end
	local read_only_text_indices = {} --: is(read_only_text_indices, List(Number))
	for i, parts in ipairs(replacements_by_text) do
		local edited_text = edited_texts[i]
		if #parts > 0 and (not edited_text or edited_text.is_fixed) then read_only_text_indices[#read_only_text_indices + 1] = i end
	end
	if #read_only_text_indices > 0 then return nil, "The text is read-only.", read_only_text_indices end
	local resulting_texts, reverse_entries = {}, {} --: is(resulting_texts, List(EditedText)); is(reverse_entries, List(EditEntry))
	for i, text in ipairs(set.texts) do
		local replacements, edited_text, offset_shift = replacements_by_text[i] or {}, edited_texts[i], 0
		--: is(replacements, List(edits.TextReplacement))
		if edited_text and #replacements > 0 then
			local mapped_selections = {} --: is(mapped_selections, List(edits.Selection))
			for k, one in ipairs(edited_text.selected) do mapped_selections[k] = { anchor = M.map_position(replacements, one.anchor), caret = M.map_position(replacements, one.caret), affinity = one.affinity } end
			edited_text:replace_ranges(replacements, "set", mapped_selections)
		end
		resulting_texts[i] = { address = text.address, content = resulting_contents[i] or text.content }
		for _, one in ipairs(replacements) do
			reverse_entries[#reverse_entries + 1] = { label = nil, edit_parts = { { text = i, from_byte = one.pos + offset_shift, to_byte = one.pos + offset_shift + #one.inserted, replacement = one.removed } } }
			offset_shift = offset_shift + #one.inserted - #one.removed
		end
	end
	local reverse_set, original_texts = { title = set.title, texts = resulting_texts, entries = reverse_entries, validate_content = nil }, set.texts --: is(reverse_set, EditSet)
	local applied_edit_set = { undo = function()
		local entries_to_undo = select_all_entries(reverse_entries)
		-- The person has already undone it in this text.
		for i, entry in ipairs(reverse_entries) do
			local part = entry.edit_parts[1]
			local edited_text, original_text = part and edited_texts[part.text], part and original_texts[part.text]
			if edited_text and original_text and edited_text:text() == original_text.content then entries_to_undo[i] = nil end
		end
		return M.apply(reverse_set, entries_to_undo, edited_texts)
	end }
	--: is(applied_edit_set, AppliedEditSet)
	return applied_edit_set, nil, {}
end

return M
