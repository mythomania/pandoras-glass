-- page.lua <directory> [handed=<file>:<type>] [one=<file.js>] [<file.lua>]...: writes what is in page/ into the directory, and as JavaScript the files, what
--   the JavaScript in page/ imports, and all that those require.
--   handed: the type of what a program hands to the page. Then handed.js in the directory has the stand-ins, and beside the directory, handed.lua is what
--   the program gives the line, and `stamp` tells which page belongs to it, as stamp.js does there.
--   one: a module of the page, which may lie in the directory already. All that it imports is put into it, so that a browser asks only for that.
-- page.lua to=<file>: writes the program of the app's web page (page/pdog/start.js with all its imports) to the file. Beside it, <file>.sources
--   says what that was made of (sources.lua): while every file that the build read and every directory that it listed is as it was, nothing is made
--   again, also not the mistakes that a build ended with, which are said again. The file is replaced in one step, so nobody reads half of it.
-- Relative paths go from the root of the repository, except the directory's.
local outside = ...
local new_sources = require("annotated_lua.sources")
local foreign = {}
for _, folder in ipairs(require("pdog.conventions").foreign) do foreign[folder] = true end
local files, root = outside.files, outside.root .. "/"
-- Loaded first, as nothing can be loaded once the cache is there.
local programs = { ["to_js.lua"] = outside.load(outside.directory .. "to_js.lua"), ["javascript/one.lua"] = outside.load(outside.directory .. "javascript/one.lua") }
-- What to_js.lua keeps is the same without these, so lua/annotated_lua/all.lua has it too.
local store, has_store = nil, false
local function cache()
	if not has_store then
		store, has_store = outside.cache({ ["page.lua"] = true, ["javascript/one.lua"] = true, ["sources.lua"] = true }, "to_js.lua"), true
	end
	return store
end

local function must(value, why)
	if not value then error(tostring(why), 0) end
	return value
end
local function hex(bytes) return (bytes:gsub(".", function(c) return ("%02x"):format(c:byte()) end)) end
-- Calls seen(path, kind) for all that is below, folders too, without following links; not for the foreign folders of repository.lua. list(directory): its entries, as files.list_directory gives them.
local function each(list, directory, below, seen)
	for _, entry in ipairs(list(directory .. below)) do
		if entry.name ~= ".git" then
			local path = below .. (below == "" and "" or "/") .. entry.name
			if not foreign[path] then
				seen(path, entry.file_type)
				if entry.file_type == "dir" then each(list, directory, path, seen) end
			end
		end
	end
