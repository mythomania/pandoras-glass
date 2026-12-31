-- Made by lua/commands/from_manuals/write_lua.lua from 6 sources, keepassxc-cli add.help to keepassxc-cli show.help. Change that or its sources, not this.
local words = require("commands.argument_list")
local places = require("commands.path_capabilities")

--: local Place = places.PathCapability
--: local Call = words.Call
local M = {}

--: OfKeepassxcCli = { is = "keepassxc-cli", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfKeepassxcCli, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfKeepassxcCli)
		return { is = "keepassxc-cli", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfKeepassxcCli))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("keepassxc-cli", {  }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfKeepassxcCli)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfKeepassxcCli)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfKeepassxcCli)
		return made({ words.checked_text(value) }, {})
	end
	function command.debug_info()
		--: returns(OfKeepassxcCli)
		return made({ "--debug-info" }, {})
	end
	function command.help()
		--: returns(OfKeepassxcCli)
		return made({ "--help" }, {})
	end
	function command.help_all()
		--: returns(OfKeepassxcCli)
		return made({ "--help-all" }, {})
	end
	function command.version()
		--: returns(OfKeepassxcCli)
		return made({ "--version" }, {})
	end
	M.itself = command
end

--: OfKeepassxcCliAdd = { is = "keepassxc-cli add", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfKeepassxcCliAdd, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfKeepassxcCliAdd)
		return { is = "keepassxc-cli add", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfKeepassxcCliAdd))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("keepassxc-cli", { "add" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfKeepassxcCliAdd)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfKeepassxcCliAdd)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfKeepassxcCliAdd)
		return made({ words.checked_text(value) }, {})
	end
	function command.quiet()
		--: returns(OfKeepassxcCliAdd)
		return made({ "--quiet" }, {})
	end
	function command.key_file(value)
		--: is(value, Place)
		--: returns(OfKeepassxcCliAdd)
		return made({ "--key-file", value.path }, { value })
	end
	function command.no_password()
		--: returns(OfKeepassxcCliAdd)
		return made({ "--no-password" }, {})
	end
	function command.yubikey(value)
		--: is(value, String)
		--: returns(OfKeepassxcCliAdd)
		return made({ "--yubikey", words.checked_text(value) }, {  })
	end
	function command.username(value)
		--: is(value, String)
		--: returns(OfKeepassxcCliAdd)
		return made({ "--username", words.checked_text(value) }, {  })
	end
	function command.url(value)
		--: is(value, String)
		--: returns(OfKeepassxcCliAdd)
		return made({ "--url", words.checked_text(value) }, {  })
	end
	function command.notes(value)
		--: is(value, String)
		--: returns(OfKeepassxcCliAdd)
		return made({ "--notes", words.checked_text(value) }, {  })
	end
	function command.password_prompt()
		--: returns(OfKeepassxcCliAdd)
		return made({ "--password-prompt" }, {})
	end
	function command.generate()
		--: returns(OfKeepassxcCliAdd)
		return made({ "--generate" }, {})
	end
	function command.length(value)
		--: is(value, String)
		--: returns(OfKeepassxcCliAdd)
		return made({ "--length", words.checked_text(value) }, {  })
	end
	function command.lower()
		--: returns(OfKeepassxcCliAdd)
		return made({ "--lower" }, {})
	end
	function command.upper()
		--: returns(OfKeepassxcCliAdd)
		return made({ "--upper" }, {})
	end
	function command.numeric()
		--: returns(OfKeepassxcCliAdd)
		return made({ "--numeric" }, {})
	end
	function command.special()
		--: returns(OfKeepassxcCliAdd)
		return made({ "--special" }, {})
	end
	function command.extended()
		--: returns(OfKeepassxcCliAdd)
		return made({ "--extended" }, {})
	end
	function command.exclude(value)
		--: is(value, String)
		--: returns(OfKeepassxcCliAdd)
		return made({ "--exclude", words.checked_text(value) }, {  })
	end
	function command.exclude_similar()
		--: returns(OfKeepassxcCliAdd)
		return made({ "--exclude-similar" }, {})
	end
	function command.every_group()
		--: returns(OfKeepassxcCliAdd)
		return made({ "--every-group" }, {})
	end
	function command.custom(value)
		--: is(value, String)
		--: returns(OfKeepassxcCliAdd)
		return made({ "--custom", words.checked_text(value) }, {  })
	end
	function command.help()
		--: returns(OfKeepassxcCliAdd)
		return made({ "--help" }, {})
	end
	M.add = command
