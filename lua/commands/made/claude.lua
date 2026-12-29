-- Made by lua/commands/from_manuals/typed.lua from 34 sources, claude accept-program.help to claude ultrareview.help. Change that or its sources, not this.
local words = require("commands.words")
local places = require("commands.places")

--: local Place = places.Place
--: local Call = words.Call
local M = {}

--: OfClaude = { is = "claude", words = List(String), places = List(Place) }
--: extends(OfClaude, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "claude", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfClaude })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("claude", {  }, list)
	 end
	--: is_function(command.call, { List(OfClaude) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfClaude })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfClaude })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfClaude })
	function command.permission_prompt_tool(value) return made({ "--permission-prompt-tool", words.text(value) }, {  }) end
	--: is_function(command.permission_prompt_tool, { String }, { OfClaude })
	function command.resume_session_at(value) return made({ "--resume-session-at", words.text(value) }, {  }) end
	--: is_function(command.resume_session_at, { String }, { OfClaude })
	function command.add_dir(value) return made({ "--add-dir", value.path }, { value }) end
	--: is_function(command.add_dir, { Place }, { OfClaude })
	function command.agent(value) return made({ "--agent", words.text(value) }, {  }) end
	--: is_function(command.agent, { String }, { OfClaude })
	function command.agents(value) return made({ "--agents", value.path }, { value }) end
	--: is_function(command.agents, { Place }, { OfClaude })
	function command.settings(value) return made({ "--settings", words.text(value) }, {  }) end
	--: is_function(command.settings, { String }, { OfClaude })
	function command.plugin_dir(value) return made({ "--plugin-dir", value.path }, { value }) end
	--: is_function(command.plugin_dir, { Place }, { OfClaude })
	function command.allow_account_switch() return made({ "--allow-account-switch" }, {}) end
	--: is_function(command.allow_account_switch, {  }, { OfClaude })
	function command.allow_dangerously_skip_permissions() return made({ "--allow-dangerously-skip-permissions" }, {}) end
	--: is_function(command.allow_dangerously_skip_permissions, {  }, { OfClaude })
	function command.allowedTools() return made({ "--allowedTools" }, {}) end
	--: is_function(command.allowedTools, {  }, { OfClaude })
	function command.allowed_tools(value) return made({ "--allowed-tools", words.text(value) }, {  }) end
	--: is_function(command.allowed_tools, { String }, { OfClaude })
	function command.append_system_prompt(value) return made({ "--append-system-prompt", value.path }, { value }) end
	--: is_function(command.append_system_prompt, { Place }, { OfClaude })
	function command.autocompact(value) return made({ "--autocompact", words.text(value) }, {  }) end
	--: is_function(command.autocompact, { String }, { OfClaude })
	function command.ax_screen_reader() return made({ "--ax-screen-reader" }, {}) end
	--: is_function(command.ax_screen_reader, {  }, { OfClaude })
	function command.bg() return made({ "--bg" }, {}) end
	--: is_function(command.bg, {  }, { OfClaude })
	function command.background() return made({ "--background" }, {}) end
	--: is_function(command.background, {  }, { OfClaude })
	function command.resume(value) return made({ "--resume", words.text(value) }, {  }) end
	--: is_function(command.resume, { String }, { OfClaude })
	function command.bare() return made({ "--bare" }, {}) end
	--: is_function(command.bare, {  }, { OfClaude })
	function command.system_prompt(value) if value then return made({ "--system-prompt" .. value.path }, { value }) end return made({ "--system-prompt" }, {}) end
	--: is_function(command.system_prompt, { Optional(Place) }, { OfClaude })
	function command.betas(value) return made({ "--betas", words.text(value) }, {  }) end
	--: is_function(command.betas, { String }, { OfClaude })
	function command.brief() return made({ "--brief" }, {}) end
	--: is_function(command.brief, {  }, { OfClaude })
	function command.chrome() return made({ "--chrome" }, {}) end
	--: is_function(command.chrome, {  }, { OfClaude })
	function command.cloud(value) if value then return made({ "--cloud", value }, {  }) end return made({ "--cloud" }, {}) end
	--: is_function(command.cloud, { Optional(OneOf("description", "session_id", "url")) }, { OfClaude })
	function command.continue() return made({ "--continue" }, {}) end
	--: is_function(command.continue, {  }, { OfClaude })
	function command.dangerously_skip_permissions() return made({ "--dangerously-skip-permissions" }, {}) end
	--: is_function(command.dangerously_skip_permissions, {  }, { OfClaude })
	function command.debug(value) if value then return made({ "--debug", words.text(value) }, {  }) end return made({ "--debug" }, {}) end
	--: is_function(command.debug, { Optional(String) }, { OfClaude })
	function command.debug_file(value) return made({ "--debug-file", value.path }, { value }) end
	--: is_function(command.debug_file, { Place }, { OfClaude })
	function command.desktop() return made({ "--desktop" }, {}) end
	--: is_function(command.desktop, {  }, { OfClaude })
	function command.disable_slash_commands() return made({ "--disable-slash-commands" }, {}) end
	--: is_function(command.disable_slash_commands, {  }, { OfClaude })
	function command.disallowedTools() return made({ "--disallowedTools" }, {}) end
	--: is_function(command.disallowedTools, {  }, { OfClaude })
	function command.disallowed_tools(value) return made({ "--disallowed-tools", words.text(value) }, {  }) end
	--: is_function(command.disallowed_tools, { String }, { OfClaude })
	function command.effort(value) return made({ "--effort", words.text(value) }, {  }) end
	--: is_function(command.effort, { String }, { OfClaude })
	function command.environment(value) return made({ "--environment", words.text(value) }, {  }) end
	--: is_function(command.environment, { String }, { OfClaude })
	function command.exclude_dynamic_system_prompt_sections() return made({ "--exclude-dynamic-system-prompt-sections" }, {}) end
	--: is_function(command.exclude_dynamic_system_prompt_sections, {  }, { OfClaude })
	function command.fallback_model(value) return made({ "--fallback-model", words.text(value) }, {  }) end
	--: is_function(command.fallback_model, { String }, { OfClaude })
	function command.file(value) return made({ "--file", words.text(value) }, {  }) end
	--: is_function(command.file, { String }, { OfClaude })
	function command.fork_session() return made({ "--fork-session" }, {}) end
	--: is_function(command.fork_session, {  }, { OfClaude })
	function command.forward_subagent_text() return made({ "--forward-subagent-text" }, {}) end
	--: is_function(command.forward_subagent_text, {  }, { OfClaude })
	function command.from_pr(value) if value then return made({ "--from-pr", words.text(value) }, {  }) end return made({ "--from-pr" }, {}) end
	--: is_function(command.from_pr, { Optional(String) }, { OfClaude })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfClaude })
	function command.ide() return made({ "--ide" }, {}) end
	--: is_function(command.ide, {  }, { OfClaude })
	function command.include_hook_events() return made({ "--include-hook-events" }, {}) end
	--: is_function(command.include_hook_events, {  }, { OfClaude })
	function command.output_format(value) return made({ "--output-format=" .. words.text(value) }, {  }) end
	--: is_function(command.output_format, { String }, { OfClaude })
	function command.include_partial_messages() return made({ "--include-partial-messages" }, {}) end
	--: is_function(command.include_partial_messages, {  }, { OfClaude })
	function command.input_format(value) return made({ "--input-format", words.text(value) }, {  }) end
	--: is_function(command.input_format, { String }, { OfClaude })
	function command.json_schema(value) return made({ "--json-schema", words.text(value) }, {  }) end
	--: is_function(command.json_schema, { String }, { OfClaude })
	function command.max_budget_usd(value) return made({ "--max-budget-usd", words.text(value) }, {  }) end
	--: is_function(command.max_budget_usd, { String }, { OfClaude })
	function command.mcp_config(value) return made({ "--mcp-config", words.text(value) }, {  }) end
	--: is_function(command.mcp_config, { String }, { OfClaude })
	function command.model(value) return made({ "--model", words.text(value) }, {  }) end
	--: is_function(command.model, { String }, { OfClaude })
	function command.name(value) return made({ "--name", words.text(value) }, {  }) end
	--: is_function(command.name, { String }, { OfClaude })
	function command.no_chrome() return made({ "--no-chrome" }, {}) end
	--: is_function(command.no_chrome, {  }, { OfClaude })
	function command.no_session_persistence() return made({ "--no-session-persistence" }, {}) end
	--: is_function(command.no_session_persistence, {  }, { OfClaude })
	function command.permission_mode(value) return made({ "--permission-mode", words.text(value) }, {  }) end
	--: is_function(command.permission_mode, { String }, { OfClaude })
	function command.permission_prompts(value) return made({ "--permission-prompts", words.text(value) }, {  }) end
	--: is_function(command.permission_prompts, { String }, { OfClaude })
	function command.print() return made({ "--print" }, {}) end
	--: is_function(command.print, {  }, { OfClaude })
	function command.plugin_url(value) return made({ "--plugin-url", words.text(value) }, {  }) end
	--: is_function(command.plugin_url, { String }, { OfClaude })
	function command.prompt_suggestions(value) if value then return made({ "--prompt-suggestions", words.text(value) }, {  }) end return made({ "--prompt-suggestions" }, {}) end
	--: is_function(command.prompt_suggestions, { Optional(String) }, { OfClaude })
	function command.remote_control(value) if value then return made({ "--remote-control", words.text(value) }, {  }) end return made({ "--remote-control" }, {}) end
	--: is_function(command.remote_control, { Optional(String) }, { OfClaude })
	function command.remote_control_session_name_prefix(value) return made({ "--remote-control-session-name-prefix", words.text(value) }, {  }) end
	--: is_function(command.remote_control_session_name_prefix, { String }, { OfClaude })
	function command.replay_user_messages() return made({ "--replay-user-messages" }, {}) end
	--: is_function(command.replay_user_messages, {  }, { OfClaude })
	function command.restricted() return made({ "--restricted" }, {}) end
	--: is_function(command.restricted, {  }, { OfClaude })
	function command.safe_mode() return made({ "--safe-mode" }, {}) end
	--: is_function(command.safe_mode, {  }, { OfClaude })
	function command.session_id(value) return made({ "--session-id", words.text(value) }, {  }) end
	--: is_function(command.session_id, { String }, { OfClaude })
	function command.setting_sources(value) return made({ "--setting-sources", words.text(value) }, {  }) end
	--: is_function(command.setting_sources, { String }, { OfClaude })
	function command.strict_mcp_config() return made({ "--strict-mcp-config" }, {}) end
	--: is_function(command.strict_mcp_config, {  }, { OfClaude })
	function command.system_prompt_snapshot(value) return made({ "--system-prompt-snapshot", words.text(value) }, {  }) end
	--: is_function(command.system_prompt_snapshot, { String }, { OfClaude })
	function command.teleport(value) if value then return made({ "--teleport", words.text(value) }, {  }) end return made({ "--teleport" }, {}) end
	--: is_function(command.teleport, { Optional(String) }, { OfClaude })
	function command.tmux() return made({ "--tmux" }, {}) end
	--: is_function(command.tmux, {  }, { OfClaude })
	function command.tools(value) return made({ "--tools", words.text(value) }, {  }) end
	--: is_function(command.tools, { String }, { OfClaude })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfClaude })
	function command.version() return made({ "--version" }, {}) end
	--: is_function(command.version, {  }, { OfClaude })
	function command.worktree(value) if value then return made({ "--worktree", words.text(value) }, {  }) end return made({ "--worktree" }, {}) end
	--: is_function(command.worktree, { Optional(String) }, { OfClaude })
	M.itself = command
