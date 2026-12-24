-- Fields that were tested, such as `song.album`: refinements with invalidation, as Flow has them. What a test or an
-- assignment says of such a place holds until something can have changed it:
--   an assignment to a field of that name, of whatever table, as it can be the same table by another name
--   an assignment with a key that isn't written there, unless the place is a field that no such assignment reaches
--   an assignment to a local in it
--   a call, except of library functions that are known to leave it alone (library.lua). There are no metamethods, so
--     operators change nothing. Coroutines don't exist either
-- A local that functions assign (`is_ref`) is such a place itself.
--
-- paths(declarations, locals, constant_key) -> { of, all, reaches }
--   of(node) -> the path of a Name or an Index, always the same object for the same place, or nil if it has none
--   path = { root, parent?, key?, from, is_record? }. root: the declaration of the local that it begins with. key: a string
--     or number, or the declaration of a local that is the key. from: orders them, see in_order.lua
--     is_record: the table that it is a field of is known to have named fields, so no unknown key reaches it
--   all: list of those that something is known of, or was
--   reaches(path, key, is_number) -> whether an assignment to a field changes it. key: nil if it isn't known; is_number:
--     then it is a number at least
local AFTER_DECLARATIONS = 2 ^ 40

return function(declarations, locals, constant_key)
	local paths, bases, count = { all = {} }, {}, 0
	-- What `of` gave, or false: a node is asked for again with each one around it.
	local known = {}

	local function new(path)
		count = count + 1
		path.is_path, path.from, path.children = true, AFTER_DECLARATIONS + count, {}
		return path
	end

	local function find(node)
		while node.type == "Paren" do
			node = node.expr
		end
		if node.type == "Name" then
			local declaration = declarations[node]
			if not locals[declaration] then
				return nil
			end
			bases[declaration] = bases[declaration] or new({ root = declaration })
			return bases[declaration]
		elseif node.type ~= "Index" then
			return nil
		end
		local parent = paths.of(node.object)
		local key = constant_key(node)
		if parent and key == nil and node.key.type == "Name" then
			local info = locals[declarations[node.key]]
			key = info and not info.is_ref and declarations[node.key] or nil
		end
		if not parent or key == nil then
			return nil
		end
		parent.children[key] = parent.children[key] or new({ root = parent.root, parent = parent, key = key })
		return parent.children[key]
	end
	function paths.of(node)
		if known[node] == nil then
			known[node] = find(node) or false
		end
		return known[node] or nil
	end

	function paths.reaches(path, key, is_number)
		while path.parent do
			local own = path.key
			if type(own) == "table" or own == key and key ~= nil
				or key == nil and (type(own) == "number" or not is_number and not path.is_record) then
				return true
			end
			path = path.parent
		end
		return false
	end

	return paths
end
