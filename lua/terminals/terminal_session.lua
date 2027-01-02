-- What there is to a single terminal, whoever has the other side of its program: what is seen, who follows it, what keys send, and what has scrolled away.
--
--   held.new(options) -> a Held. options:
--     tools, name, size; history_bytes, decompress: terminals.local_terminals's
--     can_resize, has_pointer: whether that reaches the program. Focus goes with the pointer
--     load(): called once, when somebody wants to see or do something: what was there before has to be fetched. Then loaded() is called. nil: nothing was
--     rename(name), forget(), remove(): what else is to be done then. forget: nil if that can't be
--   Held: terminal: a terminal.Terminal
--     run(program): what is typed goes there, a Program. press: how it is told of a key, if not by the bytes that a terminal sends for it
--     output(bytes): from the program. ended(ending): there will be no more
--     begin_again(columns, rows): everything that is seen and was is gone, and what is written next takes its place. loaded()
--     interrupted(why), went_on(): what is seen isn't known for now. It's to be loaded again before the second
--     call_it(name): somebody else has given it another one
local json = require("web.json")
local keys = require("terminals.key_encoding")
local pictures = require("terminals.kitty_graphics")
local programs = require("terminals.starting")
local results = require("results")
local rows_of = require("terminals.cell_rows")
local screens = require("terminals.screen")
local terminal = require("terminals.terminal")
local utf8 = require("unicode.utf8")

local M = {}

--: local Terminal = terminal.Terminal
--: local Screen = terminal.Screen
--: local Happening = terminal.Happening
--: local Nothing = results.NoValue
local Program = {} --: is_interface(Program)
function Program.write(written_text)
	--: is(written_text, String)
	--: returns(Boolean)
end
Program.press = {} --: is_interface_field(Program.press, Optional(Function({ terminal.Press }, { Boolean })))
Program.resize = {} --: is_interface_field(Program.resize, Optional(Function({ programs.Size }, {})))
function Program.is_typing_shown()
	--: returns(Boolean)
end
function Program.hang_up()
	--: returns()
end
function Program.end_now()
	--: returns()
end
--: Options = { tools = results.EventLoop, name = String, size = terminal.Size, history_bytes = Number, decompress = Optional(Function({ String }, { Optional(String) })), can_resize = Boolean, has_pointer = Boolean, load = Optional(Function({}, {})), rename = Function({ String }, {}), forget = Optional(Function({}, {})), remove = Function({}, {}) }
--: is_data_type(Options)
--: Held = { terminal = Terminal, run = Function({ Program }, {}), output = Function({ String }, {}), ended = Function({ terminal.ExitStatus }, {}), begin_again = Function({ Number, Number }, {}), loaded = Function({}, {}), interrupted = Function({ String }, {}), went_on = Function({}, {}), call_it = Function({ String }, {}) }
--: Listener = { follower = results.EventListener(Happening), has_begun = Boolean }

-- What is seen is told at most so often, and one that says it's still drawing isn't believed for longer (ms).
local FRAME_MS, DRAWING_MS = 8, 150
-- A program turns the showing of what is typed off just before or just after it asks for a password, and says neither.
local LOOK_AGAIN_MS = 60
local LINES_AT_ONCE, MOST_EVENTS = 500, 64
local STATES = { going = "going", unknown = "going", failed = "failed", paused = "paused" }
--: is(STATES, Map(String, terminal.WayState))

local function has_focus_in(focus)
	--: is(focus, terminal.Focus)
	--: returns(Boolean)
	return focus.is_in_front
end

