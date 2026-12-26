-- From lua/printers/printer.lua. Made by tools/watched/write.lua: don't change it here.
local printer = require("printers.printer")
local watching = require("watching")

--: local Watcher = watching.Watcher
-- What each wrapped one was, for when it's given back.
local kinds, M = {}, {}
local Job_originals = weak_map() --: is(Job_originals, Map(printer.Job, printer.Job))
local Printer_originals = weak_map() --: is(Printer_originals, Map(printer.Printer, printer.Printer))

function kinds.Side(watcher)
	--: is(watcher, Watcher)
	return { describe = function(value)
		--: is(value, printer.Side)
		return ('%q'):format(value)
	end, wrap = function(value)
		--: is(value, printer.Side)
		return value
	end, unwrap = function(value)
		--: is(value, printer.Side)
		return value
	end }
end
--: is_function(kinds.Side, { Watcher }, { watching.Kind(printer.Side) })

function kinds.State(watcher)
	--: is(watcher, Watcher)
	return { describe = function(value)
		--: is(value, printer.State)
		return ('%q'):format(value)
	end, wrap = function(value)
		--: is(value, printer.State)
		return value
	end, unwrap = function(value)
		--: is(value, printer.State)
		return value
	end }
end
--: is_function(kinds.State, { Watcher }, { watching.Kind(printer.State) })

function kinds.Paper(watcher)
	--: is(watcher, Watcher)
	local function describe(value)
		--: is(value, printer.Paper)
		return "Paper { name = " .. watching.text(watcher, "Paper.name").describe(value.name) .. ", width_mm = " .. watching.number.describe(value.width_mm) .. ", height_mm = " .. watching.number.describe(value.height_mm) .. ", is_there = " .. watching.optional(watching.boolean).describe(value.is_there) .. " }"
	end
	return { describe = describe, wrap = function(value) return value end, unwrap = function(value) return value end }
end
--: is_function(kinds.Paper, { Watcher }, { watching.Kind(printer.Paper) })

function kinds.Tray(watcher)
	--: is(watcher, Watcher)
	local function describe(value)
		--: is(value, printer.Tray)
		return "Tray { name = " .. watching.text(watcher, "Tray.name").describe(value.name) .. " }"
	end
	return { describe = describe, wrap = function(value) return value end, unwrap = function(value) return value end }
end
--: is_function(kinds.Tray, { Watcher }, { watching.Kind(printer.Tray) })

function kinds.PageRange(watcher)
	--: is(watcher, Watcher)
	local function describe(value)
		--: is(value, printer.PageRange)
		return "PageRange { first = " .. watching.number.describe(value.first) .. ", last = " .. watching.number.describe(value.last) .. " }"
	end
	return { describe = describe, wrap = function(value) return value end, unwrap = function(value) return value end }
end
--: is_function(kinds.PageRange, { Watcher }, { watching.Kind(printer.PageRange) })

function kinds.Choices(watcher)
	--: is(watcher, Watcher)
	local function describe(value)
		--: is(value, printer.Choices)
		return "Choices { most_copies = " .. watching.number.describe(value.most_copies) .. ", sides = " .. watching.list(kinds.Side(watcher)).describe(value.sides) .. ", papers = " .. watching.list(kinds.Paper(watcher)).describe(value.papers) .. ", trays = " .. watching.list(kinds.Tray(watcher)).describe(value.trays) .. ", can_choose_pages = " .. watching.boolean.describe(value.can_choose_pages) .. " }"
	end
	return { describe = describe, wrap = function(value) return value end, unwrap = function(value) return value end }
end
--: is_function(kinds.Choices, { Watcher }, { watching.Kind(printer.Choices) })

function kinds.Pdf(watcher)
	--: is(watcher, Watcher)
	local function describe(value)
		--: is(value, printer.Pdf)
		return "Pdf { title = " .. watching.text(watcher, "Pdf.title").describe(value.title) .. ", content = " .. watching.text(watcher, "Pdf.content").describe(value.content) .. ", copies = " .. watching.optional(watching.number).describe(value.copies) .. ", sides = " .. watching.optional(kinds.Side(watcher)).describe(value.sides) .. ", paper = " .. watching.optional(kinds.Paper(watcher)).describe(value.paper) .. ", tray = " .. watching.optional(kinds.Tray(watcher)).describe(value.tray) .. ", pages = " .. watching.optional(watching.list(kinds.PageRange(watcher))).describe(value.pages) .. " }"
	end
	return { describe = describe, wrap = function(value) return value end, unwrap = function(value) return value end }
end
--: is_function(kinds.Pdf, { Watcher }, { watching.Kind(printer.Pdf) })

function kinds.Job(watcher)
	--: is(watcher, Watcher)
	local function describe(value)
		--: is(value, printer.Job)
		return "Job { title = " .. watching.text(watcher, "Job.title").describe(value.title) .. ", owner_name = " .. watching.optional(watching.text(watcher, "Job.owner_name")).describe(value.owner_name) .. ", state = " .. kinds.State(watcher).describe(value.state) .. " }"
	end
	return { describe = describe, unwrap = function(value)
		--: is(value, printer.Job)
		return Job_originals[value] or value
	end, wrap = function(value)
		--: is(value, printer.Job)
		local function on() return describe(value) end
		local wrapped = {
			title = value.title,
			owner_name = value.owner_name,
			state = value.state,
			cancel = watching.called(watcher, on, "cancel", value.cancel, watching.nothing),
		} --: is(wrapped, printer.Job)
		Job_originals[wrapped] = value
		return wrapped
	end }
end
--: is_function(kinds.Job, { Watcher }, { watching.Kind(printer.Job) })

function kinds.Printer(watcher)
	--: is(watcher, Watcher)
	local function describe()
		return "Printer"
	end
	return { describe = describe, unwrap = function(value)
		--: is(value, printer.Printer)
		return Printer_originals[value] or value
	end, wrap = function(value)
		--: is(value, printer.Printer)
		local function on() return describe() end
		local wrapped = {
			find_choices = watching.called(watcher, on, "find_choices", value.find_choices, kinds.Choices(watcher)),
			print_pdf = watching.called_with(watcher, on, "print_pdf", value.print_pdf, kinds.Pdf(watcher), watching.nothing),
			list_problems = watching.called(watcher, on, "list_problems", value.list_problems, watching.list(watching.text(watcher, "Printer.list_problems"))),
			list_jobs = value.list_jobs and watching.called(watcher, on, "list_jobs", value.list_jobs, watching.list(kinds.Job(watcher))) or nil,
		} --: is(wrapped, printer.Printer)
		Printer_originals[wrapped] = value
		return wrapped
	end }
end
--: is_function(kinds.Printer, { Watcher }, { watching.Kind(printer.Printer) })

function M.Printer(value, watcher)
	--: is(value, printer.Printer)
	--: is(watcher, Watcher)
	return kinds.Printer(watcher).wrap(value)
end
--: is_function(M.Printer, { printer.Printer, Watcher }, { printer.Printer })

-- For the wrappers of interfaces that have these types in them.
M.kinds = kinds

return M
