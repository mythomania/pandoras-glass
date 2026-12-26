-- Logs that are made up: a journal that systemd-journal-remote wrote and the real journalctl reads, and files as syslog daemons write them. Never the journal of this computer.
local local_times = require("schedules.local_times")
local neighbors = require("neighbors")
local results = require("results")
local support = ...
local IMPLS, CHECKS = {}, {}

-- Melbourne, whose clocks change: only the rule, without any times
local ZONE = assert(local_times("TZif2" .. ("\0"):rep(15 + 16) .. "\0\0\0\1\0\0\0\1" .. ("\0"):rep(7) .. "TZif2" .. ("\0"):rep(15 + 16) .. "\0\0\0\1\0\0\0\1" .. ("\0"):rep(7) .. "\nAEST-10AEDT,M10.1.0,M4.1.0/3\n"))

function IMPLS.journal(world)
	local remote, own, count = world.need("systemd-journal-remote", "JOURNAL_REMOTE"), world.directory(), 0
	local program = assert(world.commands.open(world.need("journalctl", "JOURNALCTL")))
	local journal = require("logs.journal").new({ tools = world.tools, program = program, place = world.commands.place(world.home, "write"), environment = {}, directory = world.commands.place(own.path, "read") })
	local writing = world.directory()
	return { has_severity = true, log = journal.log, write = function(entries)
		local lines = {}
		for i, one in ipairs(entries) do
			lines[i] = ("__REALTIME_TIMESTAMP=%d000000\n__MONOTONIC_TIMESTAMP=%d000000\n_BOOT_ID=0123456789abcdef0123456789abcdef\nPRIORITY=%d\nSYSLOG_IDENTIFIER=%s\n_PID=%d\nMADE_UP=yes\nMESSAGE=%s\n\n"):format(one.at, one.at % 1000000, one.priority, one.name, one.process, one.text)
		end
		count = count + 1
		writing.write("entries" .. count, table.concat(lines))
		assert(support.run(60, remote, "-o", own.path .. "/" .. count .. ".journal", writing.path .. "/entries" .. count))
	end }
end

