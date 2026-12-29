-- Made by lua/commands/from_manuals/typed.lua from tofu apply.help, tofu init.help, tofu plan.help, tofu show.help. Change that or its sources, not this.
local words = require("commands.words")
local places = require("commands.places")

--: local Place = places.Place
--: local Call = words.Call
local M = {}

--: OfTofuApply = { is = "tofu apply", words = List(String), places = List(Place) }
--: extends(OfTofuApply, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "tofu apply", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfTofuApply })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("tofu", { "apply" }, list)
	 end
	--: is_function(command.call, { List(OfTofuApply) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfTofuApply })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfTofuApply })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfTofuApply })
	function command.auto_approve() return made({ "-auto-approve" }, {}) end
	--: is_function(command.auto_approve, {  }, { OfTofuApply })
	function command.compact_warnings() return made({ "-compact-warnings" }, {}) end
	--: is_function(command.compact_warnings, {  }, { OfTofuApply })
	function command.concise() return made({ "-concise" }, {}) end
	--: is_function(command.concise, {  }, { OfTofuApply })
	function command.consolidate_errors() return made({ "-consolidate-errors" }, {}) end
	--: is_function(command.consolidate_errors, {  }, { OfTofuApply })
	function command.consolidate_warnings(value) return made({ "-consolidate-warnings=" .. words.text(value) }, {  }) end
	--: is_function(command.consolidate_warnings, { String }, { OfTofuApply })
	function command.deprecation(value) return made({ "-deprecation=" .. words.text(value) }, {  }) end
	--: is_function(command.deprecation, { String }, { OfTofuApply })
	function command.destroy() return made({ "-destroy" }, {}) end
	--: is_function(command.destroy, {  }, { OfTofuApply })
	function command.exclude_file(value) return made({ "-exclude-file=" .. value.path }, { value }) end
	--: is_function(command.exclude_file, { Place }, { OfTofuApply })
	function command.exclude(value) return made({ "-exclude=" .. words.text(value) }, {  }) end
	--: is_function(command.exclude, { String }, { OfTofuApply })
	function command.input(value) return made({ "-input=" .. words.text(value) }, {  }) end
	--: is_function(command.input, { String }, { OfTofuApply })
	function command.json() return made({ "-json" }, {}) end
	--: is_function(command.json, {  }, { OfTofuApply })
	function command.json_into(value) return made({ "-json-into=" .. words.text(value) }, {  }) end
	--: is_function(command.json_into, { String }, { OfTofuApply })
	function command.lint(value) return made({ "-lint=" .. words.text(value) }, {  }) end
	--: is_function(command.lint, { String }, { OfTofuApply })
	function command.lock_timeout(value) return made({ "-lock-timeout=" .. words.text(value) }, {  }) end
	--: is_function(command.lock_timeout, { String }, { OfTofuApply })
	function command.lock(value) return made({ "-lock=" .. words.text(value) }, {  }) end
	--: is_function(command.lock, { String }, { OfTofuApply })
	function command.no_color() return made({ "-no-color" }, {}) end
	--: is_function(command.no_color, {  }, { OfTofuApply })
	function command.parallelism(value) return made({ "-parallelism=" .. words.number(value) }, {  }) end
	--: is_function(command.parallelism, { Number }, { OfTofuApply })
	function command.refresh_only() return made({ "-refresh-only" }, {}) end
	--: is_function(command.refresh_only, {  }, { OfTofuApply })
	function command.refresh(value) return made({ "-refresh=" .. words.text(value) }, {  }) end
	--: is_function(command.refresh, { String }, { OfTofuApply })
	function command.replace(value) return made({ "-replace=" .. words.text(value) }, {  }) end
	--: is_function(command.replace, { String }, { OfTofuApply })
	function command.show_sensitive() return made({ "-show-sensitive" }, {}) end
	--: is_function(command.show_sensitive, {  }, { OfTofuApply })
	function command.suppress_forget_errors() return made({ "-suppress-forget-errors" }, {}) end
	--: is_function(command.suppress_forget_errors, {  }, { OfTofuApply })
	function command.target_file(value) return made({ "-target-file=" .. value.path }, { value }) end
	--: is_function(command.target_file, { Place }, { OfTofuApply })
	function command.target(value) return made({ "-target=" .. words.text(value) }, {  }) end
	--: is_function(command.target, { String }, { OfTofuApply })
	function command.var(value) return made({ "-var", words.text(value) }, {  }) end
	--: is_function(command.var, { String }, { OfTofuApply })
	function command.var_file(value) return made({ "-var-file=" .. value.path }, { value }) end
	--: is_function(command.var_file, { Place }, { OfTofuApply })
	M.apply = command
