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
local difference = require("text.difference")
local edits = require("text.edit")
local pieces = require("text.pieces")

local M = {}

--: EditedText = { address = String, content = String }
--: EditPart = { text = Number, from_byte = Number, to_byte = Number, replacement = String }
--: EditEntry = { label = Optional(String), parts = List(EditPart) }
--: Check = Function({ Number, String }, { Optional(String) })
--: EditSet = { title = String, texts = List(EditedText), entries = List(EditEntry), check = Optional(Check) }
--: Chosen = Set(Number)
--: Placed = { part = EditPart, order = Number }

function M.parts(set, chosen)
	--: is(set, EditSet); is(chosen, Chosen)
	local placed, order = {}, 0 --: is(placed, List(List(Placed)))
	for i in ipairs(set.texts) do placed[i] = {} end
	for i, entry in ipairs(set.entries) do
		if chosen[i] then
			for _, part in ipairs(entry.parts) do
				local list, text = placed[part.text], set.texts[part.text]
				if not list or not text or part.from_byte < 0 or part.from_byte > part.to_byte or part.to_byte > #text.content then return nil, "An edit is outside its text." end
				order = order + 1
				list[#list + 1] = { part = part, order = order }
			end
		end
	end
	local out = {} --: is(out, List(List(edits.Part)))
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
		local parts, text, at = {}, set.texts[i], 0 --: is(parts, List(edits.Part))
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
--: is_function(M.parts, { EditSet, Chosen }, { Optional(List(List(edits.Part))), Optional(String) })

function M.result(set, chosen)
	--: is(set, EditSet); is(chosen, Chosen)
	local all, why = M.parts(set, chosen)
	if not all then return nil, why end
	local out, check = {}, set.check --: is(out, List(String))
	for i, text in ipairs(set.texts) do
		local pieces_of, at = {}, 0 --: is(pieces_of, List(String))
		local parts = all[i] or {} --: is(parts, List(edits.Part))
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
--: is_function(M.result, { EditSet, Chosen }, { Optional(List(String)), Optional(String) })

function M.moved(set, contents)
	--: is(set, EditSet); is(contents, List(String))
	local all, texts = {}, {} --: is(all, List(List(difference.Region))); is(texts, List(EditedText))
	for i, text in ipairs(set.texts) do
		local content = contents[i] or text.content
		local work = difference.new(pieces.of(text.content), pieces.of(content), { ignores_space = false })
		while content ~= text.content and not work:step(1e9) do end
		all[i], texts[i] = work.regions, { address = text.address, content = content }
	end
	local function place_of(part)
		--: is(part, EditPart)
		local by = 0
		for _, one in ipairs(all[part.text] or {}) do
			if part.from_byte < one.to_before and part.to_byte > one.from_before then return nil end
			if one.to_before <= part.from_byte then by = one.to_after - one.to_before end
		end
		return { text = part.text, from_byte = part.from_byte + by, to_byte = part.to_byte + by, replacement = part.replacement }
	end
	--: is_function(place_of, { EditPart }, { Optional(EditPart) })
	local entries, left_out = {}, {} --: is(entries, List(EditEntry)); is(left_out, List(Number))
	for i, entry in ipairs(set.entries) do
		local parts = {} --: is(parts, List(EditPart))
		for _, part in ipairs(entry.parts) do
			local now = place_of(part)
			if now then parts[#parts + 1] = now end
		end
		if #parts == #entry.parts then entries[#entries + 1] = { label = entry.label, parts = parts } else left_out[#left_out + 1] = i end
	end
	local new = { title = set.title, texts = texts, entries = entries, check = set.check } --: is(new, EditSet)
	return new, left_out
end
--: is_function(M.moved, { EditSet, List(String) }, { EditSet, List(Number) })

return M
