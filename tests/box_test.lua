-- lua/bind with Box2D and Box3D: small programs that use them, and what is refused. What claims say is tested for libraries in
-- general in tests/bind/cases.lua.
local support = ...
local eq = support.eq
local bind, libraries = support.bind()
local collectgarbage = support.collectgarbage
local NATIVE = support.root .. "/native/linux-" .. support.architecture .. "/lib"

local function all(name)
	bind.core.state.is_in_use = false
	local library, problems = bind.all(libraries[name], NATIVE .. name .. ".so")
	return library or error(problems[1].file .. ": " .. problems[1].message)
end
local b2 = require("c.box2d")(all("box2d"))
local b3 = require("c.box3d")(all("box3d"))

local function refused(text, f, ...)
	local ok, why = pcall(f, ...)
	if ok then
		error("was let through, instead of: " .. text, 2)
	elseif not tostring(why):find(text, 1, true) then
		error("expected: " .. text .. ", got: " .. tostring(why), 2)
	end
end

local function point2(x, y)
	local point = b2.new.b2Vec2(1)
	point:set_x(0, x)
	point:set_y(0, y)
	return point
end

local function body2(world, type, x, y)
	local def = b2.new.b2BodyDef(1)
	def:set_type(0, type)
	def:set_position_x(0, x)
	def:set_position_y(0, y)
	return assert(b2.b2CreateBody(world, def))
end

local function box2(body, width, height, density)
	local def = b2.new.b2ShapeDef(1)
	def:set_density(0, density)
	def:set_enableContactEvents(0, true)
	return assert(b2.b2CreatePolygonShape(body, def, b2.b2MakeBox(width, height)))
end

-- A tower of boxes on the ground.
local function tower2()
	local world = assert(b2.b2CreateWorld(b2.new.b2WorldDef(1)))
	box2(body2(world, b2.b2_staticBody, 0, -1), 20, 1, 0)
	local boxes = {}
	for index = 1, 5 do
		boxes[index] = body2(world, b2.b2_dynamicBody, index * 0.1, index * 1.5)
		box2(boxes[index], 0.5, 0.5, 1)
	end
	return world, boxes
end

local function point3(x, y, z)
	local point = b3.new.b3Vec3(1)
	point:set_x(0, x)
	point:set_y(0, y)
	point:set_z(0, z)
	return point
end

local function body3(world, type, x, y, z)
	local def = b3.new.b3BodyDef(1)
	def:set_type(0, type)
	def:set_position_x(0, x)
	def:set_position_y(0, y)
	def:set_position_z(0, z)
	return assert(b3.b3CreateBody(world, def))
end

-- A cube of 1 m
local function cube3()
	local points = b3.new.b3Vec3(8)
	for index = 0, 7 do
		points:set_x(index, index % 2 - 0.5)
		points:set_y(index, math.floor(index / 2) % 2 - 0.5)
		points:set_z(index, math.floor(index / 4) - 0.5)
	end
	return assert(b3.b3CreateHull(points, 8))
end

-- Cubes that fall on ground of triangles.
local function tower3(workers)
	local def = b3.new.b3WorldDef(1)
	def:set_workerCount(0, workers)
	local world = assert(b3.b3CreateWorld(def))
	local shape = b3.new.b3ShapeDef(1)
	local mesh = assert(b3.b3CreateGridMesh(20, 20, 2, 1, true))
	assert(b3.b3CreateMeshShape(body3(world, b3.b3_staticBody, 0, 0, 0), shape, mesh, point3(1, 1, 1)))
	local hull, cubes = cube3(), {}
	for index = 1, 40 do
		cubes[index] = body3(world, b3.b3_dynamicBody, index % 4 * 1.5 - 3, 1 + math.floor(index / 4) * 1.5, index % 3 * 0.1)
		assert(b3.b3CreateHullShape(cubes[index], shape, hull))
	end
	return world, cubes, mesh, hull
end