-- What the keys of a text send, or why there are none for it.
local function typed(text, input)
	--: is(text, String)
	--: is(input, screens.Input)
	--: returns(Optional(String), Optional(String))
	if not json.is_utf8(text) then return nil, "this isn't a text" end
	local out = {}
	--: is(out, List(String))
	for _, code in ipairs(utf8.decode_lossy(text)) do
		local key = { discriminator = "character", text = utf8.encode_code_point(code) } --: is(key, terminal.Key)
		if code == 10 then key = { discriminator = "named", name = "enter" }
		elseif code == 9 then key = { discriminator = "named", name = "tab" }
		elseif code < 32 or code >= 127 and code < 160 then return nil, ("no key types the character U+%04X"):format(code) end
		out[#out + 1] = keys.encode_key_press({ key = key, has_shift = false, has_ctrl = false, has_alt = false, has_super = false }, input)
	end
	return table.concat(out)
end

function M.new(options)
	--: is(options, Options)
	--: returns(Held)
	local tools = options.tools
	local size, name = options.size, options.name
	local cell_width, cell_height = size.cell_width_pixels or 0, size.cell_height_pixels or 0
	local program, ending = nil, nil
	--: is(program, Optional(Program)); is(ending, Optional(terminal.ExitStatus))
	local followers, events = {}, {}
	--: is(followers, List(Listener)); is(events, List(Happening))
	local waits_for, progress = nil, nil
	--: is(waits_for, Optional(terminal.Awaited)); is(progress, Optional(terminal.Progress))
	local is_due, last_frame, drawing_since, is_gone = false, 0, nil, false
	--: is(drawing_since, Optional(Number)); is(is_due, Boolean); is(is_gone, Boolean)
	local seen_rows, seen_pictures, last_screen = {}, weak_map(), nil
	--: is(seen_rows, Map(Number, terminal.Row)); is(last_screen, Optional(Screen)); is(seen_pictures, Map(pictures.Picture, terminal.PictureData))
	local soon, screen
	local is_loaded, is_loading, pending = options.load == nil, false, {}
	--: is(is_loaded, Boolean); is(is_loading, Boolean); is(pending, List(Function({}, {})))
	local why_not = nil --: is(why_not, Optional(String))

	local function event(one)
		--: is(one, Happening)
		--: returns()
		for _, other in ipairs(events) do if one.discriminator == "rang" and other.discriminator == "rang" then return end end
		if #events < MOST_EVENTS then events[#events + 1] = one end
	end
	local function hear(one)
		--: is(one, screens.Event)
		--: returns()
		if one.discriminator == "rang" then event({ discriminator = "rang" })
		elseif one.discriminator == "wants to copy" then if not one.is_selection then event({ discriminator = "wants to copy", text = one.text }) end
		elseif one.discriminator == "notifies" then event({ discriminator = "notified", title = one.title, text = one.text })
		elseif one.discriminator == "waits for a command" then waits_for = "a command"
		elseif one.discriminator == "command begins" then waits_for = nil
		elseif one.discriminator == "command ended" then
			waits_for = nil
			event({ discriminator = "command ended", exit_code = one.exit_code })
		else
			local state = STATES[one.state]
			progress = state and { state = state, percent = one.state ~= "unknown" and one.percent or nil } or nil
		end
	end
	local function make(columns, rows)
		--: is(columns, Number)
		--: is(rows, Number)
		--: returns(screens.Screen)
		local made = screens.new({ columns = columns, rows = rows, history_bytes = options.history_bytes, decompress = options.decompress, tell = hear,
			answer = function(bytes) if program and not is_loading then program.write(bytes) end end })
		made:resize(columns, rows, cell_width, cell_height)
		return made
	end
	screen = make(size.columns, size.rows)

	local function data_of(picture)
		--: is(picture, pictures.Picture)
		--: returns(terminal.PictureData)
		local before = seen_pictures[picture]
		if before then return before end
		local data = { kind = picture.kind, width = picture.width, height = picture.height, bytes = picture.bytes }
		--: is(data, terminal.PictureData)
		seen_pictures[picture] = data
		return data
	end

	-- What is seen, of the same tables as before where nothing is different.
	local function look()
		--: returns(Screen)
		local list, by_number, input = {}, {}, screen:input()
		--: is(list, List(terminal.Row)); is(by_number, Map(Number, terminal.Row))
		for y, row in ipairs(screen:rows()) do
			local stretches, before, shown = rows_of.get_text_runs(row), seen_rows[row.number], rows_of.shown_columns(row)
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

	local function look_for_password()
		if not program or ending then return end
		local is_hidden = not program.is_typing_shown()
		if is_hidden == (waits_for == "a password") then return end
		waits_for = is_hidden and "a password" or nil
		soon()
	end

	local function frame()
		is_due = false
		if not is_loaded then return end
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
			one.follower.on_event({ discriminator = "seen", screen = current })
			for _, own in ipairs(told) do one.follower.on_event(own) end
		end
		if waits_for == "a password" then tools.schedule(look_for_password, now + LOOK_AGAIN_MS) end
	end
	function soon()
		--: returns()
		if is_due then return end
		is_due = true
		tools.schedule(frame, math.max(tools.now_ms(), last_frame + FRAME_MS))
	end

	local own, forget = nil, options.forget --: is(own, Optional(Terminal))
	-- Once what was there before is here, or it's clear that it doesn't come.
	local function when_loaded(act)
		--: is(act, Function({}, {}))
		--: returns()
		if is_loaded then return act() end
		pending[#pending + 1] = act
		local load = options.load
		if load and not is_loading and not why_not then
			is_loading = true
			load()
		end
	end
	local function let_go()
		local all = pending
		pending = {}
		for _, act in ipairs(all) do act() end
	end
	-- What is typed waits for that, too, as only then it's known how the program wants it.
	local function soon_after(told, act)
		--: is(told, results.ResultCallback(T))
		--: is(act, Function({ results.ResultCallback(T) }, { results.Operation }))
		--: returns(results.Operation)
		if is_loaded or why_not then return act(told) end
		local steps = results.create_operation_sequence()
		when_loaded(function()
			if steps.is_canceled() then steps.set_current_operation(results.deliver_later(tools, told, { discriminator = "stopped" })) else steps.set_current_operation(act(told)) end
		end)
		return steps.operation
	end
	-- What is told once bytes are on their way.
	local function send(bytes, told)
		--: is(bytes, String)
		--: is(told, results.ResultCallback(Nothing))
		--: returns(results.Operation)
		if ending then return results.deliver_later(tools, told, results.failed("the program has ended")) end
		if is_gone or not program then return results.deliver_later(tools, told, results.failed("the terminal was taken away from the program")) end
		if why_not then return results.deliver_later(tools, told, { discriminator = "not now", error_message = why_not, retry_after_ms = nil }) end
		if not program.write(bytes) then return results.deliver_later(tools, told, { discriminator = "not now", error_message = "the program doesn't read what is typed", retry_after_ms = nil }) end
		if waits_for == "a command" and bytes:find("[\r\n]") then waits_for = nil end
		return results.deliver_later(tools, told, results.success_without_value)
	end

	local function list_from(last, told)
		--: is(last, Number)
		--: is(told, results.ResultCallback(results.ListPage(terminal.Line)))
		--: returns(results.Operation)
		local history, lines, number = screen.history, {}, last
		--: is(lines, List(terminal.Line))
		while number >= history.first and #lines < LINES_AT_ONCE do
			local line = history:get(number)
			if line then lines[#lines + 1] = { stretches = line.stretches, columns = line.columns, marks = line.marks } end
			number = number - 1
		end
		local more = nil --: is(more, Optional(Function({ results.ResultCallback(results.ListPage(terminal.Line)) }, { results.Operation })))
		if number >= history.first then more = function(own_told) return list_from(number, own_told) end end
		return results.deliver_later(tools, told, results.success_with_list_page(lines, more))
	end

	local made = {
		name = name,
		is_same_as = function(other) return other == own end,
		follow = function(follower)
			local entry = { follower = follower, has_begun = false } --: is(entry, Listener)
			local is_stopped = false
			tools.schedule(function()
				if is_stopped then return end
				when_loaded(function()
					if is_stopped then return end
					-- It gets all that the others have already, and from then on what they get.
					entry.has_begun = true
					followers[#followers + 1] = entry
					follower.on_started({ can_have_missed_events = false })
					follower.on_event({ discriminator = "seen", screen = not is_due and last_screen or look() })
				end)
				if why_not and not entry.has_begun then follower.on_interrupted(why_not) end
			end, tools.now_ms())
			return { cancel = function()
				is_stopped = true
				for i, one in ipairs(followers) do if one == entry then table.remove(followers, i) return end end
			end }
		end,
		read_screen = function(told)
			return soon_after(told, function(own_told)
				if why_not then return results.deliver_later(tools, own_told, { discriminator = "not now", error_message = why_not, retry_after_ms = nil }) end
				return results.deliver_later(tools, own_told, results.success(look()))
			end)
		end,
		type_text = function(given, told)
			return soon_after(told, function(own_told)
				local bytes, why = typed(given.text, screen:input())
				if not bytes then return results.deliver_later(tools, own_told, results.failed(why or "")) end
				return send(bytes, own_told)
			end)
		end,
		press = function(press, told)
			return soon_after(told, function(own_told)
				local bytes, way = keys.encode_key_press(press, screen:input()), program and program.press
				if bytes == "" then return results.deliver_later(tools, own_told, results.failed("this key can't be told to a program")) end
				if way and program and not ending and not why_not then
					return results.deliver_later(tools, own_told, way(press) and results.success_without_value or results.failed("this key can't be told to this program"))
				end
				return send(bytes, own_told)
			end)
		end,
		paste = function(paste, told)
			return soon_after(told, function(own_told)
				local bytes, runs_lines = keys.pasted(paste.text, screen:input())
				if runs_lines and not paste.may_run_lines then return results.deliver_later(tools, own_told, results.failed("the program would take each line as if it had been typed, with Enter")) end
				return send(bytes, own_told)
			end)
		end,
		point = options.has_pointer and function(point, told)
			return soon_after(told, function(own_told) return send(keys.pointed(point, screen:input(), cell_width, cell_height), own_told) end)
		end or nil,
		tell_focus = options.has_pointer and function(focus, told)
			return soon_after(told, function(own_told) return send(keys.focused(has_focus_in(focus), screen:input()), own_told) end)
		end or nil,
		resize = options.can_resize and function(given, told)
			return soon_after(told, function(own_told)
				cell_width, cell_height = given.cell_width_pixels or 0, given.cell_height_pixels or 0
				screen:resize(given.columns, given.rows, cell_width, cell_height)
				local own_resize = program and program.resize
				if program and own_resize then own_resize({ columns = screen.columns, rows = screen.count, cell_width = cell_width, cell_height = cell_height }) end
				soon()
				return results.deliver_later(tools, own_told, results.success_without_value)
			end)
		end or nil,
		rename = function(new_name, told)
			if own then own.name = new_name end
			options.rename(new_name)
			return results.deliver_later(tools, told, results.success_without_value)
		end,
		ask_to_end = function(told)
			if program then
				is_gone = true
				program.hang_up()
			end
			return results.deliver_later(tools, told, results.success_without_value)
		end,
		kill_process = function(told)
			if program then program.end_now() end
			return results.deliver_later(tools, told, results.success_without_value)
		end,
		remove = function(told)
			if not ending then return results.deliver_later(tools, told, { discriminator = "not now", error_message = "the program still runs", retry_after_ms = nil }) end
			options.remove()
			return results.deliver_later(tools, told, results.success_without_value)
		end,
		history = {
			list_lines = function(told) return soon_after(told, function(own_told) return list_from(screen.history.last, own_told) end) end,
			forget = forget and function(told)
				screen.history:clear()
				forget()
				return results.deliver_later(tools, told, results.success_without_value)
			end or nil,
		},
	}
	--: is(made, Terminal)
	own = made
	local held = {
		terminal = made,
		run = function(given) program = given end,
		output = function(bytes)
			screen:write(bytes)
			tools.schedule(look_for_password, tools.now_ms() + LOOK_AGAIN_MS)
			soon()
		end,
		ended = function(how)
			if ending then return end
			ending, program = how, nil
			-- Nothing more comes that anybody could wait for.
			if not is_loaded then is_loaded, is_loading = true, false end
			soon()
			let_go()
		end,
		begin_again = function(columns, rows)
			screen, is_loading = make(columns, rows), true
			waits_for, progress, events, seen_rows = nil, nil, {}, {}
		end,
		loaded = function()
			-- What was fetched is no news.
			is_loaded, is_loading, events = true, false, {}
			soon()
			let_go()
		end,
		interrupted = function(why)
			if ending then return end
			if not why_not then for _, one in ipairs(followers) do one.follower.on_interrupted(why) end end
			why_not, is_loaded, is_loading = why, false, false
			let_go()
		end,
		went_on = function()
			if not why_not then return end
			why_not = nil
			for _, one in ipairs(followers) do one.follower.on_started({ can_have_missed_events = true }) end
			soon()
		end,
		call_it = function(new_name) made.name = new_name end,
	}
	--: is(held, Held)
	return held
end

M.Program = Program
return M
