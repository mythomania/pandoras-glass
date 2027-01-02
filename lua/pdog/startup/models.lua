-- 3D models: how they're read and drawn, and what the settings allow them.
--
--   models({ sys, look, settings, path_of }) -> opening: model_3d.open_model, files: pdog.model_files, way: the Way for them; all nil if this computer can't draw them. limits(): model_limits of the settings
local abilities = require("computer.platform_interface")
local declared_settings = require("pdog.settings_schema")
local model_files_of = require("pdog.model_files")
local openings = require("model_3d.open_model")
local way = require("pdog.viewer")
local looks = require("pdog.appearance")
local own_settings = require("pdog.settings")

--: Models = { opening = Optional(openings.Opening), files = Optional(model_files_of.ModelFiles), way = Optional(way.Viewer), limits = Function({}, { declared_settings.ModelLimits }) }
--: Options = { sys = abilities.Computer, look = looks.Looks, settings = own_settings.Settings, path_of = Function({ String }, { Optional(String) }) }
--: is_data_type(Options)

return function(o)
	--: is(o, Options)
	local sys, look, on_disk = o.sys, o.look, { path_of = o.path_of }
	local model_card, read_model = sys.model_gpu_process, sys.read_3d_model
	local function limits() return o.settings.now().model_limits end
	local function limit_models()
		if sys.set_3d_model_limits then sys.set_3d_model_limits(limits().max_reader_memory_mebibytes.value * 2 ^ 20, limits().max_read_seconds.value * 1000) end
	end
	limit_models()
	look.follow(limit_models)
	local model_files = model_card and read_model and model_files_of({ files = sys.files, read_model = read_model, wake = sys.schedule })
	local model_opening = model_card and model_files and openings({ memory = sys.memory, schedule = sys.schedule,
		picture = function(from, done)
			local side = limits().max_texture_size_pixels.value
			sys.read_image({ path = from.path, bytes = from.bytes, vector_image_scale = nil }, { max_output_size = { width = side, height = side } }, function(image) done(image, image and image.full_width, image and image.full_height) end)
		end,
		drawer = require("model_3d.card_drawer")({ memory = sys.memory, card = model_card, schedule = sys.schedule, now_ms = sys.now_ms,
			most_bytes = function() return limits().max_geometry_mebibytes.value * 2 ^ 20 end, longest_ms = function() return limits().max_draw_seconds_per_frame.value * 1000 end,
			most_textures = function() return limits().max_texture_memory_mebibytes.value * 2 ^ 20 end }) })
	local model_way = model_opening and model_files and require("pdog.viewers.model").new({ now_ms = sys.now_ms, opener = require("pdog.opening_models")({ path_of = on_disk.path_of, opening = model_opening, files = model_files, set_of = function(path) return look.get_theme("model", path).model end }) })
	local out = { opening = model_opening, files = model_files, way = model_way, limits = limits } --: is(out, Models)
	return out
end
