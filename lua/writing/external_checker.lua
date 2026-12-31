-- Problems that an installed program finds in a text: a linter or a compiler, as a helper.Helper. One Checker says how one such program is called and what its output means; lua/writing/checkers has them.
--
--   Checker: name: what the settings call it. program: the name it's found by in the search path
--     settings_files: the names of its own settings files in the folder of a text or one above, so that a run that is shut in can be handed them
--     home_settings: the person's own settings for it, as names below their home folder; config_settings: the same below their folder for settings (XDG_CONFIG_HOME). Files or folders
--     fits(name, text) -> whether it knows this text at all: the settings choose by language, and a checker for shell scripts may not know every shell
--     words(name, text) -> what it's called with. The text arrives on its standard input, as it may not be saved, and it runs in the folder of the file
--     read(ended, lines) -> the problems that it wrote, or nil and why its output isn't understood
--   Ended: output, said: its standard output and error output. code: what it returned
--   checked.lines(text) -> Lines: byte_at(line, column) -> the byte (0 is the first) of that place; both count from 1, the column in characters. Beyond a line's end is its end
--   checked.helper({ tools, checker, start, limits }) -> a helper.Helper
--     start(name, text) -> where and as what it runs for this text, or nil: it isn't for it, or isn't installed, and then nothing is wrong. Asked for each run. reads: what else it's handed to read
--     limits(): seconds: a run that takes longer is ended. output_bytes: so is one that writes more. Both then find nothing
--   A run is ended when its text is changed or closed. Nothing waits for one.
local commands = require("commands.process_runner")
local helpers = require("writing.language_assistant")
local places = require("commands.path_capabilities")
local results = require("results")

local M = {}

--: Ended = { output = String, said = String, code = Number }
--: Change = { from_byte = Number, to_byte = Number, text = String }
--: Fix = { title = String, changes = List(Change) }
--: Found = {
--:     from_byte = Number,
--:     to_byte = Number,
--:     kind = helpers.ProblemKind,
--:     message = String,
--:     fixes = List(Fix),
--: }
--: Lines = { byte_at = Function({ Number, Number }, { Number }) }
--: Checker = {
--:     name = String,
--:     program = String,
--:     settings_files = List(String),
--:     home_settings = List(String),
--:     config_settings = List(String),
--:     fits = Function({ String, String }, { Boolean }),
--:     words = Function({ String, String }, { List(String) }),
--:     read = Function({ Ended, Lines }, { Optional(List(Found)), Optional(String) }),
--: }
--: Started = {
--:     program = commands.Program,
--:     directory = places.PathCapability,
--:     readable_paths = List(places.PathCapability),
--:     environment = List(String),
--: }
--: Limits = { seconds = Number, output_bytes = Number }
--: Options = {
--:     event_loop = results.EventLoop,
--:     checker = Checker,
--:     start = Function({ String, String }, { Optional(Started) }),
--:     limits = Function({}, { Limits }),
--: }

