-- Made by lua/commands/from_manuals/write_lua.lua from 38 sources, svn add.help to svn upgrade.help. Change that or its sources, not this.
local words = require("commands.argument_list")
local places = require("commands.path_capabilities")

--: local Place = places.PathCapability
--: local Call = words.Call
local M = {}

--: OfSvn = { is = "svn", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfSvn, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfSvn)
		return { is = "svn", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfSvn))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("svn", {  }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfSvn)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfSvn)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfSvn)
		return made({ words.checked_text(value) }, {})
	end
	M.itself = command
end

--: OfSvnAdd = { is = "svn add", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfSvnAdd, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfSvnAdd)
		return { is = "svn add", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfSvnAdd))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("svn", { "add" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfSvnAdd)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfSvnAdd)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfSvnAdd)
		return made({ words.checked_text(value) }, {})
	end
	function command.targets(value)
		--: is(value, String)
		--: returns(OfSvnAdd)
		return made({ "--targets", words.checked_text(value) }, {  })
	end
	function command.non_recursive()
		--: returns(OfSvnAdd)
		return made({ "--non-recursive" }, {})
	end
	function command.depth(value)
		--: is(value, String)
		--: returns(OfSvnAdd)
		return made({ "--depth", words.checked_text(value) }, {  })
	end
	function command.quiet()
		--: returns(OfSvnAdd)
		return made({ "--quiet" }, {})
	end
	function command.force()
		--: returns(OfSvnAdd)
		return made({ "--force" }, {})
	end
	function command.no_ignore()
		--: returns(OfSvnAdd)
		return made({ "--no-ignore" }, {})
	end
	function command.auto_props()
		--: returns(OfSvnAdd)
		return made({ "--auto-props" }, {})
	end
	function command.no_auto_props()
		--: returns(OfSvnAdd)
		return made({ "--no-auto-props" }, {})
	end
	function command.parents()
		--: returns(OfSvnAdd)
		return made({ "--parents" }, {})
	end
	function command.username(value)
		--: is(value, String)
		--: returns(OfSvnAdd)
		return made({ "--username", words.checked_text(value) }, {  })
	end
	function command.password(value)
		--: is(value, String)
		--: returns(OfSvnAdd)
		return made({ "--password", words.checked_text(value) }, {  })
	end
	function command.password_from_stdin()
		--: returns(OfSvnAdd)
		return made({ "--password-from-stdin" }, {})
	end
	function command.no_auth_cache()
		--: returns(OfSvnAdd)
		return made({ "--no-auth-cache" }, {})
	end
	function command.non_interactive()
		--: returns(OfSvnAdd)
		return made({ "--non-interactive" }, {})
	end
	function command.force_interactive()
		--: returns(OfSvnAdd)
		return made({ "--force-interactive" }, {})
	end
	function command.trust_server_cert()
		--: returns(OfSvnAdd)
		return made({ "--trust-server-cert" }, {})
	end
	function command.trust_server_cert_failures(value)
		--: is(value, String)
		--: returns(OfSvnAdd)
		return made({ "--trust-server-cert-failures=" .. words.checked_text(value) }, {  })
	end
	function command.config_dir(value)
		--: is(value, String)
		--: returns(OfSvnAdd)
		return made({ "--config-dir", words.checked_text(value) }, {  })
	end
	function command.config_option(value)
		--: is(value, String)
		--: returns(OfSvnAdd)
		return made({ "--config-option", words.checked_text(value) }, {  })
	end
	M.add = command
end

--: OfSvnAuth = { is = "svn auth", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfSvnAuth, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfSvnAuth)
		return { is = "svn auth", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfSvnAuth))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("svn", { "auth" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfSvnAuth)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfSvnAuth)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfSvnAuth)
		return made({ words.checked_text(value) }, {})
	end
	function command.remove()
		--: returns(OfSvnAuth)
		return made({ "--remove" }, {})
	end
	function command.show_passwords()
		--: returns(OfSvnAuth)
		return made({ "--show-passwords" }, {})
	end
	function command.username(value)
		--: is(value, String)
		--: returns(OfSvnAuth)
		return made({ "--username", words.checked_text(value) }, {  })
	end
	function command.password(value)
		--: is(value, String)
		--: returns(OfSvnAuth)
		return made({ "--password", words.checked_text(value) }, {  })
	end
	function command.password_from_stdin()
		--: returns(OfSvnAuth)
		return made({ "--password-from-stdin" }, {})
	end
	function command.no_auth_cache()
		--: returns(OfSvnAuth)
		return made({ "--no-auth-cache" }, {})
	end
	function command.non_interactive()
		--: returns(OfSvnAuth)
		return made({ "--non-interactive" }, {})
	end
	function command.force_interactive()
		--: returns(OfSvnAuth)
		return made({ "--force-interactive" }, {})
	end
	function command.trust_server_cert()
		--: returns(OfSvnAuth)
		return made({ "--trust-server-cert" }, {})
	end
	function command.trust_server_cert_failures(value)
		--: is(value, String)
		--: returns(OfSvnAuth)
		return made({ "--trust-server-cert-failures=" .. words.checked_text(value) }, {  })
	end
	function command.config_dir(value)
		--: is(value, String)
		--: returns(OfSvnAuth)
		return made({ "--config-dir", words.checked_text(value) }, {  })
	end
	function command.config_option(value)
		--: is(value, String)
		--: returns(OfSvnAuth)
		return made({ "--config-option", words.checked_text(value) }, {  })
	end
	M.auth = command
end

--: OfSvnBlame = { is = "svn blame", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfSvnBlame, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfSvnBlame)
		return { is = "svn blame", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfSvnBlame))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("svn", { "blame" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfSvnBlame)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfSvnBlame)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfSvnBlame)
		return made({ words.checked_text(value) }, {})
	end
	function command.rM_N()
		--: returns(OfSvnBlame)
		return made({ "-rM:N" }, {})
	end
	function command.revision(value)
		--: is(value, String)
		--: returns(OfSvnBlame)
		return made({ "--revision", words.checked_text(value) }, {  })
	end
	function command.verbose()
		--: returns(OfSvnBlame)
		return made({ "--verbose" }, {})
	end
	function command.use_merge_history()
		--: returns(OfSvnBlame)
		return made({ "--use-merge-history" }, {})
	end
	function command.incremental()
		--: returns(OfSvnBlame)
		return made({ "--incremental" }, {})
	end
	function command.xml()
		--: returns(OfSvnBlame)
		return made({ "--xml" }, {})
	end
	function command.extensions(value)
		--: is(value, String)
		--: returns(OfSvnBlame)
		return made({ "--extensions", words.checked_text(value) }, {  })
	end
	function command.unified()
		--: returns(OfSvnBlame)
		return made({ "--unified" }, {})
	end
	function command.ignore_space_change(value, value_2, value_3)
		--: is(value, String); is(value_2, String); is(value_3, String)
		--: returns(OfSvnBlame)
		return made({ "--ignore-space-change", words.checked_text(value), words.checked_text(value_2), words.checked_text(value_3) }, {  })
	end
	function command.ignore_all_space()
		--: returns(OfSvnBlame)
		return made({ "--ignore-all-space" }, {})
	end
	function command.ignore_eol_style()
		--: returns(OfSvnBlame)
		return made({ "--ignore-eol-style" }, {})
	end
	function command.context(value)
		--: is(value, String)
		--: returns(OfSvnBlame)
		return made({ "--context", words.checked_text(value) }, {  })
	end
	function command.show_c_function(value, value_2, value_3, value_4)
		--: is(value, String); is(value_2, String); is(value_3, String); is(value_4, String)
		--: returns(OfSvnBlame)
		return made({ "--show-c-function", words.checked_text(value), words.checked_text(value_2), words.checked_text(value_3), words.checked_text(value_4) }, {  })
	end
	function command.force()
		--: returns(OfSvnBlame)
		return made({ "--force" }, {})
	end
	function command.username(value)
		--: is(value, String)
		--: returns(OfSvnBlame)
		return made({ "--username", words.checked_text(value) }, {  })
	end
	function command.password(value)
		--: is(value, String)
		--: returns(OfSvnBlame)
		return made({ "--password", words.checked_text(value) }, {  })
	end
	function command.password_from_stdin()
		--: returns(OfSvnBlame)
		return made({ "--password-from-stdin" }, {})
	end
	function command.no_auth_cache()
		--: returns(OfSvnBlame)
		return made({ "--no-auth-cache" }, {})
	end
	function command.non_interactive()
		--: returns(OfSvnBlame)
		return made({ "--non-interactive" }, {})
	end
	function command.force_interactive()
		--: returns(OfSvnBlame)
		return made({ "--force-interactive" }, {})
	end
	function command.trust_server_cert()
		--: returns(OfSvnBlame)
		return made({ "--trust-server-cert" }, {})
	end
	function command.trust_server_cert_failures(value)
		--: is(value, String)
		--: returns(OfSvnBlame)
		return made({ "--trust-server-cert-failures=" .. words.checked_text(value) }, {  })
	end
	function command.config_dir(value)
		--: is(value, String)
		--: returns(OfSvnBlame)
		return made({ "--config-dir", words.checked_text(value) }, {  })
	end
	function command.config_option(value)
		--: is(value, String)
		--: returns(OfSvnBlame)
		return made({ "--config-option", words.checked_text(value) }, {  })
	end
	M.blame = command
end

--: OfSvnCat = { is = "svn cat", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfSvnCat, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfSvnCat)
		return { is = "svn cat", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfSvnCat))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("svn", { "cat" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfSvnCat)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfSvnCat)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfSvnCat)
		return made({ words.checked_text(value) }, {})
	end
	function command.revision(value)
		--: is(value, String)
		--: returns(OfSvnCat)
		return made({ "--revision", words.checked_text(value) }, {  })
	end
	function command.ignore_keywords()
		--: returns(OfSvnCat)
		return made({ "--ignore-keywords" }, {})
	end
	function command.username(value)
		--: is(value, String)
		--: returns(OfSvnCat)
		return made({ "--username", words.checked_text(value) }, {  })
	end
	function command.password(value)
		--: is(value, String)
		--: returns(OfSvnCat)
		return made({ "--password", words.checked_text(value) }, {  })
	end
	function command.password_from_stdin()
		--: returns(OfSvnCat)
		return made({ "--password-from-stdin" }, {})
	end
	function command.no_auth_cache()
		--: returns(OfSvnCat)
		return made({ "--no-auth-cache" }, {})
	end
	function command.non_interactive()
		--: returns(OfSvnCat)
		return made({ "--non-interactive" }, {})
	end
	function command.force_interactive()
		--: returns(OfSvnCat)
		return made({ "--force-interactive" }, {})
	end
	function command.trust_server_cert()
		--: returns(OfSvnCat)
		return made({ "--trust-server-cert" }, {})
	end
	function command.trust_server_cert_failures(value)
		--: is(value, String)
		--: returns(OfSvnCat)
		return made({ "--trust-server-cert-failures=" .. words.checked_text(value) }, {  })
	end
	function command.config_dir(value)
		--: is(value, String)
		--: returns(OfSvnCat)
		return made({ "--config-dir", words.checked_text(value) }, {  })
	end
	function command.config_option(value)
		--: is(value, String)
		--: returns(OfSvnCat)
		return made({ "--config-option", words.checked_text(value) }, {  })
	end
	M.cat = command
end

--: OfSvnChangelist = { is = "svn changelist", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfSvnChangelist, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfSvnChangelist)
		return { is = "svn changelist", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfSvnChangelist))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("svn", { "changelist" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfSvnChangelist)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfSvnChangelist)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfSvnChangelist)
		return made({ words.checked_text(value) }, {})
	end
	function command.quiet()
		--: returns(OfSvnChangelist)
		return made({ "--quiet" }, {})
	end
	function command.recursive()
		--: returns(OfSvnChangelist)
		return made({ "--recursive" }, {})
	end
	function command.depth(value)
		--: is(value, String)
		--: returns(OfSvnChangelist)
		return made({ "--depth", words.checked_text(value) }, {  })
	end
	function command.remove()
		--: returns(OfSvnChangelist)
		return made({ "--remove" }, {})
	end
	function command.targets(value)
		--: is(value, String)
		--: returns(OfSvnChangelist)
		return made({ "--targets", words.checked_text(value) }, {  })
	end
	function command.changelist(values)
		--: is(values, List(String))
		--: returns(OfSvnChangelist)
		local list = { "--changelist" } for _, value in ipairs(values) do list[#list + 1] = words.checked_text(value) end return made(list, {})
	end
	function command.username(value)
		--: is(value, String)
		--: returns(OfSvnChangelist)
		return made({ "--username", words.checked_text(value) }, {  })
	end
	function command.password(value)
		--: is(value, String)
		--: returns(OfSvnChangelist)
		return made({ "--password", words.checked_text(value) }, {  })
	end
	function command.password_from_stdin()
		--: returns(OfSvnChangelist)
		return made({ "--password-from-stdin" }, {})
	end
	function command.no_auth_cache()
		--: returns(OfSvnChangelist)
		return made({ "--no-auth-cache" }, {})
	end
	function command.non_interactive()
		--: returns(OfSvnChangelist)
		return made({ "--non-interactive" }, {})
	end
	function command.force_interactive()
		--: returns(OfSvnChangelist)
		return made({ "--force-interactive" }, {})
	end
	function command.trust_server_cert()
		--: returns(OfSvnChangelist)
		return made({ "--trust-server-cert" }, {})
	end
	function command.trust_server_cert_failures(value)
		--: is(value, String)
		--: returns(OfSvnChangelist)
		return made({ "--trust-server-cert-failures=" .. words.checked_text(value) }, {  })
	end
	function command.config_dir(value)
		--: is(value, String)
		--: returns(OfSvnChangelist)
		return made({ "--config-dir", words.checked_text(value) }, {  })
	end
	function command.config_option(value)
		--: is(value, String)
		--: returns(OfSvnChangelist)
		return made({ "--config-option", words.checked_text(value) }, {  })
	end
	M.changelist = command
end

--: OfSvnCheckout = { is = "svn checkout", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfSvnCheckout, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfSvnCheckout)
		return { is = "svn checkout", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfSvnCheckout))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("svn", { "checkout" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfSvnCheckout)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfSvnCheckout)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfSvnCheckout)
		return made({ words.checked_text(value) }, {})
	end
	function command.revision(value)
		--: is(value, String)
		--: returns(OfSvnCheckout)
		return made({ "--revision", words.checked_text(value) }, {  })
	end
	function command.quiet()
		--: returns(OfSvnCheckout)
		return made({ "--quiet" }, {})
	end
	function command.non_recursive()
		--: returns(OfSvnCheckout)
		return made({ "--non-recursive" }, {})
	end
	function command.depth(value)
		--: is(value, String)
		--: returns(OfSvnCheckout)
		return made({ "--depth", words.checked_text(value) }, {  })
	end
	function command.force()
		--: returns(OfSvnCheckout)
		return made({ "--force" }, {})
	end
	function command.ignore_externals()
		--: returns(OfSvnCheckout)
		return made({ "--ignore-externals" }, {})
	end
	function command.username(value)
		--: is(value, String)
		--: returns(OfSvnCheckout)
		return made({ "--username", words.checked_text(value) }, {  })
	end
	function command.password(value)
		--: is(value, String)
		--: returns(OfSvnCheckout)
		return made({ "--password", words.checked_text(value) }, {  })
	end
	function command.password_from_stdin()
		--: returns(OfSvnCheckout)
		return made({ "--password-from-stdin" }, {})
	end
	function command.no_auth_cache()
		--: returns(OfSvnCheckout)
		return made({ "--no-auth-cache" }, {})
	end
	function command.non_interactive()
		--: returns(OfSvnCheckout)
		return made({ "--non-interactive" }, {})
	end
	function command.force_interactive()
		--: returns(OfSvnCheckout)
		return made({ "--force-interactive" }, {})
	end
	function command.trust_server_cert()
		--: returns(OfSvnCheckout)
		return made({ "--trust-server-cert" }, {})
	end
	function command.trust_server_cert_failures(value)
		--: is(value, String)
		--: returns(OfSvnCheckout)
		return made({ "--trust-server-cert-failures=" .. words.checked_text(value) }, {  })
	end
	function command.config_dir(value)
		--: is(value, String)
		--: returns(OfSvnCheckout)
		return made({ "--config-dir", words.checked_text(value) }, {  })
	end
	function command.config_option(value)
		--: is(value, String)
		--: returns(OfSvnCheckout)
		return made({ "--config-option", words.checked_text(value) }, {  })
	end
	M.checkout = command
