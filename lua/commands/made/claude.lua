-- Made by lua/commands/from_manuals/write_lua.lua from 34 sources, claude accept-program.help to claude ultrareview.help. Change that or its sources, not this.
local words = require("commands.argument_list")
local places = require("commands.path_capabilities")

--: local Place = places.PathCapability
--: local Call = words.Call
local M = {}

--: OfClaude = { is = "claude", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfClaude, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfClaude)
		return { is = "claude", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfClaude))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("claude", {  }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfClaude)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfClaude)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfClaude)
		return made({ words.checked_text(value) }, {})
	end
	function command.permission_prompt_tool(value)
		--: is(value, String)
		--: returns(OfClaude)
		return made({ "--permission-prompt-tool", words.checked_text(value) }, {  })
	end
	function command.resume_session_at(value)
		--: is(value, String)
		--: returns(OfClaude)
		return made({ "--resume-session-at", words.checked_text(value) }, {  })
	end
	function command.add_dir(value)
		--: is(value, Place)
		--: returns(OfClaude)
		return made({ "--add-dir", value.path }, { value })
	end
	function command.agent(value)
		--: is(value, String)
		--: returns(OfClaude)
		return made({ "--agent", words.checked_text(value) }, {  })
	end
	function command.agents(value)
		--: is(value, Place)
		--: returns(OfClaude)
		return made({ "--agents", value.path }, { value })
	end
	function command.settings(value)
		--: is(value, String)
		--: returns(OfClaude)
		return made({ "--settings", words.checked_text(value) }, {  })
	end
	function command.plugin_dir(value)
		--: is(value, Place)
		--: returns(OfClaude)
		return made({ "--plugin-dir", value.path }, { value })
	end
	function command.allow_account_switch()
		--: returns(OfClaude)
		return made({ "--allow-account-switch" }, {})
	end
	function command.allow_dangerously_skip_permissions()
		--: returns(OfClaude)
		return made({ "--allow-dangerously-skip-permissions" }, {})
	end
	function command.allowedTools()
		--: returns(OfClaude)
		return made({ "--allowedTools" }, {})
	end
	function command.allowed_tools(value)
		--: is(value, String)
		--: returns(OfClaude)
		return made({ "--allowed-tools", words.checked_text(value) }, {  })
	end
	function command.append_system_prompt(value)
		--: is(value, Place)
		--: returns(OfClaude)
		return made({ "--append-system-prompt", value.path }, { value })
	end
	function command.autocompact(value)
		--: is(value, String)
		--: returns(OfClaude)
		return made({ "--autocompact", words.checked_text(value) }, {  })
	end
	function command.ax_screen_reader()
		--: returns(OfClaude)
		return made({ "--ax-screen-reader" }, {})
	end
	function command.bg()
		--: returns(OfClaude)
		return made({ "--bg" }, {})
	end
	function command.background()
		--: returns(OfClaude)
		return made({ "--background" }, {})
	end
	function command.resume(value)
		--: is(value, String)
		--: returns(OfClaude)
		return made({ "--resume", words.checked_text(value) }, {  })
	end
	function command.bare()
		--: returns(OfClaude)
		return made({ "--bare" }, {})
	end
	function command.system_prompt(value)
		--: is(value, Optional(Place))
		--: returns(OfClaude)
		if value then return made({ "--system-prompt" .. value.path }, { value }) end return made({ "--system-prompt" }, {})
	end
	function command.betas(value)
		--: is(value, String)
		--: returns(OfClaude)
		return made({ "--betas", words.checked_text(value) }, {  })
	end
	function command.brief()
		--: returns(OfClaude)
		return made({ "--brief" }, {})
	end
	function command.chrome()
		--: returns(OfClaude)
		return made({ "--chrome" }, {})
	end
	function command.cloud(value)
		--: is(value, Optional(OneOf("description", "session_id", "url")))
		--: returns(OfClaude)
		if value then return made({ "--cloud", value }, {  }) end return made({ "--cloud" }, {})
	end
	function command.continue()
		--: returns(OfClaude)
		return made({ "--continue" }, {})
	end
	function command.dangerously_skip_permissions()
		--: returns(OfClaude)
		return made({ "--dangerously-skip-permissions" }, {})
	end
	function command.debug(value)
		--: is(value, Optional(String))
		--: returns(OfClaude)
		if value then return made({ "--debug", words.checked_text(value) }, {  }) end return made({ "--debug" }, {})
	end
	function command.debug_file(value)
		--: is(value, Place)
		--: returns(OfClaude)
		return made({ "--debug-file", value.path }, { value })
	end
	function command.desktop()
		--: returns(OfClaude)
		return made({ "--desktop" }, {})
	end
	function command.disable_slash_commands()
		--: returns(OfClaude)
		return made({ "--disable-slash-commands" }, {})
	end
	function command.disallowedTools()
		--: returns(OfClaude)
		return made({ "--disallowedTools" }, {})
	end
	function command.disallowed_tools(value)
		--: is(value, String)
		--: returns(OfClaude)
		return made({ "--disallowed-tools", words.checked_text(value) }, {  })
	end
	function command.effort(value)
		--: is(value, String)
		--: returns(OfClaude)
		return made({ "--effort", words.checked_text(value) }, {  })
	end
	function command.environment(value)
		--: is(value, String)
		--: returns(OfClaude)
		return made({ "--environment", words.checked_text(value) }, {  })
	end
	function command.exclude_dynamic_system_prompt_sections()
		--: returns(OfClaude)
		return made({ "--exclude-dynamic-system-prompt-sections" }, {})
	end
	function command.fallback_model(value)
		--: is(value, String)
		--: returns(OfClaude)
		return made({ "--fallback-model", words.checked_text(value) }, {  })
	end
	function command.file(value)
		--: is(value, String)
		--: returns(OfClaude)
		return made({ "--file", words.checked_text(value) }, {  })
	end
	function command.fork_session()
		--: returns(OfClaude)
		return made({ "--fork-session" }, {})
	end
	function command.forward_subagent_text()
		--: returns(OfClaude)
		return made({ "--forward-subagent-text" }, {})
	end
	function command.from_pr(value)
		--: is(value, Optional(String))
		--: returns(OfClaude)
		if value then return made({ "--from-pr", words.checked_text(value) }, {  }) end return made({ "--from-pr" }, {})
	end
	function command.help()
		--: returns(OfClaude)
		return made({ "--help" }, {})
	end
	function command.ide()
		--: returns(OfClaude)
		return made({ "--ide" }, {})
	end
	function command.include_hook_events()
		--: returns(OfClaude)
		return made({ "--include-hook-events" }, {})
	end
	function command.output_format(value)
		--: is(value, String)
		--: returns(OfClaude)
		return made({ "--output-format=" .. words.checked_text(value) }, {  })
	end
	function command.include_partial_messages()
		--: returns(OfClaude)
		return made({ "--include-partial-messages" }, {})
	end
	function command.input_format(value)
		--: is(value, String)
		--: returns(OfClaude)
		return made({ "--input-format", words.checked_text(value) }, {  })
	end
	function command.json_schema(value)
		--: is(value, String)
		--: returns(OfClaude)
		return made({ "--json-schema", words.checked_text(value) }, {  })
	end
	function command.max_budget_usd(value)
		--: is(value, String)
		--: returns(OfClaude)
		return made({ "--max-budget-usd", words.checked_text(value) }, {  })
	end
	function command.mcp_config(value)
		--: is(value, String)
		--: returns(OfClaude)
		return made({ "--mcp-config", words.checked_text(value) }, {  })
	end
	function command.model(value)
		--: is(value, String)
		--: returns(OfClaude)
		return made({ "--model", words.checked_text(value) }, {  })
	end
	function command.name(value)
		--: is(value, String)
		--: returns(OfClaude)
		return made({ "--name", words.checked_text(value) }, {  })
	end
	function command.no_chrome()
		--: returns(OfClaude)
		return made({ "--no-chrome" }, {})
	end
	function command.no_session_persistence()
		--: returns(OfClaude)
		return made({ "--no-session-persistence" }, {})
	end
	function command.permission_mode(value)
		--: is(value, String)
		--: returns(OfClaude)
		return made({ "--permission-mode", words.checked_text(value) }, {  })
	end
	function command.permission_prompts(value)
		--: is(value, String)
		--: returns(OfClaude)
		return made({ "--permission-prompts", words.checked_text(value) }, {  })
	end
	function command.print()
		--: returns(OfClaude)
		return made({ "--print" }, {})
	end
	function command.plugin_url(value)
		--: is(value, String)
		--: returns(OfClaude)
		return made({ "--plugin-url", words.checked_text(value) }, {  })
	end
	function command.prompt_suggestions(value)
		--: is(value, Optional(String))
		--: returns(OfClaude)
		if value then return made({ "--prompt-suggestions", words.checked_text(value) }, {  }) end return made({ "--prompt-suggestions" }, {})
	end
	function command.remote_control(value)
		--: is(value, Optional(String))
		--: returns(OfClaude)
		if value then return made({ "--remote-control", words.checked_text(value) }, {  }) end return made({ "--remote-control" }, {})
	end
	function command.remote_control_session_name_prefix(value)
		--: is(value, String)
		--: returns(OfClaude)
		return made({ "--remote-control-session-name-prefix", words.checked_text(value) }, {  })
	end
	function command.replay_user_messages()
		--: returns(OfClaude)
		return made({ "--replay-user-messages" }, {})
	end
	function command.restricted()
		--: returns(OfClaude)
		return made({ "--restricted" }, {})
	end
	function command.safe_mode()
		--: returns(OfClaude)
		return made({ "--safe-mode" }, {})
	end
	function command.session_id(value)
		--: is(value, String)
		--: returns(OfClaude)
		return made({ "--session-id", words.checked_text(value) }, {  })
	end
	function command.setting_sources(value)
		--: is(value, String)
		--: returns(OfClaude)
		return made({ "--setting-sources", words.checked_text(value) }, {  })
	end
	function command.strict_mcp_config()
		--: returns(OfClaude)
		return made({ "--strict-mcp-config" }, {})
	end
	function command.system_prompt_snapshot(value)
		--: is(value, String)
		--: returns(OfClaude)
		return made({ "--system-prompt-snapshot", words.checked_text(value) }, {  })
	end
	function command.teleport(value)
		--: is(value, Optional(String))
		--: returns(OfClaude)
		if value then return made({ "--teleport", words.checked_text(value) }, {  }) end return made({ "--teleport" }, {})
	end
	function command.tmux()
		--: returns(OfClaude)
		return made({ "--tmux" }, {})
	end
	function command.tools(value)
		--: is(value, String)
		--: returns(OfClaude)
		return made({ "--tools", words.checked_text(value) }, {  })
	end
	function command.verbose()
		--: returns(OfClaude)
		return made({ "--verbose" }, {})
	end
	function command.version()
		--: returns(OfClaude)
		return made({ "--version" }, {})
	end
	function command.worktree(value)
		--: is(value, Optional(String))
		--: returns(OfClaude)
		if value then return made({ "--worktree", words.checked_text(value) }, {  }) end return made({ "--worktree" }, {})
	end
	M.itself = command
