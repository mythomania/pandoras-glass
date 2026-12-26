-- Shows a 3D model: a scene (model.scene) that a reader made of the file, as pictures that a drawer (model.drawing)
-- makes for where it's looked at from (model.camera). Dragging turns it, and the view can be moved and zoomed.
--
--   model({ memory, now_ms, path_of, read, beside, path_beside, picture, drawer }) -> a Way
--     path_of(at): everything.disk's. read(path, done): done(model), or done(nil, why) if the file isn't a model that
--       can be read. Model: scene; read(at, into) -> whether the file has bytes for all of `into` from byte `at`,
--       which are there then; close()
--     beside(path, names, into, done): fills `into` with the first bytes of the file that these names lead to from
--       the folder of the model's file, one folder or file after the other; done(why), nil if all are there
--     path_beside(path, names) -> the path of that file, or nil if it isn't below the folder of the model's file
--     picture(from, done): done(what is in this picture file, colors multiplied with alpha), or done(nil). from: path,
--       or bytes
--
-- A frame is asked for when the view or the size changes, never while one is on its way, so the window doesn't wait
-- for the drawer: until the new frame is there, the last one is shown at the new size.
local bars = require("ui.bar")
local cameras = require("model.camera")
local changes = require("things.changes")
local choosers = require("ui.chooser")
local controls = require("ui.control")
local display = require("draw.list")
local drawing = require("model.drawing")
local elements = require("ui.elements")
local invoking = require("actions.invoking")
local json = require("web.json")
local memories = require("bind.memory")
local raster = require("draw.raster")
local scenes = require("model.scene")
local shown = require("ui.shown")
local timing = require("ui.timer")
local values = require("web.values")
local way = require("everything.way")

--: local Json = json.Json
--: Model = { scene = scenes.Scene, read = Function({ Number, memories.Bytes }, { Boolean }), close = Function({}, {}) }
--: From = { path = Optional(String), bytes = Optional(String) }
--: Options = { memory = memories.Memory, now_ms = Function({}, { Number }), path_of = Function({ String }, { Optional(String) }),
--:     read = Function({ String, Function({ Optional(Model), Optional(String) }, {}) }, {}),
--:     beside = Function({ String, List(String), memories.Bytes, Function({ Optional(String) }, {}) }, {}),
--:     path_beside = Function({ String, List(String) }, { Optional(String) }),
--:     picture = Function({ From, Function({ Optional(raster.Image) }, {}) }, {}), drawer = drawing.Drawer }

local floor, max, min, pi = math.floor, math.max, math.min, math.pi

-- Logical pixels: the window at opening, if there's room.
local WIDE, HIGH = 800, 600
-- A drag across the whole height turns by this much (radians), and a key by this.
local TURN, STEP = pi, pi / 12
-- A frame that took longer than this (ms) is drawn with fewer pixels while the view moves: half as many across, or a
-- quarter if it took four times as long.
local SLOW_MS = 40
-- After this time without a move (ms), the view is drawn at full size again.
local RESTS_MS = 150
-- How many of the last frames stay, as the painter may still be showing them.
local KEPT = 3
local LARGEST = 16384
-- A small preview is made of files up to this size (bytes), with all that they name beside them.
local MOST_SMALL = 64 * 2 ^ 20

local function is_model(name)
	--: is(name, String)
	local ending = (name:match("%.([^.]+)$") or ""):lower()
	return ending == "glb" or ending == "gltf"
end
--: is_function(is_model, { String }, { Boolean })

-- A picture's colors as they were before they were multiplied with alpha, in a memory of its own.
local function plain(memory, image)
	--: is(memory, memories.Memory); is(image, raster.Image)
	local count = image.w * image.h
	local out = memory.UInt32s(count)
	local bytes = out:bytes()
	out:copy(0, image.px, 0, count)
	for at = 0, 4 * count - 4, 4 do
		local alpha = bytes:get(at + 3)
		if alpha ~= 255 and alpha ~= 0 then
			for part = at, at + 2 do bytes:set(part, min(255, floor(bytes:get(part) * 255 / alpha + 0.5))) end
		end
	end
	return { px = out, w = image.w, h = image.h }
