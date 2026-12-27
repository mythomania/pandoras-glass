-- The kinds of lists that aren't folders, as data (everything.arranging's Kind): what each can show, be sorted by and be filtered by. The id of a part is the name of the property
-- that it shows (running.program_rows), and its name ends as everything.words writes its values.
--
--   list_kinds.programs: what runs. list_kinds.all: all of them. list_kinds.every: those and folders (arranging.FOLDER): every kind of list that the settings have a table for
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

M.all = { M.programs } --: is(M.all, List(arranging.Kind))
M.every = { arranging.FOLDER, M.programs } --: is(M.every, List(arranging.Kind))

return M