end
-- What the programs said was wrong, and whether that follows from what they read alone.
local said, is_sure = {}, true
-- What a program of this directory puts out: texts and their keys by path; or nil if it says that it failed.
local function ran(program, arguments, input, read, fact)
	local texts, keys = {}, {}
	local own = setmetatable({ arguments = arguments, cache = cache, input = function() return input end, read = read, fact = fact, output = function(path, text, key)
		texts[path], keys[path] = text:sub(-1) == "\n" and text or text .. "\n", key
	end, may_differ = function() is_sure = false end, print_error = function(text)
		said[#said + 1] = text
		outside.print_error(text)
	end }, { __index = outside })
	if not programs[program](own) then return nil end
	return texts, keys
end

-- The files that a page can be made of, as to_js.lua takes them: each followed by a zero byte.
local function listed(tree)
	local paths = {}
	each(tree.list, root, "", function(path, kind)
		if kind ~= "dir" and (path:find("%.lua$") or path:find("^page/.*%.js$")) then paths[#paths + 1] = path end
	end)
	table.sort(paths)
	return table.concat(paths, "\0") .. "\0"
end
-- What the directory gets, and a key of each that has one, by path; or nil if there are mistakes, which are printed.
local function made(tree, list, arguments)
	local function read_source(path) return tree.read(root .. path) or error("cannot read " .. path, 0) end
	local texts, keys = ran("to_js.lua", { "--page", unpack(arguments) }, list, read_source, function(path, name, make) return tree.fact(root .. path, name, make) end)
	if not texts then return nil end
	for path in list:gmatch("[^%z]+") do
		local name = path:match("^page/(.*%.js)$")
		if name then texts[name], keys[name] = read_source(path), tree.hash(root .. path) end
	end
	return texts, keys
end
-- seen?: gets the paths that were asked for.
local function joined(all, one, directory, seen)
	return ran("javascript/one.lua", { ".", one }, "", function(path)
		path = path:sub(3)
		if seen then seen[#seen + 1] = path end
		-- Nothing else that lies there, such as the source map of an earlier run.
		return all[path] or directory and path == one and files.read_file(directory .. "/" .. path) or error("cannot read " .. path, 0)
	end)
end

local first = outside.arguments[1]
local to = first:match("^to=(.*)$")
if to then
	local ONE = "pdog/start.js"
	local kept_in = to .. ".sources"
	local earlier = files.read_file(kept_in)
	-- A change in the second in which it begins isn't known to be over, as clocks and files don't agree to the millisecond.
	local tree = new_sources(files, outside.sha256, math.floor(outside.unix_time()) - 1, earlier)
	local before = tree.notes
	-- Another repository or another checker makes another file.
	local OF = root .. "\n" .. outside.directory
	local function keep(notes)
		notes.of, notes.to = OF, tree.signature(to)
		local text = tree.kept(notes)
		if text ~= earlier then must(files.replace_file_without_sync(kept_in, text)) end
	end
	local is_whole = before.of == OF and before.to == tree.signature(to)
	local list
	if is_whole and not tree.is_listed_same() then
		list = listed(tree)
		is_whole = hex(outside.sha256(list)) == before.list
	end
	if is_whole and tree.is_read_same() then
		keep(before)
		if before.failed then outside.print_error(before.failed) end
		return not before.failed
	end

	list = list or listed(tree)
	local notes = { list = hex(outside.sha256(list)) }
	local texts, keys = made(tree, list, {})
	-- A key of what one.lua makes of these files: another one whenever one of them is another, or the program is. nil if one has no key.
	local parts = {}
	for _, path in ipairs(outside.program_files()) do parts[#parts + 1] = tree.hash(path) end
	local function key_of(paths)
		local all = { unpack(parts) }
		for _, path in ipairs(paths) do
			local key = keys[path] or not texts[path] and "-"
			if not key then return nil end
			all[#all + 1], all[#all + 2] = path, key
		end
		return hex(outside.sha256(table.concat(all, "\0")))
	end
	local is_made, asked_before = false, {}
	for path in (before.asked or ""):gmatch("[^\n]+") do asked_before[#asked_before + 1] = path end
	if texts and is_whole and before.join and key_of(asked_before) == before.join then
		-- It asked for these the last time, so it would again, and make the same of them.
		notes.join, notes.asked, is_made = before.join, before.asked, true
	elseif texts then
		local asked = {}
		local program = joined(texts, ONE, nil, asked)
		if program then
			must(files.replace_file_without_sync(to, program[ONE]))
			notes.join, notes.asked, is_made = key_of(asked), table.concat(asked, "\n"), true
		end
	end
	if not is_made then notes.failed = table.concat(said, "\n") end
	if is_made or is_sure then keep(notes) end
	return is_made
end

if first:sub(1, 1) ~= "/" then first = must(files.get_working_directory()) .. "/" .. first end
local arguments, one = {}, nil
for i = 2, #outside.arguments do
	local argument = outside.arguments[i]
	one = argument:match("^one=(.*)$") or one
	if not argument:find("^one=") then arguments[#arguments + 1] = argument end
end
local tree = new_sources(files, outside.sha256, 0, nil)
local all = made(tree, listed(tree), arguments)
if not all then return false end
local function write(path, text) must(files.replace_file_without_sync(first .. "/" .. path, text)) end
local handed = all["../handed.lua"]
all["../handed.lua"] = nil
for path, text in pairs(all) do write(path, text) end
if handed then
	local beside, parts, names = first:gsub("/+$", ""):match("^(.*/)[^/]*$"), { handed }, {}
	each(function(directory) return must(files.list_directory(directory)) end, first .. "/", "", function(path, kind)
		if kind ~= "dir" and path:find("%.js$") and path ~= "stamp.js" then names[#names + 1] = path end
	end)
	table.sort(names)
	for _, name in ipairs(names) do parts[#parts + 1] = must(files.read_file(first .. "/" .. name)) end
	local stamp = hex(outside.sha256(table.concat(parts))):sub(1, 32)
	must(files.replace_file_without_sync(beside .. "handed.lua", handed))
	must(files.replace_file_without_sync(beside .. "stamp", stamp .. "\n"))
	all["stamp.js"] = ('export default "%s";\n'):format(stamp)
	write("stamp.js", all["stamp.js"])
end
if one then
	local bundle = joined(all, one, first)
	if not bundle then return false end
	for path, text in pairs(bundle) do write(path, text) end
end
return true
