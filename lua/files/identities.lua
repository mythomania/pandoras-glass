-- File identities for implementations that only have paths: a file keeps its identity when it's renamed, and a new file at its old path gets another one. Only knows of changes made
-- through the same `identities`; a file renamed by others counts as another file.
--
--   identities.new() -> { of(path) -> a String that is unique to this file, renamed(from, to), removed(path), joined(path, other) }: joined: `path` is another place of the file `other`
--   A folder contains everything whose path begins with its own and "/"
local M = {}

--: Identities = { of = Function({ String }, { String }), renamed = Function({ String, String }, {}), removed = Function({ String }, {}), joined = Function({ String, String }, {}) }

function M.new()
	-- Only for paths whose file has changed. Others are identified by their folder's identity and their name.
	local known, count = {}, 0
	--: is(known, Map(String, String))
	local function fresh()
		count = count + 1
		-- Can't be a path, because of the zero byte.
		return "\0" .. count
	end
	local function of(path)
		--: is(path, String)
		local found = known[path]
		if found then return found end
		local above, name = path:match("^(.*)/([^/]+)$")
		if not above or not name then return path end
		return of(above) .. "/" .. name
	end
	--: is_function(of, { String }, { String })
	-- Removes and returns the identities of the path and everything below it.
	local function take(path)
		--: is(path, String)
		local taken, below = {}, path .. "/"
		--: is(taken, Map(String, String))
		for one, identity in pairs(known) do if one:sub(1, #below) == below then taken[one:sub(#path + 1)] = identity end end
		for rest in pairs(taken) do known[path .. rest] = nil end
		known[path] = fresh()
		return taken
	end
	--: is_function(take, { String }, { Map(String, String) })
	local function renamed(from, to)
		--: is(from, String); is(to, String)
		local identity = of(from)
		local taken = take(from)
		take(to)
		known[to] = identity
		for rest, one in pairs(taken) do known[to .. rest] = one end
	end
	return { of = of, renamed = renamed, removed = function(path) take(path) end, joined = function(path, other) known[path] = of(other) end }
end
--: is_function(M.new, {}, { Identities })

return M
