-- Interfaces for opening images, videos and audio files from any folder. docs/making.md
--
-- What a file contains but the composition doesn't show, such as colors outside of sRGB or parts that can't be read, is reported as a data
-- loss.
local videos = require("media.videos")
local files = require("files.file")
local images = require("media.images")
local composition_player = require("media.composition_player")
local results = require("results")

local M = {}

-- image: a SourcedImage or, for vector graphics, an SvgImage. Animations don't repeat.
-- icc_profile: the profile of the colors in the file. The image is already converted to sRGB. nil if there is none.
-- exif: a TIFF structure, with an orientation that matches the image as it was opened. nil if there is none or if the opener doesn't
-- support it.
-- metadata_tags: by the names in the file, in lowercase. nil if the opener doesn't support it.
-- close(): call it when nothing that was made from the image is in use any more. Nothing can be read afterward.
--: OpenedImageComposition = { image = images.ImageComposition, icc_profile = Optional(results.Content(String)), exif = Optional(results.Content(String)), metadata_tags = Optional(videos.MetadataTags), close = Function({}, {}) }
--: ImageOpener = { open_image = Function({ files.File, results.ResultCallback(results.WithDataLosses(OpenedImageComposition)) }, { results.Operation }) }
-- position_seconds: nil if it affects the whole file.
--: DecodingProblem = { position_seconds = Optional(Number), error_message = String }
-- list_decoding_problems(callback): returns what couldn't be decoded so far. Damage is only found when that part of the file is read.
-- create_player(): returns a player for this file alone. nil if the opener has none that is better than a player for any composition: this
-- one reads ahead and seeks faster. Its images have the size of the video.
-- close(): as in OpenedImageComposition.
--: OpenedVideoComposition = { video = videos.VideoComposition, list_decoding_problems = results.ReadOnly(Function({ results.ResultCallback(results.ListPage(DecodingProblem)) }, { results.Operation })), create_player = Optional(Function({}, { composition_player.CompositionPlayer })), close = Function({}, {}) }
-- Also opens files that contain only sound.
--: VideoOpener = { open_video = Function({ files.File, results.ResultCallback(results.WithDataLosses(OpenedVideoComposition)) }, { results.Operation }) }

return M
