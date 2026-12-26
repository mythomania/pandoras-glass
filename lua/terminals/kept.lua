-- Terminals whose programs are started by this process, and end with it: terminals.keeper has them in one of its own.
--
--   kept.new(options) -> terminal.Terminals, and close(): ends all programs at once. options:
--     start: linux.terminal_programs' start
--     environment: what each program gets, before what NewTerminal says. TERM and what goes with it are put in here
--     history_bytes: how much of what has scrolled away each one keeps
--     decompress: for pictures, or nil: none
--     changed(count): after one has begun or was removed: how many there are now, or nil
local held = require("terminals.held")
local programs = require("linux.terminal_programs")
local results = require("results")
local terminal = require("terminals.terminal")

local M = {}

--: local Terminal = terminal.Terminal
--: Started = { write = Method({ String }, { Boolean }), resize = Method({ programs.Size }, {}), is_typing_shown = Method({}, { Boolean }), hang_up = Method({}, {}), end_now = Method({}, {}) }
--: Options = { start = Function({ programs.Command, programs.Size, programs.On }, { Optional(Started), Optional(String) }), tools = results.Tools, environment = List(String), history_bytes = Number, decompress = Optional(Function({ String }, { Optional(String) })), changed = Optional(Function({ Number }, {})) }

local OWN = { TERM = "xterm-256color", COLORTERM = "truecolor", TERM_PROGRAM = "everything" }
--: is(OWN, Map(String, String))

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

function M.new(options)
	--: is(options, Options)
	local tools = options.tools
	local all, listening, ends = {}, {}, {}
	--: is(all, List(Terminal)); is(listening, List(results.Follower(List(Terminal)))); is(ends, List(Function({}, {})))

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
		-- As the screen has it.
		local columns, rows = math.max(2, math.min(1000, math.floor(size.columns))), math.max(1, math.min(1000, math.floor(size.rows)))
		local own = nil --: is(own, Optional(held.Held))
		own = held.new({ tools = tools, name = new.name, size = size, history_bytes = options.history_bytes, decompress = options.decompress, can_resize = true, has_pointer = true, load = nil,
			rename = tell_list, forget = function() end, remove = function()
				for i, one in ipairs(all) do
					if own and one == own.terminal then
						table.remove(all, i)
						tell_list()
						return
					end
				end
			end })
		local running, is_over = own, false
		local program, trouble = options.start({ words = new.words, directory = new.directory, environment = environment_of(options.environment, new) },
			{ columns = columns, rows = rows, cell_width = size.cell_width_pixels or 0, cell_height = size.cell_height_pixels or 0 }, {
			output = running.output,
			ended = function(how)
				is_over = true
				local code, signal = how.code, how.signal
				for _, one in ipairs(new.unclear_codes) do if one.exit_code == code then return running.ended({ is = "unclear", why = one.why }) end end
				if code then running.ended({ is = "returned", exit_code = code }) else running.ended({ is = "was ended", signal = signal or 0 }) end
			end,
		})
		if not program then return nil, trouble end
		local started = program
		running.run({ write = function(bytes) return started:write(bytes) end, press = nil, resize = function(to) started:resize(to) end, is_typing_shown = function() return started:is_typing_shown() end,
			hang_up = function() started:hang_up() end, end_now = function() started:end_now() end })
		ends[#ends + 1] = function() if not is_over then started:end_now() end end
		return running.terminal
	end
	--: is_function(begin, { terminal.NewTerminal }, { Optional(Terminal), Optional(String) })

	local terminals = {
		list = function(told) return results.later(tools, told, results.done(listed())) end,
		start = function(new, told)
			local own, why = begin(new)
			if not own then return results.later(tools, told, results.failed(why or "it didn't start")) end
			all[#all + 1] = own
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
