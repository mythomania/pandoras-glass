-- Which files are the same, for impls that know them only by a path or another name: a file keeps its identity when it's renamed here, and what comes to its old
-- place is another one. Only for what is done through the same `identities`; what others rename is another file.
--
--   identities() -> { of(path) -> a String that only this file has, renamed(from, to), removed(path), joined(path, other) }: joined: that `path` is the same file as `other`, at one more place
--   A folder has all in it that begins with its path and "/"
local M = {}

--: Identities = { of = Function({ String }, { String }), renamed = Function({ String, String }, {}), removed = Function({ String }, {}), joined = Function({ String, String }, {}) }

function M.new()
	-- Only for paths where something else was before; the others are named by their folder's identity and their name.
	local known, count = {}, 0
	--: is(known, Map(String, String))
	local function fresh()
		count = count + 1
		-- No path has a zero byte.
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
	-- What is known of a folder's files goes with it.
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