end

--: OfSvnCleanup = { is = "svn cleanup", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfSvnCleanup, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfSvnCleanup)
		return { is = "svn cleanup", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfSvnCleanup))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("svn", { "cleanup" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfSvnCleanup)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfSvnCleanup)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfSvnCleanup)
		return made({ words.checked_text(value) }, {})
	end
	function command.vacuum_pristines()
		--: returns(OfSvnCleanup)
		return made({ "--vacuum-pristines" }, {})
	end
	function command.remove_unversioned()
		--: returns(OfSvnCleanup)
		return made({ "--remove-unversioned" }, {})
	end
	function command.remove_ignored()
		--: returns(OfSvnCleanup)
		return made({ "--remove-ignored" }, {})
	end
	function command.vacuum_pristines_()
		--: returns(OfSvnCleanup)
		return made({ "--vacuum-pristines" }, {})
	end
	function command.include_externals()
		--: returns(OfSvnCleanup)
		return made({ "--include-externals" }, {})
	end
	function command.quiet()
		--: returns(OfSvnCleanup)
		return made({ "--quiet" }, {})
	end
	function command.diff3_cmd(value)
		--: is(value, String)
		--: returns(OfSvnCleanup)
		return made({ "--diff3-cmd", words.checked_text(value) }, {  })
	end
	function command.username(value)
		--: is(value, String)
		--: returns(OfSvnCleanup)
		return made({ "--username", words.checked_text(value) }, {  })
	end
	function command.password(value)
		--: is(value, String)
		--: returns(OfSvnCleanup)
		return made({ "--password", words.checked_text(value) }, {  })
	end
	function command.password_from_stdin()
		--: returns(OfSvnCleanup)
		return made({ "--password-from-stdin" }, {})
	end
	function command.no_auth_cache()
		--: returns(OfSvnCleanup)
		return made({ "--no-auth-cache" }, {})
	end
	function command.non_interactive()
		--: returns(OfSvnCleanup)
		return made({ "--non-interactive" }, {})
	end
	function command.force_interactive()
		--: returns(OfSvnCleanup)
		return made({ "--force-interactive" }, {})
	end
	function command.trust_server_cert()
		--: returns(OfSvnCleanup)
		return made({ "--trust-server-cert" }, {})
	end
	function command.trust_server_cert_failures(value)
		--: is(value, String)
		--: returns(OfSvnCleanup)
		return made({ "--trust-server-cert-failures=" .. words.checked_text(value) }, {  })
	end
	function command.config_dir(value)
		--: is(value, String)
		--: returns(OfSvnCleanup)
		return made({ "--config-dir", words.checked_text(value) }, {  })
	end
	function command.config_option(value)
		--: is(value, String)
		--: returns(OfSvnCleanup)
		return made({ "--config-option", words.checked_text(value) }, {  })
	end
	M.cleanup = command
end

--: OfSvnCommit = { is = "svn commit", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfSvnCommit, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfSvnCommit)
		return { is = "svn commit", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfSvnCommit))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("svn", { "commit" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfSvnCommit)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfSvnCommit)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfSvnCommit)
		return made({ words.checked_text(value) }, {})
	end
	function command.quiet()
		--: returns(OfSvnCommit)
		return made({ "--quiet" }, {})
	end
	function command.non_recursive()
		--: returns(OfSvnCommit)
		return made({ "--non-recursive" }, {})
	end
	function command.depth(value)
		--: is(value, String)
		--: returns(OfSvnCommit)
		return made({ "--depth", words.checked_text(value) }, {  })
	end
	function command.targets(value)
		--: is(value, String)
		--: returns(OfSvnCommit)
		return made({ "--targets", words.checked_text(value) }, {  })
	end
	function command.no_unlock()
		--: returns(OfSvnCommit)
		return made({ "--no-unlock" }, {})
	end
	function command.message(value)
		--: is(value, String)
		--: returns(OfSvnCommit)
		return made({ "--message", words.checked_text(value) }, {  })
	end
	function command.file(value)
		--: is(value, String)
		--: returns(OfSvnCommit)
		return made({ "--file", words.checked_text(value) }, {  })
	end
	function command.force_log()
		--: returns(OfSvnCommit)
		return made({ "--force-log" }, {})
	end
	function command.editor_cmd(value)
		--: is(value, String)
		--: returns(OfSvnCommit)
		return made({ "--editor-cmd", words.checked_text(value) }, {  })
	end
	function command.encoding(value)
		--: is(value, String)
		--: returns(OfSvnCommit)
		return made({ "--encoding", words.checked_text(value) }, {  })
	end
	function command.with_revprop(value)
		--: is(value, String)
		--: returns(OfSvnCommit)
		return made({ "--with-revprop", words.checked_text(value) }, {  })
	end
	function command.changelist(values)
		--: is(values, List(String))
		--: returns(OfSvnCommit)
		local list = { "--changelist" } for _, value in ipairs(values) do list[#list + 1] = words.checked_text(value) end return made(list, {})
	end
	function command.keep_changelists()
		--: returns(OfSvnCommit)
		return made({ "--keep-changelists" }, {})
	end
	function command.include_externals()
		--: returns(OfSvnCommit)
		return made({ "--include-externals" }, {})
	end
	function command.username(value)
		--: is(value, String)
		--: returns(OfSvnCommit)
		return made({ "--username", words.checked_text(value) }, {  })
	end
	function command.password(value)
		--: is(value, String)
		--: returns(OfSvnCommit)
		return made({ "--password", words.checked_text(value) }, {  })
	end
	function command.password_from_stdin()
		--: returns(OfSvnCommit)
		return made({ "--password-from-stdin" }, {})
	end
	function command.no_auth_cache()
		--: returns(OfSvnCommit)
		return made({ "--no-auth-cache" }, {})
	end
	function command.non_interactive()
		--: returns(OfSvnCommit)
		return made({ "--non-interactive" }, {})
	end
	function command.force_interactive()
		--: returns(OfSvnCommit)
		return made({ "--force-interactive" }, {})
	end
	function command.trust_server_cert()
		--: returns(OfSvnCommit)
		return made({ "--trust-server-cert" }, {})
	end
	function command.trust_server_cert_failures(value)
		--: is(value, String)
		--: returns(OfSvnCommit)
		return made({ "--trust-server-cert-failures=" .. words.checked_text(value) }, {  })
	end
	function command.config_dir(value)
		--: is(value, String)
		--: returns(OfSvnCommit)
		return made({ "--config-dir", words.checked_text(value) }, {  })
	end
	function command.config_option(value)
		--: is(value, String)
		--: returns(OfSvnCommit)
		return made({ "--config-option", words.checked_text(value) }, {  })
	end
	M.commit = command
end

--: OfSvnCopy = { is = "svn copy", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfSvnCopy, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfSvnCopy)
		return { is = "svn copy", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfSvnCopy))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("svn", { "copy" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfSvnCopy)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfSvnCopy)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfSvnCopy)
		return made({ words.checked_text(value) }, {})
	end
	function command.revision(value)
		--: is(value, String)
		--: returns(OfSvnCopy)
		return made({ "--revision", words.checked_text(value) }, {  })
	end
	function command.quiet()
		--: returns(OfSvnCopy)
		return made({ "--quiet" }, {})
	end
	function command.ignore_externals()
		--: returns(OfSvnCopy)
		return made({ "--ignore-externals" }, {})
	end
	function command.parents()
		--: returns(OfSvnCopy)
		return made({ "--parents" }, {})
	end
	function command.message(value)
		--: is(value, String)
		--: returns(OfSvnCopy)
		return made({ "--message", words.checked_text(value) }, {  })
	end
	function command.file(value)
		--: is(value, String)
		--: returns(OfSvnCopy)
		return made({ "--file", words.checked_text(value) }, {  })
	end
	function command.force_log()
		--: returns(OfSvnCopy)
		return made({ "--force-log" }, {})
	end
	function command.editor_cmd(value)
		--: is(value, String)
		--: returns(OfSvnCopy)
		return made({ "--editor-cmd", words.checked_text(value) }, {  })
	end
	function command.encoding(value)
		--: is(value, String)
		--: returns(OfSvnCopy)
		return made({ "--encoding", words.checked_text(value) }, {  })
	end
	function command.with_revprop(value)
		--: is(value, String)
		--: returns(OfSvnCopy)
		return made({ "--with-revprop", words.checked_text(value) }, {  })
	end
	function command.pin_externals()
		--: returns(OfSvnCopy)
		return made({ "--pin-externals" }, {})
	end
	function command.username(value)
		--: is(value, String)
		--: returns(OfSvnCopy)
		return made({ "--username", words.checked_text(value) }, {  })
	end
	function command.password(value)
		--: is(value, String)
		--: returns(OfSvnCopy)
		return made({ "--password", words.checked_text(value) }, {  })
	end
	function command.password_from_stdin()
		--: returns(OfSvnCopy)
		return made({ "--password-from-stdin" }, {})
	end
	function command.no_auth_cache()
		--: returns(OfSvnCopy)
		return made({ "--no-auth-cache" }, {})
	end
	function command.non_interactive()
		--: returns(OfSvnCopy)
		return made({ "--non-interactive" }, {})
	end
	function command.force_interactive()
		--: returns(OfSvnCopy)
		return made({ "--force-interactive" }, {})
	end
	function command.trust_server_cert()
		--: returns(OfSvnCopy)
		return made({ "--trust-server-cert" }, {})
	end
	function command.trust_server_cert_failures(value)
		--: is(value, String)
		--: returns(OfSvnCopy)
		return made({ "--trust-server-cert-failures=" .. words.checked_text(value) }, {  })
	end
	function command.config_dir(value)
		--: is(value, String)
		--: returns(OfSvnCopy)
		return made({ "--config-dir", words.checked_text(value) }, {  })
	end
	function command.config_option(value)
		--: is(value, String)
		--: returns(OfSvnCopy)
		return made({ "--config-option", words.checked_text(value) }, {  })
	end
	M.copy = command
end

--: OfSvnDelete = { is = "svn delete", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfSvnDelete, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfSvnDelete)
		return { is = "svn delete", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfSvnDelete))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("svn", { "delete" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfSvnDelete)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfSvnDelete)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfSvnDelete)
		return made({ words.checked_text(value) }, {})
	end
	function command.force()
		--: returns(OfSvnDelete)
		return made({ "--force" }, {})
	end
	function command.quiet()
		--: returns(OfSvnDelete)
		return made({ "--quiet" }, {})
	end
	function command.targets(value)
		--: is(value, String)
		--: returns(OfSvnDelete)
		return made({ "--targets", words.checked_text(value) }, {  })
	end
	function command.message(value)
		--: is(value, String)
		--: returns(OfSvnDelete)
		return made({ "--message", words.checked_text(value) }, {  })
	end
	function command.file(value)
		--: is(value, String)
		--: returns(OfSvnDelete)
		return made({ "--file", words.checked_text(value) }, {  })
	end
	function command.force_log()
		--: returns(OfSvnDelete)
		return made({ "--force-log" }, {})
	end
	function command.editor_cmd(value)
		--: is(value, String)
		--: returns(OfSvnDelete)
		return made({ "--editor-cmd", words.checked_text(value) }, {  })
	end
	function command.encoding(value)
		--: is(value, String)
		--: returns(OfSvnDelete)
		return made({ "--encoding", words.checked_text(value) }, {  })
	end
	function command.with_revprop(value)
		--: is(value, String)
		--: returns(OfSvnDelete)
		return made({ "--with-revprop", words.checked_text(value) }, {  })
	end
	function command.keep_local()
		--: returns(OfSvnDelete)
		return made({ "--keep-local" }, {})
	end
	function command.username(value)
		--: is(value, String)
		--: returns(OfSvnDelete)
		return made({ "--username", words.checked_text(value) }, {  })
	end
	function command.password(value)
		--: is(value, String)
		--: returns(OfSvnDelete)
		return made({ "--password", words.checked_text(value) }, {  })
	end
	function command.password_from_stdin()
		--: returns(OfSvnDelete)
		return made({ "--password-from-stdin" }, {})
	end
	function command.no_auth_cache()
		--: returns(OfSvnDelete)
		return made({ "--no-auth-cache" }, {})
	end
	function command.non_interactive()
		--: returns(OfSvnDelete)
		return made({ "--non-interactive" }, {})
	end
	function command.force_interactive()
		--: returns(OfSvnDelete)
		return made({ "--force-interactive" }, {})
	end
	function command.trust_server_cert()
		--: returns(OfSvnDelete)
		return made({ "--trust-server-cert" }, {})
	end
	function command.trust_server_cert_failures(value)
		--: is(value, String)
		--: returns(OfSvnDelete)
		return made({ "--trust-server-cert-failures=" .. words.checked_text(value) }, {  })
	end
	function command.config_dir(value)
		--: is(value, String)
		--: returns(OfSvnDelete)
		return made({ "--config-dir", words.checked_text(value) }, {  })
	end
	function command.config_option(value)
		--: is(value, String)
		--: returns(OfSvnDelete)
		return made({ "--config-option", words.checked_text(value) }, {  })
	end
	M.delete = command