end

--: OfClaudeAcceptProgram = { is = "claude accept-program", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfClaudeAcceptProgram, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfClaudeAcceptProgram)
		return { is = "claude accept-program", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfClaudeAcceptProgram))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("claude", { "accept-program" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfClaudeAcceptProgram)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfClaudeAcceptProgram)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfClaudeAcceptProgram)
		return made({ words.checked_text(value) }, {})
	end
	function command.help()
		--: returns(OfClaudeAcceptProgram)
		return made({ "--help" }, {})
	end
	M.accept_program = command
end

--: OfClaudeAgents = { is = "claude agents", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfClaudeAgents, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfClaudeAgents)
		return { is = "claude agents", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfClaudeAgents))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("claude", { "agents" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfClaudeAgents)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfClaudeAgents)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfClaudeAgents)
		return made({ words.checked_text(value) }, {})
	end
	function command.add_dir(value)
		--: is(value, Place)
		--: returns(OfClaudeAgents)
		return made({ "--add-dir", value.path }, { value })
	end
	function command.agent(value)
		--: is(value, String)
		--: returns(OfClaudeAgents)
		return made({ "--agent", words.checked_text(value) }, {  })
	end
	function command.all()
		--: returns(OfClaudeAgents)
		return made({ "--all" }, {})
	end
	function command.allow_dangerously_skip_permissions()
		--: returns(OfClaudeAgents)
		return made({ "--allow-dangerously-skip-permissions" }, {})
	end
	function command.cwd(value)
		--: is(value, Place)
		--: returns(OfClaudeAgents)
		return made({ "--cwd", value.path }, { value })
	end
	function command.dangerously_skip_permissions()
		--: returns(OfClaudeAgents)
		return made({ "--dangerously-skip-permissions" }, {})
	end
	function command.effort(value)
		--: is(value, String)
		--: returns(OfClaudeAgents)
		return made({ "--effort", words.checked_text(value) }, {  })
	end
	function command.help()
		--: returns(OfClaudeAgents)
		return made({ "--help" }, {})
	end
	function command.json()
		--: returns(OfClaudeAgents)
		return made({ "--json" }, {})
	end
	function command.mcp_config(value)
		--: is(value, String)
		--: returns(OfClaudeAgents)
		return made({ "--mcp-config", words.checked_text(value) }, {  })
	end
	function command.model(value)
		--: is(value, String)
		--: returns(OfClaudeAgents)
		return made({ "--model", words.checked_text(value) }, {  })
	end
	function command.permission_mode(value)
		--: is(value, String)
		--: returns(OfClaudeAgents)
		return made({ "--permission-mode", words.checked_text(value) }, {  })
	end
	function command.plugin_dir(value)
		--: is(value, Place)
		--: returns(OfClaudeAgents)
		return made({ "--plugin-dir", value.path }, { value })
	end
	function command.restricted()
		--: returns(OfClaudeAgents)
		return made({ "--restricted" }, {})
	end
	function command.setting_sources(value)
		--: is(value, String)
		--: returns(OfClaudeAgents)
		return made({ "--setting-sources", words.checked_text(value) }, {  })
	end
	function command.settings(value)
		--: is(value, String)
		--: returns(OfClaudeAgents)
		return made({ "--settings", words.checked_text(value) }, {  })
	end
	function command.strict_mcp_config()
		--: returns(OfClaudeAgents)
		return made({ "--strict-mcp-config" }, {})
	end
	M.agents = command
