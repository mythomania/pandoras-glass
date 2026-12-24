-- What the commands share: reading a source, and showing where in it something is.
local source_file = {}

function source_file.read(path)
	local file = assert(io.open(path, "rb"))
	local source = file:read("*a")
	file:close()
	return source
end

-- The line and column of a byte, both counted from 1, with the line ends of LuaJIT.
function source_file.place(source, position)
	local line, start = 1, 1
	while true do
		local at = source:find("[\r\n]", start)
		if not at or at >= position then
			return line .. ":" .. position - start + 1
		end
		local pair = source:sub(at, at + 1)
		start = at + ((pair == "\r\n" or pair == "\n\r") and 2 or 1)
		line = line + 1
	end
end

return source_file