end

--: OfClaudeAcceptProgram = { is = "claude accept-program", words = List(String), places = List(Place) }
--: extends(OfClaudeAcceptProgram, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "claude accept-program", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfClaudeAcceptProgram })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("claude", { "accept-program" }, list)
	 end
	--: is_function(command.call, { List(OfClaudeAcceptProgram) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfClaudeAcceptProgram })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfClaudeAcceptProgram })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfClaudeAcceptProgram })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfClaudeAcceptProgram })
	M.accept_program = command
end

--: OfClaudeAgents = { is = "claude agents", words = List(String), places = List(Place) }
--: extends(OfClaudeAgents, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "claude agents", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfClaudeAgents })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("claude", { "agents" }, list)
	 end
	--: is_function(command.call, { List(OfClaudeAgents) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfClaudeAgents })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfClaudeAgents })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfClaudeAgents })
	function command.add_dir(value) return made({ "--add-dir", value.path }, { value }) end
	--: is_function(command.add_dir, { Place }, { OfClaudeAgents })
	function command.agent(value) return made({ "--agent", words.text(value) }, {  }) end
	--: is_function(command.agent, { String }, { OfClaudeAgents })
	function command.all() return made({ "--all" }, {}) end
	--: is_function(command.all, {  }, { OfClaudeAgents })
	function command.allow_dangerously_skip_permissions() return made({ "--allow-dangerously-skip-permissions" }, {}) end
	--: is_function(command.allow_dangerously_skip_permissions, {  }, { OfClaudeAgents })
	function command.cwd(value) return made({ "--cwd", value.path }, { value }) end
	--: is_function(command.cwd, { Place }, { OfClaudeAgents })
	function command.dangerously_skip_permissions() return made({ "--dangerously-skip-permissions" }, {}) end
	--: is_function(command.dangerously_skip_permissions, {  }, { OfClaudeAgents })
	function command.effort(value) return made({ "--effort", words.text(value) }, {  }) end
	--: is_function(command.effort, { String }, { OfClaudeAgents })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfClaudeAgents })
	function command.json() return made({ "--json" }, {}) end
	--: is_function(command.json, {  }, { OfClaudeAgents })
	function command.mcp_config(value) return made({ "--mcp-config", words.text(value) }, {  }) end
	--: is_function(command.mcp_config, { String }, { OfClaudeAgents })
	function command.model(value) return made({ "--model", words.text(value) }, {  }) end
	--: is_function(command.model, { String }, { OfClaudeAgents })
	function command.permission_mode(value) return made({ "--permission-mode", words.text(value) }, {  }) end
	--: is_function(command.permission_mode, { String }, { OfClaudeAgents })
	function command.plugin_dir(value) return made({ "--plugin-dir", value.path }, { value }) end
	--: is_function(command.plugin_dir, { Place }, { OfClaudeAgents })
	function command.restricted() return made({ "--restricted" }, {}) end
	--: is_function(command.restricted, {  }, { OfClaudeAgents })
	function command.setting_sources(value) return made({ "--setting-sources", words.text(value) }, {  }) end
	--: is_function(command.setting_sources, { String }, { OfClaudeAgents })
	function command.settings(value) return made({ "--settings", words.text(value) }, {  }) end
	--: is_function(command.settings, { String }, { OfClaudeAgents })
	function command.strict_mcp_config() return made({ "--strict-mcp-config" }, {}) end
	--: is_function(command.strict_mcp_config, {  }, { OfClaudeAgents })
	M.agents = command
