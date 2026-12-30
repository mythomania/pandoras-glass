-- Made by lua/commands/from_manuals/write_lua.lua from tofu apply.help, tofu init.help, tofu plan.help, tofu show.help. Change that or its sources, not this.
local words = require("commands.argument_list")
local places = require("commands.path_capabilities")

--: local Place = places.PathCapability
--: local Call = words.Call
local M = {}

--: OfTofuApply = { is = "tofu apply", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfTofuApply, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfTofuApply)
		return { is = "tofu apply", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfTofuApply))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("tofu", { "apply" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfTofuApply)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfTofuApply)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfTofuApply)
		return made({ words.checked_text(value) }, {})
	end
	function command.auto_approve()
		--: returns(OfTofuApply)
		return made({ "-auto-approve" }, {})
	end
	function command.compact_warnings()
		--: returns(OfTofuApply)
		return made({ "-compact-warnings" }, {})
	end
	function command.concise()
		--: returns(OfTofuApply)
		return made({ "-concise" }, {})
	end
	function command.consolidate_errors()
		--: returns(OfTofuApply)
		return made({ "-consolidate-errors" }, {})
	end
	function command.consolidate_warnings(value)
		--: is(value, String)
		--: returns(OfTofuApply)
		return made({ "-consolidate-warnings=" .. words.checked_text(value) }, {  })
	end
	function command.deprecation(value)
		--: is(value, String)
		--: returns(OfTofuApply)
		return made({ "-deprecation=" .. words.checked_text(value) }, {  })
	end
	function command.destroy()
		--: returns(OfTofuApply)
		return made({ "-destroy" }, {})
	end
	function command.exclude_file(value)
		--: is(value, Place)
		--: returns(OfTofuApply)
		return made({ "-exclude-file=" .. value.path }, { value })
	end
	function command.exclude(value)
		--: is(value, String)
		--: returns(OfTofuApply)
		return made({ "-exclude=" .. words.checked_text(value) }, {  })
	end
	function command.input(value)
		--: is(value, String)
		--: returns(OfTofuApply)
		return made({ "-input=" .. words.checked_text(value) }, {  })
	end
	function command.json()
		--: returns(OfTofuApply)
		return made({ "-json" }, {})
	end
	function command.json_into(value)
		--: is(value, String)
		--: returns(OfTofuApply)
		return made({ "-json-into=" .. words.checked_text(value) }, {  })
	end
	function command.lint(value)
		--: is(value, String)
		--: returns(OfTofuApply)
		return made({ "-lint=" .. words.checked_text(value) }, {  })
	end
	function command.lock_timeout(value)
		--: is(value, String)
		--: returns(OfTofuApply)
		return made({ "-lock-timeout=" .. words.checked_text(value) }, {  })
	end
	function command.lock(value)
		--: is(value, String)
		--: returns(OfTofuApply)
		return made({ "-lock=" .. words.checked_text(value) }, {  })
	end
	function command.no_color()
		--: returns(OfTofuApply)
		return made({ "-no-color" }, {})
	end
	function command.parallelism(value)
		--: is(value, Number)
		--: returns(OfTofuApply)
		return made({ "-parallelism=" .. words.text_from_number(value) }, {  })
	end
	function command.refresh_only()
		--: returns(OfTofuApply)
		return made({ "-refresh-only" }, {})
	end
	function command.refresh(value)
		--: is(value, String)
		--: returns(OfTofuApply)
		return made({ "-refresh=" .. words.checked_text(value) }, {  })
	end
	function command.replace(value)
		--: is(value, String)
		--: returns(OfTofuApply)
		return made({ "-replace=" .. words.checked_text(value) }, {  })
	end
	function command.show_sensitive()
		--: returns(OfTofuApply)
		return made({ "-show-sensitive" }, {})
	end
	function command.suppress_forget_errors()
		--: returns(OfTofuApply)
		return made({ "-suppress-forget-errors" }, {})
	end
	function command.target_file(value)
		--: is(value, Place)
		--: returns(OfTofuApply)
		return made({ "-target-file=" .. value.path }, { value })
	end
	function command.target(value)
		--: is(value, String)
		--: returns(OfTofuApply)
		return made({ "-target=" .. words.checked_text(value) }, {  })
	end
	function command.var(value)
		--: is(value, String)
		--: returns(OfTofuApply)
		return made({ "-var", words.checked_text(value) }, {  })
	end
	function command.var_file(value)
		--: is(value, Place)
		--: returns(OfTofuApply)
		return made({ "-var-file=" .. value.path }, { value })
	end
	M.apply = command