end

--: OfClaudeAttach = { is = "claude attach", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfClaudeAttach, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfClaudeAttach)
		return { is = "claude attach", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfClaudeAttach))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("claude", { "attach" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfClaudeAttach)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfClaudeAttach)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfClaudeAttach)
		return made({ words.checked_text(value) }, {})
	end
	M.attach = command
end

--: OfClaudeAuth = { is = "claude auth", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfClaudeAuth, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfClaudeAuth)
		return { is = "claude auth", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfClaudeAuth))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("claude", { "auth" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfClaudeAuth)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfClaudeAuth)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfClaudeAuth)
		return made({ words.checked_text(value) }, {})
	end
	function command.help()
		--: returns(OfClaudeAuth)
		return made({ "--help" }, {})
	end
	M.auth = command
end

--: OfClaudeAuthHelp = { is = "claude auth help", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfClaudeAuthHelp, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfClaudeAuthHelp)
		return { is = "claude auth help", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfClaudeAuthHelp))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("claude", { "auth", "help" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfClaudeAuthHelp)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfClaudeAuthHelp)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfClaudeAuthHelp)
		return made({ words.checked_text(value) }, {})
	end
	M.auth_help = command
end

--: OfClaudeAuthLogin = { is = "claude auth login", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfClaudeAuthLogin, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfClaudeAuthLogin)
		return { is = "claude auth login", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfClaudeAuthLogin))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("claude", { "auth", "login" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfClaudeAuthLogin)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfClaudeAuthLogin)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfClaudeAuthLogin)
		return made({ words.checked_text(value) }, {})
	end
	function command.claudeai()
		--: returns(OfClaudeAuthLogin)
		return made({ "--claudeai" }, {})
	end
	function command.console()
		--: returns(OfClaudeAuthLogin)
		return made({ "--console" }, {})
	end
	function command.email(value)
		--: is(value, String)
		--: returns(OfClaudeAuthLogin)
		return made({ "--email", words.checked_text(value) }, {  })
	end
	function command.help()
		--: returns(OfClaudeAuthLogin)
		return made({ "--help" }, {})
	end
	function command.sso()
		--: returns(OfClaudeAuthLogin)
		return made({ "--sso" }, {})
	end
	M.auth_login = command
