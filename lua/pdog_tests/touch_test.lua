-- Fingers (window.touch), on the compositor of lua/pdog_tests/compositor.lua: messages
-- made up by the text of wl_touch, as no hidden compositor sends any.
local support = ...
local wire = require("wayland.wire_format")

local compositor = support.compositor
local eq, draw = support.eq, compositor.draw
local u32 = wire.u32

local function fixed(v) return u32(math.floor(v * 256)) end

local T = {}

local function shown(events)
	local out = {}
	for i, e in ipairs(events) do
		out[i] = e.discriminator:gsub("^touch_", "") .. " " .. e.id .. (e.x and (" %g,%g"):format(e.x, e.y) or "")
			.. (e.popup and " popup" or "")
	end
	return table.concat(out, "; ")
end

local function with_touch(globals)
	globals = globals or {}
	globals.wl_seat = 8
	local comp = compositor.new({ globals = globals })
	local win = comp:open({ touch = true })
	comp:event(comp:id("wl_seat"), 0, u32(4))
	win:poll(0)
	local id = comp:id("wl_touch")
	local surface = comp.surface
	return comp, win, {
		down = function(finger, x, y, on, time)
			comp:event(id, 0, u32(20 + finger) .. u32(time or 100) .. u32(on or surface) .. u32(finger) .. fixed(x) .. fixed(y))
		end,
		up = function(finger, time) comp:event(id, 1, u32(40 + finger) .. u32(time or 100) .. u32(finger)) end,
		move = function(finger, x, y, time) comp:event(id, 2, u32(time or 100) .. u32(finger) .. fixed(x) .. fixed(y)) end,
		frame = function() comp:event(id, 3) end,
		cancel = function() comp:event(id, 4) end,
		shape = function(finger)
			comp:event(id, 5, u32(finger) .. fixed(9) .. fixed(7))
			comp:event(id, 6, u32(finger) .. fixed(45))
		end,
	}
end

function T.fingers_only_come_to_who_wants_them()
	local comp = compositor.new({ globals = { wl_seat = 8 } })
	local win = comp:open()
	comp:event(comp:id("wl_seat"), 0, u32(7))
	win:poll(0)
	eq(comp:find("wl_seat", 2), nil, "get_touch, after which some compositors make no pointer of a finger")
end

function T.two_fingers()
	local _, win, touch = with_touch({ wp_fractional_scale_manager_v1 = 1, wp_viewporter = 1 })
	touch.down(0, 10, 20)
	eq(shown(win:poll(0)), "", "before the group ends")
	touch.shape(0)
	touch.down(1, 30, 40.5)
	touch.frame()
	eq(shown(win:poll(-1)), "down 0 10,20; down 1 30,40.5")
	touch.move(1, 31, 41, 110) touch.move(0, 9, 19, 110) touch.frame()
	-- Beyond the window it stays the same finger.
	touch.move(1, 500, -3, 120) touch.frame()
	local events = win:poll(-1)
	eq(shown(events), "move 1 31,41; move 0 9,19; move 1 500,-3")
	eq(events[3].time_ms - events[1].time_ms, 10, "ms between them")
	touch.up(1) touch.frame()
	eq(shown(win:poll(-1)), "up 1 500,-3")
	-- Its number is used again, and the last finger goes without a frame.
	touch.down(1, 1, 2) touch.frame() touch.up(0) touch.up(1)
	eq(shown(win:poll(-1)), "down 1 1,2; up 0 9,19; up 1 1,2")
	touch.move(1, 5, 5) touch.frame()
	eq(shown(win:poll(0)), "", "a finger that is gone")
end

function T.a_number_used_again_within_a_group()
	local _, win, touch = with_touch()
	touch.down(0, 1, 1) touch.down(1, 2, 2) touch.frame()
	win:poll(-1)
	touch.up(1) touch.down(1, 3, 3) touch.frame()
	eq(shown(win:poll(-1)), "up 1 2,2; down 1 3,3")
	touch.cancel()
	eq(shown(win:poll(-1)), "cancel 0; cancel 1")
end

function T.cancelled()
	local comp, win, touch = with_touch()
	touch.down(3, 1, 1) touch.down(1, 2, 2) touch.frame()
	win:poll(-1)
	touch.move(3, 5, 5) touch.down(2, 1, 1) touch.cancel()
	eq(shown(win:poll(-1)), "cancel 1; cancel 3", "none for the one that nobody heard of, and no movement")
	touch.up(1) touch.frame()
	eq(shown(win:poll(0)), "")
	touch.down(1, 7, 7) touch.frame()
	eq(shown(win:poll(-1)), "down 1 7,7")
	comp:event(comp:id("wl_seat"), 0, u32(0))
	eq(shown(win:poll(-1)), "cancel 1", "the touchscreen is gone")
	assert(comp:find("wl_touch", 0), "released")
	comp:event(comp:id("wl_seat"), 0, u32(4))
	win:poll(0)
	comp:id("wl_touch")
end

function T.positions_are_in_device_pixels()
	local comp, win, touch = with_touch({ wp_fractional_scale_manager_v1 = 1, wp_viewporter = 1 })
	comp:event(comp:id("wp_fractional_scale_v1"), 0, u32(150))
	win:poll(0)
	touch.down(0, 20, 10.5) touch.up(0)
	eq(shown(win:poll(-1)), "down 0 25,13.125; up 0 25,13.125")
end

-- After 49 days the compositor's clock starts again.
function T.time_goes_on()
	local _, win, touch = with_touch()
	touch.down(0, 1, 1, nil, 2 ^ 32 - 5) touch.frame() touch.move(0, 2, 2, 11) touch.frame() touch.up(0, 20)
	local events = win:poll(-1)
	while #events < 3 do events[#events + 1] = win:poll(-1)[1] end
	eq(events[2].time_ms - events[1].time_ms, 16) eq(events[3].time_ms - events[2].time_ms, 9)
end

function T.a_finger_on_a_popup()
	local comp, win, touch = with_touch()
	draw(win)
	touch.down(0, 4, 4) touch.frame()
	win:poll(-1)
	local popup = assert(win:open_popup({ anchor_rect = { x = 0, y = 0, width = 10, height = 10 }, device_width = 60, device_height = 200, anchor = "bottom_left",
		gravity = "bottom_right", has_grab = true }))
	eq(comp.popups[1].serial, 20, "the serial of the finger's press")
	win:poll(-1)
	draw(popup)
	local surface = comp.popups[1].surface
	touch.down(1, 5, 150, surface) touch.frame() touch.move(1, 5, 151) touch.frame()
	eq(shown(win:poll(-1)), "down 1 5,150 popup; move 1 5,151 popup")
	-- What is closed hears nothing, and nobody else does instead.
	popup:close()
	touch.move(1, 5, 5) touch.frame() touch.down(2, 1, 1, surface) touch.frame()
	eq(shown(win:poll(0)), "")
	touch.up(0)
	eq(shown(win:poll(-1)), "up 0 4,4", "the last one that is left, so without a frame")
end

function T.a_finger_moves_the_window()
	local comp, win, touch = with_touch()
	touch.down(0, 4, 4) touch.frame()
	win:poll(-1)
	win:begin_move()
	eq(wire.read_u32(comp:find("xdg_toplevel", 5).payload, 4), 20)
	touch.cancel()
	eq(shown(win:poll(-1)), "cancel 0")
end

return T
