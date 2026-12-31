-- Asking another repository with git, which also jj runs for that, and with a login if it needs one.
--
--   git_login.over_ssh(ssh) -> what git gets in its environment to reach servers with SSH. ssh: nil if it may not. path: of OpenSSH's ssh. settings_path: a
--     file as ssh_config(5) has it, which says what keys to use and which servers are known, and then nothing else is read; nil for the user's own.
--     agent_path: the socket of an agent that has the keys. Nothing is asked for: a server that isn't known, or a key that has a passphrase and
--     isn't with the agent, fails
--   git_login.ask(runner, steps, call, source, login, fail, next): next(nil) once it's done, or next(for what a login is needed)
local hash = require("web.hash")
local repositories = require("repositories.repository")
local results = require("results")
local running = require("repositories.command_queue")
local words = require("commands.argument_list")

local M = {}

--: Ssh = { path = String, settings_path = Optional(String), agent_path = Optional(String) }
function M.over_ssh(ssh)
	--: is(ssh, Optional(Ssh))
	--: returns(List(String))
	-- Else a repository that came from somebody else could say what runs, with core.sshCommand.
	if not ssh then return { "GIT_SSH_VARIANT=ssh", "GIT_SSH_COMMAND=echo this repository may not use SSH >&2; exit 1;" } end
	-- A shell reads this.
	local function quoted(text)
		--: is(text, String)
		--: returns(String)
		return "'" .. text:gsub("'", "'\\''") .. "'"
	end
	local settings_path, agent_path = ssh.settings_path, ssh.agent_path
	local all = { "GIT_SSH_VARIANT=ssh", "GIT_SSH_COMMAND=" .. quoted(ssh.path) .. (settings_path and " -F " .. quoted(settings_path) or "") .. " -o BatchMode=yes" }
	if agent_path then all[#all + 1] = "SSH_AUTH_SOCK=" .. agent_path end
	return all
end

function M.ask(runner, steps, call, source, login, fail, next_)
	--: is(runner, running.Runner)
	--: is(steps, results.OperationSequence)
	--: is(call, words.Call)
	--: is(source, repositories.NewSource)
	--: is(login, Optional(results.Credentials))
	--: is(fail, Function({ results.ErrorResult }, {}))
	--: is(next_, Function({ Optional(String) }, {}))
	--: returns()
	local environment = {}
	--: is(environment, List(String))
	if login then
		local url = source.address
		if not url:find("^https?://") then return fail(results.failed("there is no way to log in at " .. url)) end
		-- Others can see the words of a command, but not its environment. The header would go along to wherever the server sends it.
		environment = { "GIT_CONFIG_COUNT=2", "GIT_CONFIG_KEY_0=http." .. url .. ".extraHeader", "GIT_CONFIG_VALUE_0=Authorization: Basic " .. hash.base64_from_bytes(login.user_name .. ":" .. login.password),
			"GIT_CONFIG_KEY_1=http.followRedirects", "GIT_CONFIG_VALUE_1=false" }
	end
	running.ask(runner, steps, call, { has_side_effects = true, environment = environment, network = true }, function(trouble)
		local why = trouble.discriminator == "failed" and trouble.error_message or ""
		local for_what = why:match("could not read Username for '([^\n]-)'") or why:match("could not read Password for '([^\n]-)'") or why:match("Authentication failed for '([^\n]-)'")
		if for_what then return next_(for_what) end
		-- What git says when it reaches nobody, over HTTP and over SSH.
		if why:find("Failed to connect to", 1, true) or why:find("ould not resolve host", 1, true) or why:find("ssh: connect to host", 1, true) then return fail({ discriminator = "not now", error_message = why, retry_after_ms = nil }) end
		if why:find("unexpected disconnect", 1, true) or why:find("hung up unexpectedly", 1, true) then return fail({ discriminator = "unclear", error_message = why }) end
		fail(trouble)
	end, function() next_(nil) end)
end

return M