end

--: OfTofuInit = { is = "tofu init", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfTofuInit, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfTofuInit)
		return { is = "tofu init", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfTofuInit))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("tofu", { "init" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfTofuInit)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfTofuInit)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfTofuInit)
		return made({ words.checked_text(value) }, {})
	end
	function command.backend_config(value)
		--: is(value, Place)
		--: returns(OfTofuInit)
		return made({ "-backend-config=" .. value.path }, { value })
	end
	function command.backend(value)
		--: is(value, String)
		--: returns(OfTofuInit)
		return made({ "-backend=" .. words.checked_text(value) }, {  })
	end
	function command.compact_warnings()
		--: returns(OfTofuInit)
		return made({ "-compact-warnings" }, {})
	end
	function command.concise()
		--: returns(OfTofuInit)
		return made({ "-concise" }, {})
	end
	function command.consolidate_errors()
		--: returns(OfTofuInit)
		return made({ "-consolidate-errors" }, {})
	end
	function command.consolidate_warnings(value)
		--: is(value, String)
		--: returns(OfTofuInit)
		return made({ "-consolidate-warnings=" .. words.checked_text(value) }, {  })
	end
	function command.deprecation(value)
		--: is(value, String)
		--: returns(OfTofuInit)
		return made({ "-deprecation=" .. words.checked_text(value) }, {  })
	end
	function command.force_copy()
		--: returns(OfTofuInit)
		return made({ "-force-copy" }, {})
	end
	function command.from_module(value)
		--: is(value, String)
		--: returns(OfTofuInit)
		return made({ "-from-module=" .. words.checked_text(value) }, {  })
	end
	function command.get(value)
		--: is(value, String)
		--: returns(OfTofuInit)
		return made({ "-get=" .. words.checked_text(value) }, {  })
	end
	function command.ignore_remote_version()
		--: returns(OfTofuInit)
		return made({ "-ignore-remote-version" }, {})
	end
	function command.input(value)
		--: is(value, String)
		--: returns(OfTofuInit)
		return made({ "-input=" .. words.checked_text(value) }, {  })
	end
	function command.json()
		--: returns(OfTofuInit)
		return made({ "-json" }, {})
	end
	function command.json_into(value)
		--: is(value, String)
		--: returns(OfTofuInit)
		return made({ "-json-into=" .. words.checked_text(value) }, {  })
	end
	function command.lock_timeout(value)
		--: is(value, String)
		--: returns(OfTofuInit)
		return made({ "-lock-timeout=" .. words.checked_text(value) }, {  })
	end
	function command.lock(value)
		--: is(value, String)
		--: returns(OfTofuInit)
		return made({ "-lock=" .. words.checked_text(value) }, {  })
	end
	function command.lockfile(value)
		--: is(value, String)
		--: returns(OfTofuInit)
		return made({ "-lockfile=" .. words.checked_text(value) }, {  })
	end
	function command.migrate_state()
		--: returns(OfTofuInit)
		return made({ "-migrate-state" }, {})
	end
	function command.no_color()
		--: returns(OfTofuInit)
		return made({ "-no-color" }, {})
	end
	function command.plugin_dir()
		--: returns(OfTofuInit)
		return made({ "-plugin-dir" }, {})
	end
	function command.reconfigure()
		--: returns(OfTofuInit)
		return made({ "-reconfigure" }, {})
	end
	function command.show_sensitive()
		--: returns(OfTofuInit)
		return made({ "-show-sensitive" }, {})
	end
	function command.test_directory(value)
		--: is(value, Place)
		--: returns(OfTofuInit)
		return made({ "-test-directory=" .. value.path }, { value })
	end
	function command.upgrade()
		--: returns(OfTofuInit)
		return made({ "-upgrade" }, {})
	end
	function command.var(value)
		--: is(value, String)
		--: returns(OfTofuInit)
		return made({ "-var", words.checked_text(value) }, {  })
	end
	function command.var_file(value)
		--: is(value, Place)
		--: returns(OfTofuInit)
		return made({ "-var-file=" .. value.path }, { value })
	end
	M.init = command
