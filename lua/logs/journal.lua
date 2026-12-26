-- The journal of systemd, read by its journalctl.
--
--   journal.new({ tools, program, place, environment, directory }) -> a Journal. program: journalctl, as linux.commands opens it. place: where to run it. directory: with the journal, or nil for
--     that of the computer: whoever runs this sees of it what they may, and the rest is missing without a word
--   Journal: log: a logs.log.Log. Names of programs are those that they gave themselves; what each entry has in fields is in systemd.journal-fields(7). Times are when the journal took it.
--       Whoever may read nothing of the journal is told that
--     read(steps, arguments, fail, next): next(list of Raw): for impls that look for certain fields: arguments besides those that say how it's printed. It fails if whoever
--       runs this doesn't see all entries, as what is missing would look as if it never was
--   Raw: first: each field's first content, by name. fields: all of them, as one can be there several times
local commands = require("commands.running")
local journalctl = require("commands.made.journalctl")
local json = require("web.json")
local logs = require("logs.log")
local places = require("commands.places")
local results = require("results")
local schema = require("net.schema")

local M = {}

--: Options = { tools = results.Tools, program = commands.Program, place = places.Place, environment = List(String), directory = Optional(places.Place) }
--: Raw = { first = Map(String, String), fields = List(logs.Field) }
--: Journal = { log = logs.Log, read = Function({ results.Steps, List(journalctl.OfJournalctl), Function({ results.Trouble }, {}), Function({ List(Raw) }, {}) }, {}) }

local own_words = journalctl.itself
local PAGE, AGAIN_MS = 200, 1000
-- syslog(3)
local SEVERITIES = { ["0"] = "critical", ["1"] = "critical", ["2"] = "critical", ["3"] = "error", ["4"] = "warning", ["5"] = "notice", ["6"] = "information", ["7"] = "debug" }
--: is(SEVERITIES, Map(String, logs.Severity))
local LEAST = { critical = "2", error = "3", warning = "4", notice = "5", information = "6", debug = "7" }
--: is(LEAST, Map(String, String))
local TOLD_ELSEWHERE = { MESSAGE = true, PRIORITY = true, SYSLOG_IDENTIFIER = true, __REALTIME_TIMESTAMP = true }
--: is(TOLD_ELSEWHERE, Set(String))

-- What isn't text comes as the numbers of its bytes.
local function content_of(value)
	--: is(value, Optional(json.Json))
	local text, items = schema.text(value), schema.items(value)
	if text or not items then return text end
	local bytes = {} --: is(bytes, List(String))
	for i, one in ipairs(items) do
		local number = schema.number(one)
		if not number then return nil end
		bytes[i] = string.char(number)
	end
	return table.concat(bytes)
end
--: is_function(content_of, { Optional(json.Json) }, { Optional(String) })

