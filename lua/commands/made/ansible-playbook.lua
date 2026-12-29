-- Made by lua/commands/from_manuals/typed.lua from ansible-playbook.help. Change that or its sources, not this.
local words = require("commands.words")
local places = require("commands.places")

--: local Place = places.Place
--: local Call = words.Call
local M = {}

--: OfAnsiblePlaybook = { is = "ansible-playbook", words = List(String), places = List(Place) }
--: extends(OfAnsiblePlaybook, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "ansible-playbook", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfAnsiblePlaybook })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("ansible-playbook", {  }, list)
	 end
	--: is_function(command.call, { List(OfAnsiblePlaybook) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfAnsiblePlaybook })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfAnsiblePlaybook })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfAnsiblePlaybook })
	function command.connection_password_file(value) return made({ "--connection-password-file", value.path }, { value }) end
	--: is_function(command.connection_password_file, { Place }, { OfAnsiblePlaybook })
	function command.become_password_file(values) local list = { "--become-password-file" } for _, value in ipairs(values) do list[#list + 1] = words.text(value) end return made(list, {}) end
	--: is_function(command.become_password_file, { List(String) }, { OfAnsiblePlaybook })
	function command.vault_password_file(values) local list = { "--vault-password-file" } for _, value in ipairs(values) do list[#list + 1] = words.text(value) end return made(list, {}) end
	--: is_function(command.vault_password_file, { List(String) }, { OfAnsiblePlaybook })
	function command.become_password_file_() return made({ "--become-password-file" }, {}) end
	--: is_function(command.become_password_file_, {  }, { OfAnsiblePlaybook })
	function command.become_pass_file(value) return made({ "--become-pass-file", value.path }, { value }) end
	--: is_function(command.become_pass_file, { Place }, { OfAnsiblePlaybook })
	function command.connection_password_file_() return made({ "--connection-password-file" }, {}) end
	--: is_function(command.connection_password_file_, {  }, { OfAnsiblePlaybook })
	function command.conn_pass_file(value) return made({ "--conn-pass-file", value.path }, { value }) end
	--: is_function(command.conn_pass_file, { Place }, { OfAnsiblePlaybook })
	function command.flush_cache() return made({ "--flush-cache" }, {}) end
	--: is_function(command.flush_cache, {  }, { OfAnsiblePlaybook })
	function command.force_handlers() return made({ "--force-handlers" }, {}) end
	--: is_function(command.force_handlers, {  }, { OfAnsiblePlaybook })
	function command.list_hosts() return made({ "--list-hosts" }, {}) end
	--: is_function(command.list_hosts, {  }, { OfAnsiblePlaybook })
	function command.list_tags() return made({ "--list-tags" }, {}) end
	--: is_function(command.list_tags, {  }, { OfAnsiblePlaybook })
	function command.list_tasks() return made({ "--list-tasks" }, {}) end
	--: is_function(command.list_tasks, {  }, { OfAnsiblePlaybook })
	function command.skip_tags(value) return made({ "--skip-tags", words.text(value) }, {  }) end
	--: is_function(command.skip_tags, { String }, { OfAnsiblePlaybook })
	function command.start_at_task(value) return made({ "--start-at-task", words.text(value) }, {  }) end
	--: is_function(command.start_at_task, { String }, { OfAnsiblePlaybook })
	function command.step() return made({ "--step" }, {}) end
	--: is_function(command.step, {  }, { OfAnsiblePlaybook })
	function command.syntax_check() return made({ "--syntax-check" }, {}) end
	--: is_function(command.syntax_check, {  }, { OfAnsiblePlaybook })
	function command.vault_id(value) return made({ "--vault-id", words.text(value) }, {  }) end
	--: is_function(command.vault_id, { String }, { OfAnsiblePlaybook })
	function command.vault_password_file_() return made({ "--vault-password-file" }, {}) end
	--: is_function(command.vault_password_file_, {  }, { OfAnsiblePlaybook })
	function command.vault_pass_file(value) return made({ "--vault-pass-file", value.path }, { value }) end
	--: is_function(command.vault_pass_file, { Place }, { OfAnsiblePlaybook })
	function command.version() return made({ "--version" }, {}) end
	--: is_function(command.version, {  }, { OfAnsiblePlaybook })
	function command.check() return made({ "--check" }, {}) end
	--: is_function(command.check, {  }, { OfAnsiblePlaybook })
	function command.diff() return made({ "--diff" }, {}) end
	--: is_function(command.diff, {  }, { OfAnsiblePlaybook })
	function command.ask_vault_password() return made({ "--ask-vault-password" }, {}) end
	--: is_function(command.ask_vault_password, {  }, { OfAnsiblePlaybook })
	function command.ask_vault_pass() return made({ "--ask-vault-pass" }, {}) end
	--: is_function(command.ask_vault_pass, {  }, { OfAnsiblePlaybook })
	function command.ask_become_pass() return made({ "--ask-become-pass" }, {}) end
	--: is_function(command.ask_become_pass, {  }, { OfAnsiblePlaybook })
	function command.module_path(value) return made({ "--module-path", value.path }, { value }) end
	--: is_function(command.module_path, { Place }, { OfAnsiblePlaybook })
	function command.extra_vars(value) return made({ "--extra-vars", words.text(value) }, {  }) end
	--: is_function(command.extra_vars, { String }, { OfAnsiblePlaybook })
	function command.forks(value) return made({ "--forks", words.text(value) }, {  }) end
	--: is_function(command.forks, { String }, { OfAnsiblePlaybook })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfAnsiblePlaybook })
	function command.inventory() return made({ "--inventory" }, {}) end
	--: is_function(command.inventory, {  }, { OfAnsiblePlaybook })
	function command.inventory_file(value) return made({ "--inventory-file", words.text(value) }, {  }) end
	--: is_function(command.inventory_file, { String }, { OfAnsiblePlaybook })
	function command.ask_pass() return made({ "--ask-pass" }, {}) end
	--: is_function(command.ask_pass, {  }, { OfAnsiblePlaybook })
	function command.limit(value) return made({ "--limit", words.text(value) }, {  }) end
	--: is_function(command.limit, { String }, { OfAnsiblePlaybook })
	function command.tags(value) return made({ "--tags", words.text(value) }, {  }) end
	--: is_function(command.tags, { String }, { OfAnsiblePlaybook })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfAnsiblePlaybook })
	function command.private_key(value) return made({ "--private-key", value.path }, { value }) end
	--: is_function(command.private_key, { Place }, { OfAnsiblePlaybook })
	function command.key_file(value) return made({ "--key-file", value.path }, { value }) end
	--: is_function(command.key_file, { Place }, { OfAnsiblePlaybook })
	function command.scp_extra_args(value) return made({ "--scp-extra-args", words.text(value) }, {  }) end
	--: is_function(command.scp_extra_args, { String }, { OfAnsiblePlaybook })
	function command.sftp_extra_args(value) return made({ "--sftp-extra-args", words.text(value) }, {  }) end
	--: is_function(command.sftp_extra_args, { String }, { OfAnsiblePlaybook })
	function command.ssh_common_args(value) return made({ "--ssh-common-args", words.text(value) }, {  }) end
	--: is_function(command.ssh_common_args, { String }, { OfAnsiblePlaybook })
	function command.ssh_extra_args(value) return made({ "--ssh-extra-args", words.text(value) }, {  }) end
	--: is_function(command.ssh_extra_args, { String }, { OfAnsiblePlaybook })
	function command.timeout(value) return made({ "--timeout", words.text(value) }, {  }) end
	--: is_function(command.timeout, { String }, { OfAnsiblePlaybook })
	function command.connection(value) return made({ "--connection", words.text(value) }, {  }) end
	--: is_function(command.connection, { String }, { OfAnsiblePlaybook })
	function command.user(value) return made({ "--user", words.text(value) }, {  }) end
	--: is_function(command.user, { String }, { OfAnsiblePlaybook })
	function command.become_method(value) return made({ "--become-method", words.text(value) }, {  }) end
	--: is_function(command.become_method, { String }, { OfAnsiblePlaybook })
	function command.become_user(value) return made({ "--become-user", words.text(value) }, {  }) end
	--: is_function(command.become_user, { String }, { OfAnsiblePlaybook })
	function command.become() return made({ "--become" }, {}) end
	--: is_function(command.become, {  }, { OfAnsiblePlaybook })
	M.itself = command
end

return M