end

--: OfClaudeAuthLogout = { is = "claude auth logout", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfClaudeAuthLogout, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfClaudeAuthLogout)
		return { is = "claude auth logout", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfClaudeAuthLogout))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("claude", { "auth", "logout" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfClaudeAuthLogout)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfClaudeAuthLogout)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfClaudeAuthLogout)
		return made({ words.checked_text(value) }, {})
	end
	function command.help()
		--: returns(OfClaudeAuthLogout)
		return made({ "--help" }, {})
	end
	M.auth_logout = command
end

--: OfClaudeAuthStatus = { is = "claude auth status", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfClaudeAuthStatus, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfClaudeAuthStatus)
		return { is = "claude auth status", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfClaudeAuthStatus))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("claude", { "auth", "status" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfClaudeAuthStatus)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfClaudeAuthStatus)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfClaudeAuthStatus)
		return made({ words.checked_text(value) }, {})
	end
	function command.help()
		--: returns(OfClaudeAuthStatus)
		return made({ "--help" }, {})
	end
	function command.json()
		--: returns(OfClaudeAuthStatus)
		return made({ "--json" }, {})
	end
	function command.text_()
		--: returns(OfClaudeAuthStatus)
		return made({ "--text" }, {})
	end
	M.auth_status = command
end

--: OfClaudeAutoMode = { is = "claude auto-mode", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfClaudeAutoMode, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfClaudeAutoMode)
		return { is = "claude auto-mode", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfClaudeAutoMode))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("claude", { "auto-mode" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfClaudeAutoMode)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfClaudeAutoMode)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfClaudeAutoMode)
		return made({ words.checked_text(value) }, {})
	end
	function command.help()
		--: returns(OfClaudeAutoMode)
		return made({ "--help" }, {})
	end
	M.auto_mode = command
