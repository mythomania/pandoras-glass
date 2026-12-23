-- Paths as text; nothing here looks at the file system.
local M = {}

function M.is_abs(p)
	return p:sub(1, 1) == "/"
end

-- The parts joined with "/"; an absolute part starts over.
function M.join(...)
	local out = ""
	for i = 1, select("#", ...) do
		local part = select(i, ...)
		if part and part ~= "" then
			if out == "" or M.is_abs(part) then
				out = part
			elseif out:sub(-1) == "/" then
				out = out .. part
			else
				out = out .. "/" .. part
			end
		end
	end
	return out
end

local function split(p)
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
