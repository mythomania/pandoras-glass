-- The wall between the program and what is outside of it. Files loaded here are inside: they have the names listed
-- below and nothing else, and what they need of the outside is handed to them.
--
--   names() -> { globals, modules }: what exists inside, by name: true, or for a library a table of its names. modules:
--     what `require` returns for the modules that are built in. A new table each time, so it can be handed inside.
--   modules(directory, library, read) -> modules: the files of a directory, which ends in "/". library?: other modules,
--     found first; its files don't find those of the directory. read(path)? -> the bytes of a file, or nil
--   modules.load(path) -> the file as a function; its arguments are the `...` of the file. Each call loads it anew.
--   modules.require(name) -> what the file of that module returned, loaded once and without arguments
--   attempt, weak_map, in_pieces: three functions of the inside, see below
--   modules.install(): from here on, the `require` of files outside finds these modules, inside, and no other files
--
-- Loading this file changes the process: the metatable of strings is locked, and string.dump is gone.
local LOADING = {}

local GLOBALS = [[_VERSION assert error getmetatable ipairs next pairs pcall rawequal rawget rawset require select
	setmetatable tonumber tostring type unpack xpcall]]
-- Without what acts on the whole process: collectgarbage, gcinfo, newproxy (whose __gc runs in the middle of other
-- files), math.random and math.randomseed (which share one state).
local LIBRARIES = {
	bit = "arshift band bnot bor bswap bxor lshift rol ror rshift tobit tohex",
	coroutine = "create isyieldable resume running status wrap yield",
	math = [[abs acos asin atan atan2 ceil cos cosh deg exp floor fmod frexp huge ldexp log log10 max min modf pi pow rad
		sin sinh sqrt tan tanh]],
	string = "byte char find format gmatch gsub len lower match rep reverse sub upper",
	table = "concat foreach foreachi getn insert maxn move remove sort",
}

local sandbox = {}

-- What the inside has instead of functions whose results have no type. The checkers know both by name.
--
-- attempt(f) -> what f returns, only the first value; or nil and why it failed, if it did: always a text
-- weak_map() -> a table that doesn't keep its keys alive: the entries of those that nothing else has disappear
-- in_pieces(f) -> go_on() -> whether f(pause) is done. The first go_on() begins it. pause() stands still until the next one; it does
--   nothing where that can't be, as in what string.gsub calls. An error of f comes out of go_on(), and then it's done
function sandbox.attempt(f)
	local ran, result = pcall(f)
	if ran then
		return result
	end
	return nil, type(result) == "string" and result or "an error without a text"
end
function sandbox.weak_map()
	return setmetatable({}, { __mode = "k" })
end
function sandbox.in_pieces(f)
	local thread = coroutine.create(f)
	local function pause()
		if coroutine.running() == thread and coroutine.isyieldable() then
			coroutine.yield()
		end
	end
	return function()
		local ran, why = coroutine.resume(thread, pause)
		if not ran then
			error(why, 0)
		end
		return coroutine.status(thread) == "dead"
	end
end

-- table.sort. That of LuaJIT hands nil to `before`, or compares it, if the list has a gap or `before` changes it. This one
-- merges sorted runs of a copy, so only items are compared. Equal items keep their order. An order that contradicts
-- itself gives some order, and a gap is an error.
local RUN = 8

local function sort_runs(items, count, before)
	for first = 1, count, RUN do
		for index = first + 1, math.min(first + RUN - 1, count) do
			local item, place = items[index], index
			while place > first and before(item, items[place - 1]) do
				items[place] = items[place - 1]
				place = place - 1
			end
			items[place] = item
		end
	end
end

-- Merges the sorted from[first .. middle - 1] and from[middle .. last] into `to`.
local function merge(from, to, first, middle, last, before)
	local left, right = first, middle
	for index = first, last do
		if left < middle and (right > last or not before(from[right], from[left])) then
			to[index] = from[left]
			left = left + 1
		else
			to[index] = from[right]
			right = right + 1
		end
	end
end

local function is_less(a, b)
	return a < b
end

