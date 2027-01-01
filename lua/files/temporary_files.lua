-- Temporary files for other programs that need content as a named file, such as file managers.
--
--   passing({ files, now_unix_seconds, directory }) -> { put, tidy }; files: files.file_system's Files; directory: used by nothing else
--   put(name, bytes) -> the path of a file with these bytes and this name, as far as the name is possible; or nil and why
--   tidy(): removes files older than a day. Programs don't report when they are done, and a clipboard can keep a path for a long time
local on_disk = require("files.file_system")
local path = require("path")

-- Each file has its own directory, because names can be equal. The directories are reused, so their number is limited.
local PLACES, OLD = 64, 86400

--: Options = { files = on_disk.FileSystem, now_unix_seconds = Function({}, { Number }), directory = String }

local M = {}

-- Removes characters that names can't have, and anything that would lead to another directory. ext4 and others allow 255 bytes.
function M.sanitize_file_name(name)
	--: is(name, String)
	--: returns(String)
	local out = name:gsub("[/%c]", " "):gsub("^[%s.]+", ""):gsub("%s+$", "")
	if #out > 200 then
		local ending = out:match("%.%w+$") or ""
		out = out:sub(1, 200 - #ending):gsub("[\128-\191]*$", ""):gsub("[\192-\255]$", "") .. ending
	end
	return out ~= "" and out or "Untitled"
end

function M.new(o)
	--: is(o, Options)
	local files, last = o.files, 0
	local function at(place)
		--: is(place, Number)
		--: returns(String)
		return path.join(o.directory, ("%02d"):format(place))
	end
	-- The age of the newest file there in seconds; math.huge if it's empty.
	local function age_of(place)
		--: is(place, Number)
		--: returns(Number)
		local age = math.huge
		for _, entry in ipairs(files.list_directory(at(place)) or {}) do
			local stat = files.stat(path.join(at(place), entry.name))
			if stat then age = math.min(age, o.now_unix_seconds() - stat.mtime) end
		end
		return age
	end
	local function empty(place)
		--: is(place, Number)
		--: returns()
		for _, entry in ipairs(files.list_directory(at(place)) or {}) do files.remove_file_or_link(path.join(at(place), entry.name)) end
	end
	return { put = function(name, bytes)
			--: is(name, String)
			--: is(bytes, String)
			-- An empty directory, or the one with the oldest file.
			local place, oldest = last % PLACES + 1, -1
			for i = 1, PLACES do
				local one = (last + i - 1) % PLACES + 1
				local age = age_of(one)
				if age > oldest then place, oldest = one, age end
				if age == math.huge then break end
			end
			last = place
			empty(place)
			local file = path.join(at(place), M.sanitize_file_name(name))
			local ok, why = files.replace_file_without_sync(file, bytes)
			if not ok then return nil, why end
			return file
		end, tidy = function()
			for place = 1, PLACES do if age_of(place) > OLD then empty(place) end end
		end }
end

return M