end

--: OfTofuInit = { is = "tofu init", words = List(String), places = List(Place) }
--: extends(OfTofuInit, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "tofu init", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfTofuInit })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("tofu", { "init" }, list)
	 end
	--: is_function(command.call, { List(OfTofuInit) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfTofuInit })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfTofuInit })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfTofuInit })
	function command.backend_config(value) return made({ "-backend-config=" .. value.path }, { value }) end
	--: is_function(command.backend_config, { Place }, { OfTofuInit })
	function command.backend(value) return made({ "-backend=" .. words.text(value) }, {  }) end
	--: is_function(command.backend, { String }, { OfTofuInit })
	function command.compact_warnings() return made({ "-compact-warnings" }, {}) end
	--: is_function(command.compact_warnings, {  }, { OfTofuInit })
	function command.concise() return made({ "-concise" }, {}) end
	--: is_function(command.concise, {  }, { OfTofuInit })
	function command.consolidate_errors() return made({ "-consolidate-errors" }, {}) end
	--: is_function(command.consolidate_errors, {  }, { OfTofuInit })
	function command.consolidate_warnings(value) return made({ "-consolidate-warnings=" .. words.text(value) }, {  }) end
	--: is_function(command.consolidate_warnings, { String }, { OfTofuInit })
	function command.deprecation(value) return made({ "-deprecation=" .. words.text(value) }, {  }) end
	--: is_function(command.deprecation, { String }, { OfTofuInit })
	function command.force_copy() return made({ "-force-copy" }, {}) end
	--: is_function(command.force_copy, {  }, { OfTofuInit })
	function command.from_module(value) return made({ "-from-module=" .. words.text(value) }, {  }) end
	--: is_function(command.from_module, { String }, { OfTofuInit })
	function command.get(value) return made({ "-get=" .. words.text(value) }, {  }) end
	--: is_function(command.get, { String }, { OfTofuInit })
	function command.ignore_remote_version() return made({ "-ignore-remote-version" }, {}) end
	--: is_function(command.ignore_remote_version, {  }, { OfTofuInit })
	function command.input(value) return made({ "-input=" .. words.text(value) }, {  }) end
	--: is_function(command.input, { String }, { OfTofuInit })
	function command.json() return made({ "-json" }, {}) end
	--: is_function(command.json, {  }, { OfTofuInit })
	function command.json_into(value) return made({ "-json-into=" .. words.text(value) }, {  }) end
	--: is_function(command.json_into, { String }, { OfTofuInit })
	function command.lock_timeout(value) return made({ "-lock-timeout=" .. words.text(value) }, {  }) end
	--: is_function(command.lock_timeout, { String }, { OfTofuInit })
	function command.lock(value) return made({ "-lock=" .. words.text(value) }, {  }) end
	--: is_function(command.lock, { String }, { OfTofuInit })
	function command.lockfile(value) return made({ "-lockfile=" .. words.text(value) }, {  }) end
	--: is_function(command.lockfile, { String }, { OfTofuInit })
	function command.migrate_state() return made({ "-migrate-state" }, {}) end
	--: is_function(command.migrate_state, {  }, { OfTofuInit })
	function command.no_color() return made({ "-no-color" }, {}) end
	--: is_function(command.no_color, {  }, { OfTofuInit })
	function command.plugin_dir() return made({ "-plugin-dir" }, {}) end
	--: is_function(command.plugin_dir, {  }, { OfTofuInit })
	function command.reconfigure() return made({ "-reconfigure" }, {}) end
	--: is_function(command.reconfigure, {  }, { OfTofuInit })
	function command.show_sensitive() return made({ "-show-sensitive" }, {}) end
	--: is_function(command.show_sensitive, {  }, { OfTofuInit })
	function command.test_directory(value) return made({ "-test-directory=" .. value.path }, { value }) end
	--: is_function(command.test_directory, { Place }, { OfTofuInit })
	function command.upgrade() return made({ "-upgrade" }, {}) end
	--: is_function(command.upgrade, {  }, { OfTofuInit })
	function command.var(value) return made({ "-var", words.text(value) }, {  }) end
	--: is_function(command.var, { String }, { OfTofuInit })
	function command.var_file(value) return made({ "-var-file=" .. value.path }, { value }) end
	--: is_function(command.var_file, { Place }, { OfTofuInit })
	M.init = command
