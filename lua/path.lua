-- Operations on paths as text, without access to the file system.

-- mtime: Time of the last change, in seconds since the epoch. mtime_nsec: The nanoseconds after that.
--: Stat = { size = Number, mtime = Number, mtime_nsec = Number }
-- file_type: "dir", "link" or "file" (anything else).
--: DirectoryEntry = { name = String, file_type = String }

local M = {}

function M.is_absolute(path)
	--: is(path, String)
	--: returns(Boolean)
	return path:sub(1, 1) == "/"
end

local function append_part(path, part)
	--: is(path, String)
	--: is(part, String)
	--: returns(String)
	if part == "" then return path end
	if path == "" or M.is_absolute(part) then return part end
	return path .. (path:sub(-1) == "/" and "" or "/") .. part
end

-- Joins two to four parts with "/". An absolute part discards the parts before it.
function M.join(first_part, second_part, third_part, fourth_part)
	--: is(first_part, String); is(second_part, String)
	--: is(third_part, Optional(String))
	--: is(fourth_part, Optional(String))
	--: returns(String)
	local joined_path = append_part(first_part, second_part)
	if third_part then joined_path = append_part(joined_path, third_part) end
	if fourth_part then joined_path = append_part(joined_path, fourth_part) end
	return joined_path
end

local function split_root_and_parts(path)
	--: is(path, String)
	local parts = {}
	for part in path:gmatch("[^/]+") do parts[#parts + 1] = part end
	return M.is_absolute(path) and "/" or "", parts
end

-- Resolves "." and ".." and collapses separators. Works on the text alone, so links are not followed.
function M.normalize(path)
	--: is(path, String)
	--: returns(String)
	local root, parts = split_root_and_parts(path)
	local normalized_parts = {}
	for _, part in ipairs(parts) do
		if part == ".." then
			if #normalized_parts > 0 and normalized_parts[#normalized_parts] ~= ".." then
				normalized_parts[#normalized_parts] = nil
			elseif root == "" then
				normalized_parts[#normalized_parts + 1] = ".."
			end
		elseif part ~= "." then
			normalized_parts[#normalized_parts + 1] = part
		end
	end
	local normalized_path = root .. table.concat(normalized_parts, "/")
	return normalized_path ~= "" and normalized_path or "."
end

function M.dirname(path)
	--: is(path, String)
	--: returns(String)
	local root, parts = split_root_and_parts(path)
	if #parts <= 1 then return root ~= "" and root or "." end
	parts[#parts] = nil
	return root .. table.concat(parts, "/")
end

return M
