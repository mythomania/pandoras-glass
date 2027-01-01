-- From lua/media/media_analysis.lua. Made by lua/watching_from_annotations/write_wrappers.lua: don't change it here.
local media_analysis = require("media.media_analysis")
local results = require("results")
local call_observer = require("call_observer")
local animated_values = require("media.animated_values")
local animated_values_observer = require("media.animated_values_observer")
local formulas = require("media.formulas")
local formulas_observer = require("media.formulas_observer")
local pixel_buffer = require("media.pixel_buffer")
local pixel_buffer_observer = require("media.pixel_buffer_observer")
local images = require("media.images")
local images_observer = require("media.images_observer")
local sounds = require("media.sounds")
local sounds_observer = require("media.sounds_observer")

--: Place = OneOf("FontContent.content", "RgbaImage.rgba_values", "SoundSamples.interleaved_samples", "SvgImage.content", "TextImage.text")
--: BorderSearch = { image = pixel_buffer_observer.RgbaImage, border_color = Optional(pixel_buffer.RgbaColor), tolerance = Number }
--: ImagePair = { first_image = pixel_buffer_observer.RgbaImage, second_image = pixel_buffer_observer.RgbaImage }
--: SoundAnalyzer_find_silence = { does = "media_analysis.SoundAnalyzer.find_silence", on = media_analysis.SoundAnalyzer, given = media_analysis.SilenceSearch, result = Optional(results.Result(List(media_analysis.SilentRange))) }
--: SoundAnalyzer_measure_loudness = { does = "media_analysis.SoundAnalyzer.measure_loudness", on = media_analysis.SoundAnalyzer, given = sounds.SoundSource, result = Optional(results.Result(media_analysis.LoudnessMeasurement)) }
--: ImageAnalyzer_find_content_bounds = { does = "media_analysis.ImageAnalyzer.find_content_bounds", on = media_analysis.ImageAnalyzer, given = BorderSearch, result = Optional(results.Result(media_analysis.BorderSearchResult)) }
--: ImageAnalyzer_measure_similarity = { does = "media_analysis.ImageAnalyzer.measure_similarity", on = media_analysis.ImageAnalyzer, given = ImagePair, result = Optional(results.Result(Number)) }
--: SceneAnalyzer_find_scene_changes = { does = "media_analysis.SceneAnalyzer.find_scene_changes", on = media_analysis.SceneAnalyzer, given = media_analysis.SceneSearch, result = Optional(results.Result(List(media_analysis.SceneChange))) }
--: Call = OneOf(SoundAnalyzer_find_silence, SoundAnalyzer_measure_loudness, ImageAnalyzer_find_content_bounds, ImageAnalyzer_measure_similarity, SceneAnalyzer_find_scene_changes, images_observer.Call, sounds_observer.Call)
--: Watcher = { began = call_observer.CallStartedCallback(Call), keeps_content = Optional(Function({ Place }, { Boolean })) }
--: Visitor = { SoundAnalyzer = Optional(Function({ media_analysis.SoundAnalyzer }, {})), ImageAnalyzer = Optional(Function({ media_analysis.ImageAnalyzer }, {})), SceneAnalyzer = Optional(Function({ media_analysis.SceneAnalyzer }, {})), MediaImageSource = Optional(Function({ images.MediaImageSource }, {})), SoundSource = Optional(Function({ sounds.SoundSource }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- By wrapper, the original object, which unwrap() returns.
local SoundAnalyzer_originals = weak_map() --: is(SoundAnalyzer_originals, Map(media_analysis.SoundAnalyzer, media_analysis.SoundAnalyzer))
local ImageAnalyzer_originals = weak_map() --: is(ImageAnalyzer_originals, Map(media_analysis.ImageAnalyzer, media_analysis.ImageAnalyzer))
local SceneAnalyzer_originals = weak_map() --: is(SceneAnalyzer_originals, Map(media_analysis.SceneAnalyzer, media_analysis.SceneAnalyzer))

local function keeps(watcher, place)
	--: is(watcher, Watcher)
	--: is(place, Place)
	--: returns(Boolean)
	local keeps_content = watcher.keeps_content
	return keeps_content ~= nil and keeps_content(place)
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

local function pixel_buffer_watcher(watcher)
	--: is(watcher, Watcher)
	--: returns(pixel_buffer_observer.Watcher)
	return { keeps_content = watcher.keeps_content }
end
local function kind_pixel_buffer_ImageBounds(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(pixel_buffer.ImageBounds, pixel_buffer.ImageBounds))
	return pixel_buffer_observer.kinds.ImageBounds(pixel_buffer_watcher(watcher))
end
local function kind_pixel_buffer_RgbaImage(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(pixel_buffer.RgbaImage, pixel_buffer_observer.RgbaImage))
	return pixel_buffer_observer.kinds.RgbaImage(pixel_buffer_watcher(watcher))
end
local function kind_pixel_buffer_RgbaColor(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(pixel_buffer.RgbaColor, pixel_buffer.RgbaColor))
	return pixel_buffer_observer.kinds.RgbaColor(pixel_buffer_watcher(watcher))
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
local function walk_images_MediaImageSource(value, visitor)
	--: is(value, images.MediaImageSource)
	--: is(visitor, Visitor)
	--: returns()
	images_observer.walks.MediaImageSource(value, images_visitor(visitor))
end
local function kind_images_MediaImageSource(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(images.MediaImageSource, images.MediaImageSource))
	return images_observer.kinds.MediaImageSource(images_watcher(watcher))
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
local function walk_sounds_SoundSource(value, visitor)
	--: is(value, sounds.SoundSource)
	--: is(visitor, Visitor)
	--: returns()
	sounds_observer.walks.SoundSource(value, sounds_visitor(visitor))
end
local function kind_sounds_SoundSource(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(sounds.SoundSource, sounds.SoundSource))
	return sounds_observer.kinds.SoundSource(sounds_watcher(watcher))
end

function kinds.SilentRange(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(media_analysis.SilentRange, media_analysis.SilentRange))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.SilentRange(value)
	--: is(value, media_analysis.SilentRange)
	--: returns(String)
	return call_observer.format_record("SilentRange", call_observer.format_field("start_seconds", call_observer.text_from_number(value.start_seconds)) .. call_observer.format_field("duration_seconds", call_observer.text_from_number(value.duration_seconds)))
end

function kinds.SilenceSearch(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(media_analysis.SilenceSearch, media_analysis.SilenceSearch))
	local function unwrap(value)
		--: is(value, media_analysis.SilenceSearch)
		--: returns(media_analysis.SilenceSearch)
		return { source = kind_sounds_SoundSource(watcher).unwrap(value.source), max_amplitude = value.max_amplitude, min_duration_seconds = value.min_duration_seconds }
	end
	local function wrap(value)
		--: is(value, media_analysis.SilenceSearch)
		--: returns(media_analysis.SilenceSearch)
		return {
			source = kind_sounds_SoundSource(watcher).wrap(value.source),
			max_amplitude = value.max_amplitude,
			min_duration_seconds = value.min_duration_seconds,
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.SilenceSearch(value)
	--: is(value, media_analysis.SilenceSearch)
	--: returns(String)
	return call_observer.format_record("SilenceSearch", call_observer.format_field("source", sounds_observer.texts.SoundSource(value.source)) .. call_observer.format_field("max_amplitude", call_observer.text_from_number(value.max_amplitude)) .. call_observer.format_field("min_duration_seconds", call_observer.text_from_number(value.min_duration_seconds)))
end
function walks.SilenceSearch(value, visitor)
	--: is(value, media_analysis.SilenceSearch)
	--: is(visitor, Visitor)
	--: returns()
	walk_sounds_SoundSource(value.source, visitor)
end

function kinds.LoudnessMeasurement(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(media_analysis.LoudnessMeasurement, media_analysis.LoudnessMeasurement))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.LoudnessMeasurement(value)
	--: is(value, media_analysis.LoudnessMeasurement)
	--: returns(String)
	return call_observer.format_record("LoudnessMeasurement", call_observer.format_field("integrated_lufs", call_observer.create_optional_formatter(call_observer.text_from_number)(value.integrated_lufs)) .. call_observer.format_field("peak_amplitude", call_observer.text_from_number(value.peak_amplitude)))
end

function kinds.SoundAnalyzer(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(media_analysis.SoundAnalyzer, media_analysis.SoundAnalyzer))
	local function unwrap(value)
		--: is(value, media_analysis.SoundAnalyzer)
		--: returns(media_analysis.SoundAnalyzer)
		return SoundAnalyzer_originals[value] or value
	end
	local function wrap(value)
		--: is(value, media_analysis.SoundAnalyzer)
		--: returns(media_analysis.SoundAnalyzer)
		local own_find_silence = value.find_silence
		local own_measure_loudness = value.measure_loudness
		local kept = {} --: is(kept, List(media_analysis.SoundAnalyzer))
		local function on() return kept[1] or value end
		local wrapped = {
			name = value.name,
			max_error_seconds = value.max_error_seconds,
			max_error_decibels = value.max_error_decibels,
			find_silence = function(given, told)
			local given_noted = kinds.SilenceSearch(watcher).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_find_silence(kinds.SilenceSearch(watcher).unwrap(given), own_told) end, call_observer.create_list_wrapper(kinds.SilentRange(watcher)), watcher.began, function(result)
				local call = { does = "media_analysis.SoundAnalyzer.find_silence", on = on(), given = given_noted, result = result } --: is(call, SoundAnalyzer_find_silence)
				return call
			end)(told)
		end,
			measure_loudness = function(given, told)
			local given_noted = kind_sounds_SoundSource(watcher).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_measure_loudness(kind_sounds_SoundSource(watcher).unwrap(given), own_told) end, kinds.LoudnessMeasurement(watcher), watcher.began, function(result)
				local call = { does = "media_analysis.SoundAnalyzer.measure_loudness", on = on(), given = given_noted, result = result } --: is(call, SoundAnalyzer_measure_loudness)
				return call
			end)(told)
		end,
		} --: is(wrapped, media_analysis.SoundAnalyzer)
		kept[1] = wrapped
		SoundAnalyzer_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.SoundAnalyzer(value)
	--: is(value, media_analysis.SoundAnalyzer)
	--: returns(String)
	return call_observer.format_record("SoundAnalyzer", call_observer.format_field("name", call_observer.quote_text(value.name)) .. call_observer.format_field("max_error_seconds", call_observer.text_from_number(value.max_error_seconds)) .. call_observer.format_field("max_error_decibels", call_observer.text_from_number(value.max_error_decibels)))
end
function walks.SoundAnalyzer(value, visitor)
	--: is(value, media_analysis.SoundAnalyzer)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.SoundAnalyzer
	if take then take(value) end
end

function kinds.BorderSearch(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(media_analysis.BorderSearch, BorderSearch))
	local function create_observed_value(value)
		--: is(value, media_analysis.BorderSearch)
		--: returns(BorderSearch)
		local own = { image = kind_pixel_buffer_RgbaImage(watcher).create_observed_value(value.image), border_color = value.border_color, tolerance = value.tolerance } --: is(own, BorderSearch)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.BorderSearch(value)
	--: is(value, BorderSearch)
	--: returns(String)
	return call_observer.format_record("BorderSearch", call_observer.format_field("image", pixel_buffer_observer.texts.RgbaImage(value.image)) .. call_observer.format_field("border_color", call_observer.create_optional_formatter(pixel_buffer_observer.texts.RgbaColor)(value.border_color)) .. call_observer.format_field("tolerance", call_observer.text_from_number(value.tolerance)))
end

function kinds.BorderSearchResult(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(media_analysis.BorderSearchResult, media_analysis.BorderSearchResult))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.BorderSearchResult(value)
	--: is(value, media_analysis.BorderSearchResult)
	--: returns(String)
	return call_observer.format_record("BorderSearchResult", call_observer.format_field("content_bounds", call_observer.create_optional_formatter(pixel_buffer_observer.texts.ImageBounds)(value.content_bounds)))
end

function kinds.ImagePair(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(media_analysis.ImagePair, ImagePair))
	local function create_observed_value(value)
		--: is(value, media_analysis.ImagePair)
		--: returns(ImagePair)
		local own = { first_image = kind_pixel_buffer_RgbaImage(watcher).create_observed_value(value.first_image), second_image = kind_pixel_buffer_RgbaImage(watcher).create_observed_value(value.second_image) } --: is(own, ImagePair)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.ImagePair(value)
	--: is(value, ImagePair)
	--: returns(String)
	return call_observer.format_record("ImagePair", call_observer.format_field("first_image", pixel_buffer_observer.texts.RgbaImage(value.first_image)) .. call_observer.format_field("second_image", pixel_buffer_observer.texts.RgbaImage(value.second_image)))
end

function kinds.ImageAnalyzer(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(media_analysis.ImageAnalyzer, media_analysis.ImageAnalyzer))
	local function unwrap(value)
		--: is(value, media_analysis.ImageAnalyzer)
		--: returns(media_analysis.ImageAnalyzer)
		return ImageAnalyzer_originals[value] or value
	end
	local function wrap(value)
		--: is(value, media_analysis.ImageAnalyzer)
		--: returns(media_analysis.ImageAnalyzer)
		local own_find_content_bounds = value.find_content_bounds
		local own_measure_similarity = value.measure_similarity
		local kept = {} --: is(kept, List(media_analysis.ImageAnalyzer))
		local function on() return kept[1] or value end
		local wrapped = {
			name = value.name,
			max_error = value.max_error,
			find_content_bounds = function(given, told)
			local given_noted = kinds.BorderSearch(watcher).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_find_content_bounds(kinds.BorderSearch(watcher).unwrap(given), own_told) end, kinds.BorderSearchResult(watcher), watcher.began, function(result)
				local call = { does = "media_analysis.ImageAnalyzer.find_content_bounds", on = on(), given = given_noted, result = result } --: is(call, ImageAnalyzer_find_content_bounds)
				return call
			end)(told)
		end,
			measure_similarity = function(given, told)
			local given_noted = kinds.ImagePair(watcher).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_measure_similarity(kinds.ImagePair(watcher).unwrap(given), own_told) end, call_observer.number_wrapper, watcher.began, function(result)
				local call = { does = "media_analysis.ImageAnalyzer.measure_similarity", on = on(), given = given_noted, result = result } --: is(call, ImageAnalyzer_measure_similarity)
				return call
			end)(told)
		end,
		} --: is(wrapped, media_analysis.ImageAnalyzer)
		kept[1] = wrapped
		ImageAnalyzer_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.ImageAnalyzer(value)
	--: is(value, media_analysis.ImageAnalyzer)
	--: returns(String)
	return call_observer.format_record("ImageAnalyzer", call_observer.format_field("name", call_observer.quote_text(value.name)) .. call_observer.format_field("max_error", call_observer.text_from_number(value.max_error)))
