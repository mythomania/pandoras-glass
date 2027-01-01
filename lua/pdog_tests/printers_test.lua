-- The printer that makes files (lua/printers/pdf_files.lua). Those that have paper need a real one.
local neighbors = require("pdog_tests.neighbors")
local support = ...

-- make(world) -> { printer, printed(): the content of all that has come out, sorted }
local IMPLS, CHECKS = {}, {}
local function pdf(text) return "%PDF-1.4\n% " .. text .. "\n%%EOF\n" end

-- What is in the PDF files of a folder, sorted. A printer can have more in there.
local function contents(path)
	local entries, all = assert(support.files.list_directory(path)), {}
	for _, entry in ipairs(entries) do if entry.name:find("%.pdf$") then all[#all + 1] = support.files.read_file(path .. "/" .. entry.name) end end
	table.sort(all)
	return all
end

function IMPLS.into_a_folder(world)
	local own = world.directory()
	return { printer = require("printers.pdf_files")(world.tools, world.folder(own.path)), printed = function() return contents(own.path) end }
end

function IMPLS.into_a_folder_watched(world)
	local own = IMPLS.into_a_folder(world)
	own.printer = require("printers.printer_observer").Printer(own.printer, world.watcher)
	return own
end

function CHECKS.printing(world, own, eq)
	eq(#world.value(own.printer.list_problems), 0)
	world.value(function(told) return own.printer.print_pdf({ title = "A letter: \"ä/ö\"", content = pdf("one") }, told) end)
	eq(#own.printed(), 1)
	eq(own.printed()[1], pdf("one"))
	-- The same title isn't the same document. And long titles are cut.
	world.value(function(told) return own.printer.print_pdf({ title = "A letter: \"ä/ö\"", content = pdf("two") }, told) end)
	world.value(function(told) return own.printer.print_pdf({ title = ("ä"):rep(300), content = pdf("three") }, told) end)
	world.value(function(told) return own.printer.print_pdf({ title = "", content = pdf("zero") }, told) end)
	eq(table.concat(own.printed()), pdf("one") .. pdf("three") .. pdf("two") .. pdf("zero"))
end
function CHECKS.what_is_no_pdf(world, own, eq)
	eq(world.ask(function(told) return own.printer.print_pdf({ title = "a", content = "a text" }, told) end).discriminator, "failed")
	eq(#own.printed(), 0)
end
-- What it says can be chosen can be, and nothing else.
function CHECKS.choices(world, own, eq)
	local choices, count = world.value(own.printer.find_choices), 0
	local function try(chosen)
		chosen.title, chosen.content = "a", pdf("a")
		return world.ask(function(told) return own.printer.print_pdf(chosen, told) end)
	end
	local last = choices.papers[#choices.papers]
	local other = { name = last and last.name or "A4", width_mm = 1, height_mm = 1 }
	for _, chosen in ipairs({ { copies = choices.most_copies + 1 }, { copies = 0 }, { copies = 1.5 }, { paper = other }, { tray = { name = "nowhere" } }, { pages = {} }, { pages = { { first = 2, last = 1 } } }, { pages = { { first = 1, last = 2 }, { first = 2, last = 3 } } } }) do
		local result = try(chosen)
		eq(result.discriminator, "failed")
	end
	if #choices.sides == 0 then eq(try({ sides = "one side" }).discriminator, "failed") end
	if not choices.can_choose_pages then eq(try({ pages = { { first = 1, last = 1 } } }).discriminator, "failed") end
	eq(#own.printed(), 0)
	local possible = { { copies = choices.most_copies }, { sides = choices.sides[#choices.sides] }, { paper = choices.papers[1] }, { tray = choices.trays[1] } }
	for _, chosen in pairs(possible) do
		eq(try(chosen).discriminator, "done")
		count = count + 1
	end
	eq(#own.printed(), count)
end
function CHECKS.stopping(world, own, eq)
	local result
	local running = own.printer.print_pdf({ title = "a", content = pdf("a") }, function(told) result = told end)
	eq(result, nil)
	running.cancel()
	running.cancel()
	world.run(function() return result end)
	eq(result.discriminator, "stopped")
	eq(#own.printed(), 0)
	-- It's fit for the next.
	world.value(function(told) return own.printer.print_pdf({ title = "b", content = pdf("b") }, told) end)
end

local tests = neighbors.each(support, IMPLS, CHECKS)

function tests.into_a_folder_that_is_gone()
	local world = neighbors.new(support)
	local printer = require("printers.pdf_files")(world.tools, world.folder(world.home .. "/nowhere"))
	support.eq(world.ask(function(told) return printer.print_pdf({ title = "a", content = pdf("a") }, told) end).discriminator, "failed")
	support.eq(world.ask(printer.list_problems).discriminator, "failed")
	world.close()
end
return tests
