-- The new names of the types and members in files that our programs make from annotations: each such file declares types with the names of the file
-- in its first line ("From lua/a.lua."), which get the same new names there once the program runs again.
--
-- derived_names(outside, files, new_names) -> { [symbol key] = { new_name, name, path, from, original_key } }, for the declarations in such files. original_key: of the declaration in the source file. new_names: by symbol key, for all other files
local declared = require("annotated_lua.declared")
local new_names_checker = require("annotated_lua.names")
local repository = require("pdog.conventions")
local syntax = require("annotated_lua.syntax")

local function key_of(declaration) return declaration.file .. ":" .. declaration.from end

return function(outside, files, new_names)
	local source_of, is_needed = {}, {}
	for _, path in ipairs(files) do
		local text = outside.read(path)
		local source_path = text:match("^%-%- From (lua/%S+%.lua)%. Made by lua/[%w_/]*from_annotations/")
		if source_path then source_of[path], is_needed[path], is_needed[source_path] = source_path, true, true end
	end
	local all, check = declared.start(), new_names_checker(repository, outside.names, files)
	for _, path in ipairs(files) do
		local chunk = is_needed[path] and syntax.parse(outside.read(path))
		if chunk then all.add(path, chunk, (check(path, chunk)), true) end
	end
	local found = all.finish()
	-- by_place["path type member ordinal"], as a union can have several members of one name
	local by_place, result = {}, {}
	local function each_place(visit)
		local ordinals = {}
		for _, kind in ipairs({ "type", "member" }) do
			for _, declaration in ipairs(found[kind]) do
				local name = kind .. " " .. (declaration.type or "") .. " " .. declaration.name
				local place = declaration.file .. " " .. name
				ordinals[place] = (ordinals[place] or 0) + 1
				visit(declaration, name .. " " .. ordinals[place])
			end
		end
	end
	each_place(function(declaration, name) by_place[declaration.file .. " " .. name] = declaration end)
	each_place(function(declaration, name)
		local source_path = source_of[declaration.file]
		local original = source_path and by_place[source_path .. " " .. name]
		local new_name = original and new_names[key_of(original)]
		if new_name then result[key_of(declaration)] = { new_name = new_name, name = declaration.name, path = declaration.file, from = declaration.from, original_key = key_of(original) } end
	end)
	return result
end
