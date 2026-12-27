-- What a locked process does with a Git repository: locked.process starts it, and repositories.git_commit asks. Nothing here can be relied on by the side that asks, since a broken repository may have taken
-- this over. It can't open files, so it says which part of which one it needs, and gets that.
--
-- What it gets is in its file, what it says in the shared memory, each from the first byte on:
--
--   "find" size, most: written are the id that is known, a zero byte, and the path (git_objects.committed's). most: how many bytes an object may have
--   "here" size: this many bytes of what it asked for; -1: there is no such file or folder
--   Either is answered with what, size, from, count; `size` bytes are written:
--     1: it needs `count` bytes from byte `from` on of the file with this name. 2: it needs the names in this folder, each followed by a zero byte
--     3: the id, a line end, and the bytes that the file had. 4: the known id is right. 5: the file isn't in the last commit, or the repository can't be read; why
local child = require("locked.child")
local git_objects = require("repositories.git_objects")
local inflates = require("inflate")
local memories = require("bind.memory")

--: System = { film = Optional(child.Film), place = child.Place, memory = memories.Memory }
--: Said = { what = Number, text = String, from = Number, count = Number }

return function(sys)
	--: is(sys, System)
	local memory = sys.memory
	local unpacker = inflates(memory)
	local function decoder()
		local own = unpacker.decoder()
		return function(data, emit) return own:push(data, emit) end
	end
	--: is(decoder, git_objects.Decoder)

	local function read(size)
		--: is(size, Number)
		local film = sys.film
		if size == 0 then return "" end
		local room, got = memory.Bytes(size), 0
		while film and got < size do
			local more = film.read(got, room:part(got, size - got))
			if not more or more == 0 then error("something is missing", 0) end
			got = got + more
		end
		return room:text(0, size)
	end
	--: is_function(read, { Number }, { String })
	local function say(one)
		--: is(one, Said)
		if #one.text > 0 then
			local room = memory.Bytes(#one.text)
			room:put(0, one.text)
			if not sys.place.write(0, room) then error("the shared memory can't be written", 0) end
		end
		return { one.what, #one.text, one.from, one.count }, ""
	end
	--: is_function(say, { Said }, { List(Number), String })

	return function()
		-- given: what came for the last thing that was needed.
		local go_on, said, given = nil, nil, nil
		--: is(go_on, Optional(Function({}, { Boolean }))); is(said, Optional(Said)); is(given, Optional(String))
		local function begin(known, path, most)
			--: is(known, String); is(path, String); is(most, Number)
			go_on = in_pieces(function(pause)
				local function need(what, name, from, count)
					--: is(what, Number); is(name, String); is(from, Number); is(count, Number)
					said = { what = what, text = name, from = from, count = count }
					pause()
					return given
				end
				--: is_function(need, { Number, String, Number, Number }, { Optional(String) })
				local source = { read = function(name, from, count) return need(1, name, from, count) end, list = function(name)
					local all, names = need(2, name, 0, 0), {} --: is(names, List(String))
					if not all then return nil end
					for one in all:gmatch("([^%z]+)%z") do names[#names + 1] = one end
					return names
				end } --: is(source, git_objects.Source)
				local found = git_objects.committed(source, decoder, path, known, most)
				if found.is == "text" then said = { what = 3, text = found.id .. "\n" .. found.bytes, from = 0, count = 0 }
				elseif found.is == "same" then said = { what = 4, text = "", from = 0, count = 0 }
				else said = { what = 5, text = found.why, from = 0, count = 0 } end
			end)
		end
		--: is_function(begin, { String, String, Number }, {})
		return function(numbers, text)
			--: is(numbers, List(Number)); is(text, String)
			local size = numbers[1] or 0
			if text == "find" then
				local known, path = read(size):match("^(%x*)%z(.+)$")
				if not known or not path then error("it was asked wrongly", 0) end
				begin(known, path, numbers[2] or 0)
			elseif text == "here" then given = size >= 0 and read(size) or nil
			else error("nobody asks that", 0) end
			local run = go_on
			if not run then error("nobody has asked yet", 0) end
			said = nil
			local _, why = attempt(run)
			local now = said
			if now and not why then return say(now) end
			go_on = nil
			local broken = { what = 5, text = why or "", from = 0, count = 0 } --: is(broken, Said)
			return say(broken)
		end
	end
end
