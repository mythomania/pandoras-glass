-- examples/falling.lua in a pretended window, with a pretended sound output.
local support = ...
local eq = support.eq

local T = {}

function T.balls_fall_and_are_heard()
	local bind, libraries = support.bind()
	bind.core.state.is_in_use = false
	local b2 = require("c.box2d")((assert(bind.all(libraries.box2d, support.root .. "/native/linux-" .. support.architecture .. "/libbox2d.so"))))
	local comp = support.compositor.new()
	local played, closed, frames = {}, false, 0
	local drawn = 0
	function comp.waiting()
		frames = frames + 1
		comp.now = comp.now + 16
		comp:frame()
		comp:release()
		if frames == 1400 then
			local px = comp:shown()
			for i = 0, px:size() - 1 do
				if px:get(i) ~= 0xff1e2127 then drawn = drawn + 1 end
			end
		end
		if frames == 1500 then comp:event(comp:id("xdg_toplevel"), 1, "") end
		return true
	end
	support.example("falling")({ now_ms = function() return comp.now end, glyphs = support.glyphs(), memory = support.memory,
		open_window = function(opts) return comp:open(opts) end,
		sound = { play = function(_, sound, options) played[#played + 1] = { sound = sound, volume = options.volume, frame = frames } end,
			close = function() closed = true end } }, b2, error)
	eq(closed, true)
	assert(#played > 20, #played .. " were heard")
	local loudest = 0
	for _, one in ipairs(played) do
		assert(one.volume > 0 and one.volume <= 0.4)
		loudest = math.max(loudest, one.volume)
		local samples = one.sound.read(0, one.sound.count)
		eq(samples:get(0), 0)
		assert(math.abs(samples:get(one.sound.count - 1)) < 1e-4)
	end
	assert(loudest > 0.1, loudest)
	-- Twelve balls of 0.22 m and more, of 60 pixels a meter.
	assert(drawn > 12 * 500, drawn)
	-- They come to rest and are quiet then.
	assert(played[#played].frame < 1200, played[#played].frame)
end

return T