end

--: OfKeepassxcCliEdit = { is = "keepassxc-cli edit", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfKeepassxcCliEdit, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfKeepassxcCliEdit)
		return { is = "keepassxc-cli edit", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfKeepassxcCliEdit))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("keepassxc-cli", { "edit" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfKeepassxcCliEdit)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfKeepassxcCliEdit)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfKeepassxcCliEdit)
		return made({ words.checked_text(value) }, {})
	end
	function command.quiet()
		--: returns(OfKeepassxcCliEdit)
		return made({ "--quiet" }, {})
	end
	function command.key_file(value)
		--: is(value, Place)
		--: returns(OfKeepassxcCliEdit)
		return made({ "--key-file", value.path }, { value })
	end
	function command.no_password()
		--: returns(OfKeepassxcCliEdit)
		return made({ "--no-password" }, {})
	end
	function command.yubikey(value)
		--: is(value, String)
		--: returns(OfKeepassxcCliEdit)
		return made({ "--yubikey", words.checked_text(value) }, {  })
	end
	function command.username(value)
		--: is(value, String)
		--: returns(OfKeepassxcCliEdit)
		return made({ "--username", words.checked_text(value) }, {  })
	end
	function command.url(value)
		--: is(value, String)
		--: returns(OfKeepassxcCliEdit)
		return made({ "--url", words.checked_text(value) }, {  })
	end
	function command.notes(value)
		--: is(value, String)
		--: returns(OfKeepassxcCliEdit)
		return made({ "--notes", words.checked_text(value) }, {  })
	end
	function command.password_prompt()
		--: returns(OfKeepassxcCliEdit)
		return made({ "--password-prompt" }, {})
	end
	function command.title(value)
		--: is(value, String)
		--: returns(OfKeepassxcCliEdit)
		return made({ "--title", words.checked_text(value) }, {  })
	end
	function command.generate()
		--: returns(OfKeepassxcCliEdit)
		return made({ "--generate" }, {})
	end
	function command.length(value)
		--: is(value, String)
		--: returns(OfKeepassxcCliEdit)
		return made({ "--length", words.checked_text(value) }, {  })
	end
	function command.lower()
		--: returns(OfKeepassxcCliEdit)
		return made({ "--lower" }, {})
	end
	function command.upper()
		--: returns(OfKeepassxcCliEdit)
		return made({ "--upper" }, {})
	end
	function command.numeric()
		--: returns(OfKeepassxcCliEdit)
		return made({ "--numeric" }, {})
	end
	function command.special()
		--: returns(OfKeepassxcCliEdit)
		return made({ "--special" }, {})
	end
	function command.extended()
		--: returns(OfKeepassxcCliEdit)
		return made({ "--extended" }, {})
	end
	function command.exclude(value)
		--: is(value, String)
		--: returns(OfKeepassxcCliEdit)
		return made({ "--exclude", words.checked_text(value) }, {  })
	end
	function command.exclude_similar()
		--: returns(OfKeepassxcCliEdit)
		return made({ "--exclude-similar" }, {})
	end
	function command.every_group()
		--: returns(OfKeepassxcCliEdit)
		return made({ "--every-group" }, {})
	end
	function command.custom(value)
		--: is(value, String)
		--: returns(OfKeepassxcCliEdit)
		return made({ "--custom", words.checked_text(value) }, {  })
	end
	function command.help()
		--: returns(OfKeepassxcCliEdit)
		return made({ "--help" }, {})
	end
	M.edit = command
end

