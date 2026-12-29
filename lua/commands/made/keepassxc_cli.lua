-- Made by lua/commands/from_manuals/typed.lua from 6 sources, keepassxc-cli add.help to keepassxc-cli show.help. Change that or its sources, not this.
local words = require("commands.words")
local places = require("commands.places")

--: local Place = places.Place
--: local Call = words.Call
local M = {}

--: OfKeepassxcCli = { is = "keepassxc-cli", words = List(String), places = List(Place) }
--: extends(OfKeepassxcCli, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "keepassxc-cli", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfKeepassxcCli })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("keepassxc-cli", {  }, list)
	 end
	--: is_function(command.call, { List(OfKeepassxcCli) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfKeepassxcCli })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfKeepassxcCli })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfKeepassxcCli })
	function command.debug_info() return made({ "--debug-info" }, {}) end
	--: is_function(command.debug_info, {  }, { OfKeepassxcCli })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfKeepassxcCli })
	function command.help_all() return made({ "--help-all" }, {}) end
	--: is_function(command.help_all, {  }, { OfKeepassxcCli })
	function command.version() return made({ "--version" }, {}) end
	--: is_function(command.version, {  }, { OfKeepassxcCli })
	M.itself = command
end

--: OfKeepassxcCliAdd = { is = "keepassxc-cli add", words = List(String), places = List(Place) }
--: extends(OfKeepassxcCliAdd, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "keepassxc-cli add", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfKeepassxcCliAdd })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("keepassxc-cli", { "add" }, list)
	 end
	--: is_function(command.call, { List(OfKeepassxcCliAdd) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfKeepassxcCliAdd })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfKeepassxcCliAdd })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfKeepassxcCliAdd })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfKeepassxcCliAdd })
	function command.key_file(value) return made({ "--key-file", value.path }, { value }) end
	--: is_function(command.key_file, { Place }, { OfKeepassxcCliAdd })
	function command.no_password() return made({ "--no-password" }, {}) end
	--: is_function(command.no_password, {  }, { OfKeepassxcCliAdd })
	function command.yubikey(value) return made({ "--yubikey", words.text(value) }, {  }) end
	--: is_function(command.yubikey, { String }, { OfKeepassxcCliAdd })
	function command.username(value) return made({ "--username", words.text(value) }, {  }) end
	--: is_function(command.username, { String }, { OfKeepassxcCliAdd })
	function command.url(value) return made({ "--url", words.text(value) }, {  }) end
	--: is_function(command.url, { String }, { OfKeepassxcCliAdd })
	function command.notes(value) return made({ "--notes", words.text(value) }, {  }) end
	--: is_function(command.notes, { String }, { OfKeepassxcCliAdd })
	function command.password_prompt() return made({ "--password-prompt" }, {}) end
	--: is_function(command.password_prompt, {  }, { OfKeepassxcCliAdd })
	function command.generate() return made({ "--generate" }, {}) end
	--: is_function(command.generate, {  }, { OfKeepassxcCliAdd })
	function command.length(value) return made({ "--length", words.text(value) }, {  }) end
	--: is_function(command.length, { String }, { OfKeepassxcCliAdd })
	function command.lower() return made({ "--lower" }, {}) end
	--: is_function(command.lower, {  }, { OfKeepassxcCliAdd })
	function command.upper() return made({ "--upper" }, {}) end
	--: is_function(command.upper, {  }, { OfKeepassxcCliAdd })
	function command.numeric() return made({ "--numeric" }, {}) end
	--: is_function(command.numeric, {  }, { OfKeepassxcCliAdd })
	function command.special() return made({ "--special" }, {}) end
	--: is_function(command.special, {  }, { OfKeepassxcCliAdd })
	function command.extended() return made({ "--extended" }, {}) end
	--: is_function(command.extended, {  }, { OfKeepassxcCliAdd })
	function command.exclude(value) return made({ "--exclude", words.text(value) }, {  }) end
	--: is_function(command.exclude, { String }, { OfKeepassxcCliAdd })
	function command.exclude_similar() return made({ "--exclude-similar" }, {}) end
	--: is_function(command.exclude_similar, {  }, { OfKeepassxcCliAdd })
	function command.every_group() return made({ "--every-group" }, {}) end
	--: is_function(command.every_group, {  }, { OfKeepassxcCliAdd })
	function command.custom(value) return made({ "--custom", words.text(value) }, {  }) end
	--: is_function(command.custom, { String }, { OfKeepassxcCliAdd })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfKeepassxcCliAdd })
	M.add = command