end

--: OfClaudeAutoModeConfig = { is = "claude auto-mode config", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfClaudeAutoModeConfig, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfClaudeAutoModeConfig)
		return { is = "claude auto-mode config", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfClaudeAutoModeConfig))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("claude", { "auto-mode", "config" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfClaudeAutoModeConfig)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfClaudeAutoModeConfig)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfClaudeAutoModeConfig)
		return made({ words.checked_text(value) }, {})
	end
	function command.help()
		--: returns(OfClaudeAutoModeConfig)
		return made({ "--help" }, {})
	end
	M.auto_mode_config = command
end

--: OfClaudeAutoModeCritique = { is = "claude auto-mode critique", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfClaudeAutoModeCritique, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfClaudeAutoModeCritique)
		return { is = "claude auto-mode critique", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfClaudeAutoModeCritique))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("claude", { "auto-mode", "critique" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfClaudeAutoModeCritique)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfClaudeAutoModeCritique)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfClaudeAutoModeCritique)
		return made({ words.checked_text(value) }, {})
	end
	function command.help()
		--: returns(OfClaudeAutoModeCritique)
		return made({ "--help" }, {})
	end
	function command.model(value)
		--: is(value, String)
		--: returns(OfClaudeAutoModeCritique)
		return made({ "--model", words.checked_text(value) }, {  })
	end
	M.auto_mode_critique = command
end

--: OfClaudeAutoModeDefaults = { is = "claude auto-mode defaults", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfClaudeAutoModeDefaults, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfClaudeAutoModeDefaults)
		return { is = "claude auto-mode defaults", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfClaudeAutoModeDefaults))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("claude", { "auto-mode", "defaults" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfClaudeAutoModeDefaults)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfClaudeAutoModeDefaults)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfClaudeAutoModeDefaults)
		return made({ words.checked_text(value) }, {})
	end
	function command.help()
		--: returns(OfClaudeAutoModeDefaults)
		return made({ "--help" }, {})
	end
	function command.label(value)
		--: is(value, String)
		--: returns(OfClaudeAutoModeDefaults)
		return made({ "--label", words.checked_text(value) }, {  })
	end
	M.auto_mode_defaults = command
end

--: OfClaudeAutoModeHelp = { is = "claude auto-mode help", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfClaudeAutoModeHelp, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfClaudeAutoModeHelp)
		return { is = "claude auto-mode help", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfClaudeAutoModeHelp))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("claude", { "auto-mode", "help" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfClaudeAutoModeHelp)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfClaudeAutoModeHelp)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfClaudeAutoModeHelp)
		return made({ words.checked_text(value) }, {})
	end
	M.auto_mode_help = command
end

--: OfClaudeAutoModeReset = { is = "claude auto-mode reset", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfClaudeAutoModeReset, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfClaudeAutoModeReset)
		return { is = "claude auto-mode reset", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfClaudeAutoModeReset))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("claude", { "auto-mode", "reset" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfClaudeAutoModeReset)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfClaudeAutoModeReset)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfClaudeAutoModeReset)
		return made({ words.checked_text(value) }, {})
	end
	function command.help()
		--: returns(OfClaudeAutoModeReset)
		return made({ "--help" }, {})
	end
	function command.yes()
		--: returns(OfClaudeAutoModeReset)
		return made({ "--yes" }, {})
	end
	M.auto_mode_reset = command
end

--: OfClaudeDoctor = { is = "claude doctor", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfClaudeDoctor, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfClaudeDoctor)
		return { is = "claude doctor", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfClaudeDoctor))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("claude", { "doctor" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfClaudeDoctor)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfClaudeDoctor)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfClaudeDoctor)
		return made({ words.checked_text(value) }, {})
	end
	function command.help()
		--: returns(OfClaudeDoctor)
		return made({ "--help" }, {})
	end
	M.doctor = command
end

--: OfClaudeGateway = { is = "claude gateway", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfClaudeGateway, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfClaudeGateway)
		return { is = "claude gateway", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfClaudeGateway))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("claude", { "gateway" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfClaudeGateway)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfClaudeGateway)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfClaudeGateway)
		return made({ words.checked_text(value) }, {})
	end
	function command.check(value)
		--: is(value, String)
		--: returns(OfClaudeGateway)
		return made({ "--check", words.checked_text(value) }, {  })
	end
	function command.config(value)
		--: is(value, Place)
		--: returns(OfClaudeGateway)
		return made({ "--config", value.path }, { value })
	end
	function command.help()
		--: returns(OfClaudeGateway)
		return made({ "--help" }, {})
	end
	M.gateway = command
end

