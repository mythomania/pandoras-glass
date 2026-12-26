-- Pictures and films. Both use the FFmpeg libraries that film.libraries finds.
--
--   media(shared, architecture, folder) -> { open_picture, read_picture, open_film, problem_with_films }, as in linux.system
--     shared: film.film's options without `libraries`; folder: where libraries that were fetched are, or nil
local films = require("film.film")
local libraries_of = require("film.libraries")
local pictures = require("picture.picture")

--: extends(films.Options, pictures.Options)

return function(shared, architecture, folder)
	--: is(shared, films.Options)
	--: is(architecture, String)
	--: is(folder, Optional(String))
	local libraries = libraries_of.find({ files = shared.files, root = shared.root, architecture = architecture, folder = folder })
	local opts = { files = shared.files, memory = shared.memory, root = shared.root, socket = shared.socket, start = shared.start, now_ms = shared.now_ms, libraries = libraries }
	--: is(opts, films.Options)
	local picture = pictures(opts)
	return { open_picture = picture.open, read_picture = picture.read, open_film = films(opts), problem_with_films = function()
		local _, missing = libraries.full()
		return missing
	end }
end
