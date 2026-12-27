-- The clipboard history: where it's kept, the rules for it from the settings, and the clipboard of the desktop.
--
--   clipboard({ sys, log, state, shipped, zone, say, file_name }) -> clipboard. state: the folder that the program keeps things in. shipped: everything.shipped's rules, JSON. zone: times.zones'. say(text): beside a window. file_name: of the settings
--     history: clipboard.history. follow(settings): takes the rules from everything.settings, from now on; before that, those that are shipped are used. others, switch: for everything.copies. watch(copies): shows it what others copy, if the rules allow it.
--     close(): after the last use
return function(o)
	local sys, log, state, shipped, zone, say = o.sys, o.log, o.state, o.shipped, o.zone, o.say
	local json, days, zones, copying = require("web.json"), require("times.days"), require("times.zones"), require("everything.copies")
	local settings, copies
	local stores_at = state .. "/stores"
	local keeper, why_no_store
	if sys.files.make_private(stores_at) then keeper, why_no_store = sys.open_store(stores_at .. "/everything") else why_no_store = "can't create " .. stores_at end
	if not keeper then log("The clipboard history is only kept until the program ends: " .. tostring(why_no_store)) end
	local clipboard_rules = require("clipboard.rules")
	local NONE = { is_on = false, rules = {}, other_programs = false, most_format_bytes = 0, most_bytes = 0 }
	local first_rules = assert(clipboard_rules.read(json.read_any(shipped).fields, NONE))
	local own_rules = first_rules
	local history = require("clipboard.history").new({ disk = keeper and require("clipboard.shelf_in_store")({ keeper = keeper, now_ms = sys.now_ms, wake = sys.wake }) or nil, memory = require("clipboard.shelf_in_memory")(),
		settings = function() return own_rules end, special = copying.special, unix_time = sys.unix_time, hour = function()
			local _, hour = days.parts(zones.clock(zone, sys.unix_time()))
			return hour
		end, now_ms = sys.now_ms, wake = sys.wake, log = log })
	-- The clipboard of the desktop, once it's open; nil: there is none that programs without focus can use.
	local desktop
	-- Whether that is the one of XWayland, which only runs for it on some desktops.
	local is_x11 = false
	local function watch_desktop(is_start)
		if desktop or not copies or not sys.clipboards or not own_rules.is_on then return end
		desktop = sys.clipboards.open(false)
		if not desktop and own_rules.other_programs then
			desktop = sys.clipboards.open(true)
			is_x11 = desktop ~= nil
		end
		if desktop then copies.watch(desktop, is_start == true) end
	end
	local function follow(all)
		settings = all
		settings.add(function(fields)
			local own = fields.clipboard_history
			local new, why = clipboard_rules.read(type(own) == "table" and own.is == "object" and own.fields or {}, first_rules)
			if not new then return { "clipboard_history: " .. tostring(why) } end
			own_rules = new
			watch_desktop(false)
			return {}
		end)
	end
	local function set_clipboard(name, value)
		local why = settings.set({ "clipboard_history", name }, value)
		if why then say("Can't change the clipboard settings: " .. why) end
		return not why
	end
	local function remember_others(is_on)
		if not set_clipboard("record_other_programs", is_on) then return end
		say(not is_on and "Copies from other programs are no longer remembered" or desktop and "Copies from other programs are remembered now" or "This desktop doesn't tell programs what other programs copy")
	end
	local function switch_clipboard(is_on) set_clipboard("enabled", is_on) end
	-- For how long what is copied now is kept, as far as the rules don't depend on what it is.
	local function days_kept()
		local rule = clipboard_rules.decide(own_rules)(clipboard_rules.properties({ types = {}, origin = own_rules.other_programs and clipboard_rules.ANOTHER or clipboard_rules.THIS, program = nil, is_secret = false, is_encrypted = false, is_removable = false, hour = 0 }))
		return keeper and rule and rule.remember == "on disk" and rule.days or nil
	end
	local function leave_out(id, is_so)
		local own, all = settings.fields().clipboard_history, {}
		local before = type(own) == "table" and own.is == "object" and own.fields.excluded_programs
		for _, one in ipairs(type(before) == "table" and before.is == "list" and before.items or {}) do if type(one) ~= "string" or one:lower() ~= id:lower() then all[#all + 1] = one end end
		if is_so then all[#all + 1] = id end
		if not set_clipboard("excluded_programs", #all > 0 and { is = "list", items = all } or nil) then return end
		if not is_so and clipboard_rules.leaves_out(own_rules, id) then return say("A rule in " .. o.file_name .. " excludes this program. Change it there.") end
		local name = sys.clipboards.name_of(id)
		say(is_so and "Copies from " .. name .. " are no longer remembered" or "Copies from " .. name .. " are remembered again")
	end
	return { history = history, follow = follow, watch = function(all)
		copies = all
		watch_desktop(true)
	end, close = function()
		if desktop then desktop.close() end
		if keeper then keeper.close() end
	end, switch = { is_on = function() return own_rules.is_on end, set = switch_clipboard, days = days_kept }, others = sys.clipboards and { is_on = function() return own_rules.other_programs end, needs_x11 = function() return desktop == nil end, uses_x11 = function() return is_x11 end, set = remember_others,
		name_of = sys.clipboards.name_of, leaves_out = function(id) return clipboard_rules.leaves_out(own_rules, id) end, leave_out = leave_out } or nil }
end
