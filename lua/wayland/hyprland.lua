-- What Hyprland does for a window of this program only if it's asked over a socket of its own, as "hyprctl" does: Wayland has no word for it, or Hyprland doesn't listen to it.
--
--   hyprland.new({ ask, pid, log }) -> Hyprland. ask(text, told): sends that to $XDG_RUNTIME_DIR/hypr/$HYPRLAND_INSTANCE_SIGNATURE/.socket.sock; told(answer) comes once, nil: there was none. pid: of
--     this program
--   hyprland.window(tag) -> Own: the window with that tag (xdg-toplevel-tag-v1)
--     own.carry() -> Carry: the window goes with the pointer from now on, until stop(). step(): the pointer has moved. One that lies in a row with others changes places with them
--     own.pull(side, { shape, least_w, least_h }, tiled) -> Carry: its side "n", "e", "s" or "w" goes with the pointer from now on, and it stays `shape` times as wide as it's high; the opposite side stays where it
--       is. tiled(): it's called instead where it lies in a row with others, whose sizes are Hyprland's. Needed because Hyprland, told to keep a shape, takes the larger of both sizes, so that a side can't be pushed in
--     own.let_through(is_had, done) -> Carry: the pointer is on a place of the window that it doesn't want, so whatever is behind gets it, until step() finds it where is_had(x, y) is true, in logical pixels of the
--       window; done() then. Needed because Hyprland finds a floating window by its box, whatever its input region (ViewHitTester.cpp, windowAtInternal), and then nobody gets the pointer
--     own.keep_shape(whether): it's as wide for its height as before however it's resized, also by Hyprland's own keys
--     own.bare(whether): it has no border, shadow, blur or round corners of Hyprland's
--
-- It's only asked for windows, and only told what to do with those of this program; its settings stay as they are. What isn't understood is said in the log once, and then nothing happens.
--
-- Why carry is needed: xdg_toplevel.move only counts for a press on the window or its subsurfaces (0.57.2, SeatManager.cpp, surfaceInTree), and nothing but popups gets the pointer outside of a window
-- (ViewHitTester.cpp). So a press on something beside it can't move it.
local json = require("web.json")
local values = require("web.values")

local M = {}

local abs, floor, max = math.abs, math.floor, math.max

--: local Json = json.Json
--: Ask = Function({ String, Function({ Optional(String) }, {}) }, {})
--: Options = { ask = Ask, pid = Number, log = Function({ String }, {}) }
--: Found = { address = String, x = Number, y = Number, w = Number, h = Number, floats = Boolean }
--: Carry = { step = Function({}, {}), stop = Function({}, {}) }
--: Shape = { shape = Number, least_w = Number, least_h = Number }
--: Own = { carry = Function({}, { Carry }), let_through = Function({ Function({ Number, Number }, { Boolean }), Function({}, {}) }, { Carry }), pull = Function({ String, Shape, Function({}, {}) }, { Carry }), keep_shape = Function({ Boolean }, {}), bare = Function({ Boolean }, {}) }
--: Hyprland = { window = Function({ String }, { Own }) }


-- After how many looks for the pointer it's looked again where the window is.
local AGAIN = 25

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

	-- told(value): of its JSON, or nil if it can't be read.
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

	-- Which way of saying something it has understood.
	local known = {} --: is(known, Map(String, Number))
	-- Says it in the first way that it understands. done(whether it was).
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

	local function found_in(value, tag)
		--: is(value, Json); is(tag, String)
		return (attempt(function()
			local f = values.fields(value)
			if f.pid ~= o.pid then return nil end
			-- Before it had tags, a window can't be told from the others of this program.
			if f.xdgTag ~= tag then return nil end
			local at, size = values.items(f.at), values.items(f.size)
			local new = { address = values.text(f.address), x = values.number(at[1]), y = values.number(at[2]), w = values.number(size[1]), h = values.number(size[2]), floats = values.boolean(f.floating) }
			--: is(new, Found)
			return new
		end))
	end
	--: is_function(found_in, { Json, String }, { Optional(Found) })

	-- told(nil): it isn't there.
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

	-- old: what it was called before 0.53, if that was something else.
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
	-- The old way moves the window that has the focus.
	local function move_toward(found, toward, done)
		--: is(found, Found); is(toward, String); is(done, Function({ Boolean }, {}))
		say("moving a window among others", { ("/dispatch hl.dsp.window.move({ direction = %q, window = \"address:%s\" })"):format(toward, found.address), "/dispatch movewindow " .. toward:sub(1, 1) }, done)
	end
	--: is_function(move_toward, { Found, String, Function({ Boolean }, {}) }, {})

	-- side: the one that is pulled, nil: the whole window goes along.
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
		-- Which way the pointer has left the box of one that lies in a row.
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
					-- Once for each side: where nobody is, it stays.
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
				-- Else it comes after the pointer in the time that windows take to get somewhere.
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

	local function let_through(tag, is_had, done)
		--: is(tag, String); is(is_had, Function({ Number, Number }, { Boolean })); is(done, Function({}, {}))
		local own, is_busy, is_over, is_alone, steps = nil, true, false, false, 0 --: is(own, Optional(Found))
		local function stop()
			local found = own
			if is_over then return end
			is_over = true
			if found then set(found, "no_focus", "unset", "nofocus", nothing) end
			done()
		end
		--: is_function(stop, {}, {})
		find(tag, function(found)
			-- Behind one that lies in a row with others there is none.
			if not found or not found.floats then
				is_alone, is_busy = true, false
				return
			end
			own = found
			set(found, "no_focus", "1", "nofocus", function() is_busy = false end)
		end)
		return { step = function()
			if is_busy or is_over then return end
			steps = steps + 1
			-- It can float later on.
			if is_alone then return steps >= AGAIN and stop() or nil end
			is_busy = true
			local function look()
				point(function(x, y)
					is_busy = false
					local found = own
					if not found or not x or is_had(x - found.x, y - found.y) then stop() end
				end)
			end
			-- It can be moved meanwhile, such as by a key.
			if steps % AGAIN ~= 0 then return look() end
			find(tag, function(found)
				own = found or own
				look()
			end)
		end, stop = stop }
	end
	--: is_function(let_through, { String, Function({ Number, Number }, { Boolean }), Function({}, {}) }, { Carry })

	local function bare(tag, whether)
		--: is(tag, String); is(whether, Boolean)
		find(tag, function(found)
			if not found then return end
			set(found, "border_size", whether and "0" or "unset", "bordersize", nothing)
			set(found, "rounding", whether and "0" or "unset", "rounding", nothing)
			set(found, "no_shadow", whether and "1" or "unset", "noshadow", nothing)
			-- Before 0.53 there's no protocol for what is blurred.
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

	return { window = function(tag)
		--: is(tag, String)
		return { let_through = function(is_had, done) return let_through(tag, is_had, done) end, carry = function() return carry(tag, nil, nil, nil) end, pull = function(side, how, tiled) return carry(tag, side, how, tiled) end, keep_shape = function(whether) keep_shape(tag, whether) end, bare = function(whether) bare(tag, whether) end }
	end }
end
--: is_function(M.new, { Options }, { Hyprland })

return M
