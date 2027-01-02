-- The terminals of a session of tmux: each pane is one. Over its control mode (tmux.1, "CONTROL MODE"), which hands on what programs write, so what is seen comes from our own
-- terminals.screen and is as good as in our own terminals once it has begun. What was there before is fetched as tmux knows it, which leaves out what a shell
-- has marked.
--
--   tmux.new(options) -> terminal.Terminals, close(): lets go of the session, which goes on. options:
--     tools
--     program(arguments) -> a Reach (net.streams): starts tmux with them. It has to be told the server there already: "-S" and a path
--     session: its name. If there's none, start() makes it. history_bytes: how much of what has scrolled away is fetched and kept here for each one, besides what tmux has
--   tmux.list_sessions(options, told): their names
-- Other clients of the session aren't disturbed by this one: it has no size of its own. Changing the size of a terminal changes it for them, too.
-- What tmux doesn't say: whether a program that it wasn't told to keep after its end has returned something; whether what is typed is shown; and why a program didn't start: the
--   terminal is there then and has ended.
local held = require("terminals.terminal_session")
local results = require("results")
local streams = require("net.streams")
local terminal = require("terminals.terminal")

local M = {}

--: local Terminal = terminal.Terminal
--: local Running = results.Operation
--: Options = { tools = results.EventLoop, program = Function({ List(String) }, { streams.Connector }), session = String, history_bytes = Number }
--: Listing = { tools = results.EventLoop, program = Function({ List(String) }, { streams.Connector }) }
-- What tmux says to one line of commands: done(blocks), the lines of each, or done(nil, why), of the first that failed.
--: Answered = Function({ Optional(List(List(String))), Optional(String) }, {})
-- count: how many commands are in the line, each of which has a block of its own
--: Asked = { count = Number, blocks = List(List(String)), answered = Answered }
--: Pane = { id = String, window = String, held = held.Held, columns = Number, rows = Number, process = Number, is_alone = Boolean, is_dead = Boolean, is_loaded = Boolean, name = String }
--: Listener = { follower = results.EventListener(List(Terminal)), has_begun = Boolean }

local FIRST_MS, LONGEST_MS = 100, 5000
-- What keeps a session there until its first program runs. Its window isn't shown.
local PLACEHOLDER = "pdog-begins"
local FIELDS = "#{pane_id} #{window_id} #{pane_width} #{pane_height} #{pane_pid} #{window_panes} #{pane_dead} x#{pane_dead_status} x#{pane_dead_signal} #{window_name}"
-- What of a pane isn't in its text. In the order in which they're set again.
local MODES = { { "cursor_flag", "25" }, { "keypad_cursor_flag", "1" }, { "mouse_standard_flag", "1000" }, { "mouse_button_flag", "1002" }, { "mouse_all_flag", "1003" }, { "mouse_utf8_flag", "1005" },
	{ "mouse_sgr_flag", "1006" }, { "bracket_paste_flag", "2004" }, { "wrap_flag", "7" } }
--: is(MODES, List(List(String)))
-- In one line of commands.
local BYTES_AT_ONCE = 400

-- As one word of tmux's own language: what could mean something there is written as a number.
local function quoted(text)
	--: is(text, String)
	--: returns(String)
	return '"' .. text:gsub("[^%w _./:=,@+-]", function(one) return ("\\%03o"):format(one:byte(1) or 0) end) .. '"'
end
M.quoted = quoted

local function unquoted(text)
	--: is(text, String)
	--: returns(String)
	return (text:gsub("\\(%d%d%d)", function(digits) return string.char((tonumber(digits, 8) or 0) % 256) end))
end

local function lines_of(link)
	--: is(link, Function({ String }, {}))
	--: returns(Function({ String }, {}))
	local rest = ""
	return function(bytes)
		--: is(bytes, String)
		rest = rest .. bytes
		local at = 1
		while true do
			local from, to = rest:find("\r?\n", at)
			if not from or not to then break end
			link(rest:sub(at, from - 1))
			at = to + 1
		end
		rest = rest:sub(at)
	end