end

--: OfSvnDiff = { is = "svn diff", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfSvnDiff, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfSvnDiff)
		return { is = "svn diff", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfSvnDiff))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("svn", { "diff" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfSvnDiff)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfSvnDiff)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfSvnDiff)
		return made({ words.checked_text(value) }, {})
	end
	function command.revision(value)
		--: is(value, String)
		--: returns(OfSvnDiff)
		return made({ "--revision", words.checked_text(value) }, {  })
	end
	function command.change(value)
		--: is(value, String)
		--: returns(OfSvnDiff)
		return made({ "--change", words.checked_text(value) }, {  })
	end
	function command.old(value)
		--: is(value, String)
		--: returns(OfSvnDiff)
		return made({ "--old", words.checked_text(value) }, {  })
	end
	function command.new(value)
		--: is(value, String)
		--: returns(OfSvnDiff)
		return made({ "--new", words.checked_text(value) }, {  })
	end
	function command.non_recursive()
		--: returns(OfSvnDiff)
		return made({ "--non-recursive" }, {})
	end
	function command.depth(value)
		--: is(value, String)
		--: returns(OfSvnDiff)
		return made({ "--depth", words.checked_text(value) }, {  })
	end
	function command.diff_cmd(value)
		--: is(value, String)
		--: returns(OfSvnDiff)
		return made({ "--diff-cmd", words.checked_text(value) }, {  })
	end
	function command.internal_diff()
		--: returns(OfSvnDiff)
		return made({ "--internal-diff" }, {})
	end
	function command.extensions(value)
		--: is(value, String)
		--: returns(OfSvnDiff)
		return made({ "--extensions", words.checked_text(value) }, {  })
	end
	function command.unified()
		--: returns(OfSvnDiff)
		return made({ "--unified" }, {})
	end
	function command.ignore_space_change(value, value_2, value_3)
		--: is(value, String); is(value_2, String); is(value_3, String)
		--: returns(OfSvnDiff)
		return made({ "--ignore-space-change", words.checked_text(value), words.checked_text(value_2), words.checked_text(value_3) }, {  })
	end
	function command.ignore_all_space()
		--: returns(OfSvnDiff)
		return made({ "--ignore-all-space" }, {})
	end
	function command.ignore_eol_style()
		--: returns(OfSvnDiff)
		return made({ "--ignore-eol-style" }, {})
	end
	function command.context(value)
		--: is(value, String)
		--: returns(OfSvnDiff)
		return made({ "--context", words.checked_text(value) }, {  })
	end
	function command.show_c_function(value, value_2, value_3, value_4)
		--: is(value, String); is(value_2, String); is(value_3, String); is(value_4, String)
		--: returns(OfSvnDiff)
		return made({ "--show-c-function", words.checked_text(value), words.checked_text(value_2), words.checked_text(value_3), words.checked_text(value_4) }, {  })
	end
	function command.no_diff_added()
		--: returns(OfSvnDiff)
		return made({ "--no-diff-added" }, {})
	end
	function command.no_diff_deleted()
		--: returns(OfSvnDiff)
		return made({ "--no-diff-deleted" }, {})
	end
	function command.ignore_properties()
		--: returns(OfSvnDiff)
		return made({ "--ignore-properties" }, {})
	end
	function command.properties_only()
		--: returns(OfSvnDiff)
		return made({ "--properties-only" }, {})
	end
	function command.show_copies_as_adds()
		--: returns(OfSvnDiff)
		return made({ "--show-copies-as-adds" }, {})
	end
	function command.notice_ancestry()
		--: returns(OfSvnDiff)
		return made({ "--notice-ancestry" }, {})
	end
	function command.summarize()
		--: returns(OfSvnDiff)
		return made({ "--summarize" }, {})
	end
	function command.changelist(values)
		--: is(values, List(String))
		--: returns(OfSvnDiff)
		local list = { "--changelist" } for _, value in ipairs(values) do list[#list + 1] = words.checked_text(value) end return made(list, {})
	end
	function command.force()
		--: returns(OfSvnDiff)
		return made({ "--force" }, {})
	end
	function command.xml()
		--: returns(OfSvnDiff)
		return made({ "--xml" }, {})
	end
	function command.git()
		--: returns(OfSvnDiff)
		return made({ "--git" }, {})
	end
	function command.patch_compatible()
		--: returns(OfSvnDiff)
		return made({ "--patch-compatible" }, {})
	end
	function command.show_copies_as_adds_()
		--: returns(OfSvnDiff)
		return made({ "--show-copies-as-adds" }, {})
	end
	function command.ignore_properties_()
		--: returns(OfSvnDiff)
		return made({ "--ignore-properties" }, {})
	end
	function command.username(value)
		--: is(value, String)
		--: returns(OfSvnDiff)
		return made({ "--username", words.checked_text(value) }, {  })
	end
	function command.password(value)
		--: is(value, String)
		--: returns(OfSvnDiff)
		return made({ "--password", words.checked_text(value) }, {  })
	end
	function command.password_from_stdin()
		--: returns(OfSvnDiff)
		return made({ "--password-from-stdin" }, {})
	end
	function command.no_auth_cache()
		--: returns(OfSvnDiff)
		return made({ "--no-auth-cache" }, {})
	end
	function command.non_interactive()
		--: returns(OfSvnDiff)
		return made({ "--non-interactive" }, {})
	end
	function command.force_interactive()
		--: returns(OfSvnDiff)
		return made({ "--force-interactive" }, {})
	end
	function command.trust_server_cert()
		--: returns(OfSvnDiff)
		return made({ "--trust-server-cert" }, {})
	end
	function command.trust_server_cert_failures(value)
		--: is(value, String)
		--: returns(OfSvnDiff)
		return made({ "--trust-server-cert-failures=" .. words.checked_text(value) }, {  })
	end
	function command.config_dir(value)
		--: is(value, String)
		--: returns(OfSvnDiff)
		return made({ "--config-dir", words.checked_text(value) }, {  })
	end
	function command.config_option(value)
		--: is(value, String)
		--: returns(OfSvnDiff)
		return made({ "--config-option", words.checked_text(value) }, {  })
	end
	M.diff = command
end

--: OfSvnExport = { is = "svn export", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfSvnExport, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfSvnExport)
		return { is = "svn export", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfSvnExport))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("svn", { "export" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfSvnExport)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfSvnExport)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfSvnExport)
		return made({ words.checked_text(value) }, {})
	end
	function command.revision(value)
		--: is(value, String)
		--: returns(OfSvnExport)
		return made({ "--revision", words.checked_text(value) }, {  })
	end
	function command.quiet()
		--: returns(OfSvnExport)
		return made({ "--quiet" }, {})
	end
	function command.non_recursive()
		--: returns(OfSvnExport)
		return made({ "--non-recursive" }, {})
	end
	function command.depth(value)
		--: is(value, String)
		--: returns(OfSvnExport)
		return made({ "--depth", words.checked_text(value) }, {  })
	end
	function command.force()
		--: returns(OfSvnExport)
		return made({ "--force" }, {})
	end
	function command.native_eol(value)
		--: is(value, String)
		--: returns(OfSvnExport)
		return made({ "--native-eol", words.checked_text(value) }, {  })
	end
	function command.ignore_externals()
		--: returns(OfSvnExport)
		return made({ "--ignore-externals" }, {})
	end
	function command.ignore_keywords()
		--: returns(OfSvnExport)
		return made({ "--ignore-keywords" }, {})
	end
	function command.username(value)
		--: is(value, String)
		--: returns(OfSvnExport)
		return made({ "--username", words.checked_text(value) }, {  })
	end
	function command.password(value)
		--: is(value, String)
		--: returns(OfSvnExport)
		return made({ "--password", words.checked_text(value) }, {  })
	end
	function command.password_from_stdin()
		--: returns(OfSvnExport)
		return made({ "--password-from-stdin" }, {})
	end
	function command.no_auth_cache()
		--: returns(OfSvnExport)
		return made({ "--no-auth-cache" }, {})
	end
	function command.non_interactive()
		--: returns(OfSvnExport)
		return made({ "--non-interactive" }, {})
	end
	function command.force_interactive()
		--: returns(OfSvnExport)
		return made({ "--force-interactive" }, {})
	end
	function command.trust_server_cert()
		--: returns(OfSvnExport)
		return made({ "--trust-server-cert" }, {})
	end
	function command.trust_server_cert_failures(value)
		--: is(value, String)
		--: returns(OfSvnExport)
		return made({ "--trust-server-cert-failures=" .. words.checked_text(value) }, {  })
	end
	function command.config_dir(value)
		--: is(value, String)
		--: returns(OfSvnExport)
		return made({ "--config-dir", words.checked_text(value) }, {  })
	end
	function command.config_option(value)
		--: is(value, String)
		--: returns(OfSvnExport)
		return made({ "--config-option", words.checked_text(value) }, {  })
	end
	M.export = command
end

--: OfSvnHelp = { is = "svn help", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfSvnHelp, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfSvnHelp)
		return { is = "svn help", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfSvnHelp))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("svn", { "help" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfSvnHelp)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfSvnHelp)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfSvnHelp)
		return made({ words.checked_text(value) }, {})
	end
	function command.verbose()
		--: returns(OfSvnHelp)
		return made({ "--verbose" }, {})
	end
	function command.username(value)
		--: is(value, String)
		--: returns(OfSvnHelp)
		return made({ "--username", words.checked_text(value) }, {  })
	end
	function command.password(value)
		--: is(value, String)
		--: returns(OfSvnHelp)
		return made({ "--password", words.checked_text(value) }, {  })
	end
	function command.password_from_stdin()
		--: returns(OfSvnHelp)
		return made({ "--password-from-stdin" }, {})
	end
	function command.no_auth_cache()
		--: returns(OfSvnHelp)
		return made({ "--no-auth-cache" }, {})
	end
	function command.non_interactive()
		--: returns(OfSvnHelp)
		return made({ "--non-interactive" }, {})
	end
	function command.force_interactive()
		--: returns(OfSvnHelp)
		return made({ "--force-interactive" }, {})
	end
	function command.trust_server_cert()
		--: returns(OfSvnHelp)
		return made({ "--trust-server-cert" }, {})
	end
	function command.trust_server_cert_failures(value)
		--: is(value, String)
		--: returns(OfSvnHelp)
		return made({ "--trust-server-cert-failures=" .. words.checked_text(value) }, {  })
	end
	function command.config_dir(value)
		--: is(value, String)
		--: returns(OfSvnHelp)
		return made({ "--config-dir", words.checked_text(value) }, {  })
	end
	function command.config_option(value)
		--: is(value, String)
		--: returns(OfSvnHelp)
		return made({ "--config-option", words.checked_text(value) }, {  })
	end
	M.help = command
end

--: OfSvnImport = { is = "svn import", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfSvnImport, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfSvnImport)
		return { is = "svn import", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfSvnImport))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("svn", { "import" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfSvnImport)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfSvnImport)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfSvnImport)
		return made({ words.checked_text(value) }, {})
	end
	function command.quiet()
		--: returns(OfSvnImport)
		return made({ "--quiet" }, {})
	end
	function command.non_recursive()
		--: returns(OfSvnImport)
		return made({ "--non-recursive" }, {})
	end
	function command.depth(value)
		--: is(value, String)
		--: returns(OfSvnImport)
		return made({ "--depth", words.checked_text(value) }, {  })
	end
	function command.auto_props()
		--: returns(OfSvnImport)
		return made({ "--auto-props" }, {})
	end
	function command.force()
		--: returns(OfSvnImport)
		return made({ "--force" }, {})
	end
	function command.no_auto_props()
		--: returns(OfSvnImport)
		return made({ "--no-auto-props" }, {})
	end
	function command.message(value)
		--: is(value, String)
		--: returns(OfSvnImport)
		return made({ "--message", words.checked_text(value) }, {  })
	end
	function command.file(value)
		--: is(value, String)
		--: returns(OfSvnImport)
		return made({ "--file", words.checked_text(value) }, {  })
	end
	function command.force_log()
		--: returns(OfSvnImport)
		return made({ "--force-log" }, {})
	end
	function command.editor_cmd(value)
		--: is(value, String)
		--: returns(OfSvnImport)
		return made({ "--editor-cmd", words.checked_text(value) }, {  })
	end
	function command.encoding(value)
		--: is(value, String)
		--: returns(OfSvnImport)
		return made({ "--encoding", words.checked_text(value) }, {  })
	end
	function command.with_revprop(value)
		--: is(value, String)
		--: returns(OfSvnImport)
		return made({ "--with-revprop", words.checked_text(value) }, {  })
	end
	function command.no_ignore()
		--: returns(OfSvnImport)
		return made({ "--no-ignore" }, {})
	end
	function command.username(value)
		--: is(value, String)
		--: returns(OfSvnImport)
		return made({ "--username", words.checked_text(value) }, {  })
	end
	function command.password(value)
		--: is(value, String)
		--: returns(OfSvnImport)
		return made({ "--password", words.checked_text(value) }, {  })
	end
	function command.password_from_stdin()
		--: returns(OfSvnImport)
		return made({ "--password-from-stdin" }, {})
	end
	function command.no_auth_cache()
		--: returns(OfSvnImport)
		return made({ "--no-auth-cache" }, {})
	end
	function command.non_interactive()
		--: returns(OfSvnImport)
		return made({ "--non-interactive" }, {})
	end
	function command.force_interactive()
		--: returns(OfSvnImport)
		return made({ "--force-interactive" }, {})
	end
	function command.trust_server_cert()
		--: returns(OfSvnImport)
		return made({ "--trust-server-cert" }, {})
	end
	function command.trust_server_cert_failures(value)
		--: is(value, String)
		--: returns(OfSvnImport)
		return made({ "--trust-server-cert-failures=" .. words.checked_text(value) }, {  })
	end
	function command.config_dir(value)
		--: is(value, String)
		--: returns(OfSvnImport)
		return made({ "--config-dir", words.checked_text(value) }, {  })
	end
	function command.config_option(value)
		--: is(value, String)
		--: returns(OfSvnImport)
		return made({ "--config-option", words.checked_text(value) }, {  })
	end
	M.import = command
