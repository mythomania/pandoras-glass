-- Opens the file of a 3D model: a scene (model_3d.scene) that a reader made of it, and frames of it from a drawer (model_3d.drawing).
--
--   opening({ memory, wake, picture, drawer }) -> Opening. wake: linux.system's
--     picture(from, done): done(what is in this image file, colors multiplied with alpha; and how wide and high the file's image is, if this is a smaller one), or done(nil). from: path,
--       or bytes
--   File: the file of a model wherever it is, such as on a disk or in an archive (pdog.model_files makes them)
--     read(done): done(model), or done(nil, why) if the file isn't a model that
--       can be read. Model: scene; read(at, into) -> whether the file has bytes for all of `into` from byte `at`,
--       which are there then; close()
--     beside(names, into, done): fills `into` with the first bytes of the file that these names lead to from
--       the folder of the model's file, one folder or file after the other; done(why), nil if all are there
--     picture_beside(names, done): done(where the image file is that these names lead to: its path, or its bytes), or done(nil) if it isn't below
--       the folder of the model's file
--   Opening: open(file, is_alone, done): done(opened), or done(nil, why). is_alone: files that the model names aren't read
--     small(file, side, is_alone, how, done): done(a preview of `side` pixels), or done(nil). how: the light as a Projection has it, the free camera's
--       field of view (nil: the default), and whether it's seen from the file's first camera if it has one
--   Opened: scene, source: what a drawer gets of it, for who makes something else of it. cameras: those of the file that one can stand at. pose: the matrix of the camera's node. lacks: what isn't shown of it
--     show(done): done(a drawer's Shown), or done(nil, why); not after close(). close(): also closes what was shown
local cameras = require("model_3d.camera")
local drawing = require("model_3d.drawing")
local memories = require("bind.memory")
local pixel_images = require("draw.pixel_image")
local reading = require("model_3d.model_reader")
local scenes = require("model_3d.scene")

local floor, max, min = math.floor, math.max, math.min

-- A preview is only made of files up to this size (bytes), with what they name.
local MOST_SMALL = 64 * 1024 * 1024
-- So much of a file is read at once.
local PIECE = 4 * 1024 * 1024

--: local Model = reading.Model
--: From = { path = Optional(String), bytes = Optional(String) }
local File = {} --: is_interface(File)
function File.read(on_model_read)
	--: is(on_model_read, reading.ModelReadCallback)
	--: returns()
end
function File.read_referenced_file(file_path_parts, destination_bytes, on_referenced_file_read)
	--: is(file_path_parts, List(String))
	--: is(destination_bytes, memories.Bytes)
	--: is(on_referenced_file_read, Function({ Optional(String) }, {}))
	--: returns()
end
function File.picture_beside(file_path_parts, on_picture_found)
	--: is(file_path_parts, List(String))
	--: is(on_picture_found, Function({ Optional(From) }, {}))
	--: returns()
end
--: Options = { memory = memories.Memory, schedule = Function({ Function({}, {}), Optional(Number) }, {}),
--:     picture = Function({ From, Function({ Optional(pixel_images.PixelImage), Optional(Number), Optional(Number) }, {}) }, {}), drawer = drawing.Drawer }
--: is_data_type(Options)
--: OpenedModel = { scene = scenes.Scene, source = drawing.Source, cameras = List(cameras.FileCamera), warnings = List(scenes.SceneWarning), prepare_rendering = Function({ Function({ Optional(drawing.Shown), Optional(String) }, {}) }, {}), close = Function({}, {}) }

--: Opening = { open = Function({ File, Boolean, Function({ Optional(OpenedModel), Optional(String) }, {}) }, {}), create_thumbnail = Function({ File, Number, Boolean, cameras.InitialViewOptions, Function({ Optional(pixel_images.PixelImage) }, {}) }, {}) }

-- An image's colors as they were before they were multiplied with alpha, in a memory of its own.
local function plain(memory, image)
	--: is(memory, memories.Memory); is(image, pixel_images.PixelImage)
	--: returns(pixel_images.PixelImage)
	local count = image.width * image.height
	local out = memory.UInt32s(count)
	local bytes = out:bytes()
	out:copy(0, image.pixels, 0, count)
	for at = 0, 4 * count - 4, 4 do
		local alpha = bytes:get(at + 3)
		if alpha ~= 255 and alpha ~= 0 then
			for part = at, at + 2 do bytes:set(part, min(255, floor(bytes:get(part) * 255 / alpha + 0.5))) end
		end
	end
	return { pixels = out, width = image.width, height = image.height }
end

-- The angle from the bottom to the top of what a camera of the file sees, and half of the height that an orthographic
-- one shows (0 for one with perspective, which gets the free camera's angle for when it's let go of). nil for one that
-- can't be stood at.
local function field_of(camera)
	--: is(camera, scenes.Camera)
	--: returns(Optional(Number), Number)
	if camera.discriminator == "perspective" then return camera.vertical_field_of_view, 0 end
	local half = camera.half_height
	if half > 0 and half < math.huge then return cameras.FIELD, half end
	return nil, 0
end

local function cameras_of(scene)
	--: is(scene, scenes.Scene)
	--: returns(List(cameras.FileCamera))
	local out = {} --: is(out, List(cameras.FileCamera))
	if #scene.cameras == 0 then return out end
	local matrices = scenes.calculate_world_matrices(scene)
	for index, camera in ipairs(scene.cameras) do
		local field, half = field_of(camera)
		for at, node in ipairs(scene.nodes) do
			if field and node.camera == index then
				out[#out + 1] = { name = camera.name ~= "" and camera.name or "Camera " .. index, field = field, pose = matrices[at] or node.matrix, orthographic_half_height = half }
				break
			end
		end
	end
	return out
end

return function(o)
	--: is(o, Options)
	-- Fills `into` with what the model's file has from byte `at`, in pieces, between which everything else gets its turn.
	local function read(model, at, into, is_closed, done)
		--: is(model, Model); is(at, Number); is(into, memories.Bytes); is(is_closed, Function({}, { Boolean })); is(done, Function({ Optional(String) }, {}))
		--: returns()
		local from, size = 0, into:size()
		local function go_on()
			if is_closed() then return done("it was closed") end
			local count = min(PIECE, size - from)
			if count > 0 and not model.read(at + from, into:subarray(from, count)) then return done("the file ends before it") end
			from = from + count
			if from >= size then return done(nil) end
			o.schedule(go_on, 0)
		end
		go_on()
	end
	-- What a drawer takes of this model, which was read from `file`. is_closed(): nobody wants it anymore.
	local function source_of(model, file, is_alone, is_closed)
		--: is(model, Model); is(file, File); is(is_alone, Boolean); is(is_closed, Function({}, { Boolean }))
		--: returns(drawing.Source)
		local scene = model.scene
		local source = { fill = function(index, into, done)
			local buffer = scene.buffers[index]
			local names, bytes = buffer and buffer.name, buffer and buffer.bytes
			if not buffer then return done("there is no such buffer") end
			if buffer.from == "file" then
				return read(model, buffer.at, into, is_closed, done)
			elseif buffer.from == "beside" and names then
				if is_alone then return done("the files that it names aren't shared") end
				return file.read_referenced_file(names, into, done)
			elseif buffer.from == "made" and bytes and #bytes == into:size() then
				into:write_string(0, bytes)
				return done(nil)
			end
			done("it can't be read")
		end, picture = function(index, done)
			local image = scene.images[index]
			local buffer = image and image.buffer and scene.buffers[image.buffer]
			local function decoded(got, wide, high)
				--: is(got, Optional(pixel_images.PixelImage)); is(wide, Optional(Number)); is(high, Optional(Number))
				--: returns()
				done(got and not is_closed() and plain(o.memory, got) or nil, wide, high)
			end
			if not image then return done(nil) end
			local names = image.file
			if names then
				if is_alone then return done(nil) end
				return file.picture_beside(names, function(beside)
					if not beside then return done(nil) end
					o.picture(beside, decoded)
				end)
			end
			if not buffer or image.size < 1 or image.at + image.size > buffer.size then return done(nil) end
			local stored, bytes, names_beside = o.memory.Bytes(image.size), buffer.bytes, buffer.name
			if buffer.from == "file" then
				return read(model, buffer.at + image.at, stored, is_closed, function(why)
					if why then return done(nil) end
					o.picture({ path = nil, bytes = stored:text(0, image.size) }, decoded)
				end)
			elseif buffer.from == "made" and bytes then
				stored:write_string(0, bytes:sub(image.at + 1, image.at + image.size))
			elseif buffer.from == "beside" and names_beside then
				if is_alone then return done(nil) end
				local whole = o.memory.Bytes(buffer.size)
				return file.read_referenced_file(names_beside, whole, function(why)
					if why then return done(nil) end
					o.picture({ path = nil, bytes = whole:text(image.at, image.size) }, decoded)
				end)
			else
				return done(nil)
			end
			o.picture({ path = nil, bytes = stored:text(0, image.size) }, decoded)
		end }
		--: is(source, drawing.Source)
		return source
	end

	local function open(file, is_alone, done)
		--: is(file, File); is(is_alone, Boolean); is(done, Function({ Optional(OpenedModel), Optional(String) }, {}))
		--: returns()
		file.read(function(model, why)
			if not model then return done(nil, why) end
			local showing, is_closed = nil, false --: is(showing, Optional(drawing.Shown))
			local source = source_of(model, file, is_alone, function() return is_closed end)
			local opened = { scene = model.scene, source = source, cameras = cameras_of(model.scene), warnings = model.scene.lacks, prepare_rendering = function(told)
				o.drawer.show(model.scene, source, function(now, trouble)
					if is_closed then
						if now then now.close() end
						return
					end
					showing = now
					told(now, trouble)
				end)
			end, close = function()
				if is_closed then return end
				is_closed = true
				local now = showing
				if now then now.close() end
				model.close()
			end } --: is(opened, OpenedModel)
			done(opened, nil)
		end)
	end
	local function small(file, side, is_alone, how, done)
		--: is(file, File); is(side, Number); is(is_alone, Boolean); is(how, cameras.InitialViewOptions); is(done, Function({ Optional(pixel_images.PixelImage) }, {}))
		--: returns()
		file.read(function(model)
			if not model then return done(nil) end
			local bytes, is_done = 0, false
			for _, buffer in ipairs(model.scene.buffers) do bytes = bytes + buffer.size end
			if bytes > MOST_SMALL then
				model.close()
				return done(nil)
			end
			o.drawer.show(model.scene, source_of(model, file, is_alone, function() return is_done end), function(now)
				if not now then
					model.close()
					return done(nil)
				end
				local across = max(1, floor(side))
				local function draw()
					if is_done or not now.is_whole() then return end
					is_done = true
					local view, camera = cameras.frame(now.bounds_min, now.bounds_max, how.field, model.scene.front), cameras_of(model.scene)[1]
					if camera and how.file_camera then view = cameras.view_from_camera(camera.pose, camera.field, now.bounds_min, now.bounds_max, camera.orthographic_half_height > 0 and camera.orthographic_half_height or nil) end
					local projection = cameras.project(view, across, across, now.bounds_min, now.bounds_max)
					projection.light, projection.smooth = how.light, how.smooth
					now.draw(projection, across, across, { needs_pixel_image = true, can_use_shared_gpu_image = false }, function(frame)
						now.close()
						model.close()
						done(frame and frame.pixel_image)
					end)
				end
				now.subscribe_to_changes(draw)
				draw()
			end)
		end)
	end
	local own = { open = open, create_thumbnail = small } --: is(own, Opening)
	return own
end
