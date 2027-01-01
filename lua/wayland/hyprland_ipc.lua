-- Functions for this program's windows that Hyprland only provides through its own socket (as used by "hyprctl"), because Wayland doesn't have them or Hyprland doesn't support them there.
--
--   hyprland.new({ ask, pid, log, changed }) -> Hyprland. ask(text, told): sends the text to $XDG_RUNTIME_DIR/hypr/$HYPRLAND_INSTANCE_SIGNATURE/.socket.sock; told(answer) is called once, with nil if there was none. pid: of
--     this program. changed: window.desktop_window_positions' `changed`, from Hyprland's event socket (.socket2.sock)
--   hyprland.window(tag) -> Own: the window with that tag (xdg-toplevel-tag-v1)
--     own.carry() -> Carry: moves the window with the pointer until stop(). step(): the pointer has moved. A tiled window swaps places with its neighbors
--     own.pull(side, { shape, least_w, least_h }, tiled) -> Carry: moves its side "n", "e", "s" or "w" with the pointer and keeps the aspect ratio `shape` (width / height). The opposite side stays in place.
--       tiled(): called instead if the window is tiled, because then Hyprland determines the size. Needed because Hyprland's own option for keeping the aspect ratio uses the larger of both sizes, so that dragging a side inward has no effect
--     own.let_through(x, y, is_had, done) -> Carry: the pointer is at x, y (logical pixels in the window), where the window doesn't want it. Passes it to the window behind until step() finds it where
--       is_had(x, y) is true, then calls done(). Also ends if the window moves, is hidden or can't be found. Call step() regularly: Hyprland has no event for cursor motion outside the window. Needed because Hyprland finds a floating window by its box and ignores its input region (ViewHitTester.cpp, windowAtInternal), so no window gets the pointer there
--     own.find_pointer(told): told(x, y): where the pointer is, in logical pixels from the corner of the window's content, also if it is elsewhere; told(nil, 0): that can't be read
--     own.keep_shape(whether): keeps the aspect ratio however it's resized, including by Hyprland's own shortcuts
--     own.bare(whether): removes Hyprland's border, shadow, blur and rounded corners
--     own.place(told): told(place): the current position (window.saved_position); nil: it can't be read, or the window is fullscreen
--     own.prepare(place): reads the monitors and workspaces before the window is shown, so that put() is fast and it isn't visible elsewhere first. own.put(done, told): moves the window there once it's shown.
--       done(): it has been moved. told(workspace): it's on this workspace, which isn't visible. put() never changes which workspaces are visible
--     own.reshape(within, cannot): as in window.window. Without animation until rest(), because it follows the mouse wheel
--     own.go_to(): switches to the window's workspace and focuses the window
--     own.around(told): as in wayland.window_positions
--   hyprland.stands: window.desktop_window_positions' Stands. Its set_hidden moves the windows to a special workspace of their own and back to the workspaces they were on, by commands
--
-- It only reads windows, monitors and workspaces, and only changes windows of this program, never Hyprland's settings. If Hyprland doesn't understand a command, that is logged once and has no other effect.
--
-- Why carry is needed: xdg_toplevel.move only works for a press on the window or its subsurfaces (0.57.2, SeatManager.cpp, surfaceInTree), and outside of a window only its popups get the pointer
-- (ViewHitTester.cpp). So a press on a popup beside the window can't move it.
local display_lists = require("draw.display_list")
local json = require("web.json")
local placed = require("window.saved_position")
local stands = require("window.desktop_window_positions")
local values = require("web.json_validation")
local windows = require("window.window")

-- HIDING: the special workspace that set_hidden puts this program's windows on. Hyprland shows a special workspace only when asked to, and nothing here asks.
local M = { NAME = "hyprland", HIDING = "special:pdog" }

local abs, floor, max = math.abs, math.floor, math.max

--: local Place = placed.WindowPlacement
--: local Screen = placed.MonitorGeometry

--: local Json = json.Json
--: HyprlandRequestFunction = Function({ String, Function({ Optional(String) }, {}) }, {})
--: Options = { ask = HyprlandRequestFunction, pid = Number, log = Function({ String }, {}), subscribe_to_window_changes = Optional(Function({ Function({}, {}) }, {})) }
--: HiddenWindow = { address = String, workspace = String, screen_name = Optional(String), was_visible = Boolean, recency = Number }
--: HyprlandWindow = { address = String, x = Number, y = Number, width = Number, height = Number, is_floating = Boolean }
--: extends(HyprlandWindow, display_lists.LogicalRect)
--: PointerFollower = { update = Function({}, {}), stop = Function({}, {}) }
--: AspectRatioLimits = { aspect_ratio = Number, min_width = Number, min_height = Number }
-- Cursor position, and the window's position once its animation has ended.
--: PointerAndWindowPosition = { pointer_x = Number, pointer_y = Number, window_x = Number, window_y = Number, workspace = String, is_floating = Boolean }
--: HyprlandWindowController = { read_pointer_position = Function({ Function({ Optional(Number), Number }, {}) }, {}), follow_pointer = Function({}, { PointerFollower }), pass_pointer_through = Function({ Number, Number, Function({ Number, Number }, { Boolean }), Function({}, {}) }, { PointerFollower }), resize_with_pointer = Function({ String, AspectRatioLimits, Function({}, {}) }, { PointerFollower }), set_aspect_ratio_lock = Function({ Boolean }, {}), set_borderless = Function({ Boolean }, {}), read_placement = Function({ Function({ Optional(Place) }, {}) }, {}), set_target_placement = Function({ Place }, {}), apply_target_placement = Function({ Function({}, {}), Function({ Optional(String) }, {}) }, {}), move_and_resize = Function({ windows.WindowRectCallback, Function({}, {}) }, {}), end_resizing = Function({}, {}), switch_to_window = Function({}, {}), read_covered_work_areas = Function({ Function({ Optional(List(display_lists.LogicalRect)) }, {}) }, {}) }
-- on: the names of the workspaces, as used in commands, with the name of the monitor that each is on.
-- seen: those that are visible on a monitor.
--: Layout = { screens = List(Screen), by_id = Map(Number, Screen), screen_name_by_workspace = Map(String, String), visible_workspaces = Set(String) }
--: Hyprland = { desktop_window_service = stands.DesktopWindowService, create_window_controller = Function({ String }, { HyprlandWindowController }) }