end

--: OfTofuPlan = { is = "tofu plan", words = List(String), places = List(Place) }
--: extends(OfTofuPlan, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "tofu plan", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfTofuPlan })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("tofu", { "plan" }, list)
	 end
	--: is_function(command.call, { List(OfTofuPlan) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfTofuPlan })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfTofuPlan })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfTofuPlan })
	function command.destroy() return made({ "-destroy" }, {}) end
	--: is_function(command.destroy, {  }, { OfTofuPlan })
	function command.exclude_file(value) return made({ "-exclude-file=" .. value.path }, { value }) end
	--: is_function(command.exclude_file, { Place }, { OfTofuPlan })
	function command.exclude(value) return made({ "-exclude=" .. words.text(value) }, {  }) end
	--: is_function(command.exclude, { String }, { OfTofuPlan })
	function command.refresh_only() return made({ "-refresh-only" }, {}) end
	--: is_function(command.refresh_only, {  }, { OfTofuPlan })
	function command.refresh(value) return made({ "-refresh=" .. words.text(value) }, {  }) end
	--: is_function(command.refresh, { String }, { OfTofuPlan })
	function command.replace(value) return made({ "-replace=" .. words.text(value) }, {  }) end
	--: is_function(command.replace, { String }, { OfTofuPlan })
	function command.target_file(value) return made({ "-target-file=" .. value.path }, { value }) end
	--: is_function(command.target_file, { Place }, { OfTofuPlan })
	function command.target(value) return made({ "-target=" .. words.text(value) }, {  }) end
	--: is_function(command.target, { String }, { OfTofuPlan })
	function command.var(value) return made({ "-var", words.text(value) }, {  }) end
	--: is_function(command.var, { String }, { OfTofuPlan })
	function command.var_file(value) return made({ "-var-file=" .. value.path }, { value }) end
	--: is_function(command.var_file, { Place }, { OfTofuPlan })
	function command.compact_warnings() return made({ "-compact-warnings" }, {}) end
	--: is_function(command.compact_warnings, {  }, { OfTofuPlan })
	function command.concise() return made({ "-concise" }, {}) end
	--: is_function(command.concise, {  }, { OfTofuPlan })
	function command.consolidate_errors() return made({ "-consolidate-errors" }, {}) end
	--: is_function(command.consolidate_errors, {  }, { OfTofuPlan })
	function command.consolidate_warnings(value) return made({ "-consolidate-warnings=" .. words.text(value) }, {  }) end
	--: is_function(command.consolidate_warnings, { String }, { OfTofuPlan })
	function command.deprecation(value) return made({ "-deprecation=" .. words.text(value) }, {  }) end
	--: is_function(command.deprecation, { String }, { OfTofuPlan })
	function command.detailed_exitcode() return made({ "-detailed-exitcode" }, {}) end
	--: is_function(command.detailed_exitcode, {  }, { OfTofuPlan })
	function command.generate_config_out(value) return made({ "-generate-config-out=" .. value.path }, { value }) end
	--: is_function(command.generate_config_out, { Place }, { OfTofuPlan })
	function command.input(value) return made({ "-input=" .. words.text(value) }, {  }) end
	--: is_function(command.input, { String }, { OfTofuPlan })
	function command.json() return made({ "-json" }, {}) end
	--: is_function(command.json, {  }, { OfTofuPlan })
	function command.json_into(value) return made({ "-json-into=" .. words.text(value) }, {  }) end
	--: is_function(command.json_into, { String }, { OfTofuPlan })
	function command.lint(value) return made({ "-lint=" .. words.text(value) }, {  }) end
	--: is_function(command.lint, { String }, { OfTofuPlan })
	function command.lock_timeout(value) return made({ "-lock-timeout=" .. words.text(value) }, {  }) end
	--: is_function(command.lock_timeout, { String }, { OfTofuPlan })
	function command.lock(value) return made({ "-lock=" .. words.text(value) }, {  }) end
	--: is_function(command.lock, { String }, { OfTofuPlan })
	function command.no_color() return made({ "-no-color" }, {}) end
	--: is_function(command.no_color, {  }, { OfTofuPlan })
	function command.out(value) return made({ "-out=" .. value.path }, { value }) end
	--: is_function(command.out, { Place }, { OfTofuPlan })
	function command.parallelism(value) return made({ "-parallelism=" .. words.number(value) }, {  }) end
	--: is_function(command.parallelism, { Number }, { OfTofuPlan })
	function command.show_sensitive() return made({ "-show-sensitive" }, {}) end
	--: is_function(command.show_sensitive, {  }, { OfTofuPlan })
	M.plan = command