end

--: OfClaudeAttach = { is = "claude attach", words = List(String), places = List(Place) }
--: extends(OfClaudeAttach, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "claude attach", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfClaudeAttach })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("claude", { "attach" }, list)
	 end
	--: is_function(command.call, { List(OfClaudeAttach) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfClaudeAttach })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfClaudeAttach })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfClaudeAttach })
	M.attach = command
end

--: OfClaudeAuth = { is = "claude auth", words = List(String), places = List(Place) }
--: extends(OfClaudeAuth, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "claude auth", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfClaudeAuth })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("claude", { "auth" }, list)
	 end
	--: is_function(command.call, { List(OfClaudeAuth) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfClaudeAuth })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfClaudeAuth })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfClaudeAuth })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfClaudeAuth })
	M.auth = command
end

--: OfClaudeAuthHelp = { is = "claude auth help", words = List(String), places = List(Place) }
--: extends(OfClaudeAuthHelp, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "claude auth help", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfClaudeAuthHelp })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("claude", { "auth", "help" }, list)
	 end
	--: is_function(command.call, { List(OfClaudeAuthHelp) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfClaudeAuthHelp })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfClaudeAuthHelp })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfClaudeAuthHelp })
	M.auth_help = command
end

--: OfClaudeAuthLogin = { is = "claude auth login", words = List(String), places = List(Place) }
--: extends(OfClaudeAuthLogin, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "claude auth login", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfClaudeAuthLogin })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("claude", { "auth", "login" }, list)
	 end
	--: is_function(command.call, { List(OfClaudeAuthLogin) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfClaudeAuthLogin })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfClaudeAuthLogin })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfClaudeAuthLogin })
	function command.claudeai() return made({ "--claudeai" }, {}) end
	--: is_function(command.claudeai, {  }, { OfClaudeAuthLogin })
	function command.console() return made({ "--console" }, {}) end
	--: is_function(command.console, {  }, { OfClaudeAuthLogin })
	function command.email(value) return made({ "--email", words.text(value) }, {  }) end
	--: is_function(command.email, { String }, { OfClaudeAuthLogin })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfClaudeAuthLogin })
	function command.sso() return made({ "--sso" }, {}) end
	--: is_function(command.sso, {  }, { OfClaudeAuthLogin })
	M.auth_login = command
