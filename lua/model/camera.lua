-- From where a scene (model.scene) is looked at, and the numbers a drawer needs for it. Coordinates are the scene's:
-- right-handed, Y up. Angles are radians, and a matrix is 16 numbers, column by column.
--
-- A View circles a point: `target` is looked at from `distance` away. `yaw` turns the viewer around the Y axis (0: on
-- the +Z side, positive: toward +X) and `pitch` lifts it (positive: above). `field` is the angle from the bottom to
-- the top of the frame. `pose`: while it's there, the view is exactly that of a camera of the file, whose node has
-- this matrix; turning lets go of it, moving and zooming keep it. `half`: while it's there, what is far is as large as
-- what is near (orthographic), and this is half of the height that the frame shows, in the scene's units.
--
--   camera.measure(least, most) -> the diagonal of the box between these corners, 2 for one without a size
--   camera.frame(least, most, field, front) -> the View at opening: all of the box between these corners, from the front right, a bit above.
--     front: a Scene's; nil: 0
--   camera.stand(pose, field, least, most, half) -> the View of a camera of the file. half: of an orthographic one; then
--     `field` only says how far away the viewer stands
--   camera.turn(view, by_yaw, by_pitch) -> a View
--   camera.move(view, right, up) -> a View moved by these parts of the frame's height
--   camera.fly(view, right, up, forward) -> a View moved by these lengths in the scene's units: to the viewer's right, up in the scene (+Y) and along the view. The point it circles moves with it
--   camera.zoom(view, by, x, y) -> a View `by` times closer (by > 1) toward what is at x, y: -1 to 1 from the middle,
--     x to the right and y down, y in halves of the height and x in the same unit
--   camera.project(view, w, h, least, most) -> a Projection for a frame of w x h that cuts nothing of the box away
local M = {}

local sin, cos, tan, sqrt, max, min, pi = math.sin, math.cos, math.tan, math.sqrt, math.max, math.min, math.pi

-- A camera of the file: where one can stand.
-- half: of an orthographic camera, half of the height that it shows; 0 for one with perspective.
--: Standing = { name = String, field = Number, pose = List(Number), half = Number }
--: View = { target = List(Number), yaw = Number, pitch = Number, distance = Number, field = Number, pose = Optional(List(Number)), half = Optional(Number) }
-- to_screen: from the scene to Vulkan's clip space (y down), with the depth turned around: 1 at the nearest that is drawn, toward 0 far away.
-- A 32-bit float then tells distances apart by about a ten-millionth of themselves at every distance, and no far end cuts anything off. eye: where the viewer is.
-- light: where the light comes from in the scene (x, y, z, of length 1), how strong it is, and how strong the light
-- from around is from above and from below; without it, the drawer's own.
--: Projection = { to_screen = List(Number), eye = List(Number), light = Optional(List(Number)), smooth = Optional(Number) }
-- How a model is seen when it opens: the light as a Projection has it, the free camera's angle of view (nil: the usual
-- one), and whether it's seen from the first camera of its file if it has one.
--: How = { light = List(Number), field = Optional(Number), file_camera = Boolean, smooth = Optional(Number) }

-- The steepest that the viewer looks down or up: at the poles left and right have no meaning.
local STEEPEST = pi / 2 - 0.01
local FIELD = 0.6
M.FIELD = FIELD
-- How much of the frame's height the box's sphere takes at opening.
local FILLS = 0.9
-- The nearest that is drawn, as a part of the farthest, where the viewer is inside the scene.
local NEAREST = 1e-6

--: Point = { x = Number, y = Number, z = Number }

local function point(list, first)
	--: is(list, List(Number)); is(first, Number)
	return { x = list[first] or 0, y = list[first + 1] or 0, z = list[first + 2] or 0 }
end
--: is_function(point, { List(Number), Number }, { Point })

-- a + by * b
local function add(a, by, b)
	--: is(a, Point); is(by, Number); is(b, Point)
	return { x = a.x + by * b.x, y = a.y + by * b.y, z = a.z + by * b.z }
end
--: is_function(add, { Point, Number, Point }, { Point })

