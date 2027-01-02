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
local OpenedImageComposition = {} --: is_interface(OpenedImageComposition)
OpenedImageComposition.image = {} --: is_interface_field(OpenedImageComposition.image, images.ImageComposition)
OpenedImageComposition.icc_profile = {} --: is_interface_field(OpenedImageComposition.icc_profile, Optional(results.Content(String)))
OpenedImageComposition.exif = {} --: is_interface_field(OpenedImageComposition.exif, Optional(results.Content(String)))
OpenedImageComposition.metadata_tags = {} --: is_interface_field(OpenedImageComposition.metadata_tags, Optional(videos.MetadataTags))
function OpenedImageComposition.close()
	--: returns()
end
local ImageOpener = {} --: is_interface(ImageOpener)
function ImageOpener.open_image(opened_image_file, on_image_opener_open_image_result)
	--: is(opened_image_file, files.File)
	--: is(on_image_opener_open_image_result, results.ResultCallback(results.WithDataLosses(OpenedImageComposition)))
	--: returns(results.Operation)
end
-- position_seconds: nil if it affects the whole file.
--: DecodingProblem = { position_seconds = Optional(Number), error_message = String }
-- list_decoding_problems(callback): returns what couldn't be decoded so far. Damage is only found when that part of the file is read.
-- create_player(): returns a player for this file alone. nil if the opener has none that is better than a player for any composition: this
-- one reads ahead and seeks faster. Its images have the size of the video.
-- close(): as in OpenedImageComposition.
local OpenedVideoComposition = {} --: is_interface(OpenedVideoComposition)
OpenedVideoComposition.video = {} --: is_interface_field(OpenedVideoComposition.video, videos.VideoComposition)
function OpenedVideoComposition.list_decoding_problems(on_opened_video_composition_list_decoding_problems_result)
	--: is(on_opened_video_composition_list_decoding_problems_result, results.ResultCallback(results.ListPage(DecodingProblem)))
	--: returns(results.Operation)
end
OpenedVideoComposition.create_player = {} --: is_interface_field(OpenedVideoComposition.create_player, Optional(Function({}, { composition_player.CompositionPlayer })))
function OpenedVideoComposition.close()
	--: returns()
end
-- Also opens files that contain only sound.
local VideoOpener = {} --: is_interface(VideoOpener)
function VideoOpener.open_video(opened_video_file, on_video_opener_open_video_result)
	--: is(opened_video_file, files.File)
	--: is(on_video_opener_open_video_result, results.ResultCallback(results.WithDataLosses(OpenedVideoComposition)))
	--: returns(results.Operation)
end

M.OpenedImageComposition, M.ImageOpener, M.OpenedVideoComposition, M.VideoOpener = OpenedImageComposition, ImageOpener, OpenedVideoComposition, VideoOpener
M.open_media_interface_function_effects = {
	[OpenedVideoComposition.list_decoding_problems] = { changes_nothing_observable = true },
}
--: is(M.open_media_interface_function_effects, Map(InterfaceMember, results.InterfaceFunctionEffects))

return M
