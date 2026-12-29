-- What a locked process does to write a picture with the encoders of data/c/write/source/write.c: locked.process starts it, and picture.writing asks. Its file is what picture.writing wrote: the color
-- profile, EXIF and XMP, and then each picture after how long it's seen (ms, 4 bytes, the lowest first): red, green, blue, alpha, a byte each.
--
--   The one question: width, height, quality, effort, loops, how many pictures, bytes of the profile, bytes of EXIF; and "FORMAT BYTES-OF-XMP" -> the size of the file that it made.
--     Written: that file
local child = require("locked.child")
local memories = require("bind.memory")
local write = require("c.write")

--: Libraries = { write = write.Library }
--: System = { film = Optional(child.Film), place = child.Place, now_ms = Function({}, { Number }), memory = memories.Memory, libraries = Libraries }

-- What the library's failures mean to the person.
local WHY = { [-1] = "this build can't write such a file", [-2] = "the picture is too large for this format, or a number is out of range", [-3] = "there isn't enough memory", [-4] = "the encoder refused it" }
--: is(WHY, Map(Number, String))

return function(sys)
	--: is(sys, System)
	local c, memory, film = sys.libraries.write, sys.memory, sys.film

	return function()
		local function check(done, code)
			--: is(done, Optional(Number)); is(code, Optional(Number))
			if not done then error(WHY[code or 0] or "the picture can't be written", 0) end
			return done
		end
		--: is_function(check, { Optional(Number), Optional(Number) }, { Number })
		local at = 0
		local function read(size)
			--: is(size, Number)
			local room = memory.Bytes(size)
			local got = 0
			while film and got < size do
				local count = film.read(at + got, room:part(got, size - got))
				if not count or count < 1 then break end
				got = got + count
			end
			if got < size then error("the picture wasn't handed over whole", 0) end
			at = at + size
			return room
		end
		--: is_function(read, { Number }, { memories.Bytes })
		return function(numbers, text)
			--: is(numbers, List(Number)); is(text, String)
			local w, h, count, profile, exif = numbers[1] or 0, numbers[2] or 0, numbers[6] or 0, numbers[7] or 0, numbers[8] or 0
			local format, xmp = text:match("^(%a+) (%d+)$")
			-- Whether the encoder took all of it. After a failure it has forgotten the file.
			local function begin(with_exif)
				--: is(with_exif, Boolean)
				at = 0
				check(c.write_begin(format or "", w, h, numbers[3] or 0, numbers[4] or 0, numbers[5] or 0))
				if profile > 0 then check(c.write_profile(read(profile):view(0, profile))) end
				if exif == 0 then return true end
				local bytes = read(exif)
				return not with_exif or c.write_exif(bytes:view(0, exif)) ~= nil
			end
			--: is_function(begin, { Boolean }, { Boolean })
			-- EXIF that the encoder can't read is left out, as the picture matters more.
			if not begin(true) then begin(false) end
			local xmp_size = tonumber(xmp) or 0
			if xmp_size > 0 then check(c.write_xmp(read(xmp_size):view(0, xmp_size))) end
			for _ = 1, count do
				local length = read(4)
				local pixels = read(w * h * 4)
				check(c.write_frame(pixels:view(0, w * h * 4), length:get(0) + length:get(1) * 256 + length:get(2) * 65536 + length:get(3) * 2 ^ 24))
			end
			local size = check(c.write_end())
			local out = memory.Bytes(size)
			check(c.write_take(out))
			if not sys.place.write(0, out) then error("the file is larger than what can be handed back", 0) end
			return { size }, ""
		end
	end
end