end

function M.list_sessions(options, told)
	--: is(options, Listing)
	--: is(told, results.ResultCallback(List(String)))
	--: returns(Running)
	local names, is_over, link = {}, false, nil
	--: is(names, List(String)); is(link, Optional(streams.Link))
	local function tell(result)
		--: is(result, results.Result(List(String)))
		--: returns()
		if is_over then return end
		is_over = true
		if link then link:close() end
		told(result)
	end
	local cancel = options.program({ "list-sessions", "-F", "#{session_name}" }).open(function(stream, why)
		if not stream then return tell(results.failed(why or "")) end
		link = streams.create_link(stream, { on_data = lines_of(function(line) if line ~= "" then names[#names + 1] = line end end), on_ended = function(ended_why)
			if ended_why ~= "closed" and not M.is_nobody_there(ended_why) then return tell(results.failed(ended_why)) end
			tell(results.success(names))
		end, on_bytes_sent = nil })
	end)
	return { cancel = function()
		cancel()
		options.tools.schedule(function() tell({ discriminator = "stopped" }) end, options.tools.now_ms())
	end }
end

-- What tmux says if there is no such session, or no session at all.
function M.is_nobody_there(why)
	--: is(why, String)
	--: returns(Boolean)
	return why:find("can't find session", 1, true) ~= nil or why:find("no server running", 1, true) ~= nil or why:find("error connecting to", 1, true) ~= nil or why:find("no sessions", 1, true) ~= nil
end

function M.new(options)
	--: is(options, Options)
	--: returns(terminal.Terminals, Function({}, {}))
	local tools, session = options.tools, options.session
	local link, is_opening, is_closed, is_absent, is_ready, pause = nil, false, false, false, false, FIRST_MS
	--: is(link, Optional(streams.Link)); is(is_opening, Boolean); is(is_closed, Boolean); is(is_absent, Boolean); is(is_ready, Boolean)
	local asked, panes, list, listening, waiting = {}, {}, nil, {}, {}
	--: is(asked, List(Asked)); is(panes, Map(String, Pane)); is(list, Optional(List(Terminal))); is(listening, List(Listener)); is(waiting, List(Function({ Optional(String) }, {})))
	local block = nil --: is(block, Optional(List(String)))
	local open, relist

	local function ask(commands, answered)
		--: is(commands, List(String))
		--: is(answered, Answered)
		--: returns()
		local way = link
		if not way then return tools.schedule(function() answered(nil, "there is no way to tmux right now") end, tools.now_ms()) end
		local new_one = { count = #commands, blocks = {}, answered = answered } --: is(new_one, Asked)
		asked[#asked + 1] = new_one
		way:send(table.concat(commands, " ; ") .. "\n")
	end
	local function none() end
	--: is(none, Answered)

	local function listed()
		--: returns(List(Terminal))
		local ids, out = {}, {}
		--: is(ids, List(Number)); is(out, List(Terminal))
		for id in pairs(panes) do ids[#ids + 1] = tonumber(id:sub(2)) or 0 end
		table.sort(ids)
		for _, id in ipairs(ids) do
			local pane = panes["%" .. ("%d"):format(id)]
			if pane and pane.name ~= PLACEHOLDER then out[#out + 1] = pane.held.terminal end
		end
		return out
	end

	-- What a pane shows and what has scrolled away, as if it were written again. All of it is asked in one line, so that nothing is written in between.
	local function load(pane, then_do)
		--: is(pane, Pane)
		--: is(then_do, Optional(Function({}, {})))
		--: returns()
		local formats = { "#{alternate_on}", "#{cursor_x}", "#{cursor_y}", "#{keypad_flag}", "#{pane_width}", "#{pane_height}", "#{scroll_region_upper}", "#{scroll_region_lower}", "#{history_size}", "#{?#{==:#{alternate_saved_x},},0,#{alternate_saved_x}}",
			"#{?#{==:#{alternate_saved_y},},0,#{alternate_saved_y}}", "#{pane_dead}" }
		for _, mode in ipairs(MODES) do formats[#formats + 1] = "#{" .. (mode[1] or "") .. "}" end
		local target = " -t " .. pane.id
		ask({ "display-message -p" .. target .. ' "' .. table.concat(formats, " ") .. '|#{pane_title}"', "capture-pane -p -e -J -S - -E -1" .. target, "capture-pane -p -e -a -q" .. target,
			"capture-pane -p -e" .. target }, function(blocks, trouble)
			local first, before, main, shown = blocks and blocks[1] and blocks[1][1], blocks and blocks[2], blocks and blocks[3], blocks and blocks[4]
			if not first or not before or not main or not shown then return pane.held.interrupted(trouble or "tmux doesn't know this pane") end
			local numbers, title = {}, first:match("|(.*)$") or ""
			--: is(numbers, List(Number))
			for word in (first:match("^([^|]*)") or ""):gmatch("%S+") do numbers[#numbers + 1] = tonumber(word) or 0 end
			local is_other, history = numbers[1] == 1, numbers[9] or 0
			local columns, rows, out = numbers[5] or 80, numbers[6] or 24, {}
			--: is(out, List(String))
			pane.columns, pane.rows = columns, rows
			if history > 0 then for _, line in ipairs(before) do out[#out + 1] = line .. "\27[m\r\n" end end
			-- Once a program has ended, tmux moves everything up by a row for what it says there itself.
			local shown_rows = (numbers[12] == 1 and history > 0) and rows - 1 or rows
			local function add(lines)
				--: is(lines, List(String))
				--: returns()
				for i = 1, shown_rows do out[#out + 1] = (lines[i] or "") .. "\27[m" .. (i < shown_rows and "\r\n" or "") end
			end
			if is_other then
				add(main)
				-- Where it was is where it is again afterwards.
				out[#out + 1] = ("\27[%d;%dH\27[?1049h\27[H"):format((numbers[11] or 0) + 1, (numbers[10] or 0) + 1)
			end
			add(shown)
			local top, bottom = (numbers[7] or 0) + 1, (numbers[8] or rows - 1) + 1
			if top > 1 or bottom < rows then out[#out + 1] = ("\27[%d;%dr"):format(top, bottom) end
			out[#out + 1] = ("\27[%d;%dH"):format((numbers[3] or 0) + 1, (numbers[2] or 0) + 1)
			for i, mode in ipairs(MODES) do
				local is_on, number = numbers[12 + i] == 1, mode[2] or ""
				if is_on ~= (number == "25" or number == "7") then out[#out + 1] = "\27[?" .. number .. (is_on and "h" or "l") end
			end
			if numbers[4] == 1 then out[#out + 1] = "\27=" end
			out[#out + 1] = "\27]2;" .. title:gsub("%c", "") .. "\27\\"
			pane.held.begin_again(columns, rows)
			pane.held.output(table.concat(out))
			pane.is_loaded = true
			pane.held.loaded()
			pane.held.went_on()
			if then_do then then_do() end
		end)
	end

	local function make(id, window, columns, rows, process, name)
		--: is(id, String); is(window, String); is(columns, Number); is(rows, Number); is(process, Number); is(name, String)
		--: returns(Pane)
		local target, pane = " -t " .. id, nil
		--: is(pane, Optional(Pane))
		local own = held.new({ tools = tools, name = name, size = { columns = columns, rows = rows }, history_bytes = options.history_bytes, decompress = nil, can_resize = true, has_pointer = true,
			load = function() if pane then load(pane) end end,
			rename = function(new_name) ask({ "rename-window -t " .. window .. " " .. quoted(new_name:gsub("#", "##")) }, none) end,
			forget = function() ask({ "clear-history" .. target }, none) end,
			remove = function() ask({ "kill-pane" .. target }, none) end })
		local made = { id = id, window = window, held = own, columns = columns, rows = rows, process = process, is_alone = true, is_dead = false, is_loaded = false, name = name }
		--: is(made, Pane)
		pane = made
		own.run({
			write = function(bytes)
				if not link then return false end
				for at = 1, #bytes, BYTES_AT_ONCE do
					local out = bytes:sub(at, at + BYTES_AT_ONCE - 1):gsub(".", function(one) return (" %02x"):format(one:byte(1) or 0) end):gsub("\n", " 0a")
					ask({ "send-keys -H" .. target .. out }, none)
				end
				return true
			end, press = nil,
			resize = function(size)
				made.columns, made.rows = size.columns, size.rows
				if made.is_alone then ask({ ("resize-window -t %s -x %d -y %d"):format(window, size.columns, size.rows) }, none)
				else ask({ ("resize-pane -t %s -x %d -y %d"):format(id, size.columns, size.rows) }, none) end
			end,
			is_typing_shown = function() return true end,
			hang_up = function() ask({ "kill-pane" .. target }, none) end,
			-- All of its session, as closing the pane only tells them that it's gone.
			end_now = function()
				ask({ ("run-shell -b \"kill -KILL -%d\""):format(process) }, none)
				tools.schedule(function() if link then relist() end end, tools.now_ms() + 50)
			end,
		})
		return made
	end

	local function tell_list()
		local now, before = listed(), list
		local is_same = before ~= nil and #before == #now
		if before then for i, one in ipairs(now) do is_same = is_same and before[i] == one end end
		list = now
		return is_same
	end

	-- Asks what there is, and tells what is different.
	function relist(then_do)
		--: is(then_do, Optional(Function({}, {})))
		--: returns()
		ask({ "list-panes -s -t " .. quoted("=" .. session .. ":") .. ' -F "' .. FIELDS .. '"' }, function(blocks)
			local lines = blocks and blocks[1]
			if not lines then return end
			local still, is_renamed = {}, false
			--: is(still, Map(String, Pane))
			for _, line in ipairs(lines) do
				local id, window, columns, rows, process, count, dead, code, signal, name = line:match("^(%%%d+) (@%d+) (%d+) (%d+) (%d*) (%d+) (%d*) x(%d*) x(%S*) ?(.*)$")
				if id and window and columns and rows and process and name then
					local width, height = tonumber(columns) or 80, tonumber(rows) or 24
					local pane = panes[id] or make(id, window, width, height, tonumber(process) or 0, name)
					still[id], pane.window, pane.is_alone = pane, window, count == "1"
					if pane.name ~= name then
						is_renamed, pane.name = true, name
						pane.held.call_it(name)
					end
					if dead == "1" and not pane.is_dead then
						pane.is_dead = true
						local returned, killed = tonumber(code or ""), tonumber(signal or "")
						local function tell()
							if killed then pane.held.ended({ discriminator = "was ended", signal = killed }) elseif returned then pane.held.ended({ discriminator = "returned", exit_code = returned })
							else pane.held.ended({ discriminator = "unclear", error_message = "tmux doesn't say how it ended" }) end
						end
						if pane.is_loaded then tell() else load(pane, tell) end
					elseif width ~= pane.columns or height ~= pane.rows then load(pane) end
				end
			end
			for id, pane in pairs(panes) do
				if not still[id] and not pane.is_dead then
					pane.is_dead = true
					pane.held.ended({ discriminator = "unclear", error_message = "tmux has closed it and doesn't say how it ended" })
				end
			end
			panes = still
			local is_same = tell_list() and not is_renamed
			is_ready = true
			local now, asking = list or {}, waiting
			waiting = {}
			for _, one in ipairs(listening) do
				if not one.has_begun or not is_same then
					one.follower.on_started({ can_have_missed_events = one.has_begun })
					one.has_begun = true
					one.follower.on_event(now)
				end
			end
			for _, act in ipairs(asking) do act(nil) end
			if then_do then then_do() end
		end)
	end

	-- why: nil if the session isn't there any more, or never was.
	local function broke(why)
		--: is(why, Optional(String))
		--: returns()
		if link then link:close() end
		local all, asking = asked, waiting
		link, is_opening, asked, waiting, block, is_ready = nil, false, {}, {}, nil, false
		if is_closed then return end
		is_absent = why == nil
		for _, one in ipairs(all) do one.answered(nil, "the way to tmux broke") end
		if why then
			for _, pane in pairs(panes) do pane.held.interrupted(why) end
			for _, one in ipairs(listening) do one.follower.on_interrupted(why) end
		else
			for _, pane in pairs(panes) do if not pane.is_dead then pane.held.ended({ discriminator = "unclear", error_message = "the session of tmux has ended" }) end end
			panes = {}
			local is_same = tell_list()
			for _, one in ipairs(listening) do
				if not one.has_begun or not is_same then
					one.follower.on_started({ can_have_missed_events = one.has_begun })
					one.has_begun = true
					one.follower.on_event({})
				end
			end
		end
		for _, act in ipairs(asking) do act(why) end
		if #listening > 0 or next(panes) then
			tools.schedule(function() open() end, tools.now_ms() + pause)
			pause = math.min(LONGEST_MS, pause * 2)
		end
	end

	local is_relisting = false
	local function relist_soon()
		if is_relisting then return end
		is_relisting = true
		tools.schedule(function()
			is_relisting = false
			if link then relist() end
		end, tools.now_ms())
	end

	local last_error = nil --: is(last_error, Optional(String))
	local function notified(line)
		--: is(line, String)
		--: returns()
		local id, bytes = line:match("^%%output (%%%d+) (.*)$")
		local pane = id and panes[id]
		if pane and bytes then
			pane.held.output(unquoted(bytes))
		elseif line:find("^%%layout%-change") or line:find("^%%window%-") or line:find("^%%subscription%-changed") or line:find("^%%unlinked%-window%-close") then relist_soon()
		elseif line:find("^%%exit") then last_error = last_error or "%exit" end
	end

	local function heard(line)
		--: is(line, String)
		--: returns()
		local number, flags = line:match("^%%begin %d+ (%d+) (%d+)$")
		local own = block
		if not own then
			-- The first block is that of what tmux was started with.
			if number then block = { flags or "0" } else notified(line) end
			return
		end
		local how = line:match("^%%(%a+) %d+ %d+ %d+$")
		if how ~= "end" and how ~= "error" then
			own[#own + 1] = line
			return
		end
		block = nil
		if own[1] == "0" then
			if how == "error" then last_error = own[2] end
			return
		end
		local first = asked[1]
		if not first then return end
		table.remove(own, 1)
		first.blocks[#first.blocks + 1] = own
		first.count = first.count - 1
		if how == "error" or first.count == 0 then
			table.remove(asked, 1)
			if how == "error" then first.answered(nil, own[1] or "tmux doesn't say why") else first.answered(first.blocks, nil) end
		end
	end

	local function connect(arguments, then_do)
		--: is(arguments, List(String))
		--: is(then_do, Optional(Function({}, {})))
		--: returns()
		if link or is_opening or is_closed then return end
		is_opening, last_error = true, nil
		options.program(arguments).open(function(stream, why)
			is_opening = false
			if is_closed then
				if stream then stream:close() end
				return
			end
			if not stream then return broke(why or "tmux doesn't start") end
			local own = nil --: is(own, Optional(streams.Link))
			own = streams.create_link(stream, { on_data = lines_of(function(line) if link == own then heard(line) end end), on_ended = function(ended_why)
				if link ~= own then return end
				local reason = last_error or ended_why
				-- "%exit" is said when the session ends, and when somebody detaches this client, which the next try tells apart.
				if reason == "%exit" then return broke("the session of tmux has let go") end
				broke(not M.is_nobody_there(reason) and reason or nil)
			end, on_bytes_sent = nil })
			link, is_absent = own, false
			ask({ 'refresh-client -B "dead:%*:#{pane_dead} #{pane_dead_status} #{pane_dead_signal}"' }, none)
			local earlier = panes
			relist(function()
				pause = FIRST_MS
				for id, pane in pairs(earlier) do if panes[id] == pane and not pane.is_dead then load(pane) end end
			end)
			if then_do then then_do() end
		end)
	end
	function open()
		--: returns()
		connect({ "-C", "attach-session", "-f", "ignore-size", "-t", "=" .. session })
	end

	-- Once it's known what there is: act(nil), or act(why).
	local function when_ready(act)
		--: is(act, Function({ Optional(String) }, {}))
		--: returns()
		if is_ready then return act(nil) end
		waiting[#waiting + 1] = act
		open()
	end

	local function start_now(new, told)
		--: is(new, terminal.NewTerminal)
		--: is(told, results.ResultCallback(Terminal))
		--: returns()
		local size = new.size
		local parts = { 'new-window -d -a -t ":{end}" -P -F "#{pane_id}" -n ', quoted((new.name:gsub("#", "##"))), " -c ", quoted((new.directory:gsub("#", "##"))) }
		for _, one in ipairs(new.environment) do parts[#parts + 1] = " -e " .. quoted(one.name .. "=" .. one.value) end
		-- A single word would be given to a shell, which then does with it what it would do with any.
		if #new.program_and_arguments == 1 then parts[#parts + 1] = " " .. quoted("exec '" .. (new.program_and_arguments[1] or ""):gsub("'", "'\\''") .. "'")
		else for _, word in ipairs(new.program_and_arguments) do parts[#parts + 1] = " " .. quoted(word) end end
		-- In one line, so that nothing can have ended in between.
		ask({ table.concat(parts), 'set-option -p -t ":{end}" remain-on-exit on', 'set-option -p -t ":{end}" remain-on-exit-format ""', ('resize-window -t ":{end}" -x %d -y %d'):format(size.columns, size.rows) }, function(blocks, why)
			local id = blocks and blocks[1] and blocks[1][1]
			if not id then return told(results.failed(why or "")) end
			relist(function()
				local pane = panes[id]
				for _, one in pairs(panes) do if one.name == PLACEHOLDER then ask({ "kill-pane -t " .. one.id }, none) end end
				if pane then told(results.success(pane.held.terminal)) else told({ discriminator = "unclear", error_message = "it was started, but isn't there" }) end
			end)
		end)
	end
	local terminals = {
		list = function(told)
			local is_over = false
			local function tell(result)
				--: is(result, results.Result(List(Terminal)))
				--: returns()
				if is_over then return end
				is_over = true
				told(result)
			end
			tools.schedule(function()
				if is_absent then return tell(results.success({})) end
				when_ready(function(why) tell(why and { discriminator = "not now", error_message = why, retry_after_ms = nil } or results.success(list or {})) end)
			end, tools.now_ms())
			return { cancel = function() tools.schedule(function() tell({ discriminator = "stopped" }) end, tools.now_ms()) end }
		end,
		start = function(new, told)
			tools.schedule(function()
				local function go()
					when_ready(function(why)
						if why then return told({ discriminator = "not now", error_message = why, retry_after_ms = nil }) end
						if not is_absent then return start_now(new, told) end
						connect({ "-C", "new-session", "-f", "ignore-size", "-s", session, "-n", PLACEHOLDER, "-x", ("%d"):format(new.size.columns), "-y", ("%d"):format(new.size.rows), "cat" },
							function() start_now(new, told) end)
					end)
				end
				go()
			end, tools.now_ms())
			-- It isn't known at what point it is.
			return { cancel = function() end }
		end,
		follow_list = function(follower)
			local entry = { follower = follower, has_begun = false } --: is(entry, Listener)
			listening[#listening + 1] = entry
			tools.schedule(function()
				if entry.has_begun or not (is_absent or is_ready) then
					open()
					return
				end
				entry.has_begun = true
				follower.on_started({ can_have_missed_events = false })
				follower.on_event(list or {})
			end, tools.now_ms())
			return { cancel = function() for i, one in ipairs(listening) do if one == entry then table.remove(listening, i) return end end end }
		end,
	}
	--: is(terminals, terminal.Terminals)
	return terminals, function()
		is_closed = true
		if link then link:close() end
		link = nil
	end
end

return M
