-- Reads and sets the positions of the program's windows in sway, over its IPC socket (sway-ipc(7)), because Wayland doesn't provide them.
--
--   sway.new({ ask, pid, log }) -> placing.Desktop. ask(type, text, told): sends a message of that type to $SWAYSOCK. told(answer) is called once, with nil if there was none. pid: of this program
--
-- It only requests the tree, which has the outputs, workspaces and windows of all programs, and only sends commands for this program's windows.
local json = require("web.json")
local placed = require("window.placed")
local placing = require("wayland.placing")
local values = require("web.values")

local M = {}

--: local Json = json.Json
--: local Screen = placed.Screen
--: local Shown = placing.Shown
--: local Seen = placing.Seen
--: Ask = Function({ Number, String, Function({ Optional(String) }, {}) }, {})
--: Options = { ask = Ask, pid = Number, log = Function({ String }, {}) }

local RUN, TREE = 0, 4
-- The workspace of windows in the scratchpad (sway/tree/root.c).
local SCRATCH = "__i3_scratch"

local function box_of(value)
	--: is(value, Optional(Json))
	local f = values.fields(value)
	return { x = values.number(f.x), y = values.number(f.y), w = values.number(f.width), h = values.number(f.height) }
end
--: is_function(box_of, { Optional(Json) }, { placed.Box })