end

--: OfTofuPlan = { is = "tofu plan", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfTofuPlan, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfTofuPlan)
		return { is = "tofu plan", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfTofuPlan))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("tofu", { "plan" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfTofuPlan)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfTofuPlan)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfTofuPlan)
		return made({ words.checked_text(value) }, {})
	end
	function command.destroy()
		--: returns(OfTofuPlan)
		return made({ "-destroy" }, {})
	end
	function command.exclude_file(value)
		--: is(value, Place)
		--: returns(OfTofuPlan)
		return made({ "-exclude-file=" .. value.path }, { value })
	end
	function command.exclude(value)
		--: is(value, String)
		--: returns(OfTofuPlan)
		return made({ "-exclude=" .. words.checked_text(value) }, {  })
	end
	function command.refresh_only()
		--: returns(OfTofuPlan)
		return made({ "-refresh-only" }, {})
	end
	function command.refresh(value)
		--: is(value, String)
		--: returns(OfTofuPlan)
		return made({ "-refresh=" .. words.checked_text(value) }, {  })
	end
	function command.replace(value)
		--: is(value, String)
		--: returns(OfTofuPlan)
		return made({ "-replace=" .. words.checked_text(value) }, {  })
	end
	function command.target_file(value)
		--: is(value, Place)
		--: returns(OfTofuPlan)
		return made({ "-target-file=" .. value.path }, { value })
	end
	function command.target(value)
		--: is(value, String)
		--: returns(OfTofuPlan)
		return made({ "-target=" .. words.checked_text(value) }, {  })
	end
	function command.var(value)
		--: is(value, String)
		--: returns(OfTofuPlan)
		return made({ "-var", words.checked_text(value) }, {  })
	end
	function command.var_file(value)
		--: is(value, Place)
		--: returns(OfTofuPlan)
		return made({ "-var-file=" .. value.path }, { value })
	end
	function command.compact_warnings()
		--: returns(OfTofuPlan)
		return made({ "-compact-warnings" }, {})
	end
	function command.concise()
		--: returns(OfTofuPlan)
		return made({ "-concise" }, {})
	end
	function command.consolidate_errors()
		--: returns(OfTofuPlan)
		return made({ "-consolidate-errors" }, {})
	end
	function command.consolidate_warnings(value)
		--: is(value, String)
		--: returns(OfTofuPlan)
		return made({ "-consolidate-warnings=" .. words.checked_text(value) }, {  })
	end
	function command.deprecation(value)
		--: is(value, String)
		--: returns(OfTofuPlan)
		return made({ "-deprecation=" .. words.checked_text(value) }, {  })
	end
	function command.detailed_exitcode()
		--: returns(OfTofuPlan)
		return made({ "-detailed-exitcode" }, {})
	end
	function command.generate_config_out(value)
		--: is(value, Place)
		--: returns(OfTofuPlan)
		return made({ "-generate-config-out=" .. value.path }, { value })
	end
	function command.input(value)
		--: is(value, String)
		--: returns(OfTofuPlan)
		return made({ "-input=" .. words.checked_text(value) }, {  })
	end
	function command.json()
		--: returns(OfTofuPlan)
		return made({ "-json" }, {})
	end
	function command.json_into(value)
		--: is(value, String)
		--: returns(OfTofuPlan)
		return made({ "-json-into=" .. words.checked_text(value) }, {  })
	end
	function command.lint(value)
		--: is(value, String)
		--: returns(OfTofuPlan)
		return made({ "-lint=" .. words.checked_text(value) }, {  })
	end
	function command.lock_timeout(value)
		--: is(value, String)
		--: returns(OfTofuPlan)
		return made({ "-lock-timeout=" .. words.checked_text(value) }, {  })
	end
	function command.lock(value)
		--: is(value, String)
		--: returns(OfTofuPlan)
		return made({ "-lock=" .. words.checked_text(value) }, {  })
	end
	function command.no_color()
		--: returns(OfTofuPlan)
		return made({ "-no-color" }, {})
	end
	function command.out(value)
		--: is(value, Place)
		--: returns(OfTofuPlan)
		return made({ "-out=" .. value.path }, { value })
	end
	function command.parallelism(value)
		--: is(value, Number)
		--: returns(OfTofuPlan)
		return made({ "-parallelism=" .. words.text_from_number(value) }, {  })
	end
	function command.show_sensitive()
		--: returns(OfTofuPlan)
		return made({ "-show-sensitive" }, {})
	end
	M.plan = command
