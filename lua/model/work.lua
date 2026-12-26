-- What a locked process does with the model that it gets: locked.process starts it, and model.reading asks. Nothing here
-- can be relied on by the side that asks, since a broken file may have taken this over.
--
-- There is one question, and it is answered in one piece: model.gltf reads a description as a whole. Whoever asks gives it
-- a time (locked.process' most_ms) and doesn't wait for it.
--
--   "read" size, most_made, most_described -> is_scene, numbers, bytes
--     size: of the file, in bytes. most_made: as model.gltf's. most_described: how many bytes all that is written may have
--       besides the bytes of "made" buffers
--     is_scene 1. Written: the Scene as model.flat has it: `numbers` doubles, then `bytes` bytes
--     is_scene 0, numbers 0. Written: why there is none, as a sentence for the user, of `bytes` bytes
local child = require("locked.child")
local flat = require("model.flat")
local gltf = require("model.gltf")
local memories = require("bind.memory")

--: System = { film = Optional(child.Film), place = child.Place, memory = memories.Memory }

-- How many numbers, and how many bytes, are written at once.
local NUMBERS, BYTES = 2 ^ 16, 2 ^ 20
local TOO_LARGE = "Can't read this model: its description is too large."

return function(sys)
	--: is(sys, System)
	local memory, place = sys.memory, sys.place

	local function write(at, bytes)
		--: is(at, Number)
		--: is(bytes, memories.Bytes)
		if not place.write(at, bytes) then error("the shared memory can't be written", 0) end
	end

	-- Writes texts one after the other from byte `at`, and returns where they end.
	local function write_texts(at, texts)
		--: is(at, Number)
		--: is(texts, List(String))
		local room, filled = memory.Bytes(BYTES), 0
		for _, text in ipairs(texts) do
			local done = 0
			while done < #text do
				local count = math.min(#text - done, BYTES - filled)
				room:put(filled, done == 0 and count == #text and text or text:sub(done + 1, done + count))
				done, filled = done + count, filled + count
				if filled == BYTES then
					write(at, room)
					at, filled = at + BYTES, 0
				end
			end
		end
		if filled > 0 then write(at, room:part(0, filled)) end
		return at + filled
	end
	--: is_function(write_texts, { Number, List(String) }, { Number })

	local function refuse(why)
		--: is(why, String)
		return { 0, 0, write_texts(0, { why }) }, ""
	end
	--: is_function(refuse, { String }, { List(Number), String })

	local function read(size, most_made, most_described)
		--: is(size, Number)
		--: is(most_made, Number)
		--: is(most_described, Number)
		local film = sys.film
		if not film then error("there is no file", 0) end
		local source = { size = size, read = function(at, count)
			--: is(at, Number)
			--: is(count, Number)
			if count == 0 then return "" end
			local room, got = memory.Bytes(count), 0
			while got < count do
				local more = film.read(at + got, room:part(got, count - got))
				if not more or more == 0 then return nil end
				got = got + more
			end
			return room:text(0, count)
		end }
		--: is(source, gltf.Source)
		local scene, why = gltf.read(source, most_made)
		if not scene then return refuse(why or "Can't read this model.") end

		-- The numbers are written as they come, and the texts after them, as only then it's known where they begin. They are
		-- the Scene's own strings, so this takes no memory for them.
		-- Nothing is written beyond most_described + most_made bytes, which is all that this process may write: the system ends
		-- one that tries (RLIMIT_FSIZE).
		local numbers, count, written = memory.Doubles(NUMBERS), 0, 0
		local texts, described, made = {}, 0, 0
		--: is(texts, List(String))
		local function write_numbers()
			if (written + count) * 8 <= most_described then write(written * 8, numbers:part(0, count):bytes()) end
			written, count = written + count, 0
		end
		flat.write(scene, { put_number = function(value)
			--: is(value, Number)
			numbers:set(count, value)
			count = count + 1
			if count == NUMBERS then write_numbers() end
		end, put_text = function(text)
			--: is(text, String)
			texts[#texts + 1] = text
			described = described + #text
		end, put_bytes = function(bytes)
			--: is(bytes, String)
			texts[#texts + 1] = bytes
			made = made + #bytes
		end })
		if count > 0 then write_numbers() end
		if written * 8 + described > most_described or made > most_made then return refuse(TOO_LARGE) end
		return { 1, written, write_texts(written * 8, texts) - written * 8 }, ""
	end
	--: is_function(read, { Number, Number, Number }, { List(Number), String })

	return function()
		return function(numbers, text)
			--: is(numbers, List(Number))
			--: is(text, String)
			if text ~= "read" then error("nobody asks that", 0) end
			return read(numbers[1] or 0, numbers[2] or 0, numbers[3] or 0)
		end
	end
end
