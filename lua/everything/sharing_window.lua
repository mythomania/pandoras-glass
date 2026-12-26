-- The window in which something is shared with another device: who can connect, a link to it, and the devices that are connected.
--
--   sharing_window.open(options, path) -> nil, or why there's no window. options:
--     sharing: everything.sharing's. shown(path): as people read it. is_folder(path). has_home(path): whether the user's home folder is that, or in it. open_settings(): the file with the settings, for all that isn't in this window
local bindings = require("ui.bindings")
local connecting = require("web.connecting")
local controls = require("ui.control")
local elements = require("ui.elements")
local edged = require("ui.edged")
local keeping = require("ui.kept")
local memories = require("bind.memory")
local seens = require("everything.seen")
local sharings = require("everything.sharing")
local shown = require("ui.shown")
local things = require("ui.things")
local ui_windows = require("ui.window")

local M = {}

--: Options = { sharing = sharings.Sharing, shown = Function({ String }, { String }), is_folder = Function({ String }, { Boolean }), has_home = Function({ String }, { Boolean }), open_settings = Function({}, {}), memory = memories.Memory, seen = Function({}, { seens.Seen }), bindings = bindings.Bound, windows = ui_windows.Windows, person = elements.Person, log = Function({ String }, {}) }

local WIDE, HIGH = 520, 680
local OTHER = "other"
local VIEW, CHANGE = "view", "change"

--: Names = Map(String, String)
local function source(keys, names)
	--: is(keys, List(String)); is(names, Names)
	return { count = function() return #keys end, key_at = function(i) return keys[i] end, index_of = function(key)
		for i, one in ipairs(keys) do if one == key then return i, true end end
		return nil, false
	end, name = function(key) return names[key] or key end }
end
--: is_function(source, { List(String), Names }, { controls.Source })

local function place_of(settings)
	--: is(settings, sharings.Settings)
	local only = #settings.listen == 1 and settings.listen[1] or nil
	return (only == sharings.HERE or only == sharings.NETWORK) and only or OTHER
end
--: is_function(place_of, { sharings.Settings }, { String })