--: OfClaudeImport = { is = "claude import", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfClaudeImport, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfClaudeImport)
		return { is = "claude import", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfClaudeImport))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("claude", { "import" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfClaudeImport)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfClaudeImport)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfClaudeImport)
		return made({ words.checked_text(value) }, {})
	end
	function command.dry_run()
		--: returns(OfClaudeImport)
		return made({ "--dry-run" }, {})
	end
	function command.help()
		--: returns(OfClaudeImport)
		return made({ "--help" }, {})
	end
	function command.yes()
		--: returns(OfClaudeImport)
		return made({ "--yes" }, {})
	end
	M.import = command
end

--: OfClaudeInstall = { is = "claude install", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfClaudeInstall, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfClaudeInstall)
		return { is = "claude install", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfClaudeInstall))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("claude", { "install" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfClaudeInstall)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfClaudeInstall)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfClaudeInstall)
		return made({ words.checked_text(value) }, {})
	end
	function command.force()
		--: returns(OfClaudeInstall)
		return made({ "--force" }, {})
	end
	function command.help()
		--: returns(OfClaudeInstall)
		return made({ "--help" }, {})
	end
	M.install = command
end

--: OfClaudeLogs = { is = "claude logs", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfClaudeLogs, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfClaudeLogs)
		return { is = "claude logs", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfClaudeLogs))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("claude", { "logs" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfClaudeLogs)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfClaudeLogs)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfClaudeLogs)
		return made({ words.checked_text(value) }, {})
	end
	M.logs = command
end

--: OfClaudeMcp = { is = "claude mcp", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfClaudeMcp, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfClaudeMcp)
		return { is = "claude mcp", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfClaudeMcp))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("claude", { "mcp" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfClaudeMcp)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfClaudeMcp)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfClaudeMcp)
		return made({ words.checked_text(value) }, {})
	end
	function command.help()
		--: returns(OfClaudeMcp)
		return made({ "--help" }, {})
	end
	M.mcp = command
end

--: OfClaudeMcpAdd = { is = "claude mcp add", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfClaudeMcpAdd, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfClaudeMcpAdd)
		return { is = "claude mcp add", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfClaudeMcpAdd))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("claude", { "mcp", "add" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfClaudeMcpAdd)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfClaudeMcpAdd)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfClaudeMcpAdd)
		return made({ words.checked_text(value) }, {})
	end
	function command.callback_port(value)
		--: is(value, String)
		--: returns(OfClaudeMcpAdd)
		return made({ "--callback-port", words.checked_text(value) }, {  })
	end
	function command.client_id(value)
		--: is(value, String)
		--: returns(OfClaudeMcpAdd)
		return made({ "--client-id", words.checked_text(value) }, {  })
	end
	function command.client_secret()
		--: returns(OfClaudeMcpAdd)
		return made({ "--client-secret" }, {})
	end
	function command.env(value)
		--: is(value, String)
		--: returns(OfClaudeMcpAdd)
		return made({ "--env", words.checked_text(value) }, {  })
	end
	function command.header(value)
		--: is(value, String)
		--: returns(OfClaudeMcpAdd)
		return made({ "--header", words.checked_text(value) }, {  })
	end
	function command.help()
		--: returns(OfClaudeMcpAdd)
		return made({ "--help" }, {})
	end
	function command.scope(value)
		--: is(value, String)
		--: returns(OfClaudeMcpAdd)
		return made({ "--scope", words.checked_text(value) }, {  })
	end
	function command.transport(value)
		--: is(value, String)
		--: returns(OfClaudeMcpAdd)
		return made({ "--transport", words.checked_text(value) }, {  })
	end
	function command.web()
		--: returns(OfClaudeMcpAdd)
		return made({ "--web" }, {})
	end
	M.mcp_add = command
end

--: OfClaudeMcpAddFromClaudeDesktop = { is = "claude mcp add-from-claude-desktop", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfClaudeMcpAddFromClaudeDesktop, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfClaudeMcpAddFromClaudeDesktop)
		return { is = "claude mcp add-from-claude-desktop", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfClaudeMcpAddFromClaudeDesktop))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("claude", { "mcp", "add-from-claude-desktop" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfClaudeMcpAddFromClaudeDesktop)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfClaudeMcpAddFromClaudeDesktop)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfClaudeMcpAddFromClaudeDesktop)
		return made({ words.checked_text(value) }, {})
	end
	function command.help()
		--: returns(OfClaudeMcpAddFromClaudeDesktop)
		return made({ "--help" }, {})
	end
	function command.scope(value)
		--: is(value, String)
		--: returns(OfClaudeMcpAddFromClaudeDesktop)
		return made({ "--scope", words.checked_text(value) }, {  })
	end
	M.mcp_add_from_claude_desktop = command
