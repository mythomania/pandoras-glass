-- The printers: the same tests for each impl of lua/printers/printer.lua. IPPEVEPRINTER says where the printer of CUPS that has no paper is, which
-- goes on only with the system bus of D-Bus.
local http = require("net.http")
local neighbors = require("neighbors")
local support = ...

-- make(world) -> { printer, printed(): the content of all that has come out, sorted }
local IMPLS, CHECKS, tests = {}, {}, nil
local function pdf(text) return "%PDF-1.4\n% " .. text .. "\n%%EOF\n" end

-- What is in the PDF files of a folder, sorted. A printer can have more in there.
local function contents(path)
	local entries, all = assert(support.files.list(path)), {}
	for _, entry in ipairs(entries) do if entry.name:find("%.pdf$") then all[#all + 1] = support.files.read_file(path .. "/" .. entry.name) end end
	table.sort(all)
	return all
end

local function start(world)
	local path, spool, port = world.need("ippeveprinter", "IPPEVEPRINTER"), world.directory(), world.port()
	local server = world.serve(path, { "-k", "-d", spool.path, "-p", tostring(port), "-n", "localhost", "-r", "off", "-c", world.need("cat", "CAT"), "-f", "application/pdf", "Made up" }, nil, port)
	local ipp = require("net.ipp")
	local registry = ipp.read((assert(support.files.read_file("data/net/ipp.txt"))))
	local reach, cut, mend = world.breakable(world.to(port))
	local connection, why = nil, nil
	ipp.connect(world.tools, reach, registry, { path = "/ipp/print", uri = "ipp://localhost:" .. port .. "/ipp/print", user = "somebody" }, function(own, reason) connection, why = own, reason end)
	world.run(function() return connection or why end)
	assert(connection, why)
	-- How often each operation was answered.
	local answered, own = { ["Print-Job"] = 0, ["Cancel-Job"] = 0 }, nil
	local watched = { about = connection.about, call = function(name, arguments, hearing)
		return connection.call(name, arguments, { ended = function(outcome)
			if outcome.is == "answer" and answered[name] then answered[name] = answered[name] + 1 end
			hearing.ended(outcome)
		end })
	end }
	own = { printer = require("printers.ipp")(world.tools, watched), answered = answered, printed = function() return contents(spool.path) end, server = server, cut = cut, mend = mend,
		-- What is in its trays, as its own page sets it. One that is known to be empty is enough for it to say that there is no paper.
		load = function(sheets)
			local ending
			http.ask(world.tools, world.to(port), { method = "GET", target = "/media?size1=na_letter_8.5x11in&type1=stationery&level1=" .. sheets .. "&size3=&type3=&level3=" .. (sheets == 0 and 0 or -2), headers = {}, body = "" },
				{ head = function() end, body = function() end, ended = function(own) ending = own end })
			world.run(function() return ending end)
			assert(ending.is == "whole", ending.why)
		end }
	-- It takes the documents, but does nothing with them until it's let go.
	function own.hold() own.load(0) end
	function own.let_go()
		world.run(function() return answered["Cancel-Job"] == 1 end)
		own.load(50)
	end
	return own
end
IMPLS.on_ipp = start
function IMPLS.into_a_folder(world)
	local own = world.directory()
	return { printer = require("printers.pdf_files")(world.tools, world.folder(own.path)), printed = function() return contents(own.path) end, path = own.path }
end

function IMPLS.into_a_folder_watched(world)
	local own = IMPLS.into_a_folder(world)
	own.printer = require("printers.printer_watched").Printer(own.printer, world.watcher)
	return own
end

function CHECKS.printing(world, own, eq)
	eq(#world.value(own.printer.list_problems), 0)
	world.value(function(told) return own.printer.print_pdf({ title = "A letter: \"ä/ö\"", pdf = pdf("one") }, told) end)
	eq(#own.printed(), 1)
	eq(own.printed()[1], pdf("one"))
	-- The same title isn't the same document. And long titles are cut.
	world.value(function(told) return own.printer.print_pdf({ title = "A letter: \"ä/ö\"", pdf = pdf("two") }, told) end)
	world.value(function(told) return own.printer.print_pdf({ title = ("ä"):rep(300), pdf = pdf("three") }, told) end)
	world.value(function(told) return own.printer.print_pdf({ title = "", pdf = pdf("zero") }, told) end)
	eq(table.concat(own.printed()), pdf("one") .. pdf("three") .. pdf("two") .. pdf("zero"))
end
function CHECKS.what_is_no_pdf(world, own, eq)
	eq(world.ask(function(told) return own.printer.print_pdf({ title = "a", pdf = "a text" }, told) end).is, "failed")
	eq(#own.printed(), 0)
end
function CHECKS.stopping(world, own, eq)
	if own.hold then own.hold() end
	local result
	local running = own.printer.print_pdf({ title = "a", pdf = pdf("a") }, function(told) result = told end)
	running.stop()
	running.stop()
	eq(result, nil)
	if own.let_go then own.let_go() end
	world.run(function() return result end)
	eq(result.is, "stopped")
	-- It's fit for the next.
	world.value(function(told) return own.printer.print_pdf({ title = "b", pdf = pdf("b") }, told) end)
end

tests = neighbors.each(support, IMPLS, CHECKS)

-- What only one with paper has.
local PAPER = {}
function PAPER.without_paper(world, own, eq)
	own.load(0)
	local result
	local running = own.printer.print_pdf({ title = "a", pdf = pdf("a") }, function(told) result = told end)
	local problems
	world.run(function()
		if not problems then
			problems = false
			own.printer.list_problems(function(told) problems = told.is == "done" and #told.value > 0 and table.concat(told.value, ", ") or nil end)
		end
		return problems
	end)
	assert(problems:find("media empty", 1, true), problems)
	eq(result, nil)
	own.load(50)
	world.run(function() return result end)
	eq(result.is, "done")
	eq(#world.value(own.printer.list_problems), 0)
	-- And one that waits for paper can be taken back.
	own.load(0)
	result = nil
	running = own.printer.print_pdf({ title = "b", pdf = pdf("b") }, function(told) result = told end)
	world.run(function() return own.answered["Print-Job"] == 2 end)
	eq(result, nil)
	running.stop()
	own.let_go()
	world.run(function() return result end)
	eq(result.is, "stopped")
end
function PAPER.interruptions(world, own, eq)
	own.load(0)
	local result
	own.printer.print_pdf({ title = "a", pdf = pdf("a") }, function(told) result = told end)
	world.run(function() return own.answered["Print-Job"] == 1 end)
	own.cut()
	local is_over = false
	world.tools.wake(function() is_over = true end, world.tools.now_ms() + 1500)
	world.run(function() return is_over end)
	eq(result, nil)
	eq(world.ask(own.printer.list_problems).is, "not now")
	eq(world.ask(function(told) return own.printer.print_pdf({ title = "b", pdf = pdf("b") }, told) end).is, "not now")
	own.mend()
	own.load(50)
	world.run(function() return result end)
	eq(result.is, "done")
	-- One that was switched off and on doesn't know it any more.
	own.load(0)
	result = nil
	own.printer.print_pdf({ title = "c", pdf = pdf("c") }, function(told) result = told end)
	world.run(function() return own.answered["Print-Job"] == 2 end)
	own.server.stop()
	own.server.start()
	world.run(function() return result end)
	eq(result.is, "unclear")
end
for name, test in pairs(neighbors.each(support, { on_ipp = start }, PAPER)) do tests[name] = test end

function tests.into_a_folder_that_is_gone()
	local world = neighbors.new(support)
	local printer = require("printers.pdf_files")(world.tools, world.folder(world.home .. "/nowhere"))
	support.eq(world.ask(function(told) return printer.print_pdf({ title = "a", pdf = pdf("a") }, told) end).is, "failed")
	support.eq(world.ask(printer.list_problems).is, "failed")
	world.close()
end
return tests