function M.open(o, path)
	--: is(o, Options); is(path, String)
	local sharing, kept, name = o.sharing, keeping.new(nil), path:match("([^/]+)/*$") or path
	-- What a link was made for, so that it's replaced by another when that changes.
	local base, view, made_for, trouble, opened, is_over, can_change = nil, nil, nil, nil, nil, false, false
	--: is(base, Optional(String)); is(view, Optional(connecting.Connecting)); is(made_for, Optional(String)); is(trouble, Optional(String)); is(opened, Optional(ui_windows.Opened))
	local noted = sharing.changes
	local function change(with)
		--: is(with, Function({ sharings.Settings }, {}))
		local now = sharing.settings()
		local new = { is_on = now.is_on, listen = now.listen, port = now.port, addresses = now.addresses, changes_without_encryption = now.changes_without_encryption, keeps_versions = now.keeps_versions } --: is(new, sharings.Settings)
		with(new)
		trouble = sharing.set(new)
		noted:wrote("sharing")
	end
	--: is_function(change, { Function({ sharings.Settings }, {}) }, {})
	local function view_now(bases)
		--: is(bases, List(String))
		local handing = sharing.handing()
		if not handing then return nil end
		local at = bases[1] or ""
		for _, one in ipairs(bases) do if one == base then at = one end end
		base = at
		local settings, whole = sharing.settings(), name .. (o.is_folder(path) and "” and everything in it" or "”")
		local changes = sharings.may_change(settings, sharings.gives(path, can_change), sharings.is_private(at))
		local own = handing.cookie .. tostring(handing) .. " " .. at .. (can_change and " change" or "")
		if made_for ~= own then
			made_for = own
			view = connecting.new({ handing = handing, invite = function() return handing:invite(sharings.gives(path, can_change), at) end, about = function(device)
				local gives = device.gives or ""
				local its = sharings.path_of(gives)
				if not its then return "Nothing" end
				local now = sharing.settings()
				return o.shown(its) .. (sharings.may_change(now, gives, device.is_private) and ", can view and change it" or sharings.wants_change(gives) and ", can only view it, because the connection isn't encrypted" or ", can only view it")
			end, gives = changes and ("The device can see “%s, and change it: save, add, rename and move files, and move them to the trash."):format(whole) or ("The device can see “%s, but can't change anything."):format(whole), copy = function(text) o.windows:copy(text) end, timers = kept:timers(), memory = o.memory })
		end
		return view
	end
	--: is_function(view_now, { List(String) }, { Optional(connecting.Connecting) })
	local function page()
		local look, settings = o.seen().sharing, sharing.settings()
		local place, bases = place_of(settings), sharing.bases(settings)
		local places, names = { sharings.HERE, sharings.NETWORK }, { [sharings.HERE] = "Only this computer", [sharings.NETWORK] = "Devices in the same network", [OTHER] = "As in the settings file: " .. table.concat(settings.listen, ", ") }
		--: is(places, List(String)); is(names, Names)
		if place == OTHER then places[3] = OTHER end
		local children = {
			{ kind = "heading", key = "title", look = look.heading, text = "Share “" .. name .. "”" },
			{ kind = "text", key = "who", text = "Who can connect:" },
			{ kind = "one_of", key = "place", label = "Who can connect", look = look.choice, source = source(places, names), value = place, set = function(to)
				if to ~= OTHER then change(function(new) new.listen = { to } end) end
			end },
		} --: is(children, List(things.Thing))
		local function say(key, text) children[#children + 1] = { kind = "text", key = key, look = look.about, text = text } end
		--: is_function(say, { String, String }, {})
		if place == sharings.HERE then
			say("about place", #settings.addresses > 0 and "A proxy on this computer can let in others: " .. table.concat(settings.addresses, ", ")
				or "Other devices can connect through a proxy on this computer, such as “tailscale serve”, Caddy or SSH. Enter its address in the settings file.")
		elseif place == sharings.NETWORK then
			say("about place", "Without a link, nobody can see any of your files. The connection isn't encrypted, so others in the network could read along. The firewall must let in port " .. ("%d"):format(settings.port) .. ".")
		end
		local problem = trouble or sharing.problem()
		if problem then children[#children + 1] = { kind = "text", key = "problem", text = problem, live = "alert" } end
		local handing = sharing.handing()
		for i, one in ipairs(handing and handing.troubles or {}) do children[#children + 1] = { kind = "text", key = "trouble " .. i, text = one } end
		children[#children + 1] = { kind = "group", key = "switch", look = look.actions, children = {
			{ kind = "button", key = "on", look = look.button, text = settings.is_on and "Turn off sharing" or "Turn on sharing", press = function() change(function(new) new.is_on = not new.is_on end) end },
			{ kind = "button", key = "settings", look = look.button, text = "Settings file", press = o.open_settings },
		} }
		say("about on", settings.is_on and "Sharing stays on until you turn it off: the app keeps running without windows, and sharing is on again when the app is restarted." or "Sharing is off, so nobody can connect.")
		if sharing.is_preparing() then children[#children + 1] = { kind = "text", key = "preparing", text = "Preparing the web page. The first time after an update, this takes about half a minute.", live = "status" } end
		local own = view_now(bases)
		if own then
			children[#children + 1] = { kind = "text", key = "can", text = "What the next device can do:" }
			children[#children + 1] = { kind = "one_of", key = "change", label = "What the next device can do", look = look.choice, source = source({ VIEW, CHANGE }, { [VIEW] = "View", [CHANGE] = "View and change" }), value = can_change and CHANGE or VIEW, set = function(to)
				can_change = to == CHANGE
				noted:wrote("sharing")
			end }
			if #bases > 1 or can_change then
				local kinds = {} --: is(kinds, Names)
				for _, one in ipairs(bases) do kinds[one] = one .. (one:sub(1, 6) == "https:" and " (encrypted)" or sharings.is_private(one) and " (only this computer, or a tunnel such as SSH)" or " (not encrypted)") end
				children[#children + 1] = { kind = "text", key = "which", text = "Address in the link:" }
				children[#children + 1] = { kind = "one_of", key = "base", label = "Address in the link", look = look.choice, source = source(bases, kinds), value = base, set = function(to)
					base = to
					noted:wrote("sharing")
				end }
			end
			if can_change then
				local function warn(key, text) children[#children + 1] = { kind = "text", key = key, text = text, live = "alert" } end
				--: is_function(warn, { String, String }, {})
				if o.has_home(path) then warn("home", "Warning: this contains your whole home folder. Whoever uses the device can run programs on this computer and read everything in your account, because they can change your settings files and scripts.")
				elseif o.is_folder(path) then warn("scripts", "If there are scripts or settings files in it, whoever uses the device can change what this computer runs.") end
				if not sharings.is_private(base or "") then
					if settings.changes_without_encryption then warn("open", "This address isn't encrypted: others in the network can read along, take over the device's access and change these files. You have allowed that.")
					else warn("open", "This address isn't encrypted: others in the network could read along, take over the device's access and change these files. So a device that uses this link can only view them.") end
				end
				if not sharings.is_private(base or "") or settings.changes_without_encryption then
					children[#children + 1] = { kind = "group", key = "open or not", look = look.actions, children = { { kind = "button", key = "allow", look = look.button, text = settings.changes_without_encryption and "Don't allow changes without encryption" or "Allow changes without encryption", press = function()
						change(function(new) new.changes_without_encryption = not new.changes_without_encryption end)
					end } } }
				end
				local has_https = false
				for _, one in ipairs(bases) do has_https = has_https or one:sub(1, 6) == "https:" end
				if not has_https then say("about https", "For an encrypted address, use a proxy with HTTPS on this computer, such as “tailscale serve” or Caddy, and enter its address in the settings file.") end
				say("about versions", settings.keeps_versions and "When a device saves over a file, the previous version goes to the trash." or "When a device saves over a file, the previous version is lost.")
				children[#children + 1] = { kind = "group", key = "versions", look = look.actions, children = { { kind = "button", key = "keep", look = look.button, text = settings.keeps_versions and "Don't keep previous versions" or "Keep previous versions", press = function()
					change(function(new) new.keeps_versions = not new.keeps_versions end)
				end } } }
			end
			children[#children + 1] = { kind = "group", key = "connecting", look = look.everything, children = own:things(look) }
		end
		return { title = "Share “" .. name .. "”", look = look, top = {}, main = { kind = "group", key = "all", look = look.everything, children = children } }
	end
	--: is_function(page, {}, { things.Page })
	local function finish()
		if opened and not is_over then opened.close() end
		is_over = true
	end
	--: is_function(finish, {}, {})
	local window, why = o.windows:open({ title = "Share “" .. name .. "”", person = o.person, kept = kept, bare = true, floats = true, size = function() return WIDE, HIGH end, min_w = 320, min_h = 240,
		edge = edged(function()
			local seen = o.seen()
			return seen.line, seen.round.window
		end), frame = function(root) return root end, paused = function() end, log = o.log, root = shown.new({ person = o.person, kept = kept, page = page, pictures = function(which) return view and view:picture(which) end }),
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
--: is_function(M.open, { Options, String }, { Optional(String) })

return M
