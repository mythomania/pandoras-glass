-- Checks every primitive of a scene against its bytes (scene.check_primitive), a little at a time, so that a large
-- model doesn't hold up everything else.
--
--   checking.run({ wake, now_ms }, scene, views, is_closed, done)
--     views: for each buffer that could be read, by its index, the memory with all of it
--     is_closed(): nobody wants it anymore, and done isn't called
--     done(has, damaged): has(mesh, primitive) -> whether that one is sound, and then the primitive has its boxes
--       (scene.Primitive's least, most, boxes, sizes). damaged: a line for each that isn't
-- Each primitive of each mesh is checked once, however many nodes show it.
local memories = require("bind.memory")
local scenes = require("model.scene")

local M = {}

-- So long at a time (ms), and so many indices and vertices between two looks at the clock.
local SLICE_MS, ELEMENTS = 4, 20000

--: Tools = { wake = Function({ Function({}, {}), Optional(Number) }, {}), now_ms = Function({}, { Number }) }
--: Has = Function({ Number, Number }, { Boolean })

function M.run(o, scene, views, is_closed, done)
	--: is(o, Tools); is(scene, scenes.Scene); is(views, Map(Number, memories.View))
	--: is(is_closed, Function({}, { Boolean })); is(done, Function({ Has, List(String) }, {}))
	local sound = {} --: is(sound, Map(Number, Set(Number)))
	local mesh, number, checking, damaged = 1, 1, nil, {}
	--: is(checking, Optional(scenes.Checking)); is(damaged, List(String))
	local has = function(of, primitive)
		local set = sound[of]
		return set ~= nil and set[primitive] == true
	end
	--: is(has, Has)
	local function go_on()
		if is_closed() then return end
		local until_ms = o.now_ms() + SLICE_MS
		repeat
			local of = scene.meshes[mesh]
			if not of then return done(has, damaged) end
			local primitive = of.primitives[number]
			if not primitive then
				mesh, number = mesh + 1, 1
			else
				local now = checking or scenes.check_primitive(primitive, views)
				checking = now
				local result = now.check_more(ELEMENTS)
				local is_over = true
				if result.is == "sound" then
					primitive.least, primitive.most, primitive.boxes, primitive.sizes = result.least, result.most, result.boxes, result.sizes
					local set = sound[mesh] or {}
					--: is(set, Set(Number))
					set[number], sound[mesh] = true, set
				elseif result.is == "damaged" then
					damaged[#damaged + 1] = (of.name ~= "" and of.name or "mesh " .. mesh) .. ", part " .. number .. ": " .. result.why
				else
					is_over = false
				end
				if is_over then number, checking = number + 1, nil end
			end
		until o.now_ms() >= until_ms
		o.wake(go_on, 0)
	end
	go_on()
end
--: is_function(M.run, { Tools, scenes.Scene, Map(Number, memories.View), Function({}, { Boolean }), Function({ Has, List(String) }, {}) }, {})

return M
