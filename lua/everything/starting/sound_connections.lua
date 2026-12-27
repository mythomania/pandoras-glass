-- The view "Sound connections" (everything.ways.sound_connections): its address, the line in `begins` that hands out what gives and takes sound, the action that opens it, and
-- what its Way gets of this computer.
--
--   sound_connections.places({ sys, open, saving, state, log }) -> { begins, tools, listed }, as everything.starting.lists has them. open(at, title): shows what is at an address.
--     saving: files.saving's, and state: the folder of the app's state, where the remembered connections are kept (KEPT)
--     listed: nil without a sound server. Else listing(): the same things as a list (everything.listed_sounds), which everything.starting.lists gives an address
--   sound_connections.AT: the address of the view
--   sound_connections.said(sys) -> the options of the Way: the icons of programs, what their desktop entries call them, and the windows of all programs
--
-- The graph is linux.system's sound_graph: the user's PipeWire server, with what its session manager lets this user connect. A system without one has the view too, which
-- then says that it can't show anything.
-- The connections that a person made in the view are remembered from the start on, with or without a window (sounds.remembered_connections): its keeper follows the graph
-- only while something is remembered, so the server isn't looked for before that.
-- Icons are read from the desktop entries and icon folders of $XDG_DATA_HOME and $XDG_DATA_DIRS (XDG Base Directory Specification 0.8), which are files that any program
-- of the user can read. Windows are what sway or Hyprland tell every program of the session: titles, process numbers and application ids.
local json = require("web.json")
local results = require("results")
local values = require("web.values")

local M = {}

local AT = "sound_connections"
M.AT = AT
-- Pixels: as large as a tile shows an icon on a screen of twice the density.
local ICON = 64
-- The file in the state folder: { "remembered": [ { "from": Identity, "to": Identity } ] }, an Identity as sounds.remembered_connections has it.
local KEPT = "sound_connections.json"

local function identity_out(one)
	local fields = { gives = one.gives, kind = one.kind, application = one.application }
	if one.about then fields.about = one.about end
	if one.program_file then fields.program_file = one.program_file end
	if one.icon_name then fields.icon_name = one.icon_name end
	if one.said then fields.said = one.said end
	return { is = "object", fields = fields }
end
local function identity_in(value)
	local f = values.fields(value)
	local function text(given) return type(given) == "string" and given or nil end
	return { gives = values.boolean(f.gives), kind = values.text(f.kind), application = values.text(f.application), about = text(f.about), program_file = text(f.program_file), icon_name = text(f.icon_name), said = text(f.said) }
end
-- What the keeper reads and writes. A file that can't be read is nothing remembered, and it's replaced by the next write.
local function kept(saving, path, log)
	return function()
		local all = {}
		local text = saving.read(path)
		local read = text and json.read_any(text)
		attempt(function()
			for _, one in ipairs(values.items(values.fields(read).remembered)) do
				attempt(function()
					local f = values.fields(one)
					all[#all + 1] = { from = identity_in(f.from), to = identity_in(f.to) }
					return true
				end)
			end
			return true
		end)
		return all
	end, function(all)
		local items = {}
		for i, one in ipairs(all) do items[i] = { is = "object", fields = { from = identity_out(one.from), to = identity_out(one.to) } } end
		saving.replace(path, json.write_any({ is = "object", fields = { remembered = { is = "list", items = items } } }), function(ok, why)
			if not ok then log("Can't save the remembered sound connections: " .. (why or "unknown")) end
		end)
	end
end

local function places(o)
	local sys = o.sys
	local tools = { now_ms = sys.now_ms, wake = sys.wake }
	local graph = sys.sound_graph
	local read, write = kept(o.saving, o.state .. "/" .. KEPT, o.log)
	local keeper = graph and require("sounds.remembered_connections").keeper({ graph = graph, tools = tools, read = read, write = write })
	local views
	local function views_now()
		if views then return views end
		if graph and keeper then views = require("everything.sound_views").of(tools, graph, keeper) else
			local function refuse(told) return results.later(tools, told, results.failed("PipeWire is required")) end
			local function refuse_change(_, told) return refuse(told) end
			views = { look = refuse, follow = function() return { stop = function() end } end, connect = refuse_change, disconnect = refuse_change, remember = refuse_change, remember_kept = refuse_change, forget = refuse_change, levels = nil }
		end
		return views
	end
	local listing
	local listed = graph and { listing = function()
		local told = M.said(sys)
		listing = listing or require("everything.listed_sounds").listing({ tools = tools, views = views_now(), windows = told.windows, called = told.called })
		return listing
	end } or nil
	return { listed = listed, begins = { [AT] = function(side) return require("everything.sound_views_carried").SoundViews(side).write(views_now(), AT) end },
		tools = { { id = "sound_connections", run = function() o.open(AT, "Sound connections") end } } }
end

-- One for each system, so that the desktop entries are read once for the view and the list.
local saids = setmetatable({}, { __mode = "k" })
function M.said(sys)
	local made = saids[sys]
	if made then return made end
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
	made = { icon = function(names, told)
		local path = icons_now().find(names)
		if not path then return told(nil) end
		sys.read_picture({ path = path }, { fit = { width = ICON, height = ICON } }, function(image) told(image) end)
	end, windows = sys.windows or function(told) told(nil) end, called = function(names) return icons_now().entry_name(names.ids) end }
	saids[sys] = made
	return made
end

M.places = places
return M
