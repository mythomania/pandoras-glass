-- Starts a program of the desktop's menu apart from this one, on Linux: it goes on when this program ends, and what it writes goes nowhere.
--
--   starting(options) -> start(start, told), for applications.desktop_entries. options:
--     tools. open: linux.commands' open. shell: the path of a POSIX shell. environment: "NAME=value", what the program gets: that of this program, as the desktop would give it
--     directory: a Place where it runs if its entry names none
--     scope: the path of systemd-run where the user's systemd can be reached, or nil. With it the program gets a unit of its own, app-everything-NAME-N.scope in app.slice, as KDE and GNOME do it
--       (systemd.io/DESKTOP_ENVIRONMENTS), so that it's counted and limited by itself, and not as a part of this program
--   It's done once the shell has handed it on. A program that isn't there or ends at once is not noticed.
local command_words = require("commands.words")
local commands = require("commands.running")
local entries = require("applications.desktop_entries")
local places = require("commands.places")
local results = require("results")

--: Options = { tools = results.Tools, open = Function({ String }, { Optional(commands.Program), Optional(String), Optional(commands.Refusal) }), shell = String, environment = List(String), directory = places.Place, scope = Optional(String) }

-- $1: where it runs. The rest: the program and its words.
local SCRIPT = 'cd "$1" 2> /dev/null; shift; "$@" > /dev/null 2>&1 < /dev/null &'

return function(options)
	--: is(options, Options)
	local tools, count = options.tools, 0
	return function(start, told)
		--: is(start, entries.Start); is(told, results.Told(results.Nothing))
		local shell, why, refusal = options.open(options.shell)
		if not shell then return results.later(tools, told, refusal == "not_now" and { is = "not now", why = why or "" } or results.failed(why or "")) end
		local list = { command_words.raw("-c"), command_words.raw(SCRIPT), command_words.raw("sh"), command_words.raw(start.directory or ".") } --: is(list, List(command_words.Argument))
		local scope = options.scope
		if scope then
			count = count + 1
			-- Unit names take letters, digits and a few signs (systemd.unit(5)); the number keeps two runs of one program apart.
			local name = start.key:gsub("%.desktop$", ""):gsub("[^%w_.]", "_")
			for _, word in ipairs({ scope, "--user", "--scope", "--quiet", "--collect", "--slice=app.slice", "--unit=app-everything-" .. name .. "-" .. math.floor(tools.now_ms()) .. count .. ".scope", "--" }) do list[#list + 1] = command_words.raw(word) end
		end
		list[#list + 1] = command_words.raw(start.path)
		for _, word in ipairs(start.words) do list[#list + 1] = command_words.raw(word) end
		local is_told = false
		local started, problem = shell:run(command_words.call(shell.name, {}, list), { directory = options.directory, environment = options.environment }, { ended = function(own)
			if is_told then return end
			is_told = true
			told(own.code == 0 and results.nothing or own.stopped and { is = "stopped" } or results.failed("the shell that starts it ended with " .. tostring(own.code or own.signal)))
		end })
		if not started then return results.later(tools, told, results.failed(problem or "")) end
		return { stop = function() started:stop() end }
	end
end
