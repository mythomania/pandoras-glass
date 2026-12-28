-- Changes of a source text by programs, such as what lua/formatting lays out and the annotations that the type checker writes in: as separate edits, and put into a file.
--
--   source_edits.apply(text, edits) -> the text after them; or nil if they overlap, go backward or are outside of it
--   source_edits.compose(text, first, second) -> the edits of `text` that do what `first` does to it, and `second` to what comes out. nil as for apply
--   source_edits.put(files, path, known, bytes) -> true; or nil and why, and then the file has what it had. known: the hash of what it had when it was read
--     Several things that change one file are applied in memory, one after the other, and put there once.
local M = {}

-- The bytes from `from_byte`, counted from 0, to before `to_byte`: as text.edit_set has them. A list is in the order of the text, of which each speaks as it is before any of them.
--: Edit = { from_byte = Number, to_byte = Number, replacement = String }
-- read(path) -> its bytes. write_beside(path, bytes) -> the path of a new file in the same directory, with the same rights. exchange(one, other): swaps two names in one step; nil where that can't be.
-- rename(from, to): in one step, replaces what is there. hash(bytes) -> a text that is another one for other bytes
-- real(path) -> the path of the file that it leads to, if it is a link
--: Files = {
--:     real = Function({ String }, { Optional(String), Optional(String) }),
--:     read = Function({ String }, { Optional(String), Optional(String) }), write_beside = Function({ String, String }, { Optional(String), Optional(String) }),
--:     exchange = Function({ String, String }, { Optional(Boolean), Optional(String) }), rename = Function({ String, String }, { Optional(Boolean), Optional(String) }),
--:     remove = Function({ String }, { Optional(Boolean), Optional(String) }), hash = Function({ String }, { String })
--: }

function M.apply(text, edits)
	--: is(text, String); is(edits, List(Edit))
	local parts, at = {}, 0 --: is(parts, List(String))
	for _, edit in ipairs(edits) do
		if edit.from_byte < at or edit.to_byte < edit.from_byte or edit.to_byte > #text then return nil end
		parts[#parts + 1] = text:sub(at + 1, edit.from_byte)
		parts[#parts + 1] = edit.replacement
		at = edit.to_byte
	end
	parts[#parts + 1] = text:sub(at + 1)
	return table.concat(parts)
end
--: is_function(M.apply, { String, List(Edit) }, { Optional(String) })

-- A stretch of the text between the two steps: of the original, from `from` to before `to`, or new.
--: Piece = { from = Number, to = Number, new = Optional(String) }

local function pieces_of(text, edits)
	--: is(text, String); is(edits, List(Edit))
	local out, at = {}, 0 --: is(out, List(Piece))
	for _, edit in ipairs(edits) do
		if edit.from_byte < at or edit.to_byte < edit.from_byte or edit.to_byte > #text then return nil end
		if edit.from_byte > at then out[#out + 1] = { from = at, to = edit.from_byte, new = nil } end
		if edit.replacement ~= "" then out[#out + 1] = { from = 0, to = #edit.replacement, new = edit.replacement } end
		at = edit.to_byte
	end
	if at < #text then out[#out + 1] = { from = at, to = #text, new = nil } end
	return out
end
--: is_function(pieces_of, { String, List(Edit) }, { Optional(List(Piece)) })

function M.compose(text, first, second)
	--: is(text, String); is(first, List(Edit)); is(second, List(Edit))
	local pieces = pieces_of(text, first)
	if not pieces then return nil end
	local kept = {} --: is(kept, List(Piece))
	-- The next piece, how much of it is done, and where that is in the text between the steps.
	local index, done, at = 1, 0, 0
	-- Goes on to `to`, and keeps what is on the way or leaves it out.
	local function go(to, is_kept)
		--: is(to, Number); is(is_kept, Boolean)
		while at < to do
			local piece = pieces[index]
			if not piece then return false end
			local taken = math.min(to - at, piece.to - piece.from - done)
			if is_kept then
				local from = piece.from + done
				kept[#kept + 1] = piece.new and { from = 0, to = taken, new = piece.new:sub(done + 1, done + taken) } or { from = from, to = from + taken, new = nil }
			end
			at, done = at + taken, done + taken
			if done == piece.to - piece.from then index, done = index + 1, 0 end
		end
		return true
	end
	--: is_function(go, { Number, Boolean }, { Boolean })
	for _, edit in ipairs(second) do
		if edit.from_byte < at or edit.to_byte < edit.from_byte or not go(edit.from_byte, true) or not go(edit.to_byte, false) then return nil end
		if edit.replacement ~= "" then kept[#kept + 1] = { from = 0, to = 0, new = edit.replacement } end
	end
	while pieces[index] do
		local piece = pieces[index]
		if piece then go(at + piece.to - piece.from - done, true) end
	end
	local out, reached, new = {}, 0, {} --: is(out, List(Edit)); is(new, List(String))
	local function close(to)
		--: is(to, Number)
		local replacement = table.concat(new)
		if (to > reached or replacement ~= "") and text:sub(reached + 1, to) ~= replacement then out[#out + 1] = { from_byte = reached, to_byte = to, replacement = replacement } end
		new = {}
	end
	--: is_function(close, { Number }, {})
	for _, piece in ipairs(kept) do
		if piece.new then
			new[#new + 1] = piece.new
		else
			if piece.from > reached or #new > 0 then close(piece.from) end
			reached = piece.to
		end
	end
	close(#text)
	return out
end
--: is_function(M.compose, { String, List(Edit), List(Edit) }, { Optional(List(Edit)) })

local CHANGED = "it was changed after it was read"

function M.put(files, path, known, bytes)
	--: is(files, Files); is(path, String); is(known, String); is(bytes, String)
	local found, missing = files.real(path)
	if not found then return nil, missing or "it isn't there" end
	path = found
	local before, trouble = files.read(path)
	if not before then return nil, trouble or "it can't be read" end
	if files.hash(before) ~= known then return nil, CHANGED end
	if before == bytes then return true, nil end
	local new, why = files.write_beside(path, bytes)
	if not new then return nil, why or "it can't be written" end
	if files.exchange(new, path) then
		-- What was there until this moment has the other name now, so nobody's change in between is lost.
		local old = files.read(new)
		if old and files.hash(old) == known then
			files.remove(new)
			return true, nil
		end
		if files.exchange(new, path) then
			files.remove(new)
			return nil, CHANGED
		end
		return nil, CHANGED .. ", and what it had then is in " .. new
	end
	local again = files.read(path)
	if not again or files.hash(again) ~= known then
		files.remove(new)
		return nil, CHANGED
	end
	local is_done, reason = files.rename(new, path)
	if not is_done then
		files.remove(new)
		return nil, reason or "it can't be replaced"
	end
	return true, nil
end
--: is_function(M.put, { Files, String, String, String }, { Optional(Boolean), Optional(String) })

return M