-- The items 1 to count.
local function copy_items(list)
	local items, count = {}, table.maxn(list)
	for index = 1, count do
		local item = rawget(list, index)
		if item == nil then
			local next_index = math.huge
			for key in next, list do
				if type(key) == "number" and key > index and key < next_index and key % 1 == 0 then
					next_index = key
				end
			end
			if next_index < math.huge then
				error(("cannot sort a list with a gap: it has an item %d, but no item %d"):format(next_index, index), 3)
			end
			return items, index - 1
		end
		items[index] = item
	end
	return items, math.floor(count)
end

local function sort(list, before)
	if type(list) ~= "table" then
		error("bad argument #1 to 'sort' (table expected, got " .. (list == nil and "no value" or type(list)) .. ")", 2)
	elseif before ~= nil and type(before) ~= "function" then
		error("bad argument #2 to 'sort' (function expected, got " .. type(before) .. ")", 2)
	end
	before = before or is_less
	local items, count = copy_items(list)
	sort_runs(items, count, before)
	local other, width = {}, RUN
	while width < count do
		for first = 1, count, 2 * width do
			merge(items, other, first, math.min(first + width, count + 1), math.min(first + 2 * width - 1, count), before)
		end
		items, other, width = other, items, 2 * width
	end
	for index = 1, count do
		list[index] = items[index]
	end
end

function sandbox.names()
	local globals = { attempt = true, weak_map = true, in_pieces = true }
	for name in GLOBALS:gmatch("%S+") do
		globals[name] = true
	end
	for library, list in pairs(LIBRARIES) do
		globals[library] = {}
		for name in list:gmatch("%S+") do
			globals[library][name] = true
		end
	end
	return { globals = globals, modules = { bit = globals.bit } }
end

-- string.dump stays reachable as ("").dump as long as it exists.
string.dump = nil
debug.getmetatable("").__metatable = false

local provided = sandbox.names().globals
for name, fields in pairs(provided) do
	if fields == true then
		provided[name] = _G[name] or sandbox[name]
	else
		for field in pairs(fields) do
			fields[field] = _G[name][field]
		end
	end
end
provided.require = nil
provided.table.sort = sort

local function new_globals()
	local globals = {}
	for name, value in pairs(provided) do
		if type(value) == "table" then
			local own = {}
			for field, item in pairs(value) do
				own[field] = item
			end
			value = own
		end
		globals[name] = value
	end
	return globals
end

local function read_file(path)
	local file = io.open(path, "rb")
	local source = file and file:read("*a")
	if file then
		file:close()
	end
	return source
end

function sandbox.modules(directory, library, read)
	read = read or read_file
	local modules, results = {}, {}

	local function compile(source, path)
		local globals = new_globals()
		local own_bit = globals.bit
		function globals.require(name)
			if name == "bit" then
				return own_bit
			end
			return modules.require(name)
		end
		return assert(load(source, "@" .. path, "t", globals))
	end

	function modules.load(path)
		return compile(read(path) or error("cannot read " .. path, 2), path)
	end

	-- Returns whether there is such a module, and what it returned.
	function modules.find(name)
		if library then
			local found, result = library.find(name)
			if found then
				return true, result
			end
		end
		local result = results[name]
		if result == LOADING then
			error("module '" .. name .. "' requires itself, or failed to load before", 0)
		elseif result == nil then
			local path = directory .. name:gsub("%.", "/") .. ".lua"
			local source = read(path)
			if not source then
				return false
			end
			results[name] = LOADING
			result = compile(source, path)()
			if result == nil then
				result = true
			end
			results[name] = result
		end
		return true, result
	end

	function modules.require(name)
		-- Any other spelling would lead out of the directory, or load a file a second time.
		if type(name) == "string" and ("." .. name):gsub("%.[^%z./]+", "") == "" then
			local found, result = modules.find(name)
			if found then
				return result
			end
		end
		error("no module '" .. tostring(name) .. "'", 3)
	end

	function modules.install()
		package.loaders = { package.loaders[1], function(name)
			return function()
				return modules.require(name)
			end
		end }
	end

	return modules
end

return sandbox