local function dot(a, b)
	--: is(a, Point); is(b, Point)
	return a.x * b.x + a.y * b.y + a.z * b.z
end
--: is_function(dot, { Point, Point }, { Number })

-- The viewer's axes: to the right, up, and backward (away from the target).
local function axes(view)
	--: is(view, View)
	local pose = view.pose
	if pose then return point(pose, 1), point(pose, 5), point(pose, 9) end
	local sy, cy, sp, cp = sin(view.yaw), cos(view.yaw), sin(view.pitch), cos(view.pitch)
	return { x = cy, y = 0, z = -sy }, { x = -sp * sy, y = cp, z = -sp * cy }, { x = cp * sy, y = sp, z = cp * cy }
end
--: is_function(axes, { View }, { Point, Point, Point })

-- The middle of a box and half of its diagonal, 1 for a box without a size.
local function sphere(least, most)
	--: is(least, List(Number)); is(most, List(Number))
	local low, high = point(least, 1), point(most, 1)
	local across = add(high, -1, low)
	local radius = sqrt(dot(across, across)) / 2
	return add(low, 0.5, across), radius > 0 and radius or 1
end
--: is_function(sphere, { List(Number), List(Number) }, { Point, Number })

function M.measure(least, most)
	--: is(least, List(Number)); is(most, List(Number))
	local _, radius = sphere(least, most)
	return 2 * radius
end
--: is_function(M.measure, { List(Number), List(Number) }, { Number })

function M.frame(least, most, field, front)
	--: is(least, List(Number)); is(most, List(Number)); is(field, Optional(Number)); is(front, Optional(Number))
	local middle, radius = sphere(least, most)
	local angle = field and max(0.01, min(pi - 0.01, field)) or FIELD
	return { target = { middle.x, middle.y, middle.z }, yaw = 0.5 + (front or 0), pitch = 0.35, distance = radius / sin(angle / 2) / FILLS, field = angle, pose = nil, half = nil }
end
--: is_function(M.frame, { List(Number), List(Number), Optional(Number), Optional(Number) }, { View })