end

--: OfClaudeAuthLogout = { is = "claude auth logout", words = List(String), places = List(Place) }
--: extends(OfClaudeAuthLogout, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "claude auth logout", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfClaudeAuthLogout })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("claude", { "auth", "logout" }, list)
	 end
	--: is_function(command.call, { List(OfClaudeAuthLogout) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfClaudeAuthLogout })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfClaudeAuthLogout })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfClaudeAuthLogout })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfClaudeAuthLogout })
	M.auth_logout = command
end

--: OfClaudeAuthStatus = { is = "claude auth status", words = List(String), places = List(Place) }
--: extends(OfClaudeAuthStatus, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "claude auth status", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfClaudeAuthStatus })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("claude", { "auth", "status" }, list)
	 end
	--: is_function(command.call, { List(OfClaudeAuthStatus) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfClaudeAuthStatus })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfClaudeAuthStatus })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfClaudeAuthStatus })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfClaudeAuthStatus })
	function command.json() return made({ "--json" }, {}) end
	--: is_function(command.json, {  }, { OfClaudeAuthStatus })
	function command.text_() return made({ "--text" }, {}) end
	--: is_function(command.text_, {  }, { OfClaudeAuthStatus })
	M.auth_status = command
end

--: OfClaudeAutoMode = { is = "claude auto-mode", words = List(String), places = List(Place) }
--: extends(OfClaudeAutoMode, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "claude auto-mode", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfClaudeAutoMode })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("claude", { "auto-mode" }, list)
	 end
	--: is_function(command.call, { List(OfClaudeAutoMode) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfClaudeAutoMode })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfClaudeAutoMode })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfClaudeAutoMode })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfClaudeAutoMode })
	M.auto_mode = command