function M.lines(text)
	--: is(text, String)
	--: returns(Lines)
	local starts = nil --: is(starts, Optional(List(Number)))
	local function byte_at(line, column)
		--: is(line, Number); is(column, Number)
		--: returns(Number)
		local known = starts
		if not known then
			known = { 0 }
			for at in text:gmatch("\n()") do known[#known + 1] = at - 1 end
			starts = known
		end
		local from = known[math.max(1, math.min(line, #known))] or 0
		local ends = (known[line + 1] or #text + 1) - 1
		if ends > from and text:byte(ends) == 13 then ends = ends - 1 end
		local at = from
		for _ = 2, column do
			if at >= ends then break end
			at = at + 1
			-- The rest of a character of several bytes.
			while at < ends and (text:byte(at + 1) or 0) >= 128 and (text:byte(at + 1) or 0) < 192 do at = at + 1 end
		end
		return math.min(at, math.max(from, ends))
	end
	return { byte_at = byte_at }
end

local OLD = "this text was changed or closed since"

function M.helper(options)
	--: is(options, Options)
	--: returns(helpers.LanguageAssistant)
	local tools, checker = options.event_loop, options.checker
	local is_closed = false
	local function open_text(new)
		--: is(new, helpers.NewText)
		--: returns(helpers.OpenText)
		local is_old = false
		local function list_problems(told)
			--: is(told, results.ResultCallback(List(helpers.Problem)))
			--: returns(results.Operation)
			if is_old then return results.deliver_later(tools, told, results.failed(OLD)) end
			local started = checker.fits(new.name, new.content) and options.start(new.name, new.content) or nil
			if not started then return results.deliver_later(tools, told, results.success({})) end
			local limits = options.limits()
			local output, said, size, is_over, is_given_up = {}, {}, 0, false, false --: is(output, List(String)); is(said, List(String))
			local run = nil --: is(run, Optional(commands.RunningProcess))
			local function give_up()
				local own = run
				if is_over or is_given_up or not own then return end
				is_given_up = true
				own:stop()
			end
			local function take(into, bytes)
				--: is(into, List(String)); is(bytes, String)
				--: returns()
				size = size + #bytes
				if size > limits.output_bytes then return give_up() end
				into[#into + 1] = bytes
			end
			local why
			run, why = started.program:run({ program = started.program.name, arguments = checker.words(new.name, new.content), path_capabilities = started.readable_paths }, { process_working_directory = started.directory, environment = started.environment, accepts_input = true, allows_network = false }, {
				on_output = function(bytes) take(output, bytes) end, on_stderr = function(bytes) take(said, bytes) end, on_exit = function(ending)
					is_over = true
					if ending.was_stopped and not is_given_up then return told({ discriminator = "stopped" }) end
					local code = ending.process_exit_code
					if is_given_up or not code then return told(results.success({})) end
					local found, trouble = checker.read({ output = table.concat(output), said = table.concat(said), code = code }, M.lines(new.content))
					if not found then return told(results.failed(checker.name .. ": " .. (trouble or "its output isn't understood"))) end
					local all = {} --: is(all, List(helpers.Problem))
					for i, one in ipairs(found) do
						local fixes = {} --: is(fixes, List(helpers.Fix))
						for j, fix in ipairs(one.fixes) do
							local changes = {} --: is(changes, List(helpers.TextChange))
							for k, change in ipairs(fix.changes) do changes[k] = { name = new.name, from_byte = change.from_byte, to_byte = change.to_byte, text = change.text } end
							fixes[j] = { title = fix.title, changes = changes }
						end
						all[i] = { from_byte = one.from_byte, to_byte = one.to_byte, diagnostic_severity = one.kind, message = one.message, list_fixes = function(heard) return results.deliver_later(tools, heard, results.success(fixes)) end }
					end
					table.sort(all, function(a, b) return a.from_byte < b.from_byte end)
					told(results.success(all))
				end })
			local own = run
			if not own then return results.deliver_later(tools, told, results.failed(checker.name .. ": " .. (why or "it can't be started"))) end
			own:write(new.content)
			own:finish_input()
			tools.schedule(give_up, tools.now_ms() + limits.seconds * 1000)
			return { cancel = function() if not is_over then own:stop() end end }
		end
		return { name = new.name, content = new.content, list_problems = list_problems, change = function(content, told)
			if is_old or is_closed then return results.deliver_later(tools, told, results.failed(OLD)) end
			is_old = true
			return results.deliver_later(tools, told, results.success(open_text({ name = new.name, content = content })))
		end, close = function(told)
			is_old = true
			return results.deliver_later(tools, told, results.success_without_value)
		end, edit = nil, complete = nil, find_definitions = nil, find_uses = nil, explain = nil, rename = nil }
	end
	return { open = function(new, told)
		if is_closed then return results.deliver_later(tools, told, results.failed("it's closed")) end
		return results.deliver_later(tools, told, results.success(open_text(new)))
	end, close = function(told)
		is_closed = true
		return results.deliver_later(tools, told, results.success_without_value)
	end }
end

return M
