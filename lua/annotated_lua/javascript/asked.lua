-- What the code of a file uses of other files by name: the fields of the modules that it requires, and the members of
-- objects of classes. stands_in.lua holds that against what is written by hand for a page.
--
-- is_exported_interface(path, name): whether that field of the module is an interface that is declared as code, which no JavaScript exports
-- asked(facts, is_exported_interface) -> { fields = { [path] = { [name] = place } }, members = { [path] = { [class] = { [name] = place } } } }
--   fields: of what the file at `path` returns. members: of the class of that name that the file at `path` makes
--   place: { from, to }: the first use, in bytes of this file
-- An object that is used through a declared type that isn't its class isn't seen here: what such a type has is asked of it.
local shapes = require("annotated_lua.javascript.shapes")
local tree = require("annotated_lua.javascript.tree")
local strip = tree.strip

return function(facts, is_exported_interface)
	local fields, members = {}, {}
	local function add(to, name, node)
		if not to[name] or node.from < to[name].from then to[name] = { from = node.from, to = node.to } end
	end
	local function use(object, name, node)
		object = strip(object)
		local path = object.type == "Name" and facts.modules[facts.declarations[object]]
		if path then
			if is_exported_interface(path, name) then return end
			fields[path] = fields[path] or {}
			return add(fields[path], name, node)
		end
		local type = facts.type(object)
		for _, one in ipairs(type and shapes.members(type) or {}) do
			-- The type of the objects of a class has the name and the file of the class.
			if one.kind == "table" and one.class and one.file and one.name then
				members[one.file] = members[one.file] or {}
				members[one.file][one.name] = members[one.file][one.name] or {}
				add(members[one.file][one.name], name, node)
			end
		end
	end
	tree.each(facts.chunk.body, function(node)
		if node.type == "Index" and strip(node.key).type == "String" then
			use(node.object, strip(node.key).value, node.key)
		elseif node.type == "MethodCall" then
			use(node.object, node.method.value, node.method)
		end
	end)
	return { fields = fields, members = members }
end