end

--: OfTofuShow = { is = "tofu show", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfTofuShow, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfTofuShow)
		return { is = "tofu show", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfTofuShow))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("tofu", { "show" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfTofuShow)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfTofuShow)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfTofuShow)
		return made({ words.checked_text(value) }, {})
	end
	function command.config()
		--: returns(OfTofuShow)
		return made({ "-config" }, {})
	end
	function command.module(value)
		--: is(value, Place)
		--: returns(OfTofuShow)
		return made({ "-module=" .. value.path }, { value })
	end
	function command.plan(value)
		--: is(value, Place)
		--: returns(OfTofuShow)
		return made({ "-plan=" .. value.path }, { value })
	end
	function command.state()
		--: returns(OfTofuShow)
		return made({ "-state" }, {})
	end
	function command.compact_warnings()
		--: returns(OfTofuShow)
		return made({ "-compact-warnings" }, {})
	end
	function command.concise()
		--: returns(OfTofuShow)
		return made({ "-concise" }, {})
	end
	function command.consolidate_errors()
		--: returns(OfTofuShow)
		return made({ "-consolidate-errors" }, {})
	end
	function command.consolidate_warnings(value)
		--: is(value, String)
		--: returns(OfTofuShow)
		return made({ "-consolidate-warnings=" .. words.checked_text(value) }, {  })
	end
	function command.deprecation(value)
		--: is(value, String)
		--: returns(OfTofuShow)
		return made({ "-deprecation=" .. words.checked_text(value) }, {  })
	end
	function command.json()
		--: returns(OfTofuShow)
		return made({ "-json" }, {})
	end
	function command.json_into(value)
		--: is(value, String)
		--: returns(OfTofuShow)
		return made({ "-json-into=" .. words.checked_text(value) }, {  })
	end
	function command.no_color()
		--: returns(OfTofuShow)
		return made({ "-no-color" }, {})
	end
	function command.show_sensitive()
		--: returns(OfTofuShow)
		return made({ "-show-sensitive" }, {})
	end
	function command.var(value)
		--: is(value, String)
		--: returns(OfTofuShow)
		return made({ "-var", words.checked_text(value) }, {  })
	end
	function command.var_file(value)
		--: is(value, Place)
		--: returns(OfTofuShow)
		return made({ "-var-file=" .. value.path }, { value })
	end
	M.show = command
end

return M
