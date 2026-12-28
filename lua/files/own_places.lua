-- Where the program keeps what is its own: in the folder that the system has for it, or, where nothing can be written there, in one that stands in for it on a file system in memory.
-- Only the start asks this. Whatever keeps something is handed the path of the place, and works the same in either.
--
--   own_places.new({ files, random, in_memory, view }) -> choose; files: files.on_disk's Files; random(count) -> bytes that nobody can guess; view: bind.memory's
--   own_places.here(files, path) -> the Place that is the folder itself, whether or not it can be written to
--     in_memory(number, is_made) -> the folders in which a stand-in can be made, best first, from 1 on; nil: there are no more. Each has to be one that only this user can write to, as the name of a stand-in can be guessed
--       is_made: it's created if it isn't there
--   choose(path, begins) -> a Place. The same path gives the same stand-in, so that a second start finds the one that runs
--   Place: path: of the folder, which needn't be there yet: nothing is created but a stand-in. Where not even a stand-in can be made it's the path that was asked for, and whatever writes there fails and says so
--     stands_for: the path that was asked for, by which every start of the program knows the one that runs. lasts: whether what is written there is still there after the computer started anew. trouble: why the folder itself can't be used, or nil
--     is_stand_in. begin(): gives a stand-in what `begins` says, once. For the start that goes on to run, and not for one that only hands something over
--     also() -> the other paths at which there is something for the same folder now: a start before or after this one can have found that the folder can be written to, or that it can't
--     remove(): removes the stand-ins of the folder with all that is in them; for the end of the program that alone uses it. Does nothing to the folder itself
--   begins(name): what a new stand-in has of a file that can be read in the folder, so that a read-only one is still seen with what was kept there. name: its path in the folder
--     "copy": for what is written in place. "link": for what is only read or replaced, which takes no memory. "nothing"
local memories = require("bind.memory")
local on_disk = require("files.on_disk")
local paths = require("path")

--: Place = { path = String, stands_for = String, lasts = Boolean, is_stand_in = Boolean, trouble = Optional(String), begin = Function({}, {}), also = Function({}, { List(String) }), remove = Function({}, {}) }
--: Begins = Function({ String }, { OneOf("copy", "link", "nothing") })
--: Choose = Function({ String, Begins }, { Place })
--: Options = { files = on_disk.Files, random = Function({ Number }, { String }), in_memory = Function({ Number, Boolean }, { Optional(String) }), view = Function({ String }, { memories.View }) }

-- On a full disk a file can often still be created, and only writing to it fails.
local TRIED = ("\0"):rep(4096)
local PIECE = 2 ^ 20
-- In a stand-in that has what it's to begin with.
local BEGUN = "/.begun"

local function hex(bytes)
	--: is(bytes, String)
	return (bytes:gsub(".", function(one) return ("%02x"):format(one:byte() or 0) end))
end
--: is_function(hex, { String }, { String })

-- The folder, or the first one above it that is there: what is so of that one is so of whatever is created in it.
local function nearest(files, path)
	--: is(files, on_disk.Files); is(path, String)
	while files.kind(path) ~= "dir" do
		local up = paths.dirname(path)
		if up == path then break end
		path = up
	end
	return path
end
--: is_function(nearest, { on_disk.Files, String }, { String })

local M = {}

function M.here(files, path)
	--: is(files, on_disk.Files); is(path, String)
	return { path = path, stands_for = path, lasts = not (files.is_in_memory and files.is_in_memory(nearest(files, path))), is_stand_in = false, trouble = nil, begin = function() end, also = function() return {} end, remove = function() end }
end
--: is_function(M.here, { on_disk.Files, String }, { Place })

function M.new(o)
	--: is(o, Options)
	local files = o.files
	-- nil if the folder can be written to, or created and then written to, or why not.
	local function problem_with(path)
		--: is(path, String)
		local name = nearest(files, path) .. "/.tried-" .. hex(o.random(8))
		local file, trouble = files.create(name)
		if not file then return trouble or "nothing can be created in it" end
		local ok, why = file:write(o.view(TRIED))
		file:close()
		files.remove(name)
		return not ok and (why or "it can't be written to") or nil
	end
	--: is_function(problem_with, { String }, { Optional(String) })
	-- What can't be read is left out: the program then starts without it, as if it had never been kept.
	local function fill(from, to, inside, begins)
		--: is(from, String); is(to, String); is(inside, String); is(begins, Begins)
		for _, one in ipairs(files.list(from) or {}) do
			local source, target, name = from .. "/" .. one.name, to .. "/" .. one.name, inside .. one.name
			local there = files.status(source)
			local how = there and begins(name) or "nothing"
			if how == "nothing" or not there then continue end
			if there.kind == "dir" then
				if files.make_private(target) then fill(source, target, name .. "/", begins) end
			elseif there.kind == "file" and how == "link" then files.make_link(source, target)
			elseif there.kind == "file" then
				local read = files.open(source)
				local written = read and files.create(target)
				local at, is_whole = 0, written ~= nil
				while read and written and is_whole and at < there.size do
					local bytes = read:bytes(at, math.min(PIECE, there.size - at))
					is_whole = bytes ~= nil and written:write(bytes) == true
					at = at + PIECE
				end
				if read then read:close() end
				if written then written:close() end
				if not is_whole then files.remove(target) end
			end
		end
	end
	--: is_function(fill, { String, String, String, Begins }, {})
	local function remove(path)
		--: is(path, String)
		for _, one in ipairs(files.list(path) or {}) do
			local own = path .. "/" .. one.name
			local there = files.status(own)
			if there and there.kind == "dir" then remove(own) else files.remove(own) end
		end
		files.remove_dir(path)
	end
	--: is_function(remove, { String }, {})
	local function choose(path, begins)
		--: is(path, String); is(begins, Begins)
		local function name()
			local hash = require("web.hash")
			return "/everything-" .. hash.hex(hash.sha256(path)):sub(1, 16)
		end
		-- The stand-ins that there are.
		local function all()
			local out, number, own = {}, 0, name() --: is(out, List(String))
			while true do
				number = number + 1
				local folder = o.in_memory(number, false)
				if not folder then return out end
				if files.kind(folder .. own) == "dir" then out[#out + 1] = folder .. own end
			end
		end
		--: is_function(all, {}, { List(String) })
		local function remove_all() for _, one in ipairs(all()) do remove(one) end end
		local trouble = problem_with(path)
		if not trouble then
			local place = M.here(files, path)
			place.also, place.remove = all, remove_all
			return place
		end
		local number = 0
		while true do
			number = number + 1
			local folder = o.in_memory(number, true)
			if not folder then break end
			local own = folder .. name()
			if files.kind(folder) == "dir" and files.make_private(own) and not problem_with(own) then
				local function begin()
					if files.kind(own .. BEGUN) then return end
					fill(path, own, "", begins)
					local mark = files.create(own .. BEGUN)
					if mark then mark:close() end
				end
				local function also()
					local out = { path } --: is(out, List(String))
					for _, one in ipairs(all()) do if one ~= own then out[#out + 1] = one end end
					return out
				end
				--: is_function(also, {}, { List(String) })
				local place = { path = own, stands_for = path, lasts = false, is_stand_in = true, trouble = trouble, begin = begin, also = also, remove = remove_all } --: is(place, Place)
				return place
			end
		end
		local place = { path = path, stands_for = path, lasts = false, is_stand_in = false, trouble = trouble, begin = function() end, also = all, remove = function() end } --: is(place, Place)
		return place
	end
	--: is(choose, Choose)
	return choose
end
--: is_function(M.new, { Options }, { Choose })

return M
