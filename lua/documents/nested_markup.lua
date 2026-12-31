-- nesting.nested(text, marks, escape, how) -> the text with its marks, for formats that write a mark as something before and something after. Marks can overlap, and such formats can't, so one that
-- goes beyond another is ended and begun again. escape(part of the text). how(mark, under) -> what is before and after it, or nil if nothing is; and instead: what is written
-- instead of the text under it, or nil. under: that text
local documents = require("documents.document")
local nested_marks = require("documents.nested_marks")

--: local Mark = documents.Mark
--: Written = { opening = String, closing = String, instead = Optional(String) }

local M = {}

function M.nested(text, marks, escape, how)
	--: is(text, String); is(marks, List(Mark)); is(escape, Function({ String }, { String })); is(how, Function({ Mark, String }, { Optional(Written) }))
	--: returns(String)
	local order, sorted = {}, {}
	--: is(order, Map(Mark, Number)); is(sorted, List(Mark))
	for i, mark in ipairs(marks) do order[mark], sorted[i] = i, mark end
	table.sort(sorted, function(a, b)
		if a.from_byte ~= b.from_byte then return a.from_byte < b.from_byte end
		-- What is only at a place stands before what begins there.
		if (a.from_byte == a.to_byte) ~= (b.from_byte == b.to_byte) then return a.from_byte == a.to_byte end
		if a.to_byte ~= b.to_byte then return a.to_byte > b.to_byte end
		return (order[a] or 0) < (order[b] or 0)
	end)
	-- Without marks that nothing is written for, and those that begin in a text that is written another way.
	local written_marks, written_by_mark, replaced_until = {}, {}, 0
	--: is(written_marks, List(Mark)); is(written_by_mark, Map(Mark, Written))
	for _, mark in ipairs(sorted) do
		if mark.from_byte >= replaced_until then
			local written = how(mark, text:sub(mark.from_byte + 1, mark.to_byte))
			if written then
				written_marks[#written_marks + 1], written_by_mark[mark] = mark, written
				if written.instead then replaced_until = mark.to_byte end
			end
		end
	end
	local pieces = nested_marks.nest_marks(text, written_marks, function(mark)
		--: is(mark, Mark)
		local written = written_by_mark[mark]
		return written ~= nil and written.instead ~= nil
	end)
	return table.concat(nested_marks.convert_pieces(pieces, function(piece) return { escape(piece.piece_text) } end, function(piece, convert_inner_pieces)
		local written = written_by_mark[piece.piece_mark]
		if not written then return convert_inner_pieces() end
		return { written.opening .. (written.instead or table.concat((convert_inner_pieces()))) .. written.closing }
	end))
end

return M
