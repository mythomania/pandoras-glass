-- Finds which files create objects of types that another file declares, for the conventions about interfaces.
--
-- object_creations(types) -> find(created_types, extended, path, known_files) -> creations. Call it before closing.lua closes the file.
--   created_types: { [type] = true }: of state.created_types. extended, known_files: those of `state` in types.lua, for the file `path`
--   creations: { creating_file, declaring_file, type_name, from, to, is_interface }[], sorted: of each interface, and of each type that contains functions and isn't said to be
--     data. from, to: the bytes where declaring_file declares it, without the name
--
-- A table is an object of the type that it gets from an annotation or from its place, and of all that this extends: see types.bind. An instance of a class is one of all that
-- the class extends. What is only passed on has its type already. If `path` says that a type of a third file extends one, that third file creates the objects.
local deep = require("annotated_lua.deep")

return function(types)
	-- Whether there is a function in a value of this type, without looking into other types with a name.
	local contains_function
	local function has_function_field(type, seen)
		for _, entry in pairs(type.fields) do
			if contains_function(entry.get, seen) then return true end
		end
		return false
	end
	contains_function = deep(function(type, seen)
		type = type.view_of or type
		if type.kind == "function" then return true end
		if seen[type] or type.class then return false end
		seen[type] = true
		if type.kind == "table" and type.declared then return type.name == "record" and has_function_field(type, seen) end
		local has_function = false
		types.each_part(type, function(part) has_function = has_function or contains_function(part, seen) end)
		return has_function
	end)

	return function(created_types, extended, path, known_files)
		local creations, is_found = {}, {}
		local function add(type, creating_file, seen)
			local source = type.constructor or type
			if seen[source] then return end
			seen[source] = true
			local body = source.kind == "constructor" and source.body or source
			if source.file and source.file ~= "" and source.file ~= creating_file and body.declared and body.kind == "table" and body.node and not source.is_record and body.name ~= "record" then
				local key = creating_file .. "\0" .. source.file .. "\0" .. source.name
				if not is_found[key] and (source.is_interface or not source.is_data and has_function_field(body, {})) then
					is_found[key] = true
					creations[#creations + 1] = { creating_file = creating_file, declaring_file = source.file, type_name = source.name, from = body.node.from, to = body.node.to,
						is_interface = source.is_interface == true }
				end
			end
			for index, parent in ipairs(source.parents or {}) do
				local from = source.parents_from[index]
				if from == source.file or known_files[from] then add(parent, creating_file, seen) end
			end
		end
		for type in pairs(created_types) do add(type, path, {}) end
		for _, one in ipairs(extended) do
			if one.type and one.type.file then add(one.parent, one.type.file, {}) end
		end
		table.sort(creations, function(a, b)
			if a.creating_file ~= b.creating_file then return a.creating_file < b.creating_file end
			if a.declaring_file ~= b.declaring_file then return a.declaring_file < b.declaring_file end
			return a.type_name < b.type_name
		end)
		return creations
	end
end
