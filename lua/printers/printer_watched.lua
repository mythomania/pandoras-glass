-- From lua/printers/printer.lua. Made by tools/watched/write.lua: don't change it here.
local printer = require("printers.printer")
local watching = require("watching")

--: local Watcher = watching.Watcher
-- What each wrapped one was, for when it's given back.
local kinds, M = {}, {}
local Printer_originals = weak_map() --: is(Printer_originals, Map(printer.Printer, printer.Printer))

function kinds.Document(watcher)
	--: is(watcher, Watcher)
	local function describe(value)
		--: is(value, printer.Document)
		return "Document { title = " .. watching.text(watcher, "Document.title").describe(value.title) .. ", pdf = " .. watching.text(watcher, "Document.pdf").describe(value.pdf) .. " }"
	end
	return { describe = describe, wrap = function(value) return value end, unwrap = function(value) return value end }
end
--: is_function(kinds.Document, { Watcher }, { watching.Kind(printer.Document) })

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
			print_pdf = watching.called_with(watcher, on, "print_pdf", value.print_pdf, kinds.Document(watcher), watching.nothing),
			list_problems = watching.called(watcher, on, "list_problems", value.list_problems, watching.list(watching.text(watcher, "Printer.list_problems"))),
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

return M
