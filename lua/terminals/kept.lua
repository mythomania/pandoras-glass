-- Terminals whose programs are started by this process, and end with it: terminals.keeper has them in one of its own.
--
--   kept.new(options) -> terminal.Terminals, and close(): ends all programs at once. options:
--     start: linux.terminal_programs' start
--     environment: what each program gets, before what NewTerminal says. TERM and what goes with it are put in here
--     history_bytes: how much of what has scrolled away each one keeps
--     decompress: for pictures, or nil: none
--     changed(count): after one has begun or was removed: how many there are now, or nil
local json = require("web.json")
local keys = require("terminals.keys")
local pictures = require("terminals.pictures")
local programs = require("linux.terminal_programs")
local results = require("results")
local rows_of = require("terminals.rows")
local screens = require("terminals.screen")
local terminal = require("terminals.terminal")
local utf8 = require("unicode.utf8")

local M = {}

--: local Terminal = terminal.Terminal
--: local Screen = terminal.Screen
--: local Happening = terminal.Happening
--: local Nothing = results.Nothing
--: Program = { write = Method({ String }, { Boolean }), resize = Method({ programs.Size }, {}), is_typing_shown = Method({}, { Boolean }), hang_up = Method({}, {}), end_now = Method({}, {}) }
--: Options = { start = Function({ programs.Command, programs.Size, programs.On }, { Optional(Program), Optional(String) }), tools = results.Tools, environment = List(String), history_bytes = Number, decompress = Optional(Function({ String }, { Optional(String) })), changed = Optional(Function({ Number }, {})) }
--: Listener = { follower = results.Follower(Happening), has_begun = Boolean }

-- What is seen is told at most so often, and one that says it's still drawing isn't believed for longer (ms).
local FRAME_MS, DRAWING_MS = 8, 150
-- A program turns the showing of what is typed off just before or just after it asks for a password, and says neither.
local LOOK_AGAIN_MS = 60
local LINES_AT_ONCE, MOST_EVENTS = 500, 64
local OWN = { TERM = "xterm-256color", COLORTERM = "truecolor", TERM_PROGRAM = "everything" }
--: is(OWN, Map(String, String))
local STATES = { going = "going", unknown = "going", failed = "failed", paused = "paused" }
--: is(STATES, Map(String, terminal.WayState))

local function has_focus_in(focus) return focus.is_in_front end
--: is_function(has_focus_in, { terminal.Focus }, { Boolean })