end

--: OfSvnInfo = { is = "svn info", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfSvnInfo, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfSvnInfo)
		return { is = "svn info", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfSvnInfo))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("svn", { "info" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfSvnInfo)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfSvnInfo)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfSvnInfo)
		return made({ words.checked_text(value) }, {})
	end
	function command.revision(value)
		--: is(value, String)
		--: returns(OfSvnInfo)
		return made({ "--revision", words.checked_text(value) }, {  })
	end
	function command.recursive()
		--: returns(OfSvnInfo)
		return made({ "--recursive" }, {})
	end
	function command.human_readable()
		--: returns(OfSvnInfo)
		return made({ "--human-readable" }, {})
	end
	function command.depth(value)
		--: is(value, String)
		--: returns(OfSvnInfo)
		return made({ "--depth", words.checked_text(value) }, {  })
	end
	function command.targets(value)
		--: is(value, String)
		--: returns(OfSvnInfo)
		return made({ "--targets", words.checked_text(value) }, {  })
	end
	function command.incremental()
		--: returns(OfSvnInfo)
		return made({ "--incremental" }, {})
	end
	function command.xml()
		--: returns(OfSvnInfo)
		return made({ "--xml" }, {})
	end
	function command.changelist(values)
		--: is(values, List(String))
		--: returns(OfSvnInfo)
		local list = { "--changelist" } for _, value in ipairs(values) do list[#list + 1] = words.checked_text(value) end return made(list, {})
	end
	function command.include_externals()
		--: returns(OfSvnInfo)
		return made({ "--include-externals" }, {})
	end
	function command.show_item(value)
		--: is(value, String)
		--: returns(OfSvnInfo)
		return made({ "--show-item", words.checked_text(value) }, {  })
	end
	function command.no_newline()
		--: returns(OfSvnInfo)
		return made({ "--no-newline" }, {})
	end
	function command.x_viewspec(value)
		--: is(value, String)
		--: returns(OfSvnInfo)
		return made({ "--x-viewspec", words.checked_text(value) }, {  })
	end
	function command.username(value)
		--: is(value, String)
		--: returns(OfSvnInfo)
		return made({ "--username", words.checked_text(value) }, {  })
	end
	function command.password(value)
		--: is(value, String)
		--: returns(OfSvnInfo)
		return made({ "--password", words.checked_text(value) }, {  })
	end
	function command.password_from_stdin()
		--: returns(OfSvnInfo)
		return made({ "--password-from-stdin" }, {})
	end
	function command.no_auth_cache()
		--: returns(OfSvnInfo)
		return made({ "--no-auth-cache" }, {})
	end
	function command.non_interactive()
		--: returns(OfSvnInfo)
		return made({ "--non-interactive" }, {})
	end
	function command.force_interactive()
		--: returns(OfSvnInfo)
		return made({ "--force-interactive" }, {})
	end
	function command.trust_server_cert()
		--: returns(OfSvnInfo)
		return made({ "--trust-server-cert" }, {})
	end
	function command.trust_server_cert_failures(value)
		--: is(value, String)
		--: returns(OfSvnInfo)
		return made({ "--trust-server-cert-failures=" .. words.checked_text(value) }, {  })
	end
	function command.config_dir(value)
		--: is(value, String)
		--: returns(OfSvnInfo)
		return made({ "--config-dir", words.checked_text(value) }, {  })
	end
	function command.config_option(value)
		--: is(value, String)
		--: returns(OfSvnInfo)
		return made({ "--config-option", words.checked_text(value) }, {  })
	end
	M.info = command
end

--: OfSvnList = { is = "svn list", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfSvnList, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfSvnList)
		return { is = "svn list", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfSvnList))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("svn", { "list" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfSvnList)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfSvnList)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfSvnList)
		return made({ words.checked_text(value) }, {})
	end
	function command.revision(value)
		--: is(value, String)
		--: returns(OfSvnList)
		return made({ "--revision", words.checked_text(value) }, {  })
	end
	function command.verbose()
		--: returns(OfSvnList)
		return made({ "--verbose" }, {})
	end
	function command.recursive()
		--: returns(OfSvnList)
		return made({ "--recursive" }, {})
	end
	function command.human_readable()
		--: returns(OfSvnList)
		return made({ "--human-readable" }, {})
	end
	function command.depth(value)
		--: is(value, String)
		--: returns(OfSvnList)
		return made({ "--depth", words.checked_text(value) }, {  })
	end
	function command.incremental()
		--: returns(OfSvnList)
		return made({ "--incremental" }, {})
	end
	function command.xml()
		--: returns(OfSvnList)
		return made({ "--xml" }, {})
	end
	function command.include_externals()
		--: returns(OfSvnList)
		return made({ "--include-externals" }, {})
	end
	function command.search(value)
		--: is(value, String)
		--: returns(OfSvnList)
		return made({ "--search", words.checked_text(value) }, {  })
	end
	function command.username(value)
		--: is(value, String)
		--: returns(OfSvnList)
		return made({ "--username", words.checked_text(value) }, {  })
	end
	function command.password(value)
		--: is(value, String)
		--: returns(OfSvnList)
		return made({ "--password", words.checked_text(value) }, {  })
	end
	function command.password_from_stdin()
		--: returns(OfSvnList)
		return made({ "--password-from-stdin" }, {})
	end
	function command.no_auth_cache()
		--: returns(OfSvnList)
		return made({ "--no-auth-cache" }, {})
	end
	function command.non_interactive()
		--: returns(OfSvnList)
		return made({ "--non-interactive" }, {})
	end
	function command.force_interactive()
		--: returns(OfSvnList)
		return made({ "--force-interactive" }, {})
	end
	function command.trust_server_cert()
		--: returns(OfSvnList)
		return made({ "--trust-server-cert" }, {})
	end
	function command.trust_server_cert_failures(value)
		--: is(value, String)
		--: returns(OfSvnList)
		return made({ "--trust-server-cert-failures=" .. words.checked_text(value) }, {  })
	end
	function command.config_dir(value)
		--: is(value, String)
		--: returns(OfSvnList)
		return made({ "--config-dir", words.checked_text(value) }, {  })
	end
	function command.config_option(value)
		--: is(value, String)
		--: returns(OfSvnList)
		return made({ "--config-option", words.checked_text(value) }, {  })
	end
	M.list = command
end

--: OfSvnLock = { is = "svn lock", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfSvnLock, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfSvnLock)
		return { is = "svn lock", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfSvnLock))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("svn", { "lock" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfSvnLock)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfSvnLock)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfSvnLock)
		return made({ words.checked_text(value) }, {})
	end
	function command.targets(value)
		--: is(value, String)
		--: returns(OfSvnLock)
		return made({ "--targets", words.checked_text(value) }, {  })
	end
	function command.message(value)
		--: is(value, String)
		--: returns(OfSvnLock)
		return made({ "--message", words.checked_text(value) }, {  })
	end
	function command.file(value)
		--: is(value, String)
		--: returns(OfSvnLock)
		return made({ "--file", words.checked_text(value) }, {  })
	end
	function command.force_log()
		--: returns(OfSvnLock)
		return made({ "--force-log" }, {})
	end
	function command.encoding(value)
		--: is(value, String)
		--: returns(OfSvnLock)
		return made({ "--encoding", words.checked_text(value) }, {  })
	end
	function command.force()
		--: returns(OfSvnLock)
		return made({ "--force" }, {})
	end
	function command.quiet()
		--: returns(OfSvnLock)
		return made({ "--quiet" }, {})
	end
	function command.username(value)
		--: is(value, String)
		--: returns(OfSvnLock)
		return made({ "--username", words.checked_text(value) }, {  })
	end
	function command.password(value)
		--: is(value, String)
		--: returns(OfSvnLock)
		return made({ "--password", words.checked_text(value) }, {  })
	end
	function command.password_from_stdin()
		--: returns(OfSvnLock)
		return made({ "--password-from-stdin" }, {})
	end
	function command.no_auth_cache()
		--: returns(OfSvnLock)
		return made({ "--no-auth-cache" }, {})
	end
	function command.non_interactive()
		--: returns(OfSvnLock)
		return made({ "--non-interactive" }, {})
	end
	function command.force_interactive()
		--: returns(OfSvnLock)
		return made({ "--force-interactive" }, {})
	end
	function command.trust_server_cert()
		--: returns(OfSvnLock)
		return made({ "--trust-server-cert" }, {})
	end
	function command.trust_server_cert_failures(value)
		--: is(value, String)
		--: returns(OfSvnLock)
		return made({ "--trust-server-cert-failures=" .. words.checked_text(value) }, {  })
	end
	function command.config_dir(value)
		--: is(value, String)
		--: returns(OfSvnLock)
		return made({ "--config-dir", words.checked_text(value) }, {  })
	end
	function command.config_option(value)
		--: is(value, String)
		--: returns(OfSvnLock)
		return made({ "--config-option", words.checked_text(value) }, {  })
	end
	M.lock = command
end

--: OfSvnLog = { is = "svn log", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfSvnLog, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfSvnLog)
		return { is = "svn log", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfSvnLog))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("svn", { "log" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfSvnLog)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfSvnLog)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfSvnLog)
		return made({ words.checked_text(value) }, {})
	end
	function command.revision(value)
		--: is(value, String)
		--: returns(OfSvnLog)
		return made({ "--revision", words.checked_text(value) }, {  })
	end
	function command.change(value)
		--: is(value, String)
		--: returns(OfSvnLog)
		return made({ "--change", words.checked_text(value) }, {  })
	end
	function command.quiet()
		--: returns(OfSvnLog)
		return made({ "--quiet" }, {})
	end
	function command.verbose()
		--: returns(OfSvnLog)
		return made({ "--verbose" }, {})
	end
	function command.use_merge_history()
		--: returns(OfSvnLog)
		return made({ "--use-merge-history" }, {})
	end
	function command.targets(value)
		--: is(value, String)
		--: returns(OfSvnLog)
		return made({ "--targets", words.checked_text(value) }, {  })
	end
	function command.stop_on_copy()
		--: returns(OfSvnLog)
		return made({ "--stop-on-copy" }, {})
	end
	function command.incremental()
		--: returns(OfSvnLog)
		return made({ "--incremental" }, {})
	end
	function command.xml()
		--: returns(OfSvnLog)
		return made({ "--xml" }, {})
	end
	function command.limit(value)
		--: is(value, String)
		--: returns(OfSvnLog)
		return made({ "--limit", words.checked_text(value) }, {  })
	end
	function command.with_all_revprops()
		--: returns(OfSvnLog)
		return made({ "--with-all-revprops" }, {})
	end
	function command.with_no_revprops()
		--: returns(OfSvnLog)
		return made({ "--with-no-revprops" }, {})
	end
	function command.with_revprop(value)
		--: is(value, String)
		--: returns(OfSvnLog)
		return made({ "--with-revprop", words.checked_text(value) }, {  })
	end
	function command.depth(value)
		--: is(value, String)
		--: returns(OfSvnLog)
		return made({ "--depth", words.checked_text(value) }, {  })
	end
	function command.diff()
		--: returns(OfSvnLog)
		return made({ "--diff" }, {})
	end
	function command.diff_cmd(value)
		--: is(value, String)
		--: returns(OfSvnLog)
		return made({ "--diff-cmd", words.checked_text(value) }, {  })
	end
	function command.internal_diff()
		--: returns(OfSvnLog)
		return made({ "--internal-diff" }, {})
	end
	function command.extensions(value)
		--: is(value, String)
		--: returns(OfSvnLog)
		return made({ "--extensions", words.checked_text(value) }, {  })
	end
	function command.unified()
		--: returns(OfSvnLog)
		return made({ "--unified" }, {})
	end
	function command.ignore_space_change(value, value_2, value_3)
		--: is(value, String); is(value_2, String); is(value_3, String)
		--: returns(OfSvnLog)
		return made({ "--ignore-space-change", words.checked_text(value), words.checked_text(value_2), words.checked_text(value_3) }, {  })
	end
	function command.ignore_all_space()
		--: returns(OfSvnLog)
		return made({ "--ignore-all-space" }, {})
	end
	function command.ignore_eol_style()
		--: returns(OfSvnLog)
		return made({ "--ignore-eol-style" }, {})
	end
	function command.context(value)
		--: is(value, String)
		--: returns(OfSvnLog)
		return made({ "--context", words.checked_text(value) }, {  })
	end
	function command.show_c_function(value, value_2, value_3, value_4)
		--: is(value, String); is(value_2, String); is(value_3, String); is(value_4, String)
		--: returns(OfSvnLog)
		return made({ "--show-c-function", words.checked_text(value), words.checked_text(value_2), words.checked_text(value_3), words.checked_text(value_4) }, {  })
	end
	function command.search(value)
		--: is(value, String)
		--: returns(OfSvnLog)
		return made({ "--search", words.checked_text(value) }, {  })
	end
	function command.search_and(value)
		--: is(value, String)
		--: returns(OfSvnLog)
		return made({ "--search-and", words.checked_text(value) }, {  })
	end
	function command.username(value)
		--: is(value, String)
		--: returns(OfSvnLog)
		return made({ "--username", words.checked_text(value) }, {  })
	end
	function command.password(value)
		--: is(value, String)
		--: returns(OfSvnLog)
		return made({ "--password", words.checked_text(value) }, {  })
	end
	function command.password_from_stdin()
		--: returns(OfSvnLog)
		return made({ "--password-from-stdin" }, {})
	end
	function command.no_auth_cache()
		--: returns(OfSvnLog)
		return made({ "--no-auth-cache" }, {})
	end
	function command.non_interactive()
		--: returns(OfSvnLog)
		return made({ "--non-interactive" }, {})
	end
	function command.force_interactive()
		--: returns(OfSvnLog)
		return made({ "--force-interactive" }, {})
	end
	function command.trust_server_cert()
		--: returns(OfSvnLog)
		return made({ "--trust-server-cert" }, {})
	end
	function command.trust_server_cert_failures(value)
		--: is(value, String)
		--: returns(OfSvnLog)
		return made({ "--trust-server-cert-failures=" .. words.checked_text(value) }, {  })
	end
	function command.config_dir(value)
		--: is(value, String)
		--: returns(OfSvnLog)
		return made({ "--config-dir", words.checked_text(value) }, {  })
	end
	function command.config_option(value)
		--: is(value, String)
		--: returns(OfSvnLog)
		return made({ "--config-option", words.checked_text(value) }, {  })
	end
	M.log = command