end

--: OfKeepassxcCliEdit = { is = "keepassxc-cli edit", words = List(String), places = List(Place) }
--: extends(OfKeepassxcCliEdit, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "keepassxc-cli edit", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfKeepassxcCliEdit })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("keepassxc-cli", { "edit" }, list)
	 end
	--: is_function(command.call, { List(OfKeepassxcCliEdit) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfKeepassxcCliEdit })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfKeepassxcCliEdit })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfKeepassxcCliEdit })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfKeepassxcCliEdit })
	function command.key_file(value) return made({ "--key-file", value.path }, { value }) end
	--: is_function(command.key_file, { Place }, { OfKeepassxcCliEdit })
	function command.no_password() return made({ "--no-password" }, {}) end
	--: is_function(command.no_password, {  }, { OfKeepassxcCliEdit })
	function command.yubikey(value) return made({ "--yubikey", words.text(value) }, {  }) end
	--: is_function(command.yubikey, { String }, { OfKeepassxcCliEdit })
	function command.username(value) return made({ "--username", words.text(value) }, {  }) end
	--: is_function(command.username, { String }, { OfKeepassxcCliEdit })
	function command.url(value) return made({ "--url", words.text(value) }, {  }) end
	--: is_function(command.url, { String }, { OfKeepassxcCliEdit })
	function command.notes(value) return made({ "--notes", words.text(value) }, {  }) end
	--: is_function(command.notes, { String }, { OfKeepassxcCliEdit })
	function command.password_prompt() return made({ "--password-prompt" }, {}) end
	--: is_function(command.password_prompt, {  }, { OfKeepassxcCliEdit })
	function command.title(value) return made({ "--title", words.text(value) }, {  }) end
	--: is_function(command.title, { String }, { OfKeepassxcCliEdit })
	function command.generate() return made({ "--generate" }, {}) end
	--: is_function(command.generate, {  }, { OfKeepassxcCliEdit })
	function command.length(value) return made({ "--length", words.text(value) }, {  }) end
	--: is_function(command.length, { String }, { OfKeepassxcCliEdit })
	function command.lower() return made({ "--lower" }, {}) end
	--: is_function(command.lower, {  }, { OfKeepassxcCliEdit })
	function command.upper() return made({ "--upper" }, {}) end
	--: is_function(command.upper, {  }, { OfKeepassxcCliEdit })
	function command.numeric() return made({ "--numeric" }, {}) end
	--: is_function(command.numeric, {  }, { OfKeepassxcCliEdit })
	function command.special() return made({ "--special" }, {}) end
	--: is_function(command.special, {  }, { OfKeepassxcCliEdit })
	function command.extended() return made({ "--extended" }, {}) end
	--: is_function(command.extended, {  }, { OfKeepassxcCliEdit })
	function command.exclude(value) return made({ "--exclude", words.text(value) }, {  }) end
	--: is_function(command.exclude, { String }, { OfKeepassxcCliEdit })
	function command.exclude_similar() return made({ "--exclude-similar" }, {}) end
	--: is_function(command.exclude_similar, {  }, { OfKeepassxcCliEdit })
	function command.every_group() return made({ "--every-group" }, {}) end
	--: is_function(command.every_group, {  }, { OfKeepassxcCliEdit })
	function command.custom(value) return made({ "--custom", words.text(value) }, {  }) end
	--: is_function(command.custom, { String }, { OfKeepassxcCliEdit })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfKeepassxcCliEdit })
	M.edit = command
end

