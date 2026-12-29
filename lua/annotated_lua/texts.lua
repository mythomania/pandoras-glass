-- The Lua files of a folder as somebody writes in them: the texts that are open count, and for all others what is in the folder.
--
-- texts({ read, list, sha256, repository, inside }) -> texts. read(path) -> the bytes of a file in the folder, or nil. list() -> the paths of its Lua files.
--     repository, inside: as names.lua wants them
--   texts.open(path, content), texts.close(path): from now on, or no longer, its text is this one. texts.was_changed(paths): others changed, added or removed
--     these files in the folder, or any if it is nil. Nothing is read again before that
--   texts.moment(): a number that is another one after each of these that changed anything. What follows was true at the moment when it was asked for
--   texts.read(path) -> its text and the SHA-256 of that, or nil if there is none. texts.paths() -> all paths, sorted. The same list as long as none is added or removed
--   texts.is_saved(): whether every open text is what is in the folder
--   texts.find_names(path, chunk), texts.resolve(path, name): of names.lua, for these files
--   texts.requires(path) -> { [path] = true }: what the file requires, and perhaps more, as a comment can say so, too
--   texts.state_of(path, text, hash) -> a text that is another one if what is known of this file with this text can be: it is of the text and of all that the
--     file then requires, directly or not
--   texts.reach(path) -> { state, files = { [path] = true }, is_circle }: files: the file and all that it requires, directly or not. state: a text that is
--     another one if any of them has another text or a `require` in them finds another file. is_circle: whether one of them requires itself, directly or not
local new_names = require("annotated_lua.names")
local syntax = require("annotated_lua.syntax")

return function(options)
	local read_file, sha256 = options.read, options.sha256
	local moment = 0
	-- opened[path] = { text, hash }; saved[path] = { text, hash } or false: what was read of the folder
	local opened, saved = {}, {}
	-- listed: what list() gave. paths: with those that are open and not there
	local listed, paths, find_names, resolve
	-- modules[hash] = the names in a `require`, of a source
	local modules = {}
	local texts = {}

	local function hashed(text)
		return { text, sha256(text) }
	end
	local function read_saved(path)
		if saved[path] == nil then
			local text = read_file(path)
			saved[path] = text and hashed(text) or false
		end
		return saved[path]
	end
	local reaches = {}
	local function step()
		moment, reaches = moment + 1, {}
	end
	-- listed or opened changed
	local function join_paths()
		local is_there, all = {}, {}
		for _, path in ipairs(listed) do
			is_there[path], all[#all + 1] = true, path
		end
		for path in pairs(opened) do
			all[#all + 1] = not is_there[path] and path or nil
		end
		table.sort(all)
		local is_same = paths and #paths == #all
		for index, path in ipairs(is_same and all or {}) do
			is_same = is_same and paths[index] == path
		end
		if not is_same then
			paths = all
			find_names, resolve = new_names(options.repository, options.inside, paths)
		end
	end
	listed = options.list()
	join_paths()

	function texts.moment()
		return moment
	end
	function texts.open(path, content)
		local before = opened[path]
		if before and before[1] == content then
			return
		end
		opened[path] = hashed(content)
		if not before then
			join_paths()
		end
		step()
	end
	function texts.close(path)
		if opened[path] then
			opened[path] = nil
			join_paths()
			step()
		end
	end
	function texts.was_changed(changed)
		local before, is_other = paths, false
		for path, one in pairs(saved) do
			local is_changed = not changed
			for _, name in ipairs(changed or {}) do
				-- Also what is in a folder that was moved or removed.
				is_changed = is_changed or path == name or path:sub(1, #name + 1) == name .. "/"
			end
			if is_changed then
				local text = read_file(path)
				-- An existing field can be set while pairs goes on.
				saved[path] = text and hashed(text) or false
				is_other = is_other or (saved[path] and saved[path][2]) ~= (one and one[2])
			end
		end
		listed = options.list()
		join_paths()
		if is_other or paths ~= before then
			step()
		end
	end
	function texts.read(path)
		local found = opened[path] or read_saved(path)
		if found then
			return found[1], found[2]
		end
	end
	function texts.paths()
		return paths
	end
	function texts.is_saved()
		for path, one in pairs(opened) do
			local there = read_saved(path)
			if not there or there[2] ~= one[2] then
				return false
			end
		end
		return true
	end
	function texts.find_names(...)
		return find_names(...)
	end
	function texts.resolve(...)
		return resolve(...)
	end

	-- All that a source requires, also in annotations, and perhaps more, such as what a comment names.
	local function modules_of(path, text, hash)
		if modules[hash] then
			return modules[hash]
		end
		local list, count, is_plain = {}, 0, true
		for at in text:gmatch("()%f[%w_]require%f[^%w_]") do
			local name = text:match("^require%s*%(?%s*\"([^\"\n]*)\"", at) or text:match("^require%s*%(?%s*'([^'\n]*)'", at)
			count = count + 1
			is_plain = is_plain and name and not name:find("\\", 1, true)
			list[#list + 1] = name
		end
		if not is_plain then
			-- Written in another way, or the word means something else: the names say it.
			local chunk = syntax.parse(text)
			for _, one in ipairs(chunk and find_names(path, chunk).requires or {}) do
				list[#list + 1] = one.name
			end
		end
		modules[hash] = list
		return list
	end

	function texts.requires(path)
		local text, hash = texts.read(path)
		local found = {}
		for _, name in ipairs(text and modules_of(path, text, hash) or {}) do
			local other = resolve(path, name)
			if other then
				found[other] = true
			end
		end
		return found
	end

	function texts.state_of(path, text, hash)
		local parts = { hash }
		for _, name in ipairs(modules_of(path, text, hash)) do
			local other = resolve(path, name)
			parts[#parts + 1] = other and other .. "\0" .. texts.reach(other).state or "?" .. name
		end
		return table.concat(parts, "\n")
	end

	function texts.reach(path)
		local found = reaches[path]
		if found then
			return found
		end
		found = { files = { [path] = true }, is_circle = false }
		local list, edges = { path }, {}
		local at = 0
		while at < #list do
			at = at + 1
			local own = list[at]
			local text, hash = texts.read(own)
			local parts, others = { own, hash or "none" }, {}
			for _, name in ipairs(text and modules_of(own, text, hash) or {}) do
				local other = resolve(own, name)
				parts[#parts + 1] = other or "?" .. name
				if other then
					others[#others + 1] = other
					if not found.files[other] then
						found.files[other], list[#list + 1] = true, other
					end
				end
			end
			edges[own], list[own] = others, table.concat(parts, "\0")
		end
		local parts = {}
		for index = 1, #list do
			parts[index] = list[list[index]]
		end
		-- The file itself first, as two that require each other reach the same.
		local own = table.remove(parts, 1)
		table.sort(parts)
		found.state = sha256(own .. "\n" .. table.concat(parts, "\n"))
		-- Takes away what requires nothing that is left, until only circles and what leads to them are.
		local left, needed_by, free = {}, {}, {}
		for index = 1, #list do
			local one = list[index]
			left[one] = #edges[one]
			for _, other in ipairs(edges[one]) do
				needed_by[other] = needed_by[other] or {}
				table.insert(needed_by[other], one)
			end
			free[#free + 1] = left[one] == 0 and one or nil
		end
		local count = 0
		while #free > 0 do
			count = count + 1
			for _, one in ipairs(needed_by[table.remove(free)] or {}) do
				left[one] = left[one] - 1
				free[#free + 1] = left[one] == 0 and one or nil
			end
		end
		found.is_circle = count < #list
		reaches[path] = found
		return found
	end

	return texts
end