-- What each program gets. A later one of a name takes the place of an earlier one.
local function environment_of(base, new)
	--: is(base, List(String))
	--: is(new, terminal.NewTerminal)
	local values, order = {}, {}
	--: is(values, Map(String, String)); is(order, List(String))
	local function set(name, value)
		--: is(name, String)
		--: is(value, String)
		if not values[name] then order[#order + 1] = name end
		values[name] = value
	end
	for _, entry in ipairs(base) do
		local name, value = entry:match("^([^=]+)=(.*)$")
		if name and value then set(name, value) end
	end
	for name, value in pairs(OWN) do set(name, value) end
	for _, one in ipairs(new.environment) do set(one.name, one.value) end
	local out = {}
	--: is(out, List(String))
	for _, name in ipairs(order) do out[#out + 1] = name .. "=" .. (values[name] or "") end
	return out
end
--: is_function(environment_of, { List(String), terminal.NewTerminal }, { List(String) })

-- What the keys of a text send, or why there are none for it.
local function typed(text, input)
	--: is(text, String)
	--: is(input, screens.Input)
	if not json.is_utf8(text) then return nil, "this isn't a text" end
	local out = {}
	--: is(out, List(String))
	for _, code in ipairs(utf8.decode(text)) do
		local key = { is = "character", text = utf8.char(code) } --: is(key, terminal.Key)
		if code == 10 then key = { is = "named", name = "enter" }
		elseif code == 9 then key = { is = "named", name = "tab" }
		elseif code < 32 or code >= 127 and code < 160 then return nil, ("no key types the character U+%04X"):format(code) end
		out[#out + 1] = keys.pressed({ key = key, has_shift = false, has_ctrl = false, has_alt = false, has_super = false }, input)
	end
	return table.concat(out)
end
--: is_function(typed, { String, screens.Input }, { Optional(String), Optional(String) })

function M.new(options)
	--: is(options, Options)
	local tools = options.tools
	local all, listening = {}, {}
	--: is(all, List(Terminal)); is(listening, List(results.Follower(List(Terminal))))

	local function listed()
		local out = {}
		--: is(out, List(Terminal))
		for i, one in ipairs(all) do out[i] = one end
		return out
	end
	--: is_function(listed, {}, { List(Terminal) })
	local function tell_list()
		local now = {}
		--: is(now, List(results.Follower(List(Terminal))))
		for i, one in ipairs(listening) do now[i] = one end
		for _, one in ipairs(now) do one.heard(listed()) end
		if options.changed then options.changed(#all) end
	end

	local function begin(new)
		--: is(new, terminal.NewTerminal)
		local size = new.size
		local cell_width, cell_height = size.cell_width_pixels or 0, size.cell_height_pixels or 0
		local program, ending = nil, nil
		--: is(program, Optional(Program)); is(ending, Optional(terminal.Ending))
		local followers, events = {}, {}
		--: is(followers, List(Listener)); is(events, List(Happening))
		local waits_for, progress = nil, nil
		--: is(waits_for, Optional(terminal.Awaited)); is(progress, Optional(terminal.Progress))
		local is_due, last_frame, drawing_since, is_gone = false, 0, nil, false
		--: is(drawing_since, Optional(Number)); is(is_due, Boolean); is(is_gone, Boolean)
		local seen_rows, seen_pictures, last_screen = {}, weak_map(), nil
		--: is(seen_rows, Map(Number, terminal.Row)); is(last_screen, Optional(Screen)); is(seen_pictures, Map(pictures.Picture, terminal.PictureData))
		local soon, screen

		local function event(one)
			--: is(one, Happening)
			for _, other in ipairs(events) do if one.is == "rang" and other.is == "rang" then return end end
			if #events < MOST_EVENTS then events[#events + 1] = one end
		end
		local function hear(one)
			--: is(one, screens.Event)
			if one.is == "rang" then event({ is = "rang" })
			elseif one.is == "wants to copy" then if not one.is_selection then event({ is = "wants to copy", text = one.text }) end
			elseif one.is == "notifies" then event({ is = "notified", title = one.title, text = one.text })
			elseif one.is == "waits for a command" then waits_for = "a command"
			elseif one.is == "command begins" then waits_for = nil
			elseif one.is == "command ended" then
				waits_for = nil
				event({ is = "command ended", exit_code = one.exit_code })
			else
				local state = STATES[one.state]
				progress = state and { state = state, percent = one.state ~= "unknown" and one.percent or nil } or nil
			end
		end
		screen = screens.new({ columns = size.columns, rows = size.rows, history_bytes = options.history_bytes, decompress = options.decompress, tell = hear,
			answer = function(bytes) if program then program:write(bytes) end end })
		screen:resize(size.columns, size.rows, cell_width, cell_height)

		local function data_of(picture)
			--: is(picture, pictures.Picture)
			local before = seen_pictures[picture]
			if before then return before end
			local data = { kind = picture.kind, width = picture.width, height = picture.height, bytes = picture.bytes }
			--: is(data, terminal.PictureData)
			seen_pictures[picture] = data
			return data
		end
		--: is_function(data_of, { pictures.Picture }, { terminal.PictureData })

		-- What is seen, of the same tables as before where nothing is different.
		local function look()
			local list, by_number, input = {}, {}, screen:input()
			--: is(list, List(terminal.Row)); is(by_number, Map(Number, terminal.Row))
			for y, row in ipairs(screen:rows()) do
				local stretches, before, shown = rows_of.stretches(row), seen_rows[row.number], rows_of.shown_columns(row)
				local own = before
				if not before or before.stretches ~= stretches or before.goes_on ~= row.goes_on or before.shown_columns ~= shown then
					local placed, marks = {}, {}
					--: is(placed, List(terminal.Picture)); is(marks, List(terminal.Mark))
					for i, mark in ipairs(row.marks) do marks[i] = mark end
					for _, one in ipairs(row.pictures) do
						local picture = screen.pictures:get(one.picture)
						if picture then
							placed[#placed + 1] = { column = one.column, columns = one.columns, rows = one.rows, part = one.part, shift_x_pixels = one.shift_x, shift_y_pixels = one.shift_y,
								is_below_text = one.order < 0, data = data_of(picture) }
						end
					end
					local new_one = { stretches = stretches, shown_columns = shown, goes_on = row.goes_on, marks = marks, pictures = placed }
					--: is(new_one, terminal.Row)
					own = new_one
				end
				if own then list[y], by_number[row.number] = own, own end
			end
			seen_rows = by_number
			local palette, changed = {}, screen.changed_colors
			--: is(palette, List(terminal.PaletteColor))
			for number = 0, 255 do
				local color = changed[number]
				if color then palette[#palette + 1] = { number = number, red_green_blue = color } end
			end
			return { columns = screen.columns, rows = list, cursor = ending == nil and screen:cursor() or nil, title = screen.title, directory = screen.directory, is_whole_page = screen:is_alternate(),
				takes_pointer = input.pointer ~= "none", takes_wheel = input.pointer ~= "none" or input.wheel_is_arrows, knows_pasting = input.marks_pasted,
				colors = { text = changed[256], back = changed[257], cursor = changed[258], palette = palette }, waits_for = ending == nil and waits_for or nil, progress = ending == nil and progress or nil, ending = ending }
		end
		--: is_function(look, {}, { Screen })

		local function look_for_password()
			if not program or ending then return end
			local is_hidden = not program:is_typing_shown()
			if is_hidden == (waits_for == "a password") then return end
			waits_for = is_hidden and "a password" or nil
			soon()
		end

		local function frame()
			is_due = false
			local now = tools.now_ms()
			if screen:is_drawing() and not ending then
				drawing_since = drawing_since or now
				if now - drawing_since < DRAWING_MS then return soon() end
				screen:end_drawing()
			end
			drawing_since, last_frame = nil, now
			look_for_password()
			local told, current = events, look()
			events, last_screen = {}, current
			local hearing = {}
			--: is(hearing, List(Listener))
			for i, one in ipairs(followers) do hearing[i] = one end
			for _, one in ipairs(hearing) do
				one.follower.heard({ is = "seen", screen = current })
				for _, own in ipairs(told) do one.follower.heard(own) end
			end
			if waits_for == "a password" then tools.wake(look_for_password, now + LOOK_AGAIN_MS) end
		end
		function soon()
			if is_due then return end
			is_due = true
			tools.wake(frame, math.max(tools.now_ms(), last_frame + FRAME_MS))
		end
		--: is_function(soon, {}, {})

		local own_size = { columns = screen.columns, rows = screen.count, cell_width = cell_width, cell_height = cell_height }
		--: is(own_size, programs.Size)
		local trouble
		program, trouble = options.start({ words = new.words, directory = new.directory, environment = environment_of(options.environment, new) }, own_size, {
			output = function(bytes)
				screen:write(bytes)
				tools.wake(look_for_password, tools.now_ms() + LOOK_AGAIN_MS)
				soon()
			end,
			ended = function(how)
				local code, signal = how.code, how.signal
				local why = nil --: is(why, Optional(String))
				for _, one in ipairs(new.unclear_codes) do if one.exit_code == code then why = one.why end end
				if why then ending = { is = "unclear", why = why }
				elseif code then ending = { is = "returned", exit_code = code }
				else ending = { is = "was ended", signal = signal or 0 } end
				program = nil
				soon()
			end,
		})
		if not program then return nil, trouble end

		local own = nil --: is(own, Optional(Terminal))
		-- What is told once bytes are on their way.
		local function send(bytes, told)
			--: is(bytes, String)
			--: is(told, results.Told(Nothing))
			if ending then return results.later(tools, told, results.failed("the program has ended")) end
			if is_gone or not program then return results.later(tools, told, results.failed("the terminal was taken away from the program")) end
			if not program:write(bytes) then return results.later(tools, told, { is = "not now", why = "the program doesn't read what is typed", again_in_ms = nil }) end
			if waits_for == "a command" and bytes:find("[\r\n]") then waits_for = nil end
			return results.later(tools, told, results.nothing)
		end
		--: is_function(send, { String, results.Told(Nothing) }, { results.Running })

		local function list_from(last, told)
			--: is(last, Number)
			--: is(told, results.Told(results.Part(terminal.Line)))
			local history, lines, number = screen.history, {}, last
			--: is(lines, List(terminal.Line))
			while number >= history.first and #lines < LINES_AT_ONCE do
				local line = history:get(number)
				if line then lines[#lines + 1] = { stretches = line.stretches, columns = line.columns, marks = line.marks } end
				number = number - 1
			end
			local more = nil --: is(more, Optional(Function({ results.Told(results.Part(terminal.Line)) }, { results.Running })))
			if number >= history.first then more = function(own_told) return list_from(number, own_told) end end
			return results.later(tools, told, results.part(lines, more))
		end
		--: is_function(list_from, { Number, results.Told(results.Part(terminal.Line)) }, { results.Running })

		local made = {
			name = new.name,
			is_same_as = function(other) return other == own end,
			follow = function(follower)
				local entry = { follower = follower, has_begun = false } --: is(entry, Listener)
				local is_stopped = false
				tools.wake(function()
					if is_stopped then return end
					-- It gets all that the others have already, and from then on what they get.
					followers[#followers + 1] = entry
					follower.started({ can_have_missed_some = false })
					follower.heard({ is = "seen", screen = not is_due and last_screen or look() })
				end, tools.now_ms())
				return { stop = function()
					is_stopped = true
					for i, one in ipairs(followers) do if one == entry then table.remove(followers, i) return end end
				end }
			end,
			read_screen = function(told) return results.later(tools, told, results.done(look())) end,
			type_text = function(given, told)
				local bytes, why = typed(given.text, screen:input())
				if not bytes then return results.later(tools, told, results.failed(why or "")) end
				return send(bytes, told)
			end,
			press = function(press, told)
				local bytes = keys.pressed(press, screen:input())
				if bytes == "" then return results.later(tools, told, results.failed("this key can't be told to a program")) end
				return send(bytes, told)
			end,
			paste = function(paste, told)
				local bytes, runs_lines = keys.pasted(paste.text, screen:input())
				if runs_lines and not paste.may_run_lines then return results.later(tools, told, results.failed("the program would take each line as if it had been typed, with Enter")) end
				return send(bytes, told)
			end,
			point = function(point, told) return send(keys.pointed(point, screen:input(), cell_width, cell_height), told) end,
			tell_focus = function(focus, told) return send(keys.focused(has_focus_in(focus), screen:input()), told) end,
			resize = function(given, told)
				cell_width, cell_height = given.cell_width_pixels or 0, given.cell_height_pixels or 0
				screen:resize(given.columns, given.rows, cell_width, cell_height)
				if program then program:resize({ columns = screen.columns, rows = screen.count, cell_width = cell_width, cell_height = cell_height }) end
				soon()
				return results.later(tools, told, results.nothing)
			end,
			rename = function(name, told)
				if own then own.name = name end
				tell_list()
				return results.later(tools, told, results.nothing)
			end,
			ask_to_end = function(told)
				if program then
					is_gone = true
					program:hang_up()
				end
				return results.later(tools, told, results.nothing)
			end,
			end_now = function(told)
				if program then program:end_now() end
				return results.later(tools, told, results.nothing)
			end,
			remove = function(told)
				if not ending then return results.later(tools, told, { is = "not now", why = "the program still runs", again_in_ms = nil }) end
				for i, one in ipairs(all) do
					if one == own then
						table.remove(all, i)
						tell_list()
						break
					end
				end
				return results.later(tools, told, results.nothing)
			end,
			history = {
				list_lines = function(told) return list_from(screen.history.last, told) end,
				forget = function(told)
					screen.history:clear()
					return results.later(tools, told, results.nothing)
				end,
			},
		}
		--: is(made, Terminal)
		own = made
		return made, nil, function() if program then program:end_now() end end
	end
	--: is_function(begin, { terminal.NewTerminal }, { Optional(Terminal), Optional(String), Optional(Function({}, {})) })

	local ends = {}
	--: is(ends, List(Function({}, {})))
	local terminals = {
		list = function(told) return results.later(tools, told, results.done(listed())) end,
		start = function(new, told)
			local own, why, end_now = begin(new)
			if not own then return results.later(tools, told, results.failed(why or "it didn't start")) end
			all[#all + 1], ends[#ends + 1] = own, end_now
			tell_list()
			return results.later(tools, told, results.done(own))
		end,
		follow_list = function(follower)
			local is_stopped = false
			tools.wake(function()
				if is_stopped then return end
				listening[#listening + 1] = follower
				follower.started({ can_have_missed_some = false })
				follower.heard(listed())
			end, tools.now_ms())
			return { stop = function()
				is_stopped = true
				for i, one in ipairs(listening) do if one == follower then table.remove(listening, i) return end end
			end }
		end,
	}
	--: is(terminals, terminal.Terminals)
	return terminals, function() for _, end_now in ipairs(ends) do end_now() end end
end

return M
