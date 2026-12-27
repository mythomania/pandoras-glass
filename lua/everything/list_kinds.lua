-- The kinds of lists that aren't folders, as data (everything.arranging's Kind): what each can show, be sorted by and be filtered by. The id of a part is the name of the property
-- that it shows (running.program_rows, schedules.service_rows, everything.sound_rows, disks.drive_rows), and its name ends as everything.words writes its values.
--
--   list_kinds.places: the ids of the Ways of lists whose rows lead to folders (a row's open_place): going on from such a list stays in its window, as from a folder
--   list_kinds.programs: what runs. list_kinds.services: the services of the init systems. list_kinds.sounds: what gives and takes sound. list_kinds.drives: the volumes of the disks. list_kinds.all: all of them. list_kinds.every: those and folders (arranging.FOLDER): every kind of list that the settings have a table for
local arranging = require("everything.arranging")

local M = {}

local function choice(id, label, from, to)
	--: is(id, String); is(label, String); is(from, Optional(Number)); is(to, Optional(Number))
	local own = { id = id, label = label, days = nil, to_days = nil, from = from, to = to } --: is(own, arranging.Choice)
	return own
end
--: is_function(choice, { String, String, Optional(Number), Optional(Number) }, { arranging.Choice })

M.programs = { id = "programs", label = "Running programs", has_folders = false, words_in = nil,
	parts = {
		{ id = "processor_share", name = "processor_share", label = "CPU", wide = 5, begins_down = true },
		{ id = "memory_bytes", name = "memory_bytes", label = "Memory", wide = 5.5, begins_down = true },
		{ id = "read_bytes_per_second", name = "read_bytes_per_second", label = "Disk read", wide = 6, begins_down = true },
		{ id = "written_bytes_per_second", name = "written_bytes_per_second", label = "Disk written", wide = 6.5, begins_down = true },
		{ id = "read_bytes", name = "read_bytes", label = "Total read", wide = 6, begins_down = true },
		{ id = "written_bytes", name = "written_bytes", label = "Total written", wide = 6.5, begins_down = true },
		{ id = "user_name", name = "user_name", label = "User", wide = 6, begins_down = false },
		{ id = "state", name = "state", label = "State", wide = 5, begins_down = false },
		{ id = "process_number", name = "process_number", label = "PID", wide = 4.5, begins_down = false },
		{ id = "started_at", name = "started_at_unix_seconds", label = "Start time", wide = 10, begins_down = true },
		{ id = "started_count", name = "started_count", label = "Programs started", wide = 7, begins_down = true },
		{ id = "command", name = "command", label = "Command", wide = 24, begins_down = false },
	},
	sort = { by = "processor_share", direction = "descending", names = "natural", folders = "mixed" },
	layout = { as = "list", tiles = "processor_share memory_bytes", list = "processor_share memory_bytes read_bytes_per_second written_bytes_per_second user_name", preview = "false", preview_wide = "320" },
	groups = {
		{ id = "state", label = "State", name = "state", is = "text", choices = { choice("running", "Running", nil, nil), choice("waiting", "Waiting", nil, nil), choice("paused", "Paused", nil, nil) } },
		{ id = "memory", label = "Memory", name = "memory_bytes", is = "number", choices = { choice("small", "Under 100 MB", nil, 1e8 - 1), choice("medium", "100 MB to 1 GB", 1e8, 1e9), choice("large", "Over 1 GB", 1e9 + 1, nil) } },
	} }
--: is(M.programs, arranging.Kind)

M.services = { id = "services", label = "Services", has_folders = false, words_in = nil,
	parts = {
		{ id = "state", name = "state", label = "State", wide = 5.5, begins_down = false },
		{ id = "starts_with_computer", name = "starts_with_computer", label = "Enabled", wide = 4.5, begins_down = true },
		{ id = "scope", name = "scope", label = "Scope", wide = 4.5, begins_down = false },
		{ id = "running_since", name = "running_since_unix_seconds", label = "Running since", wide = 10, begins_down = true },
		{ id = "note", name = "note", label = "Description", wide = 24, begins_down = false },
	},
	sort = { by = "name", direction = "ascending", names = "natural", folders = "mixed" },
	layout = { as = "list", tiles = "state scope", list = "state starts_with_computer scope running_since note", preview = "false", preview_wide = "320" },
	groups = {
		{ id = "state", label = "State", name = "state", is = "text", choices = { choice("running", "Running", nil, nil), choice("stopped", "Stopped", nil, nil), choice("failed", "Failed", nil, nil), choice("starting", "Starting", nil, nil), choice("stopping", "Stopping", nil, nil), choice("restarting", "Restarting", nil, nil) } },
		{ id = "scope", label = "Scope", name = "scope", is = "text", choices = { choice("system", "System", nil, nil), choice("user", "User", nil, nil) } },
	} }
--: is(M.services, arranging.Kind)

M.sounds = { id = "sounds", label = "Audio apps and devices", has_folders = false, words_in = nil,
	parts = {
		{ id = "app", name = "app", label = "App", wide = 9, begins_down = false },
		{ id = "direction", name = "direction", label = "Direction", wide = 5, begins_down = false },
		{ id = "connected_to", name = "connected_to", label = "Connected to", wide = 22, begins_down = false },
		{ id = "is_active", name = "is_active", label = "Active", wide = 4, begins_down = true },
		{ id = "kind", name = "kind", label = "Type", wide = 5, begins_down = false },
	},
	sort = { by = "name", direction = "ascending", names = "natural", folders = "mixed" },
	layout = { as = "list", tiles = "direction connected_to", list = "app direction connected_to is_active", preview = "false", preview_wide = "320" },
	groups = {
		{ id = "direction", label = "Direction", name = "direction", is = "text", choices = { choice("plays", "Plays", nil, nil), choice("records", "Records", nil, nil), choice("both", "Plays and records", nil, nil) } },
		{ id = "kind", label = "Type", name = "kind", is = "text", choices = { choice("app", "App", nil, nil), choice("device", "Device", nil, nil), choice("monitor", "Monitor", nil, nil) } },
	} }
--: is(M.sounds, arranging.Kind)

M.drives = { id = "drives", label = "Drives", has_folders = false, words_in = nil,
	parts = {
		{ id = "free_bytes", name = "free_bytes", label = "Free", wide = 5.5, begins_down = true },
		{ id = "used_share", name = "used_share", label = "Used", wide = 6, begins_down = true, bar = true },
		{ id = "size_bytes", name = "size_bytes", label = "Size", wide = 5.5, begins_down = true },
		{ id = "mounted_at", name = "mounted_at", label = "Mounted at", wide = 16, begins_down = false },
		{ id = "kind", name = "kind", label = "Type", wide = 6, begins_down = false },
		{ id = "file_system", name = "file_system", label = "File system", wide = 6, begins_down = false },
		{ id = "drive", name = "drive", label = "Drive", wide = 14, begins_down = false },
		{ id = "state", name = "state", label = "State", wide = 7, begins_down = false },
		{ id = "is_encrypted", name = "is_encrypted", label = "Encrypted", wide = 5, begins_down = true },
	},
	sort = { by = "name", direction = "ascending", names = "natural", folders = "mixed" },
	layout = { as = "list", tiles = "free_bytes size_bytes", list = "free_bytes used_share size_bytes mounted_at kind", preview = "false", preview_wide = "320" },
	groups = {
		{ id = "kind", label = "Type", name = "kind", is = "text", choices = { choice("internal", "Internal", nil, nil), choice("removable", "Removable", nil, nil), choice("optical", "Optical", nil, nil), choice("disk image", "Disk image", nil, nil) } },
		{ id = "state", label = "State", name = "state", is = "text", choices = { choice("mounted", "Mounted", nil, nil), choice("not mounted", "Not mounted", nil, nil), choice("locked", "Locked", nil, nil) } },
	} }
--: is(M.drives, arranging.Kind)

M.places = { drives = true } --: is(M.places, Set(String))

M.all = { M.programs, M.services, M.sounds, M.drives } --: is(M.all, List(arranging.Kind))
M.every = { arranging.FOLDER, M.programs, M.services, M.sounds, M.drives } --: is(M.every, List(arranging.Kind))

return M
