-- Reads and sets the positions of the program's windows in sway, over its IPC socket (sway-ipc(7)), because Wayland doesn't provide them.
--
--   sway.new({ ask, pid, log }) -> placing.Desktop. ask(type, text, told): sends a message of that type to $SWAYSOCK. told(answer) is called once, with nil if there was none. pid: of this program
--
-- It only requests the tree, which has the outputs, workspaces and windows of all programs, and only sends commands for this program's windows.
--
-- Its set_hidden moves the program's windows into sway's scratchpad and back. While they're there, look() tells them as they were, so their place is the one they come back to.
-- A floating window comes back as it was. A tiled one comes back to its workspace beside the container it stood beside, with its share of a horizontal or vertical split; a
-- container that held nothing but this program's windows is gone meanwhile and is made again with its layout. Windows that the person put into the scratchpad themselves stay there.
local display_lists = require("draw.display_list")
local json = require("web.json")
local placed = require("window.saved_position")
local placing = require("wayland.window_positions")
local values = require("web.json_validation")

local M = {}

--: local Json = json.Json
--: local Screen = placed.MonitorGeometry
--: local Shown = placing.DesktopWindowState
--: local Seen = placing.DesktopState
--: SwayRequestFunction = Function({ Number, String, Function({ Optional(String) }, {}) }, {})
--: Options = { ask = SwayRequestFunction, pid = Number, log = Function({ String }, {}) }
-- How a tiled container stands in its parent. outer: with sway's border, which is what sway's commands size and move. before, after: the ids of the containers beside it; nil: none.
-- layout: its parent's (sway-ipc(7)).
--: Above = {
--:   id = String,
--:   outer = display_lists.LogicalRect,
--:   before = Optional(String),
--:   after = Optional(String),
--:   layout = String,
--: }
-- How a window stands in the tree: as Above; a floating one has no neighbors and the layout "". up: the containers it's in below its workspace, the nearest first.
-- was_kept: it was shown from the scratchpad, and stays one of the scratchpad's windows.
--: Beside = {
--:   outer = display_lists.LogicalRect,
--:   before = Optional(String),
--:   after = Optional(String),
--:   layout = String,
--:   up = List(Above),
--:   was_kept = Boolean,
--: }
-- A window that set_hidden moved into the scratchpad, as it was.
--: Away = {
--:   shown = Shown,
--:   beside = Beside,
--: }
-- by: the windows by id, without those in the scratchpad. there: the ids of all containers outside the scratchpad. recent: the ids of the windows, the one used last first.
--: Layout = {
--:   by = Map(String, Beside),
--:   there = Set(String),
--:   recent = List(String),
--: }

local RUN, TREE = 0, 4
-- The workspace of windows in the scratchpad (sway/tree/root.c).
local SCRATCH = "__i3_scratch"
-- Stands on a container for the length of one message: "move container to mark" is sway's only command that puts a container beside another.
local MARK = "pdog_back"
-- The commands that put a container into a new one of that layout.
local SPLITS = { splith = "splith", splitv = "splitv", tabbed = "splith, layout tabbed", stacked = "splith, layout stacking" } --: is(SPLITS, Map(String, String))

local function id_of(value)
	--: is(value, Optional(Json))
	--: returns(String)
	return ("%d"):format(values.expect_number(values.expect_fields(value).id))
end

local function box_of(value)
	--: is(value, Optional(Json))
	--: returns(display_lists.LogicalRect)
	local f = values.expect_fields(value)
	return { x = values.expect_number(f.x), y = values.expect_number(f.y), width = values.expect_number(f.width), height = values.expect_number(f.height) }
end

