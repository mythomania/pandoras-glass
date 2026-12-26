-- The window with the indexed folders: how far each is, how much space it takes, and whether folders are indexed by themselves.
--
--   indexed_window.open(options, pending) -> nil, or why there's no window. pending: a folder that is to be indexed, which somebody has to agree to first; nil: none
--     folders: everything.indexed_folders'. shown(path): as people read it. bytes(count): as people read it. open_settings(): the file with the settings
local bindings = require("ui.bindings")
local edged = require("ui.edged")
local elements = require("ui.elements")
local indexed_folders = require("everything.indexed_folders")
local keeping = require("ui.kept")
local seens = require("everything.seen")
local shown = require("ui.shown")
local things = require("ui.things")
local ui_windows = require("ui.window")

local M = {}

--: Options = { folders = indexed_folders.IndexedFolders, shown = Function({ String }, { String }), bytes = Function({ Number }, { String }), open_settings = Function({}, {}), seen = Function({}, { seens.Seen }), bindings = bindings.Bound, windows = ui_windows.Windows, person = elements.Person, log = Function({ String }, {}) }

local WIDE, HIGH = 560, 480

function M.open(o, pending)
	--: is(o, Options); is(pending, Optional(String))
	local folders, kept, trouble, opened, is_over = o.folders, keeping.new(nil), nil, nil, false
	--: is(trouble, Optional(String)); is(opened, Optional(ui_windows.Opened)); is(is_over, Boolean)
	local noted = folders.changes
	local function page()
		noted:read("folders")
		local look = o.seen().sharing
		local children = { { kind = "heading", key = "title", look = look.heading, text = "Indexed folders" },
			{ kind = "text", key = "about", look = look.about, text = "Searching an indexed folder doesn't read all its files again. The index is a copy of their texts that only you can read." } } --: is(children, List(things.Thing))
		local function button(key, text, press)
			--: is(key, String); is(text, String); is(press, Function({}, {}))
			return { kind = "button", key = key, look = look.button, text = text, press = press }
		end
		--: is_function(button, { String, String, Function({}, {}) }, { things.Thing })
		local asked = pending
		local offer = asked and folders.offer(asked)
		if asked and offer then
			children[#children + 1] = { kind = "group", key = "pending", look = look.device, children = {
				{ kind = "text", key = "name", text = "Index “" .. o.shown(asked) .. "”?" },
				{ kind = "text", key = "why", look = look.about, text = offer.why or "" },
				{ kind = "group", key = "actions", look = look.actions, children = { button("add", "Index", function()
					pending, trouble = nil, folders.add(asked, true)
					noted:wrote("folders")
				end), button("cancel", "Cancel", function()
					pending = nil
					noted:wrote("folders")
				end) } },
			} }
		end
		local problem = trouble or folders.problem()
		if problem then children[#children + 1] = { kind = "text", key = "problem", text = problem, live = "alert" } end
		local all = folders.list()
		for _, one in ipairs(all) do
			local path = one.path
			local own = { { kind = "text", key = "name", text = o.shown(path) }, { kind = "text", key = "state", look = look.about, text = one.said .. (one.bytes > 0 and " · " .. o.bytes(one.bytes) or ""), live = "status" } } --: is(own, List(things.Thing))
			if one.private > 0 then
				own[#own + 1] = { kind = "text", key = "private", look = look.about, text = one.private == 1 and "1 file that may contain a password or key isn't in the index. It's read for each search." or one.private .. " files that may contain passwords or keys aren't in the index. They're read for each search." }
			end
			if #one.replaced > 0 then
				local names = {} --: is(names, List(String))
				for i, inner in ipairs(one.replaced) do names[i] = "“" .. inner:sub(path == "/" and 2 or #path + 2) .. "”" end
				own[#own + 1] = { kind = "text", key = "replaced", look = look.about, text = "Includes " .. table.concat(names, ", ") .. ", which " .. (#names == 1 and "was" or "were") .. " indexed separately before. “Remove” also removes " .. (#names == 1 and "it" or "them") .. " from the index." }
			end
			local actions = {} --: is(actions, List(things.Thing))
			-- With the same key, so that the focus stays on it.
			if one.is_paused then actions[1] = button("pause", "Resume", function() folders.pause(path, false) end)
			elseif not one.is_done then actions[1] = button("pause", "Pause", function() folders.pause(path, true) end) end
			actions[#actions + 1] = button("remove", "Remove", function() folders.remove(path) end)
			own[#own + 1] = { kind = "group", key = "actions", look = look.actions, children = actions }
			children[#children + 1] = { kind = "group", key = "folder " .. path, look = look.device, children = own }
		end
		if #all == 0 and not offer then children[#children + 1] = { kind = "text", key = "none", text = "No folders are indexed. To add one, open it and choose “Index this folder” in its menu." } end
		children[#children + 1] = { kind = "check", key = "automatic", text = "Index a folder after the first search in its files", checked = folders.is_automatic() and "true" or "false", set = folders.set_automatic }
		children[#children + 1] = { kind = "group", key = "more", look = look.actions, children = { button("settings", "Settings file", o.open_settings) } }
		return { title = "Indexed folders", look = look, top = {}, main = { kind = "group", key = "all", look = look.everything, children = children } }
	end
	--: is_function(page, {}, { things.Page })
	local function finish()
		if opened and not is_over then opened.close() end
		is_over = true
	end
	--: is_function(finish, {}, {})
	local window, why = o.windows:open({ title = "Indexed folders", person = o.person, kept = kept, bare = true, floats = true, size = function() return WIDE, HIGH end, min_w = 320, min_h = 240,
		edge = edged(function()
			local seen = o.seen()
			return seen.line, seen.round.window
		end), frame = function(root) return root end, paused = function() end, log = o.log, root = shown.new({ person = o.person, kept = kept, page = page }),
		with = function()
			return { event = function(e)
				if e.type ~= "key" then return false end
				local pressed = bindings.of_key({ key = e.key, text = e.text, shift = e.shift, ctrl = e.ctrl, alt = e.alt, super = e.super, again = e["repeat"] or false, time = e.time })
				return pressed ~= nil and bindings.run(o.bindings, { ["palette close"] = bindings.does(finish) }, "palette", pressed, true, { x = nil, y = nil, is_held = false, on = nil })
			end, after = function() end, show = function() end, is_drawn = function() return true end, next_ms = function() return nil end, close = function() end, field = function() return nil, 0, 0, nil end }
		end, closed = function() is_over = true end })
	if not window then return why or "there is no window" end
	opened = window
	return nil
end
--: is_function(M.open, { Options, Optional(String) }, { Optional(String) })

return M
