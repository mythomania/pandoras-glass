-- From lua/media/finding.lua. Made by lua/watching_from_annotations/write.lua: don't change it here.
local finding = require("media.finding")
local results = require("results")
local watching = require("watching")
local images = require("media.images")
local images_watched = require("media.images_watched")
local values = require("media.values")
local values_watched = require("media.values_watched")
local formulas = require("media.formulas")
local formulas_watched = require("media.formulas_watched")
local pictures = require("media.pictures")
local pictures_watched = require("media.pictures_watched")
local sounds = require("media.sounds")
local sounds_watched = require("media.sounds_watched")

--: Place = OneOf("Font.content", "Image.values", "Samples.values", "Svg.content", "Text.text")
--: BorderSearch = { image = images_watched.Image, color = Optional(images.Color), tolerance = Number }
--: Pair = { one = images_watched.Image, other = images_watched.Image }
--: SoundFinder_find_silence = { does = "finding.SoundFinder.find_silence", on = finding.SoundFinder, given = finding.SilenceSearch, result = Optional(results.Result(List(finding.Silence))) }
--: SoundFinder_measure_loudness = { does = "finding.SoundFinder.measure_loudness", on = finding.SoundFinder, given = sounds.SoundSource, result = Optional(results.Result(finding.Loudness)) }
--: PictureFinder_find_inside = { does = "finding.PictureFinder.find_inside", on = finding.PictureFinder, given = BorderSearch, result = Optional(results.Result(finding.Inside)) }
--: PictureFinder_measure_similarity = { does = "finding.PictureFinder.measure_similarity", on = finding.PictureFinder, given = Pair, result = Optional(results.Result(Number)) }
--: SceneFinder_find_scene_changes = { does = "finding.SceneFinder.find_scene_changes", on = finding.SceneFinder, given = finding.SceneSearch, result = Optional(results.Result(List(finding.SceneChange))) }
--: Call = OneOf(SoundFinder_find_silence, SoundFinder_measure_loudness, PictureFinder_find_inside, PictureFinder_measure_similarity, SceneFinder_find_scene_changes, pictures_watched.Call, sounds_watched.Call)
--: Watcher = { began = watching.CallStartedCallback(Call), keeps_content = Optional(Function({ Place }, { Boolean })) }
--: Visitor = { SoundFinder = Optional(Function({ finding.SoundFinder }, {})), PictureFinder = Optional(Function({ finding.PictureFinder }, {})), SceneFinder = Optional(Function({ finding.SceneFinder }, {})), PictureSource = Optional(Function({ pictures.PictureSource }, {})), SoundSource = Optional(Function({ sounds.SoundSource }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- What each wrapped one was, for when it's given back.
local SoundFinder_originals = weak_map() --: is(SoundFinder_originals, Map(finding.SoundFinder, finding.SoundFinder))
local PictureFinder_originals = weak_map() --: is(PictureFinder_originals, Map(finding.PictureFinder, finding.PictureFinder))
local SceneFinder_originals = weak_map() --: is(SceneFinder_originals, Map(finding.SceneFinder, finding.SceneFinder))

local function keeps(watcher, place)
	--: is(watcher, Watcher)
	--: is(place, Place)
	--: returns(Boolean)
	local keeps_content = watcher.keeps_content
	return keeps_content ~= nil and keeps_content(place)
end

local function images_watcher(watcher)
	--: is(watcher, Watcher)
	--: returns(images_watched.Watcher)
	return { keeps_content = watcher.keeps_content }
end
local function kind_images_Frame(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(images.Frame, images.Frame))
	return images_watched.kinds.Frame(images_watcher(watcher))
end
local function kind_images_Image(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(images.Image, images_watched.Image))
	return images_watched.kinds.Image(images_watcher(watcher))
end
local function kind_images_Color(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(images.Color, images.Color))
	return images_watched.kinds.Color(images_watcher(watcher))
end

local function values_watcher(watcher)
	--: is(watcher, Watcher)
	--: returns(values_watched.Watcher)
	return {  }
end

local function formulas_watcher(watcher)
	--: is(watcher, Watcher)
	--: returns(formulas_watched.Watcher)
	return {  }
end

local function pictures_watcher(watcher)
	--: is(watcher, Watcher)
	--: returns(pictures_watched.Watcher)
	return { began = watcher.began, keeps_content = watcher.keeps_content }
end
local function pictures_visitor(visitor)
	--: is(visitor, Visitor)
	--: returns(pictures_watched.Visitor)
	return { PictureSource = visitor.PictureSource }
end
local function walk_pictures_PictureSource(value, visitor)
	--: is(value, pictures.PictureSource)
	--: is(visitor, Visitor)
	--: returns()
	pictures_watched.walks.PictureSource(value, pictures_visitor(visitor))
end
local function kind_pictures_PictureSource(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(pictures.PictureSource, pictures.PictureSource))
	return pictures_watched.kinds.PictureSource(pictures_watcher(watcher))
end

local function sounds_watcher(watcher)
	--: is(watcher, Watcher)
	--: returns(sounds_watched.Watcher)
	return { began = watcher.began, keeps_content = watcher.keeps_content }
end
local function sounds_visitor(visitor)
	--: is(visitor, Visitor)
	--: returns(sounds_watched.Visitor)
	return { SoundSource = visitor.SoundSource }
end
local function walk_sounds_SoundSource(value, visitor)
	--: is(value, sounds.SoundSource)
	--: is(visitor, Visitor)
	--: returns()
	sounds_watched.walks.SoundSource(value, sounds_visitor(visitor))
end
local function kind_sounds_SoundSource(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(sounds.SoundSource, sounds.SoundSource))
	return sounds_watched.kinds.SoundSource(sounds_watcher(watcher))
end

function kinds.Silence(_)
	--: is(_, Watcher)
	--: returns(watching.ValueWrapper(finding.Silence, finding.Silence))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Silence(value)
	--: is(value, finding.Silence)
	--: returns(String)
	return watching.fields("Silence", watching.field("from_seconds", watching.number_text(value.from_seconds)) .. watching.field("seconds", watching.number_text(value.seconds)))
end

function kinds.SilenceSearch(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(finding.SilenceSearch, finding.SilenceSearch))
	local function unwrap(value)
		--: is(value, finding.SilenceSearch)
		--: returns(finding.SilenceSearch)
		return { source = kind_sounds_SoundSource(watcher).unwrap(value.source), quieter_than = value.quieter_than, at_least_seconds = value.at_least_seconds }
	end
	local function wrap(value)
		--: is(value, finding.SilenceSearch)
		--: returns(finding.SilenceSearch)
		return {
			source = kind_sounds_SoundSource(watcher).wrap(value.source),
			quieter_than = value.quieter_than,
			at_least_seconds = value.at_least_seconds,
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.SilenceSearch(value)
	--: is(value, finding.SilenceSearch)
	--: returns(String)
	return watching.fields("SilenceSearch", watching.field("source", sounds_watched.texts.SoundSource(value.source)) .. watching.field("quieter_than", watching.number_text(value.quieter_than)) .. watching.field("at_least_seconds", watching.number_text(value.at_least_seconds)))
end
function walks.SilenceSearch(value, visitor)
	--: is(value, finding.SilenceSearch)
	--: is(visitor, Visitor)
	--: returns()
	walk_sounds_SoundSource(value.source, visitor)
end

function kinds.Loudness(_)
	--: is(_, Watcher)
	--: returns(watching.ValueWrapper(finding.Loudness, finding.Loudness))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Loudness(value)
	--: is(value, finding.Loudness)
	--: returns(String)
	return watching.fields("Loudness", watching.field("integrated_lufs", watching.optional_text(watching.number_text)(value.integrated_lufs)) .. watching.field("largest", watching.number_text(value.largest)))
end

function kinds.SoundFinder(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(finding.SoundFinder, finding.SoundFinder))
	local function unwrap(value)
		--: is(value, finding.SoundFinder)
		--: returns(finding.SoundFinder)
		return SoundFinder_originals[value] or value
	end
	local function wrap(value)
		--: is(value, finding.SoundFinder)
		--: returns(finding.SoundFinder)
		local own_find_silence = value.find_silence
		local own_measure_loudness = value.measure_loudness
		local kept = {} --: is(kept, List(finding.SoundFinder))
		local function on() return kept[1] or value end
		local wrapped = {
			name = value.name,
			most_off_seconds = value.most_off_seconds,
			most_off_decibels = value.most_off_decibels,
			find_silence = function(given, told)
			local given_noted = kinds.SilenceSearch(watcher).create_observed_value(given)
			return watching.wrap_async_function(function(own_told) return own_find_silence(kinds.SilenceSearch(watcher).unwrap(given), own_told) end, watching.list(kinds.Silence(watcher)), watcher.began, function(result)
				local call = { does = "finding.SoundFinder.find_silence", on = on(), given = given_noted, result = result } --: is(call, SoundFinder_find_silence)
				return call
			end)(told)
		end,
			measure_loudness = function(given, told)
			local given_noted = kind_sounds_SoundSource(watcher).create_observed_value(given)
			return watching.wrap_async_function(function(own_told) return own_measure_loudness(kind_sounds_SoundSource(watcher).unwrap(given), own_told) end, kinds.Loudness(watcher), watcher.began, function(result)
				local call = { does = "finding.SoundFinder.measure_loudness", on = on(), given = given_noted, result = result } --: is(call, SoundFinder_measure_loudness)
				return call
			end)(told)
		end,
		} --: is(wrapped, finding.SoundFinder)
		kept[1] = wrapped
		SoundFinder_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.SoundFinder(value)
	--: is(value, finding.SoundFinder)
	--: returns(String)
	return watching.fields("SoundFinder", watching.field("name", watching.quoted(value.name)) .. watching.field("most_off_seconds", watching.number_text(value.most_off_seconds)) .. watching.field("most_off_decibels", watching.number_text(value.most_off_decibels)))
end
function walks.SoundFinder(value, visitor)
	--: is(value, finding.SoundFinder)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.SoundFinder
	if take then take(value) end
end

function kinds.BorderSearch(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(finding.BorderSearch, BorderSearch))
	local function create_observed_value(value)
		--: is(value, finding.BorderSearch)
		--: returns(BorderSearch)
		local own = { image = kind_images_Image(watcher).create_observed_value(value.image), color = value.color, tolerance = value.tolerance } --: is(own, BorderSearch)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.BorderSearch(value)
	--: is(value, BorderSearch)
	--: returns(String)
	return watching.fields("BorderSearch", watching.field("image", images_watched.texts.Image(value.image)) .. watching.field("color", watching.optional_text(images_watched.texts.Color)(value.color)) .. watching.field("tolerance", watching.number_text(value.tolerance)))
end

function kinds.Inside(_)
	--: is(_, Watcher)
	--: returns(watching.ValueWrapper(finding.Inside, finding.Inside))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Inside(value)
	--: is(value, finding.Inside)
	--: returns(String)
	return watching.fields("Inside", watching.field("frame", watching.optional_text(images_watched.texts.Frame)(value.frame)))
end

function kinds.Pair(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(finding.Pair, Pair))
	local function create_observed_value(value)
		--: is(value, finding.Pair)
		--: returns(Pair)
		local own = { one = kind_images_Image(watcher).create_observed_value(value.one), other = kind_images_Image(watcher).create_observed_value(value.other) } --: is(own, Pair)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.Pair(value)
	--: is(value, Pair)
	--: returns(String)
	return watching.fields("Pair", watching.field("one", images_watched.texts.Image(value.one)) .. watching.field("other", images_watched.texts.Image(value.other)))
end

function kinds.PictureFinder(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(finding.PictureFinder, finding.PictureFinder))
	local function unwrap(value)
		--: is(value, finding.PictureFinder)
		--: returns(finding.PictureFinder)
		return PictureFinder_originals[value] or value
	end
	local function wrap(value)
		--: is(value, finding.PictureFinder)
		--: returns(finding.PictureFinder)
		local own_find_inside = value.find_inside
		local own_measure_similarity = value.measure_similarity
		local kept = {} --: is(kept, List(finding.PictureFinder))
		local function on() return kept[1] or value end
		local wrapped = {
			name = value.name,
			most_off = value.most_off,
			find_inside = function(given, told)
			local given_noted = kinds.BorderSearch(watcher).create_observed_value(given)
			return watching.wrap_async_function(function(own_told) return own_find_inside(kinds.BorderSearch(watcher).unwrap(given), own_told) end, kinds.Inside(watcher), watcher.began, function(result)
				local call = { does = "finding.PictureFinder.find_inside", on = on(), given = given_noted, result = result } --: is(call, PictureFinder_find_inside)
				return call
			end)(told)
		end,
			measure_similarity = function(given, told)
			local given_noted = kinds.Pair(watcher).create_observed_value(given)
			return watching.wrap_async_function(function(own_told) return own_measure_similarity(kinds.Pair(watcher).unwrap(given), own_told) end, watching.number, watcher.began, function(result)
				local call = { does = "finding.PictureFinder.measure_similarity", on = on(), given = given_noted, result = result } --: is(call, PictureFinder_measure_similarity)
				return call
			end)(told)
		end,
		} --: is(wrapped, finding.PictureFinder)
		kept[1] = wrapped
		PictureFinder_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.PictureFinder(value)
	--: is(value, finding.PictureFinder)
	--: returns(String)
	return watching.fields("PictureFinder", watching.field("name", watching.quoted(value.name)) .. watching.field("most_off", watching.number_text(value.most_off)))
end
function walks.PictureFinder(value, visitor)
	--: is(value, finding.PictureFinder)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.PictureFinder
	if take then take(value) end
end

function kinds.SceneChange(_)
	--: is(_, Watcher)
	--: returns(watching.ValueWrapper(finding.SceneChange, finding.SceneChange))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.SceneChange(value)
	--: is(value, finding.SceneChange)
	--: returns(String)
	return watching.fields("SceneChange", watching.field("at_seconds", watching.number_text(value.at_seconds)) .. watching.field("difference", watching.number_text(value.difference)))
end

function kinds.SceneSearch(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(finding.SceneSearch, finding.SceneSearch))
	local function unwrap(value)
		--: is(value, finding.SceneSearch)
		--: returns(finding.SceneSearch)
		return { source = kind_pictures_PictureSource(watcher).unwrap(value.source), least = value.least, pictures_per_second = value.pictures_per_second }
	end
	local function wrap(value)
		--: is(value, finding.SceneSearch)
		--: returns(finding.SceneSearch)
		return {
			source = kind_pictures_PictureSource(watcher).wrap(value.source),
			least = value.least,
			pictures_per_second = value.pictures_per_second,
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.SceneSearch(value)
	--: is(value, finding.SceneSearch)
	--: returns(String)
	return watching.fields("SceneSearch", watching.field("source", pictures_watched.texts.PictureSource(value.source)) .. watching.field("least", watching.number_text(value.least)) .. watching.field("pictures_per_second", watching.number_text(value.pictures_per_second)))
end
function walks.SceneSearch(value, visitor)
	--: is(value, finding.SceneSearch)
	--: is(visitor, Visitor)
	--: returns()
	walk_pictures_PictureSource(value.source, visitor)
end

function kinds.SceneFinder(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(finding.SceneFinder, finding.SceneFinder))
	local function unwrap(value)
		--: is(value, finding.SceneFinder)
		--: returns(finding.SceneFinder)
		return SceneFinder_originals[value] or value
	end
	local function wrap(value)
		--: is(value, finding.SceneFinder)
		--: returns(finding.SceneFinder)
		local own_find_scene_changes = value.find_scene_changes
		local kept = {} --: is(kept, List(finding.SceneFinder))
		local function on() return kept[1] or value end
		local wrapped = {
			name = value.name,
			most_off = value.most_off,
			find_scene_changes = function(given, told)
			local given_noted = kinds.SceneSearch(watcher).create_observed_value(given)
			return watching.wrap_async_function(function(own_told) return own_find_scene_changes(kinds.SceneSearch(watcher).unwrap(given), own_told) end, watching.list(kinds.SceneChange(watcher)), watcher.began, function(result)
				local call = { does = "finding.SceneFinder.find_scene_changes", on = on(), given = given_noted, result = result } --: is(call, SceneFinder_find_scene_changes)
				return call
			end)(told)
		end,
		} --: is(wrapped, finding.SceneFinder)
		kept[1] = wrapped
		SceneFinder_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.SceneFinder(value)
	--: is(value, finding.SceneFinder)
	--: returns(String)
	return watching.fields("SceneFinder", watching.field("name", watching.quoted(value.name)) .. watching.field("most_off", watching.number_text(value.most_off)))
end
function walks.SceneFinder(value, visitor)
	--: is(value, finding.SceneFinder)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.SceneFinder
	if take then take(value) end
end

function M.SoundFinder(value, watcher)
	--: is(value, finding.SoundFinder)
	--: is(watcher, Watcher)
	--: returns(finding.SoundFinder)
	return kinds.SoundFinder(watcher).wrap(value)
end

function M.PictureFinder(value, watcher)
	--: is(value, finding.PictureFinder)
	--: is(watcher, Watcher)
	--: returns(finding.PictureFinder)
	return kinds.PictureFinder(watcher).wrap(value)
end

function M.SceneFinder(value, watcher)
	--: is(value, finding.SceneFinder)
	--: is(watcher, Watcher)
	--: returns(finding.SceneFinder)
	return kinds.SceneFinder(watcher).wrap(value)
end

function M.visit(call, visitor)
	--: is(call, Call)
	--: is(visitor, Visitor)
	--: returns()
	if call.does == "pictures.PictureSource.read" then
		pictures_watched.visit(call, pictures_visitor(visitor))
	elseif call.does == "sounds.SoundSource.read" then
		sounds_watched.visit(call, sounds_visitor(visitor))
	elseif call.does == "finding.SoundFinder.find_silence" then
		walks.SoundFinder(call.on, visitor)
		walks.SilenceSearch(call.given, visitor)
	elseif call.does == "finding.SoundFinder.measure_loudness" then
		walks.SoundFinder(call.on, visitor)
		walk_sounds_SoundSource(call.given, visitor)
	elseif call.does == "finding.PictureFinder.find_inside" then
		walks.PictureFinder(call.on, visitor)
	elseif call.does == "finding.PictureFinder.measure_similarity" then
		walks.PictureFinder(call.on, visitor)
	else
		walks.SceneFinder(call.on, visitor)
		walks.SceneSearch(call.given, visitor)
	end
end

function M.to_text(call)
	--: is(call, Call)
	--: returns(String)
	if call.does == "pictures.PictureSource.read" then
		return pictures_watched.to_text(call)
	elseif call.does == "sounds.SoundSource.read" then
		return sounds_watched.to_text(call)
	elseif call.does == "finding.SoundFinder.find_silence" then
		return texts.SoundFinder(call.on) .. ": find_silence(" .. texts.SilenceSearch(call.given) .. ")" .. watching.result_text(watching.list_text(texts.Silence))(call.result)
	elseif call.does == "finding.SoundFinder.measure_loudness" then
		return texts.SoundFinder(call.on) .. ": measure_loudness(" .. sounds_watched.texts.SoundSource(call.given) .. ")" .. watching.result_text(texts.Loudness)(call.result)
	elseif call.does == "finding.PictureFinder.find_inside" then
		return texts.PictureFinder(call.on) .. ": find_inside(" .. texts.BorderSearch(call.given) .. ")" .. watching.result_text(texts.Inside)(call.result)
	elseif call.does == "finding.PictureFinder.measure_similarity" then
		return texts.PictureFinder(call.on) .. ": measure_similarity(" .. texts.Pair(call.given) .. ")" .. watching.result_text(watching.number_text)(call.result)
	else
		return texts.SceneFinder(call.on) .. ": find_scene_changes(" .. texts.SceneSearch(call.given) .. ")" .. watching.result_text(watching.list_text(texts.SceneChange))(call.result)
	end
end

-- For the wrappers of interfaces that have these types in them.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
