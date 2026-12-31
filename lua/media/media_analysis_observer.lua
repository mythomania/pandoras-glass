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

--: Place = OneOf("Font.content", "Image.values", "Samples.values", "Svg.content", "Text.text")
--: BorderSearch = { image = pixel_buffer_observer.Image, color = Optional(pixel_buffer.Color), tolerance = Number }
--: Pair = { one = pixel_buffer_observer.Image, other = pixel_buffer_observer.Image }
--: SoundFinder_find_silence = { does = "media_analysis.SoundFinder.find_silence", on = media_analysis.SoundFinder, given = media_analysis.SilenceSearch, result = Optional(results.Result(List(media_analysis.Silence))) }
--: SoundFinder_measure_loudness = { does = "media_analysis.SoundFinder.measure_loudness", on = media_analysis.SoundFinder, given = sounds.SoundSource, result = Optional(results.Result(media_analysis.Loudness)) }
--: PictureFinder_find_inside = { does = "media_analysis.PictureFinder.find_inside", on = media_analysis.PictureFinder, given = BorderSearch, result = Optional(results.Result(media_analysis.Inside)) }
--: PictureFinder_measure_similarity = { does = "media_analysis.PictureFinder.measure_similarity", on = media_analysis.PictureFinder, given = Pair, result = Optional(results.Result(Number)) }
--: SceneFinder_find_scene_changes = { does = "media_analysis.SceneFinder.find_scene_changes", on = media_analysis.SceneFinder, given = media_analysis.SceneSearch, result = Optional(results.Result(List(media_analysis.SceneChange))) }
--: Call = OneOf(SoundFinder_find_silence, SoundFinder_measure_loudness, PictureFinder_find_inside, PictureFinder_measure_similarity, SceneFinder_find_scene_changes, images_observer.Call, sounds_observer.Call)
--: Watcher = { began = call_observer.CallStartedCallback(Call), keeps_content = Optional(Function({ Place }, { Boolean })) }
--: Visitor = { SoundFinder = Optional(Function({ media_analysis.SoundFinder }, {})), PictureFinder = Optional(Function({ media_analysis.PictureFinder }, {})), SceneFinder = Optional(Function({ media_analysis.SceneFinder }, {})), PictureSource = Optional(Function({ images.PictureSource }, {})), SoundSource = Optional(Function({ sounds.SoundSource }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- By wrapper, the original object, which unwrap() returns.
local SoundFinder_originals = weak_map() --: is(SoundFinder_originals, Map(media_analysis.SoundFinder, media_analysis.SoundFinder))
local PictureFinder_originals = weak_map() --: is(PictureFinder_originals, Map(media_analysis.PictureFinder, media_analysis.PictureFinder))
local SceneFinder_originals = weak_map() --: is(SceneFinder_originals, Map(media_analysis.SceneFinder, media_analysis.SceneFinder))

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
local function kind_pixel_buffer_Frame(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(pixel_buffer.Frame, pixel_buffer.Frame))
	return pixel_buffer_observer.kinds.Frame(pixel_buffer_watcher(watcher))
end
local function kind_pixel_buffer_Image(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(pixel_buffer.Image, pixel_buffer_observer.Image))
	return pixel_buffer_observer.kinds.Image(pixel_buffer_watcher(watcher))
end
local function kind_pixel_buffer_Color(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(pixel_buffer.Color, pixel_buffer.Color))
	return pixel_buffer_observer.kinds.Color(pixel_buffer_watcher(watcher))
end

local function images_watcher(watcher)
	--: is(watcher, Watcher)
	--: returns(images_observer.Watcher)
	return { began = watcher.began, keeps_content = watcher.keeps_content }
end
local function images_visitor(visitor)
	--: is(visitor, Visitor)
	--: returns(images_observer.Visitor)
	return { PictureSource = visitor.PictureSource }
end
local function walk_images_PictureSource(value, visitor)
	--: is(value, images.PictureSource)
	--: is(visitor, Visitor)
	--: returns()
	images_observer.walks.PictureSource(value, images_visitor(visitor))
end
local function kind_images_PictureSource(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(images.PictureSource, images.PictureSource))
	return images_observer.kinds.PictureSource(images_watcher(watcher))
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

function kinds.Silence(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(media_analysis.Silence, media_analysis.Silence))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Silence(value)
	--: is(value, media_analysis.Silence)
	--: returns(String)
	return call_observer.format_record("Silence", call_observer.format_field("from_seconds", call_observer.text_from_number(value.from_seconds)) .. call_observer.format_field("seconds", call_observer.text_from_number(value.seconds)))
end

function kinds.SilenceSearch(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(media_analysis.SilenceSearch, media_analysis.SilenceSearch))
	local function unwrap(value)
		--: is(value, media_analysis.SilenceSearch)
		--: returns(media_analysis.SilenceSearch)
		return { source = kind_sounds_SoundSource(watcher).unwrap(value.source), quieter_than = value.quieter_than, at_least_seconds = value.at_least_seconds }
	end
	local function wrap(value)
		--: is(value, media_analysis.SilenceSearch)
		--: returns(media_analysis.SilenceSearch)
		return {
			source = kind_sounds_SoundSource(watcher).wrap(value.source),
			quieter_than = value.quieter_than,
			at_least_seconds = value.at_least_seconds,
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.SilenceSearch(value)
	--: is(value, media_analysis.SilenceSearch)
	--: returns(String)
	return call_observer.format_record("SilenceSearch", call_observer.format_field("source", sounds_observer.texts.SoundSource(value.source)) .. call_observer.format_field("quieter_than", call_observer.text_from_number(value.quieter_than)) .. call_observer.format_field("at_least_seconds", call_observer.text_from_number(value.at_least_seconds)))
end
function walks.SilenceSearch(value, visitor)
	--: is(value, media_analysis.SilenceSearch)
	--: is(visitor, Visitor)
	--: returns()
	walk_sounds_SoundSource(value.source, visitor)
end

function kinds.Loudness(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(media_analysis.Loudness, media_analysis.Loudness))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Loudness(value)
	--: is(value, media_analysis.Loudness)
	--: returns(String)
	return call_observer.format_record("Loudness", call_observer.format_field("integrated_lufs", call_observer.create_optional_formatter(call_observer.text_from_number)(value.integrated_lufs)) .. call_observer.format_field("largest", call_observer.text_from_number(value.largest)))
end

function kinds.SoundFinder(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(media_analysis.SoundFinder, media_analysis.SoundFinder))
	local function unwrap(value)
		--: is(value, media_analysis.SoundFinder)
		--: returns(media_analysis.SoundFinder)
		return SoundFinder_originals[value] or value
	end
	local function wrap(value)
		--: is(value, media_analysis.SoundFinder)
		--: returns(media_analysis.SoundFinder)
		local own_find_silence = value.find_silence
		local own_measure_loudness = value.measure_loudness
		local kept = {} --: is(kept, List(media_analysis.SoundFinder))
		local function on() return kept[1] or value end
		local wrapped = {
			name = value.name,
			most_off_seconds = value.most_off_seconds,
			most_off_decibels = value.most_off_decibels,
			find_silence = function(given, told)
			local given_noted = kinds.SilenceSearch(watcher).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_find_silence(kinds.SilenceSearch(watcher).unwrap(given), own_told) end, call_observer.create_list_wrapper(kinds.Silence(watcher)), watcher.began, function(result)
				local call = { does = "media_analysis.SoundFinder.find_silence", on = on(), given = given_noted, result = result } --: is(call, SoundFinder_find_silence)
				return call
			end)(told)
		end,
			measure_loudness = function(given, told)
			local given_noted = kind_sounds_SoundSource(watcher).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_measure_loudness(kind_sounds_SoundSource(watcher).unwrap(given), own_told) end, kinds.Loudness(watcher), watcher.began, function(result)
				local call = { does = "media_analysis.SoundFinder.measure_loudness", on = on(), given = given_noted, result = result } --: is(call, SoundFinder_measure_loudness)
				return call
			end)(told)
		end,
		} --: is(wrapped, media_analysis.SoundFinder)
		kept[1] = wrapped
		SoundFinder_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.SoundFinder(value)
	--: is(value, media_analysis.SoundFinder)
	--: returns(String)
	return call_observer.format_record("SoundFinder", call_observer.format_field("name", call_observer.quote_text(value.name)) .. call_observer.format_field("most_off_seconds", call_observer.text_from_number(value.most_off_seconds)) .. call_observer.format_field("most_off_decibels", call_observer.text_from_number(value.most_off_decibels)))
end
function walks.SoundFinder(value, visitor)
	--: is(value, media_analysis.SoundFinder)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.SoundFinder
	if take then take(value) end
end

function kinds.BorderSearch(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(media_analysis.BorderSearch, BorderSearch))
	local function create_observed_value(value)
		--: is(value, media_analysis.BorderSearch)
		--: returns(BorderSearch)
		local own = { image = kind_pixel_buffer_Image(watcher).create_observed_value(value.image), color = value.color, tolerance = value.tolerance } --: is(own, BorderSearch)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.BorderSearch(value)
	--: is(value, BorderSearch)
	--: returns(String)
	return call_observer.format_record("BorderSearch", call_observer.format_field("image", pixel_buffer_observer.texts.Image(value.image)) .. call_observer.format_field("color", call_observer.create_optional_formatter(pixel_buffer_observer.texts.Color)(value.color)) .. call_observer.format_field("tolerance", call_observer.text_from_number(value.tolerance)))
end

function kinds.Inside(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(media_analysis.Inside, media_analysis.Inside))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Inside(value)
	--: is(value, media_analysis.Inside)
	--: returns(String)
	return call_observer.format_record("Inside", call_observer.format_field("frame", call_observer.create_optional_formatter(pixel_buffer_observer.texts.Frame)(value.frame)))
end

function kinds.Pair(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(media_analysis.Pair, Pair))
	local function create_observed_value(value)
		--: is(value, media_analysis.Pair)
		--: returns(Pair)
		local own = { one = kind_pixel_buffer_Image(watcher).create_observed_value(value.one), other = kind_pixel_buffer_Image(watcher).create_observed_value(value.other) } --: is(own, Pair)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.Pair(value)
	--: is(value, Pair)
	--: returns(String)
	return call_observer.format_record("Pair", call_observer.format_field("one", pixel_buffer_observer.texts.Image(value.one)) .. call_observer.format_field("other", pixel_buffer_observer.texts.Image(value.other)))
end

function kinds.PictureFinder(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(media_analysis.PictureFinder, media_analysis.PictureFinder))
	local function unwrap(value)
		--: is(value, media_analysis.PictureFinder)
		--: returns(media_analysis.PictureFinder)
		return PictureFinder_originals[value] or value
	end
	local function wrap(value)
		--: is(value, media_analysis.PictureFinder)
		--: returns(media_analysis.PictureFinder)
		local own_find_inside = value.find_inside
		local own_measure_similarity = value.measure_similarity
		local kept = {} --: is(kept, List(media_analysis.PictureFinder))
		local function on() return kept[1] or value end
		local wrapped = {
			name = value.name,
			most_off = value.most_off,
			find_inside = function(given, told)
			local given_noted = kinds.BorderSearch(watcher).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_find_inside(kinds.BorderSearch(watcher).unwrap(given), own_told) end, kinds.Inside(watcher), watcher.began, function(result)
				local call = { does = "media_analysis.PictureFinder.find_inside", on = on(), given = given_noted, result = result } --: is(call, PictureFinder_find_inside)
				return call
			end)(told)
		end,
			measure_similarity = function(given, told)
			local given_noted = kinds.Pair(watcher).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_measure_similarity(kinds.Pair(watcher).unwrap(given), own_told) end, call_observer.number_wrapper, watcher.began, function(result)
				local call = { does = "media_analysis.PictureFinder.measure_similarity", on = on(), given = given_noted, result = result } --: is(call, PictureFinder_measure_similarity)
				return call
			end)(told)
		end,
		} --: is(wrapped, media_analysis.PictureFinder)
		kept[1] = wrapped
		PictureFinder_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.PictureFinder(value)
	--: is(value, media_analysis.PictureFinder)
	--: returns(String)
	return call_observer.format_record("PictureFinder", call_observer.format_field("name", call_observer.quote_text(value.name)) .. call_observer.format_field("most_off", call_observer.text_from_number(value.most_off)))