local function places3(cubes)
	local list = {}
	for index, cube in ipairs(cubes) do
		local at = b3.b3Body_GetPosition(cube)
		list[index] = ("%.17g %.17g %.17g"):format(at:get_x(0), at:get_y(0), at:get_z(0))
	end
	return table.concat(list, "\n")
end

local T = {}

T["Box2D: boxes fall and touch"] = function()
	local world, boxes = tower2()
	local touched = 0
	for _ = 1, 120 do
		b2.b2World_Step(world, 1 / 60, 4)
		touched = touched + b2.b2World_GetContactEvents(world):get_beginCount(0)
	end
	eq(touched, 5)
	local at = b2.b2Body_GetPosition(boxes[1])
	eq(at:get_y(0) > 0.4 and at:get_y(0) < 0.6, true)
	b2.b2DestroyWorld(world)
end

T["Box2D: what is gone"] = function()
	local world, boxes = tower2()
	local shapes = b2.new.b2ShapeIds(4)
	eq(b2.b2Body_GetShapes(boxes[2], shapes), 1)
	local shape = assert(shapes:get_id(0))
	eq(b2.b2Shape_GetBody(shape), boxes[2])
	b2.b2DestroyBody(boxes[2])
	eq(shape:is_open(), false)
	refused("gone", b2.b2Shape_GetFriction, shape)
	refused("gone", b2.b2Body_GetPosition, boxes[2])
	b2.b2DestroyWorld(world)
	refused("gone", b2.b2Body_GetPosition, boxes[1])
	refused("gone", b2.b2World_Step, world, 1 / 60, 4)
end

