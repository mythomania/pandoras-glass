-- What some bytes are, by looking at them and not at their name: what can show them says so by being able to.
--
--   telling({ read, open_picture, open_film }) -> tell. read(from, count) -> the first bytes; the others: as linux.system has them
--   tell(from, done): done(told), later or at once
-- Told is data, which is kept with the thing, so nothing is opened only to know what it is.
local films = require("film.film")
local pictures = require("picture.picture")
local sources = require("film.source")
local packed = require("things.packed")

-- shows: "picture", "sound", "text", or "file" for what nothing here can show. type: a media type (RFC 6838), if it's known.
-- length: in seconds. title: what it calls itself.
--: Told = { shows = String, type = Optional(String), width = Optional(Number), height = Optional(Number), length = Optional(Number), title = Optional(String), text = Optional(String) }
--: Options = { read = Function({ sources.From, Number }, { Optional(String) }), open_picture = Function({ sources.From, pictures.Opened }, { pictures.Request }), open_film = Function({ films.From, Function({ Optional(films.Film), Optional(String) }, {}) }, { films.Request }) }

-- A text that is larger is a file: nobody has written it by hand.
local MOST_TEXT = 2 ^ 20

-- By how a file begins, as other programs want to hear what it is: https://mimesniff.spec.whatwg.org, sections 6 and 7.
local BEGINS = { { "\137PNG\r\n\26\n", "image/png" }, { "\255\216\255", "image/jpeg" }, { "GIF8", "image/gif" }, { "BM", "image/bmp" }, { "II*%z", "image/tiff" },
	{ "MM%z%*", "image/tiff" }, { "RIFF....WEBP", "image/webp" }, { "....ftypavi[fs]", "image/avif" }, { "RIFF....WAVE", "audio/wav" }, { "fLaC", "audio/flac" }, { "OggS", "audio/ogg" },
	{ "ID3", "audio/mpeg" }, { "\255[\224-\255]", "audio/mpeg" }, { "....ftypM4A", "audio/mp4" }, { "%%PDF%-", "application/pdf" }, { "PK\3\4", "application/zip" } }

local function type_of(first)
	--: is(first, String)
	for _, one in ipairs(BEGINS) do
		if first:find("^" .. one[1]) then return one[2] end
	end
	return nil
end
--: is_function(type_of, { String }, { Optional(String) })

return function(o)
	--: is(o, Options)
	return function(from, done)
		--: is(from, sources.From)
		--: is(done, Function({ Told }, {}))
		local first = o.read(from, MOST_TEXT + 1) or ""
		if #first <= MOST_TEXT and packed.is_text(first) and not first:find("[%z\1-\8\14-\26\28-\31]") then
			local told = { shows = "text", type = "text/plain", text = (first:gsub("^\239\187\191", ""):gsub("\r\n?", "\n")) }
			--: is(told, Told)
			return done(told)
		end
		local mime = type_of(first)
		o.open_picture(from, function(picture)
			if picture then
				local told = { shows = "picture", type = mime, width = picture.width, height = picture.height }
				--: is(told, Told)
				picture:close()
				return done(told)
			end
			o.open_film({ path = from.path, bytes = from.bytes }, function(film)
				local told = { shows = "file", type = mime }
				--: is(told, Told)
				-- A film would be only half shown by its sound.
				if film and #film.sounds > 0 and not film.pictures then
					local by, title = film.about.artist, film.about.title
					told = { shows = "sound", type = mime, length = film.length, title = title and by and by .. " – " .. title or title }
				end
				if film then film:close() end
				done(told)
			end)
		end)
	end
end
