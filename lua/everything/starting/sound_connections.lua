-- The view "Sound connections" (everything.ways.sound_connections): its address, the line in `begins` that hands out what gives and takes sound, the action that opens it, and
-- what its Way gets of this computer.
--
--   sound_connections.places({ sys, open }) -> { begins, tools }, as everything.starting.lists has them. open(at, title): shows what is at an address
--   sound_connections.said(sys) -> the options of the Way: the icons of programs, what their desktop entries call them, and the windows of all programs
--
-- The graph is linux.system's sound_graph: the user's PipeWire server, with what its session manager lets this user connect. A system without one has the view too, which
-- then says that it can't show anything.
-- Icons are read from the desktop entries and icon folders of $XDG_DATA_HOME and $XDG_DATA_DIRS (XDG Base Directory Specification 0.8), which are files that any program
-- of the user can read. Windows are what sway or Hyprland tell every program of the session: titles, process numbers and application ids.
local results = require("results")

local AT = "sound_connections"
-- Pixels: as large as a tile shows an icon on a screen of twice the density.
local ICON = 64

local function places(o)
	local sys = o.sys
	local tools = { now_ms = sys.now_ms, wake = sys.wake }
	local views
	local function views_now()
		if views then return views end
		local graph = sys.sound_graph
		if graph then views = require("everything.sound_views").of(tools, graph) else
			local function refuse(told) return results.later(tools, told, results.failed("PipeWire is required")) end
			views = { look = refuse, follow = function() return { stop = function() end } end, connect = function(_, told) return refuse(told) end, disconnect = function(_, told) return refuse(told) end, levels = nil }
		end
		return views
	end
	return { begins = { [AT] = function(side) return require("everything.sound_views_carried").SoundViews(side).write(views_now(), AT) end },
		tools = { { id = "sound_connections", run = function() o.open(AT, "Sound connections") end } } }
end

local function said(sys)
	local icons
	local function icons_now()
		if icons then return icons end
		local environment = {}
		for one in (sys.files.read_file("/proc/self/environ") or ""):gmatch("[^%z]+") do
			local name, value = one:match("^([^=]+)=(.*)$")
			if name then environment[name] = value end
		end
		local home, own, others = environment.HOME, environment.XDG_DATA_HOME, environment.XDG_DATA_DIRS
		if not own or own == "" then own = home and home .. "/.local/share" end
		if not others or others == "" then others = "/usr/local/share:/usr/share" end
		local folders = { own }
		for one in others:gmatch("[^:]+") do if one:sub(1, 1) == "/" then folders[#folders + 1] = (one:gsub("(.)/+$", "%1")) end end
		icons = require("applications.icon_files").new({ data_folders = folders, list = function(path)
			local names = {}
			for i, one in ipairs(sys.files.list(path) or {}) do names[i] = one.name end
			return names
		end, read_file = function(path) return (sys.files.read_file(path)) end, kind = function(path) return sys.files.kind(path) end })
		return icons
	end
	return { icon = function(names, told)
		local path = icons_now().find(names)
		if not path then return told(nil) end
		sys.read_picture({ path = path }, { fit = { width = ICON, height = ICON } }, function(image) told(image) end)
	end, windows = sys.windows or function(told) told(nil) end, called = function(names) return icons_now().entry_name(names.ids) end }
end

return { places = places, said = said }