end
--: is_function(plain, { memories.Memory, raster.Image }, { raster.Image })

local function view_json(view)
	--: is(view, cameras.View)
	return { is = "object", fields = { x = view.target[1], y = view.target[2], z = view.target[3], yaw = view.yaw, pitch = view.pitch, distance = view.distance,
		field = view.field } }
end
--: is_function(view_json, { cameras.View }, { Json })

-- The view that was stored, if it is one for a box with this diagonal.
local function view_of(saved, size)
	--: is(saved, Optional(Json)); is(size, Number)
	local stored = attempt(function()
		local f = values.fields(saved)
		local target = { values.number(f.x), values.number(f.y), values.number(f.z) }
		local yaw, pitch, distance, field = values.number(f.yaw), values.number(f.pitch), values.number(f.distance), values.number(f.field)
		if not scenes.is_finite(target, 3) or not scenes.is_finite({ yaw, pitch, distance, field }, 4) then return nil end
		if not (distance > size * 1e-6 and distance < size * 1e6 and field > 0.01 and field < pi - 0.01 and math.abs(pitch) < pi / 2) then return nil end
		local view = { target = target, yaw = yaw, pitch = pitch, distance = distance, field = field, pose = nil }
		--: is(view, cameras.View)
		return view
	end)
	return stored
end
--: is_function(view_of, { Optional(Json), Number }, { Optional(cameras.View) })

-- The angle from the bottom to the top of what a camera of the file sees, or nil for one that can't be stood at.
local function field_of(camera)
	--: is(camera, scenes.Camera)
	if camera.kind == "perspective" then return camera.vertical_field_of_view else return nil end
end
--: is_function(field_of, { scenes.Camera }, { Optional(Number) })

local Document = {}
Document.__index = Document
function Document:element(key)
	--: is(key, String)
	return self.make(key)
end
--: is_function(Document.element, { Document, String, Boolean }, { elements.Element })
--: extends(Document, shown.Shown)