end
function walks.PictureFinder(value, visitor)
	--: is(value, media_analysis.PictureFinder)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.PictureFinder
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
		return { source = kind_images_PictureSource(watcher).unwrap(value.source), least = value.least, pictures_per_second = value.pictures_per_second }
	end
	local function wrap(value)
		--: is(value, media_analysis.SceneSearch)
		--: returns(media_analysis.SceneSearch)
		return {
			source = kind_images_PictureSource(watcher).wrap(value.source),
			least = value.least,
			pictures_per_second = value.pictures_per_second,
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.SceneSearch(value)
	--: is(value, media_analysis.SceneSearch)
	--: returns(String)
	return call_observer.format_record("SceneSearch", call_observer.format_field("source", images_observer.texts.PictureSource(value.source)) .. call_observer.format_field("least", call_observer.text_from_number(value.least)) .. call_observer.format_field("pictures_per_second", call_observer.text_from_number(value.pictures_per_second)))
end
function walks.SceneSearch(value, visitor)
	--: is(value, media_analysis.SceneSearch)
	--: is(visitor, Visitor)
	--: returns()
	walk_images_PictureSource(value.source, visitor)
end

function kinds.SceneFinder(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(media_analysis.SceneFinder, media_analysis.SceneFinder))
	local function unwrap(value)
		--: is(value, media_analysis.SceneFinder)
		--: returns(media_analysis.SceneFinder)
		return SceneFinder_originals[value] or value
	end
	local function wrap(value)
		--: is(value, media_analysis.SceneFinder)
		--: returns(media_analysis.SceneFinder)
		local own_find_scene_changes = value.find_scene_changes
		local kept = {} --: is(kept, List(media_analysis.SceneFinder))
		local function on() return kept[1] or value end
		local wrapped = {
			name = value.name,
			most_off = value.most_off,
			find_scene_changes = function(given, told)
			local given_noted = kinds.SceneSearch(watcher).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_find_scene_changes(kinds.SceneSearch(watcher).unwrap(given), own_told) end, call_observer.create_list_wrapper(kinds.SceneChange(watcher)), watcher.began, function(result)
				local call = { does = "media_analysis.SceneFinder.find_scene_changes", on = on(), given = given_noted, result = result } --: is(call, SceneFinder_find_scene_changes)
				return call
			end)(told)
		end,
		} --: is(wrapped, media_analysis.SceneFinder)
		kept[1] = wrapped
		SceneFinder_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.SceneFinder(value)
	--: is(value, media_analysis.SceneFinder)
	--: returns(String)
	return call_observer.format_record("SceneFinder", call_observer.format_field("name", call_observer.quote_text(value.name)) .. call_observer.format_field("most_off", call_observer.text_from_number(value.most_off)))
