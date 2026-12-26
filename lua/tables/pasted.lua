-- Texts that spreadsheets give each other: a line for each row, tabs between the cells, and quotes around a cell that has one of these in it.
--
--   pasted.read(text) -> a list of rows, each a list of texts
--   pasted.quoted(text): as it's written there
local M = {}

function M.quoted(text)
	--: is(text, String)
	return text:find('[\t\r\n"]') and '"' .. text:gsub('"', '""') .. '"' or text
end
--: is_function(M.quoted, { String }, { String })

function M.read(text)
	--: is(text, String)
	local rows, row, at = {}, {}, 1
	--: is(rows, List(List(String))); is(row, List(String))
	while true do
		local value, stop = nil, at
		--: is(value, Optional(String))
		if text:sub(at, at) == '"' then
			local from, close = at + 1, text:find('"', at + 1, true)
			while close and text:sub(close + 1, close + 1) == '"' do close = text:find('"', close + 2, true) end
			-- Otherwise it's a text that only begins with one.
			if close and (close == #text or text:find("^[\t\r\n]", close + 1)) then value, stop = text:sub(from, close - 1):gsub('""', '"'), close + 1 end
		end
		if not value then
			stop = text:find("[\t\r\n]", at) or #text + 1
			value = text:sub(at, stop - 1)
		end
		row[#row + 1] = value
		local sign = text:sub(stop, stop)
		at = stop + 1
		if sign ~= "\t" then
			rows[#rows + 1], row = row, {}
			if sign == "\r" and text:sub(at, at) == "\n" then at = at + 1 end
			-- What ends with a line's end has no other row after it.
			if sign == "" or at > #text then return rows end
		end
	end
end
--: is_function(M.read, { String }, { List(List(String)) })

return M
