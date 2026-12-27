-- Functions for this program's windows that Hyprland only provides through its own socket (as used by "hyprctl"), because Wayland doesn't have them or Hyprland doesn't support them there.
--
--   hyprland.new({ ask, pid, log, changed }) -> Hyprland. ask(text, told): sends the text to $XDG_RUNTIME_DIR/hypr/$HYPRLAND_INSTANCE_SIGNATURE/.socket.sock; told(answer) is called once, with nil if there was none. pid: of
--     this program. changed: window.stands' `changed`, from Hyprland's event socket (.socket2.sock)
--   hyprland.window(tag) -> Own: the window with that tag (xdg-toplevel-tag-v1)
--     own.carry() -> Carry: moves the window with the pointer until stop(). step(): the pointer has moved. A tiled window swaps places with its neighbors
--     own.pull(side, { shape, least_w, least_h }, tiled) -> Carry: moves its side "n", "e", "s" or "w" with the pointer and keeps the aspect ratio `shape` (width / height). The opposite side stays in place.
--       tiled(): called instead if the window is tiled, because then Hyprland determines the size. Needed because Hyprland's own option for keeping the aspect ratio uses the larger of both sizes, so that dragging a side inward has no effect
--     own.let_through(x, y, is_had, done) -> Carry: the pointer is at x, y (logical pixels in the window), where the window doesn't want it. Passes it to the window behind until step() finds it where
--       is_had(x, y) is true, then calls done(). Also ends if the window moves, is hidden or can't be found. Call step() regularly: Hyprland has no event for cursor motion outside the window. Needed because Hyprland finds a floating window by its box and ignores its input region (ViewHitTester.cpp, windowAtInternal), so no window gets the pointer there
--     own.find_pointer(told): told(x, y): where the pointer is, in logical pixels from the corner of the window's content, also if it is elsewhere; told(nil, 0): that can't be read
--     own.keep_shape(whether): keeps the aspect ratio however it's resized, including by Hyprland's own shortcuts
--     own.bare(whether): removes Hyprland's border, shadow, blur and rounded corners
--     own.place(told): told(place): the current position (window.placed); nil: it can't be read, or the window is fullscreen
--     own.prepare(place): reads the monitors and workspaces before the window is shown, so that put() is fast and it isn't visible elsewhere first. own.put(done, told): moves the window there once it's shown.
--       done(): it has been moved. told(workspace): it's on this workspace, which isn't visible. put() never changes which workspaces are visible
--     own.reshape(within, cannot): as in window.window. Without animation until rest(), because it follows the mouse wheel
--     own.go_to(): switches to the window's workspace and focuses the window
--   hyprland.stands: window.stands' Stands. Its set_hidden moves the windows to a special workspace of their own and back to the workspaces they were on, by commands
--
-- It only reads windows, monitors and workspaces, and only changes windows of this program, never Hyprland's settings. If Hyprland doesn't understand a command, that is logged once and has no other effect.
--
-- Why carry is needed: xdg_toplevel.move only works for a press on the window or its subsurfaces (0.57.2, SeatManager.cpp, surfaceInTree), and outside of a window only its popups get the pointer
-- (ViewHitTester.cpp). So a press on a popup beside the window can't move it.
local json = require("web.json")
local placed = require("window.placed")
local stands = require("window.stands")
local values = require("web.values")
local windows = require("window.window")

-- HIDING: the special workspace that set_hidden puts this program's windows on. Hyprland shows a special workspace only when asked to, and nothing here asks.
local M = { NAME = "hyprland", HIDING = "special:everything" }

local abs, floor, max = math.abs, math.floor, math.max

--: local Place = placed.Place
--: local Screen = placed.Screen

--: local Json = json.Json
--: Ask = Function({ String, Function({ Optional(String) }, {}) }, {})
--: Options = { ask = Ask, pid = Number, log = Function({ String }, {}), changed = Optional(Function({ Function({}, {}) }, {})) }
--: Away = { address = String, workspace = String, screen = Optional(String), is_seen = Boolean, recency = Number }
--: Found = { address = String, x = Number, y = Number, w = Number, h = Number, floats = Boolean }
--: extends(Found, placed.Box)
--: Carry = { step = Function({}, {}), stop = Function({}, {}) }
--: Shape = { shape = Number, least_w = Number, least_h = Number }
-- Cursor position, and the window's position once its animation has ended.
--: Glance = { x = Number, y = Number, left = Number, top = Number, workspace = String, floats = Boolean }
--: Own = { find_pointer = Function({ Function({ Optional(Number), Number }, {}) }, {}), carry = Function({}, { Carry }), let_through = Function({ Number, Number, Function({ Number, Number }, { Boolean }), Function({}, {}) }, { Carry }), pull = Function({ String, Shape, Function({}, {}) }, { Carry }), keep_shape = Function({ Boolean }, {}), bare = Function({ Boolean }, {}), place = Function({ Function({ Optional(Place) }, {}) }, {}), prepare = Function({ Place }, {}), put = Function({ Function({}, {}), Function({ Optional(String) }, {}) }, {}), reshape = Function({ windows.Within, Function({}, {}) }, {}), rest = Function({}, {}), go_to = Function({}, {}), around = Function({ Function({ Optional(placed.Box) }, {}) }, {}) }
-- on: the names of the workspaces, as used in commands, with the name of the monitor that each is on.
-- seen: those that are visible on a monitor.
--: Layout = { screens = List(Screen), by_id = Map(Number, Screen), on = Map(String, String), seen = Set(String) }
--: Hyprland = { stands = stands.Stands, window = Function({ String }, { Own }) }