end

--: OfClaudeAutoModeConfig = { is = "claude auto-mode config", words = List(String), places = List(Place) }
--: extends(OfClaudeAutoModeConfig, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "claude auto-mode config", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfClaudeAutoModeConfig })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("claude", { "auto-mode", "config" }, list)
	 end
	--: is_function(command.call, { List(OfClaudeAutoModeConfig) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfClaudeAutoModeConfig })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfClaudeAutoModeConfig })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfClaudeAutoModeConfig })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfClaudeAutoModeConfig })
	M.auto_mode_config = command
end

--: OfClaudeAutoModeCritique = { is = "claude auto-mode critique", words = List(String), places = List(Place) }
--: extends(OfClaudeAutoModeCritique, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "claude auto-mode critique", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfClaudeAutoModeCritique })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("claude", { "auto-mode", "critique" }, list)
	 end
	--: is_function(command.call, { List(OfClaudeAutoModeCritique) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfClaudeAutoModeCritique })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfClaudeAutoModeCritique })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfClaudeAutoModeCritique })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfClaudeAutoModeCritique })
	function command.model(value) return made({ "--model", words.text(value) }, {  }) end
	--: is_function(command.model, { String }, { OfClaudeAutoModeCritique })
	M.auto_mode_critique = command
end

--: OfClaudeAutoModeDefaults = { is = "claude auto-mode defaults", words = List(String), places = List(Place) }
--: extends(OfClaudeAutoModeDefaults, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "claude auto-mode defaults", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfClaudeAutoModeDefaults })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("claude", { "auto-mode", "defaults" }, list)
	 end
	--: is_function(command.call, { List(OfClaudeAutoModeDefaults) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfClaudeAutoModeDefaults })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfClaudeAutoModeDefaults })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfClaudeAutoModeDefaults })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfClaudeAutoModeDefaults })
	function command.label(value) return made({ "--label", words.text(value) }, {  }) end
	--: is_function(command.label, { String }, { OfClaudeAutoModeDefaults })
	M.auto_mode_defaults = command
end

--: OfClaudeAutoModeHelp = { is = "claude auto-mode help", words = List(String), places = List(Place) }
--: extends(OfClaudeAutoModeHelp, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "claude auto-mode help", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfClaudeAutoModeHelp })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("claude", { "auto-mode", "help" }, list)
	 end
	--: is_function(command.call, { List(OfClaudeAutoModeHelp) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfClaudeAutoModeHelp })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfClaudeAutoModeHelp })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfClaudeAutoModeHelp })
	M.auto_mode_help = command
end

--: OfClaudeAutoModeReset = { is = "claude auto-mode reset", words = List(String), places = List(Place) }
--: extends(OfClaudeAutoModeReset, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "claude auto-mode reset", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfClaudeAutoModeReset })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("claude", { "auto-mode", "reset" }, list)
	 end
	--: is_function(command.call, { List(OfClaudeAutoModeReset) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfClaudeAutoModeReset })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfClaudeAutoModeReset })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfClaudeAutoModeReset })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfClaudeAutoModeReset })
	function command.yes() return made({ "--yes" }, {}) end
	--: is_function(command.yes, {  }, { OfClaudeAutoModeReset })
	M.auto_mode_reset = command
end

--: OfClaudeDoctor = { is = "claude doctor", words = List(String), places = List(Place) }
--: extends(OfClaudeDoctor, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "claude doctor", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfClaudeDoctor })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("claude", { "doctor" }, list)
	 end
	--: is_function(command.call, { List(OfClaudeDoctor) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfClaudeDoctor })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfClaudeDoctor })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfClaudeDoctor })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfClaudeDoctor })
	M.doctor = command
end

--: OfClaudeGateway = { is = "claude gateway", words = List(String), places = List(Place) }
--: extends(OfClaudeGateway, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "claude gateway", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfClaudeGateway })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("claude", { "gateway" }, list)
	 end
	--: is_function(command.call, { List(OfClaudeGateway) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfClaudeGateway })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfClaudeGateway })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfClaudeGateway })
	function command.check(value) return made({ "--check", words.text(value) }, {  }) end
	--: is_function(command.check, { String }, { OfClaudeGateway })
	function command.config(value) return made({ "--config", value.path }, { value }) end
	--: is_function(command.config, { Place }, { OfClaudeGateway })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfClaudeGateway })
	M.gateway = command
