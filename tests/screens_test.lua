-- Screens: the same tests for each impl of lua/screens/screens.lua, with two real desktops that nobody sees, each with two made-up screens and drawn by the processor: Sway and GNOME's Mutter.
local neighbors = require("neighbors")
local screens = require("screens.screens")
local surroundings = require("surroundings")
local support = ...

-- make(world) -> { screens, end_it(), turned() -> how the first one is turned, as another program says, or nil }
local IMPLS, CHECKS = {}, {}
function IMPLS.wlr(world)
	local desktop = surroundings.desktop(world, support, 2)
	local at = require("linux.socket_files")({ c = support.libc, memory = support.memory, socket = world.sockets, now_ms = support.now_ms })
	return { screens = require("screens.wlr_screens")(world.tools, at(desktop.socket)), end_it = desktop.stop, turned = function(name)
		local own = surroundings.start(world, world.need("wlr-randr", "WLR_RANDR"), {}, desktop.environment, function(said) return said:find("Transform.*Transform") end)
		return own.said():match(name .. ".-Transform: (%S+)")
	end }
end
function IMPLS.mutter(world)
	local bus, own = surroundings.bus(world, support), world.directory()
	-- It would take a graphics card if it saw one.
	local program = surroundings.start(world, world.need("bwrap", "BWRAP"), { "--dev-bind", "/", "/", "--dev", "/dev", "--tmpfs", "/sys", "--die-with-parent", world.need("mutter", "MUTTER"), "--headless", "--wayland", "--no-x11", "--virtual-monitor", "1280x720", "--virtual-monitor", "1920x1080" },
		{ "XDG_RUNTIME_DIR=" .. own.path, "DBUS_SESSION_BUS_ADDRESS=" .. bus.address, "DBUS_SYSTEM_BUS_ADDRESS=unix:path=/nonexistent", "GSETTINGS_BACKEND=memory" }, nil)
	local service, is_there = bus.bus.service("org.gnome.Mutter.DisplayConfig"), false
	service.there(function(is) is_there = is end)
	world.run(function() return is_there end, program.said)
	return { screens = require("screens.mutter_screens")(world.tools, service), end_it = program.stop, turned = function() end, hears_of_sleep = true }
end
for _, name in ipairs({ "wlr", "mutter" }) do
	IMPLS[name .. "_watched"] = function(world)
		local own = IMPLS[name](world)
		own.screens = require("screens.screens_watched").Screens(own.screens, world.watcher)
		return own
	end
end

local function with(shown, fields)
	local all = {}
	for key, value in pairs(shown) do all[key] = value end
	for key, value in pairs(fields) do all[key] = value end
	return all
end
local function by_x(all)
	table.sort(all, function(a, b) return a.shown.x < b.shown.x end)
	return all
end
local function wide(screen) return screen.shown.mode.width_pixels end

