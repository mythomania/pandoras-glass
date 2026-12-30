-- Opening files of any Folder as Pictures and Films. docs/making.md
--
--   PictureOpener: open(file, told): an OpenedPicture. What the file has and this doesn't show is a loss: colors that sRGB doesn't have, or what couldn't be read
--     picture: something given, or an "SVG", which stays sharp. One that moves goes on again from its beginning only where the caller says so
--     icc_profile: what the colors in the file meant, or nil. The picture has them as sRGB already
--     exif: the bytes of its EXIF, a TIFF structure, for saving it again. It says that the picture is to be seen as it is, as it was turned already. nil: it has none, or this opener doesn't know
--     about: what the file says of itself, such as EXIF, by the names that the file has, in lower case; nil: this opener doesn't know
--   FilmOpener: open(file, told): an OpenedFilm. Also for files with sound alone
--     list_problems(told): what couldn't be read so far, since a broken place is found only once it's read
--     start_player(): a Player (media.playing) of just this file, if the opener has one that is better at it than one that plays any film: it reads ahead, and goes to places sooner. Its
--       pictures are in px of the file
--   close(): of both: only once nobody uses them any more, or anything that was made of them. Nothing can be read then
local films = require("media.films")
local files = require("files.file")
local pictures = require("media.pictures")
local playing = require("media.playing")
local results = require("results")

local M = {}

--: OpenedPicture = { picture = pictures.Picture, icc_profile = Optional(results.Content(String)), exif = Optional(results.Content(String)), about = Optional(films.About), close = Function({}, {}) }
--: PictureOpener = { open = Function({ files.File, results.ResultCallback(results.WithDataLosses(OpenedPicture)) }, { results.Operation }) }
-- at_seconds: nil if it's about the whole
--: Problem = { at_seconds = Optional(Number), why = String }
--: OpenedFilm = { film = films.Film, list_problems = results.ReadOnly(Function({ results.ResultCallback(results.ListPage(Problem)) }, { results.Operation })), start_player = Optional(Function({}, { playing.Player })), close = Function({}, {}) }
--: FilmOpener = { open = Function({ files.File, results.ResultCallback(results.WithDataLosses(OpenedFilm)) }, { results.Operation }) }

return M
