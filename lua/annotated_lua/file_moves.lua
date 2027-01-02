-- Moves files in a repository in memory, and rewrites the texts that name them.
--
-- file_moves(repository, inside, paths) -> { plan_moves(text), update_source(path, source) }. repository: of pdog/conventions.lua. inside: outside.names. paths: all files of the repository, not only Lua files
--   plan_moves(text) -> new_path_by_path, error_messages. text: one move per line, `old_path new_path`; both end in "/" to move a folder with everything in it. "#" starts a comment.
--     A line for a file takes precedence over one for its folder. A Lua file can't become another module that exists, under any of repository.module_roots
--   update_source(path, source, new_path_by_path) -> source, count, unclear, pieces. path: the old one. count: of references that were rewritten. pieces: of form/rewrite.lua
--     Rewritten are: the argument of `require`; a path from the root, from `lua/` or from the folder of the file; a folder that was moved as a whole; and outside of
--     Lua code, so in strings, comments and documents, a module name with a "."; in strings of Lua also "folder/file", a path in lua/ without its ending
--     unclear: { from, text, reason }[]: what may name a file that was moved: a file name without its folder, and a module name in a comment whose first word is also a local of that file.
--       It's left as it is
local new_names_checker = require("annotated_lua.names")
local syntax = require("annotated_lua.syntax")
local children = syntax.children

local function folder_of(path) return path:match("^(.*/)[^/]*$") or "" end