end

--: OfSvnMerge = { is = "svn merge", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfSvnMerge, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfSvnMerge)
		return { is = "svn merge", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfSvnMerge))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("svn", { "merge" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfSvnMerge)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfSvnMerge)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfSvnMerge)
		return made({ words.checked_text(value) }, {})
	end
	function command.revision(value)
		--: is(value, String)
		--: returns(OfSvnMerge)
		return made({ "--revision", words.checked_text(value) }, {  })
	end
	function command.change(value)
		--: is(value, String)
		--: returns(OfSvnMerge)
		return made({ "--change", words.checked_text(value) }, {  })
	end
	function command.non_recursive()
		--: returns(OfSvnMerge)
		return made({ "--non-recursive" }, {})
	end
	function command.depth(value)
		--: is(value, String)
		--: returns(OfSvnMerge)
		return made({ "--depth", words.checked_text(value) }, {  })
	end
	function command.quiet()
		--: returns(OfSvnMerge)
		return made({ "--quiet" }, {})
	end
	function command.force()
		--: returns(OfSvnMerge)
		return made({ "--force" }, {})
	end
	function command.dry_run()
		--: returns(OfSvnMerge)
		return made({ "--dry-run" }, {})
	end
	function command.diff3_cmd(value)
		--: is(value, String)
		--: returns(OfSvnMerge)
		return made({ "--diff3-cmd", words.checked_text(value) }, {  })
	end
	function command.record_only()
		--: returns(OfSvnMerge)
		return made({ "--record-only" }, {})
	end
	function command.extensions(value)
		--: is(value, String)
		--: returns(OfSvnMerge)
		return made({ "--extensions", words.checked_text(value) }, {  })
	end
	function command.unified()
		--: returns(OfSvnMerge)
		return made({ "--unified" }, {})
	end
	function command.ignore_space_change(value, value_2, value_3)
		--: is(value, String); is(value_2, String); is(value_3, String)
		--: returns(OfSvnMerge)
		return made({ "--ignore-space-change", words.checked_text(value), words.checked_text(value_2), words.checked_text(value_3) }, {  })
	end
	function command.ignore_all_space()
		--: returns(OfSvnMerge)
		return made({ "--ignore-all-space" }, {})
	end
	function command.ignore_eol_style()
		--: returns(OfSvnMerge)
		return made({ "--ignore-eol-style" }, {})
	end
	function command.context(value)
		--: is(value, String)
		--: returns(OfSvnMerge)
		return made({ "--context", words.checked_text(value) }, {  })
	end
	function command.show_c_function(value, value_2, value_3, value_4)
		--: is(value, String); is(value_2, String); is(value_3, String); is(value_4, String)
		--: returns(OfSvnMerge)
		return made({ "--show-c-function", words.checked_text(value), words.checked_text(value_2), words.checked_text(value_3), words.checked_text(value_4) }, {  })
	end
	function command.ignore_ancestry()
		--: returns(OfSvnMerge)
		return made({ "--ignore-ancestry" }, {})
	end
	function command.accept(value)
		--: is(value, String)
		--: returns(OfSvnMerge)
		return made({ "--accept", words.checked_text(value) }, {  })
	end
	function command.reintegrate()
		--: returns(OfSvnMerge)
		return made({ "--reintegrate" }, {})
	end
	function command.allow_mixed_revisions()
		--: returns(OfSvnMerge)
		return made({ "--allow-mixed-revisions" }, {})
	end
	function command.verbose()
		--: returns(OfSvnMerge)
		return made({ "--verbose" }, {})
	end
	function command.username(value)
		--: is(value, String)
		--: returns(OfSvnMerge)
		return made({ "--username", words.checked_text(value) }, {  })
	end
	function command.password(value)
		--: is(value, String)
		--: returns(OfSvnMerge)
		return made({ "--password", words.checked_text(value) }, {  })
	end
	function command.password_from_stdin()
		--: returns(OfSvnMerge)
		return made({ "--password-from-stdin" }, {})
	end
	function command.no_auth_cache()
		--: returns(OfSvnMerge)
		return made({ "--no-auth-cache" }, {})
	end
	function command.non_interactive()
		--: returns(OfSvnMerge)
		return made({ "--non-interactive" }, {})
	end
	function command.force_interactive()
		--: returns(OfSvnMerge)
		return made({ "--force-interactive" }, {})
	end
	function command.trust_server_cert()
		--: returns(OfSvnMerge)
		return made({ "--trust-server-cert" }, {})
	end
	function command.trust_server_cert_failures(value)
		--: is(value, String)
		--: returns(OfSvnMerge)
		return made({ "--trust-server-cert-failures=" .. words.checked_text(value) }, {  })
	end
	function command.config_dir(value)
		--: is(value, String)
		--: returns(OfSvnMerge)
		return made({ "--config-dir", words.checked_text(value) }, {  })
	end
	function command.config_option(value)
		--: is(value, String)
		--: returns(OfSvnMerge)
		return made({ "--config-option", words.checked_text(value) }, {  })
	end
	M.merge = command
end

--: OfSvnMergeinfo = { is = "svn mergeinfo", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfSvnMergeinfo, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfSvnMergeinfo)
		return { is = "svn mergeinfo", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfSvnMergeinfo))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("svn", { "mergeinfo" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfSvnMergeinfo)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfSvnMergeinfo)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfSvnMergeinfo)
		return made({ words.checked_text(value) }, {})
	end
	function command.revision(value)
		--: is(value, String)
		--: returns(OfSvnMergeinfo)
		return made({ "--revision", words.checked_text(value) }, {  })
	end
	function command.recursive()
		--: returns(OfSvnMergeinfo)
		return made({ "--recursive" }, {})
	end
	function command.quiet()
		--: returns(OfSvnMergeinfo)
		return made({ "--quiet" }, {})
	end
	function command.verbose()
		--: returns(OfSvnMergeinfo)
		return made({ "--verbose" }, {})
	end
	function command.depth(value)
		--: is(value, String)
		--: returns(OfSvnMergeinfo)
		return made({ "--depth", words.checked_text(value) }, {  })
	end
	function command.show_revs(value)
		--: is(value, String)
		--: returns(OfSvnMergeinfo)
		return made({ "--show-revs", words.checked_text(value) }, {  })
	end
	function command.log()
		--: returns(OfSvnMergeinfo)
		return made({ "--log" }, {})
	end
	function command.incremental()
		--: returns(OfSvnMergeinfo)
		return made({ "--incremental" }, {})
	end
	function command.username(value)
		--: is(value, String)
		--: returns(OfSvnMergeinfo)
		return made({ "--username", words.checked_text(value) }, {  })
	end
	function command.password(value)
		--: is(value, String)
		--: returns(OfSvnMergeinfo)
		return made({ "--password", words.checked_text(value) }, {  })
	end
	function command.password_from_stdin()
		--: returns(OfSvnMergeinfo)
		return made({ "--password-from-stdin" }, {})
	end
	function command.no_auth_cache()
		--: returns(OfSvnMergeinfo)
		return made({ "--no-auth-cache" }, {})
	end
	function command.non_interactive()
		--: returns(OfSvnMergeinfo)
		return made({ "--non-interactive" }, {})
	end
	function command.force_interactive()
		--: returns(OfSvnMergeinfo)
		return made({ "--force-interactive" }, {})
	end
	function command.trust_server_cert()
		--: returns(OfSvnMergeinfo)
		return made({ "--trust-server-cert" }, {})
	end
	function command.trust_server_cert_failures(value)
		--: is(value, String)
		--: returns(OfSvnMergeinfo)
		return made({ "--trust-server-cert-failures=" .. words.checked_text(value) }, {  })
	end
	function command.config_dir(value)
		--: is(value, String)
		--: returns(OfSvnMergeinfo)
		return made({ "--config-dir", words.checked_text(value) }, {  })
	end
	function command.config_option(value)
		--: is(value, String)
		--: returns(OfSvnMergeinfo)
		return made({ "--config-option", words.checked_text(value) }, {  })
	end
	M.mergeinfo = command
end

--: OfSvnMkdir = { is = "svn mkdir", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfSvnMkdir, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfSvnMkdir)
		return { is = "svn mkdir", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfSvnMkdir))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("svn", { "mkdir" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfSvnMkdir)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfSvnMkdir)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfSvnMkdir)
		return made({ words.checked_text(value) }, {})
	end
	function command.quiet()
		--: returns(OfSvnMkdir)
		return made({ "--quiet" }, {})
	end
	function command.parents()
		--: returns(OfSvnMkdir)
		return made({ "--parents" }, {})
	end
	function command.message(value)
		--: is(value, String)
		--: returns(OfSvnMkdir)
		return made({ "--message", words.checked_text(value) }, {  })
	end
	function command.file(value)
		--: is(value, String)
		--: returns(OfSvnMkdir)
		return made({ "--file", words.checked_text(value) }, {  })
	end
	function command.force_log()
		--: returns(OfSvnMkdir)
		return made({ "--force-log" }, {})
	end
	function command.editor_cmd(value)
		--: is(value, String)
		--: returns(OfSvnMkdir)
		return made({ "--editor-cmd", words.checked_text(value) }, {  })
	end
	function command.encoding(value)
		--: is(value, String)
		--: returns(OfSvnMkdir)
		return made({ "--encoding", words.checked_text(value) }, {  })
	end
	function command.with_revprop(value)
		--: is(value, String)
		--: returns(OfSvnMkdir)
		return made({ "--with-revprop", words.checked_text(value) }, {  })
	end
	function command.username(value)
		--: is(value, String)
		--: returns(OfSvnMkdir)
		return made({ "--username", words.checked_text(value) }, {  })
	end
	function command.password(value)
		--: is(value, String)
		--: returns(OfSvnMkdir)
		return made({ "--password", words.checked_text(value) }, {  })
	end
	function command.password_from_stdin()
		--: returns(OfSvnMkdir)
		return made({ "--password-from-stdin" }, {})
	end
	function command.no_auth_cache()
		--: returns(OfSvnMkdir)
		return made({ "--no-auth-cache" }, {})
	end
	function command.non_interactive()
		--: returns(OfSvnMkdir)
		return made({ "--non-interactive" }, {})
	end
	function command.force_interactive()
		--: returns(OfSvnMkdir)
		return made({ "--force-interactive" }, {})
	end
	function command.trust_server_cert()
		--: returns(OfSvnMkdir)
		return made({ "--trust-server-cert" }, {})
	end
	function command.trust_server_cert_failures(value)
		--: is(value, String)
		--: returns(OfSvnMkdir)
		return made({ "--trust-server-cert-failures=" .. words.checked_text(value) }, {  })
	end
	function command.config_dir(value)
		--: is(value, String)
		--: returns(OfSvnMkdir)
		return made({ "--config-dir", words.checked_text(value) }, {  })
	end
	function command.config_option(value)
		--: is(value, String)
		--: returns(OfSvnMkdir)
		return made({ "--config-option", words.checked_text(value) }, {  })
	end
	M.mkdir = command
end

--: OfSvnMove = { is = "svn move", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfSvnMove, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfSvnMove)
		return { is = "svn move", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfSvnMove))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("svn", { "move" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfSvnMove)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfSvnMove)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfSvnMove)
		return made({ words.checked_text(value) }, {})
	end
	function command.quiet()
		--: returns(OfSvnMove)
		return made({ "--quiet" }, {})
	end
	function command.force()
		--: returns(OfSvnMove)
		return made({ "--force" }, {})
	end
	function command.parents()
		--: returns(OfSvnMove)
		return made({ "--parents" }, {})
	end
	function command.allow_mixed_revisions()
		--: returns(OfSvnMove)
		return made({ "--allow-mixed-revisions" }, {})
	end
	function command.message(value)
		--: is(value, String)
		--: returns(OfSvnMove)
		return made({ "--message", words.checked_text(value) }, {  })
	end
	function command.file(value)
		--: is(value, String)
		--: returns(OfSvnMove)
		return made({ "--file", words.checked_text(value) }, {  })
	end
	function command.force_log()
		--: returns(OfSvnMove)
		return made({ "--force-log" }, {})
	end
	function command.editor_cmd(value)
		--: is(value, String)
		--: returns(OfSvnMove)
		return made({ "--editor-cmd", words.checked_text(value) }, {  })
	end
	function command.encoding(value)
		--: is(value, String)
		--: returns(OfSvnMove)
		return made({ "--encoding", words.checked_text(value) }, {  })
	end
	function command.with_revprop(value)
		--: is(value, String)
		--: returns(OfSvnMove)
		return made({ "--with-revprop", words.checked_text(value) }, {  })
	end
	function command.revision(value)
		--: is(value, String)
		--: returns(OfSvnMove)
		return made({ "--revision", words.checked_text(value) }, {  })
	end
	function command.username(value)
		--: is(value, String)
		--: returns(OfSvnMove)
		return made({ "--username", words.checked_text(value) }, {  })
	end
	function command.password(value)
		--: is(value, String)
		--: returns(OfSvnMove)
		return made({ "--password", words.checked_text(value) }, {  })
	end
	function command.password_from_stdin()
		--: returns(OfSvnMove)
		return made({ "--password-from-stdin" }, {})
	end
	function command.no_auth_cache()
		--: returns(OfSvnMove)
		return made({ "--no-auth-cache" }, {})
	end
	function command.non_interactive()
		--: returns(OfSvnMove)
		return made({ "--non-interactive" }, {})
	end
	function command.force_interactive()
		--: returns(OfSvnMove)
		return made({ "--force-interactive" }, {})
	end
	function command.trust_server_cert()
		--: returns(OfSvnMove)
		return made({ "--trust-server-cert" }, {})
	end
	function command.trust_server_cert_failures(value)
		--: is(value, String)
		--: returns(OfSvnMove)
		return made({ "--trust-server-cert-failures=" .. words.checked_text(value) }, {  })
	end
	function command.config_dir(value)
		--: is(value, String)
		--: returns(OfSvnMove)
		return made({ "--config-dir", words.checked_text(value) }, {  })
	end
	function command.config_option(value)
		--: is(value, String)
		--: returns(OfSvnMove)
		return made({ "--config-option", words.checked_text(value) }, {  })
	end
	M.move = command