local function raw_of(line)
	--: is(line, String)
	local fields = schema.fields((json.read(line)))
	if not fields then return nil end
	local raw = { first = {}, fields = {} } --: is(raw, Raw)
	local names = {} --: is(names, List(String))
	for name in pairs(fields) do names[#names + 1] = name end
	table.sort(names)
	for _, name in ipairs(names) do
		local value = fields[name]
		local content = content_of(value)
		if content then
			raw.first[name] = content
			raw.fields[#raw.fields + 1] = { name = name, content = content }
		else
			for _, one in ipairs(schema.items(value) or {}) do
				local part = content_of(one)
				if part then
					raw.first[name] = raw.first[name] or part
					raw.fields[#raw.fields + 1] = { name = name, content = part }
				end
			end
		end
	end
	return raw
end
--: is_function(raw_of, { String }, { Optional(Raw) })

local function entry_of(raw)
	--: is(raw, Raw)
	local first, fields = raw.first, {}
	--: is(fields, List(logs.Field))
	for _, one in ipairs(raw.fields) do if not TOLD_ELSEWHERE[one.name] then fields[#fields + 1] = one end end
	return { at_unix_seconds = (tonumber(first.__REALTIME_TIMESTAMP or "") or 0) / 1e6, text = first.MESSAGE or "", severity = SEVERITIES[first.PRIORITY or ""], program_name = first.SYSLOG_IDENTIFIER,
		process_number = tonumber(first._PID or first.SYSLOG_PID or ""), fields = fields }
end
--: is_function(entry_of, { Raw }, { logs.Entry })

function M.new(options)
	--: is(options, Options)
	local tools = options.tools

	-- ended(why, hidden): why: nil if it went well. hidden: what journalctl says if there is more than this user sees
	local function run(arguments, hear, ended)
		--: is(arguments, List(journalctl.OfJournalctl))
		--: is(hear, Function({ Raw }, {}))
		--: is(ended, Function({ Optional(results.Trouble), Optional(String) }, {}))
		local all = { own_words.all(), own_words.no_pager(), own_words.output("json") }
		local directory = options.directory
		if directory then all[#all + 1] = own_words.directory(directory) end
		for _, one in ipairs(arguments) do all[#all + 1] = one end
		local pieces, said = {}, {}
		--: is(pieces, List(String)); is(said, List(String))
		local own, why = options.program:run(own_words.call(all), { directory = options.place, environment = options.environment, input = nil, network = nil, notes_files = nil }, { output = function(bytes)
			local from = 1
			while true do
				local at = bytes:find("\n", from, true)
				if not at then break end
				pieces[#pieces + 1] = bytes:sub(from, at - 1)
				local raw = raw_of(table.concat(pieces))
				pieces, from = {}, at + 1
				if raw then hear(raw) end
			end
			pieces[#pieces + 1] = bytes:sub(from)
		end, said = function(bytes) said[#said + 1] = bytes end, ended = function(ending)
			local text = table.concat(said):gsub("%s+$", "")
			-- It says that and goes on, or returns 0 with nothing at all.
			if text:find("insufficient permissions", 1, true) then return ended(results.failed(text)) end
			local hidden = text:find("not seeing messages", 1, true) and text or nil
			-- It returns 1 also if nothing has the words that it looks for, but then it has nothing else to say.
			if ending.code == 0 or ending.code == 1 and (text == "" or hidden) then return ended(nil, hidden) end
			if ending.stopped then return ended({ is = "stopped" }) end
			if not ending.code then return ended({ is = "not now", why = "journalctl was ended", again_in_ms = nil }) end
			ended(results.failed(text ~= "" and text or ("journalctl ended with %d"):format(ending.code or 0)))
		end })
		if own then
			local running = own
			return { stop = function() running:stop() end }
		end
		local trouble = results.failed(why or "journalctl can't be started")
		return results.later(tools, function() ended(trouble) end, results.nothing)
	end
	--: is_function(run, { List(journalctl.OfJournalctl), Function({ Raw }, {}), Function({ Optional(results.Trouble), Optional(String) }, {}) }, { results.Running })

	local function read_visible(steps, arguments, fail, next_)
		--: is(steps, results.Steps)
		--: is(arguments, List(journalctl.OfJournalctl))
		--: is(fail, Function({ results.Trouble }, {}))
		--: is(next_, Function({ List(Raw), Optional(String) }, {}))
		local all = {} --: is(all, List(Raw))
		steps.now(run(arguments, function(raw) all[#all + 1] = raw end, function(trouble, hidden) if trouble then fail(trouble) else next_(all, hidden) end end))
	end
	--: is_function(read_visible, { results.Steps, List(journalctl.OfJournalctl), Function({ results.Trouble }, {}), Function({ List(Raw), Optional(String) }, {}) }, {})
	local function read(steps, arguments, fail, next_)
		read_visible(steps, arguments, fail, function(all, hidden) if hidden then fail(results.failed(hidden)) else next_(all) end end)
	end
	--: is_function(read, { results.Steps, List(journalctl.OfJournalctl), Function({ results.Trouble }, {}), Function({ List(Raw) }, {}) }, {})

	local function find(query, told)
		--: is(query, logs.Query)
		--: is(told, results.Told(results.Part(logs.Entry)))
		local wanted, from, to, least, words = {}, query.from_unix_seconds, query.to_unix_seconds, query.least, query.words
		--: is(wanted, List(journalctl.OfJournalctl))
		wanted = { own_words.reverse(), own_words.lines(tostring(PAGE)) }
		if least then wanted[#wanted + 1] = own_words.priority("0.." .. (LEAST[least] or "7")) end
		if query.program_name then wanted[#wanted + 1] = own_words.identifier(query.program_name) end
		if words then
			wanted[#wanted + 1] = own_words.grep("\\Q" .. words:gsub("\\E", "\\E\\\\E\\Q") .. "\\E")
			wanted[#wanted + 1] = own_words.case_sensitive("false")
		end
		-- A next part begins at an entry instead of a time: journalctl takes only one of the two.
		local function part(before, hear)
			--: is(before, Optional(String))
			--: is(hear, results.Told(results.Part(logs.Entry)))
			local arguments, steps = {}, results.steps()
			--: is(arguments, List(journalctl.OfJournalctl))
			for i, one in ipairs(wanted) do arguments[i] = one end
			if before then arguments[#arguments + 1] = own_words.after_cursor(before)
			else
				if from then arguments[#arguments + 1] = own_words.since(("@%.6f"):format(from)) end
				if to then arguments[#arguments + 1] = own_words.until_(("@%.6f"):format(to)) end
			end
			read_visible(steps, arguments, hear, function(raws)
				local entries = {} --: is(entries, List(logs.Entry))
				for _, raw in ipairs(raws) do
					local entry = entry_of(raw)
					if from and entry.at_unix_seconds < from then return hear(results.part(entries, nil)) end
					entries[#entries + 1] = entry
				end
				local last = raws[PAGE]
				local cursor = last and last.first.__CURSOR
				hear(results.part(entries, cursor and function(more) return part(cursor, more) end or nil))
			end)
			return steps.running
		end
		--: is_function(part, { Optional(String), results.Told(results.Part(logs.Entry)) }, { results.Running })
		return part(nil, told)
	end

	local function follow(follower)
		--: is(follower, results.Follower(logs.Entry))
		local steady, is_stopped, is_begun, last, current = results.steady(follower), false, false, nil, nil
		--: is(last, Optional(String)); is(current, Optional(results.Running))
		local begin = function() end
		local function fail(trouble)
			--: is(trouble, Optional(results.Trouble))
			if is_stopped then return end
			steady.interrupted(trouble and results.why(trouble) or "journalctl ended")
			tools.wake(begin, tools.now_ms() + AGAIN_MS)
		end
		local function go_on()
			if is_stopped then return end
			is_begun = true
			-- From an entry on that is known, or else from the very first, nothing can be missed.
			steady.started({ can_have_missed_some = false })
			local arguments = { own_words.follow(), own_words.no_tail() }
			local cursor = last
			if cursor then arguments[#arguments + 1] = own_words.after_cursor(cursor) end
			current = run(arguments, function(raw)
				if is_stopped then return end
				last = raw.first.__CURSOR or last
				steady.heard(entry_of(raw))
			end, fail)
		end
		begin = function()
			if is_begun then return go_on() end
			current = run({ own_words.lines("1") }, function(raw) last = raw.first.__CURSOR end, function(trouble) if trouble then fail(trouble) else go_on() end end)
		end
		begin()
		return { stop = function()
			is_stopped = true
			tools.wake(begin, nil)
			local own = current
			if own then own.stop() end
		end }
	end
	--: is_function(follow, { results.Follower(logs.Entry) }, { results.Running })

	return { log = { find = find, follow = follow }, read = read }
end
--: is_function(M.new, { Options }, { Journal })

return M