end

--: OfClaudeImport = { is = "claude import", words = List(String), places = List(Place) }
--: extends(OfClaudeImport, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "claude import", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfClaudeImport })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("claude", { "import" }, list)
	 end
	--: is_function(command.call, { List(OfClaudeImport) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfClaudeImport })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfClaudeImport })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfClaudeImport })
	function command.dry_run() return made({ "--dry-run" }, {}) end
	--: is_function(command.dry_run, {  }, { OfClaudeImport })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfClaudeImport })
	function command.yes() return made({ "--yes" }, {}) end
	--: is_function(command.yes, {  }, { OfClaudeImport })
	M.import = command
end

--: OfClaudeInstall = { is = "claude install", words = List(String), places = List(Place) }
--: extends(OfClaudeInstall, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "claude install", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfClaudeInstall })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("claude", { "install" }, list)
	 end
	--: is_function(command.call, { List(OfClaudeInstall) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfClaudeInstall })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfClaudeInstall })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfClaudeInstall })
	function command.force() return made({ "--force" }, {}) end
	--: is_function(command.force, {  }, { OfClaudeInstall })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfClaudeInstall })
	M.install = command
end

--: OfClaudeLogs = { is = "claude logs", words = List(String), places = List(Place) }
--: extends(OfClaudeLogs, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "claude logs", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfClaudeLogs })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("claude", { "logs" }, list)
	 end
	--: is_function(command.call, { List(OfClaudeLogs) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfClaudeLogs })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfClaudeLogs })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfClaudeLogs })
	M.logs = command
end

--: OfClaudeMcp = { is = "claude mcp", words = List(String), places = List(Place) }
--: extends(OfClaudeMcp, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "claude mcp", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfClaudeMcp })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("claude", { "mcp" }, list)
	 end
	--: is_function(command.call, { List(OfClaudeMcp) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfClaudeMcp })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfClaudeMcp })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfClaudeMcp })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfClaudeMcp })
	M.mcp = command
end

--: OfClaudeMcpAdd = { is = "claude mcp add", words = List(String), places = List(Place) }
--: extends(OfClaudeMcpAdd, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "claude mcp add", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfClaudeMcpAdd })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("claude", { "mcp", "add" }, list)
	 end
	--: is_function(command.call, { List(OfClaudeMcpAdd) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfClaudeMcpAdd })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfClaudeMcpAdd })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfClaudeMcpAdd })
	function command.callback_port(value) return made({ "--callback-port", words.text(value) }, {  }) end
	--: is_function(command.callback_port, { String }, { OfClaudeMcpAdd })
	function command.client_id(value) return made({ "--client-id", words.text(value) }, {  }) end
	--: is_function(command.client_id, { String }, { OfClaudeMcpAdd })
	function command.client_secret() return made({ "--client-secret" }, {}) end
	--: is_function(command.client_secret, {  }, { OfClaudeMcpAdd })
	function command.env(value) return made({ "--env", words.text(value) }, {  }) end
	--: is_function(command.env, { String }, { OfClaudeMcpAdd })
	function command.header(value) return made({ "--header", words.text(value) }, {  }) end
	--: is_function(command.header, { String }, { OfClaudeMcpAdd })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfClaudeMcpAdd })
	function command.scope(value) return made({ "--scope", words.text(value) }, {  }) end
	--: is_function(command.scope, { String }, { OfClaudeMcpAdd })
	function command.transport(value) return made({ "--transport", words.text(value) }, {  }) end
	--: is_function(command.transport, { String }, { OfClaudeMcpAdd })
	function command.web() return made({ "--web" }, {}) end
	--: is_function(command.web, {  }, { OfClaudeMcpAdd })
	M.mcp_add = command
end

--: OfClaudeMcpAddFromClaudeDesktop = { is = "claude mcp add-from-claude-desktop", words = List(String), places = List(Place) }
--: extends(OfClaudeMcpAddFromClaudeDesktop, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "claude mcp add-from-claude-desktop", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfClaudeMcpAddFromClaudeDesktop })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("claude", { "mcp", "add-from-claude-desktop" }, list)
	 end
	--: is_function(command.call, { List(OfClaudeMcpAddFromClaudeDesktop) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfClaudeMcpAddFromClaudeDesktop })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfClaudeMcpAddFromClaudeDesktop })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfClaudeMcpAddFromClaudeDesktop })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfClaudeMcpAddFromClaudeDesktop })
	function command.scope(value) return made({ "--scope", words.text(value) }, {  }) end
	--: is_function(command.scope, { String }, { OfClaudeMcpAddFromClaudeDesktop })
	M.mcp_add_from_claude_desktop = command