return function(repository, inside, paths)
	local exists = {}
	for _, path in ipairs(paths) do exists[path] = true end

	local function roots_of(path)
		for _, root in ipairs(repository.module_roots) do
			if path:sub(1, #root[1]) == root[1] then return root end
		end
		return {}
	end

	local function plan_moves(text)
		local new_path_by_path, error_messages, folder_moves, line_number = {}, {}, {}, 0
		local function report(message) error_messages[#error_messages + 1] = "line " .. line_number .. ": " .. message end
		for line in (text .. "\n"):gmatch("(.-)\n") do
			line_number = line_number + 1
			line = line:gsub("#.*$", "")
			if line:find("%S") then
				local old_path, new_path = line:match("^%s*(%S+)%s+(%S+)%s*$")
				if not old_path or (old_path:sub(-1) == "/") ~= (new_path:sub(-1) == "/") then
					report("this isn't `old_path new_path`: " .. line)
				elseif old_path:sub(-1) == "/" then
					folder_moves[#folder_moves + 1] = { old_path = old_path, new_path = new_path, line_number = line_number }
				elseif not exists[old_path] then
					report("no such file: " .. old_path)
				elseif new_path_by_path[old_path] then
					report("this file is moved twice: " .. old_path)
				else
					new_path_by_path[old_path] = new_path
				end
			end
		end
		-- The innermost folder first, as it is the more specific one.
		table.sort(folder_moves, function(a, b) return #a.old_path == #b.old_path and a.old_path < b.old_path or #a.old_path > #b.old_path end)
		for _, move in ipairs(folder_moves) do
			local is_empty = true
			for _, path in ipairs(paths) do
				if path:sub(1, #move.old_path) == move.old_path then
					is_empty = false
					new_path_by_path[path] = new_path_by_path[path] or move.new_path .. path:sub(#move.old_path + 1)
				end
			end
			line_number = move.line_number
			if is_empty then report("no such folder: " .. move.old_path) end
		end
		-- Names that differ only in case are the same file on Windows and macOS.
		local old_path_by_result = {}
		for _, path in ipairs(paths) do
			local result = new_path_by_path[path] or path
			local other = old_path_by_result[result:lower()]
			if other then error_messages[#error_messages + 1] = other .. " and " .. path .. " would both be " .. result end
			old_path_by_result[result:lower()] = path
			if new_path_by_path[path] == path then new_path_by_path[path] = nil end
		end
		return new_path_by_path, error_messages
	end

	-- After plan_moves, for all update_source calls with the same moves
	local prepared_moves, new_exists, new_module_by_module, new_folder_by_folder, moved_file_names, find_names
	local function prepare(new_path_by_path)
		if prepared_moves == new_path_by_path then return end
		prepared_moves, new_exists, new_module_by_module, new_folder_by_folder, moved_file_names = new_path_by_path, {}, {}, {}, {}
		for _, path in ipairs(paths) do
			local new_path = new_path_by_path[path] or path
			new_exists[new_path] = true
			if new_path ~= path then moved_file_names[path:match("[^/]*$")] = true end
			local module, new_module = path:match("^lua/(.*)%.lua$"), new_path:match("^lua/(.*)%.lua$")
			if module and new_module and module ~= new_module and module:find("/", 1, true) then 				new_module_by_module[module:gsub("/", ".")], new_module_by_module[module] = new_module:gsub("/", "."), new_module
			end
			-- A folder is only moved as a whole if all of its files keep their paths in it.
			local folder = folder_of(path)
			while folder ~= "" do
				local rest = path:sub(#folder + 1)
				local new_folder = new_path:sub(-#rest) == rest and new_path:sub(1, -#rest - 1) or false
				if new_folder_by_folder[folder] == nil then new_folder_by_folder[folder] = new_folder
				elseif new_folder_by_folder[folder] ~= new_folder then new_folder_by_folder[folder] = false end
				folder = folder_of(folder:sub(1, -2))
			end
		end
		find_names = new_names_checker(repository, inside, paths)
	end

	-- The module name with which a file at `path` finds `target`, or nil. All with the paths after the moves
	local function module_name(path, target)
		local roots = roots_of(path)
		for index = 2, #roots do
			local directory = roots[index]
			if target:sub(1, #directory) == directory and target:sub(-4) == ".lua" then
				local name = target:sub(#directory + 1, -5)
				local is_first = true
				for before = 2, index - 1 do is_first = is_first and not new_exists[roots[before] .. name .. ".lua"] end
				if is_first then return (name:gsub("/", ".")) end
			end
		end
		return nil
	end

	local function update_source(path, source, new_path_by_path)
		prepare(new_path_by_path)
		local new_path = new_path_by_path[path] or path
		local edits, unclear = {}, {}
		-- Ranges of string literals, sorted, and of the arguments of `require`
		local strings, is_required, is_local, code_ranges = {}, {}, {}, {}
		local chunk = path:find("%.lua$") and syntax.parse(source)
		if chunk then
			for _, required in ipairs((find_names(path, chunk)).requires) do
				local argument = required.call.args[1]
				-- The argument of `dofile` is an expression that ends in a path, which is rewritten below like the paths in other strings.
				if argument.type == "String" then
					is_required[argument.from] = true
					local target = new_path_by_path[required.file] or required.file
					local name = module_name(new_path, target)
					if not name then
						unclear[#unclear + 1] = { from = argument.from, text = required.name, reason = "this file can't require " .. target }
					elseif name ~= required.name then
						edits[#edits + 1] = { from = argument.from + 1, to = argument.to - 1, text = name }
					end
				end
			end
			local waiting = { chunk }
			while waiting[1] do
				local node = table.remove(waiting)
				if node.type == "String" then strings[#strings + 1] = node end
				if node.type == "Id" then is_local[node.name] = true end
				if node.type == "Index" or node.type == "MethodCall" then code_ranges[node.from] = true end
				for _, field in ipairs(children[node.type]) do
					local child = node[field]
					if child and child.type then waiting[#waiting + 1] = child
					else
						for _, element in ipairs(child or {}) do waiting[#waiting + 1] = element end
					end
				end
			end
			table.sort(strings, function(a, b) return a.from < b.from end)
		end

		-- The text for a path that a source names, or nil if it stays
		local function new_text_of(text)
			if new_path_by_path[text] then return new_path_by_path[text] end
			if exists[text] then return nil end
			if text:sub(-1) == "/" then
				for _, base in ipairs({ "", "lua/" }) do
					local new_folder = new_folder_by_folder[base .. text]
					if new_folder and new_folder ~= base .. text then return new_folder:sub(1, #base) == base and new_folder:sub(#base + 1) or new_folder end
				end
				return nil
			end
			for _, base in ipairs({ folder_of(path), "lua/" }) do
				if exists[base .. text] then
					local target = new_path_by_path[base .. text] or base .. text
					local new_base = base == "lua/" and base or folder_of(new_path)
					local result = target:sub(1, #new_base) == new_base and target:sub(#new_base + 1) or target
					return result ~= text and result or nil
				end
			end
			return nil
		end

		local string_index = 1
		for from, text in source:gmatch("()([%w_][%w_%./%-]*)") do
			text = text:gsub("[%.%-]+$", "")
			while strings[string_index] and strings[string_index].to < from do string_index = string_index + 1 end
			local around = strings[string_index]
			local is_in_string = around ~= nil and around.from < from
			if not (is_in_string and is_required[around.from]) then
				local new_text, new_module = new_text_of(text), new_module_by_module[text]
				if new_text then
					edits[#edits + 1] = { from = from, to = from + #text - 1, text = new_text }
				elseif new_module and (is_in_string or not text:find("/", 1, true) and not code_ranges[from] and not is_local[text:match("^[^%.]*")]) then
					edits[#edits + 1] = { from = from, to = from + #text - 1, text = new_module }
				elseif new_module and not code_ranges[from] then
					unclear[#unclear + 1] = { from = from, text = text, reason = "this can be the module " .. new_module }
				elseif moved_file_names[text] and not exists[folder_of(path) .. text] then
					unclear[#unclear + 1] = { from = from, text = text, reason = "a file of this name is moved" }
				end
			end
		end
		table.sort(edits, function(a, b) return a.from < b.from end)
		local parts, position, pieces, length = {}, 1, {}, 0
		local function keep(to)
			if to >= position then pieces[#pieces + 1] = { old_from = position, old_to = to, new_from = length + 1 } end
			local text = source:sub(position, to)
			parts[#parts + 1], length = text, length + #text
		end
		for _, edit in ipairs(edits) do
			keep(edit.from - 1)
			parts[#parts + 1], length = edit.text, length + #edit.text
			position = edit.to + 1
		end
		keep(#source)
		return table.concat(parts), #edits, unclear, pieces
	end

	return { plan_moves = plan_moves, update_source = update_source }
end
