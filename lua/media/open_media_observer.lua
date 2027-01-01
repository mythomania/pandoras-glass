-- From lua/media/open_media.lua. Made by lua/watching_from_annotations/write_wrappers.lua: don't change it here.
local open_media = require("media.open_media")
local results = require("results")
local call_observer = require("call_observer")
local pixel_buffer = require("media.pixel_buffer")
local pixel_buffer_observer = require("media.pixel_buffer_observer")
local animated_values = require("media.animated_values")
local animated_values_observer = require("media.animated_values_observer")
local formulas = require("media.formulas")
local formulas_observer = require("media.formulas_observer")
local images = require("media.images")
local images_observer = require("media.images_observer")
local sounds = require("media.sounds")
local sounds_observer = require("media.sounds_observer")
local videos = require("media.videos")
local videos_observer = require("media.videos_observer")
local composition_player = require("media.composition_player")
local composition_player_observer = require("media.composition_player_observer")
local property = require("search.property")
local property_observer = require("search.property_observer")
local file = require("files.file")
local file_observer = require("files.file_observer")

--: Place = OneOf("File.read", "File.read_part", "File.replace", "FileContentWriter.write", "FontContent.content", "MetadataTags", "OpenedImageComposition.exif", "OpenedImageComposition.icc_profile", "RgbaImage.rgba_values", "SoundSamples.interleaved_samples", "SubtitleLine.text", "SvgImage.content", "TextContains.text", "TextEquals.text", "TextImage.text", "TextProperty.text", "UnreadText.read")
--: OpenedImageComposition = { image = images_observer.ImageComposition, icc_profile = Optional(call_observer.ObservedContent), exif = Optional(call_observer.ObservedContent), metadata_tags = Optional(videos_observer.MetadataTags), close = Function({  }, {  }) }
--: OpenedVideoComposition = { video = videos_observer.VideoComposition, list_decoding_problems = Function({ results.ResultCallback(results.ListPage(open_media.DecodingProblem)) }, { results.Operation }), create_player = Optional(Function({  }, { composition_player.CompositionPlayer })), close = Function({  }, {  }) }
--: OpenedImageComposition_close = { does = "open_media.OpenedImageComposition.close", on = OpenedImageComposition }
--: ImageOpener_open_image = { does = "open_media.ImageOpener.open_image", on = open_media.ImageOpener, given = file.File, result = Optional(results.Result(call_observer.ObservedWithDataLosses(OpenedImageComposition))) }
--: OpenedVideoComposition_list_decoding_problems = { does = "open_media.OpenedVideoComposition.list_decoding_problems", on = OpenedVideoComposition, part = Number, result = Optional(results.Result(call_observer.ObservedListPage(open_media.DecodingProblem))) }
--: OpenedVideoComposition_create_player = { does = "open_media.OpenedVideoComposition.create_player", on = OpenedVideoComposition, answer = Optional(call_observer.ReturnValue(composition_player.CompositionPlayer)) }
--: OpenedVideoComposition_close = { does = "open_media.OpenedVideoComposition.close", on = OpenedVideoComposition }
--: VideoOpener_open_video = { does = "open_media.VideoOpener.open_video", on = open_media.VideoOpener, given = file.File, result = Optional(results.Result(call_observer.ObservedWithDataLosses(OpenedVideoComposition))) }
--: Call = OneOf(OpenedImageComposition_close, ImageOpener_open_image, OpenedVideoComposition_list_decoding_problems, OpenedVideoComposition_create_player, OpenedVideoComposition_close, VideoOpener_open_video, images_observer.Call, sounds_observer.Call, videos_observer.SubtitleSource_read_lines, composition_player_observer.CompositionPlayer_get_snapshot, composition_player_observer.CompositionPlayer_play, composition_player_observer.CompositionPlayer_pause, composition_player_observer.CompositionPlayer_seek_to, composition_player_observer.CompositionPlayer_scrub_to, composition_player_observer.CompositionPlayer_step_frames, composition_player_observer.CompositionPlayer_set_speed, composition_player_observer.CompositionPlayer_set_volume, composition_player_observer.CompositionPlayer_select_sound_track, composition_player_observer.CompositionPlayer_select_subtitle_track, composition_player_observer.CompositionPlayer_close, property_observer.Call, file_observer.FileContentWriter_write, file_observer.FileContentWriter_finish, file_observer.FileContentWriter_cancel, file_observer.File_read, file_observer.File_read_part, file_observer.File_replace, file_observer.File_replace_in_chunks, file_observer.File_set_is_program, file_observer.File_set_changed_at, file_observer.File_delete_everywhere, file_observer.File_list_properties, file_observer.File_set_property, file_observer.File_add_another_property, file_observer.File_remove_property)
--: Watcher = { began = call_observer.CallStartedCallback(Call), keeps_content = Optional(Function({ Place }, { Boolean })) }
--: Visitor = { OpenedImageComposition = Optional(Function({ OpenedImageComposition }, {})), ImageOpener = Optional(Function({ open_media.ImageOpener }, {})), OpenedVideoComposition = Optional(Function({ OpenedVideoComposition }, {})), VideoOpener = Optional(Function({ open_media.VideoOpener }, {})), MediaImageSource = Optional(Function({ images.MediaImageSource }, {})), SoundSource = Optional(Function({ sounds.SoundSource }, {})), SubtitleSource = Optional(Function({ videos.SubtitleSource }, {})), CompositionPlayer = Optional(Function({ composition_player.CompositionPlayer }, {})), UnreadText = Optional(Function({ property.UnreadText }, {})), FileContentWriter = Optional(Function({ file.FileContentWriter }, {})), File = Optional(Function({ file.File }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- By wrapper, the original object, which unwrap() returns.
local OpenedImageComposition_originals = weak_map() --: is(OpenedImageComposition_originals, Map(open_media.OpenedImageComposition, open_media.OpenedImageComposition))
local ImageOpener_originals = weak_map() --: is(ImageOpener_originals, Map(open_media.ImageOpener, open_media.ImageOpener))
local OpenedVideoComposition_originals = weak_map() --: is(OpenedVideoComposition_originals, Map(open_media.OpenedVideoComposition, open_media.OpenedVideoComposition))
local VideoOpener_originals = weak_map() --: is(VideoOpener_originals, Map(open_media.VideoOpener, open_media.VideoOpener))
local OpenedImageComposition_whole = weak_map() --: is(OpenedImageComposition_whole, Map(OpenedImageComposition, open_media.OpenedImageComposition))
local OpenedVideoComposition_whole = weak_map() --: is(OpenedVideoComposition_whole, Map(OpenedVideoComposition, open_media.OpenedVideoComposition))

local function keeps(watcher, place)
	--: is(watcher, Watcher)
	--: is(place, Place)
	--: returns(Boolean)
	local keeps_content = watcher.keeps_content
	return keeps_content ~= nil and keeps_content(place)
end

local function pixel_buffer_watcher(watcher)
	--: is(watcher, Watcher)
	--: returns(pixel_buffer_observer.Watcher)
	return { keeps_content = watcher.keeps_content }
end

local function animated_values_watcher(watcher)
	--: is(watcher, Watcher)
	--: returns(animated_values_observer.Watcher)
	return {  }
end

local function formulas_watcher(watcher)
	--: is(watcher, Watcher)
	--: returns(formulas_observer.Watcher)
	return {  }
end

local function images_watcher(watcher)
	--: is(watcher, Watcher)
	--: returns(images_observer.Watcher)
	return { began = watcher.began, keeps_content = watcher.keeps_content }
end
local function images_visitor(visitor)
	--: is(visitor, Visitor)
	--: returns(images_observer.Visitor)
	return { MediaImageSource = visitor.MediaImageSource }
end
local function walk_images_ImageComposition(value, visitor)
	--: is(value, images_observer.ImageComposition)
	--: is(visitor, Visitor)
	--: returns()
	images_observer.walks.ImageComposition(value, images_visitor(visitor))
end
local function kind_images_ImageComposition(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(images.ImageComposition, images_observer.ImageComposition))
	return images_observer.kinds.ImageComposition(images_watcher(watcher))
end

local function sounds_watcher(watcher)
	--: is(watcher, Watcher)
	--: returns(sounds_observer.Watcher)
	return { began = watcher.began, keeps_content = watcher.keeps_content }
end
local function sounds_visitor(visitor)
	--: is(visitor, Visitor)
	--: returns(sounds_observer.Visitor)
	return { SoundSource = visitor.SoundSource }
end

local function videos_watcher(watcher)
	--: is(watcher, Watcher)
	--: returns(videos_observer.Watcher)
	return { began = watcher.began, keeps_content = watcher.keeps_content }
end
local function videos_visitor(visitor)
	--: is(visitor, Visitor)
	--: returns(videos_observer.Visitor)
	return { MediaImageSource = visitor.MediaImageSource, SoundSource = visitor.SoundSource, SubtitleSource = visitor.SubtitleSource }
end
local function kind_videos_MetadataTags(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(videos.MetadataTags, videos_observer.MetadataTags))
	return videos_observer.kinds.MetadataTags(videos_watcher(watcher))
end
local function walk_videos_VideoComposition(value, visitor)
	--: is(value, videos_observer.VideoComposition)
	--: is(visitor, Visitor)
	--: returns()
	videos_observer.walks.VideoComposition(value, videos_visitor(visitor))
end
local function kind_videos_VideoComposition(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(videos.VideoComposition, videos_observer.VideoComposition))
	return videos_observer.kinds.VideoComposition(videos_watcher(watcher))
end

local function composition_player_watcher(watcher)
	--: is(watcher, Watcher)
	--: returns(composition_player_observer.Watcher)
	return { began = watcher.began, keeps_content = watcher.keeps_content }
end
local function composition_player_visitor(visitor)
	--: is(visitor, Visitor)
	--: returns(composition_player_observer.Visitor)
	return { MediaImageSource = visitor.MediaImageSource, SoundSource = visitor.SoundSource, SubtitleSource = visitor.SubtitleSource, CompositionPlayer = visitor.CompositionPlayer }
end
local function walk_composition_player_CompositionPlayer(value, visitor)
	--: is(value, composition_player.CompositionPlayer)
	--: is(visitor, Visitor)
	--: returns()
	composition_player_observer.walks.CompositionPlayer(value, composition_player_visitor(visitor))
end
local function kind_composition_player_CompositionPlayer(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(composition_player.CompositionPlayer, composition_player.CompositionPlayer))
	return composition_player_observer.kinds.CompositionPlayer(composition_player_watcher(watcher))
end

local function property_watcher(watcher)
	--: is(watcher, Watcher)
	--: returns(property_observer.Watcher)
	return { began = watcher.began, keeps_content = watcher.keeps_content }
end
local function property_visitor(visitor)
	--: is(visitor, Visitor)
	--: returns(property_observer.Visitor)
	return { UnreadText = visitor.UnreadText }
end

local function file_watcher(watcher)
	--: is(watcher, Watcher)
	--: returns(file_observer.Watcher)
	return { began = watcher.began, keeps_content = watcher.keeps_content }
end
local function file_visitor(visitor)
	--: is(visitor, Visitor)
	--: returns(file_observer.Visitor)
	return { UnreadText = visitor.UnreadText, FileContentWriter = visitor.FileContentWriter, File = visitor.File }
end
local function walk_file_File(value, visitor)
	--: is(value, file.File)
	--: is(visitor, Visitor)
	--: returns()
	file_observer.walks.File(value, file_visitor(visitor))
end
local function kind_file_File(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(file.File, file.File))
	return file_observer.kinds.File(file_watcher(watcher))
end

function kinds.OpenedImageComposition(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(open_media.OpenedImageComposition, OpenedImageComposition))
	local function create_observed_value(value)
		--: is(value, open_media.OpenedImageComposition)
		--: returns(OpenedImageComposition)
		local own = { image = kind_images_ImageComposition(watcher).create_observed_value(value.image), icc_profile = call_observer.create_optional_wrapper(call_observer.create_content_wrapper(keeps(watcher, "OpenedImageComposition.icc_profile"))).create_observed_value(value.icc_profile), exif = call_observer.create_optional_wrapper(call_observer.create_content_wrapper(keeps(watcher, "OpenedImageComposition.exif"))).create_observed_value(value.exif), metadata_tags = call_observer.create_optional_wrapper(kind_videos_MetadataTags(watcher)).create_observed_value(value.metadata_tags), close = value.close } --: is(own, OpenedImageComposition)
		if keeps(watcher, "FontContent.content") and keeps(watcher, "MetadataTags") and keeps(watcher, "OpenedImageComposition.exif") and keeps(watcher, "OpenedImageComposition.icc_profile") and keeps(watcher, "SvgImage.content") and keeps(watcher, "TextImage.text") then OpenedImageComposition_whole[own] = value end
		return own
	end
	local function unwrap(value)
		--: is(value, open_media.OpenedImageComposition)
		--: returns(open_media.OpenedImageComposition)
		return OpenedImageComposition_originals[value] or value
	end
	local function wrap(value)
		--: is(value, open_media.OpenedImageComposition)
		--: returns(open_media.OpenedImageComposition)
		local own_close = value.close
		local kept = {} --: is(kept, List(open_media.OpenedImageComposition))
		local function on() return create_observed_value(kept[1] or value) end
		local wrapped = {
			image = kind_images_ImageComposition(watcher).wrap(value.image),
			icc_profile = value.icc_profile,
			exif = value.exif,
			metadata_tags = value.metadata_tags,
			close = function()
			local call = { does = "open_media.OpenedImageComposition.close", on = on() } --: is(call, OpenedImageComposition_close)
			watcher.began(call)
			own_close()
		end,
		} --: is(wrapped, open_media.OpenedImageComposition)
		kept[1] = wrapped
		OpenedImageComposition_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.OpenedImageComposition(value)
	--: is(value, OpenedImageComposition)
	--: returns(String)
	return call_observer.format_record("OpenedImageComposition", call_observer.format_field("image", images_observer.texts.ImageComposition(value.image)) .. call_observer.format_field("icc_profile", call_observer.create_optional_formatter(call_observer.text_from_content)(value.icc_profile)) .. call_observer.format_field("exif", call_observer.create_optional_formatter(call_observer.text_from_content)(value.exif)) .. call_observer.format_field("metadata_tags", call_observer.create_optional_formatter(videos_observer.texts.MetadataTags)(value.metadata_tags)))
end
function walks.OpenedImageComposition(value, visitor)
	--: is(value, OpenedImageComposition)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.OpenedImageComposition
	if take then take(value) end
	walk_images_ImageComposition(value.image, visitor)
end

function kinds.ImageOpener(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(open_media.ImageOpener, open_media.ImageOpener))
	local function unwrap(value)
		--: is(value, open_media.ImageOpener)
		--: returns(open_media.ImageOpener)
		return ImageOpener_originals[value] or value
	end
	local function wrap(value)
		--: is(value, open_media.ImageOpener)
		--: returns(open_media.ImageOpener)
		local own_open_image = value.open_image
		local kept = {} --: is(kept, List(open_media.ImageOpener))
		local function on() return kept[1] or value end
		local wrapped = {
			open_image = function(given, told)
			local given_noted = kind_file_File(watcher).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_open_image(kind_file_File(watcher).unwrap(given), own_told) end, call_observer.create_with_data_losses_wrapper(kinds.OpenedImageComposition(watcher)), watcher.began, function(result)
				local call = { does = "open_media.ImageOpener.open_image", on = on(), given = given_noted, result = result } --: is(call, ImageOpener_open_image)
				return call
			end)(told)
		end,
		} --: is(wrapped, open_media.ImageOpener)
		kept[1] = wrapped
		ImageOpener_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.ImageOpener(_)
	--: is(_, open_media.ImageOpener)
	--: returns(String)
	return "ImageOpener"
end
function walks.ImageOpener(value, visitor)
	--: is(value, open_media.ImageOpener)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.ImageOpener
	if take then take(value) end
end

function kinds.DecodingProblem(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(open_media.DecodingProblem, open_media.DecodingProblem))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.DecodingProblem(value)
	--: is(value, open_media.DecodingProblem)
	--: returns(String)
	return call_observer.format_record("DecodingProblem", call_observer.format_field("position_seconds", call_observer.create_optional_formatter(call_observer.text_from_number)(value.position_seconds)) .. call_observer.format_field("error_message", call_observer.quote_text(value.error_message)))
end

function kinds.OpenedVideoComposition(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(open_media.OpenedVideoComposition, OpenedVideoComposition))
	local function create_observed_value(value)
		--: is(value, open_media.OpenedVideoComposition)
		--: returns(OpenedVideoComposition)
		local own = { video = kind_videos_VideoComposition(watcher).create_observed_value(value.video), list_decoding_problems = value.list_decoding_problems, create_player = value.create_player, close = value.close } --: is(own, OpenedVideoComposition)
		if keeps(watcher, "FontContent.content") and keeps(watcher, "MetadataTags") and keeps(watcher, "SubtitleLine.text") and keeps(watcher, "SvgImage.content") and keeps(watcher, "TextImage.text") then OpenedVideoComposition_whole[own] = value end
		return own
	end
	local function unwrap(value)
		--: is(value, open_media.OpenedVideoComposition)
		--: returns(open_media.OpenedVideoComposition)
		return OpenedVideoComposition_originals[value] or value
	end
	local function wrap(value)
		--: is(value, open_media.OpenedVideoComposition)
		--: returns(open_media.OpenedVideoComposition)
		local own_list_decoding_problems = value.list_decoding_problems
		local own_create_player = value.create_player
		local own_close = value.close
		local kept = {} --: is(kept, List(open_media.OpenedVideoComposition))
		local function on() return create_observed_value(kept[1] or value) end
		local wrapped = {
			video = kind_videos_VideoComposition(watcher).wrap(value.video),
			list_decoding_problems = call_observer.wrap_list_function(own_list_decoding_problems, kinds.DecodingProblem(watcher), watcher.began, function(part, result)
				local call = { does = "open_media.OpenedVideoComposition.list_decoding_problems", on = on(), part = part, result = result } --: is(call, OpenedVideoComposition_list_decoding_problems)
				return call
			end, 1),
			create_player = own_create_player and function()
			return call_observer.wrap_sync_function(function() return own_create_player() end, kind_composition_player_CompositionPlayer(watcher), watcher.began, function(answer)
				local call = { does = "open_media.OpenedVideoComposition.create_player", on = on(), answer = answer } --: is(call, OpenedVideoComposition_create_player)
				return call
			end)()
		end or nil,
			close = function()
			local call = { does = "open_media.OpenedVideoComposition.close", on = on() } --: is(call, OpenedVideoComposition_close)
			watcher.began(call)
			own_close()
		end,
		} --: is(wrapped, open_media.OpenedVideoComposition)
		kept[1] = wrapped
		OpenedVideoComposition_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.OpenedVideoComposition(value)
	--: is(value, OpenedVideoComposition)
	--: returns(String)
	return call_observer.format_record("OpenedVideoComposition", call_observer.format_field("video", videos_observer.texts.VideoComposition(value.video)))
end
function walks.OpenedVideoComposition(value, visitor)
	--: is(value, OpenedVideoComposition)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.OpenedVideoComposition
	if take then take(value) end
	walk_videos_VideoComposition(value.video, visitor)
end

function kinds.VideoOpener(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(open_media.VideoOpener, open_media.VideoOpener))
	local function unwrap(value)
		--: is(value, open_media.VideoOpener)
		--: returns(open_media.VideoOpener)
		return VideoOpener_originals[value] or value
	end
	local function wrap(value)
		--: is(value, open_media.VideoOpener)
		--: returns(open_media.VideoOpener)
		local own_open_video = value.open_video
		local kept = {} --: is(kept, List(open_media.VideoOpener))
		local function on() return kept[1] or value end
		local wrapped = {
			open_video = function(given, told)
			local given_noted = kind_file_File(watcher).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_open_video(kind_file_File(watcher).unwrap(given), own_told) end, call_observer.create_with_data_losses_wrapper(kinds.OpenedVideoComposition(watcher)), watcher.began, function(result)
				local call = { does = "open_media.VideoOpener.open_video", on = on(), given = given_noted, result = result } --: is(call, VideoOpener_open_video)
				return call
			end)(told)
		end,
		} --: is(wrapped, open_media.VideoOpener)
		kept[1] = wrapped
		VideoOpener_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.VideoOpener(_)
	--: is(_, open_media.VideoOpener)
	--: returns(String)
	return "VideoOpener"
end
function walks.VideoOpener(value, visitor)
	--: is(value, open_media.VideoOpener)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.VideoOpener
	if take then take(value) end
end

function M.OpenedImageComposition(value, watcher)
	--: is(value, open_media.OpenedImageComposition)
	--: is(watcher, Watcher)
	--: returns(open_media.OpenedImageComposition)
	return kinds.OpenedImageComposition(watcher).wrap(value)
end

function M.ImageOpener(value, watcher)
	--: is(value, open_media.ImageOpener)
	--: is(watcher, Watcher)
	--: returns(open_media.ImageOpener)
	return kinds.ImageOpener(watcher).wrap(value)
end

function M.OpenedVideoComposition(value, watcher)
	--: is(value, open_media.OpenedVideoComposition)
	--: is(watcher, Watcher)
	--: returns(open_media.OpenedVideoComposition)
	return kinds.OpenedVideoComposition(watcher).wrap(value)
end

function M.VideoOpener(value, watcher)
	--: is(value, open_media.VideoOpener)
	--: is(watcher, Watcher)
	--: returns(open_media.VideoOpener)
	return kinds.VideoOpener(watcher).wrap(value)
end

function M.whole_OpenedImageComposition(value)
	--: is(value, OpenedImageComposition)
	--: returns(Optional(open_media.OpenedImageComposition))
	return OpenedImageComposition_whole[value]
end

function M.whole_OpenedVideoComposition(value)
	--: is(value, OpenedVideoComposition)
	--: returns(Optional(open_media.OpenedVideoComposition))
	return OpenedVideoComposition_whole[value]
end

function M.visit(call, visitor)
	--: is(call, Call)
	--: is(visitor, Visitor)
	--: returns()
	if call.does == "images.MediaImageSource.read_image" then
		images_observer.visit(call, images_visitor(visitor))
	elseif call.does == "sounds.SoundSource.read_samples" then
		sounds_observer.visit(call, sounds_visitor(visitor))
	elseif call.does == "videos.SubtitleSource.read_lines" then
		videos_observer.visit(call, videos_visitor(visitor))
	elseif call.does == "composition_player.CompositionPlayer.get_snapshot" then
		composition_player_observer.visit(call, composition_player_visitor(visitor))
	elseif call.does == "composition_player.CompositionPlayer.play" then
		composition_player_observer.visit(call, composition_player_visitor(visitor))
	elseif call.does == "composition_player.CompositionPlayer.pause" then
		composition_player_observer.visit(call, composition_player_visitor(visitor))
	elseif call.does == "composition_player.CompositionPlayer.seek_to" then
		composition_player_observer.visit(call, composition_player_visitor(visitor))
	elseif call.does == "composition_player.CompositionPlayer.scrub_to" then
		composition_player_observer.visit(call, composition_player_visitor(visitor))
	elseif call.does == "composition_player.CompositionPlayer.step_frames" then
		composition_player_observer.visit(call, composition_player_visitor(visitor))
	elseif call.does == "composition_player.CompositionPlayer.set_speed" then
		composition_player_observer.visit(call, composition_player_visitor(visitor))
	elseif call.does == "composition_player.CompositionPlayer.set_volume" then
		composition_player_observer.visit(call, composition_player_visitor(visitor))
	elseif call.does == "composition_player.CompositionPlayer.select_sound_track" then
		composition_player_observer.visit(call, composition_player_visitor(visitor))
	elseif call.does == "composition_player.CompositionPlayer.select_subtitle_track" then
		composition_player_observer.visit(call, composition_player_visitor(visitor))
	elseif call.does == "composition_player.CompositionPlayer.close" then
		composition_player_observer.visit(call, composition_player_visitor(visitor))
	elseif call.does == "property.UnreadText.read" then
		property_observer.visit(call, property_visitor(visitor))
	elseif call.does == "file.FileContentWriter.write" then
		file_observer.visit(call, file_visitor(visitor))
	elseif call.does == "file.FileContentWriter.finish" then
		file_observer.visit(call, file_visitor(visitor))
	elseif call.does == "file.FileContentWriter.cancel" then
		file_observer.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.read" then
		file_observer.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.read_part" then
		file_observer.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.replace" then
		file_observer.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.replace_in_chunks" then
		file_observer.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.set_is_program" then
		file_observer.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.set_changed_at" then
		file_observer.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.delete_everywhere" then
		file_observer.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.list_properties" then
		file_observer.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.set_property" then
		file_observer.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.add_another_property" then
		file_observer.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.remove_property" then
		file_observer.visit(call, file_visitor(visitor))
	elseif call.does == "open_media.OpenedImageComposition.close" then
		walks.OpenedImageComposition(call.on, visitor)
	elseif call.does == "open_media.ImageOpener.open_image" then
		walks.ImageOpener(call.on, visitor)
		walk_file_File(call.given, visitor)
		call_observer.walk_result(call_observer.walk_with_data_losses(walks.OpenedImageComposition))(call.result, visitor)
	elseif call.does == "open_media.OpenedVideoComposition.list_decoding_problems" then
		walks.OpenedVideoComposition(call.on, visitor)
	elseif call.does == "open_media.OpenedVideoComposition.create_player" then
		walks.OpenedVideoComposition(call.on, visitor)
		call_observer.walk_return_value(walk_composition_player_CompositionPlayer)(call.answer, visitor)
	elseif call.does == "open_media.OpenedVideoComposition.close" then
		walks.OpenedVideoComposition(call.on, visitor)
	else
		walks.VideoOpener(call.on, visitor)
		walk_file_File(call.given, visitor)
		call_observer.walk_result(call_observer.walk_with_data_losses(walks.OpenedVideoComposition))(call.result, visitor)
	end
end

function M.to_text(call)
	--: is(call, Call)
	--: returns(String)
	if call.does == "images.MediaImageSource.read_image" then
		return images_observer.to_text(call)
	elseif call.does == "sounds.SoundSource.read_samples" then
		return sounds_observer.to_text(call)
	elseif call.does == "videos.SubtitleSource.read_lines" then
		return videos_observer.to_text(call)
	elseif call.does == "composition_player.CompositionPlayer.get_snapshot" then
		return composition_player_observer.to_text(call)
	elseif call.does == "composition_player.CompositionPlayer.play" then
		return composition_player_observer.to_text(call)
	elseif call.does == "composition_player.CompositionPlayer.pause" then
		return composition_player_observer.to_text(call)
	elseif call.does == "composition_player.CompositionPlayer.seek_to" then
		return composition_player_observer.to_text(call)
	elseif call.does == "composition_player.CompositionPlayer.scrub_to" then
		return composition_player_observer.to_text(call)
	elseif call.does == "composition_player.CompositionPlayer.step_frames" then
		return composition_player_observer.to_text(call)
	elseif call.does == "composition_player.CompositionPlayer.set_speed" then
		return composition_player_observer.to_text(call)
	elseif call.does == "composition_player.CompositionPlayer.set_volume" then
		return composition_player_observer.to_text(call)
	elseif call.does == "composition_player.CompositionPlayer.select_sound_track" then
		return composition_player_observer.to_text(call)
	elseif call.does == "composition_player.CompositionPlayer.select_subtitle_track" then
		return composition_player_observer.to_text(call)
	elseif call.does == "composition_player.CompositionPlayer.close" then
		return composition_player_observer.to_text(call)
	elseif call.does == "property.UnreadText.read" then
		return property_observer.to_text(call)
	elseif call.does == "file.FileContentWriter.write" then
		return file_observer.to_text(call)
	elseif call.does == "file.FileContentWriter.finish" then
		return file_observer.to_text(call)
	elseif call.does == "file.FileContentWriter.cancel" then
		return file_observer.to_text(call)
	elseif call.does == "file.File.read" then
		return file_observer.to_text(call)
	elseif call.does == "file.File.read_part" then
		return file_observer.to_text(call)
	elseif call.does == "file.File.replace" then
		return file_observer.to_text(call)
	elseif call.does == "file.File.replace_in_chunks" then
		return file_observer.to_text(call)
	elseif call.does == "file.File.set_is_program" then
		return file_observer.to_text(call)
	elseif call.does == "file.File.set_changed_at" then
		return file_observer.to_text(call)
	elseif call.does == "file.File.delete_everywhere" then
		return file_observer.to_text(call)
	elseif call.does == "file.File.list_properties" then
		return file_observer.to_text(call)
	elseif call.does == "file.File.set_property" then
		return file_observer.to_text(call)
	elseif call.does == "file.File.add_another_property" then
		return file_observer.to_text(call)
	elseif call.does == "file.File.remove_property" then
		return file_observer.to_text(call)
	elseif call.does == "open_media.OpenedImageComposition.close" then
		return texts.OpenedImageComposition(call.on) .. ": close" .. "()"
	elseif call.does == "open_media.ImageOpener.open_image" then
		return texts.ImageOpener(call.on) .. ": open_image(" .. file_observer.texts.File(call.given) .. ")" .. call_observer.create_result_formatter(call_observer.create_with_data_losses_formatter(texts.OpenedImageComposition))(call.result)
	elseif call.does == "open_media.OpenedVideoComposition.list_decoding_problems" then
		return texts.OpenedVideoComposition(call.on) .. ": list_decoding_problems(part " .. call.part .. ")" .. call_observer.create_result_formatter(call_observer.create_list_page_formatter(texts.DecodingProblem))(call.result)
	elseif call.does == "open_media.OpenedVideoComposition.create_player" then
		return texts.OpenedVideoComposition(call.on) .. ": create_player" .. "()" .. call_observer.create_return_value_formatter(composition_player_observer.texts.CompositionPlayer)(call.answer)
	elseif call.does == "open_media.OpenedVideoComposition.close" then
		return texts.OpenedVideoComposition(call.on) .. ": close" .. "()"
	else
		return texts.VideoOpener(call.on) .. ": open_video(" .. file_observer.texts.File(call.given) .. ")" .. call_observer.create_result_formatter(call_observer.create_with_data_losses_formatter(texts.OpenedVideoComposition))(call.result)
	end
end

-- For the wrapper modules of interfaces that use these types.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