end

--: OfClaudeMcpAddJson = { is = "claude mcp add-json", words = List(String), places = List(Place) }
--: extends(OfClaudeMcpAddJson, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "claude mcp add-json", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfClaudeMcpAddJson })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("claude", { "mcp", "add-json" }, list)
	 end
	--: is_function(command.call, { List(OfClaudeMcpAddJson) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfClaudeMcpAddJson })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfClaudeMcpAddJson })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfClaudeMcpAddJson })
	function command.client_secret() return made({ "--client-secret" }, {}) end
	--: is_function(command.client_secret, {  }, { OfClaudeMcpAddJson })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfClaudeMcpAddJson })
	function command.scope(value) return made({ "--scope", words.text(value) }, {  }) end
	--: is_function(command.scope, { String }, { OfClaudeMcpAddJson })
	M.mcp_add_json = command
end

--: OfClaudeMcpGet = { is = "claude mcp get", words = List(String), places = List(Place) }
--: extends(OfClaudeMcpGet, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "claude mcp get", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfClaudeMcpGet })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("claude", { "mcp", "get" }, list)
	 end
	--: is_function(command.call, { List(OfClaudeMcpGet) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfClaudeMcpGet })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfClaudeMcpGet })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfClaudeMcpGet })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfClaudeMcpGet })
	M.mcp_get = command
end

--: OfClaudeMcpHelp = { is = "claude mcp help", words = List(String), places = List(Place) }
--: extends(OfClaudeMcpHelp, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "claude mcp help", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfClaudeMcpHelp })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("claude", { "mcp", "help" }, list)
	 end
	--: is_function(command.call, { List(OfClaudeMcpHelp) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfClaudeMcpHelp })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfClaudeMcpHelp })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfClaudeMcpHelp })
	M.mcp_help = command
end

--: OfClaudeMcpList = { is = "claude mcp list", words = List(String), places = List(Place) }
--: extends(OfClaudeMcpList, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "claude mcp list", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfClaudeMcpList })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("claude", { "mcp", "list" }, list)
	 end
	--: is_function(command.call, { List(OfClaudeMcpList) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfClaudeMcpList })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfClaudeMcpList })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfClaudeMcpList })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfClaudeMcpList })
	M.mcp_list = command
end

--: OfClaudeMcpLogin = { is = "claude mcp login", words = List(String), places = List(Place) }
--: extends(OfClaudeMcpLogin, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "claude mcp login", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfClaudeMcpLogin })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("claude", { "mcp", "login" }, list)
	 end
	--: is_function(command.call, { List(OfClaudeMcpLogin) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfClaudeMcpLogin })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfClaudeMcpLogin })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfClaudeMcpLogin })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfClaudeMcpLogin })
	function command.no_browser() return made({ "--no-browser" }, {}) end
	--: is_function(command.no_browser, {  }, { OfClaudeMcpLogin })
	M.mcp_login = command
end

--: OfClaudeMcpLogout = { is = "claude mcp logout", words = List(String), places = List(Place) }
--: extends(OfClaudeMcpLogout, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "claude mcp logout", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfClaudeMcpLogout })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("claude", { "mcp", "logout" }, list)
	 end
	--: is_function(command.call, { List(OfClaudeMcpLogout) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfClaudeMcpLogout })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfClaudeMcpLogout })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfClaudeMcpLogout })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfClaudeMcpLogout })
	M.mcp_logout = command
end

--: OfClaudeMcpRemove = { is = "claude mcp remove", words = List(String), places = List(Place) }
--: extends(OfClaudeMcpRemove, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "claude mcp remove", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfClaudeMcpRemove })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("claude", { "mcp", "remove" }, list)
	 end
	--: is_function(command.call, { List(OfClaudeMcpRemove) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfClaudeMcpRemove })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfClaudeMcpRemove })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfClaudeMcpRemove })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfClaudeMcpRemove })
	function command.scope(value) return made({ "--scope", words.text(value) }, {  }) end
	--: is_function(command.scope, { String }, { OfClaudeMcpRemove })
	M.mcp_remove = command
end

--: OfClaudeMcpResetProjectChoices = { is = "claude mcp reset-project-choices", words = List(String), places = List(Place) }
--: extends(OfClaudeMcpResetProjectChoices, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "claude mcp reset-project-choices", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfClaudeMcpResetProjectChoices })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("claude", { "mcp", "reset-project-choices" }, list)
	 end
	--: is_function(command.call, { List(OfClaudeMcpResetProjectChoices) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfClaudeMcpResetProjectChoices })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfClaudeMcpResetProjectChoices })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfClaudeMcpResetProjectChoices })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfClaudeMcpResetProjectChoices })
	M.mcp_reset_project_choices = command
