-- The lists that aren't folders (docs/lists.md): this and everything.starting.ways are the places that know which there are. Each has an address, a line in `begins` that hands out
-- its listing (finding.listing), and an action that opens it. Its Way is in everything.starting.ways, what it shows in everything.list_kinds, and its types are among those of everything.start.
--
--   lists({ sys, interval_ms, open, reach, shipped, written }) -> { begins, tools, sources }. interval_ms(): between two times of looking, for those that measure.
--     open(at, title): shows what is at an address. shipped: everything.shipped. written(name, value): as everything.words writes a value
--     begins: by address, as web.reaching has them. tools: actions that need no window, by the ids that everything.shipped has
--     sources: of the search window (everything.sources), one for each list that shipped.sources names by the list's address: its rows, found by their names
local PROGRAMS = "programs"

return function(o)
	local begins, tools, sources = {}, {}, {}
	-- list(told): the listing's. said: what one row is. shows: the parts that tell rows with the same name apart.
	local function add_source(at, kind, said, shows, list)
		local named = o.shipped.sources[at]
		if not named then return end
		local rows_at = o.reach.way_of(at, "list", nil) .. "/"
		sources[#sources + 1] = require("everything.listing_source")({ id = at, label = named.label, scope = named.scope, said = said, kind = kind, shows = shows, written = o.written, list = list,
			row_of = function(row) return row end, at_of = function(key) return rows_at .. key end, open = o.open })
	end
	local rows = o.sys.process_rows
	if rows then
		-- Made when it's first asked for, as it opens files of its own.
		local listing
		local function programs()
			listing = listing or rows(o.interval_ms)
			return listing
		end
		begins[PROGRAMS] = function(side) return require("running.program_rows_carried").Listing(side).write(programs(), PROGRAMS) end
		tools[#tools + 1] = { id = "running_programs", run = function() o.open(PROGRAMS, "Running programs") end }
		add_source(PROGRAMS, require("everything.list_kinds").programs, "Running program", { "process_number" }, function(told) return programs().list(told) end)
	end
	return { begins = begins, tools = tools, sources = sources }
end