function M.new(o)
	--: is(o, Options)
	--: returns(placing.DesktopAdapter)
	local complained = {} --: is(complained, Set(String))
	local function complain(what)
		--: is(what, String)
		--: returns()
		if complained[what] then return end
		complained[what] = true
		o.log("sway: " .. what)
	end

	local function read(kind, text, told)
		--: is(kind, Number); is(text, String); is(told, Function({ Optional(Json) }, {}))
		--: returns()
		o.ask(kind, text, function(answer)
			--: is(answer, Optional(String))
			told(answer and json.is_utf8(answer) and json.parse(answer) or nil)
		end)
	end

	-- From the last look. focus: the id of the focused container. in_use: its workspace. shown: the visible workspace of each output.
	local focus, in_use, shown = nil, nil, {} --: is(focus, Optional(Number)); is(in_use, Optional(String)); is(shown, Map(String, String))
	-- The windows that set_hidden moved into the scratchpad, in the order in which they come back: tiled ones as the tree has them, then floating ones from back to front.
	-- last: the id of the one used last.
	local away, last = nil, nil --: is(away, Optional(List(Away))); is(last, Optional(String))

	-- Adds each window of a node and its descendants, from back to front; fullscreen ones go to `full` instead. output: nil: it's in the scratchpad
	local function gather(value, output, workspace, into, full)
		--: is(value, Json); is(output, Optional(String)); is(workspace, String); is(into, List(Shown)); is(full, List(Shown))
		--: returns()
		local f = values.expect_fields(value)
		if f.focused == true then focus, in_use = values.expect_number(f.id), workspace end
		local kind = values.expect_text(f.type)
		-- Only views have a pid.
		if type(f.pid) == "number" and (kind == "con" or kind == "floating_con") then
			-- Its rect includes the border.
			local outer, inner, is_full, given = box_of(f.rect), box_of(f.window_rect), f.fullscreen_mode ~= 0, f.tag
			local new = { id = ("%d"):format(values.expect_number(f.id)), title = type(f.name) == "string" and f.name or "", tag = type(given) == "string" and given or nil, is_own = f.pid == o.pid, is_visible = f.visible == true,
				x = outer.x + inner.x, y = outer.y + inner.y, width = inner.width, height = inner.height, screen_name = output, workspace = workspace, is_floating = kind == "floating_con", is_sticky = f.sticky == true, is_maximized_or_fullscreen = is_full } --: is(new, Shown)
			local to = is_full and full or into
			to[#to + 1] = new
		end
		for _, below in ipairs({ f.nodes, f.floating_nodes }) do for _, one in ipairs(values.expect_items(below)) do gather(one, output, workspace, into, full) end end
	end

	local function seen_in(tree)
		--: is(tree, Json)
		--: returns(Seen)
		focus, in_use, shown = nil, nil, {}
		local on = {} --: is(on, Map(String, String))
		-- The scratchpad counts as visible, because the user has put the window there deliberately and knows where it is.
		local now = { screens = {}, screen_name_by_workspace = nil, visible_workspaces = { [SCRATCH] = true }, windows = {} } --: is(now, Seen)
		for _, each in ipairs(values.expect_items(values.expect_fields(tree).nodes)) do
			local f = values.expect_fields(each)
			local name, box, current = values.expect_text(f.name), box_of(f.rect), type(f.current_workspace) == "string" and f.current_workspace or ""
			-- "__i3" contains the scratchpad and isn't a screen.
			local is_screen, work, was = f.active == true, box, in_use
			for _, one in ipairs(values.expect_items(f.nodes)) do
				local inside, full = values.expect_fields(one), {} --: is(full, List(Shown))
				local workspace = values.expect_text(inside.name)
				if is_screen then
					on[workspace] = name
					if workspace == current then now.visible_workspaces[workspace], shown[name], work = true, workspace, box_of(inside.rect) end
				end
				gather(one, is_screen and name or nil, workspace, now.windows, full)
				for _, own in ipairs(full) do now.windows[#now.windows + 1] = own end
			end
			if is_screen then
				local about = values.expect_text(f.make) .. " " .. values.expect_text(f.model) .. " " .. values.expect_text(f.serial)
				now.screens[#now.screens + 1] = { name = name, monitor_description = about:find("^Unknown") and "" or about, x = box.x, y = box.y, width = box.width, height = box.height, work_area = work, is_active = in_use ~= was }
			end
		end
		now.screen_name_by_workspace = on
		-- Put away by set_hidden: its place is the one it comes back to.
		for _, kept in ipairs(away or {}) do
			local was = kept.shown
			for i, one in ipairs(now.windows) do
				if one.id == was.id and one.workspace == SCRATCH then
					now.windows[i] = { id = was.id, title = one.title, tag = one.tag, is_own = true, is_visible = false, x = was.x, y = was.y, width = was.width, height = was.height, screen_name = was.screen_name, workspace = was.workspace, is_floating = was.is_floating,
						is_sticky = was.is_sticky, is_maximized_or_fullscreen = was.is_maximized_or_fullscreen }
				end
			end
		end
		return now
	end

	local function look(told)
		--: is(told, Function({ Optional(Seen) }, {}))
		--: returns()
		read(TREE, "", function(tree)
			--: is(tree, Optional(Json))
			local worked, seen = pcall(function() return tree ~= nil and seen_in(tree) or nil end)
			seen = worked and seen or nil
			if not seen then complain("its windows can't be read") end
			told(seen)
		end)
	end

	local function put(own, to, done)
		--: is(own, Shown); is(to, placing.WindowChange); is(done, Function({}, {}))
		--: returns()
		-- after: commands that don't apply to this window.
		local own_words, after, workspace, box, screen = {}, {}, to.workspace, to.box, to.screen --: is(own_words, List(String)); is(after, List(String))
		local function add(text)
			--: is(text, String)
			--: returns()
			own_words[#own_words + 1] = text
		end
		if to.is_floating ~= nil and to.is_floating ~= own.is_floating then add("floating " .. (to.is_floating and "enable" or "disable")) end
		-- Before the workspace, because moving a floating window also moves it to the workspace that is visible at the new position.
		if box then add(("resize set width %d px height %d px, move absolute position %d px %d px"):format(box.width, box.height, box.x, box.y)) end
		if workspace == SCRATCH then add("move scratchpad")
		elseif workspace and not workspace:find('["\\%c]') then
			add('move --no-auto-back-and-forth container to workspace "' .. workspace .. '"')
			-- Only this window is on a new workspace, which sway created on the output in use. Moving it to another output makes it visible and focuses it, so that is reverted afterwards.
			if to.is_new_workspace and screen and not screen.is_active then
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
			if answers == nil then
				complain("a window can't be moved: no answer")
				return done()
			end
			local worked, why = pcall(function()
				for _, one in ipairs(values.expect_items(answers)) do
					local f = values.expect_fields(one)
					if f.success ~= true then return tostring(f.error or "it failed") end
				end
				return ""
			end)
			if not worked then why = "no answer" end
			if why ~= "" then complain("a window can't be moved: " .. why) end
			done()
		end)
	end

	-- What the tree says beyond seen_in, for putting windows away and back.
	local function layout_in(tree)
		--: is(tree, Json)
		--: returns(Layout)
		local out = { by = {}, there = {}, recent = {} } --: is(out, Layout)
		-- up: the containers that what is below `value` is in, the nearest first.
		local function note(value, is_kept, up)
			--: is(value, Json); is(is_kept, Boolean); is(up, List(Above))
			--: returns()
			local f = values.expect_fields(value)
			local tiled = values.expect_items(f.nodes)
			if is_kept then out.there[id_of(value)] = true end
			local below, ups = {}, {} --: is(below, Map(String, Json)); is(ups, Map(String, List(Above)))
			for i, one in ipairs(tiled) do
				local id, about = id_of(one), values.expect_fields(one)
				local before, after = tiled[i - 1], tiled[i + 1]
				-- "resize set" counts the title bar of a tiled container, and `rect` is without it.
				local outer, title = box_of(about.rect), box_of(about.deco_rect)
				outer.height = outer.height + title.height
				local own = { id = id, outer = outer, before = before and id_of(before) or nil, after = after and id_of(after) or nil, layout = values.expect_text(f.layout) } --: is(own, Above)
				below[id] = one
				if type(about.pid) == "number" then
					if is_kept then out.by[id] = { outer = own.outer, before = own.before, after = own.after, layout = own.layout, up = up, was_kept = false } end
				elseif about.type == "con" then
					local around = { own } --: is(around, List(Above))
					for _, each in ipairs(up) do around[#around + 1] = each end
					ups[id] = around
				end
			end
			for _, one in ipairs(values.expect_items(f.floating_nodes)) do
				local id, about = id_of(one), values.expect_fields(one)
				below[id] = one
				if is_kept and type(about.pid) == "number" then
					out.by[id] = { outer = box_of(about.rect), before = nil, after = nil, layout = "", up = {}, was_kept = type(about.scratchpad_state) == "string" and about.scratchpad_state ~= "none" }
				end
			end
			-- `focus` has the ids of what is below, the one used last first.
			for _, used in ipairs(values.expect_items(f.focus)) do
				local id = ("%d"):format(values.expect_number(used))
				local one = below[id]
				if one then
					local about = values.expect_fields(one)
					if type(about.pid) == "number" then out.recent[#out.recent + 1] = id end
					note(one, is_kept and about.name ~= SCRATCH, ups[id] or {})
				end
			end
		end
		note(tree, true, {})
		return out
	end

	-- A name as a command takes it; nil: it can't be written in one.
	local function quoted(name)
		--: is(name, Optional(String))
		--: returns(Optional(String))
		return name and not name:find('["\\%c]') and '"' .. name .. '"' or nil
	end

	-- Adds the commands after which each output shows the workspace that it showed at the last look, and the same output is in use. A window that leaves for the scratchpad, comes
	-- out of it onto another workspace or goes fullscreen takes its output to another workspace; in the same message, nothing of that is seen. sway drops an empty workspace that
	-- isn't shown, and "workspace" makes it anew on the output in use.
	local function show_as_before(words, seen)
		--: is(words, List(String)); is(seen, Seen)
		--: returns()
		local active = nil --: is(active, Optional(String))
		for _, s in ipairs(seen.screens) do
			local output, before = quoted(s.name), quoted(shown[s.name])
			if output and before then words[#words + 1] = "focus output " .. output .. "; workspace --no-auto-back-and-forth " .. before end
			if s.is_active then active = quoted(s.name) end
		end
		if active then words[#words + 1] = "focus output " .. active end
	end

	-- The commands that bring `list` back, for a tree as `seen` and `layout` have it.
	local function back(list, seen, layout)
		--: is(list, List(Away)); is(seen, Seen); is(layout, Layout)
		--: returns(String)
		local words, sizes, is_made, is_back = {}, {}, {}, {} --: is(words, List(String)); is(sizes, List(String)); is(is_made, Set(String)); is(is_back, Set(String))
		-- The containers that are gone and made again, or have their size again.
		local is_again, is_sized = {}, {} --: is(is_again, Set(String)); is(is_sized, Set(String))
		local function is_there(id)
			--: is(id, Optional(String))
			--: returns(Boolean)
			return id ~= nil and (is_back[id] or layout.there[id]) == true
		end
		-- A container goes into the marked one if that holds others, and behind it if it's a window; swapping the two puts it in front.
		local function beside_of(own, id, is_before)
			--: is(own, String); is(id, String); is(is_before, Boolean)
			--: returns()
			words[#words + 1] = ("[con_id=%s] mark --add %s; %smove container to mark %s%s; [con_id=%s] unmark %s"):format(id, MARK, own, MARK, is_before and ", swap container with con_id " .. id or "", id, MARK)
		end
		local function size(own, layout_of, box)
			--: is(own, String); is(layout_of, String); is(box, display_lists.LogicalRect)
			--: returns()
			if layout_of == "splith" then sizes[#sizes + 1] = ("%sresize set width %d px"):format(own, box.width) elseif layout_of == "splitv" then sizes[#sizes + 1] = ("%sresize set height %d px"):format(own, box.height) end
		end
		local active = nil --: is(active, Optional(String))
		for _, s in ipairs(seen.screens) do if s.is_active then active = s.name end end
		local on = seen.screen_name_by_workspace or {}
		for _, one in ipairs(list) do
			local was, beside = one.shown, one.beside
			local outer = beside.outer
			local own = "[con_id=" .. was.id .. "] "
			local workspace, screen = was.workspace, was.screen_name
			-- "current": a workspace whose name can't be written in a command.
			local to = "move --no-auto-back-and-forth container to workspace " .. (quoted(workspace) or "current")
			local each = { to } --: is(each, List(String))
			local output = quoted(screen)
			-- sway dropped the workspace when it was empty and not shown, and makes it anew on the output in use.
			if workspace and screen and output and quoted(workspace) and not on[workspace] and not is_made[workspace] and screen ~= active then
				is_made[workspace] = true
				for _, s in ipairs(seen.screens) do if s.name == screen then each[#each + 1] = "move workspace to output " .. output end end
			end
			if not was.is_floating then
				each[#each + 1] = "floating disable"
				words[#words + 1] = own .. table.concat(each, ", ")
				local before, next_one, parent = beside.before, beside.after, beside.up[1]
				if before and is_there(before) then
					local split = parent and SPLITS[beside.layout]
					-- The container of the two is gone, as nothing was left in it: the one that is back gets a new one.
					if parent and split and is_back[before] and not layout.there[parent.id] and not is_again[parent.id] then
						is_again[parent.id] = true
						words[#words + 1] = "[con_id=" .. before .. "] " .. split
					end
					beside_of(own, before, false)
				elseif next_one and is_there(next_one) then beside_of(own, next_one, true) else
					-- Nothing it stood beside is there: into the nearest container that still is, or beside what the nearest one that is gone stood beside.
					for _, above in ipairs(beside.up) do
						local around_before, around_after = above.before, above.after
						if layout.there[above.id] then
							beside_of(own, above.id, false)
							break
						elseif around_before and is_there(around_before) then
							beside_of(own, around_before, false)
							break
						elseif around_after and is_there(around_after) then
							beside_of(own, around_after, true)
							break
						end
					end
				end
				-- The share of the split it stood in, for each container that is made again and for itself. In a tabbed or stacked container the same command would resize that container.
				for _, above in ipairs(beside.up) do
					if not layout.there[above.id] and not is_sized[above.id] then
						is_sized[above.id] = true
						size(own, above.layout, above.outer)
					end
				end
				if not was.is_maximized_or_fullscreen then size(own, beside.layout, outer) end
			else
				-- Only tiling a window takes it out of the scratchpad, where a "scratchpad show" of the person would hide it again.
				if not beside.was_kept then each[#each + 1] = "floating disable, floating enable" end
				-- Moving it also moves it to the workspace that is shown at the new position, so the workspace is said again.
				if not was.is_maximized_or_fullscreen then each[#each + 1] = ("resize set width %d px height %d px, move absolute position %d px %d px, %s"):format(outer.width, outer.height, outer.x, outer.y, to) end
				if was.is_sticky then each[#each + 1] = "sticky enable" end
				words[#words + 1] = own .. table.concat(each, ", ")
			end
			if was.is_maximized_or_fullscreen then words[#words + 1] = own .. "fullscreen enable" end
			is_back[was.id] = true
		end
		for _, one in ipairs(sizes) do words[#words + 1] = one end
		show_as_before(words, seen)
		-- The one that was used last has the keyboard again, unless sway would switch workspaces for that; else the window that had it.
		local used, is_focused = last, false
		for _, one in ipairs(list) do
			local workspace = one.shown.workspace
			if one.shown.id == used and workspace and seen.visible_workspaces[workspace] then
				words[#words + 1] = "[con_id=" .. one.shown.id .. "] focus"
				is_focused = true
			end
		end
		local had = focus and ("%d"):format(focus)
		if not is_focused and had and layout.by[had] then words[#words + 1] = "[con_id=" .. had .. "] focus" end
		return table.concat(words, "; ")
	end

	-- failed(answers) -> why a command of the message failed; nil: none did.
	local function failed(answers)
		--: is(answers, Optional(Json))
		--: returns(Optional(String))
		if answers == nil then return "no answer" end
		local worked, why = pcall(function()
			for _, one in ipairs(values.expect_items(answers)) do
				local f = values.expect_fields(one)
				if f.success ~= true then return tostring(f.error or "it failed") end
			end
			return ""
		end)
		why = worked and why or "unreadable answer"
		return why ~= "" and why or nil
	end

	local function set_hidden(so, done)
		--: is(so, Boolean); is(done, Function({ Boolean }, {}))
		--: returns()
		local kept = away
		if so == (kept ~= nil) then return done(true) end
		read(TREE, "", function(tree)
			--: is(tree, Optional(Json))
			if tree == nil then
				complain("its windows can't be read")
				return done(false)
			end
			local is_seen, seen = pcall(function() return seen_in(tree) end)
			local is_laid_out, layout = pcall(function() return layout_in(tree) end)
			if not is_seen or not is_laid_out then
				complain("its windows can't be read")
				return done(false)
			end
			if kept then
				-- Without those that were closed meanwhile, or that the person took out of the scratchpad.
				local list = {} --: is(list, List(Away))
				for _, one in ipairs(kept) do
					for _, now in ipairs(seen.windows) do if now.id == one.shown.id and not layout.by[now.id] then list[#list + 1] = one end end
				end
				if #list == 0 then
					away = nil
					return done(true)
				end
				return read(RUN, back(list, seen, layout), function(answers)
					--: is(answers, Optional(Json))
					if answers == nil then return done(false) end
					-- A window is back also when a later command about its size or its neighbor failed.
					local why = failed(answers)
					if why then complain("a window didn't come back as it was: " .. why) end
					away = nil
					done(true)
				end)
			end
			local tiled, floating, words = {}, {}, {} --: is(tiled, List(Away)); is(floating, List(Away)); is(words, List(String))
			for _, one in ipairs(seen.windows) do
				local beside = one.is_own and layout.by[one.id] or nil
				if beside then
					local to = one.is_floating and floating or tiled
					to[#to + 1] = { shown = one, beside = beside }
					words[#words + 1] = "[con_id=" .. one.id .. "] move scratchpad"
				end
			end
			for _, one in ipairs(floating) do tiled[#tiled + 1] = one end
			local used = nil --: is(used, Optional(String))
			for _, id in ipairs(layout.recent) do
				for _, one in ipairs(tiled) do if not used and one.shown.id == id then used = id end end
			end
			if #tiled == 0 then
				away, last = tiled, nil
				return done(true)
			end
			show_as_before(words, seen)
			read(RUN, table.concat(words, "; "), function(answers)
				--: is(answers, Optional(Json))
				local why = failed(answers)
				if why then complain("windows can't be hidden: " .. why) end
				-- Also when only some of them went: those are to come back.
				if answers ~= nil then away, last = tiled, used end
				done(why == nil)
			end)
		end)
	end

	return { name = "sway", has_press_relative_pointer_positions = true, has_popups_above_pinned_windows = true, has_popups_above_all_windows = true, set_windows_hidden = set_hidden, read_state = look, change_window = put, focus_window = function(id)
		read(RUN, "[con_id=" .. id .. "] focus", function() end)
	end }
end

return M