-- AGAIN: polls between two checks of whether the window's workspace is visible. RESTING: polls without movement until polling slows down.
local AGAIN, RESTING = 30, 60
-- Tolerated difference between the reported and the actual window position, in pixels, since the cursor moves between the event and the answer.
local UNDER_WAY = 40

local function rounded(v)
	--: is(v, Number)
	--: returns(Number)
	return floor(v + 0.5)
end

function M.new(o)
	--: is(o, Options)
	--: returns(Hyprland)
	local complained = {} --: is(complained, Set(String))
	local function complain(what)
		--: is(what, String)
		--: returns()
		if complained[what] then return end
		complained[what] = true
		o.log("Hyprland: " .. what)
	end

	-- told(value): the parsed JSON, or nil if it can't be read.
	local function read(what, told)
		--: is(what, String); is(told, Function({ Optional(Json) }, {}))
		--: returns()
		o.ask("j/" .. what, function(answer)
			--: is(answer, Optional(String))
			local value = answer and json.is_utf8(answer) and json.parse(answer) or nil
			if value == nil then complain(what .. " can't be read") end
			told(value)
		end)
	end

	-- Which variant of each command this version of Hyprland understands, by index.
	local known = {} --: is(known, Map(String, Number))
	-- Tries the variants of a command until Hyprland understands one. done(whether it did).
	local function say(name, ways, done)
		--: is(name, String); is(ways, List(String)); is(done, Function({ Boolean }, {}))
		--: returns()
		local function try(i)
			--: is(i, Number)
			--: returns()
			local text = ways[i]
			if not text then
				complain(name .. " isn't understood")
				return done(false)
			end
			o.ask(text, function(answer)
				--: is(answer, Optional(String))
				if answer and (answer:gsub("%s*ok", "")):match("^%s*$") and answer:find("ok", 1, true) then
					known[name] = i
					return done(true)
				end
				if known[name] or not answer then return done(false) end
				try(i + 1)
			end)
		end
		try(known[name] or 1)
	end

	local function box_in(f)
		--: is(f, Map(String, Json))
		--: returns(Number, Number, Number, Number)
		local at, size = values.expect_items(f.at), values.expect_items(f.size)
		return values.expect_number(at[1]), values.expect_number(at[2]), values.expect_number(size[1]), values.expect_number(size[2])
	end

	local function found_in(value, tag)
		--: is(value, Json); is(tag, String)
		--: returns(Optional(HyprlandWindow))
		local worked, found_there = pcall(function()
			local f = values.expect_fields(value)
			if f.pid ~= o.pid then return nil end
			-- Without tags (older versions), the program's windows can't be distinguished.
			if f.xdgTag ~= tag then return nil end
			local x, y, w, h = box_in(f)
			local new = { address = values.expect_text(f.address), x = x, y = y, width = w, height = h, is_floating = values.expect_boolean(f.floating) }
			--: is(new, HyprlandWindow)
			return new
		end)
		return worked and found_there or nil
	end

	-- told(nil): it doesn't exist.
	local function find(tag, told)
		--: is(tag, String); is(told, Function({ Optional(HyprlandWindow) }, {}))
		--: returns()
		read("activewindow", function(one)
			--: is(one, Optional(Json))
			local found = one ~= nil and found_in(one, tag) or nil
			if found then return told(found) end
			read("clients", function(all)
				--: is(all, Optional(Json))
				if type(all) ~= "table" or all.discriminator ~= "list" then return told(nil) end
				for _, each in ipairs(all.items) do
					local own = found_in(each, tag)
					if own then return told(own) end
				end
				complain("a window of this program isn't in its list, or has no tag there")
				told(nil)
			end)
		end)
	end

	local function point(told)
		--: is(told, Function({ Optional(Number), Number }, {}))
		--: returns()
		read("cursorpos", function(value)
			--: is(value, Optional(Json))
			local worked, at = pcall(function()
				local f = values.expect_fields(value)
				return { x = values.expect_number(f.x), y = values.expect_number(f.y) }
			end)
			if not worked then at = nil end
			if at then told(at.x, at.y) else told(nil, 0) end
		end)
	end

	-- The pointer, counted from the corner of the window's content. Both are read in one batch, so that they are from the same moment.
	local function point_in(tag, told)
		--: is(tag, String); is(told, Function({ Optional(Number), Number }, {}))
		--: returns()
		o.ask("[[BATCH]]j/cursorpos;j/clients", function(answer)
			--: is(answer, Optional(String))
			-- Strings are escaped, so the answers contain no empty lines.
			local first, second = (answer or ""):match("^(.-)\n\n\n(.*)$")
			local pointer, clients = first and json.is_utf8(first) and json.parse(first) or nil, second and json.is_utf8(second) and json.parse((second:gsub("%s+$", ""))) or nil
			local x, y = nil, 0 --: is(x, Optional(Number))
			pcall(function()
				local at = values.expect_fields(pointer)
				for _, each in ipairs(values.expect_items(clients)) do
					local own = found_in(each, tag)
					if own then x, y = values.expect_number(at.x) - own.x, values.expect_number(at.y) - own.y end
				end
			end)
			if not x then complain("where the pointer is in a window can't be read") end
			told(x, y)
		end)
	end

	-- old: the name before 0.53, if it was different.
	local function set(found, prop, value, old, done)
		--: is(found, HyprlandWindow); is(prop, String); is(value, String); is(old, String); is(done, Function({ Boolean }, {}))
		--: returns()
		say(prop, { ("/dispatch hl.dsp.window.set_prop({ prop = %q, value = %q, window = \"address:%s\" })"):format(prop, value, found.address),
			("/dispatch setprop address:%s %s %s"):format(found.address, prop, value), ("/dispatch setprop address:%s %s %s"):format(found.address, old, value), ("/setprop address:%s %s %s"):format(found.address, old, value) }, done)
	end
	local function nothing()
		--: returns()
	end

	local function move_to(found, x, y, done)
		--: is(found, HyprlandWindow); is(x, Number); is(y, Number); is(done, Function({ Boolean }, {}))
		--: returns()
		say("moving a window", { ("/dispatch hl.dsp.window.move({ x = %d, y = %d, window = \"address:%s\" })"):format(rounded(x), rounded(y), found.address),
			("/dispatch movewindowpixel exact %d %d,address:%s"):format(rounded(x), rounded(y), found.address) }, done)
	end
	local function place(found, x, y, w, h, done)
		--: is(found, HyprlandWindow); is(x, Number); is(y, Number); is(w, Number); is(h, Number); is(done, Function({ Boolean }, {}))
		--: returns()
		local by = found.address
		say("resizing a window", {
			("[[BATCH]]/dispatch hl.dsp.window.resize({ x = %d, y = %d, window = \"address:%s\" });/dispatch hl.dsp.window.move({ x = %d, y = %d, window = \"address:%s\" })"):format(rounded(w), rounded(h), by, rounded(x), rounded(y), by),
			("[[BATCH]]/dispatch resizewindowpixel exact %d %d,address:%s;/dispatch movewindowpixel exact %d %d,address:%s"):format(rounded(w), rounded(h), by, rounded(x), rounded(y), by),
		}, done)
	end
	-- The command for older versions moves the focused window.
	local function move_toward(found, toward, done)
		--: is(found, HyprlandWindow); is(toward, String); is(done, Function({ Boolean }, {}))
		--: returns()
		say("moving a window among others", { ("/dispatch hl.dsp.window.move({ direction = %q, window = \"address:%s\" })"):format(toward, found.address), "/dispatch movewindow " .. toward:sub(1, 1) }, done)
	end

	-- side: the one to resize, nil: moves the whole window.
	local function carry(tag, side, how, tiled)
		--: is(tag, String); is(side, Optional(String)); is(how, Optional(AspectRatioLimits)); is(tiled, Optional(Function({}, {})))
		--: returns(PointerFollower)
		local own, from_x, from_y, is_busy, is_wanted, is_over, last = nil, 0, 0, true, false, false, nil
		--: is(own, Optional(HyprlandWindow)); is(last, Optional(String))
		local go = function() end --: is(go, Function({}, {}))
		local function rest()
			--: returns()
			is_busy = false
			local found = own
			if is_wanted then return go() end
			if is_over and found and found.is_floating then set(found, "no_anim", "unset", "noanim", nothing) end
		end
		-- On which side the pointer has left the box of a tiled window.
		local function left_by(found, x, y)
			--: is(found, HyprlandWindow); is(x, Number); is(y, Number)
			--: returns(Optional(String))
			local dx = x < found.x and x - found.x or x > found.x + found.width and x - found.x - found.width or 0
			local dy = y < found.y and y - found.y or y > found.y + found.height and y - found.y - found.height or 0
			if dx == 0 and dy == 0 then return nil end
			if abs(dx) >= abs(dy) then return dx < 0 and "left" or "right" end
			return dy < 0 and "up" or "down"
		end
		go = function()
			is_busy, is_wanted = true, false
			local found = own
			if not found then return rest() end
			point(function(x, y)
				if not x then return rest() end
				if how then
					local dx, dy = x - from_x, y - from_y
					local w = side == "e" and found.width + dx or side == "w" and found.width - dx or (side == "s" and found.height + dy or found.height - dy) * how.aspect_ratio
					w = max(w, how.min_width, how.min_height * how.aspect_ratio)
					local h = w / how.aspect_ratio
					return place(found, side == "w" and found.x + found.width - w or found.x, side == "n" and found.y + found.height - h or found.y, w, h, rest)
				end
				if found.is_floating then return move_to(found, found.x + x - from_x, found.y + y - from_y, rest) end
				find(tag, function(now)
					local toward = now and left_by(now, x, y)
					-- Only once per side: if there is no neighbor, the window stays where it is.
					if not now or not toward or toward == last then
						if not toward then last = nil end
						return rest()
					end
					last = toward
					move_toward(now, toward, rest)
				end)
			end)
		end
		find(tag, function(found)
			if found and not found.is_floating and tiled then
				tiled()
				return rest()
			end
			own = found
			if not found then return rest() end
			point(function(x, y)
				if not x then
					own = nil
					return rest()
				end
				from_x, from_y = x, y
				-- Without this, it would lag behind the pointer by the duration of the animation.
				if found.is_floating then set(found, "no_anim", "1", "noanim", rest) else rest() end
			end)
		end)
		return { update = function()
			if is_busy then is_wanted = true else go() end
		end, stop = function()
			is_over = true
			if not is_busy then rest() end
		end }
	end

	-- Reads the cursor and window position in one batch, so that both are from the same moment. told(nil): no such window, or the answer couldn't be parsed.
	local function glance(address, told)
		--: is(address, String); is(told, Function({ Optional(PointerAndWindowPosition) }, {}))
		--: returns()
		o.ask("[[BATCH]]j/cursorpos;j/clients", function(answer)
			--: is(answer, Optional(String))
			if not answer then return told(nil) end
			-- Matched with patterns instead of parsed as JSON, since this is polled. Quotes inside titles are escaped, so a title can't match.
			local x, y = answer:match('"x":%s*(-?%d+),%s*"y":%s*(-?%d+)')
			local _, from = answer:find('"address": "' .. address .. '"', 1, true)
			if not from then return told(nil) end
			local left, top = answer:match('"at":%s*%[(-?%d+),%s*(-?%d+)%]', from)
			local workspace = answer:match('"workspace":%s*{.-"name":%s*"(.-)"%s*}', from)
			local now_x, now_y, at_x, at_y = tonumber(x), tonumber(y), tonumber(left), tonumber(top)
			if not now_x or not now_y or not at_x or not at_y or not workspace then
				complain("where a window is can't be read")
				return told(nil)
			end
			told({ pointer_x = now_x, pointer_y = now_y, window_x = at_x, window_y = at_y, workspace = workspace, is_floating = answer:match('"floating":%s*(%a+)', from) == "true" })
		end)
	end
	-- Whether a workspace is visible on any monitor. If that can't be determined, false.
	local function is_seen(workspace, told)
		--: is(workspace, String); is(told, Function({ Boolean }, {}))
		--: returns()
		o.ask("j/monitors", function(answer)
			--: is(answer, Optional(String))
			for name in (answer or ""):gmatch('Workspace":%s*{.-"name":%s*"(.-)"%s*}') do if name == workspace then return told(true) end end
			told(false)
		end)
	end
	-- Hyprland only re-evaluates which window is under the cursor when it moves, so move a resting cursor to where it already is. 0.49 ignores a move to the same pixel, hence the detour. It also leaves the keyboard focus alone
	-- until the next real motion.
	local function nudge(at)
		--: is(at, PointerAndWindowPosition)
		--: returns()
		say("moving the pointer", { ("/dispatch hl.dsp.cursor.move({ x = %d, y = %d })"):format(at.pointer_x, at.pointer_y), ("[[BATCH]]/dispatch movecursor %d %d;/dispatch movecursor %d %d"):format(at.pointer_x + 1, at.pointer_y, at.pointer_x, at.pointer_y) }, nothing)
	end

	local function let_through(tag, x, y, is_had, done)
		--: is(tag, String); is(x, Number); is(y, Number); is(is_had, Function({ Number, Number }, { Boolean })); is(done, Function({}, {}))
		--: returns(PointerFollower)
		-- is_on: whether no_focus is set. is_new: is_on just changed and the cursor hasn't moved since. still: number of polls without any movement.
		local own, is_busy, is_over, is_alone, is_on, is_new, steps, still, last = nil, true, false, false, false, false, 0, 0, nil
		--: is(own, Optional(HyprlandWindow)); is(last, Optional(PointerAndWindowPosition))
		local function finish()
			--: returns()
			if is_over then return end
			is_over = true
			local found = own
			if found and is_on then set(found, "no_focus", "unset", "nofocus", nothing) end
			done()
		end
		local function turn(found, on)
			--: is(found, HyprlandWindow); is(on, Boolean)
			--: returns()
			is_on, is_new = on, true
			set(found, "no_focus", on and "1" or "unset", "nofocus", function(ok)
				is_busy = false
				if not ok then finish() end
			end)
		end
		find(tag, function(found)
			if is_over then return end
			if not found then return finish() end
			own = found
			-- Nothing is behind a tiled window.
			if not found.is_floating then
				is_alone, is_busy = true, false
				return
			end
			glance(found.address, function(now)
				if is_over then return end
				-- Hyprland reports the target of a move animation, not the current position. If that contradicts the pointer position in the window, an animation is running: do nothing.
				if not now or abs(now.pointer_x - x - now.window_x) > UNDER_WAY or abs(now.pointer_y - y - now.window_y) > UNDER_WAY then return finish() end
				last = now
				turn(found, true)
			end)
		end)
		return { update = function()
			local found = own
			if is_busy or is_over or not found then return end
			steps = steps + 1
			if is_alone then
				-- It may have been made floating.
				if steps >= AGAIN then finish() end
				return
			end
			if still > RESTING and steps % 3 ~= 0 then return end
			is_busy = true
			glance(found.address, function(now)
				is_busy = false
				local before = last
				if is_over then return end
				if not now or not now.is_floating or not before then return finish() end
				last = now
				local has_moved, is_pointed = now.window_x ~= before.window_x or now.window_y ~= before.window_y, now.pointer_x ~= before.pointer_x or now.pointer_y ~= before.pointer_y
				still = (has_moved or is_pointed) and 0 or still + 1
				-- A moving window takes the pointer, and decides again from its own motion events.
				local on = not has_moved and not is_had(now.pointer_x - now.window_x, now.pointer_y - now.window_y)
				if on ~= is_on then
					is_busy = true
					return turn(found, on)
				end
				if is_new then
					is_new = false
					if not is_pointed then nudge(now) end
				end
				if not is_on then return finish() end
				-- The workspace may have been switched.
				if steps % AGAIN == 0 then is_seen(now.workspace, function(seen) if not seen then finish() end end) end
			end)
		end, stop = finish }
	end

	local function bare(tag, whether)
		--: is(tag, String); is(whether, Boolean)
		--: returns()
		find(tag, function(found)
			if not found then return end
			set(found, "border_size", whether and "0" or "unset", "bordersize", nothing)
			set(found, "rounding", whether and "0" or "unset", "rounding", nothing)
			set(found, "no_shadow", whether and "1" or "unset", "noshadow", nothing)
			-- Before 0.53, no protocol controls what is blurred.
			set(found, "no_blur", whether and "1" or "unset", "noblur", nothing)
		end)
	end

	local function keep_shape(tag, whether)
		--: is(tag, String); is(whether, Boolean)
		--: returns()
		find(tag, function(found)
			if found then set(found, "keep_aspect_ratio", whether and "1" or "unset", "keepaspectratio", nothing) end
		end)
	end

	-- The name of a workspace for use in a command, or nil for a name with characters that separate commands.
	local function named(fields)
		--: is(fields, Map(String, Json))
		--: returns(Optional(String))
		-- Since 0.57 only numbered workspaces have an id. Before, the others had negative ones.
		local id, name = fields.id, values.expect_text(fields.name)
		if type(id) == "number" and id > 0 then return ("%d"):format(id) end
		if name:find("[;,%c]") then return nil end
		return name:find("^special") and name or "name:" .. name
	end

	local function screen_from(value)
		--: is(value, Json)
		--: returns(Screen, Number)
		local f = values.expect_fields(value)
		local scale, turned, reserved = values.expect_number(f.scale), values.expect_number(f.transform) % 2 == 1, values.expect_items(f.reserved)
		local wide, high = values.expect_number(f.width) / scale, values.expect_number(f.height) / scale
		if turned then wide, high = high, wide end
		local x, y, w, h = values.expect_number(f.x), values.expect_number(f.y), rounded(wide), rounded(high)
		local left, top, right, bottom = values.expect_number(reserved[1]), values.expect_number(reserved[2]), values.expect_number(reserved[3]), values.expect_number(reserved[4])
		local new = { name = values.expect_text(f.name), monitor_description = values.expect_text(f.description), x = x, y = y, width = w, height = h, work_area = { x = x + left, y = y + top, width = w - left - right, height = h - top - bottom }, is_active = values.expect_boolean(f.focused) }
		--: is(new, Screen)
		return new, values.expect_number(f.id)
	end

	local function layout(told)
		--: is(told, Function({ Optional(Layout) }, {}))
		--: returns()
		read("monitors", function(monitors)
			--: is(monitors, Optional(Json))
			read("workspaces", function(workspaces)
				--: is(workspaces, Optional(Json))
				local worked, new = pcall(function()
					if monitors == nil or workspaces == nil then return nil end
					local now = { screens = {}, by_id = {}, screen_name_by_workspace = {}, visible_workspaces = {} } --: is(now, Layout)
					for _, each in ipairs(values.expect_items(monitors)) do
						local screen, id = screen_from(each)
						now.screens[#now.screens + 1], now.by_id[id] = screen, screen
						local f = values.expect_fields(each)
						for _, shown in ipairs({ f.activeWorkspace, f.specialWorkspace }) do
							local name = values.expect_fields(shown).name ~= "" and named(values.expect_fields(shown))
							if name then now.visible_workspaces[name] = true end
						end
					end
					for _, each in ipairs(values.expect_items(workspaces)) do
						local f = values.expect_fields(each)
						local name = named(f)
						if name then now.screen_name_by_workspace[name] = values.expect_text(f.monitor) end
					end
					return now
				end)
				new = worked and new or nil
				if not new then complain("its monitors and workspaces can't be read") end
				told(new)
			end)
		end)
	end

	local function place_in(value, tag, now)
		--: is(value, Json); is(tag, String); is(now, Layout)
		--: returns(Optional(Place))
		local worked, found_there = pcall(function()
			local found, f = found_in(value, tag), values.expect_fields(value)
			local on = found and now.by_id[values.expect_number(f.monitor)]
			-- While it's fullscreen, this isn't its normal position. The field was a boolean before 0.42.
			if not found or not on or f.fullscreen ~= 0 and f.fullscreen ~= false then return nil end
			-- Put away by set_hidden: where it is now isn't its place.
			if values.expect_text(values.expect_fields(f.workspace).name) == M.HIDING then return nil end
			return placed.placement_from_box(found, now.screens, on, { desktop_name = M.NAME, workspace = named(values.expect_fields(f.workspace)), is_floating = found.is_floating, is_sticky = values.expect_boolean(f.pinned) })
		end)
		return worked and found_there or nil
	end

	local function place_of(tag, now, told)
		--: is(tag, String); is(now, Layout); is(told, Function({ Optional(Place) }, {}))
		--: returns()
		read("clients", function(all)
			--: is(all, Optional(Json))
			if type(all) ~= "table" or all.discriminator ~= "list" then return told(nil) end
			for _, each in ipairs(all.items) do
				local own = place_in(each, tag, now)
				if own then return told(own) end
			end
			told(nil)
		end)
	end

	local function put(tag, wanted, now, done, told)
		--: is(tag, String); is(wanted, Place); is(now, Layout); is(done, Function({}, {})); is(told, Function({ Optional(String) }, {}))
		--: returns()
		find(tag, function(found)
			if not found then return done() end
			wanted = placed.with_size_if_missing(wanted, found.width, found.height)
			local by, workspace, on, active = found.address, wanted.workspace, nil, nil
			--: is(on, Optional(Screen)); is(active, Optional(Screen))
			for _, s in ipairs(now.screens) do
				if workspace and now.screen_name_by_workspace[workspace] == s.name then on = s end
				if s.is_active then active = s end
			end
			local screen = on or placed.find_screen(wanted, now.screens) or active or now.screens[1]
			if not screen then return done() end
			local to = placed.compute_target_box(wanted, now.screens, screen)
			local x, y, w, h = rounded(to.x), rounded(to.y), rounded(to.width), rounded(to.height)
			-- The commands for 0.55 and later, and for earlier versions. Without animation, so that the move isn't visible.
			local new, old = { ("/dispatch hl.dsp.window.set_prop({ prop = \"no_anim\", value = \"1\", window = \"address:%s\" })"):format(by) }, {} --: is(new, List(String)); is(old, List(String))
			local function add(a, b)
				--: is(a, String); is(b, String)
				--: returns()
				new[#new + 1], old[#old + 1] = ("/dispatch hl.dsp.window.%s, window = \"address:%s\" })"):format(a, by), ("/dispatch %saddress:%s"):format(b, by)
			end
			-- The workspace first, because Hyprland changes the position when it's on another monitor.
			if workspace then
				add(("move({ workspace = %q, follow = false"):format(workspace), ("movetoworkspacesilent %s,"):format(workspace))
				-- The workspace didn't exist, so it only has this window, and Hyprland created it on the active monitor.
				if not on then
					new[#new + 1] = ("/dispatch hl.dsp.workspace.move({ workspace = %q, monitor = %q })"):format(workspace, screen.name)
					old[#old + 1] = ("/dispatch moveworkspacetomonitor %s %s"):format(workspace, screen.name)
				end
			end
			if wanted.is_floating and (w ~= found.width or h ~= found.height) then add(("resize({ x = %d, y = %d"):format(w, h), ("resizewindowpixel exact %d %d,"):format(w, h)) end
			add(("move({ x = %d, y = %d"):format(x, y), ("movewindowpixel exact %d %d,"):format(x, y))
			-- It's shown as a floating window first, so that the tiled windows of the current workspace don't make room for it.
			if not wanted.is_floating then add("float({ action = \"off\"", "settiled ") end
			local rest = table.concat(old, ";")
			local function past(name)
				--: is(name, String)
				--: returns(String)
				return ("[[BATCH]]/dispatch setprop address:%s %s 1;%s"):format(by, name, rest)
			end
			say("putting a window where it was", { "[[BATCH]]" .. table.concat(new, ";"), past("no_anim"), past("noanim") }, function()
				set(found, "no_anim", "unset", "noanim", nothing)
				-- Not in the batch: that may be repeated in another variant, and before 0.55 pinning toggles.
				if wanted.is_sticky then
					say("pinning", { ("/dispatch hl.dsp.window.pin({ action = \"on\", window = \"address:%s\" })"):format(by), "/dispatch pin address:" .. by }, nothing)
				end
				done()
				if not workspace or now.visible_workspaces[workspace] then return told(nil) end
				layout(function(after)
					if after then place_of(tag, after, function(own)
						local is_on = own and own.workspace
						told(is_on and not after.visible_workspaces[is_on] and is_on:gsub("^name:", ""):gsub("^special:", "") or nil)
					end) end
				end)
			end)
		end)
	end

	local function reshape(tag, is_still, now, within, cannot)
		--: is(tag, String); is(is_still, Boolean); is(now, Layout); is(within, windows.WindowRectCallback); is(cannot, Function({}, {}))
		--: returns()
		find(tag, function(found)
			if not found or not found.is_floating then return cannot() end
			local x, y, on = found.x + found.width / 2, found.y + found.height / 2, now.screens[1]
			for _, s in ipairs(now.screens) do if x >= s.x and y >= s.y and x < s.x + s.width and y < s.y + s.height then on = s end end
			if not on then return cannot() end
			local work = on.work_area
			local box = within({ x = work.x - found.x, y = work.y - found.y, width = work.width, height = work.height })
			if not box then return end
			local function go()
				--: returns()
				place(found, found.x + box.x, found.y + box.y, box.width, box.height, nothing)
			end
			if is_still then go() else set(found, "no_anim", "1", "noanim", go) end
		end)
	end

	-- Focusing by a dispatcher moves the pointer to the window's center (unless cursor:no_warps is set), so it's moved back to where the person has it. Hyprland leaves the keyboard focus
	-- alone after that until the next real motion.
	local function focus(address, x, y)
		--: is(address, String); is(x, Number); is(y, Number)
		--: returns()
		say("giving a window the keyboard", { ("[[BATCH]]/dispatch hl.dsp.focus({ window = \"address:%s\" });/dispatch hl.dsp.cursor.move({ x = %d, y = %d })"):format(address, rounded(x), rounded(y)),
			("[[BATCH]]/dispatch focuswindow address:%s;/dispatch movecursor %d %d"):format(address, rounded(x), rounded(y)) }, nothing)
	end

	local function go_to(tag)
		--: is(tag, String)
		--: returns()
		find(tag, function(found)
			if not found then return end
			point(function(x, y)
				if x then focus(found.address, x, y)
				else say("going to a window", { ("/dispatch hl.dsp.focus({ window = \"address:%s\" })"):format(found.address), "/dispatch focuswindow address:" .. found.address }, nothing) end
			end)
		end)
	end

	-- Its layer within the workspace: tiled, floating, fullscreen, allowed above fullscreen, pinned. A special workspace is above the others.
	local function rank_of(f, is_filled)
		--: is(f, Map(String, Json)); is(is_filled, Boolean)
		--: returns(Number)
		-- These were booleans before 0.42.
		local fills = f.fullscreen ~= 0 and f.fullscreen ~= false
		local rank = fills and 2 or f.pinned == true and 4 or is_filled and f.allowedOverFullscreen == true and 3 or f.floating == true and 1 or 0
		return rank + (values.expect_text(values.expect_fields(f.workspace).name):find("^special") and 5 or 0)
	end
	local function standing_in(clients, monitors)
		--: is(clients, Json); is(monitors, Json)
		--: returns(stands.DesktopSnapshot)
		local standing, seen, filled = { screens = {}, windows = {} }, {}, {} --: is(standing, stands.DesktopSnapshot); is(seen, Set(String)); is(filled, Set(String))
		for _, each in ipairs(values.expect_items(monitors)) do
			local screen, f = screen_from(each), values.expect_fields(each)
			standing.screens[#standing.screens + 1] = { name = screen.name, x = screen.x, y = screen.y, width = screen.width, height = screen.height }
			for _, shown in ipairs({ f.activeWorkspace, f.specialWorkspace }) do seen[values.expect_text(values.expect_fields(shown).name)] = true end
		end
		local shown = {} --: is(shown, List(Map(String, Json)))
		for _, each in ipairs(values.expect_items(clients)) do
			local f = values.expect_fields(each)
			local workspace = values.expect_text(values.expect_fields(f.workspace).name)
			-- hidden: it's in a group, and another window of that is shown.
			if f.mapped == true and f.hidden == false and (f.pinned == true or workspace ~= "" and seen[workspace]) then
				shown[#shown + 1] = f
				if f.fullscreen ~= 0 and f.fullscreen ~= false then filled[workspace] = true end
			end
		end
		-- Within a layer, Hyprland's list is ordered from back to front.
		for rank = 0, 9 do
			for _, f in ipairs(shown) do
				if rank_of(f, filled[values.expect_text(values.expect_fields(f.workspace).name)] or false) == rank then
					local tag, x, y, w, h = nil, box_in(f) --: is(tag, Optional(String))
					if f.pid == o.pid and type(f.xdgTag) == "string" and f.xdgTag ~= "" then tag = f.xdgTag end
					standing.windows[#standing.windows + 1] = { tag = tag, x = x, y = y, width = w, height = h }
				end
			end
		end
		return standing
	end
	-- The windows that set_hidden put away, the one used last at the end. workspace: where each was, as a command names it. screen: the monitor that workspace was on, since
	-- Hyprland drops a workspace without windows and makes it anew on the active monitor.
	local put_away = nil --: is(put_away, Optional(List(HiddenWindow)))
	local function set_hidden(so, done)
		--: is(so, Boolean); is(done, Function({ Boolean }, {}))
		--: returns()
		local away = put_away
		if not so then
			if not away then return done(true) end
			local new, old, is_placed = {}, {}, {} --: is(new, List(String)); is(old, List(String)); is(is_placed, Set(String))
			for _, one in ipairs(away) do
				new[#new + 1] = ("/dispatch hl.dsp.window.move({ workspace = %q, follow = false, window = \"address:%s\" })"):format(one.workspace, one.address)
				old[#old + 1] = ("/dispatch movetoworkspacesilent %s,address:%s"):format(one.workspace, one.address)
				local screen = one.screen_name
				if screen and not is_placed[one.workspace] and not one.workspace:find("^special") then
					is_placed[one.workspace] = true
					new[#new + 1] = ("/dispatch hl.dsp.workspace.move({ workspace = %q, monitor = %q })"):format(one.workspace, screen)
					old[#old + 1] = ("/dispatch moveworkspacetomonitor %s %s"):format(one.workspace, screen)
				end
			end
			local last = away[#away]
			return say("showing windows", { "[[BATCH]]" .. table.concat(new, ";"), "[[BATCH]]" .. table.concat(old, ";") }, function(ok)
				if not ok then return done(false) end
				put_away = nil
				done(true)
				-- The one that was used last has the keyboard again, unless Hyprland would switch workspaces for that.
				if not last or not last.was_visible then return end
				point(function(x, y) if x then focus(last.address, x, y) end end)
			end)
		end
		if away then return done(true) end
		layout(function(there)
			if not there then return done(false) end
			read("clients", function(clients)
				--: is(clients, Optional(Json))
				if clients == nil then return done(false) end
				local worked, list = pcall(function()
					local out = {} --: is(out, List(HiddenWindow))
					for _, each in ipairs(values.expect_items(clients)) do
						local f = values.expect_fields(each)
						local on = values.expect_fields(f.workspace)
						local workspace = named(on)
						if f.pid == o.pid and f.mapped == true and workspace and values.expect_text(on.name) ~= M.HIDING then
							out[#out + 1] = { address = values.expect_text(f.address), workspace = workspace, screen_name = there.screen_name_by_workspace[workspace], was_visible = there.visible_workspaces[workspace] == true, recency = values.expect_number(f.focusHistoryID) }
						end
					end
					table.sort(out, function(a, b) return a.recency > b.recency end)
					return out
				end)
				if not worked then return done(false) end
				if #list == 0 then return done(true) end
				local new, old = {}, {} --: is(new, List(String)); is(old, List(String))
				for _, one in ipairs(list) do
					new[#new + 1] = ("/dispatch hl.dsp.window.move({ workspace = %q, follow = false, window = \"address:%s\" })"):format(M.HIDING, one.address)
					old[#old + 1] = ("/dispatch movetoworkspacesilent %s,address:%s"):format(M.HIDING, one.address)
				end
				say("hiding windows", { "[[BATCH]]" .. table.concat(new, ";"), "[[BATCH]]" .. table.concat(old, ";") }, function(ok)
					if ok then put_away = list end
					done(ok)
				end)
			end)
		end)
	end

	local all_stands = { subscribe_to_window_changes = o.subscribe_to_window_changes, set_windows_hidden = set_hidden, read_pointer_position = point, has_press_relative_pointer_positions = false, has_popups_above_pinned_windows = false, animates_gap_changes = true, read_desktop_snapshot = function(told)
		-- In one batch, so that both are from the same moment. Strings are escaped, so the answers contain no empty lines.
		o.ask("[[BATCH]]j/clients;j/monitors", function(answer)
			--: is(answer, Optional(String))
			local first, second = (answer or ""):match("^(.-)\n\n\n(.*)$")
			local clients, monitors = first and json.is_utf8(first) and json.parse(first) or nil, second and json.is_utf8(second) and json.parse((second:gsub("%s+$", ""))) or nil
			local worked, standing = pcall(function() return clients ~= nil and monitors ~= nil and standing_in(clients, monitors) or nil end)
			standing = worked and standing or nil
			if not standing then complain("where the windows are can't be read") end
			told(standing)
		end)
	end, focus_window = function(tag, x, y)
		find(tag, function(found)
			-- Focusing also moves the pointer to the center of the window, so move it back.
			if found then say("giving a window the keyboard", { ("[[BATCH]]/dispatch hl.dsp.focus({ window = \"address:%s\" });/dispatch hl.dsp.cursor.move({ x = %d, y = %d })"):format(found.address, rounded(x), rounded(y)),
				("[[BATCH]]/dispatch focuswindow address:%s;/dispatch movecursor %d %d"):format(found.address, rounded(x), rounded(y)) }, nothing) end
		end)
	end }
	--: is(all_stands, stands.DesktopWindowService)

	return { desktop_window_service = all_stands, create_window_controller = function(tag)
		--: is(tag, String)
		-- What prepare() has read; waiting: put() continues once that has arrived.
		local wanted, now, is_reading, waiting = nil, nil, false, nil
		--: is(wanted, Optional(Place)); is(now, Optional(Layout)); is(waiting, Optional(Function({}, {})))
		-- During a zoom: the monitors. Animations are off for that time.
		local around = nil --: is(around, Optional(Layout))
		return { move_and_resize = function(within, cannot)
			local known = around
			if known then return reshape(tag, true, known, within, cannot) end
			layout(function(there)
				if not there then return cannot() end
				around = there
				reshape(tag, false, there, within, cannot)
			end)
		end, end_resizing = function()
			if not around then return end
			around = nil
			find(tag, function(found) if found then set(found, "no_anim", "unset", "noanim", nothing) end end)
		end, read_placement = function(told)
			layout(function(there) if there then place_of(tag, there, told) else told(nil) end end)
		end, set_target_placement = function(to)
			wanted, is_reading = to, true
			layout(function(there)
				now, is_reading = there, false
				local go_on = waiting
				waiting = nil
				if go_on then go_on() end
			end)
		end, read_covered_work_areas = function(told)
			-- In one batch, so that both are from the same moment. Strings are escaped, so the answers contain no empty lines.
			o.ask("[[BATCH]]j/clients;j/monitors", function(answer)
				--: is(answer, Optional(String))
				local first, second = (answer or ""):match("^(.-)\n\n\n(.*)$")
				local clients, monitors = first and json.is_utf8(first) and json.parse(first) or nil, second and json.is_utf8(second) and json.parse((second:gsub("%s+$", ""))) or nil
				local worked, work_areas = pcall(function()
					local screens = {} --: is(screens, List(Screen))
					for i, each in ipairs(values.expect_items(monitors)) do screens[i] = (screen_from(each)) end
					for _, each in ipairs(values.expect_items(clients)) do
						local found, f = found_in(each, tag), values.expect_fields(each)
						-- The field was a boolean before 0.42.
						if found and found.is_floating and (f.fullscreen == 0 or f.fullscreen == false) then return placed.list_covered_work_areas(found, screens, nil) end
					end
					return nil
				end)
				if not worked then complain("which monitors a window lies on can't be read") end
				told(worked and work_areas and #work_areas > 0 and work_areas or nil)
			end)
		end, switch_to_window = function() go_to(tag) end, apply_target_placement = function(done, told)
			local function go_on()
				--: returns()
				local to, there = wanted, now
				if to and there then put(tag, to, there, done, told) else done() end
			end
			if is_reading then waiting = go_on else go_on() end
		end, pass_pointer_through = function(x, y, is_had, done) return let_through(tag, x, y, is_had, done) end, read_pointer_position = function(told) point_in(tag, told) end, follow_pointer = function() return carry(tag, nil, nil, nil) end, resize_with_pointer = function(side, how, tiled) return carry(tag, side, how, tiled) end, set_aspect_ratio_lock = function(whether) keep_shape(tag, whether) end, set_borderless = function(whether) bare(tag, whether) end }
	end }
end

return M