end
function walks.ImageAnalyzer(value, visitor)
	--: is(value, media_analysis.ImageAnalyzer)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.ImageAnalyzer
	if take then take(value) end
end

function kinds.SceneChange(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(media_analysis.SceneChange, media_analysis.SceneChange))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.SceneChange(value)
	--: is(value, media_analysis.SceneChange)
	--: returns(String)
	return call_observer.format_record("SceneChange", call_observer.format_field("at_seconds", call_observer.text_from_number(value.at_seconds)) .. call_observer.format_field("difference", call_observer.text_from_number(value.difference)))
end

function kinds.SceneSearch(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(media_analysis.SceneSearch, media_analysis.SceneSearch))
	local function unwrap(value)
		--: is(value, media_analysis.SceneSearch)
		--: returns(media_analysis.SceneSearch)
		return { source = kind_images_MediaImageSource(watcher).unwrap(value.source), min_difference = value.min_difference, frames_per_second = value.frames_per_second }
	end
	local function wrap(value)
		--: is(value, media_analysis.SceneSearch)
		--: returns(media_analysis.SceneSearch)
		return {
			source = kind_images_MediaImageSource(watcher).wrap(value.source),
			min_difference = value.min_difference,
			frames_per_second = value.frames_per_second,
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.SceneSearch(value)
	--: is(value, media_analysis.SceneSearch)
	--: returns(String)
	return call_observer.format_record("SceneSearch", call_observer.format_field("source", images_observer.texts.MediaImageSource(value.source)) .. call_observer.format_field("min_difference", call_observer.text_from_number(value.min_difference)) .. call_observer.format_field("frames_per_second", call_observer.text_from_number(value.frames_per_second)))
end
function walks.SceneSearch(value, visitor)
	--: is(value, media_analysis.SceneSearch)
	--: is(visitor, Visitor)
	--: returns()
	walk_images_MediaImageSource(value.source, visitor)
end

function kinds.SceneAnalyzer(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(media_analysis.SceneAnalyzer, media_analysis.SceneAnalyzer))
	local function unwrap(value)
		--: is(value, media_analysis.SceneAnalyzer)
		--: returns(media_analysis.SceneAnalyzer)
		return SceneAnalyzer_originals[value] or value
	end
	local function wrap(value)
		--: is(value, media_analysis.SceneAnalyzer)
		--: returns(media_analysis.SceneAnalyzer)
		local own_find_scene_changes = value.find_scene_changes
		local kept = {} --: is(kept, List(media_analysis.SceneAnalyzer))
		local function on() return kept[1] or value end
		local wrapped = {
			name = value.name,
			max_error = value.max_error,
			find_scene_changes = function(given, told)
			local given_noted = kinds.SceneSearch(watcher).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_find_scene_changes(kinds.SceneSearch(watcher).unwrap(given), own_told) end, call_observer.create_list_wrapper(kinds.SceneChange(watcher)), watcher.began, function(result)
				local call = { does = "media_analysis.SceneAnalyzer.find_scene_changes", on = on(), given = given_noted, result = result } --: is(call, SceneAnalyzer_find_scene_changes)
				return call
			end)(told)
		end,
		} --: is(wrapped, media_analysis.SceneAnalyzer)
		kept[1] = wrapped
		SceneAnalyzer_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.SceneAnalyzer(value)
	--: is(value, media_analysis.SceneAnalyzer)
	--: returns(String)
	return call_observer.format_record("SceneAnalyzer", call_observer.format_field("name", call_observer.quote_text(value.name)) .. call_observer.format_field("max_error", call_observer.text_from_number(value.max_error)))
