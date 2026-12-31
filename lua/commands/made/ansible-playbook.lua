-- Made by lua/commands/from_manuals/write_lua.lua from ansible-playbook.help. Change that or its sources, not this.
local words = require("commands.argument_list")
local places = require("commands.path_capabilities")

--: local Place = places.PathCapability
--: local Call = words.Call
local M = {}

--: OfAnsiblePlaybook = { is = "ansible-playbook", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfAnsiblePlaybook, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfAnsiblePlaybook)
		return { is = "ansible-playbook", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfAnsiblePlaybook))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("ansible-playbook", {  }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfAnsiblePlaybook)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfAnsiblePlaybook)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfAnsiblePlaybook)
		return made({ words.checked_text(value) }, {})
	end
	function command.connection_password_file(value)
		--: is(value, Place)
		--: returns(OfAnsiblePlaybook)
		return made({ "--connection-password-file", value.path }, { value })
	end
	function command.become_password_file(values)
		--: is(values, List(String))
		--: returns(OfAnsiblePlaybook)
		local list = { "--become-password-file" } for _, value in ipairs(values) do list[#list + 1] = words.checked_text(value) end return made(list, {})
	end
	function command.vault_password_file(values)
		--: is(values, List(String))
		--: returns(OfAnsiblePlaybook)
		local list = { "--vault-password-file" } for _, value in ipairs(values) do list[#list + 1] = words.checked_text(value) end return made(list, {})
	end
	function command.become_password_file_()
		--: returns(OfAnsiblePlaybook)
		return made({ "--become-password-file" }, {})
	end
	function command.become_pass_file(value)
		--: is(value, Place)
		--: returns(OfAnsiblePlaybook)
		return made({ "--become-pass-file", value.path }, { value })
	end
	function command.connection_password_file_()
		--: returns(OfAnsiblePlaybook)
		return made({ "--connection-password-file" }, {})
	end
	function command.conn_pass_file(value)
		--: is(value, Place)
		--: returns(OfAnsiblePlaybook)
		return made({ "--conn-pass-file", value.path }, { value })
	end
	function command.flush_cache()
		--: returns(OfAnsiblePlaybook)
		return made({ "--flush-cache" }, {})
	end
	function command.force_handlers()
		--: returns(OfAnsiblePlaybook)
		return made({ "--force-handlers" }, {})
	end
	function command.list_hosts()
		--: returns(OfAnsiblePlaybook)
		return made({ "--list-hosts" }, {})
	end
	function command.list_tags()
		--: returns(OfAnsiblePlaybook)
		return made({ "--list-tags" }, {})
	end
	function command.list_tasks()
		--: returns(OfAnsiblePlaybook)
		return made({ "--list-tasks" }, {})
	end
	function command.skip_tags(value)
		--: is(value, String)
		--: returns(OfAnsiblePlaybook)
		return made({ "--skip-tags", words.checked_text(value) }, {  })
	end
	function command.start_at_task(value)
		--: is(value, String)
		--: returns(OfAnsiblePlaybook)
		return made({ "--start-at-task", words.checked_text(value) }, {  })
	end
	function command.step()
		--: returns(OfAnsiblePlaybook)
		return made({ "--step" }, {})
	end
	function command.syntax_check()
		--: returns(OfAnsiblePlaybook)
		return made({ "--syntax-check" }, {})
	end
	function command.vault_id(value)
		--: is(value, String)
		--: returns(OfAnsiblePlaybook)
		return made({ "--vault-id", words.checked_text(value) }, {  })
	end
	function command.vault_password_file_()
		--: returns(OfAnsiblePlaybook)
		return made({ "--vault-password-file" }, {})
	end
	function command.vault_pass_file(value)
		--: is(value, Place)
		--: returns(OfAnsiblePlaybook)
		return made({ "--vault-pass-file", value.path }, { value })
	end
	function command.version()
		--: returns(OfAnsiblePlaybook)
		return made({ "--version" }, {})
	end
	function command.check()
		--: returns(OfAnsiblePlaybook)
		return made({ "--check" }, {})
	end
	function command.diff()
		--: returns(OfAnsiblePlaybook)
		return made({ "--diff" }, {})
	end
	function command.ask_vault_password()
		--: returns(OfAnsiblePlaybook)
		return made({ "--ask-vault-password" }, {})
	end
	function command.ask_vault_pass()
		--: returns(OfAnsiblePlaybook)
		return made({ "--ask-vault-pass" }, {})
	end
	function command.ask_become_pass()
		--: returns(OfAnsiblePlaybook)
		return made({ "--ask-become-pass" }, {})
	end
	function command.module_path(value)
		--: is(value, Place)
		--: returns(OfAnsiblePlaybook)
		return made({ "--module-path", value.path }, { value })
	end
	function command.extra_vars(value)
		--: is(value, String)
		--: returns(OfAnsiblePlaybook)
		return made({ "--extra-vars", words.checked_text(value) }, {  })
	end
	function command.forks(value)
		--: is(value, String)
		--: returns(OfAnsiblePlaybook)
		return made({ "--forks", words.checked_text(value) }, {  })
	end
	function command.help()
		--: returns(OfAnsiblePlaybook)
		return made({ "--help" }, {})
	end
	function command.inventory()
		--: returns(OfAnsiblePlaybook)
		return made({ "--inventory" }, {})
	end
	function command.inventory_file(value)
		--: is(value, String)
		--: returns(OfAnsiblePlaybook)
		return made({ "--inventory-file", words.checked_text(value) }, {  })
	end
	function command.ask_pass()
		--: returns(OfAnsiblePlaybook)
		return made({ "--ask-pass" }, {})
	end
	function command.limit(value)
		--: is(value, String)
		--: returns(OfAnsiblePlaybook)
		return made({ "--limit", words.checked_text(value) }, {  })
	end
	function command.tags(value)
		--: is(value, String)
		--: returns(OfAnsiblePlaybook)
		return made({ "--tags", words.checked_text(value) }, {  })
	end
	function command.verbose()
		--: returns(OfAnsiblePlaybook)
		return made({ "--verbose" }, {})
	end
	function command.private_key(value)
		--: is(value, Place)
		--: returns(OfAnsiblePlaybook)
		return made({ "--private-key", value.path }, { value })
	end
	function command.key_file(value)
		--: is(value, Place)
		--: returns(OfAnsiblePlaybook)
		return made({ "--key-file", value.path }, { value })
	end
	function command.scp_extra_args(value)
		--: is(value, String)
		--: returns(OfAnsiblePlaybook)
		return made({ "--scp-extra-args", words.checked_text(value) }, {  })
	end
	function command.sftp_extra_args(value)
		--: is(value, String)
		--: returns(OfAnsiblePlaybook)
		return made({ "--sftp-extra-args", words.checked_text(value) }, {  })
	end
	function command.ssh_common_args(value)
		--: is(value, String)
		--: returns(OfAnsiblePlaybook)
		return made({ "--ssh-common-args", words.checked_text(value) }, {  })
	end
	function command.ssh_extra_args(value)
		--: is(value, String)
		--: returns(OfAnsiblePlaybook)
		return made({ "--ssh-extra-args", words.checked_text(value) }, {  })
	end
	function command.timeout(value)
		--: is(value, String)
		--: returns(OfAnsiblePlaybook)
		return made({ "--timeout", words.checked_text(value) }, {  })
	end
	function command.connection(value)
		--: is(value, String)
		--: returns(OfAnsiblePlaybook)
		return made({ "--connection", words.checked_text(value) }, {  })
	end
	function command.user(value)
		--: is(value, String)
		--: returns(OfAnsiblePlaybook)
		return made({ "--user", words.checked_text(value) }, {  })
	end
	function command.become_method(value)
		--: is(value, String)
		--: returns(OfAnsiblePlaybook)
		return made({ "--become-method", words.checked_text(value) }, {  })
	end
	function command.become_user(value)
		--: is(value, String)
		--: returns(OfAnsiblePlaybook)
		return made({ "--become-user", words.checked_text(value) }, {  })
	end
	function command.become()
		--: returns(OfAnsiblePlaybook)
		return made({ "--become" }, {})
	end
	M.itself = command
end

return M