end

--: OfSvnPatch = { is = "svn patch", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfSvnPatch, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfSvnPatch)
		return { is = "svn patch", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfSvnPatch))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("svn", { "patch" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfSvnPatch)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfSvnPatch)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfSvnPatch)
		return made({ words.checked_text(value) }, {})
	end
	function command.quiet()
		--: returns(OfSvnPatch)
		return made({ "--quiet" }, {})
	end
	function command.dry_run()
		--: returns(OfSvnPatch)
		return made({ "--dry-run" }, {})
	end
	function command.strip(value)
		--: is(value, String)
		--: returns(OfSvnPatch)
		return made({ "--strip", words.checked_text(value) }, {  })
	end
	function command.reverse_diff()
		--: returns(OfSvnPatch)
		return made({ "--reverse-diff" }, {})
	end
	function command.ignore_whitespace()
		--: returns(OfSvnPatch)
		return made({ "--ignore-whitespace" }, {})
	end
	function command.username(value)
		--: is(value, String)
		--: returns(OfSvnPatch)
		return made({ "--username", words.checked_text(value) }, {  })
	end
	function command.password(value)
		--: is(value, String)
		--: returns(OfSvnPatch)
		return made({ "--password", words.checked_text(value) }, {  })
	end
	function command.password_from_stdin()
		--: returns(OfSvnPatch)
		return made({ "--password-from-stdin" }, {})
	end
	function command.no_auth_cache()
		--: returns(OfSvnPatch)
		return made({ "--no-auth-cache" }, {})
	end
	function command.non_interactive()
		--: returns(OfSvnPatch)
		return made({ "--non-interactive" }, {})
	end
	function command.force_interactive()
		--: returns(OfSvnPatch)
		return made({ "--force-interactive" }, {})
	end
	function command.trust_server_cert()
		--: returns(OfSvnPatch)
		return made({ "--trust-server-cert" }, {})
	end
	function command.trust_server_cert_failures(value)
		--: is(value, String)
		--: returns(OfSvnPatch)
		return made({ "--trust-server-cert-failures=" .. words.checked_text(value) }, {  })
	end
	function command.config_dir(value)
		--: is(value, String)
		--: returns(OfSvnPatch)
		return made({ "--config-dir", words.checked_text(value) }, {  })
	end
	function command.config_option(value)
		--: is(value, String)
		--: returns(OfSvnPatch)
		return made({ "--config-option", words.checked_text(value) }, {  })
	end
	M.patch = command
end

--: OfSvnPropdel = { is = "svn propdel", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfSvnPropdel, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfSvnPropdel)
		return { is = "svn propdel", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfSvnPropdel))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("svn", { "propdel" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfSvnPropdel)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfSvnPropdel)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfSvnPropdel)
		return made({ words.checked_text(value) }, {})
	end
	function command.quiet()
		--: returns(OfSvnPropdel)
		return made({ "--quiet" }, {})
	end
	function command.recursive()
		--: returns(OfSvnPropdel)
		return made({ "--recursive" }, {})
	end
	function command.depth(value)
		--: is(value, String)
		--: returns(OfSvnPropdel)
		return made({ "--depth", words.checked_text(value) }, {  })
	end
	function command.revision(value)
		--: is(value, String)
		--: returns(OfSvnPropdel)
		return made({ "--revision", words.checked_text(value) }, {  })
	end
	function command.revprop()
		--: returns(OfSvnPropdel)
		return made({ "--revprop" }, {})
	end
	function command.changelist(values)
		--: is(values, List(String))
		--: returns(OfSvnPropdel)
		local list = { "--changelist" } for _, value in ipairs(values) do list[#list + 1] = words.checked_text(value) end return made(list, {})
	end
	function command.username(value)
		--: is(value, String)
		--: returns(OfSvnPropdel)
		return made({ "--username", words.checked_text(value) }, {  })
	end
	function command.password(value)
		--: is(value, String)
		--: returns(OfSvnPropdel)
		return made({ "--password", words.checked_text(value) }, {  })
	end
	function command.password_from_stdin()
		--: returns(OfSvnPropdel)
		return made({ "--password-from-stdin" }, {})
	end
	function command.no_auth_cache()
		--: returns(OfSvnPropdel)
		return made({ "--no-auth-cache" }, {})
	end
	function command.non_interactive()
		--: returns(OfSvnPropdel)
		return made({ "--non-interactive" }, {})
	end
	function command.force_interactive()
		--: returns(OfSvnPropdel)
		return made({ "--force-interactive" }, {})
	end
	function command.trust_server_cert()
		--: returns(OfSvnPropdel)
		return made({ "--trust-server-cert" }, {})
	end
	function command.trust_server_cert_failures(value)
		--: is(value, String)
		--: returns(OfSvnPropdel)
		return made({ "--trust-server-cert-failures=" .. words.checked_text(value) }, {  })
	end
	function command.config_dir(value)
		--: is(value, String)
		--: returns(OfSvnPropdel)
		return made({ "--config-dir", words.checked_text(value) }, {  })
	end
	function command.config_option(value)
		--: is(value, String)
		--: returns(OfSvnPropdel)
		return made({ "--config-option", words.checked_text(value) }, {  })
	end
	M.propdel = command
end

--: OfSvnPropedit = { is = "svn propedit", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfSvnPropedit, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfSvnPropedit)
		return { is = "svn propedit", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfSvnPropedit))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("svn", { "propedit" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfSvnPropedit)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfSvnPropedit)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfSvnPropedit)
		return made({ words.checked_text(value) }, {})
	end
	function command.revision(value)
		--: is(value, String)
		--: returns(OfSvnPropedit)
		return made({ "--revision", words.checked_text(value) }, {  })
	end
	function command.revprop()
		--: returns(OfSvnPropedit)
		return made({ "--revprop" }, {})
	end
	function command.message(value)
		--: is(value, String)
		--: returns(OfSvnPropedit)
		return made({ "--message", words.checked_text(value) }, {  })
	end
	function command.file(value)
		--: is(value, String)
		--: returns(OfSvnPropedit)
		return made({ "--file", words.checked_text(value) }, {  })
	end
	function command.force_log()
		--: returns(OfSvnPropedit)
		return made({ "--force-log" }, {})
	end
	function command.editor_cmd(value)
		--: is(value, String)
		--: returns(OfSvnPropedit)
		return made({ "--editor-cmd", words.checked_text(value) }, {  })
	end
	function command.encoding(value)
		--: is(value, String)
		--: returns(OfSvnPropedit)
		return made({ "--encoding", words.checked_text(value) }, {  })
	end
	function command.with_revprop(value)
		--: is(value, String)
		--: returns(OfSvnPropedit)
		return made({ "--with-revprop", words.checked_text(value) }, {  })
	end
	function command.force()
		--: returns(OfSvnPropedit)
		return made({ "--force" }, {})
	end
	function command.username(value)
		--: is(value, String)
		--: returns(OfSvnPropedit)
		return made({ "--username", words.checked_text(value) }, {  })
	end
	function command.password(value)
		--: is(value, String)
		--: returns(OfSvnPropedit)
		return made({ "--password", words.checked_text(value) }, {  })
	end
	function command.password_from_stdin()
		--: returns(OfSvnPropedit)
		return made({ "--password-from-stdin" }, {})
	end
	function command.no_auth_cache()
		--: returns(OfSvnPropedit)
		return made({ "--no-auth-cache" }, {})
	end
	function command.non_interactive()
		--: returns(OfSvnPropedit)
		return made({ "--non-interactive" }, {})
	end
	function command.force_interactive()
		--: returns(OfSvnPropedit)
		return made({ "--force-interactive" }, {})
	end
	function command.trust_server_cert()
		--: returns(OfSvnPropedit)
		return made({ "--trust-server-cert" }, {})
	end
	function command.trust_server_cert_failures(value)
		--: is(value, String)
		--: returns(OfSvnPropedit)
		return made({ "--trust-server-cert-failures=" .. words.checked_text(value) }, {  })
	end
	function command.config_dir(value)
		--: is(value, String)
		--: returns(OfSvnPropedit)
		return made({ "--config-dir", words.checked_text(value) }, {  })
	end
	function command.config_option(value)
		--: is(value, String)
		--: returns(OfSvnPropedit)
		return made({ "--config-option", words.checked_text(value) }, {  })
	end
	M.propedit = command
end