end
function walks.SceneAnalyzer(value, visitor)
	--: is(value, media_analysis.SceneAnalyzer)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.SceneAnalyzer
	if take then take(value) end
end

function M.SoundAnalyzer(value, watcher)
	--: is(value, media_analysis.SoundAnalyzer)
	--: is(watcher, Watcher)
	--: returns(media_analysis.SoundAnalyzer)
	return kinds.SoundAnalyzer(watcher).wrap(value)
end

function M.ImageAnalyzer(value, watcher)
	--: is(value, media_analysis.ImageAnalyzer)
	--: is(watcher, Watcher)
	--: returns(media_analysis.ImageAnalyzer)
	return kinds.ImageAnalyzer(watcher).wrap(value)
end

function M.SceneAnalyzer(value, watcher)
	--: is(value, media_analysis.SceneAnalyzer)
	--: is(watcher, Watcher)
	--: returns(media_analysis.SceneAnalyzer)
	return kinds.SceneAnalyzer(watcher).wrap(value)
end

function M.visit(call, visitor)
	--: is(call, Call)
	--: is(visitor, Visitor)
	--: returns()
	if call.does == "images.MediaImageSource.read_image" then
		images_observer.visit(call, images_visitor(visitor))
	elseif call.does == "sounds.SoundSource.read_samples" then
		sounds_observer.visit(call, sounds_visitor(visitor))
	elseif call.does == "media_analysis.SoundAnalyzer.find_silence" then
		walks.SoundAnalyzer(call.on, visitor)
		walks.SilenceSearch(call.given, visitor)
	elseif call.does == "media_analysis.SoundAnalyzer.measure_loudness" then
		walks.SoundAnalyzer(call.on, visitor)
		walk_sounds_SoundSource(call.given, visitor)
	elseif call.does == "media_analysis.ImageAnalyzer.find_content_bounds" then
		walks.ImageAnalyzer(call.on, visitor)
	elseif call.does == "media_analysis.ImageAnalyzer.measure_similarity" then
		walks.ImageAnalyzer(call.on, visitor)
	else
		walks.SceneAnalyzer(call.on, visitor)
		walks.SceneSearch(call.given, visitor)
	end