-- spread: whether the first half goes into older files
local function file(world, line_of, has_severity, spread)
	local own, content = world.directory(), ""
	own.write("made.log", "")
	own.write("made.logger", "not one of them\n")
	return { own = own, has_severity = has_severity, log = require("logs.syslog_files")({ tools = world.tools, folder = world.folder(own.path), name = "made.log", zone = ZONE, decompress = require("inflate")(support.memory).decompress }), write = function(entries)
		local lines = {}
		for i, one in ipairs(entries) do lines[i] = line_of(one) .. "\n" end
		if spread and content == "" and #lines > 8 then
			local half, quarter = math.floor(#lines / 2), math.floor(#lines / 4)
			own.write("made.log.2", table.concat(lines, "", 1, quarter))
			assert(support.run(60, "gzip", own.path .. "/made.log.2"))
			own.write("made.log.1", table.concat(lines, "", quarter + 1, half))
			content = table.concat(lines, "", half + 1)
		else content = content .. table.concat(lines) end
		own.write("made.log", content)
	end }
end
local function shown(at, format)
	local date = ZONE.date(at)
	return format:format(date.year, date.month, date.day, date.hour, date.minute, date.second)
end
local MONTHS = { "Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec" }
local function plain(one)
	local date = ZONE.date(one.at)
	return ("%s %2d %02d:%02d:%02d made-up %s[%d]: %s"):format(MONTHS[date.month], date.day, date.hour, date.minute, date.second, one.name, one.process, one.text)
end
function IMPLS.syslog_lines(world) return file(world, plain, false, false) end
function IMPLS.syslog_lines_in_several_files(world) return file(world, plain, false, true) end
function IMPLS.syslog_lines_with_whole_times(world)
	return file(world, function(one)
		local ahead = ZONE.offset_seconds(one.at) / 3600
		return shown(one.at, "%04d-%02d-%02dT%02d:%02d:%02d") .. (".000000+%02d:00 made-up %s[%d]: %s"):format(ahead, one.name, one.process, one.text)
	end, false, true)
end
function IMPLS.syslog_lines_of_rfc_5424(world)
	return file(world, function(one) return ("<%d>1 %s made-up %s %d - [made@1 up=\"y\\\"e\\]s\"][b] %s"):format(8 + one.priority, shown(one.at - ZONE.offset_seconds(one.at), "%04d-%02d-%02dT%02d:%02d:%02dZ"), one.name, one.process, one.text) end, true, false)
end
function IMPLS.journal_watched(world)
	local own = IMPLS.journal(world)
	own.log = require("logs.log_watched").Log(own.log, world.watcher)
	return own
end

local NAMES = { "one", "two", "three" }
local function make(world, own, count)
	local entries, last = {}, math.floor(world.tools.unix_time()) - 5000
	for i = 1, count do entries[i] = { at = last - (count - i) * 7, name = NAMES[i % 3 + 1], process = 100 + i, priority = i % 8, text = "Entry " .. i .. (i % 50 == 0 and " Has It \\E [all] 100%" or "") } end
	own.write(entries)
	return entries
end
local function find(world, own, query) return world.value(function(told) return results.list_all(function(part) return own.log.find(query, part) end, told) end) end
local function newest_first(entries, fits)
	local wanted = {}
	for i = #entries, 1, -1 do if fits(entries[i]) then wanted[#wanted + 1] = entries[i].text end end
	return wanted
end
local function same(eq, found, wanted)
	eq(#found, #wanted)
	for i, one in ipairs(wanted) do eq(found[i].text, one) end
end

function CHECKS.finding_all(world, own, eq)
	local entries = make(world, own, 450)
	local found = find(world, own, {})
	same(eq, found, newest_first(entries, function() return true end))
	for i, one in ipairs(found) do
		local wanted = entries[#entries + 1 - i]
		eq(one.at_unix_seconds, wanted.at)
		eq(one.program_name, wanted.name)
		eq(one.process_number, wanted.process)
	end
	local part = world.value(function(told) return own.log.find({}, told) end)
	assert(#part.items < 450 and part.list_more)
end

function CHECKS.finding_some(world, own, eq)
	local entries = make(world, own, 450)
	same(eq, find(world, own, { program_name = "two" }), newest_first(entries, function(one) return one.name == "two" end))
	same(eq, find(world, own, { words = "has it \\e [ALL] 100%" }), newest_first(entries, function(one) return one.text:find("Has It", 1, true) end))
	same(eq, find(world, own, { words = "nobody wrote this" }), {})
	local from, to = entries[100].at, entries[430].at
	same(eq, find(world, own, { from_unix_seconds = from, to_unix_seconds = to }), newest_first(entries, function(one) return one.at >= from and one.at <= to end))
	same(eq, find(world, own, { from_unix_seconds = from, to_unix_seconds = to, program_name = "one", words = "entry 2" }), newest_first(entries, function(one) return one.at >= from and one.at <= to and one.name == "one" and one.text:find("Entry 2", 1, true) end))
	same(eq, find(world, own, { least = "warning" }), newest_first(entries, function(one) return own.has_severity and one.priority <= 4 end))
	same(eq, find(world, own, { least = "critical" }), newest_first(entries, function(one) return own.has_severity and one.priority <= 2 end))
end

function CHECKS.following_a_log(world, own, eq)
	make(world, own, 9)
	local heard = {}
	local running = own.log.follow({ started = function(gap) heard[#heard + 1] = "started " .. tostring(gap.can_have_missed_some) end, heard = function(one) heard[#heard + 1] = one.text end, interrupted = function(why) heard[#heard + 1] = "interrupted " .. why end })
	world.run(function() return heard[1] end)
	local now = math.floor(world.tools.unix_time())
	local function entry(text) return { at = now, name = "one", process = 5, priority = 3, text = text } end
	own.write({ entry("the first") })
	world.run(function() return #heard >= 2 end)
	own.write({ entry("the second"), entry("the third") })
	world.run(function() return #heard >= 4 end)
	running.stop()
	eq(table.concat(heard, ", "), "started false, the first, the second, the third")
end

local tests = neighbors.each(support, IMPLS, CHECKS)

local function with(f)
	return function()
		local world = neighbors.new(support)
		local ok, why = xpcall(function() f(world) end, function(e) return type(e) == "table" and e or support.traceback(e) end)
		world.close()
		if not ok then error(why, 0) end
	end
end

tests.years_that_no_line_says = with(function(world)
	local own = file(world, plain, false, false)
	local now = ZONE.date(world.tools.unix_time())
	own.own.write("made.log", "Mar  3 00:00:01 made-up a: older\nFeb 29 10:00:00 made-up a: leap\nDec 31 23:59:59 made-up a: old\nJan  1 00:00:00 made-up a: new\n and more of it\n\nkernel line\n")
	local found = find(world, own, {})
	support.eq(#found, 4)
	support.eq(found[1].text, "new\n and more of it\n\nkernel line")
	support.eq(ZONE.date(found[1].at_unix_seconds).year, now.year)
	support.eq(ZONE.date(found[2].at_unix_seconds).year, now.year - 1)
	local leap = ZONE.date(found[3].at_unix_seconds)
	support.eq(leap.year % 4 .. " " .. leap.month .. " " .. leap.day, "0 2 29")
	support.eq(ZONE.date(found[4].at_unix_seconds).year, leap.year - 1)
end)

tests.what_rfc_5424_says_besides = with(function(world)
	local own = file(world, plain, false, false)
	own.own.write("made.log", '<165>1 2003-10-11T22:14:15.5Z host.example evntslog - ID47 [a@1 iut="3" q="a \\"b\\" \\] c"][b@2] \239\187\191An event [1]\n<11>1 2003-10-11T22:14:16Z - - - - -\n')
	local found = find(world, own, {})
	support.eq(found[1].text, "")
	support.eq(found[1].severity, "error")
	support.eq(found[1].program_name, nil)
	support.eq(found[2].text, "An event [1]")
	support.eq(found[2].at_unix_seconds, 1065910455.5)
	support.eq(found[2].severity, "notice")
	local fields = {}
	for i, one in ipairs(found[2].fields) do fields[i] = one.name .. "=" .. one.content end
	support.eq(table.concat(fields, "; "), 'facility=20; host=host.example; message id=ID47; a@1 iut=3; a@1 q=a "b" ] c')
end)

tests.a_file_that_becomes_an_older_one = with(function(world)
	local own = file(world, plain, false, false)
	local entries = make(world, own, 450)
	local first = world.value(function(told) return own.log.find({}, told) end)
	local heard = {}
	local running = own.log.follow({ started = function() heard[#heard + 1] = "started" end, heard = function(one) heard[#heard + 1] = one.text end, interrupted = function(why) heard[#heard + 1] = why end })
	world.run(function() return heard[1] end)
	local now = math.floor(world.tools.unix_time())
	local function line(text) return plain({ at = now, name = "one", process = 5, text = text }) .. "\n" end
	-- Written just before it's moved, without a moment between.
	assert(support.run(60, "sh", "-c", 'printf "%s" "$2" >> "$1/made.log" && mv "$1/made.log" "$1/made.log.1" && printf "%s" "$3" > "$1/made.log"', "sh", own.own.path, line("last"), line("next")))
	world.run(function() return #heard >= 3 end, function() return table.concat(heard, ", ") end)
	support.eq(table.concat(heard, ", "), "started, last, next")
	running.stop()
	-- What was begun before goes on where it was.
	local all = first.items
	local more = first.list_more
	while more do
		local part = world.value(more)
		for _, one in ipairs(part.items) do all[#all + 1] = one end
		more = part.list_more
	end
	same(support.eq, all, newest_first(entries, function() return true end))
end)

return tests