-- pose: the matrix of the camera's node, to the scene. Its axes are brought to length 1; a node that is scaled to
-- nothing gives the opening view.
function M.stand(pose, field, least, most, half)
	--: is(pose, List(Number)); is(field, Number); is(half, Optional(Number))
	--: is(least, List(Number)); is(most, List(Number))
	local own = {}
	--: is(own, List(Number))
	for column = 0, 2 do
		local axis = point(pose, 4 * column + 1)
		local by = sqrt(dot(axis, axis))
		if not (by > 0) or by == math.huge then return M.frame(least, most) end
		for _, one in ipairs({ axis.x / by, axis.y / by, axis.z / by, pose[4 * column + 4] or 0 }) do own[#own + 1] = one end
	end
	for i = 13, 16 do own[#own + 1] = pose[i] or 0 end
	local middle = sphere(least, most)
	local eye, back = point(own, 13), point(own, 9)
	-- The point that it circles when it's turned: the one on its line of sight that is nearest to the middle.
	local from_middle = add(eye, -1, middle)
	local along = dot(from_middle, back)
	local distance = along > 0 and along or sqrt(dot(from_middle, from_middle))
	if not (distance > 0) then distance = 1 end
	local target = add(eye, -distance, back)
	return { target = { target.x, target.y, target.z }, yaw = math.atan2(back.x, back.z), pitch = math.asin(max(-1, min(1, back.y))), distance = distance,
		field = max(0.01, min(pi - 0.01, field)), pose = own, half = half and half > 0 and half < math.huge and half or nil }
end
--: is_function(M.stand, { List(Number), Number, List(Number), List(Number), Optional(Number) }, { View })

function M.turn(view, by_yaw, by_pitch)
	--: is(view, View); is(by_yaw, Number); is(by_pitch, Number)
	return { target = view.target, yaw = (view.yaw + by_yaw) % (2 * pi), pitch = max(-STEEPEST, min(STEEPEST, view.pitch + by_pitch)),
		distance = view.distance, field = view.field, pose = nil, half = view.half }
end
--: is_function(M.turn, { View, Number, Number }, { View })

local function moved(view, target, distance, half)
	--: is(view, View); is(target, Point); is(distance, Number); is(half, Optional(Number))
	local pose, old = view.pose, view.pose
	if old then
		local _, _, back = axes(view)
		local eye = add(target, distance, back)
		local new = {} --: is(new, List(Number))
		for i = 1, 12 do new[#new + 1] = old[i] or 0 end
		for _, one in ipairs({ eye.x, eye.y, eye.z, 1 }) do new[#new + 1] = one end
		pose = new
	end
	return { target = { target.x, target.y, target.z }, yaw = view.yaw, pitch = view.pitch, distance = distance, field = view.field, pose = pose, half = half }
end
--: is_function(moved, { View, Point, Number, Optional(Number) }, { View })

function M.move(view, right, up)
	--: is(view, View); is(right, Number); is(up, Number)
	local across, above = axes(view)
	local size = 2 * (view.half or view.distance * tan(view.field / 2))
	return moved(view, add(add(point(view.target, 1), size * right, across), size * up, above), view.distance, view.half)
end
--: is_function(M.move, { View, Number, Number }, { View })

function M.fly(view, right, up, forward)
	--: is(view, View); is(right, Number); is(up, Number); is(forward, Number)
	local across, _, back = axes(view)
	return moved(view, add(add(add(point(view.target, 1), right, across), up, { x = 0, y = 1, z = 0 }), -forward, back), view.distance, view.half)
end
--: is_function(M.fly, { View, Number, Number, Number }, { View })

function M.zoom(view, by, x, y)
	--: is(view, View); is(by, Number); is(x, Number); is(y, Number)
	if not (by > 0) then return view end
	local across, above = axes(view)
	local flat = view.half
	local half = flat or view.distance * tan(view.field / 2)
	-- What is under the pointer in the target's plane stays under it.
	local keeps = 1 - 1 / by
	return moved(view, add(add(point(view.target, 1), x * half * keeps, across), -y * half * keeps, above), flat and view.distance or view.distance / by, flat and flat / by)
end
--: is_function(M.zoom, { View, Number, Number, Number }, { View })

function M.project(view, w, h, least, most)
	--: is(view, View); is(w, Number); is(h, Number)
	--: is(least, List(Number)); is(most, List(Number))
	local across, above, back = axes(view)
	local eye = add(point(view.target, 1), view.distance, back)
	local middle, radius = sphere(least, most)
	local from_middle = add(eye, -1, middle)
	local away = sqrt(dot(from_middle, from_middle))
	local far = (away + radius) * 1.01
	local near = max((away - radius) * 0.99, far * NEAREST)
	local ex, ey, ez = -dot(across, eye), -dot(above, eye), -dot(back, eye)
	local flat = view.half
	if flat then
		-- The viewer may stand inside the box: nothing is cut away before it.
		local first = away - radius * 1.01
		local sx, sy, sz = h / w / flat, -1 / flat, -1 / (far - first)
		return { to_screen = {
			sx * across.x, sy * above.x, -sz * back.x, 0,
			sx * across.y, sy * above.y, -sz * back.y, 0,
			sx * across.z, sy * above.z, -sz * back.z, 0,
			sx * ex, sy * ey, 1 - sz * (ez + first), 1,
		}, eye = { eye.x, eye.y, eye.z } }
	end
	local f = 1 / tan(view.field / 2)
	local fx, fy = f * h / w, -f
	-- clip = P * V * point, with V's rows the axes and the eye moved to the origin.
	return { to_screen = {
		fx * across.x, fy * above.x, 0, -back.x,
		fx * across.y, fy * above.y, 0, -back.y,
		fx * across.z, fy * above.z, 0, -back.z,
		-- The depth is near / distance, with the far end at infinity: nothing is subtracted, so 32 bits lose nothing.
		fx * ex, fy * ey, near, -ez,
	}, eye = { eye.x, eye.y, eye.z } }
end
--: is_function(M.project, { View, Number, Number, List(Number), List(Number) }, { Projection })

return M
