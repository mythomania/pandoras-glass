-- Edits that programs make to source texts, such as formatting and written annotations. To make several changes to one file, apply them in
-- memory and write the file once.
local file_system = require("files.file_system")

local M = {}

-- Replaces the bytes from from_byte to before to_byte, counted from 0. In a list, the edits are in the order of the text, don't overlap,
-- and all refer to the text before any of them.
--: Edit = { from_byte = Number, to_byte = Number, replacement = String }

-- Returns the edited text, or nil if the edits overlap, are out of order or are outside of the text.
function M.apply(text, edits)
	--: is(text, String); is(edits, List(Edit))
	--: returns(Optional(String))
	local parts, end_byte = {}, 0 --: is(parts, List(String))
	for _, edit in ipairs(edits) do
		if edit.from_byte < end_byte or edit.to_byte < edit.from_byte or edit.to_byte > #text then return nil end
		parts[#parts + 1] = text:sub(end_byte + 1, edit.from_byte)
		parts[#parts + 1] = edit.replacement
		end_byte = edit.to_byte
	end
	parts[#parts + 1] = text:sub(end_byte + 1)
	return table.concat(parts)
end

-- A piece of the text after the first edits: the bytes from start_byte to before end_byte of the original text, or of inserted_text.
--: ComposedPiece = { start_byte = Number, end_byte = Number, inserted_text = Optional(String) }

local function split_into_pieces(text, edits)
	--: is(text, String); is(edits, List(Edit))
	--: returns(Optional(List(ComposedPiece)))
	local pieces, end_byte = {}, 0 --: is(pieces, List(ComposedPiece))
	for _, edit in ipairs(edits) do
		if edit.from_byte < end_byte or edit.to_byte < edit.from_byte or edit.to_byte > #text then return nil end
		if edit.from_byte > end_byte then pieces[#pieces + 1] = { start_byte = end_byte, end_byte = edit.from_byte, inserted_text = nil } end
		if edit.replacement ~= "" then pieces[#pieces + 1] = { start_byte = 0, end_byte = #edit.replacement, inserted_text = edit.replacement } end
		end_byte = edit.to_byte
	end
	if end_byte < #text then pieces[#pieces + 1] = { start_byte = end_byte, end_byte = #text, inserted_text = nil } end
	return pieces
end

-- Returns edits of `text` that have the same effect as `first` and then `second`, which refers to the result of `first`. Returns nil if
-- either can't be applied.
function M.compose(text, first, second)
	--: is(text, String); is(first, List(Edit)); is(second, List(Edit))
	--: returns(Optional(List(Edit)))
	local pieces = split_into_pieces(text, first)
	if not pieces then return nil end
	local result_pieces = {} --: is(result_pieces, List(ComposedPiece))
	-- The next piece, how many of its bytes are consumed, and the position in the text after the first edits.
	local piece_index, consumed_bytes, intermediate_offset = 1, 0, 0
	-- Consumes the pieces up to end_byte, and adds them to the result if is_kept.
	local function advance_to(end_byte, is_kept)
		--: is(end_byte, Number); is(is_kept, Boolean)
		--: returns(Boolean)
		while intermediate_offset < end_byte do
			local piece = pieces[piece_index]
			if not piece then return false end
			local byte_count = math.min(end_byte - intermediate_offset, piece.end_byte - piece.start_byte - consumed_bytes)
			if is_kept then
				local start_byte = piece.start_byte + consumed_bytes
				result_pieces[#result_pieces + 1] = piece.inserted_text and { start_byte = 0, end_byte = byte_count, inserted_text = piece.inserted_text:sub(consumed_bytes + 1, consumed_bytes + byte_count) } or { start_byte = start_byte, end_byte = start_byte + byte_count, inserted_text = nil }
			end
			intermediate_offset, consumed_bytes = intermediate_offset + byte_count, consumed_bytes + byte_count
			if consumed_bytes == piece.end_byte - piece.start_byte then piece_index, consumed_bytes = piece_index + 1, 0 end
		end
		return true
	end
	for _, edit in ipairs(second) do
		if edit.from_byte < intermediate_offset or edit.to_byte < edit.from_byte or not advance_to(edit.from_byte, true) or not advance_to(edit.to_byte, false) then return nil end
		if edit.replacement ~= "" then result_pieces[#result_pieces + 1] = { start_byte = 0, end_byte = 0, inserted_text = edit.replacement } end
	end
	while pieces[piece_index] do
		local piece = pieces[piece_index]
		if piece then advance_to(intermediate_offset + piece.end_byte - piece.start_byte - consumed_bytes, true) end
	end
	local composed_edits, source_end_byte, inserted_texts = {}, 0, {} --: is(composed_edits, List(Edit)); is(inserted_texts, List(String))
	local function finish_edit(end_byte)
		--: is(end_byte, Number)
		--: returns()
		local replacement = table.concat(inserted_texts)
		if (end_byte > source_end_byte or replacement ~= "") and text:sub(source_end_byte + 1, end_byte) ~= replacement then composed_edits[#composed_edits + 1] = { from_byte = source_end_byte, to_byte = end_byte, replacement = replacement } end
		inserted_texts = {}
	end
	for _, piece in ipairs(result_pieces) do
		if piece.inserted_text then
			inserted_texts[#inserted_texts + 1] = piece.inserted_text
		else
			if piece.start_byte > source_end_byte or #inserted_texts > 0 then finish_edit(piece.start_byte) end
			source_end_byte = piece.end_byte
		end
	end
	finish_edit(#text)
	return composed_edits
end

local CHANGED_MESSAGE = "it was changed after it was read"

-- Replaces the content of a file, if its hash is still expected_hash. Otherwise, or if something fails, the file keeps its content, and
-- this returns nil and an error message. hash_bytes: Returns different texts for different bytes.
function M.write_if_unchanged(files, hash_bytes, path, expected_hash, new_bytes)
	--: is(files, file_system.FileSystem); is(hash_bytes, Function({ String }, { String })); is(path, String); is(expected_hash, String); is(new_bytes, String)
	--: returns(Optional(Boolean), Optional(String))
	-- A symbolic link stays a link.
	local real_path, error_message = files.realpath(path)
	if not real_path then return nil, error_message or "it isn't there" end
	local current_bytes, read_error = files.read_file(real_path)
	if not current_bytes then return nil, read_error or "it can't be read" end
	if hash_bytes(current_bytes) ~= expected_hash then return nil, CHANGED_MESSAGE end
	if current_bytes == new_bytes then return true, nil end
	local status, status_error = files.status(real_path)
	if not status then return nil, status_error or "it can't be looked at" end
	-- With this ending, nothing that looks for source files finds the temporary file.
	local temporary_path = real_path .. ".new"
	if not files.is_path_free(temporary_path) then return nil, temporary_path .. " is there already, perhaps from a computer that stopped" end
	local is_written, write_error = files.replace_file(temporary_path, new_bytes)
	if is_written then is_written, write_error = files.set_permissions(temporary_path, status.permission_bits) end
	if not is_written then
		files.remove_file_or_link(temporary_path)
		return nil, write_error or "it can't be written"
	end
	if files.exchange_names(temporary_path, real_path) then
		-- The temporary path has the replaced content now, so a change that somebody made in the meantime isn't lost.
		local replaced_bytes = files.read_file(temporary_path)
		if replaced_bytes and hash_bytes(replaced_bytes) == expected_hash then
			files.remove_file_or_link(temporary_path)
			return true, nil
		end
		if files.exchange_names(temporary_path, real_path) then
			files.remove_file_or_link(temporary_path)
			return nil, CHANGED_MESSAGE
		end
		return nil, CHANGED_MESSAGE .. ", and what it had then is in " .. temporary_path
	end
	-- Where two names can't be exchanged, a change between this check and the rename would be lost.
	local latest_bytes = files.read_file(real_path)
	if not latest_bytes or hash_bytes(latest_bytes) ~= expected_hash then
		files.remove_file_or_link(temporary_path)
		return nil, CHANGED_MESSAGE
	end
	local is_renamed, rename_error = files.rename_and_replace(temporary_path, real_path)
	if not is_renamed then
		files.remove_file_or_link(temporary_path)
		return nil, rename_error or "it can't be replaced"
	end
	return true, nil
end

return M
