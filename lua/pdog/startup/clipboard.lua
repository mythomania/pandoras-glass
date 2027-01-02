-- The clipboard history: where it's kept, the rules for it from the settings, and the clipboard of the desktop.
--
--   clipboard({ log, state, zone, say, file_name }, file_system, event_loop, get_current_unix_seconds, open_object_store, system_clipboards) -> clipboard. state: the folder that the program keeps things in. zone: times.time_zones'. say(text): beside a window. file_name: of the settings
--     history: clipboard.history. follow(settings): takes the rules from pdog.settings, from now on; before that, the usual ones are used. others, switch: for pdog.clipboard_history. watch(copies): shows it what others copy, if the rules allow it.
--     close(): after the last use
local file_systems = require("files.file_system")
local results = require("results")
local abilities = require("computer.platform_interface")
local clipboard_rules = require("clipboard.rules")
local copying = require("pdog.clipboard_history")
local days = require("times.days")
local declared = require("data.declared")
local declared_settings = require("pdog.settings_schema")
local own_settings = require("pdog.settings")
local stores = require("object_store.store")
local system_clipboard = require("clipboard.system_clipboard")
local zones = require("times.time_zones")


--: Options = { log = Function({ String }, {}), state = String, zone = zones.TimeZone, say = Function({ String }, {}), file_name = String }
--: is_data_type(Options)

return function(o, file_system, event_loop, get_current_unix_seconds, open_object_store, system_clipboards)
	--: is(o, Options)
	--: is(file_system, file_systems.FileSystem); is(event_loop, results.EventLoop); is(get_current_unix_seconds, Function({}, { Number })); is(open_object_store, Function({ String }, { Optional(stores.StoreManager), Optional(String) })); is(system_clipboards, Optional(system_clipboard.Clipboards))
	local log, state, zone, say = o.log, o.state, o.zone, o.say
	local followed, copies = nil, nil --: is(followed, Optional(own_settings.Settings)); is(copies, Optional(copying.Copies))
	local function settings() return assert(followed, "the clipboard follows no settings yet") end
	local stores_at = state .. "/stores"
	local function open_store()
		--: returns(Optional(stores.StoreManager), Optional(String))
		if not file_system.create_private_directories(stores_at) then return nil, "can't create " .. stores_at end
		return open_object_store(stores_at .. "/pdog")
	end
	local keeper, why_no_store = open_store()
	if not keeper then log("The clipboard history is only kept until the program ends: " .. tostring(why_no_store)) end
	local own_rules = clipboard_rules.settings_from_config(declared_settings.NONE.clipboard_history)
	local clipboards = system_clipboards
	local history = require("clipboard.history").new({ disk = keeper and require("clipboard.persistent_history_store")({ store_manager = keeper, now_ms = event_loop.now_ms, schedule = event_loop.schedule }) or nil, memory = require("clipboard.memory_history_store")(),
		settings = function() return own_rules end, special = copying.special, now_unix_seconds = get_current_unix_seconds, hour = function()
			local _, hour = days.date_and_time_from_clock(zones.clock_from_unix_seconds(zone, get_current_unix_seconds()))
			return hour
		end, now_ms = event_loop.now_ms, schedule = event_loop.schedule, log = log })
	-- The clipboard of the desktop, once it's open; nil: there is none that programs without focus can use.
	local desktop = nil --: is(desktop, Optional(system_clipboard.SystemClipboard))
	-- Whether that is the one of XWayland, which only runs for it on some desktops.
	local is_x11 = false
	local function watch_desktop(is_start)
		local watching = copies
		if desktop or not watching or not clipboards or not own_rules.is_enabled then return end
		local opened = clipboards.open(false)
		if not opened and own_rules.other_programs then
			opened = clipboards.open(true)
			is_x11 = opened ~= nil
		end
		desktop = opened
		if opened then watching.watch(opened, is_start == true) end
	end
	local function follow(all)
		--: is(all, own_settings.Settings)
		--: returns()
		followed = all
		all.follow(function(now)
			--: is(now, declared_settings.Settings)
			own_rules = clipboard_rules.settings_from_config(now.clipboard_history)
			watch_desktop(false)
			return {}
		end)
	end
	local function changed(change)
		--: is(change, declared.Change)
		--: returns(Boolean)
		local why = settings().change({ change })
		if why then say("Can't change the clipboard settings: " .. why) end
		return not why
	end
	local function remember_others(is_on)
		if not changed(settings().now().clipboard_history.record_other_programs.create_change(is_on)) then return end
		say(not is_on and "Clipboard items from other apps are no longer remembered" or desktop and "Clipboard items from other apps are now remembered" or "This desktop doesn't let apps see what other apps copy")
	end
	local function switch_clipboard(is_on) changed(settings().now().clipboard_history.enabled.create_change(is_on)) end
	-- For how long what is copied now is kept, as far as the rules don't depend on what it is.
	local function days_kept()
		local rule = clipboard_rules.decide(own_rules)(clipboard_rules.properties({ types = {}, origin = own_rules.other_programs and clipboard_rules.ANOTHER or clipboard_rules.THIS, program = nil, is_secret = false, is_encrypted = false, is_removable = false, hour = 0 }))
		return keeper and rule and rule.remember == "on disk" and rule.days or nil
	end
	local function leave_out(id, is_so)
		--: is(id, String); is(is_so, Boolean)
		--: returns()
		local excluded, all = settings().now().clipboard_history.excluded_programs, {} --: is(all, List(String))
		for _, one in ipairs(excluded.value) do if one:lower() ~= id:lower() then all[#all + 1] = one end end
		if is_so then all[#all + 1] = id end
		if not changed(excluded.create_change(#all > 0 and all or nil)) then return end
		if not is_so and clipboard_rules.leaves_out(own_rules, id) then return say("A rule in " .. o.file_name .. " excludes this app. Change it there.") end
		local name = clipboards and clipboards.get_app_name(id) or id
		say(is_so and "Clipboard items from " .. name .. " are no longer remembered" or "Clipboard items from " .. name .. " are remembered again")
	end
	local switch = { is_on = function() return own_rules.is_enabled end, set = switch_clipboard, days = days_kept } --: is(switch, copying.Switch)
	local others = nil --: is(others, Optional(copying.Others))
	if clipboards then
		others = { is_on = function() return own_rules.other_programs end, needs_x11 = function() return desktop == nil end, uses_x11 = function() return is_x11 end, set = remember_others,
			name_of = clipboards.get_app_name, leaves_out = function(id) return clipboard_rules.leaves_out(own_rules, id) end, leave_out = leave_out }
	end
	return { history = history, keeper = keeper, follow = follow, watch = function(all)
		--: is(all, copying.Copies)
		copies = all
		watch_desktop(true)
	end, close = function()
		if desktop then desktop.close() end
		if keeper then keeper.close() end
	end, switch = switch, others = others }
end