return function(o)
	--: is(o, Options)
	-- What a drawer takes of this model, whose file is at own_path. is_closed(): nobody wants it anymore.
	local function source_of(model, own_path, is_closed)
		--: is(model, Model); is(own_path, String); is(is_closed, Function({}, { Boolean }))
		local scene = model.scene
		local source = { fill = function(index, into, done)
			local buffer = scene.buffers[index]
			local names, bytes = buffer and buffer.name, buffer and buffer.bytes
			if not buffer then return done("there is no such buffer") end
			if buffer.from == "file" then
				return done(not model.read(buffer.at, into) and "the file ends before it" or nil)
			elseif buffer.from == "beside" and names then
				return o.beside(own_path, names, into, done)
			elseif buffer.from == "made" and bytes and #bytes == into:size() then
				into:put(0, bytes)
				return done(nil)
			end
			done("it can't be read")
		end, picture = function(index, done)
			local image = scene.images[index]
			local buffer = image and image.buffer and scene.buffers[image.buffer]
			local function decoded(got)
				--: is(got, Optional(raster.Image))
				done(got and not is_closed() and plain(o.memory, got) or nil)
			end
			--: is_function(decoded, { Optional(raster.Image) }, {})
			if not image then return done(nil) end
			local names = image.file
			if names then
				local beside = o.path_beside(own_path, names)
				if not beside then return done(nil) end
				return o.picture({ path = beside, bytes = nil }, decoded)
			end
			if not buffer or image.size < 1 or image.at + image.size > buffer.size then return done(nil) end
			local stored, bytes, names_beside = o.memory.Bytes(image.size), buffer.bytes, buffer.name
			if buffer.from == "file" then
				if not model.read(buffer.at + image.at, stored) then return done(nil) end
			elseif buffer.from == "made" and bytes then
				stored:put(0, bytes:sub(image.at + 1, image.at + image.size))
			elseif buffer.from == "beside" and names_beside then
				local whole = o.memory.Bytes(buffer.size)
				return o.beside(own_path, names_beside, whole, function(why)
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
	--: is_function(source_of, { Model, String, Function({}, { Boolean }) }, { drawing.Source })

	local function open(around, told)
		--: is(around, way.Around)
		--: is(told, Function({ Optional(way.View) }, {}))
		local path = is_model(around.thing.name) and o.path_of(around.at()) or nil
		if not path then return told(nil) end
		local own_path = path
		o.read(own_path, function(model, why)
			if not model then
				around.refuse(why or "Can't read this model.")
				return told(nil)
			end
			local scene, noted, timers = model.scene, changes.new(), around.kept:timers()
			local showing, trouble, is_closed = nil, nil, false
			--: is(showing, Optional(drawing.Shown)); is(trouble, Optional(String))
			-- standing: which of the file's cameras the view is from, 0 for none.
			local view, opening, standing = nil, nil, 0
			--: is(view, Optional(cameras.View)); is(opening, Optional(cameras.View))
			-- frames: the newest last. wanted: the size in device pixels that the element has. took_ms: the last frame at full size.
			local frames, frame, wanted_w, wanted_h, is_drawing, is_stale, is_moving, took_ms = {}, 0, 0, 0, false, false, false, 0
			--: is(frames, List(raster.Image))

			local function request()
				local now, seen = showing, view
				if not now or not seen or is_closed or wanted_w < 1 or wanted_h < 1 then return end
				if is_drawing then
					is_stale = true
					return
				end
				local by = 1
				if is_moving and took_ms > SLOW_MS then by = took_ms > 4 * SLOW_MS and 4 or 2 end
				local w, h = max(1, floor(wanted_w / by)), max(1, floor(wanted_h / by))
				is_drawing, is_stale = true, false
				local began = o.now_ms()
				now.draw(cameras.project(seen, w, h, now.least, now.most), w, h, function(image, why)
					is_drawing = false
					if is_closed then return end
					if image then
						if by == 1 then took_ms = o.now_ms() - began end
						frames[#frames + 1] = image
						if #frames > KEPT then table.remove(frames, 1) end
						frame = frame + 1
						if trouble then
							trouble = nil
							noted:wrote("says")
						end
						noted:wrote("frame")
					elseif why ~= trouble then
						trouble = why and "Can't show this model: " .. why .. "."
						noted:wrote("says")
					end
					if is_stale or image and by ~= 1 and not is_moving then request() end
				end)
			end

			local function look(new)
				--: is(new, cameras.View)
				view = new
				request()
				around.keep()
			end
			local rests = nil --: is(rests, Optional(timing.Timer))
			local function moved()
				local waiting = rests
				if waiting then timers:stop(waiting) end
				is_moving = true
				rests = timers:after(RESTS_MS, function()
					rests, is_moving = nil, false
					request()
				end)
			end

			local draw = function(list, w, h, _, status)
				noted:read("frame")
				local scale = status.scale or 1
				local device_w, device_h = min(LARGEST, max(1, floor(w * scale + 0.5))), min(LARGEST, max(1, floor(h * scale + 0.5)))
				if device_w ~= wanted_w or device_h ~= wanted_h then
					wanted_w, wanted_h = device_w, device_h
					-- Not while the page is drawn.
					timers:after(0, request)
				end
				local last = frames[#frames]
				if last and last.w == device_w and last.h == device_h then
					list:image(last, 0, 0, w, h, false)
				elseif last then
					-- A frame of another size, as while the view moves or the window is resized, fills the same place.
					local smaller = display.new()
					smaller:image(last, 0, 0, last.w / scale, last.h / scale, false)
					list:group(smaller, { map = { device_w / last.w, 0, 0, device_h / last.h, 0, 0 } })
				end
			end
			--: is(draw, elements.Draw)

			-- held: what the drag that is going on does, and where the pointer was last.
			local held, held_x, held_y, asks = nil, 0, 0, true
			--: is(held, Optional(String))
			local function point(p)
				--: is(p, controls.Pointing)
				local seen = view
				if p.is == "press" and seen then
					if p.button == "right" then return false end
					local does = around.drag_of("content:" .. (p.button == "middle" and "middle+" or p.shift and "shift+" or p.ctrl and "ctrl+" or "") .. "drag")
					if does ~= "turn view" and does ~= "pan view" then return false end
					held, held_x, held_y = does, p.x, p.y
					return true
				elseif p.is == "move" and held and seen then
					local dx, dy = (p.x - held_x) / max(1, p.h), (p.y - held_y) / max(1, p.h)
					held_x, held_y = p.x, p.y
					if dx ~= 0 or dy ~= 0 then
						moved()
						if held == "turn view" and standing ~= 0 then
							standing = 0
							noted:wrote("camera")
						end
						look(held == "turn view" and cameras.turn(seen, -dx * TURN, dy * TURN) or cameras.move(seen, -dx, dy))
					end
					return true
				elseif p.is == "release" and held then
					held = nil
					return true
				end
				return false
			end
			--: is_function(point, { controls.Pointing }, { Boolean })
			local size_w, size_h = 1, 1
			local function zoom_at(by, x, y)
				--: is(by, Number); is(x, Number); is(y, Number)
				local seen = view
				if not seen then return end
				moved()
				look(cameras.zoom(seen, by, (2 * x - size_w) / size_h, (2 * y - size_h) / size_h))
			end
			--: is_function(zoom_at, { Number, Number, Number }, {})
			local is = { role = "img", name = around.thing.name, focusable = true, asks = true, point = function(p)
				size_w, size_h = p.w, p.h
				return point(p)
			end, zoom = function(dy, x, y) zoom_at(1.01 ^ -max(-20, min(20, dy)), x, y) end, focused = function() asks = false end }
			--: is(is, controls.Is)
			local document = setmetatable({ bar = bars.new(), is_still = true, searched = nil, make = function(key)
				noted:read("frame")
				is.asks = asks
				local one = { kind = "drawing", key = key, draw = draw, args = { frame }, w = 0, h = 0, is = is }
				--: is(one, elements.Element)
				return one
			end }, Document)
			--: is(document.make, Function({ String }, { elements.Element }))

			local function stand(index)
				--: is(index, Number)
				local now = showing
				if not now then return end
				local nodes = scenes.calculate_world_matrices(scene)
				for at, node in ipairs(scene.nodes) do
					local camera = node.camera == index and scene.cameras[index]
					local field = camera and field_of(camera)
					if field then
						standing = index
						noted:wrote("camera")
						return look(cameras.stand(nodes[at] or node.matrix, field, now.least, now.most))
					end
				end
			end
			--: is_function(stand, { Number }, {})
			local function reset()
				local first = opening
				if not first then return end
				standing = 0
				noted:wrote("camera")
				look(first)
			end
			local function turn(by_yaw, by_pitch)
				--: is(by_yaw, Number); is(by_pitch, Number)
				local seen = view
				if not seen then return end
				if standing ~= 0 then
					standing = 0
					noted:wrote("camera")
				end
				look(cameras.turn(seen, by_yaw, by_pitch))
			end
			--: is_function(turn, { Number, Number }, {})

			local function camera_name(index)
				--: is(index, Number)
				local camera = scene.cameras[index]
				return camera and camera.name ~= "" and camera.name or "Camera " .. index
			end
			--: is_function(camera_name, { Number }, { String })
			local chooser = { id = "camera", label = around.label("camera") or "Camera", says = function()
				noted:read("camera")
				return standing ~= 0 and camera_name(standing) or nil
			end, is_kept = function() return false end, clear = nil, field = nil, groups = function()
				noted:read("camera")
				local choices = { { id = "0", label = "Free", is_on = standing == 0 } }
				--: is(choices, List(choosers.Choice))
				for index, camera in ipairs(scene.cameras) do
					if field_of(camera) then choices[#choices + 1] = { id = tostring(index), label = camera_name(index), is_on = standing == index } end
				end
				return { { label = "", is = "one", choices = choices } }
			end, pick = function(id)
				local index = tonumber(id) or 0
				if index == 0 then reset() else stand(index) end
			end }
			--: is(chooser, choosers.Chooser)
			local has_cameras = false
			for _, camera in ipairs(scene.cameras) do has_cameras = has_cameras or field_of(camera) ~= nil end

			local function behind() return around.seen("model", around.thing).behind end
			--: is_function(behind, {}, { String })
			local function action(id, run)
				--: is(id, String); is(run, Function({}, {}))
				return { id = id, needs = {}, run = function(_, context)
					run()
					context.finish()
				end }
			end
			--: is_function(action, { String, Function({}, {}) }, { invoking.Action })

			local source = source_of(model, own_path, function() return is_closed end)
			o.drawer.show(scene, source, function(now, why)
				if is_closed then
					if now then now.close() end
					return
				end
				if not now then
					trouble = "Can't show this model: " .. (why or "it can't be drawn") .. "."
					return noted:wrote("says")
				end
				showing = now
				local first = cameras.frame(now.least, now.most)
				opening, view = first, view_of(around.saved, cameras.measure(now.least, now.most)) or first
				now.changed(function()
					noted:wrote("says")
					request()
				end)
				noted:wrote("says")
				request()
			end)

			told({ page = function()
				local name = around.thing.name
				return { title = name, look = around.seen("model", around.thing).picture(behind()), top = {}, main = { kind = "document", key = "model", document = "model", label = name } }
			end, documents = function() return document end, size = function(w, h)
				return min(WIDE, w or WIDE), min(HIGH, h or HIGH)
			end, zoom = function(by)
				if by then zoom_at(by, size_w / 2, size_h / 2) else reset() end
			end, behind = behind, says = function()
				noted:read("says")
				if trouble then return trouble end
				local now = showing
				for _, lack in ipairs(now and now.lacks or scene.lacks) do
					if not lack.is_minor then return lack.text end
				end
				return nil
			end, out = function()
				local seen = view
				return seen and view_json(seen) or around.saved or { is = "null" }
			end, choosers = function() return has_cameras and { chooser } or {} end, actions = function()
				if not view then return {} end
				return { action("reset_view", reset), action("turn_left", function() turn(-STEP, 0) end), action("turn_right", function() turn(STEP, 0) end),
					action("turn_up", function() turn(0, STEP) end), action("turn_down", function() turn(0, -STEP) end) }
			end, looked = function() end, close = function(done)
				is_closed = true
				local now = showing
				if now then now.close() end
				model.close()
				done()
			end })
		end)
	end
	local function small(_, _, side, told, of)
		--: is(side, Number); is(told, Function({ Optional(way.Small) }, {})); is(of, way.SmallOf)
		local path, size = is_model(of.name) and o.path_of(of.at) or nil, of.part.value.size_bytes
		if not path or type(size) ~= "number" or size > MOST_SMALL then return told(nil) end
		local own_path = path
		o.read(own_path, function(model)
			if not model then return told(nil) end
			local bytes, is_done = 0, false
			for _, buffer in ipairs(model.scene.buffers) do bytes = bytes + buffer.size end
			if bytes > MOST_SMALL then
				model.close()
				return told(nil)
			end
			o.drawer.show(model.scene, source_of(model, own_path, function() return is_done end), function(now)
				if not now then
					model.close()
					return told(nil)
				end
				local across = max(1, floor(side))
				local function draw()
					if is_done or not now.is_whole() then return end
					is_done = true
					local view = cameras.frame(now.least, now.most)
					now.draw(cameras.project(view, across, across, now.least, now.most), across, across, function(image)
						now.close()
						model.close()
						told(image and { picture = image, is_shaped = true } or nil)
					end)
				end
				now.changed(draw)
				draw()
			end)
		end)
	end
	local own = { id = "model", shows = "files.file.File", open = open, small = small } --: is(own, way.Way)
	return own
end
