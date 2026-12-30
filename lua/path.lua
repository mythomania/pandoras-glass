-- Paths as text; nothing here looks at the file system.

-- What programs that are handed files tell of them.
--
-- Bytes; the time of the last change in seconds since the epoch, and the
-- nanoseconds after that.
--: Stat = { size = Number, mtime = Number, mtime_ns = Number }
-- One of those in a directory. kind: "dir", "link" or "file" (anything else).
--: Entry = { name = String, file_type = String }

local M = {}

function M.is_abs(p)
	--: is(p, String)
	--: returns(Boolean)
	return p:sub(1, 1) == "/"
end

local function add(p, part)
	--: is(p, String)
	--: is(part, String)
	--: returns(String)
	if part == "" then return p end
	if p == "" or M.is_abs(part) then return part end
	return p .. (p:sub(-1) == "/" and "" or "/") .. part
end

-- Two to four parts joined with "/"; an absolute part starts over.
function M.join(a, b, c, d)
	--: is(c, Optional(String))
	--: is(d, Optional(String))
	--: returns(String)
	local out = add(a, b)
	if c then out = add(out, c) end
	if d then out = add(out, d) end
	return out
end

local function split(p)
	--: is(p, String)
	local parts = {}
	for part in p:gmatch("[^/]+") do parts[#parts + 1] = part end
	return M.is_abs(p) and "/" or "", parts
end

-- p with "." and ".." resolved as text, and separators collapsed.
function M.normalize(p)
	local root, parts = split(p)
	local out = {}
	for _, part in ipairs(parts) do
		if part == ".." then
			if #out > 0 and out[#out] ~= ".." then
				out[#out] = nil
			elseif root == "" then
				out[#out + 1] = ".."
			end
		elseif part ~= "." then
			out[#out + 1] = part
		end
	end
	local s = root .. table.concat(out, "/")
	return s ~= "" and s or "."
end

function M.dirname(p)
	local root, parts = split(p)
	if #parts <= 1 then return root ~= "" and root or "." end
	parts[#parts] = nil
	return root .. table.concat(parts, "/")
end

return M
