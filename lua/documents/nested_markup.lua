-- nesting.nested(text, marks, escape, how) -> the text with its marks, for formats that write a mark as something before and something after. Marks can overlap, and such formats can't, so one that
-- goes beyond another is ended and begun again. escape(part of the text). how(mark, under) -> what is before and after it, or nil if nothing is; and instead: what is written
-- instead of the text under it, or nil. under: that text
-- nesting.nest_any_marks(text, marks, get_span, escape, how): the same for marks of any kind. get_span(mark): where it is
local documents = require("documents.document")
local nested_marks = require("documents.nested_marks")

--: local Mark = documents.Mark
--: Written = { opening = String, closing = String, instead = Optional(String) }
--: WrittenMark = { from_byte = Number, to_byte = Number, written_markup = Written }
--: extends(WrittenMark, documents.Span)

local M = {}

function M.nest_any_marks(text, marks, get_span, escape, how)
	--: is(text, String); is(marks, List(K)); is(get_span, Function({ K }, { documents.Span })); is(escape, Function({ String }, { String })); is(how, Function({ K, String }, { Optional(Written) }))
	--: returns(String)
	if #marks == 0 then return (escape(text)) end
	local sorted = {}
	--: is(sorted, List(K))
	for _, mark in ipairs(marks) do sorted[#sorted + 1] = mark end
	if #sorted > 1 then table.sort(sorted, function(mark, other_mark)
		--: is(mark, K); is(other_mark, K)
		local a, b = get_span(mark), get_span(other_mark)
		if a.from_byte ~= b.from_byte then return a.from_byte < b.from_byte end
		-- What is only at a place stands before what begins there.
		if (a.from_byte == a.to_byte) ~= (b.from_byte == b.to_byte) then return a.from_byte == a.to_byte end
		return a.to_byte > b.to_byte
	end) end
	-- Without marks that nothing is written for, and those that begin in a text that is written another way.
	local written_marks, replaced_until = {}, 0
	--: is(written_marks, List(WrittenMark))
	for _, mark in ipairs(sorted) do
		local span = get_span(mark)
		if span.from_byte >= replaced_until then
			local written = how(mark, text:sub(span.from_byte + 1, span.to_byte))
			if written then
				written_marks[#written_marks + 1] = { from_byte = span.from_byte, to_byte = span.to_byte, written_markup = written }
				if written.instead then replaced_until = span.to_byte end
			end
		end
	end
	local pieces = nested_marks.nest_marks(text, written_marks, function(mark) return mark end, function(mark) return mark.written_markup.instead ~= nil end)
	return table.concat(nested_marks.convert_pieces(pieces, function(piece) return { (escape(piece.piece_text)) } end, function(piece, convert_inner_pieces)
		local written = piece.piece_mark.written_markup
		return { written.opening .. (written.instead or table.concat((convert_inner_pieces()))) .. written.closing }
	end))
end

local function get_span_of_mark(mark)
	--: is(mark, Mark)
	--: returns(documents.Span)
	return mark
end

function M.nested(text, marks, escape, how)
	--: is(text, String); is(marks, List(Mark)); is(escape, Function({ String }, { String })); is(how, Function({ Mark, String }, { Optional(Written) }))
	--: returns(String)
	return M.nest_any_marks(text, marks, get_span_of_mark, escape, how)
end

return M
