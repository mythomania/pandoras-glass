-- The printers: the same tests for each impl of lua/printers/printer.lua. IPPEVEPRINTER says where the printer of CUPS that has no paper is, which
-- goes on only with the system bus of D-Bus.
local http = require("net.http")
local neighbors = require("neighbors")
local support = ...

-- make(world) -> { printer, can: which functions it has that not all have, printed(): the content of all that has come out, sorted }
local IMPLS, CHECKS, tests = {}, {}, nil
local function pdf(text) return "%PDF-1.4\n% " .. text .. "\n%%EOF\n" end

-- What is in the PDF files of a folder, sorted. A printer can have more in there.
local function contents(path)
	local entries, all = assert(support.files.list(path)), {}
	for _, entry in ipairs(entries) do if entry.name:find("%.pdf$") then all[#all + 1] = support.files.read_file(path .. "/" .. entry.name) end end
	table.sort(all)
	return all
end

-- command: what it runs with the path of each document, instead of cat.
local function start(world, command)
	local path, spool, port = world.need("ippeveprinter", "IPPEVEPRINTER"), world.directory(), world.port()
	local server = world.serve(path, { "-k", "-2", "-d", spool.path, "-p", tostring(port), "-n", "localhost", "-r", "off", "-c", command or world.need("cat", "CAT"), "-f", "application/pdf", "Made up" }, nil, port)
	local ipp = require("net.ipp")
	local registry = ipp.read((assert(support.files.read_file("data/net/ipp.txt"))))
	local reach, cut, mend = world.breakable(world.to(port))
	local connection, why = nil, nil
	ipp.connect(world.tools, reach, registry, { path = "/ipp/print", uri = "ipp://localhost:" .. port .. "/ipp/print", user = "somebody" }, function(own, reason) connection, why = own, reason end)
	world.run(function() return connection or why end)
	assert(connection, why)
	-- How often each operation was answered.
	local asked, answered, own = {}, { ["Print-Job"] = 0, ["Cancel-Job"] = 0 }, nil
	local watched = { about = connection.about, call = function(name, arguments, hearing)
		asked[name] = true
		return connection.call(name, arguments, { ended = function(outcome)
			if outcome.is == "answer" and answered[name] then answered[name] = answered[name] + 1 end
			hearing.ended(outcome)
		end })
	end }
	own = { printer = require("printers.ipp")(world.tools, watched), can = "list_jobs", connection = connection, asked = asked, answered = answered, printed = function() return contents(spool.path) end, server = server, cut = cut, mend = mend,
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
function IMPLS.on_ipp(world) return start(world) end
function IMPLS.on_ipp_watched(world)
	local own = start(world)
	own.printer = require("printers.printer_watched").Printer(own.printer, world.watcher)
	return own
end
function IMPLS.into_a_folder(world)
	local own = world.directory()
	return { printer = require("printers.pdf_files")(world.tools, world.folder(own.path)), can = "", printed = function() return contents(own.path) end, path = own.path }
end

function IMPLS.into_a_folder_watched(world)
	local own = IMPLS.into_a_folder(world)
	own.printer = require("printers.printer_watched").Printer(own.printer, world.watcher)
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
	eq(world.ask(function(told) return own.printer.print_pdf({ title = "a", content = "a text" }, told) end).is, "failed")
	eq(#own.printed(), 0)
end
function CHECKS.what_there_is(world, own, eq)
	eq(own.printer.list_jobs and "list_jobs" or "", own.can)
	if own.printer.list_jobs then eq(#world.value(own.printer.list_jobs), 0) end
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
		eq(result.is, "failed")
	end
	if #choices.sides == 0 then eq(try({ sides = "one side" }).is, "failed") end
	if not choices.can_choose_pages then eq(try({ pages = { { first = 1, last = 1 } } }).is, "failed") end
	eq(#own.printed(), 0)
	local possible = { { copies = choices.most_copies }, { sides = choices.sides[#choices.sides] }, { paper = choices.papers[1] }, { tray = choices.trays[1] } }
	for _, chosen in pairs(possible) do
		eq(try(chosen).is, "done")
		count = count + 1
	end
	eq(#own.printed(), count)
end
function CHECKS.stopping(world, own, eq)
	local result
	local running = own.printer.print_pdf({ title = "a", content = pdf("a") }, function(told) result = told end)
	eq(result, nil)
	running.stop()
	running.stop()
	world.run(function() return result end)
	eq(result.is, "stopped")
	eq(#own.printed(), 0)
	-- It's fit for the next.
	world.value(function(told) return own.printer.print_pdf({ title = "b", content = pdf("b") }, told) end)
end

tests = neighbors.each(support, IMPLS, CHECKS)

-- What only one with paper has.
local PAPER = {}
function PAPER.without_paper(world, own, eq)
	own.load(0)
	local result
	local running = own.printer.print_pdf({ title = "a", content = pdf("a") }, function(told) result = told end)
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
	running = own.printer.print_pdf({ title = "b", content = pdf("b") }, function(told) result = told end)
	world.run(function() return own.answered["Print-Job"] == 2 end)
	eq(result, nil)
	running.stop()
	own.let_go()
	world.run(function() return result end)
	eq(result.is, "stopped")
end
-- What the printer itself says it was asked for.
function PAPER.what_reaches_it(world, own, eq)
	local choices = world.value(own.printer.find_choices)
	eq(table.concat(choices.sides, "; "), "one side; both sides, turned at the long edge; both sides, turned at the short edge")
	eq(choices.can_choose_pages, true)
	eq(choices.most_copies, 999)
	local a4, letter, tray
	for _, one in ipairs(choices.papers) do
		if one.name == "A4" then a4 = one elseif one.name == "letter" then letter = one end
	end
	for _, one in ipairs(choices.trays) do if one.name == "by pass tray" then tray = one end end
	eq(a4.width_mm .. " " .. a4.height_mm .. " " .. tostring(a4.is_there), "210 297 false")
	eq(letter.width_mm .. " " .. letter.height_mm .. " " .. tostring(letter.is_there), "215.9 279.4 true")
	local function about(id)
		local outcome
		own.connection.call("Get-Job-Attributes", { ["job-id"] = id }, { ended = function(ending) outcome = ending end })
		world.run(function() return outcome end)
		return outcome.value.fields["job-attributes"].items[1].fields
	end
	world.value(function(told) return own.printer.print_pdf({ title = "a", content = pdf("a"), copies = 3, sides = "both sides, turned at the short edge", paper = letter, pages = { { first = 1, last = 2 }, { first = 5, last = 5 } } }, told) end)
	local job = about(1)
	eq(job.copies, 3)
	eq(job.sides, "two-sided-short-edge")
	eq(job.media, "na_letter_8.5x11in")
	eq(#job["page-ranges"].items, 2)
	eq(job["page-ranges"].items[2].fields.from .. "-" .. job["page-ranges"].items[2].fields.to, "5-5")
	world.value(function(told) return own.printer.print_pdf({ title = "b", content = pdf("b"), paper = letter, tray = tray }, told) end)
	job = about(2)
	eq(job["media-col"].fields["media-source"], "by-pass-tray")
	eq(job["media-col"].fields["media-size"].fields["x-dimension"], 21590)
	eq(job.media, nil)
	eq(job.copies, nil)
end
function PAPER.jobs(world, own, eq)
	own.hold()
	local result
	own.printer.print_pdf({ title = "a letter", content = pdf("a") }, function(told) result = told end)
	world.run(function() return own.answered["Print-Job"] == 1 end)
	local jobs = world.value(own.printer.list_jobs)
	eq(#jobs, 1)
	eq(jobs[1].title .. " " .. jobs[1].owner_name, "a letter somebody")
	assert(jobs[1].state == "printing" or jobs[1].state == "stopped" or jobs[1].state == "waiting", jobs[1].state)
	eq(result, nil)
	world.value(jobs[1].cancel)
	own.let_go()
	world.run(function() return result end)
	-- Whoever printed it didn't stop it.
	eq(result.is, "failed")
	eq(#world.value(own.printer.list_jobs), 0)
	eq(world.ask(jobs[1].cancel).is, "failed")
end
-- It has the document, or gets it just now, but hasn't said yet what it calls the job.
function PAPER.stopping_while_it_is_on_its_way(world, own, eq)
	own.hold()
	local result
	local running = own.printer.print_pdf({ title = "a", content = pdf("a") }, function(told) result = told end)
	world.run(function() return own.asked["Print-Job"] end)
	eq(own.answered["Print-Job"], 0)
	running.stop()
	eq(result, nil)
	own.let_go()
	world.run(function() return result end)
	eq(result.is, "stopped")
end
function PAPER.interruptions(world, own, eq)
	own.load(0)
	local result
	own.printer.print_pdf({ title = "a", content = pdf("a") }, function(told) result = told end)
	world.run(function() return own.answered["Print-Job"] == 1 end)
	own.cut()
	local is_over = false
	world.tools.wake(function() is_over = true end, world.tools.now_ms() + 1500)
	world.run(function() return is_over end)
	eq(result, nil)
	eq(world.ask(own.printer.list_problems).is, "not now")
	eq(world.ask(function(told) return own.printer.print_pdf({ title = "b", content = pdf("b") }, told) end).is, "not now")
	own.mend()
	own.load(50)
	world.run(function() return result end)
	eq(result.is, "done")
	-- One that was switched off and on doesn't know it any more.
	own.load(0)
	result = nil
	own.printer.print_pdf({ title = "c", content = pdf("c") }, function(told) result = told end)
	world.run(function() return own.answered["Print-Job"] == 2 end)
	own.server.stop()
	own.server.start()
	world.run(function() return result end)
	eq(result.is, "unclear")
end
for name, test in pairs(neighbors.each(support, { on_ipp = IMPLS.on_ipp }, PAPER)) do tests[name] = test end

function tests.progress_on_ipp()
	local world = neighbors.new(support)
	local command = world.directory().path .. "/print"
	assert(support.files.replace_file(command, "#!/bin/sh\necho 'ATTR: job-impressions=3 job-impressions-completed=2' >&2\nexec " .. world.need("cat", "CAT") .. ' "$1"\n'))
	assert(support.files.set_rights(command, 448)) -- 0700
	local own, told, heard = start(world, command), nil, {}
	local running = own.printer.print_pdf({ title = "a", content = pdf("a") }, function(result) told = result end)
	running.follow_progress(function(progress) heard[#heard + 1] = progress.done .. " of " .. tostring(progress.total) .. " " .. progress.unit end)
	world.run(function() return told end)
	support.eq(told.is, "done")
	support.eq(heard[#heard], "2 of 3 pages")
	world.close()
end
function tests.into_a_folder_that_is_gone()
	local world = neighbors.new(support)
	local printer = require("printers.pdf_files")(world.tools, world.folder(world.home .. "/nowhere"))
	support.eq(world.ask(function(told) return printer.print_pdf({ title = "a", content = pdf("a") }, told) end).is, "failed")
	support.eq(world.ask(printer.list_problems).is, "failed")
	world.close()
end
return tests