--: OfKeepassxcCliLs = { is = "keepassxc-cli ls", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfKeepassxcCliLs, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfKeepassxcCliLs)
		return { is = "keepassxc-cli ls", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfKeepassxcCliLs))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("keepassxc-cli", { "ls" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfKeepassxcCliLs)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfKeepassxcCliLs)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfKeepassxcCliLs)
		return made({ words.checked_text(value) }, {})
	end
	function command.quiet()
		--: returns(OfKeepassxcCliLs)
		return made({ "--quiet" }, {})
	end
	function command.key_file(value)
		--: is(value, Place)
		--: returns(OfKeepassxcCliLs)
		return made({ "--key-file", value.path }, { value })
	end
	function command.no_password()
		--: returns(OfKeepassxcCliLs)
		return made({ "--no-password" }, {})
	end
	function command.yubikey(value)
		--: is(value, String)
		--: returns(OfKeepassxcCliLs)
		return made({ "--yubikey", words.checked_text(value) }, {  })
	end
	function command.recursive()
		--: returns(OfKeepassxcCliLs)
		return made({ "--recursive" }, {})
	end
	function command.flatten()
		--: returns(OfKeepassxcCliLs)
		return made({ "--flatten" }, {})
	end
	function command.help()
		--: returns(OfKeepassxcCliLs)
		return made({ "--help" }, {})
	end
	M.ls = command
end

--: OfKeepassxcCliRm = { is = "keepassxc-cli rm", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfKeepassxcCliRm, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfKeepassxcCliRm)
		return { is = "keepassxc-cli rm", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfKeepassxcCliRm))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("keepassxc-cli", { "rm" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfKeepassxcCliRm)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfKeepassxcCliRm)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfKeepassxcCliRm)
		return made({ words.checked_text(value) }, {})
	end
	function command.quiet()
		--: returns(OfKeepassxcCliRm)
		return made({ "--quiet" }, {})
	end
	function command.key_file(value)
		--: is(value, Place)
		--: returns(OfKeepassxcCliRm)
		return made({ "--key-file", value.path }, { value })
	end
	function command.no_password()
		--: returns(OfKeepassxcCliRm)
		return made({ "--no-password" }, {})
	end
	function command.yubikey(value)
		--: is(value, String)
		--: returns(OfKeepassxcCliRm)
		return made({ "--yubikey", words.checked_text(value) }, {  })
	end
	function command.help()
		--: returns(OfKeepassxcCliRm)
		return made({ "--help" }, {})
	end
	M.rm = command
end

--: OfKeepassxcCliShow = { is = "keepassxc-cli show", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfKeepassxcCliShow, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfKeepassxcCliShow)
		return { is = "keepassxc-cli show", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfKeepassxcCliShow))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("keepassxc-cli", { "show" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfKeepassxcCliShow)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfKeepassxcCliShow)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfKeepassxcCliShow)
		return made({ words.checked_text(value) }, {})
	end
	function command.quiet()
		--: returns(OfKeepassxcCliShow)
		return made({ "--quiet" }, {})
	end
	function command.key_file(value)
		--: is(value, Place)
		--: returns(OfKeepassxcCliShow)
		return made({ "--key-file", value.path }, { value })
	end
	function command.no_password()
		--: returns(OfKeepassxcCliShow)
		return made({ "--no-password" }, {})
	end
	function command.yubikey(value)
		--: is(value, String)
		--: returns(OfKeepassxcCliShow)
		return made({ "--yubikey", words.checked_text(value) }, {  })
	end
	function command.totp()
		--: returns(OfKeepassxcCliShow)
		return made({ "--totp" }, {})
	end
	function command.attributes(value)
		--: is(value, String)
		--: returns(OfKeepassxcCliShow)
		return made({ "--attributes", words.checked_text(value) }, {  })
	end
	function command.show_protected()
		--: returns(OfKeepassxcCliShow)
		return made({ "--show-protected" }, {})
	end
	function command.all()
		--: returns(OfKeepassxcCliShow)
		return made({ "--all" }, {})
	end
	function command.show_attachments()
		--: returns(OfKeepassxcCliShow)
		return made({ "--show-attachments" }, {})
	end
	function command.help()
		--: returns(OfKeepassxcCliShow)
		return made({ "--help" }, {})
	end
	M.show = command
end

return M