end
function walks.SceneFinder(value, visitor)
	--: is(value, media_analysis.SceneFinder)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.SceneFinder
	if take then take(value) end
end

function M.SoundFinder(value, watcher)
	--: is(value, media_analysis.SoundFinder)
	--: is(watcher, Watcher)
	--: returns(media_analysis.SoundFinder)
	return kinds.SoundFinder(watcher).wrap(value)
end

function M.PictureFinder(value, watcher)
	--: is(value, media_analysis.PictureFinder)
	--: is(watcher, Watcher)
	--: returns(media_analysis.PictureFinder)
	return kinds.PictureFinder(watcher).wrap(value)
end

function M.SceneFinder(value, watcher)
	--: is(value, media_analysis.SceneFinder)
	--: is(watcher, Watcher)
	--: returns(media_analysis.SceneFinder)
	return kinds.SceneFinder(watcher).wrap(value)
end

function M.visit(call, visitor)
	--: is(call, Call)
	--: is(visitor, Visitor)
	--: returns()
	if call.does == "images.PictureSource.read" then
		images_observer.visit(call, images_visitor(visitor))
	elseif call.does == "sounds.SoundSource.read" then
		sounds_observer.visit(call, sounds_visitor(visitor))
	elseif call.does == "media_analysis.SoundFinder.find_silence" then
		walks.SoundFinder(call.on, visitor)
		walks.SilenceSearch(call.given, visitor)
	elseif call.does == "media_analysis.SoundFinder.measure_loudness" then
		walks.SoundFinder(call.on, visitor)
		walk_sounds_SoundSource(call.given, visitor)
	elseif call.does == "media_analysis.PictureFinder.find_inside" then
		walks.PictureFinder(call.on, visitor)
	elseif call.does == "media_analysis.PictureFinder.measure_similarity" then
		walks.PictureFinder(call.on, visitor)
	else
		walks.SceneFinder(call.on, visitor)
		walks.SceneSearch(call.given, visitor)
	end
