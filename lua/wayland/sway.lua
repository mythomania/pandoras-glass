-- Where sway has the windows of this program, over its IPC socket (sway-ipc(7)). Wayland itself doesn't say it.
--
--   sway.new({ ask, pid, log }) -> placing.Desktop. ask(type, text, told): sends a message of that type to $SWAYSOCK; told(answer) comes once, nil: there was none. pid: of this program
--
-- Only windows, workspaces and outputs are asked for, and only windows of this program are told anything.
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

local RUN, WORKSPACES, OUTPUTS, TREE = 0, 1, 3, 4
-- The workspace of what is in the scratchpad (sway/tree/root.c).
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

	-- As of the last look. focus: the id of what has it, in_use: the workspace of that. shown: the workspace that is visible on each output.
	local focus, in_use, shown = nil, nil, {} --: is(focus, Optional(Number)); is(in_use, Optional(String)); is(shown, Map(String, String))

	-- Hands over each window of this program below a node.
	local function gather(value, output, workspace, into)
		--: is(value, Json); is(output, String); is(workspace, Optional(String)); is(into, List(Shown))
		local f = values.fields(value)
		if f.focused == true then focus = values.number(f.id) end
		local kind = values.text(f.type)
		if kind == "output" then output = values.text(f.name) elseif kind == "workspace" then workspace = values.text(f.name) end
		if f.pid == o.pid and (kind == "con" or kind == "floating_con") then
			-- Its rect has the border around it.
			local outer, inner = box_of(f.rect), box_of(f.window_rect)
			local new = { id = ("%d"):format(values.number(f.id)), title = type(f.name) == "string" and f.name or "", x = outer.x + inner.x, y = outer.y + inner.y, w = inner.w, h = inner.h, at = workspace ~= SCRATCH and output or nil, workspace = workspace,
				floats = kind == "floating_con", is_sticky = f.sticky == true, is_full = f.fullscreen_mode ~= 0 } --: is(new, Shown)
			into[#into + 1] = new
		end
		for _, below in ipairs({ f.nodes, f.floating_nodes }) do for _, one in ipairs(values.items(below)) do gather(one, output, workspace, into) end end
	end
	--: is_function(gather, { Json, String, Optional(String), List(Shown) }, {})

	local function look(told)
		--: is(told, Function({ Optional(Seen) }, {}))
		read(OUTPUTS, "", function(outputs) read(WORKSPACES, "", function(workspaces) read(TREE, "", function(tree)
			--: is(outputs, Optional(Json)); is(workspaces, Optional(Json)); is(tree, Optional(Json))
			local seen = outputs ~= nil and workspaces ~= nil and tree ~= nil and attempt(function()
				focus, in_use, shown = nil, nil, {}
				local on, now = {}, { screens = {}, on = {}, visible = {}, windows = {} } --: is(on, Map(String, String)); is(now, Seen)
				local work = {} --: is(work, Map(String, placed.Box))
				for _, each in ipairs(values.items(workspaces)) do
					local f = values.fields(each)
					local name, output = values.text(f.name), values.text(f.output)
					on[name] = output
					if f.visible == true then shown[output] = name end
					if f.focused == true then in_use = name end
					if f.visible == true then now.visible[name], work[output] = true, box_of(f.rect) end
				end
				-- Whoever puts something into the scratchpad knows where it is.
				now.on, now.visible[SCRATCH] = on, true
				for _, each in ipairs(values.items(outputs)) do
					local f = values.fields(each)
					if f.active == true then
						local name, box = values.text(f.name), box_of(f.rect)
						local about = values.text(f.make) .. " " .. values.text(f.model) .. " " .. values.text(f.serial)
						now.screens[#now.screens + 1] = { name = name, about = about:find("^Unknown") and "" or about, x = box.x, y = box.y, w = box.w, h = box.h, work = work[name] or box, is_active = f.focused == true }
					end
				end
				gather(tree, "", nil, now.windows)
				return now
			end) or nil
			if not seen then complain("its windows can't be read") end
			told(seen)
		end) end) end)
	end
	--: is_function(look, { Function({ Optional(Seen) }, {}) }, {})

	local function put(own, to, done)
		--: is(own, Shown); is(to, placing.To); is(done, Function({}, {}))
		-- after: what isn't about this window.
		local own_words, after, workspace, box, screen = {}, {}, to.workspace, to.box, to.on --: is(own_words, List(String)); is(after, List(String))
		local function add(text)
			--: is(text, String)
			own_words[#own_words + 1] = text
		end
		--: is_function(add, { String }, {})
		if to.floats ~= nil and to.floats ~= own.floats then add("floating " .. (to.floats and "enable" or "disable")) end
		-- Before the workspace: a floating window that is moved goes to the workspace that is visible there.
		if box then add(("resize set width %d px height %d px, move absolute position %d px %d px"):format(box.w, box.h, box.x, box.y)) end
		if workspace == SCRATCH then add("move scratchpad")
		elseif workspace and not workspace:find('["\\%c]') then
			add('move --no-auto-back-and-forth container to workspace "' .. workspace .. '"')
			-- Nothing but this window is on a new one, and sway made it on the output in use. Moving that makes it visible and gives it the focus, which is taken back.
			if to.is_new and screen and not screen.is_active then
				add('move workspace to output "' .. screen.name .. '"')
				-- One that is empty goes when it isn't visible any more. It's made again where the focus is, so on the same output.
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

	return { name = "sway", look = look, put = put, focus = function(id)
		read(RUN, "[con_id=" .. id .. "] focus", function() end)
	end }
end
--: is_function(M.new, { Options }, { placing.Desktop })

return M
