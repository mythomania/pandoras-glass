-- Files for other programs: what they are handed by name, as file managers want it, has to be somewhere under that name.
--
--   passing({ files, unix_time, directory }) -> { put, tidy }; files: files.on_disk's Files; directory: one that nothing else uses
--   put(name, bytes) -> the path of a file with these bytes whose name is that, as far as a file can have it; or nil and why
--   tidy(): takes away what is older than a day. Nobody says when they are done with a file, and a clipboard can hold a path for long
local on_disk = require("files.on_disk")
local path = require("path")

-- Each file has a directory of its own, as names can be the same. These are used again, so there are never more.
local PLACES, OLD = 64, 86400

--: Options = { files = on_disk.Files, unix_time = Function({}, { Number }), directory = String }

local M = {}

-- Without what a name can't have or what would lead elsewhere. ext4 and others allow 255 bytes.
function M.name_for(name)
	--: is(name, String)
	local out = name:gsub("[/%c]", " "):gsub("^[%s.]+", ""):gsub("%s+$", "")
	if #out > 200 then
		local ending = out:match("%.%w+$") or ""
		out = out:sub(1, 200 - #ending):gsub("[\128-\191]*$", ""):gsub("[\192-\255]$", "") .. ending
	end
	return out ~= "" and out or "Untitled"
end
--: is_function(M.name_for, { String }, { String })

function M.new(o)
	--: is(o, Options)
	local files, last = o.files, 0
	local function at(place)
		--: is(place, Number)
		return path.join(o.directory, ("%02d"):format(place))
	end
	-- How old the newest file there is (s); math.huge if there is none.
	local function age_of(place)
		--: is(place, Number)
		local age = math.huge
		for _, entry in ipairs(files.list(at(place)) or {}) do
			local stat = files.stat(path.join(at(place), entry.name))
			if stat then age = math.min(age, o.unix_time() - stat.mtime) end
		end
		return age
	end
	--: is_function(age_of, { Number }, { Number })
	local function empty(place)
		--: is(place, Number)
		for _, entry in ipairs(files.list(at(place)) or {}) do files.remove(path.join(at(place), entry.name)) end
	end
	return { put = function(name, bytes)
			--: is(name, String)
			--: is(bytes, String)
			-- An empty one, or that of the oldest file.
			local place, oldest = last % PLACES + 1, -1
			for i = 1, PLACES do
				local one = (last + i - 1) % PLACES + 1
				local age = age_of(one)
				if age > oldest then place, oldest = one, age end
				if age == math.huge then break end
			end
			last = place
			empty(place)
			local file = path.join(at(place), M.name_for(name))
			local ok, why = files.replace_file(file, bytes)
			if not ok then return nil, why end
			return file
		end, tidy = function()
			for place = 1, PLACES do if age_of(place) > OLD then empty(place) end end
		end }
end

return M