--: OfKeepassxcCliLs = { is = "keepassxc-cli ls", words = List(String), places = List(Place) }
--: extends(OfKeepassxcCliLs, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "keepassxc-cli ls", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfKeepassxcCliLs })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("keepassxc-cli", { "ls" }, list)
	 end
	--: is_function(command.call, { List(OfKeepassxcCliLs) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfKeepassxcCliLs })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfKeepassxcCliLs })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfKeepassxcCliLs })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfKeepassxcCliLs })
	function command.key_file(value) return made({ "--key-file", value.path }, { value }) end
	--: is_function(command.key_file, { Place }, { OfKeepassxcCliLs })
	function command.no_password() return made({ "--no-password" }, {}) end
	--: is_function(command.no_password, {  }, { OfKeepassxcCliLs })
	function command.yubikey(value) return made({ "--yubikey", words.text(value) }, {  }) end
	--: is_function(command.yubikey, { String }, { OfKeepassxcCliLs })
	function command.recursive() return made({ "--recursive" }, {}) end
	--: is_function(command.recursive, {  }, { OfKeepassxcCliLs })
	function command.flatten() return made({ "--flatten" }, {}) end
	--: is_function(command.flatten, {  }, { OfKeepassxcCliLs })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfKeepassxcCliLs })
	M.ls = command
end

--: OfKeepassxcCliRm = { is = "keepassxc-cli rm", words = List(String), places = List(Place) }
--: extends(OfKeepassxcCliRm, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "keepassxc-cli rm", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfKeepassxcCliRm })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("keepassxc-cli", { "rm" }, list)
	 end
	--: is_function(command.call, { List(OfKeepassxcCliRm) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfKeepassxcCliRm })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfKeepassxcCliRm })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfKeepassxcCliRm })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfKeepassxcCliRm })
	function command.key_file(value) return made({ "--key-file", value.path }, { value }) end
	--: is_function(command.key_file, { Place }, { OfKeepassxcCliRm })
	function command.no_password() return made({ "--no-password" }, {}) end
	--: is_function(command.no_password, {  }, { OfKeepassxcCliRm })
	function command.yubikey(value) return made({ "--yubikey", words.text(value) }, {  }) end
	--: is_function(command.yubikey, { String }, { OfKeepassxcCliRm })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfKeepassxcCliRm })
	M.rm = command
end

--: OfKeepassxcCliShow = { is = "keepassxc-cli show", words = List(String), places = List(Place) }
--: extends(OfKeepassxcCliShow, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "keepassxc-cli show", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfKeepassxcCliShow })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("keepassxc-cli", { "show" }, list)
	 end
	--: is_function(command.call, { List(OfKeepassxcCliShow) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfKeepassxcCliShow })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfKeepassxcCliShow })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfKeepassxcCliShow })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfKeepassxcCliShow })
	function command.key_file(value) return made({ "--key-file", value.path }, { value }) end
	--: is_function(command.key_file, { Place }, { OfKeepassxcCliShow })
	function command.no_password() return made({ "--no-password" }, {}) end
	--: is_function(command.no_password, {  }, { OfKeepassxcCliShow })
	function command.yubikey(value) return made({ "--yubikey", words.text(value) }, {  }) end
	--: is_function(command.yubikey, { String }, { OfKeepassxcCliShow })
	function command.totp() return made({ "--totp" }, {}) end
	--: is_function(command.totp, {  }, { OfKeepassxcCliShow })
	function command.attributes(value) return made({ "--attributes", words.text(value) }, {  }) end
	--: is_function(command.attributes, { String }, { OfKeepassxcCliShow })
	function command.show_protected() return made({ "--show-protected" }, {}) end
	--: is_function(command.show_protected, {  }, { OfKeepassxcCliShow })
	function command.all() return made({ "--all" }, {}) end
	--: is_function(command.all, {  }, { OfKeepassxcCliShow })
	function command.show_attachments() return made({ "--show-attachments" }, {}) end
	--: is_function(command.show_attachments, {  }, { OfKeepassxcCliShow })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfKeepassxcCliShow })
	M.show = command
end

return M
