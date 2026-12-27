-- The lists that aren't folders (docs/lists.md): this and everything.starting.ways are the places that know which there are. Each has an address, a line in `begins` that hands out
-- its listing (finding.listing), and an action that opens it. Its Way is in everything.starting.ways, what it shows in everything.list_kinds, and its types are among those of everything.start.
--
--   lists({ sys, interval_ms, open }) -> { begins, tools }. interval_ms(): between two times of looking, for those that measure. open(at, title): shows what is at an address
--     begins: by address, as web.reaching has them. tools: actions that need no window, by the ids that everything.shipped has
local PROGRAMS = "programs"

return function(o)
	local begins, tools = {}, {}
	local rows = o.sys.process_rows
	if rows then
		-- Made when it's first asked for, as it opens files of its own.
		local listing
		begins[PROGRAMS] = function(side)
			listing = listing or rows(o.interval_ms)
			return require("running.program_rows_carried").Listing(side).write(listing, PROGRAMS)
		end
		tools[#tools + 1] = { id = "running_programs", run = function() o.open(PROGRAMS, "Running programs") end }
	end
	return { begins = begins, tools = tools }
end