end

function M.to_text(call)
	--: is(call, Call)
	--: returns(String)
	if call.does == "images.MediaImageSource.read_image" then
		return images_observer.to_text(call)
	elseif call.does == "sounds.SoundSource.read_samples" then
		return sounds_observer.to_text(call)
	elseif call.does == "media_analysis.SoundAnalyzer.find_silence" then
		return texts.SoundAnalyzer(call.on) .. ": find_silence(" .. texts.SilenceSearch(call.given) .. ")" .. call_observer.create_result_formatter(call_observer.create_list_formatter(texts.SilentRange))(call.result)
	elseif call.does == "media_analysis.SoundAnalyzer.measure_loudness" then
		return texts.SoundAnalyzer(call.on) .. ": measure_loudness(" .. sounds_observer.texts.SoundSource(call.given) .. ")" .. call_observer.create_result_formatter(texts.LoudnessMeasurement)(call.result)
	elseif call.does == "media_analysis.ImageAnalyzer.find_content_bounds" then
		return texts.ImageAnalyzer(call.on) .. ": find_content_bounds(" .. texts.BorderSearch(call.given) .. ")" .. call_observer.create_result_formatter(texts.BorderSearchResult)(call.result)
	elseif call.does == "media_analysis.ImageAnalyzer.measure_similarity" then
		return texts.ImageAnalyzer(call.on) .. ": measure_similarity(" .. texts.ImagePair(call.given) .. ")" .. call_observer.create_result_formatter(call_observer.text_from_number)(call.result)
	else
		return texts.SceneAnalyzer(call.on) .. ": find_scene_changes(" .. texts.SceneSearch(call.given) .. ")" .. call_observer.create_result_formatter(call_observer.create_list_formatter(texts.SceneChange))(call.result)
	end
end

-- For the wrapper modules of interfaces that use these types.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
