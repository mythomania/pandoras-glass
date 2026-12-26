-- page.lua <directory> [handed=<file>:<type>] [one=<file.js>] [<file.lua>]...: writes what is in page/ into the directory, and as JavaScript the files, what
--   the JavaScript in page/ imports, and all that those require.
--   handed: the type of what a program hands to the page. Then handed.js in the directory has the stand-ins, and beside the directory, handed.lua is what
--   the program gives the line, and `stamp` tells which page belongs to it, as stamp.js does there.
--   one: a module of the page, which may lie in the directory already. All that it imports is put into it, so that a browser asks only for that.
-- page.lua to=<file>: writes the program of the app's web page (page/everything/start.js with all its imports) to the file, unless it's there and newer
--   than all sources. It's replaced in one step, so nobody reads half of it.
-- Besides what start.lua hands to all, it uses: files (files.on_disk) and root: the repository, from which relative paths go, except the directory, which is
-- absolute. unix_time(): in seconds.
local outside = ...
local files, root = outside.files, outside.root .. "/"
-- Loaded first, as nothing can be loaded once the cache is there.
local programs = { ["to_js.lua"] = outside.load(outside.directory .. "to_js.lua"), ["javascript/one.lua"] = outside.load(outside.directory .. "javascript/one.lua") }
-- What to_js.lua keeps is the same without these, so check/all has it too.
local function cache() return outside.cache({ ["page.lua"] = true, ["javascript/one.lua"] = true }) end

-- Where the sources of the page's program are.
local SOURCES = { "check", "lua", "page" }

local function must(value, why)
	if not value then error(tostring(why), 0) end
	return value
end
-- Calls seen(path, stat) for all that is below, folders too, without following links.
local function each(directory, below, seen)
	for _, entry in ipairs(must(files.list(directory .. below))) do
		local path = below .. (below == "" and "" or "/") .. entry.name
		local stat = entry.name ~= ".git" and files.status(directory .. path)
		if stat then
			seen(path, stat)
			if stat.kind == "dir" then each(directory, path, seen) end
		end
	end
end
-- What a program of this directory prints, as files by path: it begins each with "=== <path>".
local function printed(program, arguments, input, read)
	local all, lines = {}, nil
	local own = setmetatable({ arguments = arguments, cache = cache, input = function() return input end, read = read, print = function(text)
		local path = text:match("^=== ([^\n]*)$")
		if path then
			lines = {}
			all[#all + 1] = { path = path, lines = lines }
		else lines[#lines + 1] = text .. "\n" end
	end }, { __index = outside })
	if not programs[program](own) then return nil end
	for _, one in ipairs(all) do one.text = table.concat(one.lines) end
	return all
end
local function read_source(path) return must(files.read_file(root .. path)) end

-- What the directory gets, by path; or nil if there are mistakes, which are printed.
local function made(arguments)
	local paths, all = {}, {}
	each(root, "", function(path, stat)
		if stat.kind ~= "dir" and (path:find("%.lua$") or path:find("^page/.*%.js$")) then paths[#paths + 1] = path end
	end)
	table.sort(paths)
	local compiled = printed("to_js.lua", { "--page", unpack(arguments) }, table.concat(paths, "\0") .. "\0", read_source)
	if not compiled then return nil end
	for _, one in ipairs(compiled) do all[one.path] = one.text end
	for _, path in ipairs(paths) do
		local name = path:match("^page/(.*%.js)$")
		if name then all[name] = read_source(path) end
	end
	return all
end
local function joined(all, one, directory)
	return printed("javascript/one.lua", { ".", one }, "", function(path)
		path = path:sub(3)
		-- Nothing else that lies there, such as the source map of an earlier run.
		return all[path] or directory and path == one and files.read_file(directory .. "/" .. path) or error("cannot read " .. path, 0)
	end)
end

local first = outside.arguments[1]
local to = first:match("^to=(.*)$")
if to then
	-- A change in the second in which it begins belongs to the next one, as clocks and files don't agree to the millisecond.
	local began, there, is_old = math.floor(outside.unix_time()) - 1, files.status(to), false
	for _, directory in ipairs(SOURCES) do
		each(root .. directory .. "/", "", function(_, stat)
			is_old = is_old or not there or stat.mtime > there.mtime or stat.mtime == there.mtime and stat.mtime_ns > there.mtime_ns
		end)
	end
	if not is_old then return true end
	local all = made({})
	local program = all and joined(all, "everything/start.js")
	if not program then return false end
	local new = to .. ".new"
	must(files.replace_file(new, program[1].text, true))
	if files.set_changed then must(files.set_changed(new, began, 0)) end
	must(files.rename(new, to))
	return true
end

local arguments, one = {}, nil
for i = 2, #outside.arguments do
	local argument = outside.arguments[i]
	one = argument:match("^one=(.*)$") or one
	if not argument:find("^one=") then arguments[#arguments + 1] = argument end
end
local all = made(arguments)
if not all then return false end
local function write(path, text) must(files.replace_file(first .. "/" .. path, text, true)) end
local handed = all["../handed.lua"]
all["../handed.lua"] = nil
for path, text in pairs(all) do write(path, text) end
if handed then
	local beside, parts, names = first:gsub("/+$", ""):match("^(.*/)[^/]*$"), { handed }, {}
	each(first .. "/", "", function(path, stat)
		if stat.kind ~= "dir" and path:find("%.js$") and path ~= "stamp.js" then names[#names + 1] = path end
	end)
	table.sort(names)
	for _, name in ipairs(names) do parts[#parts + 1] = must(files.read_file(first .. "/" .. name)) end
	local stamp = outside.sha256(table.concat(parts)):gsub(".", function(c) return ("%02x"):format(c:byte()) end):sub(1, 32)
	must(files.replace_file(beside .. "handed.lua", handed, true))
	must(files.replace_file(beside .. "stamp", stamp .. "\n", true))
	all["stamp.js"] = ('export default "%s";\n'):format(stamp)
	write("stamp.js", all["stamp.js"])
end
if one then
	local bundle = joined(all, one, first)
	if not bundle then return false end
	for _, part in ipairs(bundle) do write(part.path, part.text) end
end
return true