function M.new(o)
	--: is(o, Options)
	local complained = {} --: is(complained, Set(String))
	local function complain(what)
		--: is(what, String)
		if complained[what] then return end
		complained[what] = true
		o.log("sway: " .. what)
	end
	--: is_function(complain, { String }, {})

	local function read(kind, text, told)
		--: is(kind, Number); is(text, String); is(told, Function({ Optional(Json) }, {}))
		o.ask(kind, text, function(answer)
			--: is(answer, Optional(String))
			told(answer and json.is_utf8(answer) and json.read(answer) or nil)
		end)
	end
	--: is_function(read, { Number, String, Function({ Optional(Json) }, {}) }, {})

	-- From the last look. focus: the id of the focused container. in_use: its workspace. shown: the visible workspace of each output.
	local focus, in_use, shown = nil, nil, {} --: is(focus, Optional(Number)); is(in_use, Optional(String)); is(shown, Map(String, String))

	-- Adds each window of a node and its descendants, from back to front; fullscreen ones go to `full` instead. output: nil: it's in the scratchpad
	local function gather(value, output, workspace, into, full)
		--: is(value, Json); is(output, Optional(String)); is(workspace, String); is(into, List(Shown)); is(full, List(Shown))
		local f = values.fields(value)
		if f.focused == true then focus, in_use = values.number(f.id), workspace end
		local kind = values.text(f.type)
		-- Only views have a pid.
		if type(f.pid) == "number" and (kind == "con" or kind == "floating_con") then
			-- Its rect includes the border.
			local outer, inner, is_full, given = box_of(f.rect), box_of(f.window_rect), f.fullscreen_mode ~= 0, f.tag
			local new = { id = ("%d"):format(values.number(f.id)), title = type(f.name) == "string" and f.name or "", tag = type(given) == "string" and given or nil, is_own = f.pid == o.pid, is_visible = f.visible == true,
				x = outer.x + inner.x, y = outer.y + inner.y, w = inner.w, h = inner.h, at = output, workspace = workspace, floats = kind == "floating_con", is_sticky = f.sticky == true, is_full = is_full } --: is(new, Shown)
			local to = is_full and full or into
			to[#to + 1] = new
		end
		for _, below in ipairs({ f.nodes, f.floating_nodes }) do for _, one in ipairs(values.items(below)) do gather(one, output, workspace, into, full) end end
	end
	--: is_function(gather, { Json, Optional(String), String, List(Shown), List(Shown) }, {})

	local function seen_in(tree)
		--: is(tree, Json)
		focus, in_use, shown = nil, nil, {}
		local on = {} --: is(on, Map(String, String))
		-- The scratchpad counts as visible, because the user has put the window there deliberately and knows where it is.
		local now = { screens = {}, on = on, visible = { [SCRATCH] = true }, windows = {} } --: is(now, Seen)
		for _, each in ipairs(values.items(values.fields(tree).nodes)) do
			local f = values.fields(each)
			local name, box, current = values.text(f.name), box_of(f.rect), type(f.current_workspace) == "string" and f.current_workspace or ""
			-- "__i3" contains the scratchpad and isn't a screen.
			local is_screen, work, was = f.active == true, box, in_use
			for _, one in ipairs(values.items(f.nodes)) do
				local inside, full = values.fields(one), {} --: is(full, List(Shown))
				local workspace = values.text(inside.name)
				if is_screen then
					on[workspace] = name
					if workspace == current then now.visible[workspace], shown[name], work = true, workspace, box_of(inside.rect) end
				end
				gather(one, is_screen and name or nil, workspace, now.windows, full)
				for _, own in ipairs(full) do now.windows[#now.windows + 1] = own end
			end
			if is_screen then
				local about = values.text(f.make) .. " " .. values.text(f.model) .. " " .. values.text(f.serial)
				now.screens[#now.screens + 1] = { name = name, about = about:find("^Unknown") and "" or about, x = box.x, y = box.y, w = box.w, h = box.h, work = work, is_active = in_use ~= was }
			end
		end
		return now
	end
	--: is_function(seen_in, { Json }, { Seen })

	local function look(told)
		--: is(told, Function({ Optional(Seen) }, {}))
		read(TREE, "", function(tree)
			--: is(tree, Optional(Json))
			local seen = tree ~= nil and attempt(function() return seen_in(tree) end) or nil
			if not seen then complain("its windows can't be read") end
			told(seen)
		end)
	end
	--: is_function(look, { Function({ Optional(Seen) }, {}) }, {})

	local function put(own, to, done)
		--: is(own, Shown); is(to, placing.To); is(done, Function({}, {}))
		-- after: commands that don't apply to this window.
		local own_words, after, workspace, box, screen = {}, {}, to.workspace, to.box, to.on --: is(own_words, List(String)); is(after, List(String))
		local function add(text)
			--: is(text, String)
			own_words[#own_words + 1] = text
		end
		--: is_function(add, { String }, {})
		if to.floats ~= nil and to.floats ~= own.floats then add("floating " .. (to.floats and "enable" or "disable")) end
		-- Before the workspace, because moving a floating window also moves it to the workspace that is visible at the new position.
		if box then add(("resize set width %d px height %d px, move absolute position %d px %d px"):format(box.w, box.h, box.x, box.y)) end
		if workspace == SCRATCH then add("move scratchpad")
		elseif workspace and not workspace:find('["\\%c]') then
			add('move --no-auto-back-and-forth container to workspace "' .. workspace .. '"')
			-- Only this window is on a new workspace, which sway created on the output in use. Moving it to another output makes it visible and focuses it, so that is reverted afterwards.
			if to.is_new and screen and not screen.is_active then
				add('move workspace to output "' .. screen.name .. '"')
				-- sway deletes an empty workspace once it isn't visible. This command creates it again on the focused output, which is the same one.
				for _, name in ipairs({ shown[screen.name] or false, in_use or false }) do
					if name and not name:find('["\\%c]') then after[#after + 1] = 'workspace --no-auto-back-and-forth "' .. name .. '"' end
				end
				local focused = focus and ("%d"):format(focus) or own.id
				if focused ~= own.id then after[#after + 1] = "[con_id=" .. focused .. "] focus" end
			end
		end
		if to.is_sticky and not own.is_sticky then add("sticky enable") end
		if #own_words == 0 then return done() end
		read(RUN, "[con_id=" .. own.id .. "] " .. table.concat(own_words, ", ") .. (#after > 0 and "; " .. table.concat(after, "; ") or ""), function(answers)
			--: is(answers, Optional(Json))
			local is_done = answers ~= nil and attempt(function()
				for _, one in ipairs(values.items(answers)) do
					local f = values.fields(one)
					if f.success ~= true then return tostring(f.error or "it failed") end
				end
				return ""
			end) or "no answer"
			if is_done ~= "" then complain("a window can't be moved: " .. is_done) end
			done()
		end)
	end
	--: is_function(put, { Shown, placing.To, Function({}, {}) }, {})

	return { name = "sway", keeps_press = true, popups_above = true, look = look, put = put, focus = function(id)
		read(RUN, "[con_id=" .. id .. "] focus", function() end)
	end }
end
--: is_function(M.new, { Options }, { placing.Desktop })

return M
