-- What a build lists and reads of the disk, and what a later run needs to know that none of it has changed: so that only what changed is read again,
-- and nothing is made again of what didn't.
--
-- sources(files, sha256, began, earlier) -> tree
--   files: files.get_file_system. began: in seconds since 1970, a time before this run asked anything of the disk. earlier?: what `kept` of an earlier run
--     gave, or any other text, which counts as none
--   tree.list(directory) -> { name, file_type }[], sorted by name: what is in it, as files.list_directory says. A link is not followed
--   tree.read(path) -> the bytes of a file, or nil if there is none. tree.hash(path) -> a text that stands for them, or "-" if there is none
--   tree.fact(path, name, make) -> make(bytes), a text: made anew only if the earlier run didn't make it of the same bytes. name: what tells
--     `make` from every other function, also from an earlier form of itself
--   tree.signature(path) -> a text that changes when the file is written or replaced, or "-" if there is none
--   tree.is_listed_same(), tree.is_read_same(): whether every directory that the earlier run listed has the same entries, and every file that it
--     read, hashed or made a fact of has the same bytes. False without an earlier run. To be asked before anything else
--   tree.notes: { [name] = text }: what the earlier run gave `kept`
--   tree.kept(notes) -> a text for the next run: all that this run asked for, and the notes
--
-- A file or directory is the same as before, without reading it, if the disk says the same of it as then: its size, when it and what is said
-- about it were last changed (which nobody can set), and its number. That alone isn't believed of one that changed just before the run
-- that asked: a change after it within the same tick of the clock would look the same. Such a one, and a link, is read and compared each time.
-- Another one whenever the form of the text changes, as an older text is read by this file.
local MARK = "what a build read, 1"

local function escaped(text) return (text:gsub("[\\\t\n]", { ["\\"] = "\\\\", ["\t"] = "\\t", ["\n"] = "\\n" })) end
local function unescaped(text) return text:find("\\", 1, true) and text:gsub("\\(.)", { ["\\"] = "\\", t = "\t", n = "\n" }) or text end