--: OfSvnPropget = { is = "svn propget", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfSvnPropget, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfSvnPropget)
		return { is = "svn propget", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfSvnPropget))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("svn", { "propget" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfSvnPropget)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfSvnPropget)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfSvnPropget)
		return made({ words.checked_text(value) }, {})
	end
	function command.verbose()
		--: returns(OfSvnPropget)
		return made({ "--verbose" }, {})
	end
	function command.recursive()
		--: returns(OfSvnPropget)
		return made({ "--recursive" }, {})
	end
	function command.depth(value)
		--: is(value, String)
		--: returns(OfSvnPropget)
		return made({ "--depth", words.checked_text(value) }, {  })
	end
	function command.revision(value)
		--: is(value, String)
		--: returns(OfSvnPropget)
		return made({ "--revision", words.checked_text(value) }, {  })
	end
	function command.revprop()
		--: returns(OfSvnPropget)
		return made({ "--revprop" }, {})
	end
	function command.strict()
		--: returns(OfSvnPropget)
		return made({ "--strict" }, {})
	end
	function command.no_newline()
		--: returns(OfSvnPropget)
		return made({ "--no-newline" }, {})
	end
	function command.xml()
		--: returns(OfSvnPropget)
		return made({ "--xml" }, {})
	end
	function command.changelist(values)
		--: is(values, List(String))
		--: returns(OfSvnPropget)
		local list = { "--changelist" } for _, value in ipairs(values) do list[#list + 1] = words.checked_text(value) end return made(list, {})
	end
	function command.show_inherited_props()
		--: returns(OfSvnPropget)
		return made({ "--show-inherited-props" }, {})
	end
	function command.username(value)
		--: is(value, String)
		--: returns(OfSvnPropget)
		return made({ "--username", words.checked_text(value) }, {  })
	end
	function command.password(value)
		--: is(value, String)
		--: returns(OfSvnPropget)
		return made({ "--password", words.checked_text(value) }, {  })
	end
	function command.password_from_stdin()
		--: returns(OfSvnPropget)
		return made({ "--password-from-stdin" }, {})
	end
	function command.no_auth_cache()
		--: returns(OfSvnPropget)
		return made({ "--no-auth-cache" }, {})
	end
	function command.non_interactive()
		--: returns(OfSvnPropget)
		return made({ "--non-interactive" }, {})
	end
	function command.force_interactive()
		--: returns(OfSvnPropget)
		return made({ "--force-interactive" }, {})
	end
	function command.trust_server_cert()
		--: returns(OfSvnPropget)
		return made({ "--trust-server-cert" }, {})
	end
	function command.trust_server_cert_failures(value)
		--: is(value, String)
		--: returns(OfSvnPropget)
		return made({ "--trust-server-cert-failures=" .. words.checked_text(value) }, {  })
	end
	function command.config_dir(value)
		--: is(value, String)
		--: returns(OfSvnPropget)
		return made({ "--config-dir", words.checked_text(value) }, {  })
	end
	function command.config_option(value)
		--: is(value, String)
		--: returns(OfSvnPropget)
		return made({ "--config-option", words.checked_text(value) }, {  })
	end
	M.propget = command
end

--: OfSvnProplist = { is = "svn proplist", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfSvnProplist, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfSvnProplist)
		return { is = "svn proplist", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfSvnProplist))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("svn", { "proplist" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfSvnProplist)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfSvnProplist)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfSvnProplist)
		return made({ words.checked_text(value) }, {})
	end
	function command.verbose(value)
		--: is(value, String)
		--: returns(OfSvnProplist)
		return made({ "--verbose" .. words.checked_text(value) }, {  })
	end
	function command.verbose_()
		--: returns(OfSvnProplist)
		return made({ "--verbose" }, {})
	end
	function command.recursive()
		--: returns(OfSvnProplist)
		return made({ "--recursive" }, {})
	end
	function command.depth(value)
		--: is(value, String)
		--: returns(OfSvnProplist)
		return made({ "--depth", words.checked_text(value) }, {  })
	end
	function command.revision(value)
		--: is(value, String)
		--: returns(OfSvnProplist)
		return made({ "--revision", words.checked_text(value) }, {  })
	end
	function command.quiet()
		--: returns(OfSvnProplist)
		return made({ "--quiet" }, {})
	end
	function command.revprop()
		--: returns(OfSvnProplist)
		return made({ "--revprop" }, {})
	end
	function command.xml()
		--: returns(OfSvnProplist)
		return made({ "--xml" }, {})
	end
	function command.changelist(values)
		--: is(values, List(String))
		--: returns(OfSvnProplist)
		local list = { "--changelist" } for _, value in ipairs(values) do list[#list + 1] = words.checked_text(value) end return made(list, {})
	end
	function command.show_inherited_props()
		--: returns(OfSvnProplist)
		return made({ "--show-inherited-props" }, {})
	end
	function command.username(value)
		--: is(value, String)
		--: returns(OfSvnProplist)
		return made({ "--username", words.checked_text(value) }, {  })
	end
	function command.password(value)
		--: is(value, String)
		--: returns(OfSvnProplist)
		return made({ "--password", words.checked_text(value) }, {  })
	end
	function command.password_from_stdin()
		--: returns(OfSvnProplist)
		return made({ "--password-from-stdin" }, {})
	end
	function command.no_auth_cache()
		--: returns(OfSvnProplist)
		return made({ "--no-auth-cache" }, {})
	end
	function command.non_interactive()
		--: returns(OfSvnProplist)
		return made({ "--non-interactive" }, {})
	end
	function command.force_interactive()
		--: returns(OfSvnProplist)
		return made({ "--force-interactive" }, {})
	end
	function command.trust_server_cert()
		--: returns(OfSvnProplist)
		return made({ "--trust-server-cert" }, {})
	end
	function command.trust_server_cert_failures(value)
		--: is(value, String)
		--: returns(OfSvnProplist)
		return made({ "--trust-server-cert-failures=" .. words.checked_text(value) }, {  })
	end
	function command.config_dir(value)
		--: is(value, String)
		--: returns(OfSvnProplist)
		return made({ "--config-dir", words.checked_text(value) }, {  })
	end
	function command.config_option(value)
		--: is(value, String)
		--: returns(OfSvnProplist)
		return made({ "--config-option", words.checked_text(value) }, {  })
	end
	M.proplist = command
end

--: OfSvnPropset = { is = "svn propset", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfSvnPropset, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfSvnPropset)
		return { is = "svn propset", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfSvnPropset))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("svn", { "propset" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfSvnPropset)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfSvnPropset)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfSvnPropset)
		return made({ words.checked_text(value) }, {})
	end
	function command.r25()
		--: returns(OfSvnPropset)
		return made({ "-r25" }, {})
	end
	function command.file(value)
		--: is(value, String)
		--: returns(OfSvnPropset)
		return made({ "--file", words.checked_text(value) }, {  })
	end
	function command.encoding(value)
		--: is(value, String)
		--: returns(OfSvnPropset)
		return made({ "--encoding", words.checked_text(value) }, {  })
	end
	function command.quiet()
		--: returns(OfSvnPropset)
		return made({ "--quiet" }, {})
	end
	function command.revision(value)
		--: is(value, String)
		--: returns(OfSvnPropset)
		return made({ "--revision", words.checked_text(value) }, {  })
	end
	function command.targets(value)
		--: is(value, String)
		--: returns(OfSvnPropset)
		return made({ "--targets", words.checked_text(value) }, {  })
	end
	function command.recursive()
		--: returns(OfSvnPropset)
		return made({ "--recursive" }, {})
	end
	function command.depth(value)
		--: is(value, String)
		--: returns(OfSvnPropset)
		return made({ "--depth", words.checked_text(value) }, {  })
	end
	function command.revprop()
		--: returns(OfSvnPropset)
		return made({ "--revprop" }, {})
	end
	function command.force()
		--: returns(OfSvnPropset)
		return made({ "--force" }, {})
	end
	function command.changelist(values)
		--: is(values, List(String))
		--: returns(OfSvnPropset)
		local list = { "--changelist" } for _, value in ipairs(values) do list[#list + 1] = words.checked_text(value) end return made(list, {})
	end
	function command.username(value)
		--: is(value, String)
		--: returns(OfSvnPropset)
		return made({ "--username", words.checked_text(value) }, {  })
	end
	function command.password(value)
		--: is(value, String)
		--: returns(OfSvnPropset)
		return made({ "--password", words.checked_text(value) }, {  })
	end
	function command.password_from_stdin()
		--: returns(OfSvnPropset)
		return made({ "--password-from-stdin" }, {})
	end
	function command.no_auth_cache()
		--: returns(OfSvnPropset)
		return made({ "--no-auth-cache" }, {})
	end
	function command.non_interactive()
		--: returns(OfSvnPropset)
		return made({ "--non-interactive" }, {})
	end
	function command.force_interactive()
		--: returns(OfSvnPropset)
		return made({ "--force-interactive" }, {})
	end
	function command.trust_server_cert()
		--: returns(OfSvnPropset)
		return made({ "--trust-server-cert" }, {})
	end
	function command.trust_server_cert_failures(value)
		--: is(value, String)
		--: returns(OfSvnPropset)
		return made({ "--trust-server-cert-failures=" .. words.checked_text(value) }, {  })
	end
	function command.config_dir(value)
		--: is(value, String)
		--: returns(OfSvnPropset)
		return made({ "--config-dir", words.checked_text(value) }, {  })
	end
	function command.config_option(value)
		--: is(value, String)
		--: returns(OfSvnPropset)
		return made({ "--config-option", words.checked_text(value) }, {  })
	end
	M.propset = command
end

--: OfSvnRelocate = { is = "svn relocate", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfSvnRelocate, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfSvnRelocate)
		return { is = "svn relocate", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfSvnRelocate))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("svn", { "relocate" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfSvnRelocate)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfSvnRelocate)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfSvnRelocate)
		return made({ words.checked_text(value) }, {})
	end
	function command.ignore_externals()
		--: returns(OfSvnRelocate)
		return made({ "--ignore-externals" }, {})
	end
	function command.username(value)
		--: is(value, String)
		--: returns(OfSvnRelocate)
		return made({ "--username", words.checked_text(value) }, {  })
	end
	function command.password(value)
		--: is(value, String)
		--: returns(OfSvnRelocate)
		return made({ "--password", words.checked_text(value) }, {  })
	end
	function command.password_from_stdin()
		--: returns(OfSvnRelocate)
		return made({ "--password-from-stdin" }, {})
	end
	function command.no_auth_cache()
		--: returns(OfSvnRelocate)
		return made({ "--no-auth-cache" }, {})
	end
	function command.non_interactive()
		--: returns(OfSvnRelocate)
		return made({ "--non-interactive" }, {})
	end
	function command.force_interactive()
		--: returns(OfSvnRelocate)
		return made({ "--force-interactive" }, {})
	end
	function command.trust_server_cert()
		--: returns(OfSvnRelocate)
		return made({ "--trust-server-cert" }, {})
	end
	function command.trust_server_cert_failures(value)
		--: is(value, String)
		--: returns(OfSvnRelocate)
		return made({ "--trust-server-cert-failures=" .. words.checked_text(value) }, {  })
	end
	function command.config_dir(value)
		--: is(value, String)
		--: returns(OfSvnRelocate)
		return made({ "--config-dir", words.checked_text(value) }, {  })
	end
	function command.config_option(value)
		--: is(value, String)
		--: returns(OfSvnRelocate)
		return made({ "--config-option", words.checked_text(value) }, {  })
	end
	M.relocate = command
end

--: OfSvnResolve = { is = "svn resolve", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfSvnResolve, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfSvnResolve)
		return { is = "svn resolve", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfSvnResolve))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("svn", { "resolve" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfSvnResolve)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfSvnResolve)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfSvnResolve)
		return made({ words.checked_text(value) }, {})
	end
	function command.targets(value)
		--: is(value, String)
		--: returns(OfSvnResolve)
		return made({ "--targets", words.checked_text(value) }, {  })
	end
	function command.recursive()
		--: returns(OfSvnResolve)
		return made({ "--recursive" }, {})
	end
	function command.depth(value)
		--: is(value, String)
		--: returns(OfSvnResolve)
		return made({ "--depth", words.checked_text(value) }, {  })
	end
	function command.quiet()
		--: returns(OfSvnResolve)
		return made({ "--quiet" }, {})
	end
	function command.accept(value)
		--: is(value, String)
		--: returns(OfSvnResolve)
		return made({ "--accept", words.checked_text(value) }, {  })
	end
	function command.username(value)
		--: is(value, String)
		--: returns(OfSvnResolve)
		return made({ "--username", words.checked_text(value) }, {  })
	end
	function command.password(value)
		--: is(value, String)
		--: returns(OfSvnResolve)
		return made({ "--password", words.checked_text(value) }, {  })
	end
	function command.password_from_stdin()
		--: returns(OfSvnResolve)
		return made({ "--password-from-stdin" }, {})
	end
	function command.no_auth_cache()
		--: returns(OfSvnResolve)
		return made({ "--no-auth-cache" }, {})
	end
	function command.non_interactive()
		--: returns(OfSvnResolve)
		return made({ "--non-interactive" }, {})
	end
	function command.force_interactive()
		--: returns(OfSvnResolve)
		return made({ "--force-interactive" }, {})
	end
	function command.trust_server_cert()
		--: returns(OfSvnResolve)
		return made({ "--trust-server-cert" }, {})
	end
	function command.trust_server_cert_failures(value)
		--: is(value, String)
		--: returns(OfSvnResolve)
		return made({ "--trust-server-cert-failures=" .. words.checked_text(value) }, {  })
	end
	function command.config_dir(value)
		--: is(value, String)
		--: returns(OfSvnResolve)
		return made({ "--config-dir", words.checked_text(value) }, {  })
	end
	function command.config_option(value)
		--: is(value, String)
		--: returns(OfSvnResolve)
		return made({ "--config-option", words.checked_text(value) }, {  })
	end
	M.resolve = command
end

--: OfSvnResolved = { is = "svn resolved", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfSvnResolved, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfSvnResolved)
		return { is = "svn resolved", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfSvnResolved))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("svn", { "resolved" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfSvnResolved)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfSvnResolved)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfSvnResolved)
		return made({ words.checked_text(value) }, {})
	end
	function command.targets(value)
		--: is(value, String)
		--: returns(OfSvnResolved)
		return made({ "--targets", words.checked_text(value) }, {  })
	end
	function command.recursive()
		--: returns(OfSvnResolved)
		return made({ "--recursive" }, {})
	end
	function command.depth(value)
		--: is(value, String)
		--: returns(OfSvnResolved)
		return made({ "--depth", words.checked_text(value) }, {  })
	end
	function command.quiet()
		--: returns(OfSvnResolved)
		return made({ "--quiet" }, {})
	end
	function command.username(value)
		--: is(value, String)
		--: returns(OfSvnResolved)
		return made({ "--username", words.checked_text(value) }, {  })
	end
	function command.password(value)
		--: is(value, String)
		--: returns(OfSvnResolved)
		return made({ "--password", words.checked_text(value) }, {  })
	end
	function command.password_from_stdin()
		--: returns(OfSvnResolved)
		return made({ "--password-from-stdin" }, {})
	end
	function command.no_auth_cache()
		--: returns(OfSvnResolved)
		return made({ "--no-auth-cache" }, {})
	end
	function command.non_interactive()
		--: returns(OfSvnResolved)
		return made({ "--non-interactive" }, {})
	end
	function command.force_interactive()
		--: returns(OfSvnResolved)
		return made({ "--force-interactive" }, {})
	end
	function command.trust_server_cert()
		--: returns(OfSvnResolved)
		return made({ "--trust-server-cert" }, {})
	end
	function command.trust_server_cert_failures(value)
		--: is(value, String)
		--: returns(OfSvnResolved)
		return made({ "--trust-server-cert-failures=" .. words.checked_text(value) }, {  })
	end
	function command.config_dir(value)
		--: is(value, String)
		--: returns(OfSvnResolved)
		return made({ "--config-dir", words.checked_text(value) }, {  })
	end
	function command.config_option(value)
		--: is(value, String)
		--: returns(OfSvnResolved)
		return made({ "--config-option", words.checked_text(value) }, {  })
	end
	M.resolved = command
end

