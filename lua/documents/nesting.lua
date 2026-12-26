-- nesting.nested(text, marks, escape, how) -> the text with its marks, for formats that write a mark as something before and something after. Marks can overlap, and such formats can't, so one that
-- goes beyond another is ended and begun again. escape(part of the text). how(mark, under) -> what is before and after it, or nil if nothing is; and instead: what is written
-- instead of the text under it, or nil. under: that text
local documents = require("documents.document")

--: local Mark = documents.Mark
--: Written = { opening = String, closing = String, instead = Optional(String) }

local M = {}

function M.nested(text, marks, escape, how)
	--: is(text, String); is(marks, List(Mark)); is(escape, Function({ String }, { String })); is(how, Function({ Mark, String }, { Optional(Written) }))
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
	local out, open, written, at = {}, {}, {}, 0
	--: is(out, List(String)); is(open, List(Mark)); is(written, Map(Mark, Written))
	-- Ends what ends before or at this byte.
	local function close(to)
		--: is(to, Number)
		while true do
			local next_at = nil
			--: is(next_at, Optional(Number))
			for _, one in ipairs(open) do if one.to_byte <= to and (not next_at or one.to_byte < next_at) then next_at = one.to_byte end end
			if not next_at then return end
			if next_at > at then out[#out + 1] = escape(text:sub(at + 1, next_at)) end
			at = math.max(at, next_at)
			local again = {}
			--: is(again, List(Mark))
			local first = #open + 1
			for i, one in ipairs(open) do if one.to_byte <= next_at then first = i break end end
			for _ = first, #open do
				local one = table.remove(open)
				if one then
					local own = written[one]
					if own then out[#out + 1] = own.closing end
					if one.to_byte > next_at then table.insert(again, 1, one) end
				end
			end
			for _, one in ipairs(again) do
				local own = written[one]
				if own then out[#out + 1] = own.opening end
				open[#open + 1] = one
			end
		end
	end
	for _, mark in ipairs(sorted) do
		-- What is in something that is written another way is in that already.
		if mark.from_byte >= at then
			close(mark.from_byte)
			local own = how(mark, text:sub(mark.from_byte + 1, mark.to_byte))
			if own then
				if mark.from_byte > at then out[#out + 1] = escape(text:sub(at + 1, mark.from_byte)) end
				at = mark.from_byte
				if own.instead or mark.from_byte == mark.to_byte then
					out[#out + 1] = own.opening .. (own.instead or "") .. own.closing
					at = mark.to_byte
				else
					written[mark] = own
					out[#out + 1] = own.opening
					open[#open + 1] = mark
				end
			end
		end
	end
	close(#text)
	if at < #text then out[#out + 1] = escape(text:sub(at + 1)) end
	return table.concat(out)
end
--: is_function(M.nested, { String, List(Mark), Function({ String }, { String }), Function({ Mark, String }, { Optional(Written) }) }, { String })

return M