return function(files, sha256, began, earlier)
	-- By path, of the earlier run: { line, signature?, rest }, as they were written; and of this run. signature: nil if the disk wasn't believed.
	-- A directory of this run: { signature?, before?, entries? = a text }, a file: { signature?, before?, hash?, facts?, text? }. before: the
	-- one of the earlier run, if it has the same entries or bytes, and then `entries` and `hash` are only here if they were read to know that.
	-- facts: nil if they are all those of `before`.
	local old_directories, old_files, directories, read = {}, {}, {}, {}
	local tree = { notes = {} }
	local has_earlier = false
	if earlier and earlier:sub(1, #MARK + 1) == MARK .. "\n" then
		has_earlier = true
		for line in earlier:sub(#MARK + 2):gmatch("[^\n]+") do
			local kind, path, signature, rest = line:match("^(%a+)\t([^\t]*)\t([^\t]*)\t?(.*)$")
			if kind == "note" then
				tree.notes[unescaped(path)] = unescaped(signature)
			elseif kind == "directory" or kind == "file" then
				(kind == "file" and old_files or old_directories)[unescaped(path)] = { line = line, signature = signature ~= "-" and signature or nil, rest = rest }
			end
		end
	end
	-- Of a file of the earlier run: its hash, and its facts by name.
	local function opened(before)
		if not before.facts then
			local fields = {}
			for field in (before.rest .. "\t"):gmatch("([^\t]*)\t") do fields[#fields + 1] = unescaped(field) end
			before.hash, before.facts = fields[1], {}
			for at = 2, #fields, 2 do before.facts[fields[at]] = fields[at + 1] end
		end
		return before
	end

	-- What the disk says of it, and whether that is enough to know that it is as it was.
	local function signature_of(path)
		local status = files.status(path)
		if not status then return "-", false end
		local text = ("%s %.0f %.0f %.0f %.0f %.0f %.0f"):format(status.file_type, status.size or 0, status.mtime or 0, status.mtime_nsec or 0, status.ctime or 0,
			status.ctime_nsec or 0, status.inode_number or 0)
		return text, status.file_type ~= "link" and (status.mtime or 0) < began and (status.ctime or 0) < began
	end
	function tree.signature(path) return (signature_of(path)) end

	local function listed(directory)
		local one = directories[directory]
		if one then return one end
		local before = old_directories[directory]
		local signature, is_enough = signature_of(directory)
		if before and is_enough and before.signature == signature then
			one = { signature = signature, before = before }
		else
			local names = {}
			for _, entry in ipairs(files.list_directory(directory) or {}) do names[#names + 1] = entry.name .. "/" .. entry.file_type:sub(1, 1) end
			table.sort(names)
			one = { signature = is_enough and signature or nil, entries = table.concat(names, "/") }
			one.before = before and unescaped(before.rest) == one.entries and before or nil
		end
		directories[directory] = one
		return one
	end
	function tree.list(directory)
		local one, entries = listed(directory), {}
		for name, kind in ((one.entries or unescaped(one.before.rest)) .. "/"):gmatch("([^/]+)/(.)/") do
			entries[#entries + 1] = { name = name, file_type = kind == "d" and "dir" or kind == "f" and "file" or kind == "l" and "link" or "other" }
		end
		return entries
	end

	local function found(path)
		local one = read[path]
		if one then return one end
		local before = old_files[path]
		local signature, is_enough = signature_of(path)
		if before and is_enough and before.signature == signature then
			one = { signature = signature, before = before, facts = {} }
		else
			local text = signature ~= "-" and files.read_file(path) or nil
			local hash = text and sha256(text):gsub(".", function(c) return ("%02x"):format(c:byte()) end) or "-"
			one = { signature = is_enough and signature or nil, hash = hash, facts = {}, text = text, before = before and opened(before).hash == hash and before or nil }
		end
		read[path] = one
		return one
	end
	function tree.read(path)
		local one = found(path)
		if not one.text and tree.hash(path) ~= "-" then one.text = files.read_file(path) end
		return one.text
	end
	function tree.hash(path)
		local one = found(path)
		return one.hash or opened(one.before).hash
	end
	function tree.fact(path, name, make)
		local one = found(path)
		local facts = one.facts or opened(one.before).facts
		if not facts[name] then
			facts[name] = one.before and opened(one.before).facts[name] or make(tree.read(path) or error("cannot read " .. path, 0))
		end
		return facts[name]
	end

	-- What these two looked at only counts as asked for by this run if all of it is the same: else this run may ask for less.
	function tree.is_listed_same()
		for directory, before in pairs(old_directories) do
			if listed(directory).before ~= before then
				directories = {}
				return false
			end
		end
		return has_earlier
	end
	function tree.is_read_same()
		for path, before in pairs(old_files) do
			if found(path).before ~= before then
				read = {}
				return false
			end
		end
		-- Then this run makes nothing, and the next one finds what the earlier one made.
		for path in pairs(old_files) do read[path].facts = nil end
		return has_earlier
	end

	function tree.kept(notes)
		local lines = { MARK }
		local function add(...)
			local fields = { ... }
			for index, field in ipairs(fields) do fields[index] = escaped(field) end
			lines[#lines + 1] = table.concat(fields, "\t")
		end
		local function sorted(map)
			local list = {}
			for key in pairs(map) do list[#list + 1] = key end
			table.sort(list)
			return list
		end
		for _, name in ipairs(sorted(notes)) do add("note", name, notes[name]) end
		for _, path in ipairs(sorted(directories)) do
			local one = directories[path]
			if one.before and one.before.signature == one.signature then
				lines[#lines + 1] = one.before.line
			else
				add("directory", path, one.signature or "-", one.entries or unescaped(one.before.rest))
			end
		end
		for _, path in ipairs(sorted(read)) do
			local one = read[path]
			if one.before and one.before.signature == one.signature and not one.facts then
				lines[#lines + 1] = one.before.line
			else
				local facts = one.facts or opened(one.before).facts
				local fields = { "file", path, one.signature or "-", tree.hash(path) }
				for _, name in ipairs(sorted(facts)) do
					fields[#fields + 1], fields[#fields + 2] = name, facts[name]
				end
				add(unpack(fields))
			end
		end
		return table.concat(lines, "\n") .. "\n"
	end

	return tree
end