T["Box2D: rays, filters and drawing call back"] = function()
	local world, boxes = tower2()
	local names = {}
	local filter = b2.new.b2QueryFilter(1)
	b2.b2World_CastRay(world, point2(-10, 1.5), point2(20, 0), filter, function(shape, at, _, fraction)
		names[#names + 1] = b2 and at:get_x(0)
		refused("while", b2.b2Shape_GetBody, shape)
		return fraction
	end)
	eq(#names, 1)
	b2.b2World_SetCustomFilterCallback(world, function() return false end)
	for _ = 1, 100 do
		b2.b2World_Step(world, 1 / 60, 4)
	end
	collectgarbage()
	local draw, polygons = b2.new.b2DebugDraw(1), 0
	draw:set_DrawSolidPolygonFcn(0, function(_, vertices) polygons = polygons + vertices:size() end)
	draw:set_drawShapes(0, true)
	b2.b2World_Draw(world, draw)
	eq(polygons > 0, true)
	eq(b2.b2Body_GetPosition(boxes[1]):get_y(0) < 0.5, true)
	b2.b2DestroyWorld(world)
end

T["Box2D: a snapshot brings everything back, and the same steps give the same bits"] = function()
	local world, boxes = tower2()
	local function run()
		for _ = 1, 100 do
			b2.b2World_Step(world, 1 / 60, 4)
		end
		local low, high = b2.b2World_GetStateHash(world)
		return low .. " " .. high
	end
	local image = b2.new.Bytes(b2.b2World_GetSnapshot(world))
	b2.b2World_GetSnapshot(world, image)
	local first = run()
	eq(b2.b2World_RestoreFromSnapshot(world, image), true)
	eq(b2.b2Body_GetPosition(boxes[1]):get_y(0), 1.5)
	eq(run(), first)
	refused("all that b2World_GetSnapshot wrote", b2.b2World_RestoreFromSnapshot, world, b2.new.Bytes(image:size()))
	b2.b2DestroyWorld(world)
end

T["Box2D: a loop of ground, a hinge, and what touches"] = function()
	local world = assert(b2.b2CreateWorld(b2.new.b2WorldDef(1)))
	local ground = body2(world, b2.b2_staticBody, 0, 0)
	local def, points, material = b2.new.b2ChainDef(1), b2.new.b2Vec2(4), b2.new.b2SurfaceMaterial(1)
	-- Clockwise, as it's solid on the right of each segment, which is inside here.
	for index, at in ipairs({ { 10, 5 }, { 10, -5 }, { -10, -5 }, { -10, 5 } }) do
		points:set_x(index - 1, at[1])
		points:set_y(index - 1, at[2])
	end
	def:set_points(0, points)
	def:set_materials(0, material)
	refused("true", b2.b2CreateChain, ground, def)
	def:set_isLoop(0, true)
	points:set_x(1, 10)
	points:set_y(1, 5)
	refused("farther than", b2.b2CreateChain, ground, def)
	points:set_y(1, -5)
	local chain = assert(b2.b2CreateChain(ground, def))
	eq(b2.b2Chain_GetSegmentCount(chain), 4)

	local one, other = body2(world, b2.b2_dynamicBody, 0, 0), body2(world, b2.b2_dynamicBody, 1, 0)
	box2(one, 0.5, 0.1, 1)
	box2(other, 0.5, 0.1, 1)
	local hinge = b2.new.b2RevoluteJointDef(1)
	hinge:set_base_bodyIdA(0, one)
	hinge:set_base_bodyIdB(0, one)
	refused("same", b2.b2CreateRevoluteJoint, world, hinge)
	hinge:set_base_bodyIdB(0, other)
	hinge:set_base_localFrameA_p_x(0, 0.5)
	hinge:set_base_localFrameB_p_x(0, -0.5)
	local joint = assert(b2.b2CreateRevoluteJoint(world, hinge))
	refused("b2Joint_GetType", b2.b2WheelJoint_GetSpringHertz, joint)
	for _ = 1, 120 do
		b2.b2World_Step(world, 1 / 60, 4)
	end
	eq(b2.b2Joint_GetLinearSeparation(joint) < 0.01, true)
	local contacts = b2.new.b2ContactData(8)
	eq(b2.b2Body_GetContactData(one, contacts) > 0, true)
	local contact = assert(contacts:get_contactId(0))
	eq(b2.b2Contact_GetData(contact):get_manifold_pointCount(0) > 0, true)
	b2.b2DestroyBody(one)
	eq(joint:is_open(), false)
	eq(contact:is_open(), false)
	b2.b2DestroyWorld(world)
	eq(chain:is_open(), false)
end

T["Box2D: a recording is played again"] = function()
	local world, boxes = tower2()
	local recording = assert(b2.b2CreateRecording(0))
	b2.b2World_StartRecording(world, recording)
	refused("since b2World_StartRecording", b2.b2World_SetCustomFilterCallback, world, function() return true end)
	for step = 1, 60 do
		if step == 30 then
			b2.b2Body_ApplyLinearImpulseToCenter(boxes[5], point2(5, 0), true)
		end
		b2.b2World_Step(world, 1 / 60, 4)
	end
	b2.b2World_StopRecording(world)
	local data = assert(b2.b2Recording_GetData(recording))
	eq(b2.b2ValidateRecording(data, 1), true)
	local replay = assert(b2.b2CreateReplay(data, 1))
	local frames = 0
	while b2.b2Replay_StepFrame(replay) do
		frames = frames + 1
	end
	eq(frames, 60)
	eq(b2.b2Replay_HasDiverged(replay), false)
	refused("all that", b2.b2CreateReplay, b2.new.Bytes(100), 1)
	b2.b2DestroyReplay(replay)
	b2.b2DestroyWorld(world)
end

T["Box3D: the same steps give the same bits, on one thread and on four"] = function()
	local all_places = {}
	for turn, workers in ipairs({ 1, 4, 4 }) do
		local world, cubes = tower3(workers)
		for _ = 1, 100 do
			b3.b3World_Step(world, 1 / 60, 4)
		end
		all_places[turn] = places3(cubes)
		eq(b3.b3Body_GetPosition(cubes[1]):get_y(0) > 0.4, true)
		b3.b3DestroyWorld(world)
	end
	eq(all_places[2], all_places[1])
	eq(all_places[3], all_places[1])
end

T["Box3D: what is gone, and what a shape needs"] = function()
	local world, cubes, mesh, hull = tower3(1)
	refused("b3Body_GetType", b3.b3CreateMeshShape, cubes[1], b3.new.b3ShapeDef(1), mesh, point3(1, 1, 1))
	-- A shape has its own copy of a hull, but not of a mesh, which therefore stays in C as long as the shape.
	b3.b3DestroyHull(hull)
	b3.b3DestroyMesh(mesh)
	eq(mesh:is_open(), false)
	refused("", b3.b3CreateHullShape, cubes[1], b3.new.b3ShapeDef(1), hull)
	for _ = 1, 60 do
		b3.b3World_Step(world, 1 / 60, 4)
	end
	eq(b3.b3Body_GetPosition(cubes[1]):get_y(0) > 0.4, true)
	b3.b3DestroyBody(cubes[1])
	refused("gone", b3.b3Body_GetPosition, cubes[1])
	b3.b3DestroyWorld(world)
	refused("gone", b3.b3Body_GetPosition, cubes[2])
end

T["Box3D: height fields, rays and drawing call back"] = function()
	local world = assert(b3.b3CreateWorld(b3.new.b3WorldDef(1)))
	local field, heights = b3.new.b3HeightFieldDef(1), b3.new.Floats(9)
	heights:set(4, 2)
	field:set_countX(0, 3)
	field:set_countZ(0, 3)
	field:set_heights(0, heights)
	field:set_scale_x(0, 5)
	field:set_scale_y(0, 1)
	field:set_scale_z(0, 5)
	field:set_globalMinimumHeight(0, -10)
	field:set_globalMaximumHeight(0, 10)
	field:set_materialIndices(0, b3.new.Bytes(4))
	local hill = assert(b3.b3CreateHeightField(field))
	local ground = assert(b3.b3CreateHeightFieldShape(body3(world, b3.b3_staticBody, 0, 0, 0), b3.new.b3ShapeDef(1), hill))
	field:set_heights(0, b3.new.Floats(8))
	refused("needs 9 elements", b3.b3CreateHeightField, field)
	local hits = {}
	b3.b3World_CastRay(world, point3(5, 9, 5), point3(0, -20, 0), b3.new.b3QueryFilter(1), function(shape, at)
		eq(shape, ground)
		hits[#hits + 1] = at:get_y(0)
		return 1
	end)
	eq(#hits, 1)
	eq(math.abs(hits[1] - 2) < 0.02, true)
	-- C gives a transform of 28 bytes on the stack here.
	local ball, sphere = body3(world, b3.b3_dynamicBody, 1, 7, 3), b3.new.b3Sphere(1)
	sphere:set_radius(0, 0.5)
	assert(b3.b3CreateSphereShape(ball, b3.new.b3ShapeDef(1), sphere))
	b3.b3Body_SetName(ball, "ball")
	local draw, seen = b3.new.b3DebugDraw(1), {}
	draw:set_DrawTransformFcn(0, function(transform)
		seen[#seen + 1] = transform:get_p_x(0) .. " " .. transform:get_p_y(0) .. " " .. transform:get_p_z(0) .. " "
			.. transform:get_q_s(0)
	end)
	draw:set_drawMass(0, true)
	b3.b3World_Draw(world, draw, 1, 2 ^ 32 - 1)
	eq(table.concat(seen, "\n"), "1 7 3 1")
	b3.b3DestroyWorld(world)
end

T["Box3D: a recording is played again"] = function()
	local world = tower3(1)
	local recording = assert(b3.b3CreateRecording(0))
	b3.b3World_StartRecording(world, recording)
	for _ = 1, 60 do
		b3.b3World_Step(world, 1 / 60, 4)
	end
	b3.b3World_StopRecording(world)
	local data = assert(b3.b3Recording_GetData(recording))
	local player, frames = assert(b3.b3RecPlayer_Create(data, 1)), 0
	while b3.b3RecPlayer_StepFrame(player) do
		frames = frames + 1
	end
	eq(frames, 60)
	eq(b3.b3RecPlayer_HasDiverged(player), false)
	refused("all that", b3.b3RecPlayer_Create, b3.new.Bytes(100), 1)
	b3.b3RecPlayer_Destroy(player)
	b3.b3DestroyWorld(world)
end

return T
