-- Where the program keeps what is its own: in the folder that the system has for it, or, where nothing can be written there, in one that stands in for it on a file system in memory.
-- Only the start asks this. Whatever keeps something is handed the path of the place, and works the same in either. What is only in a stand-in goes back to the folder at the next start that can write
-- there (files.stand_ins, pdog.starting.taking_over), so a stand-in with something in it is only removed after that.
--
--   own_places.new(files, random, view, in_memory) -> choose; files: files.on_disk's Files; random(count) -> bytes that nobody can guess; view: bind.memory's
--     in_memory(number, is_made) -> the folders in which a stand-in can be made, best first, from 1 on; nil: there are no more. Each has to be one that only this user can write to, as the name of a stand-in can be guessed
--       is_made: it's created if it isn't there
--   own_places.here(files, path) -> the OwnPlace that is the folder itself, whether or not it can be written to
--   choose(path, begins) -> an OwnPlace. The same path gives the same stand-in, so that a second start finds the one that runs. begins(name): what a new stand-in has of a file that can be read in the folder,
--     so that a read-only one is still seen with what was kept there. name: its path in the folder. "copy": for what is written in place. "link": for what is only read or replaced, which takes no memory. "nothing"
--   OwnPlace: place_path: of the folder, which needn't be there yet: nothing is created but a stand-in. Where not even a stand-in can be made it's the path that was asked for, and whatever writes there fails and says so
--     stands_for: the path that was asked for, by which every start of the program knows the one that runs. is_lasting: whether what is written there is still there after the computer started anew
--     why_stood_in: why the folder itself can't be used, or nil. is_stand_in
--     begin_stand_in(): gives a stand-in what `begins` says, once. For the start that goes on to run, and not for one that only hands something over
--     other_paths() -> where else there is something for the same folder now: a start before or after this one can have found that the folder can be written to, or that it can't
--     possible_paths() -> all paths at which the same folder can ever be, also this one
--     left_over() -> the stand-in with what isn't in the folder yet, if this is the folder itself, or nil
--     go_on_in(stand_in, why) -> the OwnPlace that is this stand-in, for when what is in it can't be put into the folder now
local earlier_name = require("files.earlier_name")
local on_disk = require("files.on_disk")
local memories = require("bind.memory")
local paths = require("path")
local stand_ins = require("files.stand_ins")

--: local BeginsWith = stand_ins.BeginsWith
--: OwnPlace = { place_path = String, stands_for = String, is_lasting = Boolean, is_stand_in = Boolean, why_stood_in = Optional(String), begin_stand_in = Function({}, {}), other_paths = Function({}, { List(String) }),
--:     possible_paths = Function({}, { List(String) }), left_over = Function({}, { Optional(String) }), go_on_in = Function({ String, String }, { OwnPlace }) }
--: ChoosePlace = Function({ String, BeginsWith }, { OwnPlace })
--: OwnFolder = OneOf("state", "cache", "data", "settings")
-- What linux.own_places gives.
--: OwnPlaces = { own_place = Function({ OwnFolder }, { Optional(OwnPlace), Optional(String) }), state_place_for = Function({ String }, { OwnPlace }), folder_of_all = Function({ OwnFolder }, { String }), drop_cache = Function({}, {}), release_all = Function({}, {}) }

-- On a full disk a file can often still be created, and only writing to it fails.
local TRIED = ("\0"):rep(4096)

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

-- What a stand-in for the state folder begins with. Of it only the stores are written in place, but not their large contents, nor what was set apart (pdog.starting.taking_over). What was asked for is handed over once (pdog.asked), and what is there
-- for a moment only is no part of it: a write that was cut off, and the memory that the connections to a database share.
function M.begins_state(name)
	--: is(name, String)
	if name:find("^asked/") or name:find("%.tmp%d*$") or name:find("%-shm$") or name:find("^%.tried%-") then return "nothing" end
	return (name:find("%-contents/") or name:find("%.apart$")) and "link" or "copy"
end
--: is(M.begins_state, BeginsWith)

