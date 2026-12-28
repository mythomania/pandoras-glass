-- Pictures and films. Both use the FFmpeg libraries that film.libraries finds.
--
--   media(shared, architecture, folder, fonts, unix_time) -> { open_picture, read_picture, write_pictures, open_film, problem_with_films }, as in computer.abilities. problem_with_films() -> why there can't be any, for people, or nil; sound alone can always be played
--     shared: film.film's options without `libraries`; folder: where libraries that were fetched are, or nil; fonts: of the system, as text.fonts has them, for texts in drawings; unix_time: as linux.system has it
local films = require("film.film")
local flattened_reading = require("picture.flattened_reading")
local drawings = require("svg.drawings")
local letters = require("svg.letters")
local libraries_of = require("film.libraries")
local pictures = require("picture.picture")
local picture_libraries = require("picture.libraries")
local writing = require("picture.writing")


return function(shared, architecture, folder, fonts, unix_time)
	--: is(shared, films.Options)
	--: is(architecture, String)
	--: is(folder, Optional(String))
	--: is(fonts, letters.All)
	--: is(unix_time, Function({}, { Number }))
	local libraries = libraries_of.find({ files = shared.files, root = shared.root, architecture = architecture, folder = folder })
	local opts = { files = shared.files, memory = shared.memory, root = shared.root, socket = shared.socket, start = shared.start, now_ms = shared.now_ms, libraries = libraries }
	--: is(opts, films.Options)
	local its = { files = shared.files, memory = shared.memory, root = shared.root, socket = shared.socket, start = shared.start, now_ms = shared.now_ms, libraries = libraries,
		drawings = drawings({ fonts = fonts, wake = shared.socket.wake, now_ms = shared.now_ms }), containers = flattened_reading.new({ now_ms = shared.now_ms, wake = shared.socket.wake, unix_time = unix_time, memory = shared.memory }) }
	--: is(its, pictures.Options)
	local picture = pictures(its)
	local write_pictures = writing.new({ files = shared.files, memory = shared.memory, root = shared.root, start = shared.start,
		library = picture_libraries.find({ files = shared.files, root = shared.root, architecture = architecture, folder = folder }) })
	return { open_picture = picture.open, read_picture = picture.read, write_pictures = write_pictures, open_film = films(opts), problem_with_films = function()
		local _, missing = libraries.full()
		return missing
	end }
end
