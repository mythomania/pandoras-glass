-- What some bytes are, by looking at them and not at their name: what can show them says so by being able to.
--
--   telling({ read, open_picture, open_film }) -> tell. read(from, count) -> the first bytes; the others: as linux.system has them
--   tell(from, done): done(told), later or at once
-- Told is data, which is kept with the thing, so nothing is opened only to know what it is.
local films = require("film.film")
local pictures = require("picture.picture")
local recognizing = require("media.recognizing")
local sources = require("film.source")
local packed = require("things.packed")

-- shows: "picture", "film", "sound", "text", or "file" for what nothing here can show. type: a media type (RFC 6838), if it's known.
-- width, height: also of a film, but not if it couldn't be opened. length: in seconds. title: what it calls itself.
--: Told = { shows = String, type = Optional(String), width = Optional(Number), height = Optional(Number), length = Optional(Number), title = Optional(String), text = Optional(String) }
--: Options = { read = Function({ sources.From, Number }, { Optional(String) }), open_picture = Function({ sources.From, pictures.Opened }, { pictures.Request }), open_film = Function({ films.From, Function({ Optional(films.Film), Optional(String) }, {}) }, { films.Request }) }

-- A text that is larger is a file: nobody has written it by hand.
local MOST_TEXT = 2 ^ 20

-- By how a file begins, as other programs want to hear what it is: https://mimesniff.spec.whatwg.org, sections 6 and 7.
local BEGINS = { { "\137PNG\r\n\26\n", "image/png" }, { "\255\216\255", "image/jpeg" }, { "GIF8", "image/gif" }, { "BM", "image/bmp" }, { "II*%z", "image/tiff" },
	{ "MM%z%*", "image/tiff" }, { "RIFF....WEBP", "image/webp" }, { "....ftypavi[fs]", "image/avif" }, { "RIFF....WAVE", "audio/wav" }, { "fLaC", "audio/flac" }, { "OggS", "audio/ogg" },
	{ "ID3", "audio/mpeg" }, { "\255[\224-\255]", "audio/mpeg" }, { "....ftypM4[AB]", "audio/mp4" }, { "....ftyphei[cx]", "image/heic" }, { "%%PDF%-", "application/pdf" }, { "PK\3\4", "application/zip" } }

-- The names of media.recognizing. An MP4, a WebM or a Matroska can also be sound alone. The one for Matroska is what desktops know (shared-mime-info).
local FILMS = { MP4 = "video/mp4", QuickTime = "video/quicktime", WebM = "video/webm", Matroska = "video/x-matroska" }
local SOUNDS = { MP4 = "audio/mp4", WebM = "audio/webm", Matroska = "audio/x-matroska" }
--: is(FILMS, Map(String, String)); is(SOUNDS, Map(String, String))

-- FFmpeg opens a picture as a film with one picture. Its formats for those are named like that.
local function is_still(format) return format:find("_pipe$") ~= nil or format == "image2" or format == "ico" or format == "fits" end
--: is_function(is_still, { String }, { Boolean })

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
		local mime, recognized = type_of(first), recognizing.film(first:sub(1, recognizing.MOST_BYTES))
		local kind = recognized and recognized.name or ""
		local function as_picture(otherwise)
			--: is(otherwise, Told)
			o.open_picture(from, function(picture)
				if not picture then return done(otherwise) end
				local told = { shows = "picture", type = mime, width = picture.width, height = picture.height }
				--: is(told, Told)
				picture:close()
				done(told)
			end)
		end
		--: is_function(as_picture, { Told }, {})
		local function as_film(otherwise)
			--: is(otherwise, Told)
			o.open_film({ path = from.path, bytes = from.bytes }, function(film)
				-- The small FFmpeg reads more kinds of pictures than media.recognizing knows.
				if not film and otherwise.shows == "film" then return done(otherwise) end
				if not film then return as_picture(otherwise) end
				local by, title, seen = film.about.artist, film.about.title, film.pictures
				local told = otherwise
				--: is(told, Told)
				if seen and is_still(film.format) then
					film:close()
					return as_picture(otherwise)
				elseif seen then
					local lies = seen.turned % 180 ~= 0
					told = { shows = "film", type = FILMS[kind] or mime, width = lies and seen.height or seen.width, height = lies and seen.width or seen.height, length = film.length, title = title }
				elseif #film.sounds > 0 then
					told = { shows = "sound", type = SOUNDS[kind] or mime, length = film.length, title = title and by and by .. " – " .. title or title }
				end
				film:close()
				done(told)
			end)
		end
		--: is_function(as_film, { Told }, {})
		local file = { shows = "file", type = mime }
		--: is(file, Told)
		-- Songs can have a picture, and films consist of them, so each of the two is only asked about what is its own.
		if recognizing.picture(first:sub(1, recognizing.MOST_BYTES)) then return as_picture(file) end
		-- One that can't be opened is still a film, such as when FFmpeg isn't there.
		as_film(FILMS[kind] and { shows = "film", type = FILMS[kind] } or file)
	end
end