function M.here(files, path)
	--: is(files, on_disk.Files); is(path, String)
	local place = { place_path = path, stands_for = path, is_lasting = not (files.is_in_memory and files.is_in_memory(nearest(files, path))), is_stand_in = false, why_stood_in = nil, begin_stand_in = function() end,
		other_paths = function() return {} end, possible_paths = function() return { path } end, left_over = function() return nil end, go_on_in = function() return M.here(files, path) end } --: is(place, OwnPlace)
	return place
end
--: is_function(M.here, { on_disk.Files, String }, { OwnPlace })

function M.new(files, random, view, in_memory)
	--: is(files, on_disk.Files); is(random, Function({ Number }, { String })); is(view, Function({ String }, { memories.View })); is(in_memory, Function({ Number, Boolean }, { Optional(String) }))
	local filling = stand_ins.new(files, view)
	-- nil if the folder can be written to, or created and then written to, or why not.
	local function problem_with(path)
		--: is(path, String)
		local name = nearest(files, path) .. "/.tried-" .. hex(random(8))
		local file, trouble = files.create(name)
		if not file then return trouble or "nothing can be created in it" end
		local ok, why = file:write(view(TRIED))
		file:close()
		files.remove(name)
		return not ok and (why or "it can't be written to") or nil
	end
	--: is_function(problem_with, { String }, { Optional(String) })
	local function choose(path, begins)
		--: is(path, String); is(begins, BeginsWith)
		local known = nil --: is(known, Optional(String))
		local function mark()
			local hash = require("web.hash")
			known = known or "-" .. hash.hex(hash.sha256(path)):sub(1, 16)
			return known
		end
		--: is_function(mark, {}, { String })
		local function possible()
			local out, number = { path }, 0 --: is(out, List(String))
			while true do
				number = number + 1
				local folder = in_memory(number, false)
				if not folder then return out end
				if folder ~= "" then for _, name in ipairs({ earlier_name.NAME, earlier_name.EARLIER }) do out[#out + 1] = folder .. "/" .. name .. mark() end end
			end
		end
		--: is_function(possible, {}, { List(String) })
		local function others(than)
			--: is(than, String)
			local out = {} --: is(out, List(String))
			for _, one in ipairs(possible()) do if one ~= than and files.kind(one) == "dir" then out[#out + 1] = one end end
			return out
		end
		--: is_function(others, { String }, { List(String) })
		local function stand_in(own, trouble)
			--: is(own, String); is(trouble, String)
			local place = { place_path = own, stands_for = path, is_lasting = false, is_stand_in = true, why_stood_in = trouble, begin_stand_in = function() if not filling.has_marks(own) then filling.fill_stand_in(path, own, begins) end end,
				other_paths = function() return others(own) end, possible_paths = possible, left_over = function() return nil end, go_on_in = function(other, why) return M.here(files, other) end } --: is(place, OwnPlace)
			return place
		end
		--: is_function(stand_in, { String, String }, { OwnPlace })
		local place = M.here(files, path)
		place.other_paths, place.possible_paths = function() return others(path) end, possible
		place.go_on_in = function(own, why) return stand_in(own, why) end
		place.left_over = function()
			for _, one in ipairs(others(path)) do if filling.has_marks(one) then return one end end
			return nil
		end
		local trouble = problem_with(path)
		if not trouble then return place end
		-- One with something in it comes first, also if it's in a folder that a start before had to use.
		for _, one in ipairs(others(path)) do if filling.has_marks(one) and not problem_with(one) then return stand_in(one, trouble) end end
		local number = 0
		while true do
			number = number + 1
			local folder = in_memory(number, true)
			if not folder then break end
			local own = folder .. "/" .. earlier_name.NAME .. mark()

			if files.kind(folder) == "dir" and files.make_private(own) and not problem_with(own) then return stand_in(own, trouble) end
		end
		place.is_lasting, place.why_stood_in = false, trouble
		return place
	end
	--: is(choose, ChoosePlace)
	return choose
end
--: is_function(M.new, { on_disk.Files, Function({ Number }, { String }), Function({ String }, { memories.View }), Function({ Number, Boolean }, { Optional(String) }) }, { ChoosePlace })

return M