--: OfSvnRevert = { is = "svn revert", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfSvnRevert, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfSvnRevert)
		return { is = "svn revert", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfSvnRevert))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("svn", { "revert" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfSvnRevert)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfSvnRevert)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfSvnRevert)
		return made({ words.checked_text(value) }, {})
	end
	function command.targets(value)
		--: is(value, String)
		--: returns(OfSvnRevert)
		return made({ "--targets", words.checked_text(value) }, {  })
	end
	function command.recursive()
		--: returns(OfSvnRevert)
		return made({ "--recursive" }, {})
	end
	function command.depth(value)
		--: is(value, String)
		--: returns(OfSvnRevert)
		return made({ "--depth", words.checked_text(value) }, {  })
	end
	function command.quiet()
		--: returns(OfSvnRevert)
		return made({ "--quiet" }, {})
	end
	function command.changelist(values)
		--: is(values, List(String))
		--: returns(OfSvnRevert)
		local list = { "--changelist" } for _, value in ipairs(values) do list[#list + 1] = words.checked_text(value) end return made(list, {})
	end
	function command.remove_added()
		--: returns(OfSvnRevert)
		return made({ "--remove-added" }, {})
	end
	function command.username(value)
		--: is(value, String)
		--: returns(OfSvnRevert)
		return made({ "--username", words.checked_text(value) }, {  })
	end
	function command.password(value)
		--: is(value, String)
		--: returns(OfSvnRevert)
		return made({ "--password", words.checked_text(value) }, {  })
	end
	function command.password_from_stdin()
		--: returns(OfSvnRevert)
		return made({ "--password-from-stdin" }, {})
	end
	function command.no_auth_cache()
		--: returns(OfSvnRevert)
		return made({ "--no-auth-cache" }, {})
	end
	function command.non_interactive()
		--: returns(OfSvnRevert)
		return made({ "--non-interactive" }, {})
	end
	function command.force_interactive()
		--: returns(OfSvnRevert)
		return made({ "--force-interactive" }, {})
	end
	function command.trust_server_cert()
		--: returns(OfSvnRevert)
		return made({ "--trust-server-cert" }, {})
	end
	function command.trust_server_cert_failures(value)
		--: is(value, String)
		--: returns(OfSvnRevert)
		return made({ "--trust-server-cert-failures=" .. words.checked_text(value) }, {  })
	end
	function command.config_dir(value)
		--: is(value, String)
		--: returns(OfSvnRevert)
		return made({ "--config-dir", words.checked_text(value) }, {  })
	end
	function command.config_option(value)
		--: is(value, String)
		--: returns(OfSvnRevert)
		return made({ "--config-option", words.checked_text(value) }, {  })
	end
	M.revert = command
end

--: OfSvnStatus = { is = "svn status", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfSvnStatus, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfSvnStatus)
		return { is = "svn status", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfSvnStatus))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("svn", { "status" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfSvnStatus)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfSvnStatus)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfSvnStatus)
		return made({ words.checked_text(value) }, {})
	end
	function command.show_updates()
		--: returns(OfSvnStatus)
		return made({ "--show-updates" }, {})
	end
	function command.verbose()
		--: returns(OfSvnStatus)
		return made({ "--verbose" }, {})
	end
	function command.non_recursive()
		--: returns(OfSvnStatus)
		return made({ "--non-recursive" }, {})
	end
	function command.depth(value)
		--: is(value, String)
		--: returns(OfSvnStatus)
		return made({ "--depth", words.checked_text(value) }, {  })
	end
	function command.revision(value)
		--: is(value, String)
		--: returns(OfSvnStatus)
		return made({ "--revision", words.checked_text(value) }, {  })
	end
	function command.quiet()
		--: returns(OfSvnStatus)
		return made({ "--quiet" }, {})
	end
	function command.no_ignore()
		--: returns(OfSvnStatus)
		return made({ "--no-ignore" }, {})
	end
	function command.incremental()
		--: returns(OfSvnStatus)
		return made({ "--incremental" }, {})
	end
	function command.xml()
		--: returns(OfSvnStatus)
		return made({ "--xml" }, {})
	end
	function command.ignore_externals()
		--: returns(OfSvnStatus)
		return made({ "--ignore-externals" }, {})
	end
	function command.changelist(values)
		--: is(values, List(String))
		--: returns(OfSvnStatus)
		local list = { "--changelist" } for _, value in ipairs(values) do list[#list + 1] = words.checked_text(value) end return made(list, {})
	end
	function command.username(value)
		--: is(value, String)
		--: returns(OfSvnStatus)
		return made({ "--username", words.checked_text(value) }, {  })
	end
	function command.password(value)
		--: is(value, String)
		--: returns(OfSvnStatus)
		return made({ "--password", words.checked_text(value) }, {  })
	end
	function command.password_from_stdin()
		--: returns(OfSvnStatus)
		return made({ "--password-from-stdin" }, {})
	end
	function command.no_auth_cache()
		--: returns(OfSvnStatus)
		return made({ "--no-auth-cache" }, {})
	end
	function command.non_interactive()
		--: returns(OfSvnStatus)
		return made({ "--non-interactive" }, {})
	end
	function command.force_interactive()
		--: returns(OfSvnStatus)
		return made({ "--force-interactive" }, {})
	end
	function command.trust_server_cert()
		--: returns(OfSvnStatus)
		return made({ "--trust-server-cert" }, {})
	end
	function command.trust_server_cert_failures(value)
		--: is(value, String)
		--: returns(OfSvnStatus)
		return made({ "--trust-server-cert-failures=" .. words.checked_text(value) }, {  })
	end
	function command.config_dir(value)
		--: is(value, String)
		--: returns(OfSvnStatus)
		return made({ "--config-dir", words.checked_text(value) }, {  })
	end
	function command.config_option(value)
		--: is(value, String)
		--: returns(OfSvnStatus)
		return made({ "--config-option", words.checked_text(value) }, {  })
	end
	M.status = command
end

--: OfSvnSwitch = { is = "svn switch", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfSvnSwitch, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfSvnSwitch)
		return { is = "svn switch", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfSvnSwitch))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("svn", { "switch" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfSvnSwitch)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfSvnSwitch)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfSvnSwitch)
		return made({ words.checked_text(value) }, {})
	end
	function command.revision(value)
		--: is(value, String)
		--: returns(OfSvnSwitch)
		return made({ "--revision", words.checked_text(value) }, {  })
	end
	function command.non_recursive()
		--: returns(OfSvnSwitch)
		return made({ "--non-recursive" }, {})
	end
	function command.depth(value)
		--: is(value, String)
		--: returns(OfSvnSwitch)
		return made({ "--depth", words.checked_text(value) }, {  })
	end
	function command.set_depth(value)
		--: is(value, String)
		--: returns(OfSvnSwitch)
		return made({ "--set-depth", words.checked_text(value) }, {  })
	end
	function command.quiet()
		--: returns(OfSvnSwitch)
		return made({ "--quiet" }, {})
	end
	function command.diff3_cmd(value)
		--: is(value, String)
		--: returns(OfSvnSwitch)
		return made({ "--diff3-cmd", words.checked_text(value) }, {  })
	end
	function command.ignore_externals()
		--: returns(OfSvnSwitch)
		return made({ "--ignore-externals" }, {})
	end
	function command.ignore_ancestry()
		--: returns(OfSvnSwitch)
		return made({ "--ignore-ancestry" }, {})
	end
	function command.force()
		--: returns(OfSvnSwitch)
		return made({ "--force" }, {})
	end
	function command.accept(value)
		--: is(value, String)
		--: returns(OfSvnSwitch)
		return made({ "--accept", words.checked_text(value) }, {  })
	end
	function command.relocate()
		--: returns(OfSvnSwitch)
		return made({ "--relocate" }, {})
	end
	function command.username(value)
		--: is(value, String)
		--: returns(OfSvnSwitch)
		return made({ "--username", words.checked_text(value) }, {  })
	end
	function command.password(value)
		--: is(value, String)
		--: returns(OfSvnSwitch)
		return made({ "--password", words.checked_text(value) }, {  })
	end
	function command.password_from_stdin()
		--: returns(OfSvnSwitch)
		return made({ "--password-from-stdin" }, {})
	end
	function command.no_auth_cache()
		--: returns(OfSvnSwitch)
		return made({ "--no-auth-cache" }, {})
	end
	function command.non_interactive()
		--: returns(OfSvnSwitch)
		return made({ "--non-interactive" }, {})
	end
	function command.force_interactive()
		--: returns(OfSvnSwitch)
		return made({ "--force-interactive" }, {})
	end
	function command.trust_server_cert()
		--: returns(OfSvnSwitch)
		return made({ "--trust-server-cert" }, {})
	end
	function command.trust_server_cert_failures(value)
		--: is(value, String)
		--: returns(OfSvnSwitch)
		return made({ "--trust-server-cert-failures=" .. words.checked_text(value) }, {  })
	end
	function command.config_dir(value)
		--: is(value, String)
		--: returns(OfSvnSwitch)
		return made({ "--config-dir", words.checked_text(value) }, {  })
	end
	function command.config_option(value)
		--: is(value, String)
		--: returns(OfSvnSwitch)
		return made({ "--config-option", words.checked_text(value) }, {  })
	end
	M.switch = command
end

--: OfSvnUnlock = { is = "svn unlock", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfSvnUnlock, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfSvnUnlock)
		return { is = "svn unlock", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfSvnUnlock))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("svn", { "unlock" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfSvnUnlock)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfSvnUnlock)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfSvnUnlock)
		return made({ words.checked_text(value) }, {})
	end
	function command.targets(value)
		--: is(value, String)
		--: returns(OfSvnUnlock)
		return made({ "--targets", words.checked_text(value) }, {  })
	end
	function command.force()
		--: returns(OfSvnUnlock)
		return made({ "--force" }, {})
	end
	function command.quiet()
		--: returns(OfSvnUnlock)
		return made({ "--quiet" }, {})
	end
	function command.username(value)
		--: is(value, String)
		--: returns(OfSvnUnlock)
		return made({ "--username", words.checked_text(value) }, {  })
	end
	function command.password(value)
		--: is(value, String)
		--: returns(OfSvnUnlock)
		return made({ "--password", words.checked_text(value) }, {  })
	end
	function command.password_from_stdin()
		--: returns(OfSvnUnlock)
		return made({ "--password-from-stdin" }, {})
	end
	function command.no_auth_cache()
		--: returns(OfSvnUnlock)
		return made({ "--no-auth-cache" }, {})
	end
	function command.non_interactive()
		--: returns(OfSvnUnlock)
		return made({ "--non-interactive" }, {})
	end
	function command.force_interactive()
		--: returns(OfSvnUnlock)
		return made({ "--force-interactive" }, {})
	end
	function command.trust_server_cert()
		--: returns(OfSvnUnlock)
		return made({ "--trust-server-cert" }, {})
	end
	function command.trust_server_cert_failures(value)
		--: is(value, String)
		--: returns(OfSvnUnlock)
		return made({ "--trust-server-cert-failures=" .. words.checked_text(value) }, {  })
	end
	function command.config_dir(value)
		--: is(value, String)
		--: returns(OfSvnUnlock)
		return made({ "--config-dir", words.checked_text(value) }, {  })
	end
	function command.config_option(value)
		--: is(value, String)
		--: returns(OfSvnUnlock)
		return made({ "--config-option", words.checked_text(value) }, {  })
	end
	M.unlock = command
end

--: OfSvnUpdate = { is = "svn update", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfSvnUpdate, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfSvnUpdate)
		return { is = "svn update", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfSvnUpdate))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("svn", { "update" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfSvnUpdate)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfSvnUpdate)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfSvnUpdate)
		return made({ words.checked_text(value) }, {})
	end
	function command.revision(value)
		--: is(value, String)
		--: returns(OfSvnUpdate)
		return made({ "--revision", words.checked_text(value) }, {  })
	end
	function command.non_recursive()
		--: returns(OfSvnUpdate)
		return made({ "--non-recursive" }, {})
	end
	function command.depth(value)
		--: is(value, String)
		--: returns(OfSvnUpdate)
		return made({ "--depth", words.checked_text(value) }, {  })
	end
	function command.set_depth(value)
		--: is(value, String)
		--: returns(OfSvnUpdate)
		return made({ "--set-depth", words.checked_text(value) }, {  })
	end
	function command.quiet()
		--: returns(OfSvnUpdate)
		return made({ "--quiet" }, {})
	end
	function command.diff3_cmd(value)
		--: is(value, String)
		--: returns(OfSvnUpdate)
		return made({ "--diff3-cmd", words.checked_text(value) }, {  })
	end
	function command.force()
		--: returns(OfSvnUpdate)
		return made({ "--force" }, {})
	end
	function command.ignore_externals()
		--: returns(OfSvnUpdate)
		return made({ "--ignore-externals" }, {})
	end
	function command.changelist(values)
		--: is(values, List(String))
		--: returns(OfSvnUpdate)
		local list = { "--changelist" } for _, value in ipairs(values) do list[#list + 1] = words.checked_text(value) end return made(list, {})
	end
	function command.editor_cmd(value)
		--: is(value, String)
		--: returns(OfSvnUpdate)
		return made({ "--editor-cmd", words.checked_text(value) }, {  })
	end
	function command.accept(value)
		--: is(value, String)
		--: returns(OfSvnUpdate)
		return made({ "--accept", words.checked_text(value) }, {  })
	end
	function command.parents()
		--: returns(OfSvnUpdate)
		return made({ "--parents" }, {})
	end
	function command.adds_as_modification()
		--: returns(OfSvnUpdate)
		return made({ "--adds-as-modification" }, {})
	end
	function command.username(value)
		--: is(value, String)
		--: returns(OfSvnUpdate)
		return made({ "--username", words.checked_text(value) }, {  })
	end
	function command.password(value)
		--: is(value, String)
		--: returns(OfSvnUpdate)
		return made({ "--password", words.checked_text(value) }, {  })
	end
	function command.password_from_stdin()
		--: returns(OfSvnUpdate)
		return made({ "--password-from-stdin" }, {})
	end
	function command.no_auth_cache()
		--: returns(OfSvnUpdate)
		return made({ "--no-auth-cache" }, {})
	end
	function command.non_interactive()
		--: returns(OfSvnUpdate)
		return made({ "--non-interactive" }, {})
	end
	function command.force_interactive()
		--: returns(OfSvnUpdate)
		return made({ "--force-interactive" }, {})
	end
	function command.trust_server_cert()
		--: returns(OfSvnUpdate)
		return made({ "--trust-server-cert" }, {})
	end
	function command.trust_server_cert_failures(value)
		--: is(value, String)
		--: returns(OfSvnUpdate)
		return made({ "--trust-server-cert-failures=" .. words.checked_text(value) }, {  })
	end
	function command.config_dir(value)
		--: is(value, String)
		--: returns(OfSvnUpdate)
		return made({ "--config-dir", words.checked_text(value) }, {  })
	end
	function command.config_option(value)
		--: is(value, String)
		--: returns(OfSvnUpdate)
		return made({ "--config-option", words.checked_text(value) }, {  })
	end
	M.update = command
end

--: OfSvnUpgrade = { is = "svn upgrade", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfSvnUpgrade, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfSvnUpgrade)
		return { is = "svn upgrade", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfSvnUpgrade))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("svn", { "upgrade" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfSvnUpgrade)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfSvnUpgrade)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfSvnUpgrade)
		return made({ words.checked_text(value) }, {})
	end
	function command.quiet()
		--: returns(OfSvnUpgrade)
		return made({ "--quiet" }, {})
	end
	function command.username(value)
		--: is(value, String)
		--: returns(OfSvnUpgrade)
		return made({ "--username", words.checked_text(value) }, {  })
	end
	function command.password(value)
		--: is(value, String)
		--: returns(OfSvnUpgrade)
		return made({ "--password", words.checked_text(value) }, {  })
	end
	function command.password_from_stdin()
		--: returns(OfSvnUpgrade)
		return made({ "--password-from-stdin" }, {})
	end
	function command.no_auth_cache()
		--: returns(OfSvnUpgrade)
		return made({ "--no-auth-cache" }, {})
	end
	function command.non_interactive()
		--: returns(OfSvnUpgrade)
		return made({ "--non-interactive" }, {})
	end
	function command.force_interactive()
		--: returns(OfSvnUpgrade)
		return made({ "--force-interactive" }, {})
	end
	function command.trust_server_cert()
		--: returns(OfSvnUpgrade)
		return made({ "--trust-server-cert" }, {})
	end
	function command.trust_server_cert_failures(value)
		--: is(value, String)
		--: returns(OfSvnUpgrade)
		return made({ "--trust-server-cert-failures=" .. words.checked_text(value) }, {  })
	end
	function command.config_dir(value)
		--: is(value, String)
		--: returns(OfSvnUpgrade)
		return made({ "--config-dir", words.checked_text(value) }, {  })
	end
	function command.config_option(value)
		--: is(value, String)
		--: returns(OfSvnUpgrade)
		return made({ "--config-option", words.checked_text(value) }, {  })
	end
	M.upgrade = command
end

return M
