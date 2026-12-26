-- tar.read(bytes) -> what is in a tar archive (POSIX ustar, with the long names of pax and GNU), or nil and why not: a list of { path, is, content,
--   can_run }. is: "file", "link", with where it leads as its content, or "other". Folders aren't told.
local M = {}

--: Entry = { path = String, is = OneOf("file", "link", "other"), content = String, can_run = Boolean }

local BLOCK = 512

local function text(block, from, length)
	--: is(block, String)
	return block:sub(from + 1, from + length):match("^[^%z]*") or ""
end
--: is_function(text, { String, Number, Number }, { String })

function M.read(bytes)
	--: is(bytes, String)
	local all, at, long, long_link = {}, 1, nil, nil
	--: is(all, List(Entry)); is(long, Optional(String)); is(long_link, Optional(String))
	while at + BLOCK - 1 <= #bytes do
		local block = bytes:sub(at, at + BLOCK - 1)
		if not block:find("[^%z]") then return all, nil end
		local size, kind = tonumber(text(block, 124, 12):match("^%s*([0-7]+)") or "0", 8) or 0, block:sub(157, 157)
		-- A larger one is written in another way, which starts with this bit.
		if (block:byte(125) or 0) >= 128 then return nil, "a file in it is too large" end
		if at + BLOCK + size - 1 > #bytes then return nil, "it ends too early" end
		local content = bytes:sub(at + BLOCK, at + BLOCK + size - 1)
		at = at + BLOCK + math.ceil(size / BLOCK) * BLOCK
		if kind == "L" then long = content:match("^[^%z]*")
		elseif kind == "K" then long_link = content:match("^[^%z]*")
		elseif kind == "x" then
			local from = 1
			while from <= #content do
				local length, start = content:match("^(%d+) ()", from)
				local count = tonumber(length or "") or 0
				if count == 0 or not start then return nil, "it can't be read" end
				local name, value = content:sub(start, from + count - 2):match("^([^=]*)=(.*)$")
				if name == "path" then long = value elseif name == "linkpath" then long_link = value end
				from = from + count
			end
		elseif kind ~= "g" then
			local prefix, name = block:sub(258, 262) == "ustar" and block:sub(263, 263) ~= " " and text(block, 345, 155) or "", text(block, 0, 100)
			local path = (long or (prefix ~= "" and prefix .. "/" or "") .. name):gsub("^%./", ""):gsub("/+$", "")
			local is_file = kind == "0" or kind == "\0"
			if kind ~= "5" then
				local mode = tonumber(text(block, 100, 8):match("[0-7]+") or "0", 8) or 0
				all[#all + 1] = { path = path, is = is_file and "file" or kind == "2" and "link" or "other", content = kind == "2" and (long_link or text(block, 157, 100)) or content, can_run = mode % 128 >= 64 }
			end
			long, long_link = nil, nil
		end
	end
	return nil, "it ends too early"
end
--: is_function(M.read, { String }, { Optional(List(Entry)), Optional(String) })

return M