function CHECKS.swapping(world, own, eq)
	local before = by_x(world.value(own.screens.list))
	eq(#before, 2)
	local left, right = before[1], before[2]
	eq(right.shown.x, wide(left))
	eq(left.shown.turned, "not")
	local placements = { { screen = left, shown = with(left.shown, { x = wide(right) }) }, { screen = right, shown = with(right.shown, { x = 0 }) } }
	world.value(function(told) return own.screens.check(placements, told) end)
	eq(by_x(world.value(own.screens.list))[1].name, left.name)
	world.value(function(told) return own.screens.arrange(placements, told) end)
	local after = by_x(world.value(own.screens.list))
	eq(after[1].name, right.name)
	-- They are as they were before that.
	eq(world.ask(function(told) return own.screens.arrange(placements, told) end).is, "not now")
	world.value(function(told) return screens.put_back(own.screens, before, told) end)
	eq(by_x(world.value(own.screens.list))[1].name, left.name)
end
function CHECKS.off_and_on(world, own, eq)
	local before = by_x(world.value(own.screens.list))
	world.value(function(told) return own.screens.arrange({ { screen = before[2], shown = nil } }, told) end)
	local off
	for _, one in ipairs(world.value(own.screens.list)) do if one.name == before[2].name then off = one end end
	eq(off.shown, nil)
	world.value(function(told) return own.screens.arrange({ { screen = off, shown = before[2].shown } }, told) end)
	eq(by_x(world.value(own.screens.list))[2].name, before[2].name)
end
function CHECKS.turning_and_scaling(world, own, eq)
	local before = by_x(world.value(own.screens.list))
	local last = before[2]
	world.value(function(told) return own.screens.arrange({ { screen = last, shown = with(last.shown, { scale = 1.25, turned = "a quarter" }) } }, told) end)
	local after = by_x(world.value(own.screens.list))[2]
	eq(after.shown.scale, 1.25)
	eq(after.shown.turned, "a quarter")
	eq(after.shown.is_mirrored, false)
	-- wlr-randr counts counterclockwise.
	eq(own.turned(last.name) or "270", "270")
end
function CHECKS.asleep_and_awake(world, own, eq)
	local heard
	local following = own.screens.follow({ started = function() end, interrupted = error, heard = function(all) heard = all end })
	world.run(function() return heard end)
	local function all_are(list, is_asleep)
		for _, one in ipairs(list) do if one.is_asleep ~= is_asleep then return false end end
		return #list == 2
	end
	eq(all_are(world.value(own.screens.list), false), true)
	for _, whether in ipairs({ true, false }) do
		world.value(function(told) return own.screens.change_whether_asleep(whether, told) end)
		world.value(function(told) return own.screens.change_whether_asleep(whether, told) end)
		local now = world.value(own.screens.list)
		eq(all_are(now, whether), true)
		-- Where everything is stays.
		eq(by_x(now)[2].shown.x, wide(now[1]))
		if own.hears_of_sleep then world.run(function() return all_are(heard, whether) end) else eq(heard[1].is_asleep, nil) end
	end
	following.stop()
end
function CHECKS.what_cannot_be(world, own, eq)
	local before = by_x(world.value(own.screens.list))
	local one = before[1]
	eq(world.ask(function(told) return own.screens.arrange({ { screen = one, shown = one.shown }, { screen = one, shown = one.shown } }, told) end).is, "failed")
	eq(world.ask(function(told) return own.screens.arrange({ { screen = with(one, {}), shown = one.shown } }, told) end).is, "failed")
	eq(world.ask(function(told) return own.screens.check({ { screen = one, shown = with(one.shown, { mode = with(one.shown.mode, { width_pixels = 0 }) }) } }, told) end).is, "failed")
end
function CHECKS.only_for_now(world, own, eq)
	local before = by_x(world.value(own.screens.list))
	local first = before[1]
	local back
	world.value(function(told) return screens.arrange_for_now(world.tools, own.screens, { { screen = first, shown = with(first.shown, { turned = "a half" }) } }, 300, told, function(result) back = result end) end)
	eq(by_x(world.value(own.screens.list))[1].shown.turned, "a half")
	world.run(function() return back end)
	eq(back.is, "done")
	eq(by_x(world.value(own.screens.list))[1].shown.turned, "not")
	local trial = world.value(function(told) return screens.arrange_for_now(world.tools, own.screens, { { screen = by_x(world.value(own.screens.list))[1], shown = with(first.shown, { turned = "a half" }) } }, 1e6, told, error) end)
	world.value(trial.keep)
	eq(by_x(world.value(own.screens.list))[1].shown.turned, "a half")
end
function CHECKS.following(world, own, eq)
	local last, said = nil, {}
	local following = own.screens.follow({ started = function() said[#said + 1] = "started" end, interrupted = function() said[#said + 1] = "interrupted" end, heard = function(all) last = all end })
	world.run(function() return last end)
	local one = last[1]
	world.value(function(told) return own.screens.arrange({ { screen = one, shown = with(one.shown, { turned = "three quarters", is_mirrored = true }) } }, told) end)
	world.run(function() return last[1].shown.is_mirrored end)
	eq(last[1].shown.turned, "three quarters")
	own.end_it()
	world.run(function() return said[2] end)
	eq(table.concat(said, " "), "started interrupted")
	eq(world.ask(own.screens.list).is, "not now")
	following.stop()
end

return neighbors.each(support, IMPLS, CHECKS)
