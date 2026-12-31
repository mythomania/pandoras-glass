-- portal_keys(tools, service, app_id) -> the keys.global_shortcuts.Keys of a desktop with the portal GlobalShortcuts: GNOME, KDE and Hyprland have it, Sway has not.
--   service: "org.freedesktop.portal.Desktop" on the bus of the session
--   app_id: there has to be an application with this name, app_id.desktop, else GNOME refuses: by that it remembers the keys, and shows them in its settings
--
-- GNOME asks the person the first time and whenever there is a new wish. Hyprland gives no key by itself: the person writes one into its configuration.
local bus_outcomes = require("services.bus_outcomes")
local keys = require("keys.global_shortcuts")
local problems = require("dbus.call_errors")
local registry_made = require("dbus.made.org_freedesktop_host_portal_Registry")
local request_made = require("dbus.made.org_freedesktop_portal_Request")
local results = require("results")
local services = require("dbus.service")
local session_made = require("dbus.made.org_freedesktop_portal_Session")
local shortcuts_made = require("dbus.made.org_freedesktop_portal_GlobalShortcuts")
local values = require("dbus.variant_values")

local PATH = "/org/freedesktop/portal/desktop"
local OPTIONS = { timeout_ms = bus_outcomes.WITHIN_MS } --: is(OPTIONS, services.CallOptions)
-- The "XDG shortcuts" specification has the names of xkbcommon; these are the ones that differ.
local NAMES = { tab = "Tab", enter = "Return", space = "space", escape = "Escape", backspace = "BackSpace", delete = "Delete", insert = "Insert", left = "Left", right = "Right", up = "Up", down = "Down",
	page_up = "Page_Up", page_down = "Page_Down", home = "Home", ["end"] = "End", menu = "Menu", print = "Print" }
--: is(NAMES, Map(String, String))

--: local Heard = keys.GlobalShortcutEvent
--: local Wish = keys.ShortcutRequest
--: local Variants = Map(String, values.Variant)

local function trigger(preferred)
	--: is(preferred, keys.ShortcutTrigger)
	--: returns(String)
	local key = NAMES[preferred.key] or preferred.key:match("^f%d+$") and preferred.key:upper() or preferred.key
	return (preferred.ctrl and "CTRL+" or "") .. (preferred.alt and "ALT+" or "") .. (preferred.shift and "SHIFT+" or "") .. (preferred.super and "LOGO+" or "") .. key
end

local function text(of)
	--: is(of, String)
	--: returns(values.Variant)
	return values.variant("s", values.text(of))
end

local function variant_of(value)
	--: is(value, values.Value)
	--: returns(Optional(values.Variant))
	if value.discriminator == "variant" then return value else return nil end
end

