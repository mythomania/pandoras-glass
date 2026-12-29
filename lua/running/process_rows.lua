-- process_rows(options) -> the running.program_rows.Listing of this computer's kernel: every process that /proc shows, with what it uses. options:
--   tools; numbers() -> the numbers of all processes (linux.machine's processes); read_file(path) -> text or nil, for /proc alone
--   program(pid, began) -> the running.running_program.RunningProgram of this process (running.processes' `one`); nil: it has ended. Its functions become the row's
--   user_name(id) -> whose a user id is; nil: nobody knows, and the number is said. interval_ms(): between two times of looking, asked each time
--
-- Linux tells nobody without CAP_NET_ADMIN that a process began or ended, so each time is one pass over all of them: O(processes). Per process it reads `stat`. `status` and `io`
-- are read when the process has used the processor since the time before, as one that didn't run has neither read nor written nor taken memory, the second time, and for one in EVERY passes
-- anyway, so that nothing stays wrong for long. `cmdline` is read once, and again when the name in `stat` is another. Measured in docs/lists.md.
--
-- It looks only while somebody follows it, or once for a `list`. The first time has no shares and rates, which need a time before.
-- What is counted: read_bytes and write_bytes of /proc/PID/io are what the process made the storage read and write, not what came from the cache; writes count when
-- the page is made dirty, not when it reaches the disk. They are readable for one's own processes only. Memory is RssAnon + RssShmem.
local listing = require("finding.listing")
local property = require("finding.property")
local results = require("results")
local rows = require("running.program_rows")
local running = require("running.running_program")

--: Options = {
--:   tools = results.Tools,
--:   numbers = Function({}, { List(Number) }),
--:   read_file = Function({ String }, { Optional(String) }),
--:   program = Function({ Number, Number }, { Optional(running.RunningProgram) }),
--:   user_name = Function({ Number }, { Optional(String) }),
--:   interval_ms = Function({}, { Number }),
--: }
-- began, ticks: as /proc/PID/stat has starttime and utime + stime. kernel_name: as it has the name, from which `name` and `command` were made. at_ms: when it was looked at. share, read_rate, written_rate: nil: there was no time before
--: Known = {
--:   pid = Number,
--:   began = Number,
--:   key = String,
--:   kernel_name = String,
--:   name = String,
--:   command = Optional(String),
--:   parent = Number,
--:   state = String,
--:   ticks = Number,
--:   at_ms = Number,
--:   user = Optional(String),
--:   memory = Optional(Number),
--:   read = Optional(Number),
--:   written = Optional(Number),
--:   share = Optional(Number),
--:   read_rate = Optional(Number),
--:   written_rate = Optional(Number),
--:   row = Optional(rows.Row),
--:   pass = Number,
--:   is_measured = Boolean,
--:   started = Number,
--:   counted = Number,
--: }

-- include/asm-generic/param.h: USER_HZ, in which /proc counts time on every architecture that this runs on.
local TICKS = 100
-- How many are read before others have their turn.
local AT_ONCE = 64
local EVERY = 8
-- How many rows are told or listed at once.
local PART = 32
local STATES = { R = "running", S = "waiting", D = "waiting", I = "waiting", T = "paused", t = "paused" } --: is(STATES, Map(String, String))
-- proc_pid_stat(5): the state, the parent, utime and stime, and starttime, after the name, which can have anything in it.
local STAT = "^.*%) (%a) (%-?%d+) %-?%d+ %-?%d+ %-?%d+ %-?%d+ %d+ %d+ %d+ %d+ %d+ (%d+) (%d+) %-?%d+ %-?%d+ %-?%d+ %-?%d+ %-?%d+ %-?%d+ (%d+)"
local ENDED = "it has ended"

-- The loader's options that take a value (ld.so(8), and musl's ldso/dynlink.c).
local TAKES = { ["--library-path"] = true, ["--preload"] = true, ["--argv0"] = true, ["--audit"] = true, ["--inhibit-rpath"] = true, ["--glibc-hwcaps-prepend"] = true, ["--glibc-hwcaps-mask"] = true }
--: is(TAKES, Set(String))

-- The name of a program that was started through its dynamic loader ("ld-linux-x86-64.so.2 PROGRAM", as programs that bring their own libc are), where the kernel's name and the
-- first argument are the loader's. arguments: as /proc has them, each ended by a zero byte. nil: it wasn't started so
local DEEPEST = 64

local function loaded(arguments)
	--: is(arguments, String)
	local parts = {} --: is(parts, List(String))
	for one in arguments:gmatch("[^%z]+") do parts[#parts + 1] = one end
	local loader = (parts[1] or ""):match("[^/]*$") or ""
	if not loader:find("^ld%-.*%.so") and not loader:find("^ld%d*%.so") then return nil end
	local at, called = 2, nil --: is(called, Optional(String))
	while (parts[at] or ""):sub(1, 2) == "--" do
		local option = parts[at]
		if option == "--argv0" then called = parts[at + 1] end
		at = at + (option and TAKES[option] and 2 or 1)
		if option == "--" then break end
	end
	local program = ((called or parts[at] or ""):match("[^/]*$"))
	return program ~= "" and program or nil
end
--: is_function(loaded, { String }, { Optional(String) })

local function number(name, value)
	--: is(name, String); is(value, Number)
	local own = { is = "number", name = name, number = value } --: is(own, property.OwnNumber)
	return own
end
--: is_function(number, { String, Number }, { property.OwnNumber })
local function text(name, value)
	--: is(name, String); is(value, String)
	local own = { is = "text", name = name, text = value } --: is(own, property.Text)
	return own
end
--: is_function(text, { String, String }, { property.Text })

return function(options)
	--: is(options, Options)
	local tools, read_file = options.tools, options.read_file
	local known, count = {}, 0 --: is(known, Map(Number, Known)); is(count, Number)
	local by_key = {} --: is(by_key, Map(String, Known))
	local began_at = nil --: is(began_at, Optional(Number))
	local followers = {} --: is(followers, List(results.Follower(rows.Changes)))
	local waiting = {} --: is(waiting, List(Function({}, {})))
	local is_looking, passes, last_ms = false, 0, nil --: is(passes, Number); is(last_ms, Optional(Number))
	local users = {} --: is(users, Map(Number, String))

	local function user_of(id)
		--: is(id, Number)
		local name = users[id]
		if not name then
			name = options.user_name(id) or tostring(id)
			users[id] = name
		end
		return name
	end
	--: is_function(user_of, { Number }, { String })

	-- Reads that process and tells its row, if something of it is another than before.
	local look_again = function(_) end --: is(look_again, Function({ Known }, {}))
	local function acts(own, act)
		--: is(own, Known)
		--: is(act, Function({ running.RunningProgram, results.Told(results.Nothing) }, { Optional(results.Running) }))
		return function(told)
			--: is(told, results.Told(results.Nothing))
			local program = options.program(own.pid, own.began)
			local running_now = program and act(program, function(result)
				look_again(own)
				told(result)
			end)
			return running_now or results.later(tools, told, results.failed(ENDED))
		end
	end
	--: is_function(acts, { Known, Function({ running.RunningProgram, results.Told(results.Nothing) }, { Optional(results.Running) }) }, { Function({ results.Told(results.Nothing) }, { results.Running }) })

	local function row_of(own)
		--: is(own, Known)
		local all = { text(property.names.title, own.name), number("process_number", own.pid), text("state", own.state) } --: is(all, List(property.Property))
		if own.command then all[#all + 1] = text("command", own.command) end
		if own.parent > 0 then
			local parent = known[own.parent]
			if parent then all[#all + 1] = text(listing.PARENT, parent.key) end
		end
		if own.user then all[#all + 1] = text("user_name", own.user) end
		if began_at then all[#all + 1] = { is = "time", name = "started_at", unix_seconds = began_at + own.began / TICKS } end
		if own.share then all[#all + 1] = number("processor_share", own.share) end
		if own.memory then all[#all + 1] = number("memory_bytes", own.memory) end
		if own.read_rate then all[#all + 1] = number("read_bytes_per_second", own.read_rate) end
		if own.written_rate then all[#all + 1] = number("written_bytes_per_second", own.written_rate) end
		if own.read then all[#all + 1] = number("read_bytes", own.read) end
		if own.written then all[#all + 1] = number("written_bytes", own.written) end
		if own.started > 0 then all[#all + 1] = number("started_count", own.started) end
		local before = own.row
		local row = { key = own.key, name = own.name, properties = all,
			pause = own.state ~= "paused" and acts(own, function(program, told) return program.pausing and program.pausing.pause(told) end) or nil,
			go_on = own.state == "paused" and acts(own, function(program, told) return program.pausing and program.pausing.go_on(told) end) or nil,
			ask_to_end = before and before.ask_to_end or acts(own, function(program, told) return program.ask_to_end(told) end),
			end_now = before and before.end_now or acts(own, function(program, told) return program.end_now(told) end) }
		--: is(row, rows.Row)
		own.row = row
		return row
	end
	--: is_function(row_of, { Known }, { rows.Row })

	-- What a process is called, and its command or nil, from the name that the kernel has for it.
	local function name_process(pid, kernel_name)
		--: is(pid, Number); is(kernel_name, String)
		local arguments = read_file(("/proc/%d/cmdline"):format(pid)) or ""
		-- The kernel keeps 15 bytes of the name of the file that was executed, which the first argument usually has whole. A name that is no beginning of that one is
		-- what the process called itself (prctl(2), PR_SET_NAME), and says more than its arguments do.
		local whole = (arguments:match("^[^%z]*") or ""):match("[^/]*$") or ""
		local name = kernel_name
		if whole:sub(1, #name) == name then name = loaded(arguments) or whole end
		local command = arguments:gsub("%z$", ""):gsub("%z", " ")
		return name, command ~= "" and command or nil
	end
	--: is_function(name_process, { Number, String }, { String, Optional(String) })

	-- Whether it's there, and whether something of it is another than the time before.
	local function look(pid, now_ms)
		--: is(pid, Number); is(now_ms, Number)
		local stat = read_file(("/proc/%d/stat"):format(pid))
		local state, parent, user_ticks, system_ticks, began = (stat or ""):match(STAT)
		local says = type(state) == "string" and STATES[state] or nil
		if not stat or not says or not began then return false, false end
		local ticks, start = (tonumber(user_ticks) or 0) + (tonumber(system_ticks) or 0), tonumber(began) or 0
		local own, is_new = known[pid], false
		if own and own.began ~= start then
			by_key[own.key] = nil
			own = nil
		end
		local kernel_name = stat:match("^%d+ %((.*)%) %a ") or ""
		-- A process that executes another program, or names itself, stays the same process.
		local is_renamed = own ~= nil and own.kernel_name ~= kernel_name
		if own and is_renamed then
			own.kernel_name = kernel_name
			own.name, own.command = name_process(pid, kernel_name)
		end
		if not own then
			local name, command = name_process(pid, kernel_name)
			own = { pid = pid, began = start, key = pid .. "-" .. start, kernel_name = kernel_name, name = name, command = command, parent = tonumber(parent) or 0, state = says, ticks = ticks, at_ms = now_ms,
				user = nil, memory = nil, read = nil, written = nil, share = nil, read_rate = nil, written_rate = nil, row = nil, started = 0, counted = 0, pass = passes, is_measured = false }
			--: is(own, Known)
			if not known[pid] then count = count + 1 end
			is_new = true
		end
		own.pass = passes
		local seconds = (now_ms - own.at_ms) / 1000
		local used = ticks - own.ticks
		local share = not is_new and seconds > 0 and used / TICKS / seconds or own.share
		local is_other = is_new or is_renamed or says ~= own.state or share ~= own.share or (tonumber(parent) or 0) ~= own.parent
		own.state, own.parent = says, tonumber(parent) or 0
		if is_new or used > 0 or not own.is_measured or (pid + passes) % EVERY == 0 then
			own.is_measured = not is_new
			local status = read_file(("/proc/%d/status"):format(pid)) or ""
			local anonymous, shared, user = tonumber(status:match("\nRssAnon:%s*(%d+)") or ""), tonumber(status:match("\nRssShmem:%s*(%d+)") or ""), tonumber(status:match("\nUid:%s*(%d+)") or "")
			local memory = anonymous and (anonymous + (shared or 0)) * 1024 or nil
			local whose = user and user_of(user) or nil
			local io = read_file(("/proc/%d/io"):format(pid)) or ""
			local read, written = tonumber(io:match("\nread_bytes: (%d+)") or ""), tonumber(io:match("\nwrite_bytes: (%d+)") or "")
			local read_rate, written_rate = own.read_rate, own.written_rate
			if not is_new and seconds > 0 then
				read_rate = read and own.read and math.max(0, read - own.read) / seconds or nil
				written_rate = written and own.written and math.max(0, written - own.written) / seconds or nil
			end
			is_other = is_other or memory ~= own.memory or whose ~= own.user or read ~= own.read or written ~= own.written or read_rate ~= own.read_rate or written_rate ~= own.written_rate
			own.memory, own.user, own.read, own.written, own.read_rate, own.written_rate = memory, whose, read, written, read_rate, written_rate
		elseif not is_new and seconds > 0 and (own.read_rate or 0) + (own.written_rate or 0) > 0 then
			own.read_rate, own.written_rate, is_other = own.read_rate and 0, own.written_rate and 0, true
		end
		if not is_new and seconds > 0 then own.share, own.ticks, own.at_ms = share, ticks, now_ms end
		if is_new then known[pid], by_key[own.key] = own, own end
		return true, is_other
	end
	--: is_function(look, { Number, Number }, { Boolean, Boolean })

	-- In parts, as each row is written for who follows from afar.
	local function tell(changes)
		--: is(changes, rows.Changes)
		if #changes.rows == 0 and #changes.gone == 0 then return end
		local at = 1
		local go_on = function() end
		go_on = function()
			local part = { rows = {}, gone = at == 1 and changes.gone or {} } --: is(part, rows.Changes)
			for i = at, math.min(at + PART - 1, #changes.rows) do part.rows[#part.rows + 1] = changes.rows[i] end
			at = at + PART
			for _, follower in ipairs({ unpack(followers) }) do follower.heard(part) end
			if at <= #changes.rows then tools.wake(go_on, tools.now_ms()) end
		end
		go_on()
	end
	--: is_function(tell, { rows.Changes }, {})
	look_again = function(own)
		if known[own.pid] ~= own or #followers == 0 then return end
		local is_there, is_other = look(own.pid, tools.now_ms())
		-- One that has ended is told by the next pass, which knows what it had started, too.
		if is_there and is_other and known[own.pid] == own then tell({ rows = { row_of(own) }, gone = {} }) end
	end

	local again = function() end
	-- One pass, others having their turn between its parts.
	local function pass()
		if is_looking then return end
		is_looking = true
		passes = passes + 1
		if not began_at then began_at = tonumber((read_file("/proc/stat") or ""):match("\nbtime (%d+)") or "") end
		local numbers, at = options.numbers(), 1
		local changes = { rows = {}, gone = {} } --: is(changes, rows.Changes)
		local others = {} --: is(others, List(Known))
		local go_on = function() end
		go_on = function()
			local now_ms = tools.now_ms()
			for _ = 1, AT_ONCE do
				local pid = numbers[at]
				if not pid then
					for number_, own in pairs(known) do
						if own.pass ~= passes then
							known[number_], count = nil, count - 1
							if by_key[own.key] == own then
								by_key[own.key] = nil
								changes.gone[#changes.gone + 1] = own.key
							end
						end
					end
					-- How many each has started that still run, with what those started: what ends with it. DEEPEST bounds the way up, should /proc name parents in a circle.
					for _, own in pairs(known) do own.counted = 0 end
					for _, own in pairs(known) do
						local above = known[own.parent]
						for _ = 1, DEEPEST do
							if not above then break end
							above.counted = above.counted + 1
							above = known[above.parent]
						end
					end
					local is_listed = {} --: is(is_listed, Set(Known))
					for _, own in ipairs(others) do is_listed[own] = true end
					for _, own in pairs(known) do
						if own.counted ~= own.started then
							own.started = own.counted
							if not is_listed[own] then others[#others + 1] = own end
						end
					end
					-- After all are known, as a row names its parent by its key.
					for _, own in ipairs(others) do changes.rows[#changes.rows + 1] = row_of(own) end
					is_looking, last_ms = false, now_ms
					local heard = waiting
					waiting = {}
					for _, hear in ipairs(heard) do hear() end
					tell(changes)
					return again()
				end
				at = at + 1
				local before = known[pid]
				local is_there, is_other = look(pid, now_ms)
				local own = known[pid]
				if is_there and own then
					if before and before ~= own then changes.gone[#changes.gone + 1] = before.key end
					if is_other or not own.row then others[#others + 1] = own end
				end
			end
			tools.wake(go_on, tools.now_ms())
		end
		tools.wake(go_on, tools.now_ms())
	end
	--: is_function(pass, {}, {})
	again = function()
		tools.wake(pass, nil)
		if #followers > 0 then tools.wake(pass, tools.now_ms() + math.max(100, options.interval_ms())) end
	end

	-- done() once what is known is no older than a time of looking.
	local function fresh(done)
		--: is(done, Function({}, {}))
		local last = last_ms
		if not is_looking and last and tools.now_ms() - last <= math.max(100, options.interval_ms()) then return tools.wake(done, tools.now_ms()) end
		waiting[#waiting + 1] = done
		pass()
	end
	--: is_function(fresh, { Function({}, {}) }, {})

	local listed = { list = function(told)
		--: is(told, results.Told(results.Part(rows.Row)))
		local is_over = false
		fresh(function()
			if is_over then return end
			is_over = true
			local all = {} --: is(all, List(rows.Row))
			for _, own in pairs(known) do all[#all + 1] = own.row or row_of(own) end
			local function part(from)
				--: is(from, Number)
				local items = {} --: is(items, List(rows.Row))
				for i = from, math.min(from + PART - 1, #all) do items[#items + 1] = all[i] end
				local more = nil --: is(more, Optional(Function({ results.Told(results.Part(rows.Row)) }, { results.Running })))
				if from + PART <= #all then more = function(hear) return results.later(tools, hear, part(from + PART)) end end
				return results.part(items, more, {})
			end
			--: is_function(part, { Number }, { results.Done(results.Part(rows.Row)) })
			told(part(1))
		end)
		return { stop = function()
			if is_over then return end
			is_over = true
			told({ is = "stopped" })
		end }
	end, find_one = function(key, told)
		--: is(key, String)
		--: is(told, results.Told(Optional(rows.Row)))
		local is_over = false
		fresh(function()
			if is_over then return end
			is_over = true
			local own = by_key[key]
			told(results.done(own and (own.row or row_of(own)) or nil))
		end)
		return { stop = function()
			if is_over then return end
			is_over = true
			told({ is = "stopped" })
		end }
	end, follow_changes = function(follower)
		--: is(follower, results.Follower(rows.Changes))
		followers[#followers + 1] = follower
		follower.started({ can_have_missed_some = false })
		if #followers == 1 and not is_looking then again() end
		return { stop = function()
			for i, one in ipairs(followers) do
				if one == follower then
					table.remove(followers, i)
					break
				end
			end
			if #followers == 0 then tools.wake(pass, nil) end
		end }
	end }
	--: is(listed, rows.Listing)
	return listed
end