end

--: OfClaudeMcpServe = { is = "claude mcp serve", words = List(String), places = List(Place) }
--: extends(OfClaudeMcpServe, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "claude mcp serve", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfClaudeMcpServe })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("claude", { "mcp", "serve" }, list)
	 end
	--: is_function(command.call, { List(OfClaudeMcpServe) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfClaudeMcpServe })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfClaudeMcpServe })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfClaudeMcpServe })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfClaudeMcpServe })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfClaudeMcpServe })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfClaudeMcpServe })
	M.mcp_serve = command
end

--: OfClaudePurge = { is = "claude purge", words = List(String), places = List(Place) }
--: extends(OfClaudePurge, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "claude purge", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfClaudePurge })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("claude", { "purge" }, list)
	 end
	--: is_function(command.call, { List(OfClaudePurge) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfClaudePurge })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfClaudePurge })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfClaudePurge })
	function command.all() return made({ "--all" }, {}) end
	--: is_function(command.all, {  }, { OfClaudePurge })
	function command.dry_run() return made({ "--dry-run" }, {}) end
	--: is_function(command.dry_run, {  }, { OfClaudePurge })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfClaudePurge })
	function command.interactive() return made({ "--interactive" }, {}) end
	--: is_function(command.interactive, {  }, { OfClaudePurge })
	function command.yes() return made({ "--yes" }, {}) end
	--: is_function(command.yes, {  }, { OfClaudePurge })
	M.purge = command
end

--: OfClaudeRespawn = { is = "claude respawn", words = List(String), places = List(Place) }
--: extends(OfClaudeRespawn, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "claude respawn", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfClaudeRespawn })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("claude", { "respawn" }, list)
	 end
	--: is_function(command.call, { List(OfClaudeRespawn) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfClaudeRespawn })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfClaudeRespawn })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfClaudeRespawn })
	function command.all() return made({ "--all" }, {}) end
	--: is_function(command.all, {  }, { OfClaudeRespawn })
	M.respawn = command
end

--: OfClaudeRm = { is = "claude rm", words = List(String), places = List(Place) }
--: extends(OfClaudeRm, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "claude rm", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfClaudeRm })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("claude", { "rm" }, list)
	 end
	--: is_function(command.call, { List(OfClaudeRm) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfClaudeRm })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfClaudeRm })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfClaudeRm })
	function command.discard_unpushed(value) return made({ "--discard-unpushed", words.text(value) }, {  }) end
	--: is_function(command.discard_unpushed, { String }, { OfClaudeRm })
	function command.force_remove_worktree(value) return made({ "--force-remove-worktree", words.text(value) }, {  }) end
	--: is_function(command.force_remove_worktree, { String }, { OfClaudeRm })
	M.rm = command
end

--: OfClaudeSetupToken = { is = "claude setup-token", words = List(String), places = List(Place) }
--: extends(OfClaudeSetupToken, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "claude setup-token", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfClaudeSetupToken })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("claude", { "setup-token" }, list)
	 end
	--: is_function(command.call, { List(OfClaudeSetupToken) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfClaudeSetupToken })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfClaudeSetupToken })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfClaudeSetupToken })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfClaudeSetupToken })
	M.setup_token = command
end

--: OfClaudeUltrareview = { is = "claude ultrareview", words = List(String), places = List(Place) }
--: extends(OfClaudeUltrareview, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "claude ultrareview", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfClaudeUltrareview })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("claude", { "ultrareview" }, list)
	 end
	--: is_function(command.call, { List(OfClaudeUltrareview) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfClaudeUltrareview })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfClaudeUltrareview })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfClaudeUltrareview })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfClaudeUltrareview })
	function command.json() return made({ "--json" }, {}) end
	--: is_function(command.json, {  }, { OfClaudeUltrareview })
	function command.no_post() return made({ "--no-post" }, {}) end
	--: is_function(command.no_post, {  }, { OfClaudeUltrareview })
	function command.post() return made({ "--post" }, {}) end
	--: is_function(command.post, {  }, { OfClaudeUltrareview })
	function command.timeout(value) return made({ "--timeout", words.text(value) }, {  }) end
	--: is_function(command.timeout, { String }, { OfClaudeUltrareview })
	function command.trust_workspace() return made({ "--trust-workspace" }, {}) end
	--: is_function(command.trust_workspace, {  }, { OfClaudeUltrareview })
	M.ultrareview = command
end

return M