end

--: OfClaudeMcpAddJson = { is = "claude mcp add-json", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfClaudeMcpAddJson, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfClaudeMcpAddJson)
		return { is = "claude mcp add-json", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfClaudeMcpAddJson))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("claude", { "mcp", "add-json" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfClaudeMcpAddJson)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfClaudeMcpAddJson)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfClaudeMcpAddJson)
		return made({ words.checked_text(value) }, {})
	end
	function command.client_secret()
		--: returns(OfClaudeMcpAddJson)
		return made({ "--client-secret" }, {})
	end
	function command.help()
		--: returns(OfClaudeMcpAddJson)
		return made({ "--help" }, {})
	end
	function command.scope(value)
		--: is(value, String)
		--: returns(OfClaudeMcpAddJson)
		return made({ "--scope", words.checked_text(value) }, {  })
	end
	M.mcp_add_json = command
end

--: OfClaudeMcpGet = { is = "claude mcp get", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfClaudeMcpGet, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfClaudeMcpGet)
		return { is = "claude mcp get", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfClaudeMcpGet))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("claude", { "mcp", "get" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfClaudeMcpGet)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfClaudeMcpGet)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfClaudeMcpGet)
		return made({ words.checked_text(value) }, {})
	end
	function command.help()
		--: returns(OfClaudeMcpGet)
		return made({ "--help" }, {})
	end
	M.mcp_get = command
end

--: OfClaudeMcpHelp = { is = "claude mcp help", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfClaudeMcpHelp, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfClaudeMcpHelp)
		return { is = "claude mcp help", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfClaudeMcpHelp))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("claude", { "mcp", "help" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfClaudeMcpHelp)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfClaudeMcpHelp)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfClaudeMcpHelp)
		return made({ words.checked_text(value) }, {})
	end
	M.mcp_help = command
end

--: OfClaudeMcpList = { is = "claude mcp list", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfClaudeMcpList, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfClaudeMcpList)
		return { is = "claude mcp list", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfClaudeMcpList))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("claude", { "mcp", "list" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfClaudeMcpList)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfClaudeMcpList)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfClaudeMcpList)
		return made({ words.checked_text(value) }, {})
	end
	function command.help()
		--: returns(OfClaudeMcpList)
		return made({ "--help" }, {})
	end
	M.mcp_list = command
end

--: OfClaudeMcpLogin = { is = "claude mcp login", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfClaudeMcpLogin, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfClaudeMcpLogin)
		return { is = "claude mcp login", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfClaudeMcpLogin))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("claude", { "mcp", "login" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfClaudeMcpLogin)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfClaudeMcpLogin)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfClaudeMcpLogin)
		return made({ words.checked_text(value) }, {})
	end
	function command.help()
		--: returns(OfClaudeMcpLogin)
		return made({ "--help" }, {})
	end
	function command.no_browser()
		--: returns(OfClaudeMcpLogin)
		return made({ "--no-browser" }, {})
	end
	M.mcp_login = command
end

--: OfClaudeMcpLogout = { is = "claude mcp logout", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfClaudeMcpLogout, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfClaudeMcpLogout)
		return { is = "claude mcp logout", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfClaudeMcpLogout))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("claude", { "mcp", "logout" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfClaudeMcpLogout)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfClaudeMcpLogout)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfClaudeMcpLogout)
		return made({ words.checked_text(value) }, {})
	end
	function command.help()
		--: returns(OfClaudeMcpLogout)
		return made({ "--help" }, {})
	end
	M.mcp_logout = command
end

--: OfClaudeMcpRemove = { is = "claude mcp remove", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfClaudeMcpRemove, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfClaudeMcpRemove)
		return { is = "claude mcp remove", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfClaudeMcpRemove))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("claude", { "mcp", "remove" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfClaudeMcpRemove)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfClaudeMcpRemove)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfClaudeMcpRemove)
		return made({ words.checked_text(value) }, {})
	end
	function command.help()
		--: returns(OfClaudeMcpRemove)
		return made({ "--help" }, {})
	end
	function command.scope(value)
		--: is(value, String)
		--: returns(OfClaudeMcpRemove)
		return made({ "--scope", words.checked_text(value) }, {  })
	end
	M.mcp_remove = command
end

--: OfClaudeMcpResetProjectChoices = { is = "claude mcp reset-project-choices", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfClaudeMcpResetProjectChoices, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfClaudeMcpResetProjectChoices)
		return { is = "claude mcp reset-project-choices", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfClaudeMcpResetProjectChoices))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("claude", { "mcp", "reset-project-choices" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfClaudeMcpResetProjectChoices)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfClaudeMcpResetProjectChoices)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfClaudeMcpResetProjectChoices)
		return made({ words.checked_text(value) }, {})
	end
	function command.help()
		--: returns(OfClaudeMcpResetProjectChoices)
		return made({ "--help" }, {})
	end
	M.mcp_reset_project_choices = command