-- AGAIN: polls between two checks of whether the window's workspace is visible. RESTING: polls without movement until polling slows down.
local AGAIN, RESTING = 30, 60
-- Tolerated difference between the reported and the actual window position, in pixels, since the cursor moves between the event and the answer.
local UNDER_WAY = 40

local function rounded(v) return floor(v + 0.5) end
--: is_function(rounded, { Number }, { Number })

function M.new(o)
	--: is(o, Options)
	local complained = {} --: is(complained, Set(String))
	local function complain(what)
		--: is(what, String)
		if complained[what] then return end
		complained[what] = true
		o.log("Hyprland: " .. what)
	end
	--: is_function(complain, { String }, {})

	-- told(value): the parsed JSON, or nil if it can't be read.
	local function read(what, told)
		--: is(what, String); is(told, Function({ Optional(Json) }, {}))
		o.ask("j/" .. what, function(answer)
			--: is(answer, Optional(String))
			local value = answer and json.is_utf8(answer) and json.read(answer) or nil
			if value == nil then complain(what .. " can't be read") end
			told(value)
		end)
	end
	--: is_function(read, { String, Function({ Optional(Json) }, {}) }, {})

	-- Which variant of each command this version of Hyprland understands, by index.
	local known = {} --: is(known, Map(String, Number))
	-- Tries the variants of a command until Hyprland understands one. done(whether it did).
	local function say(name, ways, done)
		--: is(name, String); is(ways, List(String)); is(done, Function({ Boolean }, {}))
		local function try(i)
			--: is(i, Number)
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
		--: is_function(try, { Number }, {})
		try(known[name] or 1)
	end
	--: is_function(say, { String, List(String), Function({ Boolean }, {}) }, {})

	local function box_in(f)
		--: is(f, Map(String, Json))
		local at, size = values.items(f.at), values.items(f.size)
		return values.number(at[1]), values.number(at[2]), values.number(size[1]), values.number(size[2])
	end
	--: is_function(box_in, { Map(String, Json) }, { Number, Number, Number, Number })

	local function found_in(value, tag)
		--: is(value, Json); is(tag, String)
		return (attempt(function()
			local f = values.fields(value)
			if f.pid ~= o.pid then return nil end
			-- Without tags (older versions), the program's windows can't be distinguished.
			if f.xdgTag ~= tag then return nil end
			local x, y, w, h = box_in(f)
			local new = { address = values.text(f.address), x = x, y = y, w = w, h = h, floats = values.boolean(f.floating) }
			--: is(new, Found)
			return new
		end))
	end
	--: is_function(found_in, { Json, String }, { Optional(Found) })

	-- told(nil): it doesn't exist.
	local function find(tag, told)
		--: is(tag, String); is(told, Function({ Optional(Found) }, {}))
		read("activewindow", function(one)
			--: is(one, Optional(Json))
			local found = one ~= nil and found_in(one, tag) or nil
			if found then return told(found) end
			read("clients", function(all)
				--: is(all, Optional(Json))
				if type(all) ~= "table" or all.is ~= "list" then return told(nil) end
				for _, each in ipairs(all.items) do
					local own = found_in(each, tag)
					if own then return told(own) end
				end
				complain("a window of this program isn't in its list, or has no tag there")
				told(nil)
			end)
		end)
	end
	--: is_function(find, { String, Function({ Optional(Found) }, {}) }, {})

	local function point(told)
		--: is(told, Function({ Optional(Number), Number }, {}))
		read("cursorpos", function(value)
			--: is(value, Optional(Json))
			local at = attempt(function()
				local f = values.fields(value)
				return { x = values.number(f.x), y = values.number(f.y) }
			end)
			if at then told(at.x, at.y) else told(nil, 0) end
		end)
	end
	--: is_function(point, { Function({ Optional(Number), Number }, {}) }, {})

	-- The pointer, counted from the corner of the window's content. Both are read in one batch, so that they are from the same moment.
	local function point_in(tag, told)
		--: is(tag, String); is(told, Function({ Optional(Number), Number }, {}))
		o.ask("[[BATCH]]j/cursorpos;j/clients", function(answer)
			--: is(answer, Optional(String))
			-- Strings are escaped, so the answers contain no empty lines.
			local first, second = (answer or ""):match("^(.-)\n\n\n(.*)$")
			local pointer, clients = first and json.is_utf8(first) and json.read(first) or nil, second and json.is_utf8(second) and json.read((second:gsub("%s+$", ""))) or nil
			local x, y = nil, 0 --: is(x, Optional(Number))
			attempt(function()
				local at = values.fields(pointer)
				for _, each in ipairs(values.items(clients)) do
					local own = found_in(each, tag)
					if own then x, y = values.number(at.x) - own.x, values.number(at.y) - own.y end
				end
			end)
			if not x then complain("where the pointer is in a window can't be read") end
			told(x, y)
		end)
	end
	--: is_function(point_in, { String, Function({ Optional(Number), Number }, {}) }, {})

	-- old: the name before 0.53, if it was different.
	local function set(found, prop, value, old, done)
		--: is(found, Found); is(prop, String); is(value, String); is(old, String); is(done, Function({ Boolean }, {}))
		say(prop, { ("/dispatch hl.dsp.window.set_prop({ prop = %q, value = %q, window = \"address:%s\" })"):format(prop, value, found.address),
			("/dispatch setprop address:%s %s %s"):format(found.address, prop, value), ("/dispatch setprop address:%s %s %s"):format(found.address, old, value), ("/setprop address:%s %s %s"):format(found.address, old, value) }, done)
	end
	--: is_function(set, { Found, String, String, String, Function({ Boolean }, {}) }, {})
	local function nothing() end
	--: is_function(nothing, { Boolean }, {})

	local function move_to(found, x, y, done)
		--: is(found, Found); is(x, Number); is(y, Number); is(done, Function({ Boolean }, {}))
		say("moving a window", { ("/dispatch hl.dsp.window.move({ x = %d, y = %d, window = \"address:%s\" })"):format(rounded(x), rounded(y), found.address),
			("/dispatch movewindowpixel exact %d %d,address:%s"):format(rounded(x), rounded(y), found.address) }, done)
	end
	--: is_function(move_to, { Found, Number, Number, Function({ Boolean }, {}) }, {})
	local function place(found, x, y, w, h, done)
		--: is(found, Found); is(x, Number); is(y, Number); is(w, Number); is(h, Number); is(done, Function({ Boolean }, {}))
		local by = found.address
		say("resizing a window", {
			("[[BATCH]]/dispatch hl.dsp.window.resize({ x = %d, y = %d, window = \"address:%s\" });/dispatch hl.dsp.window.move({ x = %d, y = %d, window = \"address:%s\" })"):format(rounded(w), rounded(h), by, rounded(x), rounded(y), by),
			("[[BATCH]]/dispatch resizewindowpixel exact %d %d,address:%s;/dispatch movewindowpixel exact %d %d,address:%s"):format(rounded(w), rounded(h), by, rounded(x), rounded(y), by),
		}, done)
	end
	--: is_function(place, { Found, Number, Number, Number, Number, Function({ Boolean }, {}) }, {})
	-- The command for older versions moves the focused window.
	local function move_toward(found, toward, done)
		--: is(found, Found); is(toward, String); is(done, Function({ Boolean }, {}))
		say("moving a window among others", { ("/dispatch hl.dsp.window.move({ direction = %q, window = \"address:%s\" })"):format(toward, found.address), "/dispatch movewindow " .. toward:sub(1, 1) }, done)
	end
	--: is_function(move_toward, { Found, String, Function({ Boolean }, {}) }, {})

	-- side: the one to resize, nil: moves the whole window.
	local function carry(tag, side, how, tiled)
		--: is(tag, String); is(side, Optional(String)); is(how, Optional(Shape)); is(tiled, Optional(Function({}, {})))
		local own, from_x, from_y, is_busy, is_wanted, is_over, last = nil, 0, 0, true, false, false, nil
		--: is(own, Optional(Found)); is(last, Optional(String))
		local go = function() end --: is(go, Function({}, {}))
		local function rest()
			is_busy = false
			local found = own
			if is_wanted then return go() end
			if is_over and found and found.floats then set(found, "no_anim", "unset", "noanim", nothing) end
		end
		--: is_function(rest, {}, {})
		-- On which side the pointer has left the box of a tiled window.
		local function left_by(found, x, y)
			--: is(found, Found); is(x, Number); is(y, Number)
			local dx = x < found.x and x - found.x or x > found.x + found.w and x - found.x - found.w or 0
			local dy = y < found.y and y - found.y or y > found.y + found.h and y - found.y - found.h or 0
			if dx == 0 and dy == 0 then return nil end
			if abs(dx) >= abs(dy) then return dx < 0 and "left" or "right" end
			return dy < 0 and "up" or "down"
		end
		--: is_function(left_by, { Found, Number, Number }, { Optional(String) })
		go = function()
			is_busy, is_wanted = true, false
			local found = own
			if not found then return rest() end
			point(function(x, y)
				if not x then return rest() end
				if how then
					local dx, dy = x - from_x, y - from_y
					local w = side == "e" and found.w + dx or side == "w" and found.w - dx or (side == "s" and found.h + dy or found.h - dy) * how.shape
					w = max(w, how.least_w, how.least_h * how.shape)
					local h = w / how.shape
					return place(found, side == "w" and found.x + found.w - w or found.x, side == "n" and found.y + found.h - h or found.y, w, h, rest)
				end
				if found.floats then return move_to(found, found.x + x - from_x, found.y + y - from_y, rest) end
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
			if found and not found.floats and tiled then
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
				if found.floats then set(found, "no_anim", "1", "noanim", rest) else rest() end
			end)
		end)
		return { step = function()
			if is_busy then is_wanted = true else go() end
		end, stop = function()
			is_over = true
			if not is_busy then rest() end
		end }
	end
	--: is_function(carry, { String, Optional(String), Optional(Shape), Optional(Function({}, {})) }, { Carry })

	-- Reads the cursor and window position in one batch, so that both are from the same moment. told(nil): no such window, or the answer couldn't be parsed.
	local function glance(address, told)
		--: is(address, String); is(told, Function({ Optional(Glance) }, {}))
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
			told({ x = now_x, y = now_y, left = at_x, top = at_y, workspace = workspace, floats = answer:match('"floating":%s*(%a+)', from) == "true" })
		end)
	end
	--: is_function(glance, { String, Function({ Optional(Glance) }, {}) }, {})
	-- Whether a workspace is visible on any monitor. If that can't be determined, false.
	local function is_seen(workspace, told)
		--: is(workspace, String); is(told, Function({ Boolean }, {}))
		o.ask("j/monitors", function(answer)
			--: is(answer, Optional(String))
			for name in (answer or ""):gmatch('Workspace":%s*{.-"name":%s*"(.-)"%s*}') do if name == workspace then return told(true) end end
			told(false)
		end)
	end
	--: is_function(is_seen, { String, Function({ Boolean }, {}) }, {})
	-- Hyprland only re-evaluates which window is under the cursor when it moves, so move a resting cursor to where it already is. 0.49 ignores a move to the same pixel, hence the detour. It also leaves the keyboard focus alone
	-- until the next real motion.
	local function nudge(at)
		--: is(at, Glance)
		say("moving the pointer", { ("/dispatch hl.dsp.cursor.move({ x = %d, y = %d })"):format(at.x, at.y), ("[[BATCH]]/dispatch movecursor %d %d;/dispatch movecursor %d %d"):format(at.x + 1, at.y, at.x, at.y) }, nothing)
	end
	--: is_function(nudge, { Glance }, {})

	local function let_through(tag, x, y, is_had, done)
		--: is(tag, String); is(x, Number); is(y, Number); is(is_had, Function({ Number, Number }, { Boolean })); is(done, Function({}, {}))
		-- is_on: whether no_focus is set. is_new: is_on just changed and the cursor hasn't moved since. still: number of polls without any movement.
		local own, is_busy, is_over, is_alone, is_on, is_new, steps, still, last = nil, true, false, false, false, false, 0, 0, nil
		--: is(own, Optional(Found)); is(last, Optional(Glance))
		local function finish()
			if is_over then return end
			is_over = true
			local found = own
			if found and is_on then set(found, "no_focus", "unset", "nofocus", nothing) end
			done()
		end
		--: is_function(finish, {}, {})
		local function turn(found, on)
			--: is(found, Found); is(on, Boolean)
			is_on, is_new = on, true
			set(found, "no_focus", on and "1" or "unset", "nofocus", function(ok)
				is_busy = false
				if not ok then finish() end
			end)
		end
		--: is_function(turn, { Found, Boolean }, {})
		find(tag, function(found)
			if is_over then return end
			if not found then return finish() end
			own = found
			-- Nothing is behind a tiled window.
			if not found.floats then
				is_alone, is_busy = true, false
				return
			end
			glance(found.address, function(now)
				if is_over then return end
				-- Hyprland reports the target of a move animation, not the current position. If that contradicts the pointer position in the window, an animation is running: do nothing.
				if not now or abs(now.x - x - now.left) > UNDER_WAY or abs(now.y - y - now.top) > UNDER_WAY then return finish() end
				last = now
				turn(found, true)
			end)
		end)
		return { step = function()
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
				if not now or not now.floats or not before then return finish() end
				last = now
				local has_moved, is_pointed = now.left ~= before.left or now.top ~= before.top, now.x ~= before.x or now.y ~= before.y
				still = (has_moved or is_pointed) and 0 or still + 1
				-- A moving window takes the pointer, and decides again from its own motion events.
				local on = not has_moved and not is_had(now.x - now.left, now.y - now.top)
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
	--: is_function(let_through, { String, Number, Number, Function({ Number, Number }, { Boolean }), Function({}, {}) }, { Carry })

	local function bare(tag, whether)
		--: is(tag, String); is(whether, Boolean)
		find(tag, function(found)
			if not found then return end
			set(found, "border_size", whether and "0" or "unset", "bordersize", nothing)
			set(found, "rounding", whether and "0" or "unset", "rounding", nothing)
			set(found, "no_shadow", whether and "1" or "unset", "noshadow", nothing)
			-- Before 0.53, no protocol controls what is blurred.
			set(found, "no_blur", whether and "1" or "unset", "noblur", nothing)
		end)
	end
	--: is_function(bare, { String, Boolean }, {})

	local function keep_shape(tag, whether)
		--: is(tag, String); is(whether, Boolean)
		find(tag, function(found)
			if found then set(found, "keep_aspect_ratio", whether and "1" or "unset", "keepaspectratio", nothing) end
		end)
	end
	--: is_function(keep_shape, { String, Boolean }, {})

	-- The name of a workspace for use in a command, or nil for a name with characters that separate commands.
	local function named(fields)
		--: is(fields, Map(String, Json))
		-- Since 0.57 only numbered workspaces have an id. Before, the others had negative ones.
		local id, name = fields.id, values.text(fields.name)
		if type(id) == "number" and id > 0 then return ("%d"):format(id) end
		if name:find("[;,%c]") then return nil end
		return name:find("^special") and name or "name:" .. name
	end
	--: is_function(named, { Map(String, Json) }, { Optional(String) })

	local function screen_from(value)
		--: is(value, Json)
		local f = values.fields(value)
		local scale, turned, reserved = values.number(f.scale), values.number(f.transform) % 2 == 1, values.items(f.reserved)
		local wide, high = values.number(f.width) / scale, values.number(f.height) / scale
		if turned then wide, high = high, wide end
		local x, y, w, h = values.number(f.x), values.number(f.y), rounded(wide), rounded(high)
		local left, top, right, bottom = values.number(reserved[1]), values.number(reserved[2]), values.number(reserved[3]), values.number(reserved[4])
		local new = { name = values.text(f.name), about = values.text(f.description), x = x, y = y, w = w, h = h, work = { x = x + left, y = y + top, w = w - left - right, h = h - top - bottom }, is_active = values.boolean(f.focused) }
		--: is(new, Screen)
		return new, values.number(f.id)
	end
	--: is_function(screen_from, { Json }, { Screen, Number })

	local function layout(told)
		--: is(told, Function({ Optional(Layout) }, {}))
		read("monitors", function(monitors)
			--: is(monitors, Optional(Json))
			read("workspaces", function(workspaces)
				--: is(workspaces, Optional(Json))
				local new = monitors ~= nil and workspaces ~= nil and attempt(function()
					local now = { screens = {}, by_id = {}, on = {}, seen = {} } --: is(now, Layout)
					for _, each in ipairs(values.items(monitors)) do
						local screen, id = screen_from(each)
						now.screens[#now.screens + 1], now.by_id[id] = screen, screen
						local f = values.fields(each)
						for _, shown in ipairs({ f.activeWorkspace, f.specialWorkspace }) do
							local name = values.fields(shown).name ~= "" and named(values.fields(shown))
							if name then now.seen[name] = true end
						end
					end
					for _, each in ipairs(values.items(workspaces)) do
						local f = values.fields(each)
						local name = named(f)
						if name then now.on[name] = values.text(f.monitor) end
					end
					return now
				end) or nil
				if not new then complain("its monitors and workspaces can't be read") end
				told(new)
			end)
		end)
	end
	--: is_function(layout, { Function({ Optional(Layout) }, {}) }, {})

	local function place_in(value, tag, now)
		--: is(value, Json); is(tag, String); is(now, Layout)
		return (attempt(function()
			local found, f = found_in(value, tag), values.fields(value)
			local on = found and now.by_id[values.number(f.monitor)]
			-- While it's fullscreen, this isn't its normal position. The field was a boolean before 0.42.
			if not found or not on or f.fullscreen ~= 0 and f.fullscreen ~= false then return nil end
			-- Put away by set_hidden: where it is now isn't its place.
			if values.text(values.fields(f.workspace).name) == M.HIDING then return nil end
			return placed.of(found, now.screens, on, { desktop = M.NAME, workspace = named(values.fields(f.workspace)), floats = found.floats, is_sticky = values.boolean(f.pinned) })
		end))
	end
	--: is_function(place_in, { Json, String, Layout }, { Optional(Place) })

	local function place_of(tag, now, told)
		--: is(tag, String); is(now, Layout); is(told, Function({ Optional(Place) }, {}))
		read("clients", function(all)
			--: is(all, Optional(Json))
			if type(all) ~= "table" or all.is ~= "list" then return told(nil) end
			for _, each in ipairs(all.items) do
				local own = place_in(each, tag, now)
				if own then return told(own) end
			end
			told(nil)
		end)
	end
	--: is_function(place_of, { String, Layout, Function({ Optional(Place) }, {}) }, {})

	local function put(tag, wanted, now, done, told)
		--: is(tag, String); is(wanted, Place); is(now, Layout); is(done, Function({}, {})); is(told, Function({ Optional(String) }, {}))
		find(tag, function(found)
			if not found then return done() end
			wanted = placed.sized(wanted, found.w, found.h)
			local by, workspace, on, active = found.address, wanted.workspace, nil, nil
			--: is(on, Optional(Screen)); is(active, Optional(Screen))
			for _, s in ipairs(now.screens) do
				if workspace and now.on[workspace] == s.name then on = s end
				if s.is_active then active = s end
			end
			local screen = on or placed.screen_of(wanted, now.screens) or active or now.screens[1]
			if not screen then return done() end
			local to = placed.target(wanted, now.screens, screen)
			local x, y, w, h = rounded(to.x), rounded(to.y), rounded(to.w), rounded(to.h)
			-- The commands for 0.55 and later, and for earlier versions. Without animation, so that the move isn't visible.
			local new, old = { ("/dispatch hl.dsp.window.set_prop({ prop = \"no_anim\", value = \"1\", window = \"address:%s\" })"):format(by) }, {} --: is(new, List(String)); is(old, List(String))
			local function add(a, b)
				--: is(a, String); is(b, String)
				new[#new + 1], old[#old + 1] = ("/dispatch hl.dsp.window.%s, window = \"address:%s\" })"):format(a, by), ("/dispatch %saddress:%s"):format(b, by)
			end
			--: is_function(add, { String, String }, {})
			-- The workspace first, because Hyprland changes the position when it's on another monitor.
			if workspace then
				add(("move({ workspace = %q, follow = false"):format(workspace), ("movetoworkspacesilent %s,"):format(workspace))
				-- The workspace didn't exist, so it only has this window, and Hyprland created it on the active monitor.
				if not on then
					new[#new + 1] = ("/dispatch hl.dsp.workspace.move({ workspace = %q, monitor = %q })"):format(workspace, screen.name)
					old[#old + 1] = ("/dispatch moveworkspacetomonitor %s %s"):format(workspace, screen.name)
				end
			end
			if wanted.floats and (w ~= found.w or h ~= found.h) then add(("resize({ x = %d, y = %d"):format(w, h), ("resizewindowpixel exact %d %d,"):format(w, h)) end
			add(("move({ x = %d, y = %d"):format(x, y), ("movewindowpixel exact %d %d,"):format(x, y))
			-- It's shown as a floating window first, so that the tiled windows of the current workspace don't make room for it.
			if not wanted.floats then add("float({ action = \"off\"", "settiled ") end
			local rest = table.concat(old, ";")
			local function past(name) return ("[[BATCH]]/dispatch setprop address:%s %s 1;%s"):format(by, name, rest) end
			--: is_function(past, { String }, { String })
			say("putting a window where it was", { "[[BATCH]]" .. table.concat(new, ";"), past("no_anim"), past("noanim") }, function()
				set(found, "no_anim", "unset", "noanim", nothing)
				-- Not in the batch: that may be repeated in another variant, and before 0.55 pinning toggles.
				if wanted.is_sticky then
					say("pinning", { ("/dispatch hl.dsp.window.pin({ action = \"on\", window = \"address:%s\" })"):format(by), "/dispatch pin address:" .. by }, nothing)
				end
				done()
				if not workspace or now.seen[workspace] then return told(nil) end
				layout(function(after)
					if after then place_of(tag, after, function(own)
						local is_on = own and own.workspace
						told(is_on and not after.seen[is_on] and is_on:gsub("^name:", ""):gsub("^special:", "") or nil)
					end) end
				end)
			end)
		end)
	end
	--: is_function(put, { String, Place, Layout, Function({}, {}), Function({ Optional(String) }, {}) }, {})

	local function reshape(tag, is_still, now, within, cannot)
		--: is(tag, String); is(is_still, Boolean); is(now, Layout); is(within, windows.Within); is(cannot, Function({}, {}))
		find(tag, function(found)
			if not found or not found.floats then return cannot() end
			local x, y, on = found.x + found.w / 2, found.y + found.h / 2, now.screens[1]
			for _, s in ipairs(now.screens) do if x >= s.x and y >= s.y and x < s.x + s.w and y < s.y + s.h then on = s end end
			if not on then return cannot() end
			local work = on.work
			local box = within({ x = work.x - found.x, y = work.y - found.y, w = work.w, h = work.h })
			if not box then return end
			local function go() place(found, found.x + box.x, found.y + box.y, box.w, box.h, nothing) end
			--: is_function(go, {}, {})
			if is_still then go() else set(found, "no_anim", "1", "noanim", go) end
		end)
	end
	--: is_function(reshape, { String, Boolean, Layout, windows.Within, Function({}, {}) }, {})

	-- Focusing by a dispatcher moves the pointer to the window's center (unless cursor:no_warps is set), so it's moved back to where the person has it. Hyprland leaves the keyboard focus
	-- alone after that until the next real motion.
	local function focus(address, x, y)
		--: is(address, String); is(x, Number); is(y, Number)
		say("giving a window the keyboard", { ("[[BATCH]]/dispatch hl.dsp.focus({ window = \"address:%s\" });/dispatch hl.dsp.cursor.move({ x = %d, y = %d })"):format(address, rounded(x), rounded(y)),
			("[[BATCH]]/dispatch focuswindow address:%s;/dispatch movecursor %d %d"):format(address, rounded(x), rounded(y)) }, nothing)
	end
	--: is_function(focus, { String, Number, Number }, {})

	local function go_to(tag)
		--: is(tag, String)
		find(tag, function(found)
			if not found then return end
			point(function(x, y)
				if x then focus(found.address, x, y)
				else say("going to a window", { ("/dispatch hl.dsp.focus({ window = \"address:%s\" })"):format(found.address), "/dispatch focuswindow address:" .. found.address }, nothing) end
			end)
		end)
	end
	--: is_function(go_to, { String }, {})

	-- Its layer within the workspace: tiled, floating, fullscreen, allowed above fullscreen, pinned. A special workspace is above the others.
	local function rank_of(f, is_filled)
		--: is(f, Map(String, Json)); is(is_filled, Boolean)
		-- These were booleans before 0.42.
		local fills = f.fullscreen ~= 0 and f.fullscreen ~= false
		local rank = fills and 2 or f.pinned == true and 4 or is_filled and f.allowedOverFullscreen == true and 3 or f.floating == true and 1 or 0
		return rank + (values.text(values.fields(f.workspace).name):find("^special") and 5 or 0)
	end
	--: is_function(rank_of, { Map(String, Json), Boolean }, { Number })
	local function standing_in(clients, monitors)
		--: is(clients, Json); is(monitors, Json)
		local standing, seen, filled = { screens = {}, windows = {} }, {}, {} --: is(standing, stands.Standing); is(seen, Set(String)); is(filled, Set(String))
		for _, each in ipairs(values.items(monitors)) do
			local screen, f = screen_from(each), values.fields(each)
			standing.screens[#standing.screens + 1] = { name = screen.name, x = screen.x, y = screen.y, w = screen.w, h = screen.h }
			for _, shown in ipairs({ f.activeWorkspace, f.specialWorkspace }) do seen[values.text(values.fields(shown).name)] = true end
		end
		local shown = {} --: is(shown, List(Map(String, Json)))
		for _, each in ipairs(values.items(clients)) do
			local f = values.fields(each)
			local workspace = values.text(values.fields(f.workspace).name)
			-- hidden: it's in a group, and another window of that is shown.
			if f.mapped == true and f.hidden == false and (f.pinned == true or workspace ~= "" and seen[workspace]) then
				shown[#shown + 1] = f
				if f.fullscreen ~= 0 and f.fullscreen ~= false then filled[workspace] = true end
			end
		end
		-- Within a layer, Hyprland's list is ordered from back to front.
		for rank = 0, 9 do
			for _, f in ipairs(shown) do
				if rank_of(f, filled[values.text(values.fields(f.workspace).name)] or false) == rank then
					local tag, x, y, w, h = nil, box_in(f) --: is(tag, Optional(String))
					if f.pid == o.pid and type(f.xdgTag) == "string" and f.xdgTag ~= "" then tag = f.xdgTag end
					standing.windows[#standing.windows + 1] = { tag = tag, x = x, y = y, w = w, h = h }
				end
			end
		end
		return standing
	end
	--: is_function(standing_in, { Json, Json }, { stands.Standing })
	-- The windows that set_hidden put away, the one used last at the end. workspace: where each was, as a command names it. screen: the monitor that workspace was on, since
	-- Hyprland drops a workspace without windows and makes it anew on the active monitor.
	local put_away = nil --: is(put_away, Optional(List(Away)))
	local function set_hidden(so, done)
		--: is(so, Boolean); is(done, Function({ Boolean }, {}))
		local away = put_away
		if not so then
			if not away then return done(true) end
			local new, old, is_placed = {}, {}, {} --: is(new, List(String)); is(old, List(String)); is(is_placed, Set(String))
			for _, one in ipairs(away) do
				new[#new + 1] = ("/dispatch hl.dsp.window.move({ workspace = %q, follow = false, window = \"address:%s\" })"):format(one.workspace, one.address)
				old[#old + 1] = ("/dispatch movetoworkspacesilent %s,address:%s"):format(one.workspace, one.address)
				local screen = one.screen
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
				if not last or not last.is_seen then return end
				point(function(x, y) if x then focus(last.address, x, y) end end)
			end)
		end
		if away then return done(true) end
		layout(function(there)
			if not there then return done(false) end
			read("clients", function(clients)
				--: is(clients, Optional(Json))
				local list = clients ~= nil and attempt(function()
					local out = {} --: is(out, List(Away))
					for _, each in ipairs(values.items(clients)) do
						local f = values.fields(each)
						local on = values.fields(f.workspace)
						local workspace = named(on)
						if f.pid == o.pid and f.mapped == true and workspace and values.text(on.name) ~= M.HIDING then
							out[#out + 1] = { address = values.text(f.address), workspace = workspace, screen = there.on[workspace], is_seen = there.seen[workspace] == true, recency = values.number(f.focusHistoryID) }
						end
					end
					table.sort(out, function(a, b) return a.recency > b.recency end)
					return out
				end) or nil
				if not list then return done(false) end
				if #list == 0 then
					put_away = list
					return done(true)
				end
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
	--: is_function(set_hidden, { Boolean, Function({ Boolean }, {}) }, {})

	local all_stands = { changed = o.changed, set_hidden = set_hidden, pointer = point, keeps_press = false, popups_above = false, animates_gaps = true, look = function(told)
		-- In one batch, so that both are from the same moment. Strings are escaped, so the answers contain no empty lines.
		o.ask("[[BATCH]]j/clients;j/monitors", function(answer)
			--: is(answer, Optional(String))
			local first, second = (answer or ""):match("^(.-)\n\n\n(.*)$")
			local clients, monitors = first and json.is_utf8(first) and json.read(first) or nil, second and json.is_utf8(second) and json.read((second:gsub("%s+$", ""))) or nil
			local standing = clients ~= nil and monitors ~= nil and attempt(function() return standing_in(clients, monitors) end) or nil
			if not standing then complain("where the windows are can't be read") end
			told(standing)
		end)
	end, focus = function(tag, x, y)
		find(tag, function(found)
			-- Focusing also moves the pointer to the center of the window, so move it back.
			if found then say("giving a window the keyboard", { ("[[BATCH]]/dispatch hl.dsp.focus({ window = \"address:%s\" });/dispatch hl.dsp.cursor.move({ x = %d, y = %d })"):format(found.address, rounded(x), rounded(y)),
				("[[BATCH]]/dispatch focuswindow address:%s;/dispatch movecursor %d %d"):format(found.address, rounded(x), rounded(y)) }, nothing) end
		end)
	end }
	--: is(all_stands, stands.Stands)

	return { stands = all_stands, window = function(tag)
		--: is(tag, String)
		-- What prepare() has read; waiting: put() continues once that has arrived.
		local wanted, now, is_reading, waiting = nil, nil, false, nil
		--: is(wanted, Optional(Place)); is(now, Optional(Layout)); is(waiting, Optional(Function({}, {})))
		-- During a zoom: the monitors. Animations are off for that time.
		local around = nil --: is(around, Optional(Layout))
		return { reshape = function(within, cannot)
			local known = around
			if known then return reshape(tag, true, known, within, cannot) end
			layout(function(there)
				if not there then return cannot() end
				around = there
				reshape(tag, false, there, within, cannot)
			end)
		end, rest = function()
			if not around then return end
			around = nil
			find(tag, function(found) if found then set(found, "no_anim", "unset", "noanim", nothing) end end)
		end, place = function(told)
			layout(function(there) if there then place_of(tag, there, told) else told(nil) end end)
		end, prepare = function(to)
			wanted, is_reading = to, true
			layout(function(there)
				now, is_reading = there, false
				local go_on = waiting
				waiting = nil
				if go_on then go_on() end
			end)
		-- Never a part of the window here: Hyprland draws a floating window's popups with it (0.57.2, renderWorkspaceWindows), and gives the pointer outside of a window only to its popups.
		end, around = function(told) told(nil) end, go_to = function() go_to(tag) end, put = function(done, told)
			local function go_on()
				local to, there = wanted, now
				if to and there then put(tag, to, there, done, told) else done() end
			end
			--: is_function(go_on, {}, {})
			if is_reading then waiting = go_on else go_on() end
		end, let_through = function(x, y, is_had, done) return let_through(tag, x, y, is_had, done) end, find_pointer = function(told) point_in(tag, told) end, carry = function() return carry(tag, nil, nil, nil) end, pull = function(side, how, tiled) return carry(tag, side, how, tiled) end, keep_shape = function(whether) keep_shape(tag, whether) end, bare = function(whether) bare(tag, whether) end }
	end }
end
--: is_function(M.new, { Options }, { Hyprland })

return M
