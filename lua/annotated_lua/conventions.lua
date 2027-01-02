-- Holds a codebase to conventions, which are data that it is handed: it has none itself. This repository's are in repository.lua.
--
-- check(conventions, declared, read) -> errors, lists
--   convention = { id, each, refuse, instead?, except? }
--     each: what it is about: a key of `declared`. "type" and "member" are held to by check_names.lua, "function", "undeclared_interface" and "loaded_implementation" by check.lua
--     refuse(one) -> whether it refuses this declaration (declared.lua says what is known of it); or another declaration, which is the other place of the mistake
--     instead: what to write, in words. Without it, the declaration has the whole message
--     except: the file with the declarations that it lets pass although it refuses them. One that it wouldn't refuse is an error there, so that list only gets shorter
--       unless somebody adds to it. A line is `file: name name`, and `file Type: name name` for members; "#" begins a comment. In a name, %20 is the byte 0x20
--   declared: { [each] = declaration[] }: of declared.lua, or of checker.lua's convention_declarations(). Conventions about anything else are left out. read(path) -> the text of a file
--   errors: of the form in source_file.lua. Two declarations that refuse each other are one error
--   lists: { [except] = the text of that file without what no longer belongs there }
local M = {}

local function place_of(one)
	return one.type and one.file .. " " .. one.type or one.file
end
M.place_of = place_of
function M.escape(name)
	return (name:gsub("[^%w_./]", function(byte) return ("%%%02X"):format(byte:byte()) end))
end

-- entries[place][name] = { from, to }, bytes of the text; the lines, each { text } or { place, names }; and what can't be read.
local function read_list(path, text, errors)
	local entries, lines = {}, {}
	local start = 1
	for line, ending in text:gmatch("([^\n]*)(\n?)") do
		local place, after = line:match("^([^#:][^:]*):()")
		if place then
			local one = { place = place, names = {} }
			lines[#lines + 1] = one
			entries[place] = entries[place] or {}
			for from, word, to in line:gmatch("()(%S+)()", after) do
				if from >= after then
					local name = word:gsub("%%(%x%x)", function(digits) return string.char(tonumber(digits, 16)) end)
					local entry = { from = start + from - 1, to = start + to - 2 }
					if entries[place][name] then
						errors[#errors + 1] = { file = path, from = entry.from, to = entry.to, message = "'" .. name .. "' is in this list twice" }
					else
						entries[place][name] = entry
						one.names[#one.names + 1] = name
					end
				end
			end
		elseif line:find("^#") then
			lines[#lines + 1] = { text = line }
		elseif line:find("%S") then
			errors[#errors + 1] = { file = path, from = start, to = start + #line - 1, message = "a line of this list is `file: names` or `file Type: names`" }
		end
		start = start + #line + #ending
	end
	return entries, lines
end

function M.check(conventions, declared, read)
	local errors, lists = {}, {}
	for _, convention in ipairs(conventions) do if declared[convention.each] then
		local path = convention.except
		local entries, lines = {}, {}
		if path then entries, lines = read_list(path, read(path), errors) end
		-- used[place][name]: whether a declaration needs the entry. told[one]: the other place of its error
		local used, told = {}, {}
		for _, one in ipairs(declared[convention.each]) do
			local other = convention.refuse(one)
			if other then
				local place = place_of(one)
				if entries[place] and entries[place][one.name] then
					used[place] = used[place] or {}
					used[place][one.name] = true
				elseif not (other ~= true and told[other] == one) then
					told[one] = other
					errors[#errors + 1] = { file = one.file, from = one.from, to = one.to, message = convention.instead and "'" .. one.name .. "' breaks our convention '" .. convention.id .. "': " .. convention.instead or one.message,
						places = other ~= true and { { file = other.file, from = other.from, to = other.to, text = one.count > 2 and ("also here, and in %d more places"):format(one.count - 2) or "also here" } } or nil }
				end
			end
		end
		local kept = {}
		for _, line in ipairs(lines) do
			local names = {}
			for _, name in ipairs(line.names or {}) do
				if used[line.place] and used[line.place][name] then
					names[#names + 1] = M.escape(name)
				else
					local entry = entries[line.place][name]
					errors[#errors + 1] = { file = path, from = entry.from, to = entry.to, message = "'" .. name .. "' no longer breaks '" .. convention.id .. "' in " .. line.place
						.. ": remove it from this list (" .. ((convention.each == "type" or convention.each == "member") and "check_names.lua" or "check.lua") .. " --shorten does)" }
				end
			end
			if line.text or names[1] then kept[#kept + 1] = line.text or line.place .. ": " .. table.concat(names, " ") end
		end
		if path then lists[path] = table.concat(kept, "\n") .. "\n" end
	end end
	return errors, lists
end

return M