end

--: OfClaudeMcpServe = { is = "claude mcp serve", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfClaudeMcpServe, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfClaudeMcpServe)
		return { is = "claude mcp serve", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfClaudeMcpServe))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("claude", { "mcp", "serve" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfClaudeMcpServe)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfClaudeMcpServe)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfClaudeMcpServe)
		return made({ words.checked_text(value) }, {})
	end
	function command.debug()
		--: returns(OfClaudeMcpServe)
		return made({ "--debug" }, {})
	end
	function command.help()
		--: returns(OfClaudeMcpServe)
		return made({ "--help" }, {})
	end
	function command.verbose()
		--: returns(OfClaudeMcpServe)
		return made({ "--verbose" }, {})
	end
	M.mcp_serve = command
end

--: OfClaudePurge = { is = "claude purge", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfClaudePurge, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfClaudePurge)
		return { is = "claude purge", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfClaudePurge))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("claude", { "purge" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfClaudePurge)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfClaudePurge)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfClaudePurge)
		return made({ words.checked_text(value) }, {})
	end
	function command.all()
		--: returns(OfClaudePurge)
		return made({ "--all" }, {})
	end
	function command.dry_run()
		--: returns(OfClaudePurge)
		return made({ "--dry-run" }, {})
	end
	function command.help()
		--: returns(OfClaudePurge)
		return made({ "--help" }, {})
	end
	function command.interactive()
		--: returns(OfClaudePurge)
		return made({ "--interactive" }, {})
	end
	function command.yes()
		--: returns(OfClaudePurge)
		return made({ "--yes" }, {})
	end
	M.purge = command
end

--: OfClaudeRespawn = { is = "claude respawn", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfClaudeRespawn, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfClaudeRespawn)
		return { is = "claude respawn", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfClaudeRespawn))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("claude", { "respawn" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfClaudeRespawn)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfClaudeRespawn)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfClaudeRespawn)
		return made({ words.checked_text(value) }, {})
	end
	function command.all()
		--: returns(OfClaudeRespawn)
		return made({ "--all" }, {})
	end
	M.respawn = command
end

--: OfClaudeRm = { is = "claude rm", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfClaudeRm, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfClaudeRm)
		return { is = "claude rm", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfClaudeRm))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("claude", { "rm" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfClaudeRm)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfClaudeRm)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfClaudeRm)
		return made({ words.checked_text(value) }, {})
	end
	function command.discard_unpushed(value)
		--: is(value, String)
		--: returns(OfClaudeRm)
		return made({ "--discard-unpushed", words.checked_text(value) }, {  })
	end
	function command.force_remove_worktree(value)
		--: is(value, String)
		--: returns(OfClaudeRm)
		return made({ "--force-remove-worktree", words.checked_text(value) }, {  })
	end
	M.rm = command
end

--: OfClaudeSetupToken = { is = "claude setup-token", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfClaudeSetupToken, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfClaudeSetupToken)
		return { is = "claude setup-token", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfClaudeSetupToken))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("claude", { "setup-token" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfClaudeSetupToken)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfClaudeSetupToken)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfClaudeSetupToken)
		return made({ words.checked_text(value) }, {})
	end
	function command.help()
		--: returns(OfClaudeSetupToken)
		return made({ "--help" }, {})
	end
	M.setup_token = command
end

--: OfClaudeUltrareview = { is = "claude ultrareview", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfClaudeUltrareview, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfClaudeUltrareview)
		return { is = "claude ultrareview", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfClaudeUltrareview))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("claude", { "ultrareview" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfClaudeUltrareview)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfClaudeUltrareview)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfClaudeUltrareview)
		return made({ words.checked_text(value) }, {})
	end
	function command.help()
		--: returns(OfClaudeUltrareview)
		return made({ "--help" }, {})
	end
	function command.json()
		--: returns(OfClaudeUltrareview)
		return made({ "--json" }, {})
	end
	function command.no_post()
		--: returns(OfClaudeUltrareview)
		return made({ "--no-post" }, {})
	end
	function command.post()
		--: returns(OfClaudeUltrareview)
		return made({ "--post" }, {})
	end
	function command.timeout(value)
		--: is(value, String)
		--: returns(OfClaudeUltrareview)
		return made({ "--timeout", words.checked_text(value) }, {  })
	end
	function command.trust_workspace()
		--: returns(OfClaudeUltrareview)
		return made({ "--trust-workspace" }, {})
	end
	M.ultrareview = command
end

return M
