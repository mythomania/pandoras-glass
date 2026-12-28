-- 3D models: how they're read and drawn, and what the settings allow them.
--
--   models({ sys, look, settings, path_of }) -> opening: model.opening, files: everything.model_files, way: the Way for them; all nil if this computer can't draw them. limits(): model_limits of the settings
local abilities = require("computer.abilities")
local declared_settings = require("everything.declared_settings")
local model_files_of = require("everything.model_files")
local openings = require("model.opening")
local way = require("everything.way")
local looks = require("everything.look")
local own_settings = require("everything.settings")

--: Models = { opening = Optional(openings.Opening), files = Optional(model_files_of.ModelFiles), way = Optional(way.Way), limits = Function({}, { declared_settings.ModelLimits }) }
--: Options = { sys = abilities.Computer, look = looks.Looks, settings = own_settings.Settings, path_of = Function({ String }, { Optional(String) }) }

return function(o)
	--: is(o, Options)
	local sys, look, on_disk = o.sys, o.look, { path_of = o.path_of }
	local model_card, read_model = sys.model_card, sys.read_model
	local function limits() return o.settings.now().model_limits end
	local function limit_models()
		if sys.limit_models then sys.limit_models(limits().max_reader_memory_mebibytes.value * 2 ^ 20, limits().max_read_seconds.value * 1000) end
	end
	limit_models()
	look.follow(limit_models)
	local model_files = model_card and read_model and model_files_of({ files = sys.files, read_model = read_model, wake = sys.wake })
	local model_opening = model_card and model_files and openings({ memory = sys.memory, wake = sys.wake,
		picture = function(from, done)
			local side = limits().max_texture_size_pixels.value
			sys.read_picture({ path = from.path, bytes = from.bytes, enlarged = nil }, { fit = { width = side, height = side } }, function(image) done(image, image and image.width, image and image.height) end)
		end,
		drawer = require("model.card_drawer")({ memory = sys.memory, card = model_card, wake = sys.wake, now_ms = sys.now_ms,
			most_bytes = function() return limits().max_geometry_mebibytes.value * 2 ^ 20 end, longest_ms = function() return limits().max_draw_seconds_per_frame.value * 1000 end,
			most_textures = function() return limits().max_texture_memory_mebibytes.value * 2 ^ 20 end }) })
	local model_way = model_opening and model_files and require("everything.ways.model").new({ now_ms = sys.now_ms, opener = require("everything.opening_models")({ path_of = on_disk.path_of, opening = model_opening, files = model_files, set_of = function(path) return look.seen("model", path).model end }) })
	local out = { opening = model_opening, files = model_files, way = model_way, limits = limits } --: is(out, Models)
	return out
end
