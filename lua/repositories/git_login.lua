-- Asking another repository with git, which also jj runs for that, and with a login if it needs one.
--
--   git_login.ask(runner, steps, call, source, login, fail, next): next(nil) once it's done, or next(for what a login is needed)
local hash = require("web.hash")
local repositories = require("repositories.repository")
local results = require("results")
local running = require("repositories.running")
local words = require("commands.words")

local M = {}

function M.ask(runner, steps, call, source, login, fail, next_)
	--: is(runner, running.Runner)
	--: is(steps, results.Steps)
	--: is(call, words.Call)
	--: is(source, repositories.NewSource)
	--: is(login, Optional(results.Login))
	--: is(fail, Function({ results.Trouble }, {}))
	--: is(next_, Function({ Optional(String) }, {}))
	local environment = {}
	--: is(environment, List(String))
	if login then
		local url = source.address
		if not url:find("^https?://") then return fail(results.failed("there is no way to log in at " .. url)) end
		-- Others can see the words of a command, but not its environment. The header would go along to wherever the server sends it.
		environment = { "GIT_CONFIG_COUNT=2", "GIT_CONFIG_KEY_0=http." .. url .. ".extraHeader", "GIT_CONFIG_VALUE_0=Authorization: Basic " .. hash.base64(login.user_name .. ":" .. login.password),
			"GIT_CONFIG_KEY_1=http.followRedirects", "GIT_CONFIG_VALUE_1=false" }
	end
	running.ask(runner, steps, call, { is_change = true, environment = environment, network = true }, function(trouble)
		local why = trouble.is == "failed" and trouble.why or ""
		local for_what = why:match("could not read Username for '([^\n]-)'") or why:match("could not read Password for '([^\n]-)'") or why:match("Authentication failed for '([^\n]-)'")
		if for_what then next_(for_what) else fail(trouble) end
	end, function() next_(nil) end)
end
--: is_function(M.ask, { running.Runner, results.Steps, words.Call, repositories.NewSource, Optional(results.Login), Function({ results.Trouble }, {}), Function({ Optional(String) }, {}) }, {})

return M