return function(tools, service, app_id)
	--: is(tools, results.EventLoop)
	--: is(service, services.Service)
	--: is(app_id, String)
	local object = service.object(PATH)
	local count = 0
	local function token()
		count = count + 1
		return "pdog" .. count
	end

	-- What the portal answers comes as a signal of an object of its own, whose name the call returns.
	local function answered(path, done)
		--: is(path, String)
		--: is(done, Function({ Optional(Variants), String }, {}))
		--: returns(Function({}, {}))
		local stop = nil --: is(stop, Optional(Function({}, {})))
		stop = request_made.hear.Response(object.get_object(path), function(got)
			if stop then stop() end
			if not got then done(nil, "unreadable response from the desktop's portal")
			elseif got.response == 0 then done(got.results, "")
			else done(nil, got.response == 1 and "canceled" or "the desktop refused it") end
		end)
		return stop
	end

	local function follow(wishes, follower)
		--: is(wishes, List(Wish))
		--: is(follower, results.EventListener(Heard))
		--: returns(results.Operation)
		local steady = results.create_order_enforcing_listener(follower)
		local is_over, was_there, session = false, false, nil
		--: is(session, Optional(String))
		local stops = {} --: is(stops, List(Function({}, {})))
		local function end_round()
			for _, stop in ipairs(stops) do stop() end
			stops = {}
			local path = session
			session = nil
			if path then session_made.call.Close(object.get_object(path), OPTIONS, function() end) end
		end
		local function by_name(name)
			--: is(name, String)
			--: returns(Optional(Wish))
			for _, wish in ipairs(wishes) do if wish.shortcut_id == name then return wish end end
			return nil
		end
		local function assigned(list)
			--: is(list, List(shortcuts_made.Struct_saDsvE))
			--: returns()
			for _, wish in ipairs(wishes) do
				local how = nil --: is(how, Optional(String))
				for _, one in ipairs(list) do if one.item1 == wish.shortcut_id then how = values.as_text(values.find_value(one.item2, "trigger_description")) end end
				if how == "" then how = nil end
				steady.on_event({ discriminator = "assigned", shortcut_request = wish, trigger_description = how })
			end
		end
		local function why(problem)
			--: is(problem, Optional(problems.Problem))
			--: returns(String)
			local trouble = bus_outcomes.error_result_from_problem(problem, false)
			return results.error_message_from_result(trouble)
		end
		local function bind(path)
			--: is(path, String)
			--: returns()
			local wanted = {} --: is(wanted, List(shortcuts_made.Struct_saDsvE))
			for i, wish in ipairs(wishes) do
				local about = { description = text(wish.description) } --: is(about, Variants)
				if wish.preferred_trigger then about.preferred_trigger = text(trigger(wish.preferred_trigger)) end
				wanted[i] = { item1 = wish.shortcut_id, item2 = about }
			end
			stops[#stops + 1] = shortcuts_made.hear.Activated(object, function(got)
				local wish = got and got.session_handle == path and by_name(got.shortcut_id)
				if wish then steady.on_event({ discriminator = "pressed", shortcut_request = wish }) end
			end)
			stops[#stops + 1] = shortcuts_made.hear.ShortcutsChanged(object, function(got)
				if got and got.session_handle == path then assigned(got.shortcuts) end
			end)
			stops[#stops + 1] = shortcuts_made.call.BindShortcuts(object, path, wanted, "", { handle_token = text(token()) }, OPTIONS, function(answer, problem)
				if not answer then return steady.on_interrupted(why(problem)) end
				stops[#stops + 1] = answered(answer.request_handle, function(got, refused)
					if not got then return steady.on_interrupted(refused) end
					steady.on_started({ can_have_missed_events = true })
					-- What was assigned comes in there, too, but in another form each time; this asks for it.
					stops[#stops + 1] = shortcuts_made.call.ListShortcuts(object, path, { handle_token = text(token()) }, OPTIONS, function(listed)
						if not listed then return end
						stops[#stops + 1] = answered(listed.request_handle, function(all)
							local found = all and values.find_value(all, "shortcuts")
							if not found then return end
							local list = {} --: is(list, List(shortcuts_made.Struct_saDsvE))
							for _, one in ipairs(values.as_items(found) or {}) do
								local parts = values.as_items(one)
								local name = parts and values.as_text(parts[1])
								local about = {} --: is(about, Variants)
								for _, entry in ipairs(parts and values.as_items(parts[2]) or {}) do
									local pair = values.as_items(entry) or {}
									local key, value = values.as_text(pair[1]), pair[2] and variant_of(pair[2])
									if key and value then about[key] = value end
								end
								if name then list[#list + 1] = { item1 = name, item2 = about } end
							end
							assigned(list)
						end)
					end)
				end)
			end)
		end
		local function begin()
			local function create()
				stops[#stops + 1] = shortcuts_made.call.CreateSession(object, { handle_token = text(token()), session_handle_token = text(token()) }, OPTIONS, function(answer, problem)
					if not answer then return steady.on_interrupted(why(problem)) end
					stops[#stops + 1] = answered(answer.handle, function(got, refused)
						local found = got and values.find_value(got, "session_handle")
						local path = found and values.as_text(found)
						if not path then return steady.on_interrupted(refused ~= "" and refused or "the desktop's portal returned no session") end
						session = path
						stops[#stops + 1] = session_made.hear.Closed(object.get_object(path), function()
							session = nil
							steady.on_interrupted("the desktop doesn't listen for it any more")
						end)
						bind(path)
					end)
				end)
			end
			-- Portals before 1.20 don't have it, and one may only say it once for each connection. Whether it matters shows in the next call.
			stops[#stops + 1] = registry_made.call.Register(object, app_id, {}, OPTIONS, function() if not is_over then create() end end)
		end
		local watch = service.subscribe_to_availability(function(is_there, problem)
			if is_over then return end
			if is_there and not was_there then
				was_there = true
				return begin()
			elseif is_there then return end
			session = nil
			end_round()
			if was_there then steady.on_interrupted("the desktop's portal is gone") elseif problem then steady.on_interrupted(why(problem)) else
				-- Asked for anything, it's started, if it's there to be started.
				stops[#stops + 1] = shortcuts_made.read.version(object, OPTIONS, function(_, missing) if missing then steady.on_interrupted("this desktop has no global shortcuts portal: " .. why(missing)) end end)
			end
			was_there = false
		end)
		return { cancel = function()
			if is_over then return end
			is_over = true
			watch()
			end_round()
		end }
	end

	local own = { bind_shortcuts = follow } --: is(own, keys.GlobalShortcuts)
	return own
end