end

--: OfTofuShow = { is = "tofu show", words = List(String), places = List(Place) }
--: extends(OfTofuShow, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "tofu show", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfTofuShow })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("tofu", { "show" }, list)
	 end
	--: is_function(command.call, { List(OfTofuShow) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfTofuShow })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfTofuShow })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfTofuShow })
	function command.config() return made({ "-config" }, {}) end
	--: is_function(command.config, {  }, { OfTofuShow })
	function command.module(value) return made({ "-module=" .. value.path }, { value }) end
	--: is_function(command.module, { Place }, { OfTofuShow })
	function command.plan(value) return made({ "-plan=" .. value.path }, { value }) end
	--: is_function(command.plan, { Place }, { OfTofuShow })
	function command.state() return made({ "-state" }, {}) end
	--: is_function(command.state, {  }, { OfTofuShow })
	function command.compact_warnings() return made({ "-compact-warnings" }, {}) end
	--: is_function(command.compact_warnings, {  }, { OfTofuShow })
	function command.concise() return made({ "-concise" }, {}) end
	--: is_function(command.concise, {  }, { OfTofuShow })
	function command.consolidate_errors() return made({ "-consolidate-errors" }, {}) end
	--: is_function(command.consolidate_errors, {  }, { OfTofuShow })
	function command.consolidate_warnings(value) return made({ "-consolidate-warnings=" .. words.text(value) }, {  }) end
	--: is_function(command.consolidate_warnings, { String }, { OfTofuShow })
	function command.deprecation(value) return made({ "-deprecation=" .. words.text(value) }, {  }) end
	--: is_function(command.deprecation, { String }, { OfTofuShow })
	function command.json() return made({ "-json" }, {}) end
	--: is_function(command.json, {  }, { OfTofuShow })
	function command.json_into(value) return made({ "-json-into=" .. words.text(value) }, {  }) end
	--: is_function(command.json_into, { String }, { OfTofuShow })
	function command.no_color() return made({ "-no-color" }, {}) end
	--: is_function(command.no_color, {  }, { OfTofuShow })
	function command.show_sensitive() return made({ "-show-sensitive" }, {}) end
	--: is_function(command.show_sensitive, {  }, { OfTofuShow })
	function command.var(value) return made({ "-var", words.text(value) }, {  }) end
	--: is_function(command.var, { String }, { OfTofuShow })
	function command.var_file(value) return made({ "-var-file=" .. value.path }, { value }) end
	--: is_function(command.var_file, { Place }, { OfTofuShow })
	M.show = command
end

return M
