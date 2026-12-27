-- Shows a 3D model as frames rendered from a camera (model.camera). Dragging turns it, and the view can be moved and zoomed.
--
--   ways.new({ now_ms, opener }) -> a Way
--   Opener: everything.opening_models for windows, in_page.opening_models for web pages
--     open(around, told): told(opened); told(nil, why) if the model can't be read, told(nil) if there's no way to it
--     small(side, told, of): as Way's
--   Opened: cameras: those of the file that one can stand at, with the matrix and the field of view. lacks: what isn't shown of it
--     show(done): done(shown), or done(nil, why); once. close()
--     surface(is, wants) -> a document (ui.shown) that shows the last frame. is(): what it is and does. wants(w, h): called when it gets this size, in device pixels
--   Shown: load: nil, or it's only an image of the model, as it's large for this device, and load() loads it anyway; the Way says so and has the button. least, most: the corners of the box around it. draw(projection, w, h, done): done(whether there's a new frame, why not). changed(hear): hear() when the same call would give another frame
--
-- A frame is asked for when the view or the size changes, never while one is on its way, so the window doesn't wait
-- for the drawer: until the new frame is there, the last one is shown at the new size.
local cameras = require("model.camera")
local declared = require("data.declared")
local declared_settings = require("everything.declared_settings")
local changes = require("things.changes")
local choosers = require("ui.chooser")
local controls = require("ui.control")
local invoking = require("actions.invoking")
local json = require("web.json")
local shown = require("ui.shown")
local texts = require("unicode.texts")
local things = require("ui.things")
local timing = require("ui.timer")
local values = require("web.values")
local way = require("everything.way")

local M = {}

--: local Json = json.Json
-- is_mark: a few words for the line beside the name, instead of a notice.
--: Lack = { text = String, is_minor = Boolean, is_mark = Optional(Boolean) }
--: Shown = { least = List(Number), most = List(Number), lacks = List(Lack), draw = Function({ cameras.Projection, Number, Number, Function({ Boolean, Optional(String) }, {}) }, {}), changed = Function({ Function({}, {}) }, {}), load = Optional(Function({}, {})) }
-- front: a Scene's.
--: Opened = { cameras = List(cameras.Standing), front = Number, lacks = List(Lack), show = Function({ Function({ Optional(Shown), Optional(String) }, {}) }, {}),
--:     surface = Function({ Function({}, { controls.Is }), Function({ Number, Number }, {}) }, { shown.Shown }), close = Function({}, {}) }
--: Opener = { open = Function({ way.Around, Function({ Optional(Opened), Optional(String) }, {}) }, {}), small = Function({ Number, Function({ Optional(way.Small) }, {}), way.SmallOf }, {}) }
--: Options = { now_ms = Function({}, { Number }), opener = Opener }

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
-- What the held bindings with these ids move the view by: to the right, up and forward (camera.fly).
local FLIES = { ["fly forward"] = { 0, 0, 1 }, ["fly back"] = { 0, 0, -1 }, ["fly left"] = { -1, 0, 0 }, ["fly right"] = { 1, 0, 0 }, ["fly up"] = { 0, 1, 0 }, ["fly down"] = { 0, -1, 0 } }
--: is(FLIES, Map(String, List(Number)))
-- A second of flying moves by this much of the distance to the point that the view circles, so that a room and a ring both move sensibly, and zooming in slows it. FASTER: times this
-- with "fly faster" held. FLY_MS: between two moves. LONGEST_MS: a move counts as no longer than this, if the program was busy.
local FLY, FASTER, FLY_MS, LONGEST_MS = 0.4, 3, 16, 100
-- Said above a picture that stands for the model (Shown.load), with the button that loads it.
local STILL = "Large model: shown as an image."

local function is_model(name)
	--: is(name, String)
	local folded = texts.fold(name)
	return folded:find("%.glb$") ~= nil or folded:find("%.gltf$") ~= nil or folded:find("%.vrm$") ~= nil
end
--: is_function(is_model, { String }, { Boolean })

local function view_json(view)
	--: is(view, cameras.View)
	return { is = "object", fields = { x = view.target[1] or 0, y = view.target[2] or 0, z = view.target[3] or 0, yaw = view.yaw, pitch = view.pitch, distance = view.distance,
		field = view.field, half = view.half or 0 } }
end
--: is_function(view_json, { cameras.View }, { Json })

-- How near and how far a view can be, in diagonals of the box around the scene. Zooming in stops at the nearest.
local NEAREST, FARTHEST = 1e-6, 1e6
-- Zooming out stops where the picture is this many diagonals high, so that the scene is still a point of a few pixels.
local WIDEST = 200

-- What the settings say of the light, as a Projection has it.
local LIGHT, ABOVE, BELOW = 0.8, 0.35, 0.15
local function light_of(set)
	--: is(set, declared_settings.Model)
	local side, height = set.directional_light_azimuth_degrees.value * pi / 180, set.directional_light_elevation_degrees.value * pi / 180
	local around = set.ambient_light_intensity.value
	return { math.sin(side) * math.cos(height), math.sin(height), math.cos(side) * math.cos(height), LIGHT * set.directional_light_intensity.value, ABOVE * around, BELOW * around }
end
--: is_function(light_of, { declared_settings.Model }, { List(Number) })

-- How a model opens and is drawn with these settings.
local function opens(set)
	--: is(set, declared_settings.Model)
	return { light = light_of(set), field = set.camera_vertical_field_of_view_degrees.value * pi / 180, file_camera = set.open_at_first_file_camera.value, smooth = set.supersampling_per_axis.value }
end
--: is_function(opens, { declared_settings.Model }, { cameras.How })
M.opens = opens

-- The view that was stored, if it is one for a box with this diagonal.
local function view_of(saved, size)
	--: is(saved, Optional(Json)); is(size, Number)
	local stored = attempt(function()
		local f = values.fields(saved)
		local target = { values.number(f.x), values.number(f.y), values.number(f.z) }
		local yaw, pitch, distance, field = values.number(f.yaw), values.number(f.pitch), values.number(f.distance), values.number(f.field)
		-- NaN isn't as large as itself.
		for _, one in ipairs({ target[1] or 0, target[2] or 0, target[3] or 0, yaw }) do if one ~= one or math.abs(one) == math.huge then return nil end end
		if not (distance > size * NEAREST and distance < size * FARTHEST and field > 0.01 and field < pi - 0.01 and math.abs(pitch) < pi / 2) then return nil end
		-- A view stored before there were orthographic ones has none.
		local half = f.half and values.number(f.half) or 0
		if not (half >= 0 and half < size * FARTHEST) or half > 0 and not (half > size * NEAREST) then return nil end
		local view = { target = target, yaw = yaw, pitch = pitch, distance = distance, field = field, pose = nil, half = half > 0 and half or nil }
		--: is(view, cameras.View)
		return view
	end)
	return stored
end
--: is_function(view_of, { Optional(Json), Number }, { Optional(cameras.View) })

function M.new(o)
	--: is(o, Options)
	local function open(around, told)
		--: is(around, way.Around)
		--: is(told, Function({ Optional(way.View) }, {}))
		if not is_model(around.thing.name) then return told(nil) end
		o.opener.open(around, function(opened, why)
			if not opened then
				if why then around.refuse(why) end
				return told(nil)
			end
			local noted, timers = changes.new(), around.kept:timers()
			local showing, trouble, is_closed = nil, nil, false
			--: is(showing, Optional(Shown)); is(trouble, Optional(String))
			-- standing: which of the file's cameras the view is from, 0 for none.
			local view, opening, standing = nil, nil, 0
			--: is(view, Optional(cameras.View)); is(opening, Optional(cameras.View))
			-- wanted: the size in device pixels that the element has. took_ms: the last frame at full size.
			local wanted_w, wanted_h, is_drawing, is_stale, is_moving, took_ms = 0, 0, false, false, false, 0

			-- The light of the last picture that was asked for.
			local lit, smoothed = {}, 2 --: is(lit, List(Number))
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
				local projection = cameras.project(seen, w, h, now.least, now.most)
				local set = around.seen("model", around.thing).model
				local how = opens(set)
				lit, smoothed = how.light, how.smooth or 2
				-- What is drawn smaller to keep up isn't drawn larger for its edges.
				projection.light, projection.smooth = lit, by == 1 and smoothed or 1
				now.draw(projection, w, h, function(is_new, stops)
					is_drawing = false
					if is_closed then return end
					if is_new then
						if by == 1 then took_ms = o.now_ms() - began end
						if trouble then
							trouble = nil
							noted:wrote("says")
						end
					elseif stops ~= trouble then
						trouble = stops and "Can't show this model: " .. stops .. "."
						noted:wrote("says")
					end
					if is_stale or is_new and by ~= 1 and not is_moving then request() end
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

			-- held: what the drag that is going on does, and where the pointer was last.
			local held, held_x, held_y, asks = nil, 0, 0, true
			--: is(held, Optional(String))
			local wheel = function(_, _, _) end
			--: is(wheel, Function({ Number, Number, Number }, {}))
			local function point(p)
				--: is(p, controls.Pointing)
				local seen = view
				if p.is == "wheel" and seen then
					-- With Ctrl it never comes here: the control's zoom has it (ui.input).
					if p.dy == 0 or around.drag_of("content:" .. (p.shift and "shift+" or "") .. "wheel") ~= "zoom view" then return false end
					wheel(p.dy, p.x, p.y)
					return true
				elseif p.is == "press" and seen then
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
				local seen, now = view, showing
				if not seen or not now then return end
				local new = cameras.zoom(seen, by, (2 * x - size_w) / size_h, (2 * y - size_h) / size_h)
				local away, size = new.half or new.distance, cameras.measure(now.least, now.most)
				local shown = 2 * (new.half or new.distance * math.tan(new.field / 2))
				if not (away > size * NEAREST) or by < 1 and not (shown < size * WIDEST) then return end
				moved()
				look(new)
			end
			--: is_function(zoom_at, { Number, Number, Number }, {})
			wheel = function(dy, x, y) zoom_at(1.01 ^ -max(-20, min(20, dy)), x, y) end
			local is = { role = "img", name = around.thing.name, focusable = true, asks = true, point = function(p)
				size_w, size_h = p.w, p.h
				return point(p)
			end, pan = function(dx, dy)
				local seen = view
				if not seen then return end
				moved()
				look(cameras.move(seen, -dx / max(1, size_h), dy / max(1, size_h)))
			end, can_pan = function() return view ~= nil end, zoom = function(dy, x, y) wheel(dy, x, y) end, focused = function() asks = false end }
			--: is(is, controls.Is)
			local document = opened.surface(function()
				is.asks = asks
				return is
			end, function(w, h)
				wanted_w, wanted_h = w, h
				request()
			end)

			-- flying: the held ids of FLIES. Several at once add up, and a diagonal is as fast as a straight line.
			local flying, is_faster, flies, flew_at = {}, false, nil, 0
			--: is(flying, Set(String)); is(flies, Optional(timing.Timer))
			local function fly()
				flies = nil
				local seen = view
				if is_closed or not seen then return end
				local right, up, forward = 0, 0, 0
				for id in pairs(flying) do
					local by = FLIES[id] or {}
					right, up, forward = right + (by[1] or 0), up + (by[2] or 0), forward + (by[3] or 0)
				end
				if next(flying) == nil then return end
				local now = o.now_ms()
				local long = math.sqrt(right * right + up * up + forward * forward)
				if long > 0 then
					local by = (seen.half and 2 * seen.half or seen.distance) * FLY * (is_faster and FASTER or 1) * min(LONGEST_MS, now - flew_at) / 1000 / long
					moved()
					look(cameras.fly(seen, right * by, up * by, forward * by))
				end
				flew_at = now
				flies = timers:after(FLY_MS, fly)
			end
			local function hold(id, is_down)
				--: is(id, String); is(is_down, Boolean)
				if id == "fly faster" then
					is_faster = is_down
					return view ~= nil
				end
				if not FLIES[id] or not view then return false end
				if is_down then flying[id] = true else flying[id] = nil end
				if is_down and not flies then
					flew_at = o.now_ms()
					flies = timers:after(FLY_MS, fly)
				end
				return true
			end
			--: is_function(hold, { String, Boolean }, { Boolean })

			local function stand(index)
				--: is(index, Number)
				local now, camera = showing, opened.cameras[index]
				if not now or not camera then return end
				standing = index
				noted:wrote("camera")
				look(cameras.stand(camera.pose, camera.field, now.least, now.most, camera.half > 0 and camera.half or nil))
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

			local chooser = { id = "camera", label = around.label("camera") or "Camera", says = function()
				noted:read("camera")
				local camera = opened.cameras[standing]
				return camera and camera.name or nil
			end, is_kept = function() return false end, clear = nil, field = nil, groups = function()
				noted:read("camera")
				local choices = { { id = "0", label = "Orbit", is_on = standing == 0 } }
				--: is(choices, List(choosers.Choice))
				for index, camera in ipairs(opened.cameras) do choices[#choices + 1] = { id = ("%d"):format(index), label = camera.name, is_on = standing == index } end
				return { { label = "", is = "one", choices = choices } }
			end, pick = function(id)
				if id == "0" then return reset() end
				for index in ipairs(opened.cameras) do if id == ("%d"):format(index) then return stand(index) end end
			end }
			--: is(chooser, choosers.Chooser)
			local has_cameras = #opened.cameras > 0

			local function behind() return around.tried_background() and "color" or around.seen("model", around.thing).behind end
			--: is_function(behind, {}, { String })
			local function action(id, run)
				--: is(id, String); is(run, Function({}, {}))
				return { id = id, needs = {}, run = function(_, context)
					run()
					context.finish()
				end }
			end
			--: is_function(action, { String, Function({}, {}) }, { invoking.Action })

			opened.show(function(now, stops)
				if is_closed then return end
				if not now then
					trouble = "Can't show this model: " .. (stops or "it can't be drawn") .. "."
					return noted:wrote("says")
				end
				showing = now
				local set = around.seen("model", around.thing).model
				local how = opens(set)
				local first, camera = cameras.frame(now.least, now.most, how.field, opened.front), opened.cameras[1]
				local stored = view_of(around.saved, cameras.measure(now.least, now.most))
				opening, view = first, stored or first
				if camera and not stored and how.file_camera then
					standing, view = 1, cameras.stand(camera.pose, camera.field, now.least, now.most, camera.half > 0 and camera.half or nil)
				end
				now.changed(function()
					noted:wrote("says")
					request()
				end)
				noted:wrote("says")
				request()
			end)

			told({ page = function()
				local name = around.thing.name
				-- The settings may have changed the light.
				local set = around.seen("model", around.thing).model
				local how = opens(set)
				local light, is_other = how.light, (how.smooth or 2) ~= smoothed
				for i = 1, 6 do is_other = is_other or light[i] ~= lit[i] end
				if is_other and #lit > 0 then request() end
				noted:read("says")
				local sheet, top = around.seen("model", around.thing).picture(behind(), around.tried_background()), {} --: is(top, List(things.Thing))
				local now = showing
				local load = now and now.load
				if load then
					top[#top + 1] = { kind = "text", key = "still", look = sheet.trouble, text = STILL }
					top[#top + 1] = { kind = "group", key = "still ways", look = sheet.both, children = { { kind = "button", key = "model_load_anyway", look = sheet.choice, text = around.label("model_load_anyway"), press = load } } }
				end
				return { title = name, look = sheet, top = top, main = { kind = "document", key = "model", document = "model", label = name } }
			end, documents = function() return document end, size = function(w, h)
				return min(WIDE, w or WIDE), min(HIGH, h or HIGH)
			end, zoom = function(by)
				if by then zoom_at(by, size_w / 2, size_h / 2) else reset() end
			end, about = function()
				noted:read("says")
				-- What isn't worth a notice, but is to be seen: fewer pixels in its textures than the file has.
				local now, out = showing, nil --: is(out, Optional(String))
				for _, lack in ipairs(now and now.lacks or opened.lacks) do
					if lack.is_mark then out = out and out .. " · " .. lack.text or lack.text end
				end
				return out
			end, hold = hold, behind = behind, takes = function()
				-- As a picture with clear parts: where nothing of the model is drawn, the pointer goes to what is behind the window.
				if behind() ~= "nothing" then return nil end
				return {}
			end, says = function()
				noted:read("says")
				if trouble then return trouble end
				local now = showing
				for _, lack in ipairs(now and now.lacks or opened.lacks) do
					if not lack.is_minor and not lack.is_mark then return lack.text end
				end
				return nil
			end, out = function()
				local seen = view
				return seen and view_json(seen) or around.saved or { is = "null" }
			end, choosers = function() return has_cameras and { chooser } or {} end, actions = function()
				if not view then return {} end
				local all = { action("reset_view", reset), action("turn_left", function() turn(-STEP, 0) end), action("turn_right", function() turn(STEP, 0) end),
					action("turn_up", function() turn(0, STEP) end), action("turn_down", function() turn(0, -STEP) end) }
				local now = showing
				local load = now and now.load
				if load then all[#all + 1] = action("model_load_anyway", load) end
				local change = around.change_model
				if not change then return all end
				-- Each changes what the settings say of this model, from what counts for it now. of: that setting. is_field: it's the field of view.
				local function step(id, of, by, least, most, turns, is_field)
					--: is(id, String); is(of, Function({ declared_settings.Model }, { declared.Setting(Number) })); is(by, Number); is(least, Number); is(most, Number); is(turns, Boolean); is(is_field, Boolean)
					all[#all + 1] = action(id, function()
						local new = of(around.seen("model", around.thing).model).value + by
						if turns then new = (new - least) % (most - least) + least else new = max(least, min(most, new)) end
						-- The file says 19.377, not 19.377467707849391.
						new = floor(new * 1000 + 0.5) / 1000
						change(function(own) return of(own).to(new) end)
						local seen = view
						if is_field and seen and not seen.pose and not seen.half then
							look(cameras.zoom({ target = seen.target, yaw = seen.yaw, pitch = seen.pitch, distance = seen.distance, field = new * pi / 180, pose = nil, half = nil }, 1, 0, 0))
						end
					end)
				end
				--: is_function(step, { String, Function({ declared_settings.Model }, { declared.Setting(Number) }), Number, Number, Number, Boolean, Boolean }, {})
				local function light(own) return own.directional_light_intensity end
				--: is_function(light, { declared_settings.Model }, { declared.Setting(Number) })
				local function ambient(own) return own.ambient_light_intensity end
				--: is_function(ambient, { declared_settings.Model }, { declared.Setting(Number) })
				local function side(own) return own.directional_light_azimuth_degrees end
				--: is_function(side, { declared_settings.Model }, { declared.Setting(Number) })
				local function height(own) return own.directional_light_elevation_degrees end
				--: is_function(height, { declared_settings.Model }, { declared.Setting(Number) })
				local function field(own) return own.camera_vertical_field_of_view_degrees end
				--: is_function(field, { declared_settings.Model }, { declared.Setting(Number) })
				local function samples(own) return own.supersampling_per_axis end
				--: is_function(samples, { declared_settings.Model }, { declared.Setting(Number) })
				step("model_light_stronger", light, 0.25, 0, 10, false, false)
				step("model_light_weaker", light, -0.25, 0, 10, false, false)
				step("model_around_stronger", ambient, 0.25, 0, 10, false, false)
				step("model_around_weaker", ambient, -0.25, 0, 10, false, false)
				step("model_light_left", side, -15, -180, 180, true, false)
				step("model_light_right", side, 15, -180, 180, true, false)
				step("model_light_higher", height, 15, -90, 90, false, false)
				step("model_light_lower", height, -15, -90, 90, false, false)
				step("model_wider", field, 5, 1, 170, false, true)
				step("model_narrower", field, -5, 1, 170, false, true)
				step("model_smoother", samples, 1, 1, 3, false, false)
				step("model_rougher", samples, -1, 1, 3, false, false)
				all[#all + 1] = action("model_file_camera", function() change(function(own) return own.open_at_first_file_camera.to(not around.seen("model", around.thing).model.open_at_first_file_camera.value) end) end)
				return all
			end, looked = function() end, close = function(done)
				is_closed = true
				opened.close()
				done()
			end })
		end)
	end
	local function small(_, _, side, told, of)
		--: is(side, Number); is(told, Function({ Optional(way.Small) }, {})); is(of, way.SmallOf)
		if not is_model(of.name) then return told(nil) end
		o.opener.small(side, told, of)
	end
	local own = { id = "model", shows = "files.file.File", open = open, small = small } --: is(own, way.Way)
	return own
end
--: is_function(M.new, { Options }, { way.Way })

return M
