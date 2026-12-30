-- What is known of a file once it is checked, for what makes something else of it, such as a compiler.
--
-- check.facts(path) -> facts, or nil if the file isn't checked or can't be parsed
--   path, source, chunk
--   declarations: { [Name] = Id }, or the name of a global as text: those of names.lua. locals: those of scan.lua
--   modules: { [Id] = path }: the locals that are a required file
--   type(expression) -> its type at that place
--   results(call) -> the types of all its results: a pack, see types.lua
--   function_type(func) -> the type of a Function, with params and results
--   wanted(table) -> the type that the place of a Table wants of it, or nil
--   held(id) -> a list of the types that a local has at some time, but for a parameter only of those assigned to it
--   stated(id) -> the type that `is`, `is_function` or the top of its function gives a local, or nil. One that comes after an assignment
--     doesn't count, as it isn't about what the local had before
--   signed(func) -> the type that the top of a Function says that it has, or nil if that isn't all of it or if the function gets its type from its place
--   class(id) -> the type of the instances of a class, or nil
--   declared(name) -> the type that this file declares or the class that it makes under a name, or nil
--   type_names() -> the names of the types that other files can write
--   demanded(id) -> of a parameter that needs a type but has none: what the function demands of it, as a variable; or nil
--   declaration(name_node) -> the same for the Name in an annotation that declares it
--   says(statement) -> for an `is` or `is_function` in an annotation: the expression it is about, and the type
-- Types are those of types.lua. Files that are checked later don't change them, see closing.lua.
return {
	-- What walk.lua keeps, by the node or local that it is about
	new = function()
		return { types = {}, results = {}, functions = {}, wanted = {}, held = {}, tables = {}, modules = {},
			says = {}, signed = {}, demanded = {} }
	end,

	read = function(file, chunk, names, found)
		local kept = file.kept
		local modules, said, stated = {}, {}, nil
		local function read_says()
			stated = {}
			for _, one in ipairs(kept.says) do
				said[one.statement] = one
				local id = one.of.type == "Name" and names.declarations[one.of]
				local info = found.locals[id]
				if info and not (info.assigned_at and info.assigned_at < one.of.from) then
					stated[id] = one.type
				end
			end
		end
		return {
			path = file.path, source = file.source, chunk = chunk, declarations = names.declarations, locals = found.locals,
			modules = kept.modules,
			type = function(node) return kept.types[node] or kept.results[node] and kept.results[node][1] end,
			results = function(node) return kept.results[node] end,
			function_type = function(node) return kept.functions[node] end,
			wanted = function(node) return kept.wanted[node] end,
			held = function(id) return kept.held[id] or {} end,
			stated = function(id)
				if not stated then read_says() end
				return stated[id] or kept.signed[id]
			end,
			signed = function(func) return kept.signed[func] end,
			class = function(id) return kept.tables[id] and kept.tables[id].instances end,
			declared = function(name) return file.type_named(name) end,
			type_names = function() return file.type_names() end,
			demanded = function(id) return kept.demanded[id] end,
			declaration = function(name_node) return kept.type_of(name_node) end,
			says = function(statement)
				if not stated then read_says() end
				if said[statement] then
					return said[statement].of, said[statement].type
				end
			end,
		}
	end,
}
