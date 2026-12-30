-- list_declarations.lua: prints a tab-separated line for each type, field and exported function that our files declare, with what is needed to choose a name for it:
--   path:line name, or name#2 for the second symbol of that name in the line, as in the lists of rename.lua
--   role: "type", "member" (of a type in an annotation), "exported" (a field of the table that the file returns), "field" (any other field, such as `self.x`)
--   the type that has the member, or "-"
--   the declared type
--   number of uses. number of files that use it
--   the group of members that are the same because of `extends`: the place of one of them, or "-". All members of a group need the same name
--   all folders of lua/ that use it, separated by spaces; a file directly in lua/ counts as a folder
--   up to 5 examples of uses in different files, others than the declaring file first, each as path:line: source line; separated by " || "
-- The last lines have the role "unknown": for each field name, how many uses have no known declaration.
-- The standard input lists all Lua files of the repository, each followed by a zero byte.
local outside = ...
local declared = require("annotated_lua.declared")
local named_symbols = require("annotated_lua.named_symbols")
local new_names_checker = require("annotated_lua.names")
local repository = require("pdog.conventions")
local source_file = require("annotated_lua.source_file")
local syntax = require("annotated_lua.syntax")

local MAX_EXAMPLES, MAX_EXAMPLE_BYTES = 5, 230
local files = {}
for path in outside.input():gmatch("[^%z]+") do
	if path:find("%.lua$") then files[#files + 1] = path end
end

local owner_by_key, group_by_key, keys_in_group = {}, {}, {}
do
	local all, check = declared.start(), new_names_checker(repository, outside.names, files)
	for _, path in ipairs(files) do
		local chunk = syntax.parse(outside.read(path))
		if chunk then all.add(path, chunk, (check(path, chunk)), true) end
	end
	local found = all.finish()
	local function key_of(declaration) return declaration.file .. ":" .. declaration.from end
	for _, member in ipairs(found.member) do owner_by_key[key_of(member)] = member.type end
	for _, link in ipairs(found.linked) do
		local first, second = key_of(link.lower), key_of(link.upper)
		local group, other_group = group_by_key[first] or first, group_by_key[second] or second
		for _, group_key in ipairs({ group, other_group }) do
			if not keys_in_group[group_key] then keys_in_group[group_key], group_by_key[group_key] = { group_key }, group_key end
		end
		if group ~= other_group then
			for _, key in ipairs(keys_in_group[other_group]) do
				group_by_key[key] = group
				table.insert(keys_in_group[group], key)
			end
			keys_in_group[other_group] = nil
		end
	end
end

local symbols, error_message = named_symbols(outside, files)
if not symbols then
	outside.print_error(error_message)
	return false
end
local entries, by_key, unknown_counts = {}, {}, {}
local function example_of(file, occurrence)
	local first = occurrence.from
	while first > 1 and file.source:byte(first - 1) ~= 10 do first = first - 1 end
	local line = file.source:sub(math.max(first, occurrence.from - MAX_EXAMPLE_BYTES / 2), (file.source:find("\n", occurrence.from, true) or #file.source + 1) - 1):sub(1, MAX_EXAMPLE_BYTES)
	return file.path .. ":" .. tostring(source_file.place(file.source, occurrence.from)):match("^%d+") .. ": " .. line:gsub("%s+", " ")
end
symbols.each_file(files, function(file)
	local ordinals = {}
	for _, symbol in ipairs(file.symbols) do
		local entry = by_key[symbol.key]
		if not entry and (symbol.role == "field" or symbol.role == "type") then
			entry = { key = symbol.key, name = symbol.name, use_count = 0, file_count = 0, folders = {}, folder_names = {}, foreign = {}, own = {} }
			by_key[symbol.key] = entry
		end
		-- As in rename.lua, which counts all symbols with a declaration in this file.
		if symbol.from and (symbol.role ~= "module" or symbol.declaring) then
			local line = tostring(source_file.place(file.source, symbol.from)):match("^%d+")
			local place = file.path .. ":" .. line .. " " .. symbol.name
			ordinals[place] = (ordinals[place] or 0) + 1
			if entry and not file.is_fixed then
				entry.place = place .. (ordinals[place] > 1 and "#" .. ordinals[place] or "")
				entry.type = symbol.type
				entry.role = symbol.role == "type" and "type" or owner_by_key[symbol.key] and "member" or file.naming.parts.returned[symbol.name] and file.naming.parts.returned[symbol.name].from == symbol.from and "exported" or "field"
				entries[#entries + 1] = entry
			end
		end
		if entry then
			entry.use_count, entry.file_count = entry.use_count + #symbol.occurrences, entry.file_count + 1
			local folder = file.path:match("^lua/([^/]+)") or file.path
			if not entry.folders[folder] then entry.folders[folder], entry.folder_names[#entry.folder_names + 1] = true, folder end
			local list = symbol.from and entry.own or entry.foreign
			for index = 1, #symbol.occurrences do
				local occurrence = symbol.occurrences[index]
				if occurrence.from ~= symbol.from and #list < MAX_EXAMPLES then
					list[#list + 1] = example_of(file, occurrence)
					break
				end
			end
		end
	end
	for _, occurrence in ipairs(file.unresolved) do
		if #occurrence.keys == 0 and occurrence.kind == "field" then unknown_counts[occurrence.name] = (unknown_counts[occurrence.name] or 0) + 1 end
	end
end)
for _, entry in ipairs(entries) do
	local examples = {}
	for _, example in ipairs(entry.foreign) do examples[#examples + 1] = example end
	for _, example in ipairs(entry.own) do if #examples < MAX_EXAMPLES then examples[#examples + 1] = example end end
	local group = group_by_key[entry.key]
	outside.print(table.concat({ entry.place, entry.role, owner_by_key[entry.key] or "-", (entry.type or "?"):gsub("%s+", " "):sub(1, 400), entry.use_count, entry.file_count, group and (by_key[group] and by_key[group].place or group) or "-", table.concat(entry.folder_names, " "), table.concat(examples, " || ") }, "\t"))
end
for name, count in pairs(unknown_counts) do outside.print(table.concat({ "- " .. name, "unknown", "-", "?", count, 0, "-", "-", "" }, "\t")) end
return true
