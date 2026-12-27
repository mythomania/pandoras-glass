-- 3D models: how they're read and drawn, and what the settings allow them.
--
--   models({ sys, look, settings, path_of }) -> opening: model.opening, way: the Way for them; both nil if this computer can't draw them. limits(): model_limits of the settings
return function(o)
	local sys, look, on_disk = o.sys, o.look, { path_of = o.path_of }
	-- A file that a model names: only below the folder of the model's file, also where links lead.
	local function model_path_beside(path, names)
		local folder = path:match("^(.*)/[^/]*$") or ""
		local real_folder, real = sys.files.realpath(folder == "" and "/" or folder), sys.files.realpath(folder .. "/" .. table.concat(names, "/"))
		if not real_folder or not real or real:sub(1, #real_folder + 1) ~= (real_folder == "/" and "/" or real_folder .. "/") then return nil end
		return real
	end
	-- How many bytes of a file beside a model are read at once.
	local MODEL_PIECE = 4 * 2 ^ 20
	local function model_beside(path, names, into, done)
		local real = model_path_beside(path, names)
		if not real then return done("it isn't in the model's folder") end
		local file = sys.files.open(real)
		if not file then return done("it can't be opened") end
		-- In pieces, between which everything else gets its turn: the file can be large and on a slow disk.
		local at, size = 0, into:size()
		local function go_on()
			local count = math.min(MODEL_PIECE, size - at)
			local got = count > 0 and file:fill(into:part(at, count)) or 0
			at = at + count
			if got ~= count or at >= size then
				file:close()
				return done(got ~= count and "it's shorter than the model says" or nil)
			end
			sys.wake(go_on, 0)
		end
		go_on()
	end
	local model_card, read_model = sys.model_card, sys.read_model
	local function limits() return o.settings.now().model_limits end
	local function limit_models()
		if sys.limit_models then sys.limit_models(limits().max_reader_memory_mebibytes.value * 2 ^ 20, limits().max_read_seconds.value * 1000) end
	end
	limit_models()
	look.follow(limit_models)
	local model_opening = model_card and read_model and require("model.opening")({ memory = sys.memory, wake = sys.wake,
		read = function(path, done) read_model({ path = path, bytes = nil }, done) end, beside = model_beside, path_beside = model_path_beside,
		picture = function(from, done)
			local side = limits().max_texture_size_pixels.value
			sys.read_picture(from, { fit = { width = side, height = side } }, function(image) done(image, image and image.width, image and image.height) end)
		end,
		drawer = require("model.card_drawer")({ memory = sys.memory, card = model_card, wake = sys.wake, now_ms = sys.now_ms,
			most_bytes = function() return limits().max_geometry_mebibytes.value * 2 ^ 20 end, longest_ms = function() return limits().max_draw_seconds_per_frame.value * 1000 end,
			most_textures = function() return limits().max_texture_memory_mebibytes.value * 2 ^ 20 end }) })
	local model_way = model_opening and require("everything.ways.model").new({ now_ms = sys.now_ms, opener = require("everything.opening_models")({ path_of = on_disk.path_of, opening = model_opening, set_of = function(path) return look.seen("model", path).model end }) })
	return { opening = model_opening, way = model_way, limits = limits }
end