end

function M.to_text(call)
	--: is(call, Call)
	--: returns(String)
	if call.does == "images.PictureSource.read" then
		return images_observer.to_text(call)
	elseif call.does == "sounds.SoundSource.read" then
		return sounds_observer.to_text(call)
	elseif call.does == "media_analysis.SoundFinder.find_silence" then
		return texts.SoundFinder(call.on) .. ": find_silence(" .. texts.SilenceSearch(call.given) .. ")" .. call_observer.create_result_formatter(call_observer.create_list_formatter(texts.Silence))(call.result)
	elseif call.does == "media_analysis.SoundFinder.measure_loudness" then
		return texts.SoundFinder(call.on) .. ": measure_loudness(" .. sounds_observer.texts.SoundSource(call.given) .. ")" .. call_observer.create_result_formatter(texts.Loudness)(call.result)
	elseif call.does == "media_analysis.PictureFinder.find_inside" then
		return texts.PictureFinder(call.on) .. ": find_inside(" .. texts.BorderSearch(call.given) .. ")" .. call_observer.create_result_formatter(texts.Inside)(call.result)
	elseif call.does == "media_analysis.PictureFinder.measure_similarity" then
		return texts.PictureFinder(call.on) .. ": measure_similarity(" .. texts.Pair(call.given) .. ")" .. call_observer.create_result_formatter(call_observer.text_from_number)(call.result)
	else
		return texts.SceneFinder(call.on) .. ": find_scene_changes(" .. texts.SceneSearch(call.given) .. ")" .. call_observer.create_result_formatter(call_observer.create_list_formatter(texts.SceneChange))(call.result)
	end
end

-- For the wrapper modules of interfaces that use these types.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
