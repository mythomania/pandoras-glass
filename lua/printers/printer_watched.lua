-- From lua/printers/printer.lua. Made by tools/watched/write.lua: don't change it here.
local printer = require("printers.printer")
local watching = require("watching")

--: local Watcher = watching.Watcher
local kinds, M = {}, {}

function kinds.Document(watcher)
	--: is(watcher, Watcher)
	local function describe(value)
		--: is(value, printer.Document)
		return "Document { " .. "title = " .. watching.text.describe(value.title) .. ", pdf = " .. watching.text.describe(value.pdf) .. " }"
	end
	return { describe = describe, wrap = function(value)
		return value
	end }
end
--: is_function(kinds.Document, { Watcher }, { watching.Kind(printer.Document) })

function kinds.Printer(watcher)
	--: is(watcher, Watcher)
	local function describe()
		return "Printer"
	end
	return { describe = describe, wrap = function(value)
		--: is(value, printer.Printer)
		local function on() return describe() end
		return {
			print_pdf = watching.called_with(watcher, on, "print_pdf", value.print_pdf, kinds.Document(watcher), watching.nothing),
			list_problems = watching.called(watcher, on, "list_problems", value.list_problems, watching.list(watching.text)),
		}
	end }
end
--: is_function(kinds.Printer, { Watcher }, { watching.Kind(printer.Printer) })

function M.Printer(value, watcher)
	--: is(value, printer.Printer)
	--: is(watcher, Watcher)
	return kinds.Printer(watcher).wrap(value)
end
--: is_function(M.Printer, { printer.Printer, Watcher }, { printer.Printer })

return M
