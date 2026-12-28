-- Changes of a source text by programs, such as what lua/formatting lays out and the annotations that the type checker writes in: as separate edits, and put into a file.
--
--   source_edits.apply(text, edits) -> the text after them; or nil if they overlap, go backward or are outside of it
--   source_edits.compose(text, first, second) -> the edits of `text` that do what `first` does to it, and `second` to what comes out. nil as for apply
--   source_edits.put(disk, hash, path, known, bytes) -> true; or nil and why, and then the file has what it had. disk: files.on_disk. hash(bytes) -> a text that is another one for other bytes.
--     known: the hash of what the file had when it was read
--     Several things that change one file are applied in memory, one after the other, and put there once.
local on_disk = require("files.on_disk")

local M = {}

-- The bytes from `from_byte`, counted from 0, to before `to_byte`: as text.edit_set has them. A list is in the order of the text, of which each speaks as it is before any of them.
--: Edit = { from_byte = Number, to_byte = Number, replacement = String }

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

function M.put(disk, hash, path, known, bytes)
	--: is(disk, on_disk.Files); is(hash, Function({ String }, { String })); is(path, String); is(known, String); is(bytes, String)
	-- A link stays one.
	local own, missing = disk.realpath(path)
	if not own then return nil, missing or "it isn't there" end
	local before, trouble = disk.read_file(own)
	if not before then return nil, trouble or "it can't be read" end
	if hash(before) ~= known then return nil, CHANGED end
	if before == bytes then return true, nil end
	local status, unknown = disk.status(own)
	if not status then return nil, unknown or "it can't be looked at" end
	-- Whoever looks for sources by their ending doesn't find it.
	local new = own .. ".new"
	if not disk.is_free(new) then return nil, new .. " is there already, perhaps from a computer that stopped" end
	local is_written, why = disk.replace_file(new, bytes)
	if is_written then is_written, why = disk.set_rights(new, status.rights) end
	if not is_written then
		disk.remove(new)
		return nil, why or "it can't be written"
	end
	if disk.exchange(new, own) then
		-- What was there until this moment has the other name now, so nobody's change in between is lost.
		local old = disk.read_file(new)
		if old and hash(old) == known then
			disk.remove(new)
			return true, nil
		end
		if disk.exchange(new, own) then
			disk.remove(new)
			return nil, CHANGED
		end
		return nil, CHANGED .. ", and what it had then is in " .. new
	end
	-- Where names can't be exchanged, a change between this look and the next line would be lost.
	local again = disk.read_file(own)
	if not again or hash(again) ~= known then
		disk.remove(new)
		return nil, CHANGED
	end
	local is_done, reason = disk.rename(new, own)
	if not is_done then
		disk.remove(new)
		return nil, reason or "it can't be replaced"
	end
	return true, nil
end
--: is_function(M.put, { on_disk.Files, Function({ String }, { String }), String, String, String }, { Optional(Boolean), Optional(String) })

return M
