-- Made by lua/commands/from_manuals/write_lua.lua from 126 sources, jj abandon.help to jj workspace update-stale.help. Change that or its sources, not this.
local words = require("commands.argument_list")
local places = require("commands.path_capabilities")

--: local Place = places.PathCapability
--: local Call = words.Call
local M = {}

--: OfJj = { is = "jj", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfJj, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfJj)
		return { is = "jj", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfJj))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("jj", {  }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfJj)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfJj)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfJj)
		return made({ words.checked_text(value) }, {})
	end
	function command.help()
		--: returns(OfJj)
		return made({ "--help" }, {})
	end
	function command.version()
		--: returns(OfJj)
		return made({ "--version" }, {})
	end
	function command.repository(value)
		--: is(value, String)
		--: returns(OfJj)
		return made({ "--repository", words.checked_text(value) }, {  })
	end
	function command.ignore_working_copy()
		--: returns(OfJj)
		return made({ "--ignore-working-copy" }, {})
	end
	function command.no_integrate_operation()
		--: returns(OfJj)
		return made({ "--no-integrate-operation" }, {})
	end
	function command.ignore_immutable()
		--: returns(OfJj)
		return made({ "--ignore-immutable" }, {})
	end
	function command.at_operation(value)
		--: is(value, String)
		--: returns(OfJj)
		return made({ "--at-operation", words.checked_text(value) }, {  })
	end
	function command.debug()
		--: returns(OfJj)
		return made({ "--debug" }, {})
	end
	function command.color(value)
		--: is(value, OneOf("always", "never", "debug", "auto"))
		--: returns(OfJj)
		return made({ "--color", value }, {  })
	end
	function command.quiet()
		--: returns(OfJj)
		return made({ "--quiet" }, {})
	end
	function command.no_pager()
		--: returns(OfJj)
		return made({ "--no-pager" }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfJj)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.config_file(value)
		--: is(value, Place)
		--: returns(OfJj)
		return made({ "--config-file", value.path }, { value })
	end
	M.itself = command
end

--: OfJjAbandon = { is = "jj abandon", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfJjAbandon, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfJjAbandon)
		return { is = "jj abandon", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfJjAbandon))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("jj", { "abandon" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfJjAbandon)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfJjAbandon)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfJjAbandon)
		return made({ words.checked_text(value) }, {})
	end
	function command.retain_bookmarks()
		--: returns(OfJjAbandon)
		return made({ "--retain-bookmarks" }, {})
	end
	function command.restore_descendants()
		--: returns(OfJjAbandon)
		return made({ "--restore-descendants" }, {})
	end
	function command.help()
		--: returns(OfJjAbandon)
		return made({ "--help" }, {})
	end
	function command.repository(value)
		--: is(value, String)
		--: returns(OfJjAbandon)
		return made({ "--repository", words.checked_text(value) }, {  })
	end
	function command.ignore_working_copy()
		--: returns(OfJjAbandon)
		return made({ "--ignore-working-copy" }, {})
	end
	function command.no_integrate_operation()
		--: returns(OfJjAbandon)
		return made({ "--no-integrate-operation" }, {})
	end
	function command.ignore_immutable()
		--: returns(OfJjAbandon)
		return made({ "--ignore-immutable" }, {})
	end
	function command.at_operation(value)
		--: is(value, String)
		--: returns(OfJjAbandon)
		return made({ "--at-operation", words.checked_text(value) }, {  })
	end
	function command.debug()
		--: returns(OfJjAbandon)
		return made({ "--debug" }, {})
	end
	function command.color(value)
		--: is(value, OneOf("always", "never", "debug", "auto"))
		--: returns(OfJjAbandon)
		return made({ "--color", value }, {  })
	end
	function command.quiet()
		--: returns(OfJjAbandon)
		return made({ "--quiet" }, {})
	end
	function command.no_pager()
		--: returns(OfJjAbandon)
		return made({ "--no-pager" }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfJjAbandon)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.config_file(value)
		--: is(value, Place)
		--: returns(OfJjAbandon)
		return made({ "--config-file", value.path }, { value })
	end
	M.abandon = command
end

--: OfJjAbsorb = { is = "jj absorb", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfJjAbsorb, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfJjAbsorb)
		return { is = "jj absorb", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfJjAbsorb))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("jj", { "absorb" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfJjAbsorb)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfJjAbsorb)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfJjAbsorb)
		return made({ words.checked_text(value) }, {})
	end
	function command.from(value)
		--: is(value, String)
		--: returns(OfJjAbsorb)
		return made({ "--from", words.checked_text(value) }, {  })
	end
	function command.into(value)
		--: is(value, String)
		--: returns(OfJjAbsorb)
		return made({ "--into", words.checked_text(value) }, {  })
	end
	function command.interactive()
		--: returns(OfJjAbsorb)
		return made({ "--interactive" }, {})
	end
	function command.tool(value)
		--: is(value, String)
		--: returns(OfJjAbsorb)
		return made({ "--tool", words.checked_text(value) }, {  })
	end
	function command.help()
		--: returns(OfJjAbsorb)
		return made({ "--help" }, {})
	end
	function command.repository(value)
		--: is(value, String)
		--: returns(OfJjAbsorb)
		return made({ "--repository", words.checked_text(value) }, {  })
	end
	function command.ignore_working_copy()
		--: returns(OfJjAbsorb)
		return made({ "--ignore-working-copy" }, {})
	end
	function command.no_integrate_operation()
		--: returns(OfJjAbsorb)
		return made({ "--no-integrate-operation" }, {})
	end
	function command.ignore_immutable()
		--: returns(OfJjAbsorb)
		return made({ "--ignore-immutable" }, {})
	end
	function command.at_operation(value)
		--: is(value, String)
		--: returns(OfJjAbsorb)
		return made({ "--at-operation", words.checked_text(value) }, {  })
	end
	function command.debug()
		--: returns(OfJjAbsorb)
		return made({ "--debug" }, {})
	end
	function command.color(value)
		--: is(value, OneOf("always", "never", "debug", "auto"))
		--: returns(OfJjAbsorb)
		return made({ "--color", value }, {  })
	end
	function command.quiet()
		--: returns(OfJjAbsorb)
		return made({ "--quiet" }, {})
	end
	function command.no_pager()
		--: returns(OfJjAbsorb)
		return made({ "--no-pager" }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfJjAbsorb)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.config_file(value)
		--: is(value, Place)
		--: returns(OfJjAbsorb)
		return made({ "--config-file", value.path }, { value })
	end
	M.absorb = command
end

--: OfJjArrange = { is = "jj arrange", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfJjArrange, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfJjArrange)
		return { is = "jj arrange", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfJjArrange))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("jj", { "arrange" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfJjArrange)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfJjArrange)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfJjArrange)
		return made({ words.checked_text(value) }, {})
	end
	function command.help()
		--: returns(OfJjArrange)
		return made({ "--help" }, {})
	end
	function command.repository(value)
		--: is(value, String)
		--: returns(OfJjArrange)
		return made({ "--repository", words.checked_text(value) }, {  })
	end
	function command.ignore_working_copy()
		--: returns(OfJjArrange)
		return made({ "--ignore-working-copy" }, {})
	end
	function command.no_integrate_operation()
		--: returns(OfJjArrange)
		return made({ "--no-integrate-operation" }, {})
	end
	function command.ignore_immutable()
		--: returns(OfJjArrange)
		return made({ "--ignore-immutable" }, {})
	end
	function command.at_operation(value)
		--: is(value, String)
		--: returns(OfJjArrange)
		return made({ "--at-operation", words.checked_text(value) }, {  })
	end
	function command.debug()
		--: returns(OfJjArrange)
		return made({ "--debug" }, {})
	end
	function command.color(value)
		--: is(value, OneOf("always", "never", "debug", "auto"))
		--: returns(OfJjArrange)
		return made({ "--color", value }, {  })
	end
	function command.quiet()
		--: returns(OfJjArrange)
		return made({ "--quiet" }, {})
	end
	function command.no_pager()
		--: returns(OfJjArrange)
		return made({ "--no-pager" }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfJjArrange)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.config_file(value)
		--: is(value, Place)
		--: returns(OfJjArrange)
		return made({ "--config-file", value.path }, { value })
	end
	M.arrange = command
end

--: OfJjBisect = { is = "jj bisect", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfJjBisect, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfJjBisect)
		return { is = "jj bisect", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfJjBisect))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("jj", { "bisect" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfJjBisect)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfJjBisect)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfJjBisect)
		return made({ words.checked_text(value) }, {})
	end
	function command.help()
		--: returns(OfJjBisect)
		return made({ "--help" }, {})
	end
	function command.repository(value)
		--: is(value, String)
		--: returns(OfJjBisect)
		return made({ "--repository", words.checked_text(value) }, {  })
	end
	function command.ignore_working_copy()
		--: returns(OfJjBisect)
		return made({ "--ignore-working-copy" }, {})
	end
	function command.no_integrate_operation()
		--: returns(OfJjBisect)
		return made({ "--no-integrate-operation" }, {})
	end
	function command.ignore_immutable()
		--: returns(OfJjBisect)
		return made({ "--ignore-immutable" }, {})
	end
	function command.at_operation(value)
		--: is(value, String)
		--: returns(OfJjBisect)
		return made({ "--at-operation", words.checked_text(value) }, {  })
	end
	function command.debug()
		--: returns(OfJjBisect)
		return made({ "--debug" }, {})
	end
	function command.color(value)
		--: is(value, OneOf("always", "never", "debug", "auto"))
		--: returns(OfJjBisect)
		return made({ "--color", value }, {  })
	end
	function command.quiet()
		--: returns(OfJjBisect)
		return made({ "--quiet" }, {})
	end
	function command.no_pager()
		--: returns(OfJjBisect)
		return made({ "--no-pager" }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfJjBisect)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.config_file(value)
		--: is(value, Place)
		--: returns(OfJjBisect)
		return made({ "--config-file", value.path }, { value })
	end
	M.bisect = command
end

--: OfJjBisectRun = { is = "jj bisect run", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfJjBisectRun, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfJjBisectRun)
		return { is = "jj bisect run", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfJjBisectRun))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("jj", { "bisect", "run" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfJjBisectRun)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfJjBisectRun)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfJjBisectRun)
		return made({ words.checked_text(value) }, {})
	end
	function command.range()
		--: returns(OfJjBisectRun)
		return made({ "--range" }, {})
	end
	function command.range_(value)
		--: is(value, String)
		--: returns(OfJjBisectRun)
		return made({ "--range", words.checked_text(value) }, {  })
	end
	function command.find_good()
		--: returns(OfJjBisectRun)
		return made({ "--find-good" }, {})
	end
	function command.trust_endpoints()
		--: returns(OfJjBisectRun)
		return made({ "--trust-endpoints" }, {})
	end
	function command.help()
		--: returns(OfJjBisectRun)
		return made({ "--help" }, {})
	end
	function command.repository(value)
		--: is(value, String)
		--: returns(OfJjBisectRun)
		return made({ "--repository", words.checked_text(value) }, {  })
	end
	function command.ignore_working_copy()
		--: returns(OfJjBisectRun)
		return made({ "--ignore-working-copy" }, {})
	end
	function command.no_integrate_operation()
		--: returns(OfJjBisectRun)
		return made({ "--no-integrate-operation" }, {})
	end
	function command.ignore_immutable()
		--: returns(OfJjBisectRun)
		return made({ "--ignore-immutable" }, {})
	end
	function command.at_operation(value)
		--: is(value, String)
		--: returns(OfJjBisectRun)
		return made({ "--at-operation", words.checked_text(value) }, {  })
	end
	function command.debug()
		--: returns(OfJjBisectRun)
		return made({ "--debug" }, {})
	end
	function command.color(value)
		--: is(value, OneOf("always", "never", "debug", "auto"))
		--: returns(OfJjBisectRun)
		return made({ "--color", value }, {  })
	end
	function command.quiet()
		--: returns(OfJjBisectRun)
		return made({ "--quiet" }, {})
	end
	function command.no_pager()
		--: returns(OfJjBisectRun)
		return made({ "--no-pager" }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfJjBisectRun)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.config_file(value)
		--: is(value, Place)
		--: returns(OfJjBisectRun)
		return made({ "--config-file", value.path }, { value })
	end
	M.bisect_run = command
end

--: OfJjBookmark = { is = "jj bookmark", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfJjBookmark, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfJjBookmark)
		return { is = "jj bookmark", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfJjBookmark))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("jj", { "bookmark" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfJjBookmark)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfJjBookmark)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfJjBookmark)
		return made({ words.checked_text(value) }, {})
	end
	function command.help()
		--: returns(OfJjBookmark)
		return made({ "--help" }, {})
	end
	function command.repository(value)
		--: is(value, String)
		--: returns(OfJjBookmark)
		return made({ "--repository", words.checked_text(value) }, {  })
	end
	function command.ignore_working_copy()
		--: returns(OfJjBookmark)
		return made({ "--ignore-working-copy" }, {})
	end
	function command.no_integrate_operation()
		--: returns(OfJjBookmark)
		return made({ "--no-integrate-operation" }, {})
	end
	function command.ignore_immutable()
		--: returns(OfJjBookmark)
		return made({ "--ignore-immutable" }, {})
	end
	function command.at_operation(value)
		--: is(value, String)
		--: returns(OfJjBookmark)
		return made({ "--at-operation", words.checked_text(value) }, {  })
	end
	function command.debug()
		--: returns(OfJjBookmark)
		return made({ "--debug" }, {})
	end
	function command.color(value)
		--: is(value, OneOf("always", "never", "debug", "auto"))
		--: returns(OfJjBookmark)
		return made({ "--color", value }, {  })
	end
	function command.quiet()
		--: returns(OfJjBookmark)
		return made({ "--quiet" }, {})
	end
	function command.no_pager()
		--: returns(OfJjBookmark)
		return made({ "--no-pager" }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfJjBookmark)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.config_file(value)
		--: is(value, Place)
		--: returns(OfJjBookmark)
		return made({ "--config-file", value.path }, { value })
	end
	M.bookmark = command
end

--: OfJjBookmarkAdvance = { is = "jj bookmark advance", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfJjBookmarkAdvance, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfJjBookmarkAdvance)
		return { is = "jj bookmark advance", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfJjBookmarkAdvance))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("jj", { "bookmark", "advance" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfJjBookmarkAdvance)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfJjBookmarkAdvance)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfJjBookmarkAdvance)
		return made({ words.checked_text(value) }, {})
	end
	function command.to(value)
		--: is(value, String)
		--: returns(OfJjBookmarkAdvance)
		return made({ "--to", words.checked_text(value) }, {  })
	end
	function command.help()
		--: returns(OfJjBookmarkAdvance)
		return made({ "--help" }, {})
	end
	function command.repository(value)
		--: is(value, String)
		--: returns(OfJjBookmarkAdvance)
		return made({ "--repository", words.checked_text(value) }, {  })
	end
	function command.ignore_working_copy()
		--: returns(OfJjBookmarkAdvance)
		return made({ "--ignore-working-copy" }, {})
	end
	function command.no_integrate_operation()
		--: returns(OfJjBookmarkAdvance)
		return made({ "--no-integrate-operation" }, {})
	end
	function command.ignore_immutable()
		--: returns(OfJjBookmarkAdvance)
		return made({ "--ignore-immutable" }, {})
	end
	function command.at_operation(value)
		--: is(value, String)
		--: returns(OfJjBookmarkAdvance)
		return made({ "--at-operation", words.checked_text(value) }, {  })
	end
	function command.debug()
		--: returns(OfJjBookmarkAdvance)
		return made({ "--debug" }, {})
	end
	function command.color(value)
		--: is(value, OneOf("always", "never", "debug", "auto"))
		--: returns(OfJjBookmarkAdvance)
		return made({ "--color", value }, {  })
	end
	function command.quiet()
		--: returns(OfJjBookmarkAdvance)
		return made({ "--quiet" }, {})
	end
	function command.no_pager()
		--: returns(OfJjBookmarkAdvance)
		return made({ "--no-pager" }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfJjBookmarkAdvance)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.config_file(value)
		--: is(value, Place)
		--: returns(OfJjBookmarkAdvance)
		return made({ "--config-file", value.path }, { value })
	end
	M.bookmark_advance = command
end

--: OfJjBookmarkCreate = { is = "jj bookmark create", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfJjBookmarkCreate, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfJjBookmarkCreate)
		return { is = "jj bookmark create", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfJjBookmarkCreate))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("jj", { "bookmark", "create" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfJjBookmarkCreate)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfJjBookmarkCreate)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfJjBookmarkCreate)
		return made({ words.checked_text(value) }, {})
	end
	function command.revision(value)
		--: is(value, String)
		--: returns(OfJjBookmarkCreate)
		return made({ "--revision", words.checked_text(value) }, {  })
	end
	function command.help()
		--: returns(OfJjBookmarkCreate)
		return made({ "--help" }, {})
	end
	function command.repository(value)
		--: is(value, String)
		--: returns(OfJjBookmarkCreate)
		return made({ "--repository", words.checked_text(value) }, {  })
	end
	function command.ignore_working_copy()
		--: returns(OfJjBookmarkCreate)
		return made({ "--ignore-working-copy" }, {})
	end
	function command.no_integrate_operation()
		--: returns(OfJjBookmarkCreate)
		return made({ "--no-integrate-operation" }, {})
	end
	function command.ignore_immutable()
		--: returns(OfJjBookmarkCreate)
		return made({ "--ignore-immutable" }, {})
	end
	function command.at_operation(value)
		--: is(value, String)
		--: returns(OfJjBookmarkCreate)
		return made({ "--at-operation", words.checked_text(value) }, {  })
	end
	function command.debug()
		--: returns(OfJjBookmarkCreate)
		return made({ "--debug" }, {})
	end
	function command.color(value)
		--: is(value, OneOf("always", "never", "debug", "auto"))
		--: returns(OfJjBookmarkCreate)
		return made({ "--color", value }, {  })
	end
	function command.quiet()
		--: returns(OfJjBookmarkCreate)
		return made({ "--quiet" }, {})
	end
	function command.no_pager()
		--: returns(OfJjBookmarkCreate)
		return made({ "--no-pager" }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfJjBookmarkCreate)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.config_file(value)
		--: is(value, Place)
		--: returns(OfJjBookmarkCreate)
		return made({ "--config-file", value.path }, { value })
	end
	M.bookmark_create = command
end

--: OfJjBookmarkDelete = { is = "jj bookmark delete", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfJjBookmarkDelete, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfJjBookmarkDelete)
		return { is = "jj bookmark delete", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfJjBookmarkDelete))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("jj", { "bookmark", "delete" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfJjBookmarkDelete)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfJjBookmarkDelete)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfJjBookmarkDelete)
		return made({ words.checked_text(value) }, {})
	end
	function command.help()
		--: returns(OfJjBookmarkDelete)
		return made({ "--help" }, {})
	end
	function command.repository(value)
		--: is(value, String)
		--: returns(OfJjBookmarkDelete)
		return made({ "--repository", words.checked_text(value) }, {  })
	end
	function command.ignore_working_copy()
		--: returns(OfJjBookmarkDelete)
		return made({ "--ignore-working-copy" }, {})
	end
	function command.no_integrate_operation()
		--: returns(OfJjBookmarkDelete)
		return made({ "--no-integrate-operation" }, {})
	end
	function command.ignore_immutable()
		--: returns(OfJjBookmarkDelete)
		return made({ "--ignore-immutable" }, {})
	end
	function command.at_operation(value)
		--: is(value, String)
		--: returns(OfJjBookmarkDelete)
		return made({ "--at-operation", words.checked_text(value) }, {  })
	end
	function command.debug()
		--: returns(OfJjBookmarkDelete)
		return made({ "--debug" }, {})
	end
	function command.color(value)
		--: is(value, OneOf("always", "never", "debug", "auto"))
		--: returns(OfJjBookmarkDelete)
		return made({ "--color", value }, {  })
	end
	function command.quiet()
		--: returns(OfJjBookmarkDelete)
		return made({ "--quiet" }, {})
	end
	function command.no_pager()
		--: returns(OfJjBookmarkDelete)
		return made({ "--no-pager" }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfJjBookmarkDelete)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.config_file(value)
		--: is(value, Place)
		--: returns(OfJjBookmarkDelete)
		return made({ "--config-file", value.path }, { value })
	end
	M.bookmark_delete = command
end

--: OfJjBookmarkForget = { is = "jj bookmark forget", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfJjBookmarkForget, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfJjBookmarkForget)
		return { is = "jj bookmark forget", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfJjBookmarkForget))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("jj", { "bookmark", "forget" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfJjBookmarkForget)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfJjBookmarkForget)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfJjBookmarkForget)
		return made({ words.checked_text(value) }, {})
	end
	function command.include_remotes()
		--: returns(OfJjBookmarkForget)
		return made({ "--include-remotes" }, {})
	end
	function command.help()
		--: returns(OfJjBookmarkForget)
		return made({ "--help" }, {})
	end
	function command.repository(value)
		--: is(value, String)
		--: returns(OfJjBookmarkForget)
		return made({ "--repository", words.checked_text(value) }, {  })
	end
	function command.ignore_working_copy()
		--: returns(OfJjBookmarkForget)
		return made({ "--ignore-working-copy" }, {})
	end
	function command.no_integrate_operation()
		--: returns(OfJjBookmarkForget)
		return made({ "--no-integrate-operation" }, {})
	end
	function command.ignore_immutable()
		--: returns(OfJjBookmarkForget)
		return made({ "--ignore-immutable" }, {})
	end
	function command.at_operation(value)
		--: is(value, String)
		--: returns(OfJjBookmarkForget)
		return made({ "--at-operation", words.checked_text(value) }, {  })
	end
	function command.debug()
		--: returns(OfJjBookmarkForget)
		return made({ "--debug" }, {})
	end
	function command.color(value)
		--: is(value, OneOf("always", "never", "debug", "auto"))
		--: returns(OfJjBookmarkForget)
		return made({ "--color", value }, {  })
	end
	function command.quiet()
		--: returns(OfJjBookmarkForget)
		return made({ "--quiet" }, {})
	end
	function command.no_pager()
		--: returns(OfJjBookmarkForget)
		return made({ "--no-pager" }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfJjBookmarkForget)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.config_file(value)
		--: is(value, Place)
		--: returns(OfJjBookmarkForget)
		return made({ "--config-file", value.path }, { value })
	end
	M.bookmark_forget = command
end

--: OfJjBookmarkList = { is = "jj bookmark list", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfJjBookmarkList, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfJjBookmarkList)
		return { is = "jj bookmark list", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfJjBookmarkList))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("jj", { "bookmark", "list" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfJjBookmarkList)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfJjBookmarkList)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfJjBookmarkList)
		return made({ words.checked_text(value) }, {})
	end
	function command.all_remotes()
		--: returns(OfJjBookmarkList)
		return made({ "--all-remotes" }, {})
	end
	function command.remote(value)
		--: is(value, String)
		--: returns(OfJjBookmarkList)
		return made({ "--remote", words.checked_text(value) }, {  })
	end
	function command.tracked()
		--: returns(OfJjBookmarkList)
		return made({ "--tracked" }, {})
	end
	function command.conflicted()
		--: returns(OfJjBookmarkList)
		return made({ "--conflicted" }, {})
	end
	function command.revision(value)
		--: is(value, String)
		--: returns(OfJjBookmarkList)
		return made({ "--revision", words.checked_text(value) }, {  })
	end
	function command.template(value)
		--: is(value, String)
		--: returns(OfJjBookmarkList)
		return made({ "--template", words.checked_text(value) }, {  })
	end
	function command.sort(value)
		--: is(value, OneOf("name", "name-", "author-name", "author-name-", "author-email", "author-email-", "author-date", "author-date-", "committer-name", "committer-name-", "committer-email", "committer-email-", "committer-date", "committer-date-"))
		--: returns(OfJjBookmarkList)
		return made({ "--sort", value }, {  })
	end
	function command.help()
		--: returns(OfJjBookmarkList)
		return made({ "--help" }, {})
	end
	function command.repository(value)
		--: is(value, String)
		--: returns(OfJjBookmarkList)
		return made({ "--repository", words.checked_text(value) }, {  })
	end
	function command.ignore_working_copy()
		--: returns(OfJjBookmarkList)
		return made({ "--ignore-working-copy" }, {})
	end
	function command.no_integrate_operation()
		--: returns(OfJjBookmarkList)
		return made({ "--no-integrate-operation" }, {})
	end
	function command.ignore_immutable()
		--: returns(OfJjBookmarkList)
		return made({ "--ignore-immutable" }, {})
	end
	function command.at_operation(value)
		--: is(value, String)
		--: returns(OfJjBookmarkList)
		return made({ "--at-operation", words.checked_text(value) }, {  })
	end
	function command.debug()
		--: returns(OfJjBookmarkList)
		return made({ "--debug" }, {})
	end
	function command.color(value)
		--: is(value, OneOf("always", "never", "debug", "auto"))
		--: returns(OfJjBookmarkList)
		return made({ "--color", value }, {  })
	end
	function command.quiet()
		--: returns(OfJjBookmarkList)
		return made({ "--quiet" }, {})
	end
	function command.no_pager()
		--: returns(OfJjBookmarkList)
		return made({ "--no-pager" }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfJjBookmarkList)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.config_file(value)
		--: is(value, Place)
		--: returns(OfJjBookmarkList)
		return made({ "--config-file", value.path }, { value })
	end
	M.bookmark_list = command
end

--: OfJjBookmarkMove = { is = "jj bookmark move", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfJjBookmarkMove, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfJjBookmarkMove)
		return { is = "jj bookmark move", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfJjBookmarkMove))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("jj", { "bookmark", "move" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfJjBookmarkMove)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfJjBookmarkMove)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfJjBookmarkMove)
		return made({ words.checked_text(value) }, {})
	end
	function command.from(value)
		--: is(value, String)
		--: returns(OfJjBookmarkMove)
		return made({ "--from", words.checked_text(value) }, {  })
	end
	function command.to(value)
		--: is(value, String)
		--: returns(OfJjBookmarkMove)
		return made({ "--to", words.checked_text(value) }, {  })
	end
	function command.allow_backwards()
		--: returns(OfJjBookmarkMove)
		return made({ "--allow-backwards" }, {})
	end
	function command.help()
		--: returns(OfJjBookmarkMove)
		return made({ "--help" }, {})
	end
	function command.repository(value)
		--: is(value, String)
		--: returns(OfJjBookmarkMove)
		return made({ "--repository", words.checked_text(value) }, {  })
	end
	function command.ignore_working_copy()
		--: returns(OfJjBookmarkMove)
		return made({ "--ignore-working-copy" }, {})
	end
	function command.no_integrate_operation()
		--: returns(OfJjBookmarkMove)
		return made({ "--no-integrate-operation" }, {})
	end
	function command.ignore_immutable()
		--: returns(OfJjBookmarkMove)
		return made({ "--ignore-immutable" }, {})
	end
	function command.at_operation(value)
		--: is(value, String)
		--: returns(OfJjBookmarkMove)
		return made({ "--at-operation", words.checked_text(value) }, {  })
	end
	function command.debug()
		--: returns(OfJjBookmarkMove)
		return made({ "--debug" }, {})
	end
	function command.color(value)
		--: is(value, OneOf("always", "never", "debug", "auto"))
		--: returns(OfJjBookmarkMove)
		return made({ "--color", value }, {  })
	end
	function command.quiet()
		--: returns(OfJjBookmarkMove)
		return made({ "--quiet" }, {})
	end
	function command.no_pager()
		--: returns(OfJjBookmarkMove)
		return made({ "--no-pager" }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfJjBookmarkMove)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.config_file(value)
		--: is(value, Place)
		--: returns(OfJjBookmarkMove)
		return made({ "--config-file", value.path }, { value })
	end
	M.bookmark_move = command
end

--: OfJjBookmarkRename = { is = "jj bookmark rename", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfJjBookmarkRename, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfJjBookmarkRename)
		return { is = "jj bookmark rename", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfJjBookmarkRename))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("jj", { "bookmark", "rename" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfJjBookmarkRename)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfJjBookmarkRename)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfJjBookmarkRename)
		return made({ words.checked_text(value) }, {})
	end
	function command.overwrite_existing()
		--: returns(OfJjBookmarkRename)
		return made({ "--overwrite-existing" }, {})
	end
	function command.help()
		--: returns(OfJjBookmarkRename)
		return made({ "--help" }, {})
	end
	function command.repository(value)
		--: is(value, String)
		--: returns(OfJjBookmarkRename)
		return made({ "--repository", words.checked_text(value) }, {  })
	end
	function command.ignore_working_copy()
		--: returns(OfJjBookmarkRename)
		return made({ "--ignore-working-copy" }, {})
	end
	function command.no_integrate_operation()
		--: returns(OfJjBookmarkRename)
		return made({ "--no-integrate-operation" }, {})
	end
	function command.ignore_immutable()
		--: returns(OfJjBookmarkRename)
		return made({ "--ignore-immutable" }, {})
	end
	function command.at_operation(value)
		--: is(value, String)
		--: returns(OfJjBookmarkRename)
		return made({ "--at-operation", words.checked_text(value) }, {  })
	end
	function command.debug()
		--: returns(OfJjBookmarkRename)
		return made({ "--debug" }, {})
	end
	function command.color(value)
		--: is(value, OneOf("always", "never", "debug", "auto"))
		--: returns(OfJjBookmarkRename)
		return made({ "--color", value }, {  })
	end
	function command.quiet()
		--: returns(OfJjBookmarkRename)
		return made({ "--quiet" }, {})
	end
	function command.no_pager()
		--: returns(OfJjBookmarkRename)
		return made({ "--no-pager" }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfJjBookmarkRename)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.config_file(value)
		--: is(value, Place)
		--: returns(OfJjBookmarkRename)
		return made({ "--config-file", value.path }, { value })
	end
	M.bookmark_rename = command
end

--: OfJjBookmarkSet = { is = "jj bookmark set", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfJjBookmarkSet, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfJjBookmarkSet)
		return { is = "jj bookmark set", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfJjBookmarkSet))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("jj", { "bookmark", "set" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfJjBookmarkSet)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfJjBookmarkSet)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfJjBookmarkSet)
		return made({ words.checked_text(value) }, {})
	end
	function command.revision(value)
		--: is(value, String)
		--: returns(OfJjBookmarkSet)
		return made({ "--revision", words.checked_text(value) }, {  })
	end
	function command.allow_backwards()
		--: returns(OfJjBookmarkSet)
		return made({ "--allow-backwards" }, {})
	end
	function command.help()
		--: returns(OfJjBookmarkSet)
		return made({ "--help" }, {})
	end
	function command.repository(value)
		--: is(value, String)
		--: returns(OfJjBookmarkSet)
		return made({ "--repository", words.checked_text(value) }, {  })
	end
	function command.ignore_working_copy()
		--: returns(OfJjBookmarkSet)
		return made({ "--ignore-working-copy" }, {})
	end
	function command.no_integrate_operation()
		--: returns(OfJjBookmarkSet)
		return made({ "--no-integrate-operation" }, {})
	end
	function command.ignore_immutable()
		--: returns(OfJjBookmarkSet)
		return made({ "--ignore-immutable" }, {})
	end
	function command.at_operation(value)
		--: is(value, String)
		--: returns(OfJjBookmarkSet)
		return made({ "--at-operation", words.checked_text(value) }, {  })
	end
	function command.debug()
		--: returns(OfJjBookmarkSet)
		return made({ "--debug" }, {})
	end
	function command.color(value)
		--: is(value, OneOf("always", "never", "debug", "auto"))
		--: returns(OfJjBookmarkSet)
		return made({ "--color", value }, {  })
	end
	function command.quiet()
		--: returns(OfJjBookmarkSet)
		return made({ "--quiet" }, {})
	end
	function command.no_pager()
		--: returns(OfJjBookmarkSet)
		return made({ "--no-pager" }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfJjBookmarkSet)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.config_file(value)
		--: is(value, Place)
		--: returns(OfJjBookmarkSet)
		return made({ "--config-file", value.path }, { value })
	end
	M.bookmark_set = command
end

--: OfJjBookmarkTrack = { is = "jj bookmark track", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfJjBookmarkTrack, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfJjBookmarkTrack)
		return { is = "jj bookmark track", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfJjBookmarkTrack))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("jj", { "bookmark", "track" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfJjBookmarkTrack)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfJjBookmarkTrack)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfJjBookmarkTrack)
		return made({ words.checked_text(value) }, {})
	end
	function command.remote(value)
		--: is(value, String)
		--: returns(OfJjBookmarkTrack)
		return made({ "--remote", words.checked_text(value) }, {  })
	end
	function command.help()
		--: returns(OfJjBookmarkTrack)
		return made({ "--help" }, {})
	end
	function command.repository(value)
		--: is(value, String)
		--: returns(OfJjBookmarkTrack)
		return made({ "--repository", words.checked_text(value) }, {  })
	end
	function command.ignore_working_copy()
		--: returns(OfJjBookmarkTrack)
		return made({ "--ignore-working-copy" }, {})
	end
	function command.no_integrate_operation()
		--: returns(OfJjBookmarkTrack)
		return made({ "--no-integrate-operation" }, {})
	end
	function command.ignore_immutable()
		--: returns(OfJjBookmarkTrack)
		return made({ "--ignore-immutable" }, {})
	end
	function command.at_operation(value)
		--: is(value, String)
		--: returns(OfJjBookmarkTrack)
		return made({ "--at-operation", words.checked_text(value) }, {  })
	end
	function command.debug()
		--: returns(OfJjBookmarkTrack)
		return made({ "--debug" }, {})
	end
	function command.color(value)
		--: is(value, OneOf("always", "never", "debug", "auto"))
		--: returns(OfJjBookmarkTrack)
		return made({ "--color", value }, {  })
	end
	function command.quiet()
		--: returns(OfJjBookmarkTrack)
		return made({ "--quiet" }, {})
	end
	function command.no_pager()
		--: returns(OfJjBookmarkTrack)
		return made({ "--no-pager" }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfJjBookmarkTrack)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.config_file(value)
		--: is(value, Place)
		--: returns(OfJjBookmarkTrack)
		return made({ "--config-file", value.path }, { value })
	end
	M.bookmark_track = command
end

--: OfJjBookmarkUntrack = { is = "jj bookmark untrack", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfJjBookmarkUntrack, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfJjBookmarkUntrack)
		return { is = "jj bookmark untrack", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfJjBookmarkUntrack))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("jj", { "bookmark", "untrack" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfJjBookmarkUntrack)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfJjBookmarkUntrack)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfJjBookmarkUntrack)
		return made({ words.checked_text(value) }, {})
	end
	function command.remote(value)
		--: is(value, String)
		--: returns(OfJjBookmarkUntrack)
		return made({ "--remote", words.checked_text(value) }, {  })
	end
	function command.help()
		--: returns(OfJjBookmarkUntrack)
		return made({ "--help" }, {})
	end
	function command.repository(value)
		--: is(value, String)
		--: returns(OfJjBookmarkUntrack)
		return made({ "--repository", words.checked_text(value) }, {  })
	end
	function command.ignore_working_copy()
		--: returns(OfJjBookmarkUntrack)
		return made({ "--ignore-working-copy" }, {})
	end
	function command.no_integrate_operation()
		--: returns(OfJjBookmarkUntrack)
		return made({ "--no-integrate-operation" }, {})
	end
	function command.ignore_immutable()
		--: returns(OfJjBookmarkUntrack)
		return made({ "--ignore-immutable" }, {})
	end
	function command.at_operation(value)
		--: is(value, String)
		--: returns(OfJjBookmarkUntrack)
		return made({ "--at-operation", words.checked_text(value) }, {  })
	end
	function command.debug()
		--: returns(OfJjBookmarkUntrack)
		return made({ "--debug" }, {})
	end
	function command.color(value)
		--: is(value, OneOf("always", "never", "debug", "auto"))
		--: returns(OfJjBookmarkUntrack)
		return made({ "--color", value }, {  })
	end
	function command.quiet()
		--: returns(OfJjBookmarkUntrack)
		return made({ "--quiet" }, {})
	end
	function command.no_pager()
		--: returns(OfJjBookmarkUntrack)
		return made({ "--no-pager" }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfJjBookmarkUntrack)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.config_file(value)
		--: is(value, Place)
		--: returns(OfJjBookmarkUntrack)
		return made({ "--config-file", value.path }, { value })
	end
	M.bookmark_untrack = command
end

--: OfJjCommit = { is = "jj commit", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfJjCommit, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfJjCommit)
		return { is = "jj commit", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfJjCommit))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("jj", { "commit" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfJjCommit)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfJjCommit)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfJjCommit)
		return made({ words.checked_text(value) }, {})
	end
	function command.interactive()
		--: returns(OfJjCommit)
		return made({ "--interactive" }, {})
	end
	function command.tool(value)
		--: is(value, String)
		--: returns(OfJjCommit)
		return made({ "--tool", words.checked_text(value) }, {  })
	end
	function command.message(value)
		--: is(value, String)
		--: returns(OfJjCommit)
		return made({ "--message", words.checked_text(value) }, {  })
	end
	function command.editor()
		--: returns(OfJjCommit)
		return made({ "--editor" }, {})
	end
	function command.help()
		--: returns(OfJjCommit)
		return made({ "--help" }, {})
	end
	function command.repository(value)
		--: is(value, String)
		--: returns(OfJjCommit)
		return made({ "--repository", words.checked_text(value) }, {  })
	end
	function command.ignore_working_copy()
		--: returns(OfJjCommit)
		return made({ "--ignore-working-copy" }, {})
	end
	function command.no_integrate_operation()
		--: returns(OfJjCommit)
		return made({ "--no-integrate-operation" }, {})
	end
	function command.ignore_immutable()
		--: returns(OfJjCommit)
		return made({ "--ignore-immutable" }, {})
	end
	function command.at_operation(value)
		--: is(value, String)
		--: returns(OfJjCommit)
		return made({ "--at-operation", words.checked_text(value) }, {  })
	end
	function command.debug()
		--: returns(OfJjCommit)
		return made({ "--debug" }, {})
	end
	function command.color(value)
		--: is(value, OneOf("always", "never", "debug", "auto"))
		--: returns(OfJjCommit)
		return made({ "--color", value }, {  })
	end
	function command.quiet()
		--: returns(OfJjCommit)
		return made({ "--quiet" }, {})
	end
	function command.no_pager()
		--: returns(OfJjCommit)
		return made({ "--no-pager" }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfJjCommit)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.config_file(value)
		--: is(value, Place)
		--: returns(OfJjCommit)
		return made({ "--config-file", value.path }, { value })
	end
	M.commit = command
end

--: OfJjConfig = { is = "jj config", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfJjConfig, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfJjConfig)
		return { is = "jj config", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfJjConfig))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("jj", { "config" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfJjConfig)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfJjConfig)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfJjConfig)
		return made({ words.checked_text(value) }, {})
	end
	function command.help()
		--: returns(OfJjConfig)
		return made({ "--help" }, {})
	end
	function command.repository(value)
		--: is(value, String)
		--: returns(OfJjConfig)
		return made({ "--repository", words.checked_text(value) }, {  })
	end
	function command.ignore_working_copy()
		--: returns(OfJjConfig)
		return made({ "--ignore-working-copy" }, {})
	end
	function command.no_integrate_operation()
		--: returns(OfJjConfig)
		return made({ "--no-integrate-operation" }, {})
	end
	function command.ignore_immutable()
		--: returns(OfJjConfig)
		return made({ "--ignore-immutable" }, {})
	end
	function command.at_operation(value)
		--: is(value, String)
		--: returns(OfJjConfig)
		return made({ "--at-operation", words.checked_text(value) }, {  })
	end
	function command.debug()
		--: returns(OfJjConfig)
		return made({ "--debug" }, {})
	end
	function command.color(value)
		--: is(value, OneOf("always", "never", "debug", "auto"))
		--: returns(OfJjConfig)
		return made({ "--color", value }, {  })
	end
	function command.quiet()
		--: returns(OfJjConfig)
		return made({ "--quiet" }, {})
	end
	function command.no_pager()
		--: returns(OfJjConfig)
		return made({ "--no-pager" }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfJjConfig)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.config_file(value)
		--: is(value, Place)
		--: returns(OfJjConfig)
		return made({ "--config-file", value.path }, { value })
	end
	M.config = command
end

--: OfJjConfigEdit = { is = "jj config edit", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfJjConfigEdit, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfJjConfigEdit)
		return { is = "jj config edit", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfJjConfigEdit))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("jj", { "config", "edit" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfJjConfigEdit)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfJjConfigEdit)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfJjConfigEdit)
		return made({ words.checked_text(value) }, {})
	end
	function command.user()
		--: returns(OfJjConfigEdit)
		return made({ "--user" }, {})
	end
	function command.repo()
		--: returns(OfJjConfigEdit)
		return made({ "--repo" }, {})
	end
	function command.workspace()
		--: returns(OfJjConfigEdit)
		return made({ "--workspace" }, {})
	end
	function command.file(value)
		--: is(value, Place)
		--: returns(OfJjConfigEdit)
		return made({ "--file", value.path }, { value })
	end
	function command.help()
		--: returns(OfJjConfigEdit)
		return made({ "--help" }, {})
	end
	function command.repository(value)
		--: is(value, String)
		--: returns(OfJjConfigEdit)
		return made({ "--repository", words.checked_text(value) }, {  })
	end
	function command.ignore_working_copy()
		--: returns(OfJjConfigEdit)
		return made({ "--ignore-working-copy" }, {})
	end
	function command.no_integrate_operation()
		--: returns(OfJjConfigEdit)
		return made({ "--no-integrate-operation" }, {})
	end
	function command.ignore_immutable()
		--: returns(OfJjConfigEdit)
		return made({ "--ignore-immutable" }, {})
	end
	function command.at_operation(value)
		--: is(value, String)
		--: returns(OfJjConfigEdit)
		return made({ "--at-operation", words.checked_text(value) }, {  })
	end
	function command.debug()
		--: returns(OfJjConfigEdit)
		return made({ "--debug" }, {})
	end
	function command.color(value)
		--: is(value, OneOf("always", "never", "debug", "auto"))
		--: returns(OfJjConfigEdit)
		return made({ "--color", value }, {  })
	end
	function command.quiet()
		--: returns(OfJjConfigEdit)
		return made({ "--quiet" }, {})
	end
	function command.no_pager()
		--: returns(OfJjConfigEdit)
		return made({ "--no-pager" }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfJjConfigEdit)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.config_file(value)
		--: is(value, Place)
		--: returns(OfJjConfigEdit)
		return made({ "--config-file", value.path }, { value })
	end
	M.config_edit = command
end

--: OfJjConfigGc = { is = "jj config gc", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfJjConfigGc, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfJjConfigGc)
		return { is = "jj config gc", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfJjConfigGc))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("jj", { "config", "gc" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfJjConfigGc)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfJjConfigGc)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfJjConfigGc)
		return made({ words.checked_text(value) }, {})
	end
	function command.help()
		--: returns(OfJjConfigGc)
		return made({ "--help" }, {})
	end
	function command.repository(value)
		--: is(value, String)
		--: returns(OfJjConfigGc)
		return made({ "--repository", words.checked_text(value) }, {  })
	end
	function command.ignore_working_copy()
		--: returns(OfJjConfigGc)
		return made({ "--ignore-working-copy" }, {})
	end
	function command.no_integrate_operation()
		--: returns(OfJjConfigGc)
		return made({ "--no-integrate-operation" }, {})
	end
	function command.ignore_immutable()
		--: returns(OfJjConfigGc)
		return made({ "--ignore-immutable" }, {})
	end
	function command.at_operation(value)
		--: is(value, String)
		--: returns(OfJjConfigGc)
		return made({ "--at-operation", words.checked_text(value) }, {  })
	end
	function command.debug()
		--: returns(OfJjConfigGc)
		return made({ "--debug" }, {})
	end
	function command.color(value)
		--: is(value, OneOf("always", "never", "debug", "auto"))
		--: returns(OfJjConfigGc)
		return made({ "--color", value }, {  })
	end
	function command.quiet()
		--: returns(OfJjConfigGc)
		return made({ "--quiet" }, {})
	end
	function command.no_pager()
		--: returns(OfJjConfigGc)
		return made({ "--no-pager" }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfJjConfigGc)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.config_file(value)
		--: is(value, Place)
		--: returns(OfJjConfigGc)
		return made({ "--config-file", value.path }, { value })
	end
	M.config_gc = command
end

--: OfJjConfigGet = { is = "jj config get", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfJjConfigGet, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfJjConfigGet)
		return { is = "jj config get", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfJjConfigGet))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("jj", { "config", "get" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfJjConfigGet)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfJjConfigGet)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfJjConfigGet)
		return made({ words.checked_text(value) }, {})
	end
	function command.help()
		--: returns(OfJjConfigGet)
		return made({ "--help" }, {})
	end
	function command.repository(value)
		--: is(value, String)
		--: returns(OfJjConfigGet)
		return made({ "--repository", words.checked_text(value) }, {  })
	end
	function command.ignore_working_copy()
		--: returns(OfJjConfigGet)
		return made({ "--ignore-working-copy" }, {})
	end
	function command.no_integrate_operation()
		--: returns(OfJjConfigGet)
		return made({ "--no-integrate-operation" }, {})
	end
	function command.ignore_immutable()
		--: returns(OfJjConfigGet)
		return made({ "--ignore-immutable" }, {})
	end
	function command.at_operation(value)
		--: is(value, String)
		--: returns(OfJjConfigGet)
		return made({ "--at-operation", words.checked_text(value) }, {  })
	end
	function command.debug()
		--: returns(OfJjConfigGet)
		return made({ "--debug" }, {})
	end
	function command.color(value)
		--: is(value, OneOf("always", "never", "debug", "auto"))
		--: returns(OfJjConfigGet)
		return made({ "--color", value }, {  })
	end
	function command.quiet()
		--: returns(OfJjConfigGet)
		return made({ "--quiet" }, {})
	end
	function command.no_pager()
		--: returns(OfJjConfigGet)
		return made({ "--no-pager" }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfJjConfigGet)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.config_file(value)
		--: is(value, Place)
		--: returns(OfJjConfigGet)
		return made({ "--config-file", value.path }, { value })
	end
	M.config_get = command
end

--: OfJjConfigList = { is = "jj config list", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfJjConfigList, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfJjConfigList)
		return { is = "jj config list", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfJjConfigList))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("jj", { "config", "list" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfJjConfigList)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfJjConfigList)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfJjConfigList)
		return made({ words.checked_text(value) }, {})
	end
	function command.include_defaults()
		--: returns(OfJjConfigList)
		return made({ "--include-defaults" }, {})
	end
	function command.include_overridden()
		--: returns(OfJjConfigList)
		return made({ "--include-overridden" }, {})
	end
	function command.user()
		--: returns(OfJjConfigList)
		return made({ "--user" }, {})
	end
	function command.repo()
		--: returns(OfJjConfigList)
		return made({ "--repo" }, {})
	end
	function command.workspace()
		--: returns(OfJjConfigList)
		return made({ "--workspace" }, {})
	end
	function command.template(value)
		--: is(value, String)
		--: returns(OfJjConfigList)
		return made({ "--template", words.checked_text(value) }, {  })
	end
	function command.help()
		--: returns(OfJjConfigList)
		return made({ "--help" }, {})
	end
	function command.repository(value)
		--: is(value, String)
		--: returns(OfJjConfigList)
		return made({ "--repository", words.checked_text(value) }, {  })
	end
	function command.ignore_working_copy()
		--: returns(OfJjConfigList)
		return made({ "--ignore-working-copy" }, {})
	end
	function command.no_integrate_operation()
		--: returns(OfJjConfigList)
		return made({ "--no-integrate-operation" }, {})
	end
	function command.ignore_immutable()
		--: returns(OfJjConfigList)
		return made({ "--ignore-immutable" }, {})
	end
	function command.at_operation(value)
		--: is(value, String)
		--: returns(OfJjConfigList)
		return made({ "--at-operation", words.checked_text(value) }, {  })
	end
	function command.debug()
		--: returns(OfJjConfigList)
		return made({ "--debug" }, {})
	end
	function command.color(value)
		--: is(value, OneOf("always", "never", "debug", "auto"))
		--: returns(OfJjConfigList)
		return made({ "--color", value }, {  })
	end
	function command.quiet()
		--: returns(OfJjConfigList)
		return made({ "--quiet" }, {})
	end
	function command.no_pager()
		--: returns(OfJjConfigList)
		return made({ "--no-pager" }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfJjConfigList)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.config_file(value)
		--: is(value, Place)
		--: returns(OfJjConfigList)
		return made({ "--config-file", value.path }, { value })
	end
	M.config_list = command
end

--: OfJjConfigPath = { is = "jj config path", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfJjConfigPath, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfJjConfigPath)
		return { is = "jj config path", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfJjConfigPath))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("jj", { "config", "path" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfJjConfigPath)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfJjConfigPath)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfJjConfigPath)
		return made({ words.checked_text(value) }, {})
	end
	function command.user()
		--: returns(OfJjConfigPath)
		return made({ "--user" }, {})
	end
	function command.repo()
		--: returns(OfJjConfigPath)
		return made({ "--repo" }, {})
	end
	function command.workspace()
		--: returns(OfJjConfigPath)
		return made({ "--workspace" }, {})
	end
	function command.help()
		--: returns(OfJjConfigPath)
		return made({ "--help" }, {})
	end
	function command.repository(value)
		--: is(value, String)
		--: returns(OfJjConfigPath)
		return made({ "--repository", words.checked_text(value) }, {  })
	end
	function command.ignore_working_copy()
		--: returns(OfJjConfigPath)
		return made({ "--ignore-working-copy" }, {})
	end
	function command.no_integrate_operation()
		--: returns(OfJjConfigPath)
		return made({ "--no-integrate-operation" }, {})
	end
	function command.ignore_immutable()
		--: returns(OfJjConfigPath)
		return made({ "--ignore-immutable" }, {})
	end
	function command.at_operation(value)
		--: is(value, String)
		--: returns(OfJjConfigPath)
		return made({ "--at-operation", words.checked_text(value) }, {  })
	end
	function command.debug()
		--: returns(OfJjConfigPath)
		return made({ "--debug" }, {})
	end
	function command.color(value)
		--: is(value, OneOf("always", "never", "debug", "auto"))
		--: returns(OfJjConfigPath)
		return made({ "--color", value }, {  })
	end
	function command.quiet()
		--: returns(OfJjConfigPath)
		return made({ "--quiet" }, {})
	end
	function command.no_pager()
		--: returns(OfJjConfigPath)
		return made({ "--no-pager" }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfJjConfigPath)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.config_file(value)
		--: is(value, Place)
		--: returns(OfJjConfigPath)
		return made({ "--config-file", value.path }, { value })
	end
	M.config_path = command
end

--: OfJjConfigSet = { is = "jj config set", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfJjConfigSet, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfJjConfigSet)
		return { is = "jj config set", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfJjConfigSet))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("jj", { "config", "set" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfJjConfigSet)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfJjConfigSet)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfJjConfigSet)
		return made({ words.checked_text(value) }, {})
	end
	function command.user()
		--: returns(OfJjConfigSet)
		return made({ "--user" }, {})
	end
	function command.repo()
		--: returns(OfJjConfigSet)
		return made({ "--repo" }, {})
	end
	function command.workspace()
		--: returns(OfJjConfigSet)
		return made({ "--workspace" }, {})
	end
	function command.file(value)
		--: is(value, Place)
		--: returns(OfJjConfigSet)
		return made({ "--file", value.path }, { value })
	end
	function command.help()
		--: returns(OfJjConfigSet)
		return made({ "--help" }, {})
	end
	function command.repository(value)
		--: is(value, String)
		--: returns(OfJjConfigSet)
		return made({ "--repository", words.checked_text(value) }, {  })
	end
	function command.ignore_working_copy()
		--: returns(OfJjConfigSet)
		return made({ "--ignore-working-copy" }, {})
	end
	function command.no_integrate_operation()
		--: returns(OfJjConfigSet)
		return made({ "--no-integrate-operation" }, {})
	end
	function command.ignore_immutable()
		--: returns(OfJjConfigSet)
		return made({ "--ignore-immutable" }, {})
	end
	function command.at_operation(value)
		--: is(value, String)
		--: returns(OfJjConfigSet)
		return made({ "--at-operation", words.checked_text(value) }, {  })
	end
	function command.debug()
		--: returns(OfJjConfigSet)
		return made({ "--debug" }, {})
	end
	function command.color(value)
		--: is(value, OneOf("always", "never", "debug", "auto"))
		--: returns(OfJjConfigSet)
		return made({ "--color", value }, {  })
	end
	function command.quiet()
		--: returns(OfJjConfigSet)
		return made({ "--quiet" }, {})
	end
	function command.no_pager()
		--: returns(OfJjConfigSet)
		return made({ "--no-pager" }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfJjConfigSet)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.config_file(value)
		--: is(value, Place)
		--: returns(OfJjConfigSet)
		return made({ "--config-file", value.path }, { value })
	end
	M.config_set = command
end

--: OfJjConfigUnset = { is = "jj config unset", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfJjConfigUnset, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfJjConfigUnset)
		return { is = "jj config unset", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfJjConfigUnset))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("jj", { "config", "unset" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfJjConfigUnset)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfJjConfigUnset)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfJjConfigUnset)
		return made({ words.checked_text(value) }, {})
	end
	function command.user()
		--: returns(OfJjConfigUnset)
		return made({ "--user" }, {})
	end
	function command.repo()
		--: returns(OfJjConfigUnset)
		return made({ "--repo" }, {})
	end
	function command.workspace()
		--: returns(OfJjConfigUnset)
		return made({ "--workspace" }, {})
	end
	function command.file(value)
		--: is(value, Place)
		--: returns(OfJjConfigUnset)
		return made({ "--file", value.path }, { value })
	end
	function command.help()
		--: returns(OfJjConfigUnset)
		return made({ "--help" }, {})
	end
	function command.repository(value)
		--: is(value, String)
		--: returns(OfJjConfigUnset)
		return made({ "--repository", words.checked_text(value) }, {  })
	end
	function command.ignore_working_copy()
		--: returns(OfJjConfigUnset)
		return made({ "--ignore-working-copy" }, {})
	end
	function command.no_integrate_operation()
		--: returns(OfJjConfigUnset)
		return made({ "--no-integrate-operation" }, {})
	end
	function command.ignore_immutable()
		--: returns(OfJjConfigUnset)
		return made({ "--ignore-immutable" }, {})
	end
	function command.at_operation(value)
		--: is(value, String)
		--: returns(OfJjConfigUnset)
		return made({ "--at-operation", words.checked_text(value) }, {  })
	end
	function command.debug()
		--: returns(OfJjConfigUnset)
		return made({ "--debug" }, {})
	end
	function command.color(value)
		--: is(value, OneOf("always", "never", "debug", "auto"))
		--: returns(OfJjConfigUnset)
		return made({ "--color", value }, {  })
	end
	function command.quiet()
		--: returns(OfJjConfigUnset)
		return made({ "--quiet" }, {})
	end
	function command.no_pager()
		--: returns(OfJjConfigUnset)
		return made({ "--no-pager" }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfJjConfigUnset)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.config_file(value)
		--: is(value, Place)
		--: returns(OfJjConfigUnset)
		return made({ "--config-file", value.path }, { value })
	end
	M.config_unset = command
end

--: OfJjConverge = { is = "jj converge", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfJjConverge, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfJjConverge)
		return { is = "jj converge", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfJjConverge))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("jj", { "converge" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfJjConverge)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfJjConverge)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfJjConverge)
		return made({ words.checked_text(value) }, {})
	end
	function command.revision(value)
		--: is(value, String)
		--: returns(OfJjConverge)
		return made({ "--revision", words.checked_text(value) }, {  })
	end
	function command.no_interactive()
		--: returns(OfJjConverge)
		return made({ "--no-interactive" }, {})
	end
	function command.help()
		--: returns(OfJjConverge)
		return made({ "--help" }, {})
	end
	function command.repository(value)
		--: is(value, String)
		--: returns(OfJjConverge)
		return made({ "--repository", words.checked_text(value) }, {  })
	end
	function command.ignore_working_copy()
		--: returns(OfJjConverge)
		return made({ "--ignore-working-copy" }, {})
	end
	function command.no_integrate_operation()
		--: returns(OfJjConverge)
		return made({ "--no-integrate-operation" }, {})
	end
	function command.ignore_immutable()
		--: returns(OfJjConverge)
		return made({ "--ignore-immutable" }, {})
	end
	function command.at_operation(value)
		--: is(value, String)
		--: returns(OfJjConverge)
		return made({ "--at-operation", words.checked_text(value) }, {  })
	end
	function command.debug()
		--: returns(OfJjConverge)
		return made({ "--debug" }, {})
	end
	function command.color(value)
		--: is(value, OneOf("always", "never", "debug", "auto"))
		--: returns(OfJjConverge)
		return made({ "--color", value }, {  })
	end
	function command.quiet()
		--: returns(OfJjConverge)
		return made({ "--quiet" }, {})
	end
	function command.no_pager()
		--: returns(OfJjConverge)
		return made({ "--no-pager" }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfJjConverge)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.config_file(value)
		--: is(value, Place)
		--: returns(OfJjConverge)
		return made({ "--config-file", value.path }, { value })
	end
	M.converge = command
end

--: OfJjDescribe = { is = "jj describe", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfJjDescribe, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfJjDescribe)
		return { is = "jj describe", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfJjDescribe))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("jj", { "describe" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfJjDescribe)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfJjDescribe)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfJjDescribe)
		return made({ words.checked_text(value) }, {})
	end
	function command.message(value)
		--: is(value, String)
		--: returns(OfJjDescribe)
		return made({ "--message", words.checked_text(value) }, {  })
	end
	function command.stdin()
		--: returns(OfJjDescribe)
		return made({ "--stdin" }, {})
	end
	function command.editor()
		--: returns(OfJjDescribe)
		return made({ "--editor" }, {})
	end
	function command.help()
		--: returns(OfJjDescribe)
		return made({ "--help" }, {})
	end
	function command.repository(value)
		--: is(value, String)
		--: returns(OfJjDescribe)
		return made({ "--repository", words.checked_text(value) }, {  })
	end
	function command.ignore_working_copy()
		--: returns(OfJjDescribe)
		return made({ "--ignore-working-copy" }, {})
	end
	function command.no_integrate_operation()
		--: returns(OfJjDescribe)
		return made({ "--no-integrate-operation" }, {})
	end
	function command.ignore_immutable()
		--: returns(OfJjDescribe)
		return made({ "--ignore-immutable" }, {})
	end
	function command.at_operation(value)
		--: is(value, String)
		--: returns(OfJjDescribe)
		return made({ "--at-operation", words.checked_text(value) }, {  })
	end
	function command.debug()
		--: returns(OfJjDescribe)
		return made({ "--debug" }, {})
	end
	function command.color(value)
		--: is(value, OneOf("always", "never", "debug", "auto"))
		--: returns(OfJjDescribe)
		return made({ "--color", value }, {  })
	end
	function command.quiet()
		--: returns(OfJjDescribe)
		return made({ "--quiet" }, {})
	end
	function command.no_pager()
		--: returns(OfJjDescribe)
		return made({ "--no-pager" }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfJjDescribe)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.config_file(value)
		--: is(value, Place)
		--: returns(OfJjDescribe)
		return made({ "--config-file", value.path }, { value })
	end
	M.describe = command
end

--: OfJjDiff = { is = "jj diff", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfJjDiff, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfJjDiff)
		return { is = "jj diff", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfJjDiff))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("jj", { "diff" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfJjDiff)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfJjDiff)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfJjDiff)
		return made({ words.checked_text(value) }, {})
	end
	function command.revisions(value)
		--: is(value, String)
		--: returns(OfJjDiff)
		return made({ "--revisions", words.checked_text(value) }, {  })
	end
	function command.from(value)
		--: is(value, String)
		--: returns(OfJjDiff)
		return made({ "--from", words.checked_text(value) }, {  })
	end
	function command.to(value)
		--: is(value, String)
		--: returns(OfJjDiff)
		return made({ "--to", words.checked_text(value) }, {  })
	end
	function command.help()
		--: returns(OfJjDiff)
		return made({ "--help" }, {})
	end
	function command.template(value)
		--: is(value, String)
		--: returns(OfJjDiff)
		return made({ "--template", words.checked_text(value) }, {  })
	end
	function command.summary()
		--: returns(OfJjDiff)
		return made({ "--summary" }, {})
	end
	function command.stat()
		--: returns(OfJjDiff)
		return made({ "--stat" }, {})
	end
	function command.types()
		--: returns(OfJjDiff)
		return made({ "--types" }, {})
	end
	function command.name_only()
		--: returns(OfJjDiff)
		return made({ "--name-only" }, {})
	end
	function command.e(value)
		--: is(value, String)
		--: returns(OfJjDiff)
		return made({ "-e" .. words.checked_text(value) }, {  })
	end
	function command.git()
		--: returns(OfJjDiff)
		return made({ "--git" }, {})
	end
	function command.color_words()
		--: returns(OfJjDiff)
		return made({ "--color-words" }, {})
	end
	function command.tool(value)
		--: is(value, String)
		--: returns(OfJjDiff)
		return made({ "--tool", words.checked_text(value) }, {  })
	end
	function command.context(value)
		--: is(value, String)
		--: returns(OfJjDiff)
		return made({ "--context", words.checked_text(value) }, {  })
	end
	function command.ignore_all_space()
		--: returns(OfJjDiff)
		return made({ "--ignore-all-space" }, {})
	end
	function command.ignore_space_change()
		--: returns(OfJjDiff)
		return made({ "--ignore-space-change" }, {})
	end
	function command.repository(value)
		--: is(value, String)
		--: returns(OfJjDiff)
		return made({ "--repository", words.checked_text(value) }, {  })
	end
	function command.ignore_working_copy()
		--: returns(OfJjDiff)
		return made({ "--ignore-working-copy" }, {})
	end
	function command.no_integrate_operation()
		--: returns(OfJjDiff)
		return made({ "--no-integrate-operation" }, {})
	end
	function command.ignore_immutable()
		--: returns(OfJjDiff)
		return made({ "--ignore-immutable" }, {})
	end
	function command.at_operation(value)
		--: is(value, String)
		--: returns(OfJjDiff)
		return made({ "--at-operation", words.checked_text(value) }, {  })
	end
	function command.debug()
		--: returns(OfJjDiff)
		return made({ "--debug" }, {})
	end
	function command.color(value)
		--: is(value, OneOf("always", "never", "debug", "auto"))
		--: returns(OfJjDiff)
		return made({ "--color", value }, {  })
	end
	function command.quiet()
		--: returns(OfJjDiff)
		return made({ "--quiet" }, {})
	end
	function command.no_pager()
		--: returns(OfJjDiff)
		return made({ "--no-pager" }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfJjDiff)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.config_file(value)
		--: is(value, Place)
		--: returns(OfJjDiff)
		return made({ "--config-file", value.path }, { value })
	end
	M.diff = command
end

--: OfJjDiffedit = { is = "jj diffedit", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfJjDiffedit, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfJjDiffedit)
		return { is = "jj diffedit", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfJjDiffedit))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("jj", { "diffedit" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfJjDiffedit)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfJjDiffedit)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfJjDiffedit)
		return made({ words.checked_text(value) }, {})
	end
	function command.revision(value)
		--: is(value, String)
		--: returns(OfJjDiffedit)
		return made({ "--revision", words.checked_text(value) }, {  })
	end
	function command.from(value)
		--: is(value, String)
		--: returns(OfJjDiffedit)
		return made({ "--from", words.checked_text(value) }, {  })
	end
	function command.to(value)
		--: is(value, String)
		--: returns(OfJjDiffedit)
		return made({ "--to", words.checked_text(value) }, {  })
	end
	function command.tool(value)
		--: is(value, String)
		--: returns(OfJjDiffedit)
		return made({ "--tool", words.checked_text(value) }, {  })
	end
	function command.restore_descendants()
		--: returns(OfJjDiffedit)
		return made({ "--restore-descendants" }, {})
	end
	function command.help()
		--: returns(OfJjDiffedit)
		return made({ "--help" }, {})
	end
	function command.repository(value)
		--: is(value, String)
		--: returns(OfJjDiffedit)
		return made({ "--repository", words.checked_text(value) }, {  })
	end
	function command.ignore_working_copy()
		--: returns(OfJjDiffedit)
		return made({ "--ignore-working-copy" }, {})
	end
	function command.no_integrate_operation()
		--: returns(OfJjDiffedit)
		return made({ "--no-integrate-operation" }, {})
	end
	function command.ignore_immutable()
		--: returns(OfJjDiffedit)
		return made({ "--ignore-immutable" }, {})
	end
	function command.at_operation(value)
		--: is(value, String)
		--: returns(OfJjDiffedit)
		return made({ "--at-operation", words.checked_text(value) }, {  })
	end
	function command.debug()
		--: returns(OfJjDiffedit)
		return made({ "--debug" }, {})
	end
	function command.color(value)
		--: is(value, OneOf("always", "never", "debug", "auto"))
		--: returns(OfJjDiffedit)
		return made({ "--color", value }, {  })
	end
	function command.quiet()
		--: returns(OfJjDiffedit)
		return made({ "--quiet" }, {})
	end
	function command.no_pager()
		--: returns(OfJjDiffedit)
		return made({ "--no-pager" }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfJjDiffedit)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.config_file(value)
		--: is(value, Place)
		--: returns(OfJjDiffedit)
		return made({ "--config-file", value.path }, { value })
	end
	M.diffedit = command
end

--: OfJjDuplicate = { is = "jj duplicate", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfJjDuplicate, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfJjDuplicate)
		return { is = "jj duplicate", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfJjDuplicate))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("jj", { "duplicate" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfJjDuplicate)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfJjDuplicate)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfJjDuplicate)
		return made({ words.checked_text(value) }, {})
	end
	function command.onto(value)
		--: is(value, String)
		--: returns(OfJjDuplicate)
		return made({ "--onto", words.checked_text(value) }, {  })
	end
	function command.insert_after(value)
		--: is(value, String)
		--: returns(OfJjDuplicate)
		return made({ "--insert-after", words.checked_text(value) }, {  })
	end
	function command.insert_before(value)
		--: is(value, String)
		--: returns(OfJjDuplicate)
		return made({ "--insert-before", words.checked_text(value) }, {  })
	end
	function command.help()
		--: returns(OfJjDuplicate)
		return made({ "--help" }, {})
	end
	function command.repository(value)
		--: is(value, String)
		--: returns(OfJjDuplicate)
		return made({ "--repository", words.checked_text(value) }, {  })
	end
	function command.ignore_working_copy()
		--: returns(OfJjDuplicate)
		return made({ "--ignore-working-copy" }, {})
	end
	function command.no_integrate_operation()
		--: returns(OfJjDuplicate)
		return made({ "--no-integrate-operation" }, {})
	end
	function command.ignore_immutable()
		--: returns(OfJjDuplicate)
		return made({ "--ignore-immutable" }, {})
	end
	function command.at_operation(value)
		--: is(value, String)
		--: returns(OfJjDuplicate)
		return made({ "--at-operation", words.checked_text(value) }, {  })
	end
	function command.debug()
		--: returns(OfJjDuplicate)
		return made({ "--debug" }, {})
	end
	function command.color(value)
		--: is(value, OneOf("always", "never", "debug", "auto"))
		--: returns(OfJjDuplicate)
		return made({ "--color", value }, {  })
	end
	function command.quiet()
		--: returns(OfJjDuplicate)
		return made({ "--quiet" }, {})
	end
	function command.no_pager()
		--: returns(OfJjDuplicate)
		return made({ "--no-pager" }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfJjDuplicate)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.config_file(value)
		--: is(value, Place)
		--: returns(OfJjDuplicate)
		return made({ "--config-file", value.path }, { value })
	end
	M.duplicate = command
end

--: OfJjEdit = { is = "jj edit", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfJjEdit, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfJjEdit)
		return { is = "jj edit", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfJjEdit))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("jj", { "edit" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfJjEdit)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfJjEdit)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfJjEdit)
		return made({ words.checked_text(value) }, {})
	end
	function command.help()
		--: returns(OfJjEdit)
		return made({ "--help" }, {})
	end
	function command.repository(value)
		--: is(value, String)
		--: returns(OfJjEdit)
		return made({ "--repository", words.checked_text(value) }, {  })
	end
	function command.ignore_working_copy()
		--: returns(OfJjEdit)
		return made({ "--ignore-working-copy" }, {})
	end
	function command.no_integrate_operation()
		--: returns(OfJjEdit)
		return made({ "--no-integrate-operation" }, {})
	end
	function command.ignore_immutable()
		--: returns(OfJjEdit)
		return made({ "--ignore-immutable" }, {})
	end
	function command.at_operation(value)
		--: is(value, String)
		--: returns(OfJjEdit)
		return made({ "--at-operation", words.checked_text(value) }, {  })
	end
	function command.debug()
		--: returns(OfJjEdit)
		return made({ "--debug" }, {})
	end
	function command.color(value)
		--: is(value, OneOf("always", "never", "debug", "auto"))
		--: returns(OfJjEdit)
		return made({ "--color", value }, {  })
	end
	function command.quiet()
		--: returns(OfJjEdit)
		return made({ "--quiet" }, {})
	end
	function command.no_pager()
		--: returns(OfJjEdit)
		return made({ "--no-pager" }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfJjEdit)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.config_file(value)
		--: is(value, Place)
		--: returns(OfJjEdit)
		return made({ "--config-file", value.path }, { value })
	end
	M.edit = command
end

--: OfJjEvolog = { is = "jj evolog", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfJjEvolog, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfJjEvolog)
		return { is = "jj evolog", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfJjEvolog))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("jj", { "evolog" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfJjEvolog)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfJjEvolog)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfJjEvolog)
		return made({ words.checked_text(value) }, {})
	end
	function command.revisions(value)
		--: is(value, String)
		--: returns(OfJjEvolog)
		return made({ "--revisions", words.checked_text(value) }, {  })
	end
	function command.limit(value)
		--: is(value, String)
		--: returns(OfJjEvolog)
		return made({ "--limit", words.checked_text(value) }, {  })
	end
	function command.reversed()
		--: returns(OfJjEvolog)
		return made({ "--reversed" }, {})
	end
	function command.no_graph()
		--: returns(OfJjEvolog)
		return made({ "--no-graph" }, {})
	end
	function command.template(value)
		--: is(value, String)
		--: returns(OfJjEvolog)
		return made({ "--template", words.checked_text(value) }, {  })
	end
	function command.patch()
		--: returns(OfJjEvolog)
		return made({ "--patch" }, {})
	end
	function command.help()
		--: returns(OfJjEvolog)
		return made({ "--help" }, {})
	end
	function command.summary()
		--: returns(OfJjEvolog)
		return made({ "--summary" }, {})
	end
	function command.stat()
		--: returns(OfJjEvolog)
		return made({ "--stat" }, {})
	end
	function command.types()
		--: returns(OfJjEvolog)
		return made({ "--types" }, {})
	end
	function command.name_only()
		--: returns(OfJjEvolog)
		return made({ "--name-only" }, {})
	end
	function command.e(value)
		--: is(value, String)
		--: returns(OfJjEvolog)
		return made({ "-e" .. words.checked_text(value) }, {  })
	end
	function command.git()
		--: returns(OfJjEvolog)
		return made({ "--git" }, {})
	end
	function command.color_words()
		--: returns(OfJjEvolog)
		return made({ "--color-words" }, {})
	end
	function command.tool(value)
		--: is(value, String)
		--: returns(OfJjEvolog)
		return made({ "--tool", words.checked_text(value) }, {  })
	end
	function command.context(value)
		--: is(value, String)
		--: returns(OfJjEvolog)
		return made({ "--context", words.checked_text(value) }, {  })
	end
	function command.ignore_all_space()
		--: returns(OfJjEvolog)
		return made({ "--ignore-all-space" }, {})
	end
	function command.ignore_space_change()
		--: returns(OfJjEvolog)
		return made({ "--ignore-space-change" }, {})
	end
	function command.repository(value)
		--: is(value, String)
		--: returns(OfJjEvolog)
		return made({ "--repository", words.checked_text(value) }, {  })
	end
	function command.ignore_working_copy()
		--: returns(OfJjEvolog)
		return made({ "--ignore-working-copy" }, {})
	end
	function command.no_integrate_operation()
		--: returns(OfJjEvolog)
		return made({ "--no-integrate-operation" }, {})
	end
	function command.ignore_immutable()
		--: returns(OfJjEvolog)
		return made({ "--ignore-immutable" }, {})
	end
	function command.at_operation(value)
		--: is(value, String)
		--: returns(OfJjEvolog)
		return made({ "--at-operation", words.checked_text(value) }, {  })
	end
	function command.debug()
		--: returns(OfJjEvolog)
		return made({ "--debug" }, {})
	end
	function command.color(value)
		--: is(value, OneOf("always", "never", "debug", "auto"))
		--: returns(OfJjEvolog)
		return made({ "--color", value }, {  })
	end
	function command.quiet()
		--: returns(OfJjEvolog)
		return made({ "--quiet" }, {})
	end
	function command.no_pager()
		--: returns(OfJjEvolog)
		return made({ "--no-pager" }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfJjEvolog)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.config_file(value)
		--: is(value, Place)
		--: returns(OfJjEvolog)
		return made({ "--config-file", value.path }, { value })
	end
	M.evolog = command
end

--: OfJjFile = { is = "jj file", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfJjFile, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfJjFile)
		return { is = "jj file", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfJjFile))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("jj", { "file" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfJjFile)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfJjFile)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfJjFile)
		return made({ words.checked_text(value) }, {})
	end
	function command.help()
		--: returns(OfJjFile)
		return made({ "--help" }, {})
	end
	function command.repository(value)
		--: is(value, String)
		--: returns(OfJjFile)
		return made({ "--repository", words.checked_text(value) }, {  })
	end
	function command.ignore_working_copy()
		--: returns(OfJjFile)
		return made({ "--ignore-working-copy" }, {})
	end
	function command.no_integrate_operation()
		--: returns(OfJjFile)
		return made({ "--no-integrate-operation" }, {})
	end
	function command.ignore_immutable()
		--: returns(OfJjFile)
		return made({ "--ignore-immutable" }, {})
	end
	function command.at_operation(value)
		--: is(value, String)
		--: returns(OfJjFile)
		return made({ "--at-operation", words.checked_text(value) }, {  })
	end
	function command.debug()
		--: returns(OfJjFile)
		return made({ "--debug" }, {})
	end
	function command.color(value)
		--: is(value, OneOf("always", "never", "debug", "auto"))
		--: returns(OfJjFile)
		return made({ "--color", value }, {  })
	end
	function command.quiet()
		--: returns(OfJjFile)
		return made({ "--quiet" }, {})
	end
	function command.no_pager()
		--: returns(OfJjFile)
		return made({ "--no-pager" }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfJjFile)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.config_file(value)
		--: is(value, Place)
		--: returns(OfJjFile)
		return made({ "--config-file", value.path }, { value })
	end
	M.file = command
end

--: OfJjFileAnnotate = { is = "jj file annotate", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfJjFileAnnotate, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfJjFileAnnotate)
		return { is = "jj file annotate", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfJjFileAnnotate))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("jj", { "file", "annotate" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfJjFileAnnotate)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfJjFileAnnotate)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfJjFileAnnotate)
		return made({ words.checked_text(value) }, {})
	end
	function command.revision(value)
		--: is(value, String)
		--: returns(OfJjFileAnnotate)
		return made({ "--revision", words.checked_text(value) }, {  })
	end
	function command.template(value)
		--: is(value, String)
		--: returns(OfJjFileAnnotate)
		return made({ "--template", words.checked_text(value) }, {  })
	end
	function command.help()
		--: returns(OfJjFileAnnotate)
		return made({ "--help" }, {})
	end
	function command.repository(value)
		--: is(value, String)
		--: returns(OfJjFileAnnotate)
		return made({ "--repository", words.checked_text(value) }, {  })
	end
	function command.ignore_working_copy()
		--: returns(OfJjFileAnnotate)
		return made({ "--ignore-working-copy" }, {})
	end
	function command.no_integrate_operation()
		--: returns(OfJjFileAnnotate)
		return made({ "--no-integrate-operation" }, {})
	end
	function command.ignore_immutable()
		--: returns(OfJjFileAnnotate)
		return made({ "--ignore-immutable" }, {})
	end
	function command.at_operation(value)
		--: is(value, String)
		--: returns(OfJjFileAnnotate)
		return made({ "--at-operation", words.checked_text(value) }, {  })
	end
	function command.debug()
		--: returns(OfJjFileAnnotate)
		return made({ "--debug" }, {})
	end
	function command.color(value)
		--: is(value, OneOf("always", "never", "debug", "auto"))
		--: returns(OfJjFileAnnotate)
		return made({ "--color", value }, {  })
	end
	function command.quiet()
		--: returns(OfJjFileAnnotate)
		return made({ "--quiet" }, {})
	end
	function command.no_pager()
		--: returns(OfJjFileAnnotate)
		return made({ "--no-pager" }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfJjFileAnnotate)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.config_file(value)
		--: is(value, Place)
		--: returns(OfJjFileAnnotate)
		return made({ "--config-file", value.path }, { value })
	end
	M.file_annotate = command
end

--: OfJjFileChmod = { is = "jj file chmod", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfJjFileChmod, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfJjFileChmod)
		return { is = "jj file chmod", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfJjFileChmod))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("jj", { "file", "chmod" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfJjFileChmod)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfJjFileChmod)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfJjFileChmod)
		return made({ words.checked_text(value) }, {})
	end
	function command.revision(value)
		--: is(value, String)
		--: returns(OfJjFileChmod)
		return made({ "--revision", words.checked_text(value) }, {  })
	end
	function command.help()
		--: returns(OfJjFileChmod)
		return made({ "--help" }, {})
	end
	function command.repository(value)
		--: is(value, String)
		--: returns(OfJjFileChmod)
		return made({ "--repository", words.checked_text(value) }, {  })
	end
	function command.ignore_working_copy()
		--: returns(OfJjFileChmod)
		return made({ "--ignore-working-copy" }, {})
	end
	function command.no_integrate_operation()
		--: returns(OfJjFileChmod)
		return made({ "--no-integrate-operation" }, {})
	end
	function command.ignore_immutable()
		--: returns(OfJjFileChmod)
		return made({ "--ignore-immutable" }, {})
	end
	function command.at_operation(value)
		--: is(value, String)
		--: returns(OfJjFileChmod)
		return made({ "--at-operation", words.checked_text(value) }, {  })
	end
	function command.debug()
		--: returns(OfJjFileChmod)
		return made({ "--debug" }, {})
	end
	function command.color(value)
		--: is(value, OneOf("always", "never", "debug", "auto"))
		--: returns(OfJjFileChmod)
		return made({ "--color", value }, {  })
	end
	function command.quiet()
		--: returns(OfJjFileChmod)
		return made({ "--quiet" }, {})
	end
	function command.no_pager()
		--: returns(OfJjFileChmod)
		return made({ "--no-pager" }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfJjFileChmod)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.config_file(value)
		--: is(value, Place)
		--: returns(OfJjFileChmod)
		return made({ "--config-file", value.path }, { value })
	end
	M.file_chmod = command
end

--: OfJjFileDelete = { is = "jj file delete", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfJjFileDelete, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfJjFileDelete)
		return { is = "jj file delete", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfJjFileDelete))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("jj", { "file", "delete" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfJjFileDelete)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfJjFileDelete)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfJjFileDelete)
		return made({ words.checked_text(value) }, {})
	end
	function command.revision(value)
		--: is(value, String)
		--: returns(OfJjFileDelete)
		return made({ "--revision", words.checked_text(value) }, {  })
	end
	function command.restore_descendants()
		--: returns(OfJjFileDelete)
		return made({ "--restore-descendants" }, {})
	end
	function command.help()
		--: returns(OfJjFileDelete)
		return made({ "--help" }, {})
	end
	function command.repository(value)
		--: is(value, String)
		--: returns(OfJjFileDelete)
		return made({ "--repository", words.checked_text(value) }, {  })
	end
	function command.ignore_working_copy()
		--: returns(OfJjFileDelete)
		return made({ "--ignore-working-copy" }, {})
	end
	function command.no_integrate_operation()
		--: returns(OfJjFileDelete)
		return made({ "--no-integrate-operation" }, {})
	end
	function command.ignore_immutable()
		--: returns(OfJjFileDelete)
		return made({ "--ignore-immutable" }, {})
	end
	function command.at_operation(value)
		--: is(value, String)
		--: returns(OfJjFileDelete)
		return made({ "--at-operation", words.checked_text(value) }, {  })
	end
	function command.debug()
		--: returns(OfJjFileDelete)
		return made({ "--debug" }, {})
	end
	function command.color(value)
		--: is(value, OneOf("always", "never", "debug", "auto"))
		--: returns(OfJjFileDelete)
		return made({ "--color", value }, {  })
	end
	function command.quiet()
		--: returns(OfJjFileDelete)
		return made({ "--quiet" }, {})
	end
	function command.no_pager()
		--: returns(OfJjFileDelete)
		return made({ "--no-pager" }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfJjFileDelete)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.config_file(value)
		--: is(value, Place)
		--: returns(OfJjFileDelete)
		return made({ "--config-file", value.path }, { value })
	end
	M.file_delete = command
end

--: OfJjFileEdit = { is = "jj file edit", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfJjFileEdit, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfJjFileEdit)
		return { is = "jj file edit", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfJjFileEdit))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("jj", { "file", "edit" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfJjFileEdit)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfJjFileEdit)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfJjFileEdit)
		return made({ words.checked_text(value) }, {})
	end
	function command.revision(value)
		--: is(value, String)
		--: returns(OfJjFileEdit)
		return made({ "--revision", words.checked_text(value) }, {  })
	end
	function command.restore_descendants()
		--: returns(OfJjFileEdit)
		return made({ "--restore-descendants" }, {})
	end
	function command.help()
		--: returns(OfJjFileEdit)
		return made({ "--help" }, {})
	end
	function command.repository(value)
		--: is(value, String)
		--: returns(OfJjFileEdit)
		return made({ "--repository", words.checked_text(value) }, {  })
	end
	function command.ignore_working_copy()
		--: returns(OfJjFileEdit)
		return made({ "--ignore-working-copy" }, {})
	end
	function command.no_integrate_operation()
		--: returns(OfJjFileEdit)
		return made({ "--no-integrate-operation" }, {})
	end
	function command.ignore_immutable()
		--: returns(OfJjFileEdit)
		return made({ "--ignore-immutable" }, {})
	end
	function command.at_operation(value)
		--: is(value, String)
		--: returns(OfJjFileEdit)
		return made({ "--at-operation", words.checked_text(value) }, {  })
	end
	function command.debug()
		--: returns(OfJjFileEdit)
		return made({ "--debug" }, {})
	end
	function command.color(value)
		--: is(value, OneOf("always", "never", "debug", "auto"))
		--: returns(OfJjFileEdit)
		return made({ "--color", value }, {  })
	end
	function command.quiet()
		--: returns(OfJjFileEdit)
		return made({ "--quiet" }, {})
	end
	function command.no_pager()
		--: returns(OfJjFileEdit)
		return made({ "--no-pager" }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfJjFileEdit)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.config_file(value)
		--: is(value, Place)
		--: returns(OfJjFileEdit)
		return made({ "--config-file", value.path }, { value })
	end
	M.file_edit = command
end

--: OfJjFileList = { is = "jj file list", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfJjFileList, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfJjFileList)
		return { is = "jj file list", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfJjFileList))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("jj", { "file", "list" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfJjFileList)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfJjFileList)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfJjFileList)
		return made({ words.checked_text(value) }, {})
	end
	function command.revision(value)
		--: is(value, String)
		--: returns(OfJjFileList)
		return made({ "--revision", words.checked_text(value) }, {  })
	end
	function command.template(value)
		--: is(value, String)
		--: returns(OfJjFileList)
		return made({ "--template", words.checked_text(value) }, {  })
	end
	function command.help()
		--: returns(OfJjFileList)
		return made({ "--help" }, {})
	end
	function command.repository(value)
		--: is(value, String)
		--: returns(OfJjFileList)
		return made({ "--repository", words.checked_text(value) }, {  })
	end
	function command.ignore_working_copy()
		--: returns(OfJjFileList)
		return made({ "--ignore-working-copy" }, {})
	end
	function command.no_integrate_operation()
		--: returns(OfJjFileList)
		return made({ "--no-integrate-operation" }, {})
	end
	function command.ignore_immutable()
		--: returns(OfJjFileList)
		return made({ "--ignore-immutable" }, {})
	end
	function command.at_operation(value)
		--: is(value, String)
		--: returns(OfJjFileList)
		return made({ "--at-operation", words.checked_text(value) }, {  })
	end
	function command.debug()
		--: returns(OfJjFileList)
		return made({ "--debug" }, {})
	end
	function command.color(value)
		--: is(value, OneOf("always", "never", "debug", "auto"))
		--: returns(OfJjFileList)
		return made({ "--color", value }, {  })
	end
	function command.quiet()
		--: returns(OfJjFileList)
		return made({ "--quiet" }, {})
	end
	function command.no_pager()
		--: returns(OfJjFileList)
		return made({ "--no-pager" }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfJjFileList)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.config_file(value)
		--: is(value, Place)
		--: returns(OfJjFileList)
		return made({ "--config-file", value.path }, { value })
	end
	M.file_list = command
end

--: OfJjFileSearch = { is = "jj file search", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfJjFileSearch, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfJjFileSearch)
		return { is = "jj file search", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfJjFileSearch))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("jj", { "file", "search" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfJjFileSearch)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfJjFileSearch)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfJjFileSearch)
		return made({ words.checked_text(value) }, {})
	end
	function command.pattern()
		--: returns(OfJjFileSearch)
		return made({ "--pattern" }, {})
	end
	function command.revision(value)
		--: is(value, String)
		--: returns(OfJjFileSearch)
		return made({ "--revision", words.checked_text(value) }, {  })
	end
	function command.pattern_(value)
		--: is(value, String)
		--: returns(OfJjFileSearch)
		return made({ "--pattern", words.checked_text(value) }, {  })
	end
	function command.name_only()
		--: returns(OfJjFileSearch)
		return made({ "--name-only" }, {})
	end
	function command.line_number()
		--: returns(OfJjFileSearch)
		return made({ "--line-number" }, {})
	end
	function command.binary_as_text()
		--: returns(OfJjFileSearch)
		return made({ "--binary-as-text" }, {})
	end
	function command.skip_binary()
		--: returns(OfJjFileSearch)
		return made({ "--skip-binary" }, {})
	end
	function command.help()
		--: returns(OfJjFileSearch)
		return made({ "--help" }, {})
	end
	function command.repository(value)
		--: is(value, String)
		--: returns(OfJjFileSearch)
		return made({ "--repository", words.checked_text(value) }, {  })
	end
	function command.ignore_working_copy()
		--: returns(OfJjFileSearch)
		return made({ "--ignore-working-copy" }, {})
	end
	function command.no_integrate_operation()
		--: returns(OfJjFileSearch)
		return made({ "--no-integrate-operation" }, {})
	end
	function command.ignore_immutable()
		--: returns(OfJjFileSearch)
		return made({ "--ignore-immutable" }, {})
	end
	function command.at_operation(value)
		--: is(value, String)
		--: returns(OfJjFileSearch)
		return made({ "--at-operation", words.checked_text(value) }, {  })
	end
	function command.debug()
		--: returns(OfJjFileSearch)
		return made({ "--debug" }, {})
	end
	function command.color(value)
		--: is(value, OneOf("always", "never", "debug", "auto"))
		--: returns(OfJjFileSearch)
		return made({ "--color", value }, {  })
	end
	function command.quiet()
		--: returns(OfJjFileSearch)
		return made({ "--quiet" }, {})
	end
	function command.no_pager()
		--: returns(OfJjFileSearch)
		return made({ "--no-pager" }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfJjFileSearch)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.config_file(value)
		--: is(value, Place)
		--: returns(OfJjFileSearch)
		return made({ "--config-file", value.path }, { value })
	end
	M.file_search = command
end

--: OfJjFileShow = { is = "jj file show", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfJjFileShow, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfJjFileShow)
		return { is = "jj file show", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfJjFileShow))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("jj", { "file", "show" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfJjFileShow)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfJjFileShow)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfJjFileShow)
		return made({ words.checked_text(value) }, {})
	end
	function command.revision(value)
		--: is(value, String)
		--: returns(OfJjFileShow)
		return made({ "--revision", words.checked_text(value) }, {  })
	end
	function command.template(value)
		--: is(value, String)
		--: returns(OfJjFileShow)
		return made({ "--template", words.checked_text(value) }, {  })
	end
	function command.help()
		--: returns(OfJjFileShow)
		return made({ "--help" }, {})
	end
	function command.repository(value)
		--: is(value, String)
		--: returns(OfJjFileShow)
		return made({ "--repository", words.checked_text(value) }, {  })
	end
	function command.ignore_working_copy()
		--: returns(OfJjFileShow)
		return made({ "--ignore-working-copy" }, {})
	end
	function command.no_integrate_operation()
		--: returns(OfJjFileShow)
		return made({ "--no-integrate-operation" }, {})
	end
	function command.ignore_immutable()
		--: returns(OfJjFileShow)
		return made({ "--ignore-immutable" }, {})
	end
	function command.at_operation(value)
		--: is(value, String)
		--: returns(OfJjFileShow)
		return made({ "--at-operation", words.checked_text(value) }, {  })
	end
	function command.debug()
		--: returns(OfJjFileShow)
		return made({ "--debug" }, {})
	end
	function command.color(value)
		--: is(value, OneOf("always", "never", "debug", "auto"))
		--: returns(OfJjFileShow)
		return made({ "--color", value }, {  })
	end
	function command.quiet()
		--: returns(OfJjFileShow)
		return made({ "--quiet" }, {})
	end
	function command.no_pager()
		--: returns(OfJjFileShow)
		return made({ "--no-pager" }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfJjFileShow)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.config_file(value)
		--: is(value, Place)
		--: returns(OfJjFileShow)
		return made({ "--config-file", value.path }, { value })
	end
	M.file_show = command
end

--: OfJjFileTrack = { is = "jj file track", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfJjFileTrack, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfJjFileTrack)
		return { is = "jj file track", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfJjFileTrack))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("jj", { "file", "track" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfJjFileTrack)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfJjFileTrack)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfJjFileTrack)
		return made({ words.checked_text(value) }, {})
	end
	function command.include_ignored()
		--: returns(OfJjFileTrack)
		return made({ "--include-ignored" }, {})
	end
	function command.help()
		--: returns(OfJjFileTrack)
		return made({ "--help" }, {})
	end
	function command.repository(value)
		--: is(value, String)
		--: returns(OfJjFileTrack)
		return made({ "--repository", words.checked_text(value) }, {  })
	end
	function command.ignore_working_copy()
		--: returns(OfJjFileTrack)
		return made({ "--ignore-working-copy" }, {})
	end
	function command.no_integrate_operation()
		--: returns(OfJjFileTrack)
		return made({ "--no-integrate-operation" }, {})
	end
	function command.ignore_immutable()
		--: returns(OfJjFileTrack)
		return made({ "--ignore-immutable" }, {})
	end
	function command.at_operation(value)
		--: is(value, String)
		--: returns(OfJjFileTrack)
		return made({ "--at-operation", words.checked_text(value) }, {  })
	end
	function command.debug()
		--: returns(OfJjFileTrack)
		return made({ "--debug" }, {})
	end
	function command.color(value)
		--: is(value, OneOf("always", "never", "debug", "auto"))
		--: returns(OfJjFileTrack)
		return made({ "--color", value }, {  })
	end
	function command.quiet()
		--: returns(OfJjFileTrack)
		return made({ "--quiet" }, {})
	end
	function command.no_pager()
		--: returns(OfJjFileTrack)
		return made({ "--no-pager" }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfJjFileTrack)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.config_file(value)
		--: is(value, Place)
		--: returns(OfJjFileTrack)
		return made({ "--config-file", value.path }, { value })
	end
	M.file_track = command
end

--: OfJjFileUntrack = { is = "jj file untrack", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfJjFileUntrack, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfJjFileUntrack)
		return { is = "jj file untrack", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfJjFileUntrack))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("jj", { "file", "untrack" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfJjFileUntrack)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfJjFileUntrack)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfJjFileUntrack)
		return made({ words.checked_text(value) }, {})
	end
	function command.help()
		--: returns(OfJjFileUntrack)
		return made({ "--help" }, {})
	end
	function command.repository(value)
		--: is(value, String)
		--: returns(OfJjFileUntrack)
		return made({ "--repository", words.checked_text(value) }, {  })
	end
	function command.ignore_working_copy()
		--: returns(OfJjFileUntrack)
		return made({ "--ignore-working-copy" }, {})
	end
	function command.no_integrate_operation()
		--: returns(OfJjFileUntrack)
		return made({ "--no-integrate-operation" }, {})
	end
	function command.ignore_immutable()
		--: returns(OfJjFileUntrack)
		return made({ "--ignore-immutable" }, {})
	end
	function command.at_operation(value)
		--: is(value, String)
		--: returns(OfJjFileUntrack)
		return made({ "--at-operation", words.checked_text(value) }, {  })
	end
	function command.debug()
		--: returns(OfJjFileUntrack)
		return made({ "--debug" }, {})
	end
	function command.color(value)
		--: is(value, OneOf("always", "never", "debug", "auto"))
		--: returns(OfJjFileUntrack)
		return made({ "--color", value }, {  })
	end
	function command.quiet()
		--: returns(OfJjFileUntrack)
		return made({ "--quiet" }, {})
	end
	function command.no_pager()
		--: returns(OfJjFileUntrack)
		return made({ "--no-pager" }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfJjFileUntrack)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.config_file(value)
		--: is(value, Place)
		--: returns(OfJjFileUntrack)
		return made({ "--config-file", value.path }, { value })
	end
	M.file_untrack = command
end

--: OfJjFix = { is = "jj fix", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfJjFix, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfJjFix)
		return { is = "jj fix", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfJjFix))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("jj", { "fix" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfJjFix)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfJjFix)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfJjFix)
		return made({ words.checked_text(value) }, {})
	end
	function command.source(value)
		--: is(value, String)
		--: returns(OfJjFix)
		return made({ "--source", words.checked_text(value) }, {  })
	end
	function command.include_unchanged_files()
		--: returns(OfJjFix)
		return made({ "--include-unchanged-files" }, {})
	end
	function command.all_lines()
		--: returns(OfJjFix)
		return made({ "--all-lines" }, {})
	end
	function command.help()
		--: returns(OfJjFix)
		return made({ "--help" }, {})
	end
	function command.repository(value)
		--: is(value, String)
		--: returns(OfJjFix)
		return made({ "--repository", words.checked_text(value) }, {  })
	end
	function command.ignore_working_copy()
		--: returns(OfJjFix)
		return made({ "--ignore-working-copy" }, {})
	end
	function command.no_integrate_operation()
		--: returns(OfJjFix)
		return made({ "--no-integrate-operation" }, {})
	end
	function command.ignore_immutable()
		--: returns(OfJjFix)
		return made({ "--ignore-immutable" }, {})
	end
	function command.at_operation(value)
		--: is(value, String)
		--: returns(OfJjFix)
		return made({ "--at-operation", words.checked_text(value) }, {  })
	end
	function command.debug()
		--: returns(OfJjFix)
		return made({ "--debug" }, {})
	end
	function command.color(value)
		--: is(value, OneOf("always", "never", "debug", "auto"))
		--: returns(OfJjFix)
		return made({ "--color", value }, {  })
	end
	function command.quiet()
		--: returns(OfJjFix)
		return made({ "--quiet" }, {})
	end
	function command.no_pager()
		--: returns(OfJjFix)
		return made({ "--no-pager" }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfJjFix)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.config_file(value)
		--: is(value, Place)
		--: returns(OfJjFix)
		return made({ "--config-file", value.path }, { value })
	end
	M.fix = command
end

--: OfJjGerrit = { is = "jj gerrit", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfJjGerrit, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfJjGerrit)
		return { is = "jj gerrit", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfJjGerrit))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("jj", { "gerrit" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfJjGerrit)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfJjGerrit)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfJjGerrit)
		return made({ words.checked_text(value) }, {})
	end
	function command.help()
		--: returns(OfJjGerrit)
		return made({ "--help" }, {})
	end
	function command.repository(value)
		--: is(value, String)
		--: returns(OfJjGerrit)
		return made({ "--repository", words.checked_text(value) }, {  })
	end
	function command.ignore_working_copy()
		--: returns(OfJjGerrit)
		return made({ "--ignore-working-copy" }, {})
	end
	function command.no_integrate_operation()
		--: returns(OfJjGerrit)
		return made({ "--no-integrate-operation" }, {})
	end
	function command.ignore_immutable()
		--: returns(OfJjGerrit)
		return made({ "--ignore-immutable" }, {})
	end
	function command.at_operation(value)
		--: is(value, String)
		--: returns(OfJjGerrit)
		return made({ "--at-operation", words.checked_text(value) }, {  })
	end
	function command.debug()
		--: returns(OfJjGerrit)
		return made({ "--debug" }, {})
	end
	function command.color(value)
		--: is(value, OneOf("always", "never", "debug", "auto"))
		--: returns(OfJjGerrit)
		return made({ "--color", value }, {  })
	end
	function command.quiet()
		--: returns(OfJjGerrit)
		return made({ "--quiet" }, {})
	end
	function command.no_pager()
		--: returns(OfJjGerrit)
		return made({ "--no-pager" }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfJjGerrit)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.config_file(value)
		--: is(value, Place)
		--: returns(OfJjGerrit)
		return made({ "--config-file", value.path }, { value })
	end
	M.gerrit = command
end

--: OfJjGerritUpload = { is = "jj gerrit upload", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfJjGerritUpload, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfJjGerritUpload)
		return { is = "jj gerrit upload", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfJjGerritUpload))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("jj", { "gerrit", "upload" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfJjGerritUpload)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfJjGerritUpload)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfJjGerritUpload)
		return made({ words.checked_text(value) }, {})
	end
	function command.revision(value)
		--: is(value, String)
		--: returns(OfJjGerritUpload)
		return made({ "--revision", words.checked_text(value) }, {  })
	end
	function command.remote_branch(value)
		--: is(value, String)
		--: returns(OfJjGerritUpload)
		return made({ "--remote-branch", words.checked_text(value) }, {  })
	end
	function command.remote(value)
		--: is(value, String)
		--: returns(OfJjGerritUpload)
		return made({ "--remote", words.checked_text(value) }, {  })
	end
	function command.dry_run()
		--: returns(OfJjGerritUpload)
		return made({ "--dry-run" }, {})
	end
	function command.reviewer(value)
		--: is(value, String)
		--: returns(OfJjGerritUpload)
		return made({ "--reviewer", words.checked_text(value) }, {  })
	end
	function command.cc(value)
		--: is(value, String)
		--: returns(OfJjGerritUpload)
		return made({ "--cc", words.checked_text(value) }, {  })
	end
	function command.label(value)
		--: is(value, String)
		--: returns(OfJjGerritUpload)
		return made({ "--label", words.checked_text(value) }, {  })
	end
	function command.topic(value)
		--: is(value, String)
		--: returns(OfJjGerritUpload)
		return made({ "--topic", words.checked_text(value) }, {  })
	end
	function command.hashtag(value)
		--: is(value, String)
		--: returns(OfJjGerritUpload)
		return made({ "--hashtag", words.checked_text(value) }, {  })
	end
	function command.message(value)
		--: is(value, String)
		--: returns(OfJjGerritUpload)
		return made({ "--message", words.checked_text(value) }, {  })
	end
	function command.edit()
		--: returns(OfJjGerritUpload)
		return made({ "--edit" }, {})
	end
	function command.wip()
		--: returns(OfJjGerritUpload)
		return made({ "--wip" }, {})
	end
	function command.ready()
		--: returns(OfJjGerritUpload)
		return made({ "--ready" }, {})
	end
	function command.private()
		--: returns(OfJjGerritUpload)
		return made({ "--private" }, {})
	end
	function command.remove_private()
		--: returns(OfJjGerritUpload)
		return made({ "--remove-private" }, {})
	end
	function command.publish_comments()
		--: returns(OfJjGerritUpload)
		return made({ "--publish-comments" }, {})
	end
	function command.no_publish_comments()
		--: returns(OfJjGerritUpload)
		return made({ "--no-publish-comments" }, {})
	end
	function command.notify(value)
		--: is(value, String)
		--: returns(OfJjGerritUpload)
		return made({ "--notify", words.checked_text(value) }, {  })
	end
	function command.submit()
		--: returns(OfJjGerritUpload)
		return made({ "--submit" }, {})
	end
	function command.skip_validation()
		--: returns(OfJjGerritUpload)
		return made({ "--skip-validation" }, {})
	end
	function command.merged()
		--: returns(OfJjGerritUpload)
		return made({ "--merged" }, {})
	end
	function command.ignore_attention_set()
		--: returns(OfJjGerritUpload)
		return made({ "--ignore-attention-set" }, {})
	end
	function command.deadline(value)
		--: is(value, String)
		--: returns(OfJjGerritUpload)
		return made({ "--deadline", words.checked_text(value) }, {  })
	end
	function command.custom(value)
		--: is(value, String)
		--: returns(OfJjGerritUpload)
		return made({ "--custom", words.checked_text(value) }, {  })
	end
	function command.option(value)
		--: is(value, String)
		--: returns(OfJjGerritUpload)
		return made({ "--option", words.checked_text(value) }, {  })
	end
	function command.trace(value)
		--: is(value, String)
		--: returns(OfJjGerritUpload)
		return made({ "--trace", words.checked_text(value) }, {  })
	end
	function command.help()
		--: returns(OfJjGerritUpload)
		return made({ "--help" }, {})
	end
	function command.repository(value)
		--: is(value, String)
		--: returns(OfJjGerritUpload)
		return made({ "--repository", words.checked_text(value) }, {  })
	end
	function command.ignore_working_copy()
		--: returns(OfJjGerritUpload)
		return made({ "--ignore-working-copy" }, {})
	end
	function command.no_integrate_operation()
		--: returns(OfJjGerritUpload)
		return made({ "--no-integrate-operation" }, {})
	end
	function command.ignore_immutable()
		--: returns(OfJjGerritUpload)
		return made({ "--ignore-immutable" }, {})
	end
	function command.at_operation(value)
		--: is(value, String)
		--: returns(OfJjGerritUpload)
		return made({ "--at-operation", words.checked_text(value) }, {  })
	end
	function command.debug()
		--: returns(OfJjGerritUpload)
		return made({ "--debug" }, {})
	end
	function command.color(value)
		--: is(value, OneOf("always", "never", "debug", "auto"))
		--: returns(OfJjGerritUpload)
		return made({ "--color", value }, {  })
	end
	function command.quiet()
		--: returns(OfJjGerritUpload)
		return made({ "--quiet" }, {})
	end
	function command.no_pager()
		--: returns(OfJjGerritUpload)
		return made({ "--no-pager" }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfJjGerritUpload)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.config_file(value)
		--: is(value, Place)
		--: returns(OfJjGerritUpload)
		return made({ "--config-file", value.path }, { value })
	end
	M.gerrit_upload = command
end

--: OfJjGit = { is = "jj git", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfJjGit, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfJjGit)
		return { is = "jj git", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfJjGit))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("jj", { "git" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfJjGit)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfJjGit)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfJjGit)
		return made({ words.checked_text(value) }, {})
	end
	function command.help()
		--: returns(OfJjGit)
		return made({ "--help" }, {})
	end
	function command.repository(value)
		--: is(value, String)
		--: returns(OfJjGit)
		return made({ "--repository", words.checked_text(value) }, {  })
	end
	function command.ignore_working_copy()
		--: returns(OfJjGit)
		return made({ "--ignore-working-copy" }, {})
	end
	function command.no_integrate_operation()
		--: returns(OfJjGit)
		return made({ "--no-integrate-operation" }, {})
	end
	function command.ignore_immutable()
		--: returns(OfJjGit)
		return made({ "--ignore-immutable" }, {})
	end
	function command.at_operation(value)
		--: is(value, String)
		--: returns(OfJjGit)
		return made({ "--at-operation", words.checked_text(value) }, {  })
	end
	function command.debug()
		--: returns(OfJjGit)
		return made({ "--debug" }, {})
	end
	function command.color(value)
		--: is(value, OneOf("always", "never", "debug", "auto"))
		--: returns(OfJjGit)
		return made({ "--color", value }, {  })
	end
	function command.quiet()
		--: returns(OfJjGit)
		return made({ "--quiet" }, {})
	end
	function command.no_pager()
		--: returns(OfJjGit)
		return made({ "--no-pager" }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfJjGit)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.config_file(value)
		--: is(value, Place)
		--: returns(OfJjGit)
		return made({ "--config-file", value.path }, { value })
	end
	M.git = command
end

--: OfJjGitClone = { is = "jj git clone", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfJjGitClone, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfJjGitClone)
		return { is = "jj git clone", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfJjGitClone))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("jj", { "git", "clone" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfJjGitClone)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfJjGitClone)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfJjGitClone)
		return made({ words.checked_text(value) }, {})
	end
	function command.remote(value)
		--: is(value, String)
		--: returns(OfJjGitClone)
		return made({ "--remote", words.checked_text(value) }, {  })
	end
	function command.colocate()
		--: returns(OfJjGitClone)
		return made({ "--colocate" }, {})
	end
	function command.no_colocate()
		--: returns(OfJjGitClone)
		return made({ "--no-colocate" }, {})
	end
	function command.depth(value)
		--: is(value, String)
		--: returns(OfJjGitClone)
		return made({ "--depth", words.checked_text(value) }, {  })
	end
	function command.branch(value)
		--: is(value, String)
		--: returns(OfJjGitClone)
		return made({ "--branch", words.checked_text(value) }, {  })
	end
	function command.tag(value)
		--: is(value, String)
		--: returns(OfJjGitClone)
		return made({ "--tag", words.checked_text(value) }, {  })
	end
	function command.object_hash(value)
		--: is(value, OneOf("sha1", "sha256"))
		--: returns(OfJjGitClone)
		return made({ "--object-hash", value }, {  })
	end
	function command.help()
		--: returns(OfJjGitClone)
		return made({ "--help" }, {})
	end
	function command.repository(value)
		--: is(value, String)
		--: returns(OfJjGitClone)
		return made({ "--repository", words.checked_text(value) }, {  })
	end
	function command.ignore_working_copy()
		--: returns(OfJjGitClone)
		return made({ "--ignore-working-copy" }, {})
	end
	function command.no_integrate_operation()
		--: returns(OfJjGitClone)
		return made({ "--no-integrate-operation" }, {})
	end
	function command.ignore_immutable()
		--: returns(OfJjGitClone)
		return made({ "--ignore-immutable" }, {})
	end
	function command.at_operation(value)
		--: is(value, String)
		--: returns(OfJjGitClone)
		return made({ "--at-operation", words.checked_text(value) }, {  })
	end
	function command.debug()
		--: returns(OfJjGitClone)
		return made({ "--debug" }, {})
	end
	function command.color(value)
		--: is(value, OneOf("always", "never", "debug", "auto"))
		--: returns(OfJjGitClone)
		return made({ "--color", value }, {  })
	end
	function command.quiet()
		--: returns(OfJjGitClone)
		return made({ "--quiet" }, {})
	end
	function command.no_pager()
		--: returns(OfJjGitClone)
		return made({ "--no-pager" }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfJjGitClone)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.config_file(value)
		--: is(value, Place)
		--: returns(OfJjGitClone)
		return made({ "--config-file", value.path }, { value })
	end
	M.git_clone = command
end

--: OfJjGitColocation = { is = "jj git colocation", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfJjGitColocation, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfJjGitColocation)
		return { is = "jj git colocation", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfJjGitColocation))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("jj", { "git", "colocation" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfJjGitColocation)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfJjGitColocation)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfJjGitColocation)
		return made({ words.checked_text(value) }, {})
	end
	function command.help()
		--: returns(OfJjGitColocation)
		return made({ "--help" }, {})
	end
	function command.repository(value)
		--: is(value, String)
		--: returns(OfJjGitColocation)
		return made({ "--repository", words.checked_text(value) }, {  })
	end
	function command.ignore_working_copy()
		--: returns(OfJjGitColocation)
		return made({ "--ignore-working-copy" }, {})
	end
	function command.no_integrate_operation()
		--: returns(OfJjGitColocation)
		return made({ "--no-integrate-operation" }, {})
	end
	function command.ignore_immutable()
		--: returns(OfJjGitColocation)
		return made({ "--ignore-immutable" }, {})
	end
	function command.at_operation(value)
		--: is(value, String)
		--: returns(OfJjGitColocation)
		return made({ "--at-operation", words.checked_text(value) }, {  })
	end
	function command.debug()
		--: returns(OfJjGitColocation)
		return made({ "--debug" }, {})
	end
	function command.color(value)
		--: is(value, OneOf("always", "never", "debug", "auto"))
		--: returns(OfJjGitColocation)
		return made({ "--color", value }, {  })
	end
	function command.quiet()
		--: returns(OfJjGitColocation)
		return made({ "--quiet" }, {})
	end
	function command.no_pager()
		--: returns(OfJjGitColocation)
		return made({ "--no-pager" }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfJjGitColocation)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.config_file(value)
		--: is(value, Place)
		--: returns(OfJjGitColocation)
		return made({ "--config-file", value.path }, { value })
	end
	M.git_colocation = command
end

--: OfJjGitColocationDisable = { is = "jj git colocation disable", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfJjGitColocationDisable, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfJjGitColocationDisable)
		return { is = "jj git colocation disable", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfJjGitColocationDisable))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("jj", { "git", "colocation", "disable" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfJjGitColocationDisable)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfJjGitColocationDisable)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfJjGitColocationDisable)
		return made({ words.checked_text(value) }, {})
	end
	function command.help()
		--: returns(OfJjGitColocationDisable)
		return made({ "--help" }, {})
	end
	function command.repository(value)
		--: is(value, String)
		--: returns(OfJjGitColocationDisable)
		return made({ "--repository", words.checked_text(value) }, {  })
	end
	function command.ignore_working_copy()
		--: returns(OfJjGitColocationDisable)
		return made({ "--ignore-working-copy" }, {})
	end
	function command.no_integrate_operation()
		--: returns(OfJjGitColocationDisable)
		return made({ "--no-integrate-operation" }, {})
	end
	function command.ignore_immutable()
		--: returns(OfJjGitColocationDisable)
		return made({ "--ignore-immutable" }, {})
	end
	function command.at_operation(value)
		--: is(value, String)
		--: returns(OfJjGitColocationDisable)
		return made({ "--at-operation", words.checked_text(value) }, {  })
	end
	function command.debug()
		--: returns(OfJjGitColocationDisable)
		return made({ "--debug" }, {})
	end
	function command.color(value)
		--: is(value, OneOf("always", "never", "debug", "auto"))
		--: returns(OfJjGitColocationDisable)
		return made({ "--color", value }, {  })
	end
	function command.quiet()
		--: returns(OfJjGitColocationDisable)
		return made({ "--quiet" }, {})
	end
	function command.no_pager()
		--: returns(OfJjGitColocationDisable)
		return made({ "--no-pager" }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfJjGitColocationDisable)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.config_file(value)
		--: is(value, Place)
		--: returns(OfJjGitColocationDisable)
		return made({ "--config-file", value.path }, { value })
	end
	M.git_colocation_disable = command
end

--: OfJjGitColocationEnable = { is = "jj git colocation enable", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfJjGitColocationEnable, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfJjGitColocationEnable)
		return { is = "jj git colocation enable", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfJjGitColocationEnable))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("jj", { "git", "colocation", "enable" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfJjGitColocationEnable)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfJjGitColocationEnable)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfJjGitColocationEnable)
		return made({ words.checked_text(value) }, {})
	end
	function command.help()
		--: returns(OfJjGitColocationEnable)
		return made({ "--help" }, {})
	end
	function command.repository(value)
		--: is(value, String)
		--: returns(OfJjGitColocationEnable)
		return made({ "--repository", words.checked_text(value) }, {  })
	end
	function command.ignore_working_copy()
		--: returns(OfJjGitColocationEnable)
		return made({ "--ignore-working-copy" }, {})
	end
	function command.no_integrate_operation()
		--: returns(OfJjGitColocationEnable)
		return made({ "--no-integrate-operation" }, {})
	end
	function command.ignore_immutable()
		--: returns(OfJjGitColocationEnable)
		return made({ "--ignore-immutable" }, {})
	end
	function command.at_operation(value)
		--: is(value, String)
		--: returns(OfJjGitColocationEnable)
		return made({ "--at-operation", words.checked_text(value) }, {  })
	end
	function command.debug()
		--: returns(OfJjGitColocationEnable)
		return made({ "--debug" }, {})
	end
	function command.color(value)
		--: is(value, OneOf("always", "never", "debug", "auto"))
		--: returns(OfJjGitColocationEnable)
		return made({ "--color", value }, {  })
	end
	function command.quiet()
		--: returns(OfJjGitColocationEnable)
		return made({ "--quiet" }, {})
	end
	function command.no_pager()
		--: returns(OfJjGitColocationEnable)
		return made({ "--no-pager" }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfJjGitColocationEnable)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.config_file(value)
		--: is(value, Place)
		--: returns(OfJjGitColocationEnable)
		return made({ "--config-file", value.path }, { value })
	end
	M.git_colocation_enable = command
end

--: OfJjGitColocationStatus = { is = "jj git colocation status", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfJjGitColocationStatus, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfJjGitColocationStatus)
		return { is = "jj git colocation status", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfJjGitColocationStatus))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("jj", { "git", "colocation", "status" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfJjGitColocationStatus)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfJjGitColocationStatus)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfJjGitColocationStatus)
		return made({ words.checked_text(value) }, {})
	end
	function command.help()
		--: returns(OfJjGitColocationStatus)
		return made({ "--help" }, {})
	end
	function command.repository(value)
		--: is(value, String)
		--: returns(OfJjGitColocationStatus)
		return made({ "--repository", words.checked_text(value) }, {  })
	end
	function command.ignore_working_copy()
		--: returns(OfJjGitColocationStatus)
		return made({ "--ignore-working-copy" }, {})
	end
	function command.no_integrate_operation()
		--: returns(OfJjGitColocationStatus)
		return made({ "--no-integrate-operation" }, {})
	end
	function command.ignore_immutable()
		--: returns(OfJjGitColocationStatus)
		return made({ "--ignore-immutable" }, {})
	end
	function command.at_operation(value)
		--: is(value, String)
		--: returns(OfJjGitColocationStatus)
		return made({ "--at-operation", words.checked_text(value) }, {  })
	end
	function command.debug()
		--: returns(OfJjGitColocationStatus)
		return made({ "--debug" }, {})
	end
	function command.color(value)
		--: is(value, OneOf("always", "never", "debug", "auto"))
		--: returns(OfJjGitColocationStatus)
		return made({ "--color", value }, {  })
	end
	function command.quiet()
		--: returns(OfJjGitColocationStatus)
		return made({ "--quiet" }, {})
	end
	function command.no_pager()
		--: returns(OfJjGitColocationStatus)
		return made({ "--no-pager" }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfJjGitColocationStatus)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.config_file(value)
		--: is(value, Place)
		--: returns(OfJjGitColocationStatus)
		return made({ "--config-file", value.path }, { value })
	end
	M.git_colocation_status = command
end

--: OfJjGitExport = { is = "jj git export", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfJjGitExport, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfJjGitExport)
		return { is = "jj git export", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfJjGitExport))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("jj", { "git", "export" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfJjGitExport)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfJjGitExport)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfJjGitExport)
		return made({ words.checked_text(value) }, {})
	end
	function command.help()
		--: returns(OfJjGitExport)
		return made({ "--help" }, {})
	end
	function command.repository(value)
		--: is(value, String)
		--: returns(OfJjGitExport)
		return made({ "--repository", words.checked_text(value) }, {  })
	end
	function command.ignore_working_copy()
		--: returns(OfJjGitExport)
		return made({ "--ignore-working-copy" }, {})
	end
	function command.no_integrate_operation()
		--: returns(OfJjGitExport)
		return made({ "--no-integrate-operation" }, {})
	end
	function command.ignore_immutable()
		--: returns(OfJjGitExport)
		return made({ "--ignore-immutable" }, {})
	end
	function command.at_operation(value)
		--: is(value, String)
		--: returns(OfJjGitExport)
		return made({ "--at-operation", words.checked_text(value) }, {  })
	end
	function command.debug()
		--: returns(OfJjGitExport)
		return made({ "--debug" }, {})
	end
	function command.color(value)
		--: is(value, OneOf("always", "never", "debug", "auto"))
		--: returns(OfJjGitExport)
		return made({ "--color", value }, {  })
	end
	function command.quiet()
		--: returns(OfJjGitExport)
		return made({ "--quiet" }, {})
	end
	function command.no_pager()
		--: returns(OfJjGitExport)
		return made({ "--no-pager" }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfJjGitExport)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.config_file(value)
		--: is(value, Place)
		--: returns(OfJjGitExport)
		return made({ "--config-file", value.path }, { value })
	end
	M.git_export = command
end

--: OfJjGitFetch = { is = "jj git fetch", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfJjGitFetch, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfJjGitFetch)
		return { is = "jj git fetch", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfJjGitFetch))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("jj", { "git", "fetch" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfJjGitFetch)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfJjGitFetch)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfJjGitFetch)
		return made({ words.checked_text(value) }, {})
	end
	function command.branch(value)
		--: is(value, String)
		--: returns(OfJjGitFetch)
		return made({ "--branch", words.checked_text(value) }, {  })
	end
	function command.tag(value)
		--: is(value, String)
		--: returns(OfJjGitFetch)
		return made({ "--tag", words.checked_text(value) }, {  })
	end
	function command.tracked()
		--: returns(OfJjGitFetch)
		return made({ "--tracked" }, {})
	end
	function command.remote(value)
		--: is(value, String)
		--: returns(OfJjGitFetch)
		return made({ "--remote", words.checked_text(value) }, {  })
	end
	function command.all_remotes()
		--: returns(OfJjGitFetch)
		return made({ "--all-remotes" }, {})
	end
	function command.help()
		--: returns(OfJjGitFetch)
		return made({ "--help" }, {})
	end
	function command.repository(value)
		--: is(value, String)
		--: returns(OfJjGitFetch)
		return made({ "--repository", words.checked_text(value) }, {  })
	end
	function command.ignore_working_copy()
		--: returns(OfJjGitFetch)
		return made({ "--ignore-working-copy" }, {})
	end
	function command.no_integrate_operation()
		--: returns(OfJjGitFetch)
		return made({ "--no-integrate-operation" }, {})
	end
	function command.ignore_immutable()
		--: returns(OfJjGitFetch)
		return made({ "--ignore-immutable" }, {})
	end
	function command.at_operation(value)
		--: is(value, String)
		--: returns(OfJjGitFetch)
		return made({ "--at-operation", words.checked_text(value) }, {  })
	end
	function command.debug()
		--: returns(OfJjGitFetch)
		return made({ "--debug" }, {})
	end
	function command.color(value)
		--: is(value, OneOf("always", "never", "debug", "auto"))
		--: returns(OfJjGitFetch)
		return made({ "--color", value }, {  })
	end
	function command.quiet()
		--: returns(OfJjGitFetch)
		return made({ "--quiet" }, {})
	end
	function command.no_pager()
		--: returns(OfJjGitFetch)
		return made({ "--no-pager" }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfJjGitFetch)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.config_file(value)
		--: is(value, Place)
		--: returns(OfJjGitFetch)
		return made({ "--config-file", value.path }, { value })
	end
	M.git_fetch = command
end

--: OfJjGitImport = { is = "jj git import", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfJjGitImport, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfJjGitImport)
		return { is = "jj git import", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfJjGitImport))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("jj", { "git", "import" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfJjGitImport)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfJjGitImport)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfJjGitImport)
		return made({ words.checked_text(value) }, {})
	end
	function command.help()
		--: returns(OfJjGitImport)
		return made({ "--help" }, {})
	end
	function command.repository(value)
		--: is(value, String)
		--: returns(OfJjGitImport)
		return made({ "--repository", words.checked_text(value) }, {  })
	end
	function command.ignore_working_copy()
		--: returns(OfJjGitImport)
		return made({ "--ignore-working-copy" }, {})
	end
	function command.no_integrate_operation()
		--: returns(OfJjGitImport)
		return made({ "--no-integrate-operation" }, {})
	end
	function command.ignore_immutable()
		--: returns(OfJjGitImport)
		return made({ "--ignore-immutable" }, {})
	end
	function command.at_operation(value)
		--: is(value, String)
		--: returns(OfJjGitImport)
		return made({ "--at-operation", words.checked_text(value) }, {  })
	end
	function command.debug()
		--: returns(OfJjGitImport)
		return made({ "--debug" }, {})
	end
	function command.color(value)
		--: is(value, OneOf("always", "never", "debug", "auto"))
		--: returns(OfJjGitImport)
		return made({ "--color", value }, {  })
	end
	function command.quiet()
		--: returns(OfJjGitImport)
		return made({ "--quiet" }, {})
	end
	function command.no_pager()
		--: returns(OfJjGitImport)
		return made({ "--no-pager" }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfJjGitImport)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.config_file(value)
		--: is(value, Place)
		--: returns(OfJjGitImport)
		return made({ "--config-file", value.path }, { value })
	end
	M.git_import = command
end

--: OfJjGitInit = { is = "jj git init", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfJjGitInit, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfJjGitInit)
		return { is = "jj git init", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfJjGitInit))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("jj", { "git", "init" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfJjGitInit)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfJjGitInit)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfJjGitInit)
		return made({ words.checked_text(value) }, {})
	end
	function command.colocate()
		--: returns(OfJjGitInit)
		return made({ "--colocate" }, {})
	end
	function command.no_colocate()
		--: returns(OfJjGitInit)
		return made({ "--no-colocate" }, {})
	end
	function command.object_hash(value)
		--: is(value, OneOf("sha1", "sha256"))
		--: returns(OfJjGitInit)
		return made({ "--object-hash", value }, {  })
	end
	function command.git_repo(value)
		--: is(value, String)
		--: returns(OfJjGitInit)
		return made({ "--git-repo", words.checked_text(value) }, {  })
	end
	function command.help()
		--: returns(OfJjGitInit)
		return made({ "--help" }, {})
	end
	function command.repository(value)
		--: is(value, String)
		--: returns(OfJjGitInit)
		return made({ "--repository", words.checked_text(value) }, {  })
	end
	function command.ignore_working_copy()
		--: returns(OfJjGitInit)
		return made({ "--ignore-working-copy" }, {})
	end
	function command.no_integrate_operation()
		--: returns(OfJjGitInit)
		return made({ "--no-integrate-operation" }, {})
	end
	function command.ignore_immutable()
		--: returns(OfJjGitInit)
		return made({ "--ignore-immutable" }, {})
	end
	function command.at_operation(value)
		--: is(value, String)
		--: returns(OfJjGitInit)
		return made({ "--at-operation", words.checked_text(value) }, {  })
	end
	function command.debug()
		--: returns(OfJjGitInit)
		return made({ "--debug" }, {})
	end
	function command.color(value)
		--: is(value, OneOf("always", "never", "debug", "auto"))
		--: returns(OfJjGitInit)
		return made({ "--color", value }, {  })
	end
	function command.quiet()
		--: returns(OfJjGitInit)
		return made({ "--quiet" }, {})
	end
	function command.no_pager()
		--: returns(OfJjGitInit)
		return made({ "--no-pager" }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfJjGitInit)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.config_file(value)
		--: is(value, Place)
		--: returns(OfJjGitInit)
		return made({ "--config-file", value.path }, { value })
	end
	M.git_init = command
end

--: OfJjGitPush = { is = "jj git push", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfJjGitPush, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfJjGitPush)
		return { is = "jj git push", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfJjGitPush))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("jj", { "git", "push" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfJjGitPush)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfJjGitPush)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfJjGitPush)
		return made({ words.checked_text(value) }, {})
	end
	function command.remote(value)
		--: is(value, String)
		--: returns(OfJjGitPush)
		return made({ "--remote", words.checked_text(value) }, {  })
	end
	function command.bookmark(value)
		--: is(value, String)
		--: returns(OfJjGitPush)
		return made({ "--bookmark", words.checked_text(value) }, {  })
	end
	function command.tag(value)
		--: is(value, String)
		--: returns(OfJjGitPush)
		return made({ "--tag", words.checked_text(value) }, {  })
	end
	function command.all()
		--: returns(OfJjGitPush)
		return made({ "--all" }, {})
	end
	function command.tracked()
		--: returns(OfJjGitPush)
		return made({ "--tracked" }, {})
	end
	function command.deleted()
		--: returns(OfJjGitPush)
		return made({ "--deleted" }, {})
	end
	function command.allow_empty_description()
		--: returns(OfJjGitPush)
		return made({ "--allow-empty-description" }, {})
	end
	function command.allow_private()
		--: returns(OfJjGitPush)
		return made({ "--allow-private" }, {})
	end
	function command.allow_conflicts()
		--: returns(OfJjGitPush)
		return made({ "--allow-conflicts" }, {})
	end
	function command.revision(value)
		--: is(value, String)
		--: returns(OfJjGitPush)
		return made({ "--revision", words.checked_text(value) }, {  })
	end
	function command.change(value)
		--: is(value, String)
		--: returns(OfJjGitPush)
		return made({ "--change", words.checked_text(value) }, {  })
	end
	function command.named(value)
		--: is(value, String)
		--: returns(OfJjGitPush)
		return made({ "--named", words.checked_text(value) }, {  })
	end
	function command.dry_run()
		--: returns(OfJjGitPush)
		return made({ "--dry-run" }, {})
	end
	function command.option(value)
		--: is(value, String)
		--: returns(OfJjGitPush)
		return made({ "--option", words.checked_text(value) }, {  })
	end
	function command.help()
		--: returns(OfJjGitPush)
		return made({ "--help" }, {})
	end
	function command.repository(value)
		--: is(value, String)
		--: returns(OfJjGitPush)
		return made({ "--repository", words.checked_text(value) }, {  })
	end
	function command.ignore_working_copy()
		--: returns(OfJjGitPush)
		return made({ "--ignore-working-copy" }, {})
	end
	function command.no_integrate_operation()
		--: returns(OfJjGitPush)
		return made({ "--no-integrate-operation" }, {})
	end
	function command.ignore_immutable()
		--: returns(OfJjGitPush)
		return made({ "--ignore-immutable" }, {})
	end
	function command.at_operation(value)
		--: is(value, String)
		--: returns(OfJjGitPush)
		return made({ "--at-operation", words.checked_text(value) }, {  })
	end
	function command.debug()
		--: returns(OfJjGitPush)
		return made({ "--debug" }, {})
	end
	function command.color(value)
		--: is(value, OneOf("always", "never", "debug", "auto"))
		--: returns(OfJjGitPush)
		return made({ "--color", value }, {  })
	end
	function command.quiet()
		--: returns(OfJjGitPush)
		return made({ "--quiet" }, {})
	end
	function command.no_pager()
		--: returns(OfJjGitPush)
		return made({ "--no-pager" }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfJjGitPush)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.config_file(value)
		--: is(value, Place)
		--: returns(OfJjGitPush)
		return made({ "--config-file", value.path }, { value })
	end
	M.git_push = command
end

--: OfJjGitRemote = { is = "jj git remote", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfJjGitRemote, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfJjGitRemote)
		return { is = "jj git remote", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfJjGitRemote))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("jj", { "git", "remote" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfJjGitRemote)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfJjGitRemote)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfJjGitRemote)
		return made({ words.checked_text(value) }, {})
	end
	function command.help()
		--: returns(OfJjGitRemote)
		return made({ "--help" }, {})
	end
	function command.repository(value)
		--: is(value, String)
		--: returns(OfJjGitRemote)
		return made({ "--repository", words.checked_text(value) }, {  })
	end
	function command.ignore_working_copy()
		--: returns(OfJjGitRemote)
		return made({ "--ignore-working-copy" }, {})
	end
	function command.no_integrate_operation()
		--: returns(OfJjGitRemote)
		return made({ "--no-integrate-operation" }, {})
	end
	function command.ignore_immutable()
		--: returns(OfJjGitRemote)
		return made({ "--ignore-immutable" }, {})
	end
	function command.at_operation(value)
		--: is(value, String)
		--: returns(OfJjGitRemote)
		return made({ "--at-operation", words.checked_text(value) }, {  })
	end
	function command.debug()
		--: returns(OfJjGitRemote)
		return made({ "--debug" }, {})
	end
	function command.color(value)
		--: is(value, OneOf("always", "never", "debug", "auto"))
		--: returns(OfJjGitRemote)
		return made({ "--color", value }, {  })
	end
	function command.quiet()
		--: returns(OfJjGitRemote)
		return made({ "--quiet" }, {})
	end
	function command.no_pager()
		--: returns(OfJjGitRemote)
		return made({ "--no-pager" }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfJjGitRemote)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.config_file(value)
		--: is(value, Place)
		--: returns(OfJjGitRemote)
		return made({ "--config-file", value.path }, { value })
	end
	M.git_remote = command
end

--: OfJjGitRemoteAdd = { is = "jj git remote add", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfJjGitRemoteAdd, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfJjGitRemoteAdd)
		return { is = "jj git remote add", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfJjGitRemoteAdd))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("jj", { "git", "remote", "add" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfJjGitRemoteAdd)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfJjGitRemoteAdd)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfJjGitRemoteAdd)
		return made({ words.checked_text(value) }, {})
	end
	function command.push_url(value)
		--: is(value, String)
		--: returns(OfJjGitRemoteAdd)
		return made({ "--push-url", words.checked_text(value) }, {  })
	end
	function command.help()
		--: returns(OfJjGitRemoteAdd)
		return made({ "--help" }, {})
	end
	function command.repository(value)
		--: is(value, String)
		--: returns(OfJjGitRemoteAdd)
		return made({ "--repository", words.checked_text(value) }, {  })
	end
	function command.ignore_working_copy()
		--: returns(OfJjGitRemoteAdd)
		return made({ "--ignore-working-copy" }, {})
	end
	function command.no_integrate_operation()
		--: returns(OfJjGitRemoteAdd)
		return made({ "--no-integrate-operation" }, {})
	end
	function command.ignore_immutable()
		--: returns(OfJjGitRemoteAdd)
		return made({ "--ignore-immutable" }, {})
	end
	function command.at_operation(value)
		--: is(value, String)
		--: returns(OfJjGitRemoteAdd)
		return made({ "--at-operation", words.checked_text(value) }, {  })
	end
	function command.debug()
		--: returns(OfJjGitRemoteAdd)
		return made({ "--debug" }, {})
	end
	function command.color(value)
		--: is(value, OneOf("always", "never", "debug", "auto"))
		--: returns(OfJjGitRemoteAdd)
		return made({ "--color", value }, {  })
	end
	function command.quiet()
		--: returns(OfJjGitRemoteAdd)
		return made({ "--quiet" }, {})
	end
	function command.no_pager()
		--: returns(OfJjGitRemoteAdd)
		return made({ "--no-pager" }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfJjGitRemoteAdd)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.config_file(value)
		--: is(value, Place)
		--: returns(OfJjGitRemoteAdd)
		return made({ "--config-file", value.path }, { value })
	end
	M.git_remote_add = command
end

--: OfJjGitRemoteList = { is = "jj git remote list", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfJjGitRemoteList, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfJjGitRemoteList)
		return { is = "jj git remote list", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfJjGitRemoteList))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("jj", { "git", "remote", "list" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfJjGitRemoteList)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfJjGitRemoteList)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfJjGitRemoteList)
		return made({ words.checked_text(value) }, {})
	end
	function command.help()
		--: returns(OfJjGitRemoteList)
		return made({ "--help" }, {})
	end
	function command.repository(value)
		--: is(value, String)
		--: returns(OfJjGitRemoteList)
		return made({ "--repository", words.checked_text(value) }, {  })
	end
	function command.ignore_working_copy()
		--: returns(OfJjGitRemoteList)
		return made({ "--ignore-working-copy" }, {})
	end
	function command.no_integrate_operation()
		--: returns(OfJjGitRemoteList)
		return made({ "--no-integrate-operation" }, {})
	end
	function command.ignore_immutable()
		--: returns(OfJjGitRemoteList)
		return made({ "--ignore-immutable" }, {})
	end
	function command.at_operation(value)
		--: is(value, String)
		--: returns(OfJjGitRemoteList)
		return made({ "--at-operation", words.checked_text(value) }, {  })
	end
	function command.debug()
		--: returns(OfJjGitRemoteList)
		return made({ "--debug" }, {})
	end
	function command.color(value)
		--: is(value, OneOf("always", "never", "debug", "auto"))
		--: returns(OfJjGitRemoteList)
		return made({ "--color", value }, {  })
	end
	function command.quiet()
		--: returns(OfJjGitRemoteList)
		return made({ "--quiet" }, {})
	end
	function command.no_pager()
		--: returns(OfJjGitRemoteList)
		return made({ "--no-pager" }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfJjGitRemoteList)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.config_file(value)
		--: is(value, Place)
		--: returns(OfJjGitRemoteList)
		return made({ "--config-file", value.path }, { value })
	end
	M.git_remote_list = command
end

--: OfJjGitRemoteRemove = { is = "jj git remote remove", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfJjGitRemoteRemove, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfJjGitRemoteRemove)
		return { is = "jj git remote remove", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfJjGitRemoteRemove))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("jj", { "git", "remote", "remove" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfJjGitRemoteRemove)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfJjGitRemoteRemove)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfJjGitRemoteRemove)
		return made({ words.checked_text(value) }, {})
	end
	function command.help()
		--: returns(OfJjGitRemoteRemove)
		return made({ "--help" }, {})
	end
	function command.repository(value)
		--: is(value, String)
		--: returns(OfJjGitRemoteRemove)
		return made({ "--repository", words.checked_text(value) }, {  })
	end
	function command.ignore_working_copy()
		--: returns(OfJjGitRemoteRemove)
		return made({ "--ignore-working-copy" }, {})
	end
	function command.no_integrate_operation()
		--: returns(OfJjGitRemoteRemove)
		return made({ "--no-integrate-operation" }, {})
	end
	function command.ignore_immutable()
		--: returns(OfJjGitRemoteRemove)
		return made({ "--ignore-immutable" }, {})
	end
	function command.at_operation(value)
		--: is(value, String)
		--: returns(OfJjGitRemoteRemove)
		return made({ "--at-operation", words.checked_text(value) }, {  })
	end
	function command.debug()
		--: returns(OfJjGitRemoteRemove)
		return made({ "--debug" }, {})
	end
	function command.color(value)
		--: is(value, OneOf("always", "never", "debug", "auto"))
		--: returns(OfJjGitRemoteRemove)
		return made({ "--color", value }, {  })
	end
	function command.quiet()
		--: returns(OfJjGitRemoteRemove)
		return made({ "--quiet" }, {})
	end
	function command.no_pager()
		--: returns(OfJjGitRemoteRemove)
		return made({ "--no-pager" }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfJjGitRemoteRemove)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.config_file(value)
		--: is(value, Place)
		--: returns(OfJjGitRemoteRemove)
		return made({ "--config-file", value.path }, { value })
	end
	M.git_remote_remove = command
end

--: OfJjGitRemoteRename = { is = "jj git remote rename", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfJjGitRemoteRename, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfJjGitRemoteRename)
		return { is = "jj git remote rename", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfJjGitRemoteRename))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("jj", { "git", "remote", "rename" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfJjGitRemoteRename)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfJjGitRemoteRename)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfJjGitRemoteRename)
		return made({ words.checked_text(value) }, {})
	end
	function command.help()
		--: returns(OfJjGitRemoteRename)
		return made({ "--help" }, {})
	end
	function command.repository(value)
		--: is(value, String)
		--: returns(OfJjGitRemoteRename)
		return made({ "--repository", words.checked_text(value) }, {  })
	end
	function command.ignore_working_copy()
		--: returns(OfJjGitRemoteRename)
		return made({ "--ignore-working-copy" }, {})
	end
	function command.no_integrate_operation()
		--: returns(OfJjGitRemoteRename)
		return made({ "--no-integrate-operation" }, {})
	end
	function command.ignore_immutable()
		--: returns(OfJjGitRemoteRename)
		return made({ "--ignore-immutable" }, {})
	end
	function command.at_operation(value)
		--: is(value, String)
		--: returns(OfJjGitRemoteRename)
		return made({ "--at-operation", words.checked_text(value) }, {  })
	end
	function command.debug()
		--: returns(OfJjGitRemoteRename)
		return made({ "--debug" }, {})
	end
	function command.color(value)
		--: is(value, OneOf("always", "never", "debug", "auto"))
		--: returns(OfJjGitRemoteRename)
		return made({ "--color", value }, {  })
	end
	function command.quiet()
		--: returns(OfJjGitRemoteRename)
		return made({ "--quiet" }, {})
	end
	function command.no_pager()
		--: returns(OfJjGitRemoteRename)
		return made({ "--no-pager" }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfJjGitRemoteRename)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.config_file(value)
		--: is(value, Place)
		--: returns(OfJjGitRemoteRename)
		return made({ "--config-file", value.path }, { value })
	end
	M.git_remote_rename = command
end

--: OfJjGitRemoteSetUrl = { is = "jj git remote set-url", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfJjGitRemoteSetUrl, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfJjGitRemoteSetUrl)
		return { is = "jj git remote set-url", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfJjGitRemoteSetUrl))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("jj", { "git", "remote", "set-url" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfJjGitRemoteSetUrl)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfJjGitRemoteSetUrl)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfJjGitRemoteSetUrl)
		return made({ words.checked_text(value) }, {})
	end
	function command.push(value)
		--: is(value, String)
		--: returns(OfJjGitRemoteSetUrl)
		return made({ "--push", words.checked_text(value) }, {  })
	end
	function command.fetch(value)
		--: is(value, String)
		--: returns(OfJjGitRemoteSetUrl)
		return made({ "--fetch", words.checked_text(value) }, {  })
	end
	function command.help()
		--: returns(OfJjGitRemoteSetUrl)
		return made({ "--help" }, {})
	end
	function command.repository(value)
		--: is(value, String)
		--: returns(OfJjGitRemoteSetUrl)
		return made({ "--repository", words.checked_text(value) }, {  })
	end
	function command.ignore_working_copy()
		--: returns(OfJjGitRemoteSetUrl)
		return made({ "--ignore-working-copy" }, {})
	end
	function command.no_integrate_operation()
		--: returns(OfJjGitRemoteSetUrl)
		return made({ "--no-integrate-operation" }, {})
	end
	function command.ignore_immutable()
		--: returns(OfJjGitRemoteSetUrl)
		return made({ "--ignore-immutable" }, {})
	end
	function command.at_operation(value)
		--: is(value, String)
		--: returns(OfJjGitRemoteSetUrl)
		return made({ "--at-operation", words.checked_text(value) }, {  })
	end
	function command.debug()
		--: returns(OfJjGitRemoteSetUrl)
		return made({ "--debug" }, {})
	end
	function command.color(value)
		--: is(value, OneOf("always", "never", "debug", "auto"))
		--: returns(OfJjGitRemoteSetUrl)
		return made({ "--color", value }, {  })
	end
	function command.quiet()
		--: returns(OfJjGitRemoteSetUrl)
		return made({ "--quiet" }, {})
	end
	function command.no_pager()
		--: returns(OfJjGitRemoteSetUrl)
		return made({ "--no-pager" }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfJjGitRemoteSetUrl)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.config_file(value)
		--: is(value, Place)
		--: returns(OfJjGitRemoteSetUrl)
		return made({ "--config-file", value.path }, { value })
	end
	M.git_remote_set_url = command
end

--: OfJjGitRoot = { is = "jj git root", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfJjGitRoot, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfJjGitRoot)
		return { is = "jj git root", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfJjGitRoot))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("jj", { "git", "root" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfJjGitRoot)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfJjGitRoot)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfJjGitRoot)
		return made({ words.checked_text(value) }, {})
	end
	function command.help()
		--: returns(OfJjGitRoot)
		return made({ "--help" }, {})
	end
	function command.repository(value)
		--: is(value, String)
		--: returns(OfJjGitRoot)
		return made({ "--repository", words.checked_text(value) }, {  })
	end
	function command.ignore_working_copy()
		--: returns(OfJjGitRoot)
		return made({ "--ignore-working-copy" }, {})
	end
	function command.no_integrate_operation()
		--: returns(OfJjGitRoot)
		return made({ "--no-integrate-operation" }, {})
	end
	function command.ignore_immutable()
		--: returns(OfJjGitRoot)
		return made({ "--ignore-immutable" }, {})
	end
	function command.at_operation(value)
		--: is(value, String)
		--: returns(OfJjGitRoot)
		return made({ "--at-operation", words.checked_text(value) }, {  })
	end
	function command.debug()
		--: returns(OfJjGitRoot)
		return made({ "--debug" }, {})
	end
	function command.color(value)
		--: is(value, OneOf("always", "never", "debug", "auto"))
		--: returns(OfJjGitRoot)
		return made({ "--color", value }, {  })
	end
	function command.quiet()
		--: returns(OfJjGitRoot)
		return made({ "--quiet" }, {})
	end
	function command.no_pager()
		--: returns(OfJjGitRoot)
		return made({ "--no-pager" }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfJjGitRoot)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.config_file(value)
		--: is(value, Place)
		--: returns(OfJjGitRoot)
		return made({ "--config-file", value.path }, { value })
	end
	M.git_root = command
end

--: OfJjInterdiff = { is = "jj interdiff", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfJjInterdiff, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfJjInterdiff)
		return { is = "jj interdiff", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfJjInterdiff))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("jj", { "interdiff" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfJjInterdiff)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfJjInterdiff)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfJjInterdiff)
		return made({ words.checked_text(value) }, {})
	end
	function command.from(value)
		--: is(value, String)
		--: returns(OfJjInterdiff)
		return made({ "--from", words.checked_text(value) }, {  })
	end
	function command.to(value)
		--: is(value, String)
		--: returns(OfJjInterdiff)
		return made({ "--to", words.checked_text(value) }, {  })
	end
	function command.help()
		--: returns(OfJjInterdiff)
		return made({ "--help" }, {})
	end
	function command.summary()
		--: returns(OfJjInterdiff)
		return made({ "--summary" }, {})
	end
	function command.stat()
		--: returns(OfJjInterdiff)
		return made({ "--stat" }, {})
	end
	function command.types()
		--: returns(OfJjInterdiff)
		return made({ "--types" }, {})
	end
	function command.name_only()
		--: returns(OfJjInterdiff)
		return made({ "--name-only" }, {})
	end
	function command.e(value)
		--: is(value, String)
		--: returns(OfJjInterdiff)
		return made({ "-e" .. words.checked_text(value) }, {  })
	end
	function command.git()
		--: returns(OfJjInterdiff)
		return made({ "--git" }, {})
	end
	function command.color_words()
		--: returns(OfJjInterdiff)
		return made({ "--color-words" }, {})
	end
	function command.tool(value)
		--: is(value, String)
		--: returns(OfJjInterdiff)
		return made({ "--tool", words.checked_text(value) }, {  })
	end
	function command.context(value)
		--: is(value, String)
		--: returns(OfJjInterdiff)
		return made({ "--context", words.checked_text(value) }, {  })
	end
	function command.ignore_all_space()
		--: returns(OfJjInterdiff)
		return made({ "--ignore-all-space" }, {})
	end
	function command.ignore_space_change()
		--: returns(OfJjInterdiff)
		return made({ "--ignore-space-change" }, {})
	end
	function command.repository(value)
		--: is(value, String)
		--: returns(OfJjInterdiff)
		return made({ "--repository", words.checked_text(value) }, {  })
	end
	function command.ignore_working_copy()
		--: returns(OfJjInterdiff)
		return made({ "--ignore-working-copy" }, {})
	end
	function command.no_integrate_operation()
		--: returns(OfJjInterdiff)
		return made({ "--no-integrate-operation" }, {})
	end
	function command.ignore_immutable()
		--: returns(OfJjInterdiff)
		return made({ "--ignore-immutable" }, {})
	end
	function command.at_operation(value)
		--: is(value, String)
		--: returns(OfJjInterdiff)
		return made({ "--at-operation", words.checked_text(value) }, {  })
	end
	function command.debug()
		--: returns(OfJjInterdiff)
		return made({ "--debug" }, {})
	end
	function command.color(value)
		--: is(value, OneOf("always", "never", "debug", "auto"))
		--: returns(OfJjInterdiff)
		return made({ "--color", value }, {  })
	end
	function command.quiet()
		--: returns(OfJjInterdiff)
		return made({ "--quiet" }, {})
	end
	function command.no_pager()
		--: returns(OfJjInterdiff)
		return made({ "--no-pager" }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfJjInterdiff)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.config_file(value)
		--: is(value, Place)
		--: returns(OfJjInterdiff)
		return made({ "--config-file", value.path }, { value })
	end
	M.interdiff = command
end

--: OfJjLog = { is = "jj log", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfJjLog, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfJjLog)
		return { is = "jj log", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfJjLog))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("jj", { "log" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfJjLog)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfJjLog)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfJjLog)
		return made({ words.checked_text(value) }, {})
	end
	function command.revision(value)
		--: is(value, String)
		--: returns(OfJjLog)
		return made({ "--revision", words.checked_text(value) }, {  })
	end
	function command.limit(value)
		--: is(value, String)
		--: returns(OfJjLog)
		return made({ "--limit", words.checked_text(value) }, {  })
	end
	function command.reversed()
		--: returns(OfJjLog)
		return made({ "--reversed" }, {})
	end
	function command.no_graph()
		--: returns(OfJjLog)
		return made({ "--no-graph" }, {})
	end
	function command.template(value)
		--: is(value, String)
		--: returns(OfJjLog)
		return made({ "--template", words.checked_text(value) }, {  })
	end
	function command.patch()
		--: returns(OfJjLog)
		return made({ "--patch" }, {})
	end
	function command.count()
		--: returns(OfJjLog)
		return made({ "--count" }, {})
	end
	function command.help()
		--: returns(OfJjLog)
		return made({ "--help" }, {})
	end
	function command.summary()
		--: returns(OfJjLog)
		return made({ "--summary" }, {})
	end
	function command.stat()
		--: returns(OfJjLog)
		return made({ "--stat" }, {})
	end
	function command.types()
		--: returns(OfJjLog)
		return made({ "--types" }, {})
	end
	function command.name_only()
		--: returns(OfJjLog)
		return made({ "--name-only" }, {})
	end
	function command.e(value)
		--: is(value, String)
		--: returns(OfJjLog)
		return made({ "-e" .. words.checked_text(value) }, {  })
	end
	function command.git()
		--: returns(OfJjLog)
		return made({ "--git" }, {})
	end
	function command.color_words()
		--: returns(OfJjLog)
		return made({ "--color-words" }, {})
	end
	function command.tool(value)
		--: is(value, String)
		--: returns(OfJjLog)
		return made({ "--tool", words.checked_text(value) }, {  })
	end
	function command.context(value)
		--: is(value, String)
		--: returns(OfJjLog)
		return made({ "--context", words.checked_text(value) }, {  })
	end
	function command.ignore_all_space()
		--: returns(OfJjLog)
		return made({ "--ignore-all-space" }, {})
	end
	function command.ignore_space_change()
		--: returns(OfJjLog)
		return made({ "--ignore-space-change" }, {})
	end
	function command.repository(value)
		--: is(value, String)
		--: returns(OfJjLog)
		return made({ "--repository", words.checked_text(value) }, {  })
	end
	function command.ignore_working_copy()
		--: returns(OfJjLog)
		return made({ "--ignore-working-copy" }, {})
	end
	function command.no_integrate_operation()
		--: returns(OfJjLog)
		return made({ "--no-integrate-operation" }, {})
	end
	function command.ignore_immutable()
		--: returns(OfJjLog)
		return made({ "--ignore-immutable" }, {})
	end
	function command.at_operation(value)
		--: is(value, String)
		--: returns(OfJjLog)
		return made({ "--at-operation", words.checked_text(value) }, {  })
	end
	function command.debug()
		--: returns(OfJjLog)
		return made({ "--debug" }, {})
	end
	function command.color(value)
		--: is(value, OneOf("always", "never", "debug", "auto"))
		--: returns(OfJjLog)
		return made({ "--color", value }, {  })
	end
	function command.quiet()
		--: returns(OfJjLog)
		return made({ "--quiet" }, {})
	end
	function command.no_pager()
		--: returns(OfJjLog)
		return made({ "--no-pager" }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfJjLog)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.config_file(value)
		--: is(value, Place)
		--: returns(OfJjLog)
		return made({ "--config-file", value.path }, { value })
	end
	M.log = command
end

--: OfJjMetaedit = { is = "jj metaedit", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfJjMetaedit, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfJjMetaedit)
		return { is = "jj metaedit", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfJjMetaedit))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("jj", { "metaedit" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfJjMetaedit)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfJjMetaedit)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfJjMetaedit)
		return made({ words.checked_text(value) }, {})
	end
	function command.update_change_id()
		--: returns(OfJjMetaedit)
		return made({ "--update-change-id" }, {})
	end
	function command.message(value)
		--: is(value, String)
		--: returns(OfJjMetaedit)
		return made({ "--message", words.checked_text(value) }, {  })
	end
	function command.update_author_timestamp()
		--: returns(OfJjMetaedit)
		return made({ "--update-author-timestamp" }, {})
	end
	function command.update_author()
		--: returns(OfJjMetaedit)
		return made({ "--update-author" }, {})
	end
	function command.author(value)
		--: is(value, String)
		--: returns(OfJjMetaedit)
		return made({ "--author", words.checked_text(value) }, {  })
	end
	function command.author_timestamp(value)
		--: is(value, String)
		--: returns(OfJjMetaedit)
		return made({ "--author-timestamp", words.checked_text(value) }, {  })
	end
	function command.force_rewrite()
		--: returns(OfJjMetaedit)
		return made({ "--force-rewrite" }, {})
	end
	function command.help()
		--: returns(OfJjMetaedit)
		return made({ "--help" }, {})
	end
	function command.repository(value)
		--: is(value, String)
		--: returns(OfJjMetaedit)
		return made({ "--repository", words.checked_text(value) }, {  })
	end
	function command.ignore_working_copy()
		--: returns(OfJjMetaedit)
		return made({ "--ignore-working-copy" }, {})
	end
	function command.no_integrate_operation()
		--: returns(OfJjMetaedit)
		return made({ "--no-integrate-operation" }, {})
	end
	function command.ignore_immutable()
		--: returns(OfJjMetaedit)
		return made({ "--ignore-immutable" }, {})
	end
	function command.at_operation(value)
		--: is(value, String)
		--: returns(OfJjMetaedit)
		return made({ "--at-operation", words.checked_text(value) }, {  })
	end
	function command.debug()
		--: returns(OfJjMetaedit)
		return made({ "--debug" }, {})
	end
	function command.color(value)
		--: is(value, OneOf("always", "never", "debug", "auto"))
		--: returns(OfJjMetaedit)
		return made({ "--color", value }, {  })
	end
	function command.quiet()
		--: returns(OfJjMetaedit)
		return made({ "--quiet" }, {})
	end
	function command.no_pager()
		--: returns(OfJjMetaedit)
		return made({ "--no-pager" }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfJjMetaedit)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.config_file(value)
		--: is(value, Place)
		--: returns(OfJjMetaedit)
		return made({ "--config-file", value.path }, { value })
	end
	M.metaedit = command
end

--: OfJjNew = { is = "jj new", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfJjNew, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfJjNew)
		return { is = "jj new", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfJjNew))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("jj", { "new" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfJjNew)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfJjNew)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfJjNew)
		return made({ words.checked_text(value) }, {})
	end
	function command.message(value)
		--: is(value, String)
		--: returns(OfJjNew)
		return made({ "--message", words.checked_text(value) }, {  })
	end
	function command.no_edit()
		--: returns(OfJjNew)
		return made({ "--no-edit" }, {})
	end
	function command.insert_after(value)
		--: is(value, String)
		--: returns(OfJjNew)
		return made({ "--insert-after", words.checked_text(value) }, {  })
	end
	function command.insert_before(value)
		--: is(value, String)
		--: returns(OfJjNew)
		return made({ "--insert-before", words.checked_text(value) }, {  })
	end
	function command.help()
		--: returns(OfJjNew)
		return made({ "--help" }, {})
	end
	function command.repository(value)
		--: is(value, String)
		--: returns(OfJjNew)
		return made({ "--repository", words.checked_text(value) }, {  })
	end
	function command.ignore_working_copy()
		--: returns(OfJjNew)
		return made({ "--ignore-working-copy" }, {})
	end
	function command.no_integrate_operation()
		--: returns(OfJjNew)
		return made({ "--no-integrate-operation" }, {})
	end
	function command.ignore_immutable()
		--: returns(OfJjNew)
		return made({ "--ignore-immutable" }, {})
	end
	function command.at_operation(value)
		--: is(value, String)
		--: returns(OfJjNew)
		return made({ "--at-operation", words.checked_text(value) }, {  })
	end
	function command.debug()
		--: returns(OfJjNew)
		return made({ "--debug" }, {})
	end
	function command.color(value)
		--: is(value, OneOf("always", "never", "debug", "auto"))
		--: returns(OfJjNew)
		return made({ "--color", value }, {  })
	end
	function command.quiet()
		--: returns(OfJjNew)
		return made({ "--quiet" }, {})
	end
	function command.no_pager()
		--: returns(OfJjNew)
		return made({ "--no-pager" }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfJjNew)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.config_file(value)
		--: is(value, Place)
		--: returns(OfJjNew)
		return made({ "--config-file", value.path }, { value })
	end
	M.new = command
end

--: OfJjNext = { is = "jj next", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfJjNext, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfJjNext)
		return { is = "jj next", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfJjNext))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("jj", { "next" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfJjNext)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfJjNext)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfJjNext)
		return made({ words.checked_text(value) }, {})
	end
	function command.edit()
		--: returns(OfJjNext)
		return made({ "--edit" }, {})
	end
	function command.no_edit()
		--: returns(OfJjNext)
		return made({ "--no-edit" }, {})
	end
	function command.conflict()
		--: returns(OfJjNext)
		return made({ "--conflict" }, {})
	end
	function command.help()
		--: returns(OfJjNext)
		return made({ "--help" }, {})
	end
	function command.repository(value)
		--: is(value, String)
		--: returns(OfJjNext)
		return made({ "--repository", words.checked_text(value) }, {  })
	end
	function command.ignore_working_copy()
		--: returns(OfJjNext)
		return made({ "--ignore-working-copy" }, {})
	end
	function command.no_integrate_operation()
		--: returns(OfJjNext)
		return made({ "--no-integrate-operation" }, {})
	end
	function command.ignore_immutable()
		--: returns(OfJjNext)
		return made({ "--ignore-immutable" }, {})
	end
	function command.at_operation(value)
		--: is(value, String)
		--: returns(OfJjNext)
		return made({ "--at-operation", words.checked_text(value) }, {  })
	end
	function command.debug()
		--: returns(OfJjNext)
		return made({ "--debug" }, {})
	end
	function command.color(value)
		--: is(value, OneOf("always", "never", "debug", "auto"))
		--: returns(OfJjNext)
		return made({ "--color", value }, {  })
	end
	function command.quiet()
		--: returns(OfJjNext)
		return made({ "--quiet" }, {})
	end
	function command.no_pager()
		--: returns(OfJjNext)
		return made({ "--no-pager" }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfJjNext)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.config_file(value)
		--: is(value, Place)
		--: returns(OfJjNext)
		return made({ "--config-file", value.path }, { value })
	end
	M.next = command
end

--: OfJjOperation = { is = "jj operation", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfJjOperation, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfJjOperation)
		return { is = "jj operation", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfJjOperation))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("jj", { "operation" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfJjOperation)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfJjOperation)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfJjOperation)
		return made({ words.checked_text(value) }, {})
	end
	function command.help()
		--: returns(OfJjOperation)
		return made({ "--help" }, {})
	end
	function command.repository(value)
		--: is(value, String)
		--: returns(OfJjOperation)
		return made({ "--repository", words.checked_text(value) }, {  })
	end
	function command.ignore_working_copy()
		--: returns(OfJjOperation)
		return made({ "--ignore-working-copy" }, {})
	end
	function command.no_integrate_operation()
		--: returns(OfJjOperation)
		return made({ "--no-integrate-operation" }, {})
	end
	function command.ignore_immutable()
		--: returns(OfJjOperation)
		return made({ "--ignore-immutable" }, {})
	end
	function command.at_operation(value)
		--: is(value, String)
		--: returns(OfJjOperation)
		return made({ "--at-operation", words.checked_text(value) }, {  })
	end
	function command.debug()
		--: returns(OfJjOperation)
		return made({ "--debug" }, {})
	end
	function command.color(value)
		--: is(value, OneOf("always", "never", "debug", "auto"))
		--: returns(OfJjOperation)
		return made({ "--color", value }, {  })
	end
	function command.quiet()
		--: returns(OfJjOperation)
		return made({ "--quiet" }, {})
	end
	function command.no_pager()
		--: returns(OfJjOperation)
		return made({ "--no-pager" }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfJjOperation)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.config_file(value)
		--: is(value, Place)
		--: returns(OfJjOperation)
		return made({ "--config-file", value.path }, { value })
	end
	M.operation = command
end

--: OfJjOperationAbandon = { is = "jj operation abandon", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfJjOperationAbandon, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfJjOperationAbandon)
		return { is = "jj operation abandon", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfJjOperationAbandon))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("jj", { "operation", "abandon" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfJjOperationAbandon)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfJjOperationAbandon)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfJjOperationAbandon)
		return made({ words.checked_text(value) }, {})
	end
	function command.help()
		--: returns(OfJjOperationAbandon)
		return made({ "--help" }, {})
	end
	function command.repository(value)
		--: is(value, String)
		--: returns(OfJjOperationAbandon)
		return made({ "--repository", words.checked_text(value) }, {  })
	end
	function command.ignore_working_copy()
		--: returns(OfJjOperationAbandon)
		return made({ "--ignore-working-copy" }, {})
	end
	function command.no_integrate_operation()
		--: returns(OfJjOperationAbandon)
		return made({ "--no-integrate-operation" }, {})
	end
	function command.ignore_immutable()
		--: returns(OfJjOperationAbandon)
		return made({ "--ignore-immutable" }, {})
	end
	function command.at_operation(value)
		--: is(value, String)
		--: returns(OfJjOperationAbandon)
		return made({ "--at-operation", words.checked_text(value) }, {  })
	end
	function command.debug()
		--: returns(OfJjOperationAbandon)
		return made({ "--debug" }, {})
	end
	function command.color(value)
		--: is(value, OneOf("always", "never", "debug", "auto"))
		--: returns(OfJjOperationAbandon)
		return made({ "--color", value }, {  })
	end
	function command.quiet()
		--: returns(OfJjOperationAbandon)
		return made({ "--quiet" }, {})
	end
	function command.no_pager()
		--: returns(OfJjOperationAbandon)
		return made({ "--no-pager" }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfJjOperationAbandon)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.config_file(value)
		--: is(value, Place)
		--: returns(OfJjOperationAbandon)
		return made({ "--config-file", value.path }, { value })
	end
	M.operation_abandon = command
end

--: OfJjOperationDiff = { is = "jj operation diff", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfJjOperationDiff, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfJjOperationDiff)
		return { is = "jj operation diff", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfJjOperationDiff))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("jj", { "operation", "diff" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfJjOperationDiff)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfJjOperationDiff)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfJjOperationDiff)
		return made({ words.checked_text(value) }, {})
	end
	function command.operation(value)
		--: is(value, String)
		--: returns(OfJjOperationDiff)
		return made({ "--operation", words.checked_text(value) }, {  })
	end
	function command.from(value)
		--: is(value, String)
		--: returns(OfJjOperationDiff)
		return made({ "--from", words.checked_text(value) }, {  })
	end
	function command.to(value)
		--: is(value, String)
		--: returns(OfJjOperationDiff)
		return made({ "--to", words.checked_text(value) }, {  })
	end
	function command.no_graph()
		--: returns(OfJjOperationDiff)
		return made({ "--no-graph" }, {})
	end
	function command.patch()
		--: returns(OfJjOperationDiff)
		return made({ "--patch" }, {})
	end
	function command.help()
		--: returns(OfJjOperationDiff)
		return made({ "--help" }, {})
	end
	function command.summary()
		--: returns(OfJjOperationDiff)
		return made({ "--summary" }, {})
	end
	function command.stat()
		--: returns(OfJjOperationDiff)
		return made({ "--stat" }, {})
	end
	function command.types()
		--: returns(OfJjOperationDiff)
		return made({ "--types" }, {})
	end
	function command.name_only()
		--: returns(OfJjOperationDiff)
		return made({ "--name-only" }, {})
	end
	function command.e(value)
		--: is(value, String)
		--: returns(OfJjOperationDiff)
		return made({ "-e" .. words.checked_text(value) }, {  })
	end
	function command.git()
		--: returns(OfJjOperationDiff)
		return made({ "--git" }, {})
	end
	function command.color_words()
		--: returns(OfJjOperationDiff)
		return made({ "--color-words" }, {})
	end
	function command.tool(value)
		--: is(value, String)
		--: returns(OfJjOperationDiff)
		return made({ "--tool", words.checked_text(value) }, {  })
	end
	function command.context(value)
		--: is(value, String)
		--: returns(OfJjOperationDiff)
		return made({ "--context", words.checked_text(value) }, {  })
	end
	function command.ignore_all_space()
		--: returns(OfJjOperationDiff)
		return made({ "--ignore-all-space" }, {})
	end
	function command.ignore_space_change()
		--: returns(OfJjOperationDiff)
		return made({ "--ignore-space-change" }, {})
	end
	function command.show_changes_in(value)
		--: is(value, String)
		--: returns(OfJjOperationDiff)
		return made({ "--show-changes-in", words.checked_text(value) }, {  })
	end
	function command.repository(value)
		--: is(value, String)
		--: returns(OfJjOperationDiff)
		return made({ "--repository", words.checked_text(value) }, {  })
	end
	function command.ignore_working_copy()
		--: returns(OfJjOperationDiff)
		return made({ "--ignore-working-copy" }, {})
	end
	function command.no_integrate_operation()
		--: returns(OfJjOperationDiff)
		return made({ "--no-integrate-operation" }, {})
	end
	function command.ignore_immutable()
		--: returns(OfJjOperationDiff)
		return made({ "--ignore-immutable" }, {})
	end
	function command.at_operation(value)
		--: is(value, String)
		--: returns(OfJjOperationDiff)
		return made({ "--at-operation", words.checked_text(value) }, {  })
	end
	function command.debug()
		--: returns(OfJjOperationDiff)
		return made({ "--debug" }, {})
	end
	function command.color(value)
		--: is(value, OneOf("always", "never", "debug", "auto"))
		--: returns(OfJjOperationDiff)
		return made({ "--color", value }, {  })
	end
	function command.quiet()
		--: returns(OfJjOperationDiff)
		return made({ "--quiet" }, {})
	end
	function command.no_pager()
		--: returns(OfJjOperationDiff)
		return made({ "--no-pager" }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfJjOperationDiff)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.config_file(value)
		--: is(value, Place)
		--: returns(OfJjOperationDiff)
		return made({ "--config-file", value.path }, { value })
	end
	M.operation_diff = command
end

--: OfJjOperationIntegrate = { is = "jj operation integrate", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfJjOperationIntegrate, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfJjOperationIntegrate)
		return { is = "jj operation integrate", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfJjOperationIntegrate))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("jj", { "operation", "integrate" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfJjOperationIntegrate)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfJjOperationIntegrate)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfJjOperationIntegrate)
		return made({ words.checked_text(value) }, {})
	end
	function command.help()
		--: returns(OfJjOperationIntegrate)
		return made({ "--help" }, {})
	end
	function command.repository(value)
		--: is(value, String)
		--: returns(OfJjOperationIntegrate)
		return made({ "--repository", words.checked_text(value) }, {  })
	end
	function command.ignore_working_copy()
		--: returns(OfJjOperationIntegrate)
		return made({ "--ignore-working-copy" }, {})
	end
	function command.no_integrate_operation()
		--: returns(OfJjOperationIntegrate)
		return made({ "--no-integrate-operation" }, {})
	end
	function command.ignore_immutable()
		--: returns(OfJjOperationIntegrate)
		return made({ "--ignore-immutable" }, {})
	end
	function command.at_operation(value)
		--: is(value, String)
		--: returns(OfJjOperationIntegrate)
		return made({ "--at-operation", words.checked_text(value) }, {  })
	end
	function command.debug()
		--: returns(OfJjOperationIntegrate)
		return made({ "--debug" }, {})
	end
	function command.color(value)
		--: is(value, OneOf("always", "never", "debug", "auto"))
		--: returns(OfJjOperationIntegrate)
		return made({ "--color", value }, {  })
	end
	function command.quiet()
		--: returns(OfJjOperationIntegrate)
		return made({ "--quiet" }, {})
	end
	function command.no_pager()
		--: returns(OfJjOperationIntegrate)
		return made({ "--no-pager" }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfJjOperationIntegrate)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.config_file(value)
		--: is(value, Place)
		--: returns(OfJjOperationIntegrate)
		return made({ "--config-file", value.path }, { value })
	end
	M.operation_integrate = command
end

--: OfJjOperationLog = { is = "jj operation log", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfJjOperationLog, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfJjOperationLog)
		return { is = "jj operation log", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfJjOperationLog))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("jj", { "operation", "log" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfJjOperationLog)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfJjOperationLog)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfJjOperationLog)
		return made({ words.checked_text(value) }, {})
	end
	function command.limit(value)
		--: is(value, String)
		--: returns(OfJjOperationLog)
		return made({ "--limit", words.checked_text(value) }, {  })
	end
	function command.reversed()
		--: returns(OfJjOperationLog)
		return made({ "--reversed" }, {})
	end
	function command.no_graph()
		--: returns(OfJjOperationLog)
		return made({ "--no-graph" }, {})
	end
	function command.template(value)
		--: is(value, String)
		--: returns(OfJjOperationLog)
		return made({ "--template", words.checked_text(value) }, {  })
	end
	function command.op_diff()
		--: returns(OfJjOperationLog)
		return made({ "--op-diff" }, {})
	end
	function command.patch()
		--: returns(OfJjOperationLog)
		return made({ "--patch" }, {})
	end
	function command.help()
		--: returns(OfJjOperationLog)
		return made({ "--help" }, {})
	end
	function command.summary()
		--: returns(OfJjOperationLog)
		return made({ "--summary" }, {})
	end
	function command.stat()
		--: returns(OfJjOperationLog)
		return made({ "--stat" }, {})
	end
	function command.types()
		--: returns(OfJjOperationLog)
		return made({ "--types" }, {})
	end
	function command.name_only()
		--: returns(OfJjOperationLog)
		return made({ "--name-only" }, {})
	end
	function command.e(value)
		--: is(value, String)
		--: returns(OfJjOperationLog)
		return made({ "-e" .. words.checked_text(value) }, {  })
	end
	function command.git()
		--: returns(OfJjOperationLog)
		return made({ "--git" }, {})
	end
	function command.color_words()
		--: returns(OfJjOperationLog)
		return made({ "--color-words" }, {})
	end
	function command.tool(value)
		--: is(value, String)
		--: returns(OfJjOperationLog)
		return made({ "--tool", words.checked_text(value) }, {  })
	end
	function command.context(value)
		--: is(value, String)
		--: returns(OfJjOperationLog)
		return made({ "--context", words.checked_text(value) }, {  })
	end
	function command.ignore_all_space()
		--: returns(OfJjOperationLog)
		return made({ "--ignore-all-space" }, {})
	end
	function command.ignore_space_change()
		--: returns(OfJjOperationLog)
		return made({ "--ignore-space-change" }, {})
	end
	function command.show_changes_in(value)
		--: is(value, String)
		--: returns(OfJjOperationLog)
		return made({ "--show-changes-in", words.checked_text(value) }, {  })
	end
	function command.repository(value)
		--: is(value, String)
		--: returns(OfJjOperationLog)
		return made({ "--repository", words.checked_text(value) }, {  })
	end
	function command.ignore_working_copy()
		--: returns(OfJjOperationLog)
		return made({ "--ignore-working-copy" }, {})
	end
	function command.no_integrate_operation()
		--: returns(OfJjOperationLog)
		return made({ "--no-integrate-operation" }, {})
	end
	function command.ignore_immutable()
		--: returns(OfJjOperationLog)
		return made({ "--ignore-immutable" }, {})
	end
	function command.at_operation(value)
		--: is(value, String)
		--: returns(OfJjOperationLog)
		return made({ "--at-operation", words.checked_text(value) }, {  })
	end
	function command.debug()
		--: returns(OfJjOperationLog)
		return made({ "--debug" }, {})
	end
	function command.color(value)
		--: is(value, OneOf("always", "never", "debug", "auto"))
		--: returns(OfJjOperationLog)
		return made({ "--color", value }, {  })
	end
	function command.quiet()
		--: returns(OfJjOperationLog)
		return made({ "--quiet" }, {})
	end
	function command.no_pager()
		--: returns(OfJjOperationLog)
		return made({ "--no-pager" }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfJjOperationLog)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.config_file(value)
		--: is(value, Place)
		--: returns(OfJjOperationLog)
		return made({ "--config-file", value.path }, { value })
	end
	M.operation_log = command
end

--: OfJjOperationRestore = { is = "jj operation restore", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfJjOperationRestore, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfJjOperationRestore)
		return { is = "jj operation restore", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfJjOperationRestore))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("jj", { "operation", "restore" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfJjOperationRestore)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfJjOperationRestore)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfJjOperationRestore)
		return made({ words.checked_text(value) }, {})
	end
	function command.what(value)
		--: is(value, String)
		--: returns(OfJjOperationRestore)
		return made({ "--what", words.checked_text(value) }, {  })
	end
	function command.help()
		--: returns(OfJjOperationRestore)
		return made({ "--help" }, {})
	end
	function command.repository(value)
		--: is(value, String)
		--: returns(OfJjOperationRestore)
		return made({ "--repository", words.checked_text(value) }, {  })
	end
	function command.ignore_working_copy()
		--: returns(OfJjOperationRestore)
		return made({ "--ignore-working-copy" }, {})
	end
	function command.no_integrate_operation()
		--: returns(OfJjOperationRestore)
		return made({ "--no-integrate-operation" }, {})
	end
	function command.ignore_immutable()
		--: returns(OfJjOperationRestore)
		return made({ "--ignore-immutable" }, {})
	end
	function command.at_operation(value)
		--: is(value, String)
		--: returns(OfJjOperationRestore)
		return made({ "--at-operation", words.checked_text(value) }, {  })
	end
	function command.debug()
		--: returns(OfJjOperationRestore)
		return made({ "--debug" }, {})
	end
	function command.color(value)
		--: is(value, OneOf("always", "never", "debug", "auto"))
		--: returns(OfJjOperationRestore)
		return made({ "--color", value }, {  })
	end
	function command.quiet()
		--: returns(OfJjOperationRestore)
		return made({ "--quiet" }, {})
	end
	function command.no_pager()
		--: returns(OfJjOperationRestore)
		return made({ "--no-pager" }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfJjOperationRestore)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.config_file(value)
		--: is(value, Place)
		--: returns(OfJjOperationRestore)
		return made({ "--config-file", value.path }, { value })
	end
	M.operation_restore = command
end

--: OfJjOperationRevert = { is = "jj operation revert", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfJjOperationRevert, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfJjOperationRevert)
		return { is = "jj operation revert", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfJjOperationRevert))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("jj", { "operation", "revert" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfJjOperationRevert)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfJjOperationRevert)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfJjOperationRevert)
		return made({ words.checked_text(value) }, {})
	end
	function command.what(value)
		--: is(value, String)
		--: returns(OfJjOperationRevert)
		return made({ "--what", words.checked_text(value) }, {  })
	end
	function command.help()
		--: returns(OfJjOperationRevert)
		return made({ "--help" }, {})
	end
	function command.repository(value)
		--: is(value, String)
		--: returns(OfJjOperationRevert)
		return made({ "--repository", words.checked_text(value) }, {  })
	end
	function command.ignore_working_copy()
		--: returns(OfJjOperationRevert)
		return made({ "--ignore-working-copy" }, {})
	end
	function command.no_integrate_operation()
		--: returns(OfJjOperationRevert)
		return made({ "--no-integrate-operation" }, {})
	end
	function command.ignore_immutable()
		--: returns(OfJjOperationRevert)
		return made({ "--ignore-immutable" }, {})
	end
	function command.at_operation(value)
		--: is(value, String)
		--: returns(OfJjOperationRevert)
		return made({ "--at-operation", words.checked_text(value) }, {  })
	end
	function command.debug()
		--: returns(OfJjOperationRevert)
		return made({ "--debug" }, {})
	end
	function command.color(value)
		--: is(value, OneOf("always", "never", "debug", "auto"))
		--: returns(OfJjOperationRevert)
		return made({ "--color", value }, {  })
	end
	function command.quiet()
		--: returns(OfJjOperationRevert)
		return made({ "--quiet" }, {})
	end
	function command.no_pager()
		--: returns(OfJjOperationRevert)
		return made({ "--no-pager" }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfJjOperationRevert)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.config_file(value)
		--: is(value, Place)
		--: returns(OfJjOperationRevert)
		return made({ "--config-file", value.path }, { value })
	end
	M.operation_revert = command
end

--: OfJjOperationShow = { is = "jj operation show", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfJjOperationShow, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfJjOperationShow)
		return { is = "jj operation show", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfJjOperationShow))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("jj", { "operation", "show" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfJjOperationShow)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfJjOperationShow)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfJjOperationShow)
		return made({ words.checked_text(value) }, {})
	end
	function command.no_graph()
		--: returns(OfJjOperationShow)
		return made({ "--no-graph" }, {})
	end
	function command.template(value)
		--: is(value, String)
		--: returns(OfJjOperationShow)
		return made({ "--template", words.checked_text(value) }, {  })
	end
	function command.patch()
		--: returns(OfJjOperationShow)
		return made({ "--patch" }, {})
	end
	function command.no_op_diff()
		--: returns(OfJjOperationShow)
		return made({ "--no-op-diff" }, {})
	end
	function command.help()
		--: returns(OfJjOperationShow)
		return made({ "--help" }, {})
	end
	function command.summary()
		--: returns(OfJjOperationShow)
		return made({ "--summary" }, {})
	end
	function command.stat()
		--: returns(OfJjOperationShow)
		return made({ "--stat" }, {})
	end
	function command.types()
		--: returns(OfJjOperationShow)
		return made({ "--types" }, {})
	end
	function command.name_only()
		--: returns(OfJjOperationShow)
		return made({ "--name-only" }, {})
	end
	function command.e(value)
		--: is(value, String)
		--: returns(OfJjOperationShow)
		return made({ "-e" .. words.checked_text(value) }, {  })
	end
	function command.git()
		--: returns(OfJjOperationShow)
		return made({ "--git" }, {})
	end
	function command.color_words()
		--: returns(OfJjOperationShow)
		return made({ "--color-words" }, {})
	end
	function command.tool(value)
		--: is(value, String)
		--: returns(OfJjOperationShow)
		return made({ "--tool", words.checked_text(value) }, {  })
	end
	function command.context(value)
		--: is(value, String)
		--: returns(OfJjOperationShow)
		return made({ "--context", words.checked_text(value) }, {  })
	end
	function command.ignore_all_space()
		--: returns(OfJjOperationShow)
		return made({ "--ignore-all-space" }, {})
	end
	function command.ignore_space_change()
		--: returns(OfJjOperationShow)
		return made({ "--ignore-space-change" }, {})
	end
	function command.show_changes_in(value)
		--: is(value, String)
		--: returns(OfJjOperationShow)
		return made({ "--show-changes-in", words.checked_text(value) }, {  })
	end
	function command.repository(value)
		--: is(value, String)
		--: returns(OfJjOperationShow)
		return made({ "--repository", words.checked_text(value) }, {  })
	end
	function command.ignore_working_copy()
		--: returns(OfJjOperationShow)
		return made({ "--ignore-working-copy" }, {})
	end
	function command.no_integrate_operation()
		--: returns(OfJjOperationShow)
		return made({ "--no-integrate-operation" }, {})
	end
	function command.ignore_immutable()
		--: returns(OfJjOperationShow)
		return made({ "--ignore-immutable" }, {})
	end
	function command.at_operation(value)
		--: is(value, String)
		--: returns(OfJjOperationShow)
		return made({ "--at-operation", words.checked_text(value) }, {  })
	end
	function command.debug()
		--: returns(OfJjOperationShow)
		return made({ "--debug" }, {})
	end
	function command.color(value)
		--: is(value, OneOf("always", "never", "debug", "auto"))
		--: returns(OfJjOperationShow)
		return made({ "--color", value }, {  })
	end
	function command.quiet()
		--: returns(OfJjOperationShow)
		return made({ "--quiet" }, {})
	end
	function command.no_pager()
		--: returns(OfJjOperationShow)
		return made({ "--no-pager" }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfJjOperationShow)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.config_file(value)
		--: is(value, Place)
		--: returns(OfJjOperationShow)
		return made({ "--config-file", value.path }, { value })
	end
	M.operation_show = command
end

--: OfJjParallelize = { is = "jj parallelize", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfJjParallelize, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfJjParallelize)
		return { is = "jj parallelize", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfJjParallelize))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("jj", { "parallelize" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfJjParallelize)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfJjParallelize)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfJjParallelize)
		return made({ words.checked_text(value) }, {})
	end
	function command.help()
		--: returns(OfJjParallelize)
		return made({ "--help" }, {})
	end
	function command.repository(value)
		--: is(value, String)
		--: returns(OfJjParallelize)
		return made({ "--repository", words.checked_text(value) }, {  })
	end
	function command.ignore_working_copy()
		--: returns(OfJjParallelize)
		return made({ "--ignore-working-copy" }, {})
	end
	function command.no_integrate_operation()
		--: returns(OfJjParallelize)
		return made({ "--no-integrate-operation" }, {})
	end
	function command.ignore_immutable()
		--: returns(OfJjParallelize)
		return made({ "--ignore-immutable" }, {})
	end
	function command.at_operation(value)
		--: is(value, String)
		--: returns(OfJjParallelize)
		return made({ "--at-operation", words.checked_text(value) }, {  })
	end
	function command.debug()
		--: returns(OfJjParallelize)
		return made({ "--debug" }, {})
	end
	function command.color(value)
		--: is(value, OneOf("always", "never", "debug", "auto"))
		--: returns(OfJjParallelize)
		return made({ "--color", value }, {  })
	end
	function command.quiet()
		--: returns(OfJjParallelize)
		return made({ "--quiet" }, {})
	end
	function command.no_pager()
		--: returns(OfJjParallelize)
		return made({ "--no-pager" }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfJjParallelize)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.config_file(value)
		--: is(value, Place)
		--: returns(OfJjParallelize)
		return made({ "--config-file", value.path }, { value })
	end
	M.parallelize = command
end

--: OfJjPrev = { is = "jj prev", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfJjPrev, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfJjPrev)
		return { is = "jj prev", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfJjPrev))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("jj", { "prev" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfJjPrev)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfJjPrev)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfJjPrev)
		return made({ words.checked_text(value) }, {})
	end
	function command.edit()
		--: returns(OfJjPrev)
		return made({ "--edit" }, {})
	end
	function command.no_edit()
		--: returns(OfJjPrev)
		return made({ "--no-edit" }, {})
	end
	function command.conflict()
		--: returns(OfJjPrev)
		return made({ "--conflict" }, {})
	end
	function command.help()
		--: returns(OfJjPrev)
		return made({ "--help" }, {})
	end
	function command.repository(value)
		--: is(value, String)
		--: returns(OfJjPrev)
		return made({ "--repository", words.checked_text(value) }, {  })
	end
	function command.ignore_working_copy()
		--: returns(OfJjPrev)
		return made({ "--ignore-working-copy" }, {})
	end
	function command.no_integrate_operation()
		--: returns(OfJjPrev)
		return made({ "--no-integrate-operation" }, {})
	end
	function command.ignore_immutable()
		--: returns(OfJjPrev)
		return made({ "--ignore-immutable" }, {})
	end
	function command.at_operation(value)
		--: is(value, String)
		--: returns(OfJjPrev)
		return made({ "--at-operation", words.checked_text(value) }, {  })
	end
	function command.debug()
		--: returns(OfJjPrev)
		return made({ "--debug" }, {})
	end
	function command.color(value)
		--: is(value, OneOf("always", "never", "debug", "auto"))
		--: returns(OfJjPrev)
		return made({ "--color", value }, {  })
	end
	function command.quiet()
		--: returns(OfJjPrev)
		return made({ "--quiet" }, {})
	end
	function command.no_pager()
		--: returns(OfJjPrev)
		return made({ "--no-pager" }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfJjPrev)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.config_file(value)
		--: is(value, Place)
		--: returns(OfJjPrev)
		return made({ "--config-file", value.path }, { value })
	end
	M.prev = command
end

--: OfJjRebase = { is = "jj rebase", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfJjRebase, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfJjRebase)
		return { is = "jj rebase", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfJjRebase))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("jj", { "rebase" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfJjRebase)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfJjRebase)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfJjRebase)
		return made({ words.checked_text(value) }, {})
	end
	function command.branch(value)
		--: is(value, String)
		--: returns(OfJjRebase)
		return made({ "--branch", words.checked_text(value) }, {  })
	end
	function command.source(value)
		--: is(value, String)
		--: returns(OfJjRebase)
		return made({ "--source", words.checked_text(value) }, {  })
	end
	function command.revision(value)
		--: is(value, String)
		--: returns(OfJjRebase)
		return made({ "--revision", words.checked_text(value) }, {  })
	end
	function command.onto(value)
		--: is(value, String)
		--: returns(OfJjRebase)
		return made({ "--onto", words.checked_text(value) }, {  })
	end
	function command.insert_after(value)
		--: is(value, String)
		--: returns(OfJjRebase)
		return made({ "--insert-after", words.checked_text(value) }, {  })
	end
	function command.insert_before(value)
		--: is(value, String)
		--: returns(OfJjRebase)
		return made({ "--insert-before", words.checked_text(value) }, {  })
	end
	function command.skip_emptied()
		--: returns(OfJjRebase)
		return made({ "--skip-emptied" }, {})
	end
	function command.keep_divergent()
		--: returns(OfJjRebase)
		return made({ "--keep-divergent" }, {})
	end
	function command.simplify_parents()
		--: returns(OfJjRebase)
		return made({ "--simplify-parents" }, {})
	end
	function command.help()
		--: returns(OfJjRebase)
		return made({ "--help" }, {})
	end
	function command.repository(value)
		--: is(value, String)
		--: returns(OfJjRebase)
		return made({ "--repository", words.checked_text(value) }, {  })
	end
	function command.ignore_working_copy()
		--: returns(OfJjRebase)
		return made({ "--ignore-working-copy" }, {})
	end
	function command.no_integrate_operation()
		--: returns(OfJjRebase)
		return made({ "--no-integrate-operation" }, {})
	end
	function command.ignore_immutable()
		--: returns(OfJjRebase)
		return made({ "--ignore-immutable" }, {})
	end
	function command.at_operation(value)
		--: is(value, String)
		--: returns(OfJjRebase)
		return made({ "--at-operation", words.checked_text(value) }, {  })
	end
	function command.debug()
		--: returns(OfJjRebase)
		return made({ "--debug" }, {})
	end
	function command.color(value)
		--: is(value, OneOf("always", "never", "debug", "auto"))
		--: returns(OfJjRebase)
		return made({ "--color", value }, {  })
	end
	function command.quiet()
		--: returns(OfJjRebase)
		return made({ "--quiet" }, {})
	end
	function command.no_pager()
		--: returns(OfJjRebase)
		return made({ "--no-pager" }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfJjRebase)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.config_file(value)
		--: is(value, Place)
		--: returns(OfJjRebase)
		return made({ "--config-file", value.path }, { value })
	end
	M.rebase = command
end

--: OfJjRedo = { is = "jj redo", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfJjRedo, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfJjRedo)
		return { is = "jj redo", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfJjRedo))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("jj", { "redo" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfJjRedo)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfJjRedo)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfJjRedo)
		return made({ words.checked_text(value) }, {})
	end
	function command.allow_cross_workspace()
		--: returns(OfJjRedo)
		return made({ "--allow-cross-workspace" }, {})
	end
	function command.help()
		--: returns(OfJjRedo)
		return made({ "--help" }, {})
	end
	function command.repository(value)
		--: is(value, String)
		--: returns(OfJjRedo)
		return made({ "--repository", words.checked_text(value) }, {  })
	end
	function command.ignore_working_copy()
		--: returns(OfJjRedo)
		return made({ "--ignore-working-copy" }, {})
	end
	function command.no_integrate_operation()
		--: returns(OfJjRedo)
		return made({ "--no-integrate-operation" }, {})
	end
	function command.ignore_immutable()
		--: returns(OfJjRedo)
		return made({ "--ignore-immutable" }, {})
	end
	function command.at_operation(value)
		--: is(value, String)
		--: returns(OfJjRedo)
		return made({ "--at-operation", words.checked_text(value) }, {  })
	end
	function command.debug()
		--: returns(OfJjRedo)
		return made({ "--debug" }, {})
	end
	function command.color(value)
		--: is(value, OneOf("always", "never", "debug", "auto"))
		--: returns(OfJjRedo)
		return made({ "--color", value }, {  })
	end
	function command.quiet()
		--: returns(OfJjRedo)
		return made({ "--quiet" }, {})
	end
	function command.no_pager()
		--: returns(OfJjRedo)
		return made({ "--no-pager" }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfJjRedo)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.config_file(value)
		--: is(value, Place)
		--: returns(OfJjRedo)
		return made({ "--config-file", value.path }, { value })
	end
	M.redo = command
end

--: OfJjResolve = { is = "jj resolve", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfJjResolve, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfJjResolve)
		return { is = "jj resolve", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfJjResolve))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("jj", { "resolve" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfJjResolve)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfJjResolve)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfJjResolve)
		return made({ words.checked_text(value) }, {})
	end
	function command.revision(value)
		--: is(value, String)
		--: returns(OfJjResolve)
		return made({ "--revision", words.checked_text(value) }, {  })
	end
	function command.list()
		--: returns(OfJjResolve)
		return made({ "--list" }, {})
	end
	function command.tool(value)
		--: is(value, String)
		--: returns(OfJjResolve)
		return made({ "--tool", words.checked_text(value) }, {  })
	end
	function command.help()
		--: returns(OfJjResolve)
		return made({ "--help" }, {})
	end
	function command.repository(value)
		--: is(value, String)
		--: returns(OfJjResolve)
		return made({ "--repository", words.checked_text(value) }, {  })
	end
	function command.ignore_working_copy()
		--: returns(OfJjResolve)
		return made({ "--ignore-working-copy" }, {})
	end
	function command.no_integrate_operation()
		--: returns(OfJjResolve)
		return made({ "--no-integrate-operation" }, {})
	end
	function command.ignore_immutable()
		--: returns(OfJjResolve)
		return made({ "--ignore-immutable" }, {})
	end
	function command.at_operation(value)
		--: is(value, String)
		--: returns(OfJjResolve)
		return made({ "--at-operation", words.checked_text(value) }, {  })
	end
	function command.debug()
		--: returns(OfJjResolve)
		return made({ "--debug" }, {})
	end
	function command.color(value)
		--: is(value, OneOf("always", "never", "debug", "auto"))
		--: returns(OfJjResolve)
		return made({ "--color", value }, {  })
	end
	function command.quiet()
		--: returns(OfJjResolve)
		return made({ "--quiet" }, {})
	end
	function command.no_pager()
		--: returns(OfJjResolve)
		return made({ "--no-pager" }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfJjResolve)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.config_file(value)
		--: is(value, Place)
		--: returns(OfJjResolve)
		return made({ "--config-file", value.path }, { value })
	end
	M.resolve = command
end

--: OfJjRestore = { is = "jj restore", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfJjRestore, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfJjRestore)
		return { is = "jj restore", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfJjRestore))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("jj", { "restore" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfJjRestore)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfJjRestore)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfJjRestore)
		return made({ words.checked_text(value) }, {})
	end
	function command.from(value)
		--: is(value, String)
		--: returns(OfJjRestore)
		return made({ "--from", words.checked_text(value) }, {  })
	end
	function command.into(value)
		--: is(value, String)
		--: returns(OfJjRestore)
		return made({ "--into", words.checked_text(value) }, {  })
	end
	function command.changes_in(value)
		--: is(value, String)
		--: returns(OfJjRestore)
		return made({ "--changes-in", words.checked_text(value) }, {  })
	end
	function command.interactive()
		--: returns(OfJjRestore)
		return made({ "--interactive" }, {})
	end
	function command.tool(value)
		--: is(value, String)
		--: returns(OfJjRestore)
		return made({ "--tool", words.checked_text(value) }, {  })
	end
	function command.restore_descendants()
		--: returns(OfJjRestore)
		return made({ "--restore-descendants" }, {})
	end
	function command.help()
		--: returns(OfJjRestore)
		return made({ "--help" }, {})
	end
	function command.repository(value)
		--: is(value, String)
		--: returns(OfJjRestore)
		return made({ "--repository", words.checked_text(value) }, {  })
	end
	function command.ignore_working_copy()
		--: returns(OfJjRestore)
		return made({ "--ignore-working-copy" }, {})
	end
	function command.no_integrate_operation()
		--: returns(OfJjRestore)
		return made({ "--no-integrate-operation" }, {})
	end
	function command.ignore_immutable()
		--: returns(OfJjRestore)
		return made({ "--ignore-immutable" }, {})
	end
	function command.at_operation(value)
		--: is(value, String)
		--: returns(OfJjRestore)
		return made({ "--at-operation", words.checked_text(value) }, {  })
	end
	function command.debug()
		--: returns(OfJjRestore)
		return made({ "--debug" }, {})
	end
	function command.color(value)
		--: is(value, OneOf("always", "never", "debug", "auto"))
		--: returns(OfJjRestore)
		return made({ "--color", value }, {  })
	end
	function command.quiet()
		--: returns(OfJjRestore)
		return made({ "--quiet" }, {})
	end
	function command.no_pager()
		--: returns(OfJjRestore)
		return made({ "--no-pager" }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfJjRestore)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.config_file(value)
		--: is(value, Place)
		--: returns(OfJjRestore)
		return made({ "--config-file", value.path }, { value })
	end
	M.restore = command
end

--: OfJjRevert = { is = "jj revert", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfJjRevert, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfJjRevert)
		return { is = "jj revert", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfJjRevert))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("jj", { "revert" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfJjRevert)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfJjRevert)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfJjRevert)
		return made({ words.checked_text(value) }, {})
	end
	function command.revision()
		--: returns(OfJjRevert)
		return made({ "--revision" }, {})
	end
	function command.revision_(value)
		--: is(value, String)
		--: returns(OfJjRevert)
		return made({ "--revision", words.checked_text(value) }, {  })
	end
	function command.onto(value)
		--: is(value, String)
		--: returns(OfJjRevert)
		return made({ "--onto", words.checked_text(value) }, {  })
	end
	function command.insert_after(value)
		--: is(value, String)
		--: returns(OfJjRevert)
		return made({ "--insert-after", words.checked_text(value) }, {  })
	end
	function command.insert_before(value)
		--: is(value, String)
		--: returns(OfJjRevert)
		return made({ "--insert-before", words.checked_text(value) }, {  })
	end
	function command.help()
		--: returns(OfJjRevert)
		return made({ "--help" }, {})
	end
	function command.repository(value)
		--: is(value, String)
		--: returns(OfJjRevert)
		return made({ "--repository", words.checked_text(value) }, {  })
	end
	function command.ignore_working_copy()
		--: returns(OfJjRevert)
		return made({ "--ignore-working-copy" }, {})
	end
	function command.no_integrate_operation()
		--: returns(OfJjRevert)
		return made({ "--no-integrate-operation" }, {})
	end
	function command.ignore_immutable()
		--: returns(OfJjRevert)
		return made({ "--ignore-immutable" }, {})
	end
	function command.at_operation(value)
		--: is(value, String)
		--: returns(OfJjRevert)
		return made({ "--at-operation", words.checked_text(value) }, {  })
	end
	function command.debug()
		--: returns(OfJjRevert)
		return made({ "--debug" }, {})
	end
	function command.color(value)
		--: is(value, OneOf("always", "never", "debug", "auto"))
		--: returns(OfJjRevert)
		return made({ "--color", value }, {  })
	end
	function command.quiet()
		--: returns(OfJjRevert)
		return made({ "--quiet" }, {})
	end
	function command.no_pager()
		--: returns(OfJjRevert)
		return made({ "--no-pager" }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfJjRevert)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.config_file(value)
		--: is(value, Place)
		--: returns(OfJjRevert)
		return made({ "--config-file", value.path }, { value })
	end
	M.revert = command
end

--: OfJjRoot = { is = "jj root", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfJjRoot, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfJjRoot)
		return { is = "jj root", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfJjRoot))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("jj", { "root" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfJjRoot)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfJjRoot)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfJjRoot)
		return made({ words.checked_text(value) }, {})
	end
	function command.help()
		--: returns(OfJjRoot)
		return made({ "--help" }, {})
	end
	function command.repository(value)
		--: is(value, String)
		--: returns(OfJjRoot)
		return made({ "--repository", words.checked_text(value) }, {  })
	end
	function command.ignore_working_copy()
		--: returns(OfJjRoot)
		return made({ "--ignore-working-copy" }, {})
	end
	function command.no_integrate_operation()
		--: returns(OfJjRoot)
		return made({ "--no-integrate-operation" }, {})
	end
	function command.ignore_immutable()
		--: returns(OfJjRoot)
		return made({ "--ignore-immutable" }, {})
	end
	function command.at_operation(value)
		--: is(value, String)
		--: returns(OfJjRoot)
		return made({ "--at-operation", words.checked_text(value) }, {  })
	end
	function command.debug()
		--: returns(OfJjRoot)
		return made({ "--debug" }, {})
	end
	function command.color(value)
		--: is(value, OneOf("always", "never", "debug", "auto"))
		--: returns(OfJjRoot)
		return made({ "--color", value }, {  })
	end
	function command.quiet()
		--: returns(OfJjRoot)
		return made({ "--quiet" }, {})
	end
	function command.no_pager()
		--: returns(OfJjRoot)
		return made({ "--no-pager" }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfJjRoot)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.config_file(value)
		--: is(value, Place)
		--: returns(OfJjRoot)
		return made({ "--config-file", value.path }, { value })
	end
	M.root = command
end

--: OfJjRun = { is = "jj run", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfJjRun, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfJjRun)
		return { is = "jj run", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfJjRun))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("jj", { "run" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfJjRun)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfJjRun)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfJjRun)
		return made({ words.checked_text(value) }, {})
	end
	function command.revision(value)
		--: is(value, String)
		--: returns(OfJjRun)
		return made({ "--revision", words.checked_text(value) }, {  })
	end
	function command.jobs(value)
		--: is(value, String)
		--: returns(OfJjRun)
		return made({ "--jobs", words.checked_text(value) }, {  })
	end
	function command.root()
		--: returns(OfJjRun)
		return made({ "--root" }, {})
	end
	function command.clean()
		--: returns(OfJjRun)
		return made({ "--clean" }, {})
	end
	function command.restore_descendants()
		--: returns(OfJjRun)
		return made({ "--restore-descendants" }, {})
	end
	function command.passthrough()
		--: returns(OfJjRun)
		return made({ "--passthrough" }, {})
	end
	function command.ignore_changes()
		--: returns(OfJjRun)
		return made({ "--ignore-changes" }, {})
	end
	function command.ignore_errors()
		--: returns(OfJjRun)
		return made({ "--ignore-errors" }, {})
	end
	function command.sparse_patterns(value)
		--: is(value, String)
		--: returns(OfJjRun)
		return made({ "--sparse-patterns", words.checked_text(value) }, {  })
	end
	function command.help()
		--: returns(OfJjRun)
		return made({ "--help" }, {})
	end
	function command.repository(value)
		--: is(value, String)
		--: returns(OfJjRun)
		return made({ "--repository", words.checked_text(value) }, {  })
	end
	function command.ignore_working_copy()
		--: returns(OfJjRun)
		return made({ "--ignore-working-copy" }, {})
	end
	function command.no_integrate_operation()
		--: returns(OfJjRun)
		return made({ "--no-integrate-operation" }, {})
	end
	function command.ignore_immutable()
		--: returns(OfJjRun)
		return made({ "--ignore-immutable" }, {})
	end
	function command.at_operation(value)
		--: is(value, String)
		--: returns(OfJjRun)
		return made({ "--at-operation", words.checked_text(value) }, {  })
	end
	function command.debug()
		--: returns(OfJjRun)
		return made({ "--debug" }, {})
	end
	function command.color(value)
		--: is(value, OneOf("always", "never", "debug", "auto"))
		--: returns(OfJjRun)
		return made({ "--color", value }, {  })
	end
	function command.quiet()
		--: returns(OfJjRun)
		return made({ "--quiet" }, {})
	end
	function command.no_pager()
		--: returns(OfJjRun)
		return made({ "--no-pager" }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfJjRun)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.config_file(value)
		--: is(value, Place)
		--: returns(OfJjRun)
		return made({ "--config-file", value.path }, { value })
	end
	M.run = command
end

--: OfJjShow = { is = "jj show", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfJjShow, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfJjShow)
		return { is = "jj show", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfJjShow))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("jj", { "show" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfJjShow)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfJjShow)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfJjShow)
		return made({ words.checked_text(value) }, {})
	end
	function command.reversed()
		--: returns(OfJjShow)
		return made({ "--reversed" }, {})
	end
	function command.template(value)
		--: is(value, String)
		--: returns(OfJjShow)
		return made({ "--template", words.checked_text(value) }, {  })
	end
	function command.help()
		--: returns(OfJjShow)
		return made({ "--help" }, {})
	end
	function command.summary()
		--: returns(OfJjShow)
		return made({ "--summary" }, {})
	end
	function command.stat()
		--: returns(OfJjShow)
		return made({ "--stat" }, {})
	end
	function command.types()
		--: returns(OfJjShow)
		return made({ "--types" }, {})
	end
	function command.name_only()
		--: returns(OfJjShow)
		return made({ "--name-only" }, {})
	end
	function command.e(value)
		--: is(value, String)
		--: returns(OfJjShow)
		return made({ "-e" .. words.checked_text(value) }, {  })
	end
	function command.git()
		--: returns(OfJjShow)
		return made({ "--git" }, {})
	end
	function command.color_words()
		--: returns(OfJjShow)
		return made({ "--color-words" }, {})
	end
	function command.tool(value)
		--: is(value, String)
		--: returns(OfJjShow)
		return made({ "--tool", words.checked_text(value) }, {  })
	end
	function command.context(value)
		--: is(value, String)
		--: returns(OfJjShow)
		return made({ "--context", words.checked_text(value) }, {  })
	end
	function command.ignore_all_space()
		--: returns(OfJjShow)
		return made({ "--ignore-all-space" }, {})
	end
	function command.ignore_space_change()
		--: returns(OfJjShow)
		return made({ "--ignore-space-change" }, {})
	end
	function command.no_patch()
		--: returns(OfJjShow)
		return made({ "--no-patch" }, {})
	end
	function command.repository(value)
		--: is(value, String)
		--: returns(OfJjShow)
		return made({ "--repository", words.checked_text(value) }, {  })
	end
	function command.ignore_working_copy()
		--: returns(OfJjShow)
		return made({ "--ignore-working-copy" }, {})
	end
	function command.no_integrate_operation()
		--: returns(OfJjShow)
		return made({ "--no-integrate-operation" }, {})
	end
	function command.ignore_immutable()
		--: returns(OfJjShow)
		return made({ "--ignore-immutable" }, {})
	end
	function command.at_operation(value)
		--: is(value, String)
		--: returns(OfJjShow)
		return made({ "--at-operation", words.checked_text(value) }, {  })
	end
	function command.debug()
		--: returns(OfJjShow)
		return made({ "--debug" }, {})
	end
	function command.color(value)
		--: is(value, OneOf("always", "never", "debug", "auto"))
		--: returns(OfJjShow)
		return made({ "--color", value }, {  })
	end
	function command.quiet()
		--: returns(OfJjShow)
		return made({ "--quiet" }, {})
	end
	function command.no_pager()
		--: returns(OfJjShow)
		return made({ "--no-pager" }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfJjShow)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.config_file(value)
		--: is(value, Place)
		--: returns(OfJjShow)
		return made({ "--config-file", value.path }, { value })
	end
	M.show = command
end

--: OfJjSign = { is = "jj sign", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfJjSign, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfJjSign)
		return { is = "jj sign", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfJjSign))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("jj", { "sign" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfJjSign)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfJjSign)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfJjSign)
		return made({ words.checked_text(value) }, {})
	end
	function command.revision(value)
		--: is(value, String)
		--: returns(OfJjSign)
		return made({ "--revision", words.checked_text(value) }, {  })
	end
	function command.key(value)
		--: is(value, String)
		--: returns(OfJjSign)
		return made({ "--key", words.checked_text(value) }, {  })
	end
	function command.help()
		--: returns(OfJjSign)
		return made({ "--help" }, {})
	end
	function command.repository(value)
		--: is(value, String)
		--: returns(OfJjSign)
		return made({ "--repository", words.checked_text(value) }, {  })
	end
	function command.ignore_working_copy()
		--: returns(OfJjSign)
		return made({ "--ignore-working-copy" }, {})
	end
	function command.no_integrate_operation()
		--: returns(OfJjSign)
		return made({ "--no-integrate-operation" }, {})
	end
	function command.ignore_immutable()
		--: returns(OfJjSign)
		return made({ "--ignore-immutable" }, {})
	end
	function command.at_operation(value)
		--: is(value, String)
		--: returns(OfJjSign)
		return made({ "--at-operation", words.checked_text(value) }, {  })
	end
	function command.debug()
		--: returns(OfJjSign)
		return made({ "--debug" }, {})
	end
	function command.color(value)
		--: is(value, OneOf("always", "never", "debug", "auto"))
		--: returns(OfJjSign)
		return made({ "--color", value }, {  })
	end
	function command.quiet()
		--: returns(OfJjSign)
		return made({ "--quiet" }, {})
	end
	function command.no_pager()
		--: returns(OfJjSign)
		return made({ "--no-pager" }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfJjSign)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.config_file(value)
		--: is(value, Place)
		--: returns(OfJjSign)
		return made({ "--config-file", value.path }, { value })
	end
	M.sign = command
end

--: OfJjSimplifyParents = { is = "jj simplify-parents", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfJjSimplifyParents, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfJjSimplifyParents)
		return { is = "jj simplify-parents", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfJjSimplifyParents))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("jj", { "simplify-parents" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfJjSimplifyParents)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfJjSimplifyParents)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfJjSimplifyParents)
		return made({ words.checked_text(value) }, {})
	end
	function command.source(value)
		--: is(value, String)
		--: returns(OfJjSimplifyParents)
		return made({ "--source", words.checked_text(value) }, {  })
	end
	function command.revision(value)
		--: is(value, String)
		--: returns(OfJjSimplifyParents)
		return made({ "--revision", words.checked_text(value) }, {  })
	end
	function command.help()
		--: returns(OfJjSimplifyParents)
		return made({ "--help" }, {})
	end
	function command.repository(value)
		--: is(value, String)
		--: returns(OfJjSimplifyParents)
		return made({ "--repository", words.checked_text(value) }, {  })
	end
	function command.ignore_working_copy()
		--: returns(OfJjSimplifyParents)
		return made({ "--ignore-working-copy" }, {})
	end
	function command.no_integrate_operation()
		--: returns(OfJjSimplifyParents)
		return made({ "--no-integrate-operation" }, {})
	end
	function command.ignore_immutable()
		--: returns(OfJjSimplifyParents)
		return made({ "--ignore-immutable" }, {})
	end
	function command.at_operation(value)
		--: is(value, String)
		--: returns(OfJjSimplifyParents)
		return made({ "--at-operation", words.checked_text(value) }, {  })
	end
	function command.debug()
		--: returns(OfJjSimplifyParents)
		return made({ "--debug" }, {})
	end
	function command.color(value)
		--: is(value, OneOf("always", "never", "debug", "auto"))
		--: returns(OfJjSimplifyParents)
		return made({ "--color", value }, {  })
	end
	function command.quiet()
		--: returns(OfJjSimplifyParents)
		return made({ "--quiet" }, {})
	end
	function command.no_pager()
		--: returns(OfJjSimplifyParents)
		return made({ "--no-pager" }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfJjSimplifyParents)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.config_file(value)
		--: is(value, Place)
		--: returns(OfJjSimplifyParents)
		return made({ "--config-file", value.path }, { value })
	end
	M.simplify_parents = command
end

--: OfJjSparse = { is = "jj sparse", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfJjSparse, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfJjSparse)
		return { is = "jj sparse", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfJjSparse))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("jj", { "sparse" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfJjSparse)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfJjSparse)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfJjSparse)
		return made({ words.checked_text(value) }, {})
	end
	function command.help()
		--: returns(OfJjSparse)
		return made({ "--help" }, {})
	end
	function command.repository(value)
		--: is(value, String)
		--: returns(OfJjSparse)
		return made({ "--repository", words.checked_text(value) }, {  })
	end
	function command.ignore_working_copy()
		--: returns(OfJjSparse)
		return made({ "--ignore-working-copy" }, {})
	end
	function command.no_integrate_operation()
		--: returns(OfJjSparse)
		return made({ "--no-integrate-operation" }, {})
	end
	function command.ignore_immutable()
		--: returns(OfJjSparse)
		return made({ "--ignore-immutable" }, {})
	end
	function command.at_operation(value)
		--: is(value, String)
		--: returns(OfJjSparse)
		return made({ "--at-operation", words.checked_text(value) }, {  })
	end
	function command.debug()
		--: returns(OfJjSparse)
		return made({ "--debug" }, {})
	end
	function command.color(value)
		--: is(value, OneOf("always", "never", "debug", "auto"))
		--: returns(OfJjSparse)
		return made({ "--color", value }, {  })
	end
	function command.quiet()
		--: returns(OfJjSparse)
		return made({ "--quiet" }, {})
	end
	function command.no_pager()
		--: returns(OfJjSparse)
		return made({ "--no-pager" }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfJjSparse)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.config_file(value)
		--: is(value, Place)
		--: returns(OfJjSparse)
		return made({ "--config-file", value.path }, { value })
	end
	M.sparse = command
end

--: OfJjSparseEdit = { is = "jj sparse edit", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfJjSparseEdit, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfJjSparseEdit)
		return { is = "jj sparse edit", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfJjSparseEdit))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("jj", { "sparse", "edit" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfJjSparseEdit)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfJjSparseEdit)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfJjSparseEdit)
		return made({ words.checked_text(value) }, {})
	end
	function command.help()
		--: returns(OfJjSparseEdit)
		return made({ "--help" }, {})
	end
	function command.repository(value)
		--: is(value, String)
		--: returns(OfJjSparseEdit)
		return made({ "--repository", words.checked_text(value) }, {  })
	end
	function command.ignore_working_copy()
		--: returns(OfJjSparseEdit)
		return made({ "--ignore-working-copy" }, {})
	end
	function command.no_integrate_operation()
		--: returns(OfJjSparseEdit)
		return made({ "--no-integrate-operation" }, {})
	end
	function command.ignore_immutable()
		--: returns(OfJjSparseEdit)
		return made({ "--ignore-immutable" }, {})
	end
	function command.at_operation(value)
		--: is(value, String)
		--: returns(OfJjSparseEdit)
		return made({ "--at-operation", words.checked_text(value) }, {  })
	end
	function command.debug()
		--: returns(OfJjSparseEdit)
		return made({ "--debug" }, {})
	end
	function command.color(value)
		--: is(value, OneOf("always", "never", "debug", "auto"))
		--: returns(OfJjSparseEdit)
		return made({ "--color", value }, {  })
	end
	function command.quiet()
		--: returns(OfJjSparseEdit)
		return made({ "--quiet" }, {})
	end
	function command.no_pager()
		--: returns(OfJjSparseEdit)
		return made({ "--no-pager" }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfJjSparseEdit)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.config_file(value)
		--: is(value, Place)
		--: returns(OfJjSparseEdit)
		return made({ "--config-file", value.path }, { value })
	end
	M.sparse_edit = command
end

--: OfJjSparseList = { is = "jj sparse list", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfJjSparseList, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfJjSparseList)
		return { is = "jj sparse list", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfJjSparseList))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("jj", { "sparse", "list" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfJjSparseList)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfJjSparseList)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfJjSparseList)
		return made({ words.checked_text(value) }, {})
	end
	function command.help()
		--: returns(OfJjSparseList)
		return made({ "--help" }, {})
	end
	function command.repository(value)
		--: is(value, String)
		--: returns(OfJjSparseList)
		return made({ "--repository", words.checked_text(value) }, {  })
	end
	function command.ignore_working_copy()
		--: returns(OfJjSparseList)
		return made({ "--ignore-working-copy" }, {})
	end
	function command.no_integrate_operation()
		--: returns(OfJjSparseList)
		return made({ "--no-integrate-operation" }, {})
	end
	function command.ignore_immutable()
		--: returns(OfJjSparseList)
		return made({ "--ignore-immutable" }, {})
	end
	function command.at_operation(value)
		--: is(value, String)
		--: returns(OfJjSparseList)
		return made({ "--at-operation", words.checked_text(value) }, {  })
	end
	function command.debug()
		--: returns(OfJjSparseList)
		return made({ "--debug" }, {})
	end
	function command.color(value)
		--: is(value, OneOf("always", "never", "debug", "auto"))
		--: returns(OfJjSparseList)
		return made({ "--color", value }, {  })
	end
	function command.quiet()
		--: returns(OfJjSparseList)
		return made({ "--quiet" }, {})
	end
	function command.no_pager()
		--: returns(OfJjSparseList)
		return made({ "--no-pager" }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfJjSparseList)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.config_file(value)
		--: is(value, Place)
		--: returns(OfJjSparseList)
		return made({ "--config-file", value.path }, { value })
	end
	M.sparse_list = command
end

--: OfJjSparseReset = { is = "jj sparse reset", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfJjSparseReset, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfJjSparseReset)
		return { is = "jj sparse reset", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfJjSparseReset))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("jj", { "sparse", "reset" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfJjSparseReset)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfJjSparseReset)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfJjSparseReset)
		return made({ words.checked_text(value) }, {})
	end
	function command.help()
		--: returns(OfJjSparseReset)
		return made({ "--help" }, {})
	end
	function command.repository(value)
		--: is(value, String)
		--: returns(OfJjSparseReset)
		return made({ "--repository", words.checked_text(value) }, {  })
	end
	function command.ignore_working_copy()
		--: returns(OfJjSparseReset)
		return made({ "--ignore-working-copy" }, {})
	end
	function command.no_integrate_operation()
		--: returns(OfJjSparseReset)
		return made({ "--no-integrate-operation" }, {})
	end
	function command.ignore_immutable()
		--: returns(OfJjSparseReset)
		return made({ "--ignore-immutable" }, {})
	end
	function command.at_operation(value)
		--: is(value, String)
		--: returns(OfJjSparseReset)
		return made({ "--at-operation", words.checked_text(value) }, {  })
	end
	function command.debug()
		--: returns(OfJjSparseReset)
		return made({ "--debug" }, {})
	end
	function command.color(value)
		--: is(value, OneOf("always", "never", "debug", "auto"))
		--: returns(OfJjSparseReset)
		return made({ "--color", value }, {  })
	end
	function command.quiet()
		--: returns(OfJjSparseReset)
		return made({ "--quiet" }, {})
	end
	function command.no_pager()
		--: returns(OfJjSparseReset)
		return made({ "--no-pager" }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfJjSparseReset)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.config_file(value)
		--: is(value, Place)
		--: returns(OfJjSparseReset)
		return made({ "--config-file", value.path }, { value })
	end
	M.sparse_reset = command
end

--: OfJjSparseSet = { is = "jj sparse set", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfJjSparseSet, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfJjSparseSet)
		return { is = "jj sparse set", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfJjSparseSet))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("jj", { "sparse", "set" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfJjSparseSet)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfJjSparseSet)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfJjSparseSet)
		return made({ words.checked_text(value) }, {})
	end
	function command.add(value)
		--: is(value, String)
		--: returns(OfJjSparseSet)
		return made({ "--add", words.checked_text(value) }, {  })
	end
	function command.remove(value)
		--: is(value, String)
		--: returns(OfJjSparseSet)
		return made({ "--remove", words.checked_text(value) }, {  })
	end
	function command.clear()
		--: returns(OfJjSparseSet)
		return made({ "--clear" }, {})
	end
	function command.help()
		--: returns(OfJjSparseSet)
		return made({ "--help" }, {})
	end
	function command.repository(value)
		--: is(value, String)
		--: returns(OfJjSparseSet)
		return made({ "--repository", words.checked_text(value) }, {  })
	end
	function command.ignore_working_copy()
		--: returns(OfJjSparseSet)
		return made({ "--ignore-working-copy" }, {})
	end
	function command.no_integrate_operation()
		--: returns(OfJjSparseSet)
		return made({ "--no-integrate-operation" }, {})
	end
	function command.ignore_immutable()
		--: returns(OfJjSparseSet)
		return made({ "--ignore-immutable" }, {})
	end
	function command.at_operation(value)
		--: is(value, String)
		--: returns(OfJjSparseSet)
		return made({ "--at-operation", words.checked_text(value) }, {  })
	end
	function command.debug()
		--: returns(OfJjSparseSet)
		return made({ "--debug" }, {})
	end
	function command.color(value)
		--: is(value, OneOf("always", "never", "debug", "auto"))
		--: returns(OfJjSparseSet)
		return made({ "--color", value }, {  })
	end
	function command.quiet()
		--: returns(OfJjSparseSet)
		return made({ "--quiet" }, {})
	end
	function command.no_pager()
		--: returns(OfJjSparseSet)
		return made({ "--no-pager" }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfJjSparseSet)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.config_file(value)
		--: is(value, Place)
		--: returns(OfJjSparseSet)
		return made({ "--config-file", value.path }, { value })
	end
	M.sparse_set = command
end

--: OfJjSplit = { is = "jj split", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfJjSplit, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfJjSplit)
		return { is = "jj split", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfJjSplit))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("jj", { "split" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfJjSplit)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfJjSplit)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfJjSplit)
		return made({ words.checked_text(value) }, {})
	end
	function command.interactive()
		--: returns(OfJjSplit)
		return made({ "--interactive" }, {})
	end
	function command.tool(value)
		--: is(value, String)
		--: returns(OfJjSplit)
		return made({ "--tool", words.checked_text(value) }, {  })
	end
	function command.revision(value)
		--: is(value, String)
		--: returns(OfJjSplit)
		return made({ "--revision", words.checked_text(value) }, {  })
	end
	function command.onto(value)
		--: is(value, String)
		--: returns(OfJjSplit)
		return made({ "--onto", words.checked_text(value) }, {  })
	end
	function command.insert_after(value)
		--: is(value, String)
		--: returns(OfJjSplit)
		return made({ "--insert-after", words.checked_text(value) }, {  })
	end
	function command.insert_before(value)
		--: is(value, String)
		--: returns(OfJjSplit)
		return made({ "--insert-before", words.checked_text(value) }, {  })
	end
	function command.message(value)
		--: is(value, String)
		--: returns(OfJjSplit)
		return made({ "--message", words.checked_text(value) }, {  })
	end
	function command.editor()
		--: returns(OfJjSplit)
		return made({ "--editor" }, {})
	end
	function command.parallel()
		--: returns(OfJjSplit)
		return made({ "--parallel" }, {})
	end
	function command.help()
		--: returns(OfJjSplit)
		return made({ "--help" }, {})
	end
	function command.repository(value)
		--: is(value, String)
		--: returns(OfJjSplit)
		return made({ "--repository", words.checked_text(value) }, {  })
	end
	function command.ignore_working_copy()
		--: returns(OfJjSplit)
		return made({ "--ignore-working-copy" }, {})
	end
	function command.no_integrate_operation()
		--: returns(OfJjSplit)
		return made({ "--no-integrate-operation" }, {})
	end
	function command.ignore_immutable()
		--: returns(OfJjSplit)
		return made({ "--ignore-immutable" }, {})
	end
	function command.at_operation(value)
		--: is(value, String)
		--: returns(OfJjSplit)
		return made({ "--at-operation", words.checked_text(value) }, {  })
	end
	function command.debug()
		--: returns(OfJjSplit)
		return made({ "--debug" }, {})
	end
	function command.color(value)
		--: is(value, OneOf("always", "never", "debug", "auto"))
		--: returns(OfJjSplit)
		return made({ "--color", value }, {  })
	end
	function command.quiet()
		--: returns(OfJjSplit)
		return made({ "--quiet" }, {})
	end
	function command.no_pager()
		--: returns(OfJjSplit)
		return made({ "--no-pager" }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfJjSplit)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.config_file(value)
		--: is(value, Place)
		--: returns(OfJjSplit)
		return made({ "--config-file", value.path }, { value })
	end
	M.split = command
end

--: OfJjSquash = { is = "jj squash", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfJjSquash, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfJjSquash)
		return { is = "jj squash", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfJjSquash))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("jj", { "squash" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfJjSquash)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfJjSquash)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfJjSquash)
		return made({ words.checked_text(value) }, {})
	end
	function command.revision(value)
		--: is(value, String)
		--: returns(OfJjSquash)
		return made({ "--revision", words.checked_text(value) }, {  })
	end
	function command.from(value)
		--: is(value, String)
		--: returns(OfJjSquash)
		return made({ "--from", words.checked_text(value) }, {  })
	end
	function command.into(value)
		--: is(value, String)
		--: returns(OfJjSquash)
		return made({ "--into", words.checked_text(value) }, {  })
	end
	function command.onto(value)
		--: is(value, String)
		--: returns(OfJjSquash)
		return made({ "--onto", words.checked_text(value) }, {  })
	end
	function command.insert_after(value)
		--: is(value, String)
		--: returns(OfJjSquash)
		return made({ "--insert-after", words.checked_text(value) }, {  })
	end
	function command.insert_before(value)
		--: is(value, String)
		--: returns(OfJjSquash)
		return made({ "--insert-before", words.checked_text(value) }, {  })
	end
	function command.message(value)
		--: is(value, String)
		--: returns(OfJjSquash)
		return made({ "--message", words.checked_text(value) }, {  })
	end
	function command.use_destination_message()
		--: returns(OfJjSquash)
		return made({ "--use-destination-message" }, {})
	end
	function command.editor()
		--: returns(OfJjSquash)
		return made({ "--editor" }, {})
	end
	function command.interactive()
		--: returns(OfJjSquash)
		return made({ "--interactive" }, {})
	end
	function command.tool(value)
		--: is(value, String)
		--: returns(OfJjSquash)
		return made({ "--tool", words.checked_text(value) }, {  })
	end
	function command.keep_emptied()
		--: returns(OfJjSquash)
		return made({ "--keep-emptied" }, {})
	end
	function command.help()
		--: returns(OfJjSquash)
		return made({ "--help" }, {})
	end
	function command.repository(value)
		--: is(value, String)
		--: returns(OfJjSquash)
		return made({ "--repository", words.checked_text(value) }, {  })
	end
	function command.ignore_working_copy()
		--: returns(OfJjSquash)
		return made({ "--ignore-working-copy" }, {})
	end
	function command.no_integrate_operation()
		--: returns(OfJjSquash)
		return made({ "--no-integrate-operation" }, {})
	end
	function command.ignore_immutable()
		--: returns(OfJjSquash)
		return made({ "--ignore-immutable" }, {})
	end
	function command.at_operation(value)
		--: is(value, String)
		--: returns(OfJjSquash)
		return made({ "--at-operation", words.checked_text(value) }, {  })
	end
	function command.debug()
		--: returns(OfJjSquash)
		return made({ "--debug" }, {})
	end
	function command.color(value)
		--: is(value, OneOf("always", "never", "debug", "auto"))
		--: returns(OfJjSquash)
		return made({ "--color", value }, {  })
	end
	function command.quiet()
		--: returns(OfJjSquash)
		return made({ "--quiet" }, {})
	end
	function command.no_pager()
		--: returns(OfJjSquash)
		return made({ "--no-pager" }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfJjSquash)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.config_file(value)
		--: is(value, Place)
		--: returns(OfJjSquash)
		return made({ "--config-file", value.path }, { value })
	end
	M.squash = command
end

--: OfJjStatus = { is = "jj status", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfJjStatus, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfJjStatus)
		return { is = "jj status", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfJjStatus))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("jj", { "status" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfJjStatus)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfJjStatus)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfJjStatus)
		return made({ words.checked_text(value) }, {})
	end
	function command.help()
		--: returns(OfJjStatus)
		return made({ "--help" }, {})
	end
	function command.repository(value)
		--: is(value, String)
		--: returns(OfJjStatus)
		return made({ "--repository", words.checked_text(value) }, {  })
	end
	function command.ignore_working_copy()
		--: returns(OfJjStatus)
		return made({ "--ignore-working-copy" }, {})
	end
	function command.no_integrate_operation()
		--: returns(OfJjStatus)
		return made({ "--no-integrate-operation" }, {})
	end
	function command.ignore_immutable()
		--: returns(OfJjStatus)
		return made({ "--ignore-immutable" }, {})
	end
	function command.at_operation(value)
		--: is(value, String)
		--: returns(OfJjStatus)
		return made({ "--at-operation", words.checked_text(value) }, {  })
	end
	function command.debug()
		--: returns(OfJjStatus)
		return made({ "--debug" }, {})
	end
	function command.color(value)
		--: is(value, OneOf("always", "never", "debug", "auto"))
		--: returns(OfJjStatus)
		return made({ "--color", value }, {  })
	end
	function command.quiet()
		--: returns(OfJjStatus)
		return made({ "--quiet" }, {})
	end
	function command.no_pager()
		--: returns(OfJjStatus)
		return made({ "--no-pager" }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfJjStatus)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.config_file(value)
		--: is(value, Place)
		--: returns(OfJjStatus)
		return made({ "--config-file", value.path }, { value })
	end
	M.status = command
end

--: OfJjTag = { is = "jj tag", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfJjTag, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfJjTag)
		return { is = "jj tag", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfJjTag))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("jj", { "tag" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfJjTag)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfJjTag)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfJjTag)
		return made({ words.checked_text(value) }, {})
	end
	function command.help()
		--: returns(OfJjTag)
		return made({ "--help" }, {})
	end
	function command.repository(value)
		--: is(value, String)
		--: returns(OfJjTag)
		return made({ "--repository", words.checked_text(value) }, {  })
	end
	function command.ignore_working_copy()
		--: returns(OfJjTag)
		return made({ "--ignore-working-copy" }, {})
	end
	function command.no_integrate_operation()
		--: returns(OfJjTag)
		return made({ "--no-integrate-operation" }, {})
	end
	function command.ignore_immutable()
		--: returns(OfJjTag)
		return made({ "--ignore-immutable" }, {})
	end
	function command.at_operation(value)
		--: is(value, String)
		--: returns(OfJjTag)
		return made({ "--at-operation", words.checked_text(value) }, {  })
	end
	function command.debug()
		--: returns(OfJjTag)
		return made({ "--debug" }, {})
	end
	function command.color(value)
		--: is(value, OneOf("always", "never", "debug", "auto"))
		--: returns(OfJjTag)
		return made({ "--color", value }, {  })
	end
	function command.quiet()
		--: returns(OfJjTag)
		return made({ "--quiet" }, {})
	end
	function command.no_pager()
		--: returns(OfJjTag)
		return made({ "--no-pager" }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfJjTag)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.config_file(value)
		--: is(value, Place)
		--: returns(OfJjTag)
		return made({ "--config-file", value.path }, { value })
	end
	M.tag = command
end

--: OfJjTagDelete = { is = "jj tag delete", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfJjTagDelete, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfJjTagDelete)
		return { is = "jj tag delete", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfJjTagDelete))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("jj", { "tag", "delete" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfJjTagDelete)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfJjTagDelete)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfJjTagDelete)
		return made({ words.checked_text(value) }, {})
	end
	function command.help()
		--: returns(OfJjTagDelete)
		return made({ "--help" }, {})
	end
	function command.repository(value)
		--: is(value, String)
		--: returns(OfJjTagDelete)
		return made({ "--repository", words.checked_text(value) }, {  })
	end
	function command.ignore_working_copy()
		--: returns(OfJjTagDelete)
		return made({ "--ignore-working-copy" }, {})
	end
	function command.no_integrate_operation()
		--: returns(OfJjTagDelete)
		return made({ "--no-integrate-operation" }, {})
	end
	function command.ignore_immutable()
		--: returns(OfJjTagDelete)
		return made({ "--ignore-immutable" }, {})
	end
	function command.at_operation(value)
		--: is(value, String)
		--: returns(OfJjTagDelete)
		return made({ "--at-operation", words.checked_text(value) }, {  })
	end
	function command.debug()
		--: returns(OfJjTagDelete)
		return made({ "--debug" }, {})
	end
	function command.color(value)
		--: is(value, OneOf("always", "never", "debug", "auto"))
		--: returns(OfJjTagDelete)
		return made({ "--color", value }, {  })
	end
	function command.quiet()
		--: returns(OfJjTagDelete)
		return made({ "--quiet" }, {})
	end
	function command.no_pager()
		--: returns(OfJjTagDelete)
		return made({ "--no-pager" }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfJjTagDelete)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.config_file(value)
		--: is(value, Place)
		--: returns(OfJjTagDelete)
		return made({ "--config-file", value.path }, { value })
	end
	M.tag_delete = command
end

--: OfJjTagList = { is = "jj tag list", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfJjTagList, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfJjTagList)
		return { is = "jj tag list", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfJjTagList))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("jj", { "tag", "list" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfJjTagList)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfJjTagList)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfJjTagList)
		return made({ words.checked_text(value) }, {})
	end
	function command.all_remotes()
		--: returns(OfJjTagList)
		return made({ "--all-remotes" }, {})
	end
	function command.remote(value)
		--: is(value, String)
		--: returns(OfJjTagList)
		return made({ "--remote", words.checked_text(value) }, {  })
	end
	function command.tracked()
		--: returns(OfJjTagList)
		return made({ "--tracked" }, {})
	end
	function command.conflicted()
		--: returns(OfJjTagList)
		return made({ "--conflicted" }, {})
	end
	function command.revision(value)
		--: is(value, String)
		--: returns(OfJjTagList)
		return made({ "--revision", words.checked_text(value) }, {  })
	end
	function command.template(value)
		--: is(value, String)
		--: returns(OfJjTagList)
		return made({ "--template", words.checked_text(value) }, {  })
	end
	function command.sort(value)
		--: is(value, OneOf("name", "name-", "author-name", "author-name-", "author-email", "author-email-", "author-date", "author-date-", "committer-name", "committer-name-", "committer-email", "committer-email-", "committer-date", "committer-date-"))
		--: returns(OfJjTagList)
		return made({ "--sort", value }, {  })
	end
	function command.help()
		--: returns(OfJjTagList)
		return made({ "--help" }, {})
	end
	function command.repository(value)
		--: is(value, String)
		--: returns(OfJjTagList)
		return made({ "--repository", words.checked_text(value) }, {  })
	end
	function command.ignore_working_copy()
		--: returns(OfJjTagList)
		return made({ "--ignore-working-copy" }, {})
	end
	function command.no_integrate_operation()
		--: returns(OfJjTagList)
		return made({ "--no-integrate-operation" }, {})
	end
	function command.ignore_immutable()
		--: returns(OfJjTagList)
		return made({ "--ignore-immutable" }, {})
	end
	function command.at_operation(value)
		--: is(value, String)
		--: returns(OfJjTagList)
		return made({ "--at-operation", words.checked_text(value) }, {  })
	end
	function command.debug()
		--: returns(OfJjTagList)
		return made({ "--debug" }, {})
	end
	function command.color(value)
		--: is(value, OneOf("always", "never", "debug", "auto"))
		--: returns(OfJjTagList)
		return made({ "--color", value }, {  })
	end
	function command.quiet()
		--: returns(OfJjTagList)
		return made({ "--quiet" }, {})
	end
	function command.no_pager()
		--: returns(OfJjTagList)
		return made({ "--no-pager" }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfJjTagList)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.config_file(value)
		--: is(value, Place)
		--: returns(OfJjTagList)
		return made({ "--config-file", value.path }, { value })
	end
	M.tag_list = command
end

--: OfJjTagSet = { is = "jj tag set", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfJjTagSet, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfJjTagSet)
		return { is = "jj tag set", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfJjTagSet))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("jj", { "tag", "set" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfJjTagSet)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfJjTagSet)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfJjTagSet)
		return made({ words.checked_text(value) }, {})
	end
	function command.revision(value)
		--: is(value, String)
		--: returns(OfJjTagSet)
		return made({ "--revision", words.checked_text(value) }, {  })
	end
	function command.allow_move()
		--: returns(OfJjTagSet)
		return made({ "--allow-move" }, {})
	end
	function command.help()
		--: returns(OfJjTagSet)
		return made({ "--help" }, {})
	end
	function command.repository(value)
		--: is(value, String)
		--: returns(OfJjTagSet)
		return made({ "--repository", words.checked_text(value) }, {  })
	end
	function command.ignore_working_copy()
		--: returns(OfJjTagSet)
		return made({ "--ignore-working-copy" }, {})
	end
	function command.no_integrate_operation()
		--: returns(OfJjTagSet)
		return made({ "--no-integrate-operation" }, {})
	end
	function command.ignore_immutable()
		--: returns(OfJjTagSet)
		return made({ "--ignore-immutable" }, {})
	end
	function command.at_operation(value)
		--: is(value, String)
		--: returns(OfJjTagSet)
		return made({ "--at-operation", words.checked_text(value) }, {  })
	end
	function command.debug()
		--: returns(OfJjTagSet)
		return made({ "--debug" }, {})
	end
	function command.color(value)
		--: is(value, OneOf("always", "never", "debug", "auto"))
		--: returns(OfJjTagSet)
		return made({ "--color", value }, {  })
	end
	function command.quiet()
		--: returns(OfJjTagSet)
		return made({ "--quiet" }, {})
	end
	function command.no_pager()
		--: returns(OfJjTagSet)
		return made({ "--no-pager" }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfJjTagSet)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.config_file(value)
		--: is(value, Place)
		--: returns(OfJjTagSet)
		return made({ "--config-file", value.path }, { value })
	end
	M.tag_set = command
end

--: OfJjTagTrack = { is = "jj tag track", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfJjTagTrack, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfJjTagTrack)
		return { is = "jj tag track", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfJjTagTrack))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("jj", { "tag", "track" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfJjTagTrack)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfJjTagTrack)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfJjTagTrack)
		return made({ words.checked_text(value) }, {})
	end
	function command.remote(value)
		--: is(value, String)
		--: returns(OfJjTagTrack)
		return made({ "--remote", words.checked_text(value) }, {  })
	end
	function command.help()
		--: returns(OfJjTagTrack)
		return made({ "--help" }, {})
	end
	function command.repository(value)
		--: is(value, String)
		--: returns(OfJjTagTrack)
		return made({ "--repository", words.checked_text(value) }, {  })
	end
	function command.ignore_working_copy()
		--: returns(OfJjTagTrack)
		return made({ "--ignore-working-copy" }, {})
	end
	function command.no_integrate_operation()
		--: returns(OfJjTagTrack)
		return made({ "--no-integrate-operation" }, {})
	end
	function command.ignore_immutable()
		--: returns(OfJjTagTrack)
		return made({ "--ignore-immutable" }, {})
	end
	function command.at_operation(value)
		--: is(value, String)
		--: returns(OfJjTagTrack)
		return made({ "--at-operation", words.checked_text(value) }, {  })
	end
	function command.debug()
		--: returns(OfJjTagTrack)
		return made({ "--debug" }, {})
	end
	function command.color(value)
		--: is(value, OneOf("always", "never", "debug", "auto"))
		--: returns(OfJjTagTrack)
		return made({ "--color", value }, {  })
	end
	function command.quiet()
		--: returns(OfJjTagTrack)
		return made({ "--quiet" }, {})
	end
	function command.no_pager()
		--: returns(OfJjTagTrack)
		return made({ "--no-pager" }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfJjTagTrack)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.config_file(value)
		--: is(value, Place)
		--: returns(OfJjTagTrack)
		return made({ "--config-file", value.path }, { value })
	end
	M.tag_track = command
end

--: OfJjTagUntrack = { is = "jj tag untrack", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfJjTagUntrack, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfJjTagUntrack)
		return { is = "jj tag untrack", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfJjTagUntrack))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("jj", { "tag", "untrack" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfJjTagUntrack)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfJjTagUntrack)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfJjTagUntrack)
		return made({ words.checked_text(value) }, {})
	end
	function command.remote(value)
		--: is(value, String)
		--: returns(OfJjTagUntrack)
		return made({ "--remote", words.checked_text(value) }, {  })
	end
	function command.help()
		--: returns(OfJjTagUntrack)
		return made({ "--help" }, {})
	end
	function command.repository(value)
		--: is(value, String)
		--: returns(OfJjTagUntrack)
		return made({ "--repository", words.checked_text(value) }, {  })
	end
	function command.ignore_working_copy()
		--: returns(OfJjTagUntrack)
		return made({ "--ignore-working-copy" }, {})
	end
	function command.no_integrate_operation()
		--: returns(OfJjTagUntrack)
		return made({ "--no-integrate-operation" }, {})
	end
	function command.ignore_immutable()
		--: returns(OfJjTagUntrack)
		return made({ "--ignore-immutable" }, {})
	end
	function command.at_operation(value)
		--: is(value, String)
		--: returns(OfJjTagUntrack)
		return made({ "--at-operation", words.checked_text(value) }, {  })
	end
	function command.debug()
		--: returns(OfJjTagUntrack)
		return made({ "--debug" }, {})
	end
	function command.color(value)
		--: is(value, OneOf("always", "never", "debug", "auto"))
		--: returns(OfJjTagUntrack)
		return made({ "--color", value }, {  })
	end
	function command.quiet()
		--: returns(OfJjTagUntrack)
		return made({ "--quiet" }, {})
	end
	function command.no_pager()
		--: returns(OfJjTagUntrack)
		return made({ "--no-pager" }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfJjTagUntrack)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.config_file(value)
		--: is(value, Place)
		--: returns(OfJjTagUntrack)
		return made({ "--config-file", value.path }, { value })
	end
	M.tag_untrack = command
end

--: OfJjUndo = { is = "jj undo", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfJjUndo, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfJjUndo)
		return { is = "jj undo", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfJjUndo))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("jj", { "undo" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfJjUndo)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfJjUndo)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfJjUndo)
		return made({ words.checked_text(value) }, {})
	end
	function command.allow_cross_workspace()
		--: returns(OfJjUndo)
		return made({ "--allow-cross-workspace" }, {})
	end
	function command.help()
		--: returns(OfJjUndo)
		return made({ "--help" }, {})
	end
	function command.repository(value)
		--: is(value, String)
		--: returns(OfJjUndo)
		return made({ "--repository", words.checked_text(value) }, {  })
	end
	function command.ignore_working_copy()
		--: returns(OfJjUndo)
		return made({ "--ignore-working-copy" }, {})
	end
	function command.no_integrate_operation()
		--: returns(OfJjUndo)
		return made({ "--no-integrate-operation" }, {})
	end
	function command.ignore_immutable()
		--: returns(OfJjUndo)
		return made({ "--ignore-immutable" }, {})
	end
	function command.at_operation(value)
		--: is(value, String)
		--: returns(OfJjUndo)
		return made({ "--at-operation", words.checked_text(value) }, {  })
	end
	function command.debug()
		--: returns(OfJjUndo)
		return made({ "--debug" }, {})
	end
	function command.color(value)
		--: is(value, OneOf("always", "never", "debug", "auto"))
		--: returns(OfJjUndo)
		return made({ "--color", value }, {  })
	end
	function command.quiet()
		--: returns(OfJjUndo)
		return made({ "--quiet" }, {})
	end
	function command.no_pager()
		--: returns(OfJjUndo)
		return made({ "--no-pager" }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfJjUndo)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.config_file(value)
		--: is(value, Place)
		--: returns(OfJjUndo)
		return made({ "--config-file", value.path }, { value })
	end
	M.undo = command
end

--: OfJjUnsign = { is = "jj unsign", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfJjUnsign, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfJjUnsign)
		return { is = "jj unsign", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfJjUnsign))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("jj", { "unsign" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfJjUnsign)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfJjUnsign)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfJjUnsign)
		return made({ words.checked_text(value) }, {})
	end
	function command.revision(value)
		--: is(value, String)
		--: returns(OfJjUnsign)
		return made({ "--revision", words.checked_text(value) }, {  })
	end
	function command.help()
		--: returns(OfJjUnsign)
		return made({ "--help" }, {})
	end
	function command.repository(value)
		--: is(value, String)
		--: returns(OfJjUnsign)
		return made({ "--repository", words.checked_text(value) }, {  })
	end
	function command.ignore_working_copy()
		--: returns(OfJjUnsign)
		return made({ "--ignore-working-copy" }, {})
	end
	function command.no_integrate_operation()
		--: returns(OfJjUnsign)
		return made({ "--no-integrate-operation" }, {})
	end
	function command.ignore_immutable()
		--: returns(OfJjUnsign)
		return made({ "--ignore-immutable" }, {})
	end
	function command.at_operation(value)
		--: is(value, String)
		--: returns(OfJjUnsign)
		return made({ "--at-operation", words.checked_text(value) }, {  })
	end
	function command.debug()
		--: returns(OfJjUnsign)
		return made({ "--debug" }, {})
	end
	function command.color(value)
		--: is(value, OneOf("always", "never", "debug", "auto"))
		--: returns(OfJjUnsign)
		return made({ "--color", value }, {  })
	end
	function command.quiet()
		--: returns(OfJjUnsign)
		return made({ "--quiet" }, {})
	end
	function command.no_pager()
		--: returns(OfJjUnsign)
		return made({ "--no-pager" }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfJjUnsign)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.config_file(value)
		--: is(value, Place)
		--: returns(OfJjUnsign)
		return made({ "--config-file", value.path }, { value })
	end
	M.unsign = command
end

--: OfJjUtil = { is = "jj util", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfJjUtil, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfJjUtil)
		return { is = "jj util", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfJjUtil))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("jj", { "util" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfJjUtil)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfJjUtil)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfJjUtil)
		return made({ words.checked_text(value) }, {})
	end
	function command.help()
		--: returns(OfJjUtil)
		return made({ "--help" }, {})
	end
	function command.repository(value)
		--: is(value, String)
		--: returns(OfJjUtil)
		return made({ "--repository", words.checked_text(value) }, {  })
	end
	function command.ignore_working_copy()
		--: returns(OfJjUtil)
		return made({ "--ignore-working-copy" }, {})
	end
	function command.no_integrate_operation()
		--: returns(OfJjUtil)
		return made({ "--no-integrate-operation" }, {})
	end
	function command.ignore_immutable()
		--: returns(OfJjUtil)
		return made({ "--ignore-immutable" }, {})
	end
	function command.at_operation(value)
		--: is(value, String)
		--: returns(OfJjUtil)
		return made({ "--at-operation", words.checked_text(value) }, {  })
	end
	function command.debug()
		--: returns(OfJjUtil)
		return made({ "--debug" }, {})
	end
	function command.color(value)
		--: is(value, OneOf("always", "never", "debug", "auto"))
		--: returns(OfJjUtil)
		return made({ "--color", value }, {  })
	end
	function command.quiet()
		--: returns(OfJjUtil)
		return made({ "--quiet" }, {})
	end
	function command.no_pager()
		--: returns(OfJjUtil)
		return made({ "--no-pager" }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfJjUtil)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.config_file(value)
		--: is(value, Place)
		--: returns(OfJjUtil)
		return made({ "--config-file", value.path }, { value })
	end
	M.util = command
end

--: OfJjUtilBackend = { is = "jj util backend", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfJjUtilBackend, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfJjUtilBackend)
		return { is = "jj util backend", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfJjUtilBackend))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("jj", { "util", "backend" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfJjUtilBackend)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfJjUtilBackend)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfJjUtilBackend)
		return made({ words.checked_text(value) }, {})
	end
	function command.help()
		--: returns(OfJjUtilBackend)
		return made({ "--help" }, {})
	end
	function command.repository(value)
		--: is(value, String)
		--: returns(OfJjUtilBackend)
		return made({ "--repository", words.checked_text(value) }, {  })
	end
	function command.ignore_working_copy()
		--: returns(OfJjUtilBackend)
		return made({ "--ignore-working-copy" }, {})
	end
	function command.no_integrate_operation()
		--: returns(OfJjUtilBackend)
		return made({ "--no-integrate-operation" }, {})
	end
	function command.ignore_immutable()
		--: returns(OfJjUtilBackend)
		return made({ "--ignore-immutable" }, {})
	end
	function command.at_operation(value)
		--: is(value, String)
		--: returns(OfJjUtilBackend)
		return made({ "--at-operation", words.checked_text(value) }, {  })
	end
	function command.debug()
		--: returns(OfJjUtilBackend)
		return made({ "--debug" }, {})
	end
	function command.color(value)
		--: is(value, OneOf("always", "never", "debug", "auto"))
		--: returns(OfJjUtilBackend)
		return made({ "--color", value }, {  })
	end
	function command.quiet()
		--: returns(OfJjUtilBackend)
		return made({ "--quiet" }, {})
	end
	function command.no_pager()
		--: returns(OfJjUtilBackend)
		return made({ "--no-pager" }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfJjUtilBackend)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.config_file(value)
		--: is(value, Place)
		--: returns(OfJjUtilBackend)
		return made({ "--config-file", value.path }, { value })
	end
	M.util_backend = command
end

--: OfJjUtilBackendName = { is = "jj util backend name", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfJjUtilBackendName, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfJjUtilBackendName)
		return { is = "jj util backend name", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfJjUtilBackendName))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("jj", { "util", "backend", "name" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfJjUtilBackendName)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfJjUtilBackendName)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfJjUtilBackendName)
		return made({ words.checked_text(value) }, {})
	end
	function command.help()
		--: returns(OfJjUtilBackendName)
		return made({ "--help" }, {})
	end
	function command.repository(value)
		--: is(value, String)
		--: returns(OfJjUtilBackendName)
		return made({ "--repository", words.checked_text(value) }, {  })
	end
	function command.ignore_working_copy()
		--: returns(OfJjUtilBackendName)
		return made({ "--ignore-working-copy" }, {})
	end
	function command.no_integrate_operation()
		--: returns(OfJjUtilBackendName)
		return made({ "--no-integrate-operation" }, {})
	end
	function command.ignore_immutable()
		--: returns(OfJjUtilBackendName)
		return made({ "--ignore-immutable" }, {})
	end
	function command.at_operation(value)
		--: is(value, String)
		--: returns(OfJjUtilBackendName)
		return made({ "--at-operation", words.checked_text(value) }, {  })
	end
	function command.debug()
		--: returns(OfJjUtilBackendName)
		return made({ "--debug" }, {})
	end
	function command.color(value)
		--: is(value, OneOf("always", "never", "debug", "auto"))
		--: returns(OfJjUtilBackendName)
		return made({ "--color", value }, {  })
	end
	function command.quiet()
		--: returns(OfJjUtilBackendName)
		return made({ "--quiet" }, {})
	end
	function command.no_pager()
		--: returns(OfJjUtilBackendName)
		return made({ "--no-pager" }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfJjUtilBackendName)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.config_file(value)
		--: is(value, Place)
		--: returns(OfJjUtilBackendName)
		return made({ "--config-file", value.path }, { value })
	end
	M.util_backend_name = command
end

--: OfJjUtilCompletion = { is = "jj util completion", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfJjUtilCompletion, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfJjUtilCompletion)
		return { is = "jj util completion", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfJjUtilCompletion))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("jj", { "util", "completion" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfJjUtilCompletion)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfJjUtilCompletion)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfJjUtilCompletion)
		return made({ words.checked_text(value) }, {})
	end
	function command.help()
		--: returns(OfJjUtilCompletion)
		return made({ "--help" }, {})
	end
	function command.repository(value)
		--: is(value, String)
		--: returns(OfJjUtilCompletion)
		return made({ "--repository", words.checked_text(value) }, {  })
	end
	function command.ignore_working_copy()
		--: returns(OfJjUtilCompletion)
		return made({ "--ignore-working-copy" }, {})
	end
	function command.no_integrate_operation()
		--: returns(OfJjUtilCompletion)
		return made({ "--no-integrate-operation" }, {})
	end
	function command.ignore_immutable()
		--: returns(OfJjUtilCompletion)
		return made({ "--ignore-immutable" }, {})
	end
	function command.at_operation(value)
		--: is(value, String)
		--: returns(OfJjUtilCompletion)
		return made({ "--at-operation", words.checked_text(value) }, {  })
	end
	function command.debug()
		--: returns(OfJjUtilCompletion)
		return made({ "--debug" }, {})
	end
	function command.color(value)
		--: is(value, OneOf("always", "never", "debug", "auto"))
		--: returns(OfJjUtilCompletion)
		return made({ "--color", value }, {  })
	end
	function command.quiet()
		--: returns(OfJjUtilCompletion)
		return made({ "--quiet" }, {})
	end
	function command.no_pager()
		--: returns(OfJjUtilCompletion)
		return made({ "--no-pager" }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfJjUtilCompletion)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.config_file(value)
		--: is(value, Place)
		--: returns(OfJjUtilCompletion)
		return made({ "--config-file", value.path }, { value })
	end
	M.util_completion = command
end

--: OfJjUtilConfigSchema = { is = "jj util config-schema", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfJjUtilConfigSchema, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfJjUtilConfigSchema)
		return { is = "jj util config-schema", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfJjUtilConfigSchema))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("jj", { "util", "config-schema" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfJjUtilConfigSchema)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfJjUtilConfigSchema)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfJjUtilConfigSchema)
		return made({ words.checked_text(value) }, {})
	end
	function command.help()
		--: returns(OfJjUtilConfigSchema)
		return made({ "--help" }, {})
	end
	function command.repository(value)
		--: is(value, String)
		--: returns(OfJjUtilConfigSchema)
		return made({ "--repository", words.checked_text(value) }, {  })
	end
	function command.ignore_working_copy()
		--: returns(OfJjUtilConfigSchema)
		return made({ "--ignore-working-copy" }, {})
	end
	function command.no_integrate_operation()
		--: returns(OfJjUtilConfigSchema)
		return made({ "--no-integrate-operation" }, {})
	end
	function command.ignore_immutable()
		--: returns(OfJjUtilConfigSchema)
		return made({ "--ignore-immutable" }, {})
	end
	function command.at_operation(value)
		--: is(value, String)
		--: returns(OfJjUtilConfigSchema)
		return made({ "--at-operation", words.checked_text(value) }, {  })
	end
	function command.debug()
		--: returns(OfJjUtilConfigSchema)
		return made({ "--debug" }, {})
	end
	function command.color(value)
		--: is(value, OneOf("always", "never", "debug", "auto"))
		--: returns(OfJjUtilConfigSchema)
		return made({ "--color", value }, {  })
	end
	function command.quiet()
		--: returns(OfJjUtilConfigSchema)
		return made({ "--quiet" }, {})
	end
	function command.no_pager()
		--: returns(OfJjUtilConfigSchema)
		return made({ "--no-pager" }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfJjUtilConfigSchema)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.config_file(value)
		--: is(value, Place)
		--: returns(OfJjUtilConfigSchema)
		return made({ "--config-file", value.path }, { value })
	end
	M.util_config_schema = command
end

--: OfJjUtilDiff = { is = "jj util diff", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfJjUtilDiff, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfJjUtilDiff)
		return { is = "jj util diff", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfJjUtilDiff))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("jj", { "util", "diff" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfJjUtilDiff)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfJjUtilDiff)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfJjUtilDiff)
		return made({ words.checked_text(value) }, {})
	end
	function command.help()
		--: returns(OfJjUtilDiff)
		return made({ "--help" }, {})
	end
	function command.git()
		--: returns(OfJjUtilDiff)
		return made({ "--git" }, {})
	end
	function command.color_words()
		--: returns(OfJjUtilDiff)
		return made({ "--color-words" }, {})
	end
	function command.tool(value)
		--: is(value, String)
		--: returns(OfJjUtilDiff)
		return made({ "--tool", words.checked_text(value) }, {  })
	end
	function command.context(value)
		--: is(value, String)
		--: returns(OfJjUtilDiff)
		return made({ "--context", words.checked_text(value) }, {  })
	end
	function command.ignore_all_space()
		--: returns(OfJjUtilDiff)
		return made({ "--ignore-all-space" }, {})
	end
	function command.ignore_space_change()
		--: returns(OfJjUtilDiff)
		return made({ "--ignore-space-change" }, {})
	end
	function command.repository(value)
		--: is(value, String)
		--: returns(OfJjUtilDiff)
		return made({ "--repository", words.checked_text(value) }, {  })
	end
	function command.ignore_working_copy()
		--: returns(OfJjUtilDiff)
		return made({ "--ignore-working-copy" }, {})
	end
	function command.no_integrate_operation()
		--: returns(OfJjUtilDiff)
		return made({ "--no-integrate-operation" }, {})
	end
	function command.ignore_immutable()
		--: returns(OfJjUtilDiff)
		return made({ "--ignore-immutable" }, {})
	end
	function command.at_operation(value)
		--: is(value, String)
		--: returns(OfJjUtilDiff)
		return made({ "--at-operation", words.checked_text(value) }, {  })
	end
	function command.debug()
		--: returns(OfJjUtilDiff)
		return made({ "--debug" }, {})
	end
	function command.color(value)
		--: is(value, OneOf("always", "never", "debug", "auto"))
		--: returns(OfJjUtilDiff)
		return made({ "--color", value }, {  })
	end
	function command.quiet()
		--: returns(OfJjUtilDiff)
		return made({ "--quiet" }, {})
	end
	function command.no_pager()
		--: returns(OfJjUtilDiff)
		return made({ "--no-pager" }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfJjUtilDiff)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.config_file(value)
		--: is(value, Place)
		--: returns(OfJjUtilDiff)
		return made({ "--config-file", value.path }, { value })
	end
	M.util_diff = command
end

--: OfJjUtilExec = { is = "jj util exec", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfJjUtilExec, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfJjUtilExec)
		return { is = "jj util exec", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfJjUtilExec))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("jj", { "util", "exec" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfJjUtilExec)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfJjUtilExec)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfJjUtilExec)
		return made({ words.checked_text(value) }, {})
	end
	function command.help()
		--: returns(OfJjUtilExec)
		return made({ "--help" }, {})
	end
	function command.repository(value)
		--: is(value, String)
		--: returns(OfJjUtilExec)
		return made({ "--repository", words.checked_text(value) }, {  })
	end
	function command.ignore_working_copy()
		--: returns(OfJjUtilExec)
		return made({ "--ignore-working-copy" }, {})
	end
	function command.no_integrate_operation()
		--: returns(OfJjUtilExec)
		return made({ "--no-integrate-operation" }, {})
	end
	function command.ignore_immutable()
		--: returns(OfJjUtilExec)
		return made({ "--ignore-immutable" }, {})
	end
	function command.at_operation(value)
		--: is(value, String)
		--: returns(OfJjUtilExec)
		return made({ "--at-operation", words.checked_text(value) }, {  })
	end
	function command.debug()
		--: returns(OfJjUtilExec)
		return made({ "--debug" }, {})
	end
	function command.color(value)
		--: is(value, OneOf("always", "never", "debug", "auto"))
		--: returns(OfJjUtilExec)
		return made({ "--color", value }, {  })
	end
	function command.quiet()
		--: returns(OfJjUtilExec)
		return made({ "--quiet" }, {})
	end
	function command.no_pager()
		--: returns(OfJjUtilExec)
		return made({ "--no-pager" }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfJjUtilExec)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.config_file(value)
		--: is(value, Place)
		--: returns(OfJjUtilExec)
		return made({ "--config-file", value.path }, { value })
	end
	M.util_exec = command
end

--: OfJjUtilGc = { is = "jj util gc", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfJjUtilGc, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfJjUtilGc)
		return { is = "jj util gc", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfJjUtilGc))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("jj", { "util", "gc" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfJjUtilGc)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfJjUtilGc)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfJjUtilGc)
		return made({ words.checked_text(value) }, {})
	end
	function command.expire(value)
		--: is(value, String)
		--: returns(OfJjUtilGc)
		return made({ "--expire", words.checked_text(value) }, {  })
	end
	function command.help()
		--: returns(OfJjUtilGc)
		return made({ "--help" }, {})
	end
	function command.repository(value)
		--: is(value, String)
		--: returns(OfJjUtilGc)
		return made({ "--repository", words.checked_text(value) }, {  })
	end
	function command.ignore_working_copy()
		--: returns(OfJjUtilGc)
		return made({ "--ignore-working-copy" }, {})
	end
	function command.no_integrate_operation()
		--: returns(OfJjUtilGc)
		return made({ "--no-integrate-operation" }, {})
	end
	function command.ignore_immutable()
		--: returns(OfJjUtilGc)
		return made({ "--ignore-immutable" }, {})
	end
	function command.at_operation(value)
		--: is(value, String)
		--: returns(OfJjUtilGc)
		return made({ "--at-operation", words.checked_text(value) }, {  })
	end
	function command.debug()
		--: returns(OfJjUtilGc)
		return made({ "--debug" }, {})
	end
	function command.color(value)
		--: is(value, OneOf("always", "never", "debug", "auto"))
		--: returns(OfJjUtilGc)
		return made({ "--color", value }, {  })
	end
	function command.quiet()
		--: returns(OfJjUtilGc)
		return made({ "--quiet" }, {})
	end
	function command.no_pager()
		--: returns(OfJjUtilGc)
		return made({ "--no-pager" }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfJjUtilGc)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.config_file(value)
		--: is(value, Place)
		--: returns(OfJjUtilGc)
		return made({ "--config-file", value.path }, { value })
	end
	M.util_gc = command
end

--: OfJjUtilInstallManPages = { is = "jj util install-man-pages", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfJjUtilInstallManPages, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfJjUtilInstallManPages)
		return { is = "jj util install-man-pages", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfJjUtilInstallManPages))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("jj", { "util", "install-man-pages" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfJjUtilInstallManPages)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfJjUtilInstallManPages)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfJjUtilInstallManPages)
		return made({ words.checked_text(value) }, {})
	end
	function command.help()
		--: returns(OfJjUtilInstallManPages)
		return made({ "--help" }, {})
	end
	function command.repository(value)
		--: is(value, String)
		--: returns(OfJjUtilInstallManPages)
		return made({ "--repository", words.checked_text(value) }, {  })
	end
	function command.ignore_working_copy()
		--: returns(OfJjUtilInstallManPages)
		return made({ "--ignore-working-copy" }, {})
	end
	function command.no_integrate_operation()
		--: returns(OfJjUtilInstallManPages)
		return made({ "--no-integrate-operation" }, {})
	end
	function command.ignore_immutable()
		--: returns(OfJjUtilInstallManPages)
		return made({ "--ignore-immutable" }, {})
	end
	function command.at_operation(value)
		--: is(value, String)
		--: returns(OfJjUtilInstallManPages)
		return made({ "--at-operation", words.checked_text(value) }, {  })
	end
	function command.debug()
		--: returns(OfJjUtilInstallManPages)
		return made({ "--debug" }, {})
	end
	function command.color(value)
		--: is(value, OneOf("always", "never", "debug", "auto"))
		--: returns(OfJjUtilInstallManPages)
		return made({ "--color", value }, {  })
	end
	function command.quiet()
		--: returns(OfJjUtilInstallManPages)
		return made({ "--quiet" }, {})
	end
	function command.no_pager()
		--: returns(OfJjUtilInstallManPages)
		return made({ "--no-pager" }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfJjUtilInstallManPages)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.config_file(value)
		--: is(value, Place)
		--: returns(OfJjUtilInstallManPages)
		return made({ "--config-file", value.path }, { value })
	end
	M.util_install_man_pages = command
end

--: OfJjUtilMarkdownHelp = { is = "jj util markdown-help", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfJjUtilMarkdownHelp, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfJjUtilMarkdownHelp)
		return { is = "jj util markdown-help", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfJjUtilMarkdownHelp))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("jj", { "util", "markdown-help" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfJjUtilMarkdownHelp)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfJjUtilMarkdownHelp)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfJjUtilMarkdownHelp)
		return made({ words.checked_text(value) }, {})
	end
	function command.help()
		--: returns(OfJjUtilMarkdownHelp)
		return made({ "--help" }, {})
	end
	function command.repository(value)
		--: is(value, String)
		--: returns(OfJjUtilMarkdownHelp)
		return made({ "--repository", words.checked_text(value) }, {  })
	end
	function command.ignore_working_copy()
		--: returns(OfJjUtilMarkdownHelp)
		return made({ "--ignore-working-copy" }, {})
	end
	function command.no_integrate_operation()
		--: returns(OfJjUtilMarkdownHelp)
		return made({ "--no-integrate-operation" }, {})
	end
	function command.ignore_immutable()
		--: returns(OfJjUtilMarkdownHelp)
		return made({ "--ignore-immutable" }, {})
	end
	function command.at_operation(value)
		--: is(value, String)
		--: returns(OfJjUtilMarkdownHelp)
		return made({ "--at-operation", words.checked_text(value) }, {  })
	end
	function command.debug()
		--: returns(OfJjUtilMarkdownHelp)
		return made({ "--debug" }, {})
	end
	function command.color(value)
		--: is(value, OneOf("always", "never", "debug", "auto"))
		--: returns(OfJjUtilMarkdownHelp)
		return made({ "--color", value }, {  })
	end
	function command.quiet()
		--: returns(OfJjUtilMarkdownHelp)
		return made({ "--quiet" }, {})
	end
	function command.no_pager()
		--: returns(OfJjUtilMarkdownHelp)
		return made({ "--no-pager" }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfJjUtilMarkdownHelp)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.config_file(value)
		--: is(value, Place)
		--: returns(OfJjUtilMarkdownHelp)
		return made({ "--config-file", value.path }, { value })
	end
	M.util_markdown_help = command
end

--: OfJjUtilSnapshot = { is = "jj util snapshot", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfJjUtilSnapshot, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfJjUtilSnapshot)
		return { is = "jj util snapshot", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfJjUtilSnapshot))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("jj", { "util", "snapshot" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfJjUtilSnapshot)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfJjUtilSnapshot)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfJjUtilSnapshot)
		return made({ words.checked_text(value) }, {})
	end
	function command.help()
		--: returns(OfJjUtilSnapshot)
		return made({ "--help" }, {})
	end
	function command.repository(value)
		--: is(value, String)
		--: returns(OfJjUtilSnapshot)
		return made({ "--repository", words.checked_text(value) }, {  })
	end
	function command.ignore_working_copy()
		--: returns(OfJjUtilSnapshot)
		return made({ "--ignore-working-copy" }, {})
	end
	function command.no_integrate_operation()
		--: returns(OfJjUtilSnapshot)
		return made({ "--no-integrate-operation" }, {})
	end
	function command.ignore_immutable()
		--: returns(OfJjUtilSnapshot)
		return made({ "--ignore-immutable" }, {})
	end
	function command.at_operation(value)
		--: is(value, String)
		--: returns(OfJjUtilSnapshot)
		return made({ "--at-operation", words.checked_text(value) }, {  })
	end
	function command.debug()
		--: returns(OfJjUtilSnapshot)
		return made({ "--debug" }, {})
	end
	function command.color(value)
		--: is(value, OneOf("always", "never", "debug", "auto"))
		--: returns(OfJjUtilSnapshot)
		return made({ "--color", value }, {  })
	end
	function command.quiet()
		--: returns(OfJjUtilSnapshot)
		return made({ "--quiet" }, {})
	end
	function command.no_pager()
		--: returns(OfJjUtilSnapshot)
		return made({ "--no-pager" }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfJjUtilSnapshot)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.config_file(value)
		--: is(value, Place)
		--: returns(OfJjUtilSnapshot)
		return made({ "--config-file", value.path }, { value })
	end
	M.util_snapshot = command
end

--: OfJjUtilSnapshotFi = { is = "jj util snapshot fi", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfJjUtilSnapshotFi, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfJjUtilSnapshotFi)
		return { is = "jj util snapshot fi", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfJjUtilSnapshotFi))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("jj", { "util", "snapshot", "fi" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfJjUtilSnapshotFi)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfJjUtilSnapshotFi)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfJjUtilSnapshotFi)
		return made({ words.checked_text(value) }, {})
	end
	function command.r(value)
		--: is(value, String)
		--: returns(OfJjUtilSnapshotFi)
		return made({ "-r" .. words.checked_text(value) }, {  })
	end
	function command.o(value)
		--: is(value, String)
		--: returns(OfJjUtilSnapshotFi)
		return made({ "-o" .. words.checked_text(value) }, {  })
	end
	function command.G()
		--: returns(OfJjUtilSnapshotFi)
		return made({ "-G" }, {})
	end
	function command.n(value)
		--: is(value, String)
		--: returns(OfJjUtilSnapshotFi)
		return made({ "-n", words.checked_text(value) }, {  })
	end
	function command.T(value)
		--: is(value, String)
		--: returns(OfJjUtilSnapshotFi)
		return made({ "-T", words.checked_text(value) }, {  })
	end
	M.util_snapshot_fi = command
end

--: OfJjVersion = { is = "jj version", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfJjVersion, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfJjVersion)
		return { is = "jj version", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfJjVersion))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("jj", { "version" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfJjVersion)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfJjVersion)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfJjVersion)
		return made({ words.checked_text(value) }, {})
	end
	function command.help()
		--: returns(OfJjVersion)
		return made({ "--help" }, {})
	end
	function command.repository(value)
		--: is(value, String)
		--: returns(OfJjVersion)
		return made({ "--repository", words.checked_text(value) }, {  })
	end
	function command.ignore_working_copy()
		--: returns(OfJjVersion)
		return made({ "--ignore-working-copy" }, {})
	end
	function command.no_integrate_operation()
		--: returns(OfJjVersion)
		return made({ "--no-integrate-operation" }, {})
	end
	function command.ignore_immutable()
		--: returns(OfJjVersion)
		return made({ "--ignore-immutable" }, {})
	end
	function command.at_operation(value)
		--: is(value, String)
		--: returns(OfJjVersion)
		return made({ "--at-operation", words.checked_text(value) }, {  })
	end
	function command.debug()
		--: returns(OfJjVersion)
		return made({ "--debug" }, {})
	end
	function command.color(value)
		--: is(value, OneOf("always", "never", "debug", "auto"))
		--: returns(OfJjVersion)
		return made({ "--color", value }, {  })
	end
	function command.quiet()
		--: returns(OfJjVersion)
		return made({ "--quiet" }, {})
	end
	function command.no_pager()
		--: returns(OfJjVersion)
		return made({ "--no-pager" }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfJjVersion)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.config_file(value)
		--: is(value, Place)
		--: returns(OfJjVersion)
		return made({ "--config-file", value.path }, { value })
	end
	M.version = command
end

--: OfJjWorkspace = { is = "jj workspace", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfJjWorkspace, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfJjWorkspace)
		return { is = "jj workspace", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfJjWorkspace))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("jj", { "workspace" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfJjWorkspace)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfJjWorkspace)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfJjWorkspace)
		return made({ words.checked_text(value) }, {})
	end
	function command.help()
		--: returns(OfJjWorkspace)
		return made({ "--help" }, {})
	end
	function command.repository(value)
		--: is(value, String)
		--: returns(OfJjWorkspace)
		return made({ "--repository", words.checked_text(value) }, {  })
	end
	function command.ignore_working_copy()
		--: returns(OfJjWorkspace)
		return made({ "--ignore-working-copy" }, {})
	end
	function command.no_integrate_operation()
		--: returns(OfJjWorkspace)
		return made({ "--no-integrate-operation" }, {})
	end
	function command.ignore_immutable()
		--: returns(OfJjWorkspace)
		return made({ "--ignore-immutable" }, {})
	end
	function command.at_operation(value)
		--: is(value, String)
		--: returns(OfJjWorkspace)
		return made({ "--at-operation", words.checked_text(value) }, {  })
	end
	function command.debug()
		--: returns(OfJjWorkspace)
		return made({ "--debug" }, {})
	end
	function command.color(value)
		--: is(value, OneOf("always", "never", "debug", "auto"))
		--: returns(OfJjWorkspace)
		return made({ "--color", value }, {  })
	end
	function command.quiet()
		--: returns(OfJjWorkspace)
		return made({ "--quiet" }, {})
	end
	function command.no_pager()
		--: returns(OfJjWorkspace)
		return made({ "--no-pager" }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfJjWorkspace)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.config_file(value)
		--: is(value, Place)
		--: returns(OfJjWorkspace)
		return made({ "--config-file", value.path }, { value })
	end
	M.workspace = command
end

--: OfJjWorkspaceAdd = { is = "jj workspace add", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfJjWorkspaceAdd, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfJjWorkspaceAdd)
		return { is = "jj workspace add", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfJjWorkspaceAdd))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("jj", { "workspace", "add" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfJjWorkspaceAdd)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfJjWorkspaceAdd)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfJjWorkspaceAdd)
		return made({ words.checked_text(value) }, {})
	end
	function command.name(value)
		--: is(value, String)
		--: returns(OfJjWorkspaceAdd)
		return made({ "--name", words.checked_text(value) }, {  })
	end
	function command.revision(value)
		--: is(value, String)
		--: returns(OfJjWorkspaceAdd)
		return made({ "--revision", words.checked_text(value) }, {  })
	end
	function command.message(value)
		--: is(value, String)
		--: returns(OfJjWorkspaceAdd)
		return made({ "--message", words.checked_text(value) }, {  })
	end
	function command.colocate()
		--: returns(OfJjWorkspaceAdd)
		return made({ "--colocate" }, {})
	end
	function command.no_colocate()
		--: returns(OfJjWorkspaceAdd)
		return made({ "--no-colocate" }, {})
	end
	function command.sparse_patterns(value)
		--: is(value, String)
		--: returns(OfJjWorkspaceAdd)
		return made({ "--sparse-patterns", words.checked_text(value) }, {  })
	end
	function command.help()
		--: returns(OfJjWorkspaceAdd)
		return made({ "--help" }, {})
	end
	function command.repository(value)
		--: is(value, String)
		--: returns(OfJjWorkspaceAdd)
		return made({ "--repository", words.checked_text(value) }, {  })
	end
	function command.ignore_working_copy()
		--: returns(OfJjWorkspaceAdd)
		return made({ "--ignore-working-copy" }, {})
	end
	function command.no_integrate_operation()
		--: returns(OfJjWorkspaceAdd)
		return made({ "--no-integrate-operation" }, {})
	end
	function command.ignore_immutable()
		--: returns(OfJjWorkspaceAdd)
		return made({ "--ignore-immutable" }, {})
	end
	function command.at_operation(value)
		--: is(value, String)
		--: returns(OfJjWorkspaceAdd)
		return made({ "--at-operation", words.checked_text(value) }, {  })
	end
	function command.debug()
		--: returns(OfJjWorkspaceAdd)
		return made({ "--debug" }, {})
	end
	function command.color(value)
		--: is(value, OneOf("always", "never", "debug", "auto"))
		--: returns(OfJjWorkspaceAdd)
		return made({ "--color", value }, {  })
	end
	function command.quiet()
		--: returns(OfJjWorkspaceAdd)
		return made({ "--quiet" }, {})
	end
	function command.no_pager()
		--: returns(OfJjWorkspaceAdd)
		return made({ "--no-pager" }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfJjWorkspaceAdd)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.config_file(value)
		--: is(value, Place)
		--: returns(OfJjWorkspaceAdd)
		return made({ "--config-file", value.path }, { value })
	end
	M.workspace_add = command
end

--: OfJjWorkspaceForget = { is = "jj workspace forget", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfJjWorkspaceForget, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfJjWorkspaceForget)
		return { is = "jj workspace forget", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfJjWorkspaceForget))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("jj", { "workspace", "forget" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfJjWorkspaceForget)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfJjWorkspaceForget)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfJjWorkspaceForget)
		return made({ words.checked_text(value) }, {})
	end
	function command.help()
		--: returns(OfJjWorkspaceForget)
		return made({ "--help" }, {})
	end
	function command.repository(value)
		--: is(value, String)
		--: returns(OfJjWorkspaceForget)
		return made({ "--repository", words.checked_text(value) }, {  })
	end
	function command.ignore_working_copy()
		--: returns(OfJjWorkspaceForget)
		return made({ "--ignore-working-copy" }, {})
	end
	function command.no_integrate_operation()
		--: returns(OfJjWorkspaceForget)
		return made({ "--no-integrate-operation" }, {})
	end
	function command.ignore_immutable()
		--: returns(OfJjWorkspaceForget)
		return made({ "--ignore-immutable" }, {})
	end
	function command.at_operation(value)
		--: is(value, String)
		--: returns(OfJjWorkspaceForget)
		return made({ "--at-operation", words.checked_text(value) }, {  })
	end
	function command.debug()
		--: returns(OfJjWorkspaceForget)
		return made({ "--debug" }, {})
	end
	function command.color(value)
		--: is(value, OneOf("always", "never", "debug", "auto"))
		--: returns(OfJjWorkspaceForget)
		return made({ "--color", value }, {  })
	end
	function command.quiet()
		--: returns(OfJjWorkspaceForget)
		return made({ "--quiet" }, {})
	end
	function command.no_pager()
		--: returns(OfJjWorkspaceForget)
		return made({ "--no-pager" }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfJjWorkspaceForget)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.config_file(value)
		--: is(value, Place)
		--: returns(OfJjWorkspaceForget)
		return made({ "--config-file", value.path }, { value })
	end
	M.workspace_forget = command
end

--: OfJjWorkspaceList = { is = "jj workspace list", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfJjWorkspaceList, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfJjWorkspaceList)
		return { is = "jj workspace list", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfJjWorkspaceList))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("jj", { "workspace", "list" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfJjWorkspaceList)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfJjWorkspaceList)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfJjWorkspaceList)
		return made({ words.checked_text(value) }, {})
	end
	function command.template(value)
		--: is(value, String)
		--: returns(OfJjWorkspaceList)
		return made({ "--template", words.checked_text(value) }, {  })
	end
	function command.help()
		--: returns(OfJjWorkspaceList)
		return made({ "--help" }, {})
	end
	function command.repository(value)
		--: is(value, String)
		--: returns(OfJjWorkspaceList)
		return made({ "--repository", words.checked_text(value) }, {  })
	end
	function command.ignore_working_copy()
		--: returns(OfJjWorkspaceList)
		return made({ "--ignore-working-copy" }, {})
	end
	function command.no_integrate_operation()
		--: returns(OfJjWorkspaceList)
		return made({ "--no-integrate-operation" }, {})
	end
	function command.ignore_immutable()
		--: returns(OfJjWorkspaceList)
		return made({ "--ignore-immutable" }, {})
	end
	function command.at_operation(value)
		--: is(value, String)
		--: returns(OfJjWorkspaceList)
		return made({ "--at-operation", words.checked_text(value) }, {  })
	end
	function command.debug()
		--: returns(OfJjWorkspaceList)
		return made({ "--debug" }, {})
	end
	function command.color(value)
		--: is(value, OneOf("always", "never", "debug", "auto"))
		--: returns(OfJjWorkspaceList)
		return made({ "--color", value }, {  })
	end
	function command.quiet()
		--: returns(OfJjWorkspaceList)
		return made({ "--quiet" }, {})
	end
	function command.no_pager()
		--: returns(OfJjWorkspaceList)
		return made({ "--no-pager" }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfJjWorkspaceList)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.config_file(value)
		--: is(value, Place)
		--: returns(OfJjWorkspaceList)
		return made({ "--config-file", value.path }, { value })
	end
	M.workspace_list = command
end

--: OfJjWorkspaceRemove = { is = "jj workspace remove", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfJjWorkspaceRemove, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfJjWorkspaceRemove)
		return { is = "jj workspace remove", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfJjWorkspaceRemove))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("jj", { "workspace", "remove" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfJjWorkspaceRemove)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfJjWorkspaceRemove)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfJjWorkspaceRemove)
		return made({ words.checked_text(value) }, {})
	end
	function command.help()
		--: returns(OfJjWorkspaceRemove)
		return made({ "--help" }, {})
	end
	function command.repository(value)
		--: is(value, String)
		--: returns(OfJjWorkspaceRemove)
		return made({ "--repository", words.checked_text(value) }, {  })
	end
	function command.ignore_working_copy()
		--: returns(OfJjWorkspaceRemove)
		return made({ "--ignore-working-copy" }, {})
	end
	function command.no_integrate_operation()
		--: returns(OfJjWorkspaceRemove)
		return made({ "--no-integrate-operation" }, {})
	end
	function command.ignore_immutable()
		--: returns(OfJjWorkspaceRemove)
		return made({ "--ignore-immutable" }, {})
	end
	function command.at_operation(value)
		--: is(value, String)
		--: returns(OfJjWorkspaceRemove)
		return made({ "--at-operation", words.checked_text(value) }, {  })
	end
	function command.debug()
		--: returns(OfJjWorkspaceRemove)
		return made({ "--debug" }, {})
	end
	function command.color(value)
		--: is(value, OneOf("always", "never", "debug", "auto"))
		--: returns(OfJjWorkspaceRemove)
		return made({ "--color", value }, {  })
	end
	function command.quiet()
		--: returns(OfJjWorkspaceRemove)
		return made({ "--quiet" }, {})
	end
	function command.no_pager()
		--: returns(OfJjWorkspaceRemove)
		return made({ "--no-pager" }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfJjWorkspaceRemove)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.config_file(value)
		--: is(value, Place)
		--: returns(OfJjWorkspaceRemove)
		return made({ "--config-file", value.path }, { value })
	end
	M.workspace_remove = command
end

--: OfJjWorkspaceRename = { is = "jj workspace rename", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfJjWorkspaceRename, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfJjWorkspaceRename)
		return { is = "jj workspace rename", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfJjWorkspaceRename))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("jj", { "workspace", "rename" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfJjWorkspaceRename)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfJjWorkspaceRename)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfJjWorkspaceRename)
		return made({ words.checked_text(value) }, {})
	end
	function command.help()
		--: returns(OfJjWorkspaceRename)
		return made({ "--help" }, {})
	end
	function command.repository(value)
		--: is(value, String)
		--: returns(OfJjWorkspaceRename)
		return made({ "--repository", words.checked_text(value) }, {  })
	end
	function command.ignore_working_copy()
		--: returns(OfJjWorkspaceRename)
		return made({ "--ignore-working-copy" }, {})
	end
	function command.no_integrate_operation()
		--: returns(OfJjWorkspaceRename)
		return made({ "--no-integrate-operation" }, {})
	end
	function command.ignore_immutable()
		--: returns(OfJjWorkspaceRename)
		return made({ "--ignore-immutable" }, {})
	end
	function command.at_operation(value)
		--: is(value, String)
		--: returns(OfJjWorkspaceRename)
		return made({ "--at-operation", words.checked_text(value) }, {  })
	end
	function command.debug()
		--: returns(OfJjWorkspaceRename)
		return made({ "--debug" }, {})
	end
	function command.color(value)
		--: is(value, OneOf("always", "never", "debug", "auto"))
		--: returns(OfJjWorkspaceRename)
		return made({ "--color", value }, {  })
	end
	function command.quiet()
		--: returns(OfJjWorkspaceRename)
		return made({ "--quiet" }, {})
	end
	function command.no_pager()
		--: returns(OfJjWorkspaceRename)
		return made({ "--no-pager" }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfJjWorkspaceRename)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.config_file(value)
		--: is(value, Place)
		--: returns(OfJjWorkspaceRename)
		return made({ "--config-file", value.path }, { value })
	end
	M.workspace_rename = command
end

--: OfJjWorkspaceRoot = { is = "jj workspace root", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfJjWorkspaceRoot, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfJjWorkspaceRoot)
		return { is = "jj workspace root", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfJjWorkspaceRoot))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("jj", { "workspace", "root" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfJjWorkspaceRoot)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfJjWorkspaceRoot)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfJjWorkspaceRoot)
		return made({ words.checked_text(value) }, {})
	end
	function command.name(value)
		--: is(value, String)
		--: returns(OfJjWorkspaceRoot)
		return made({ "--name", words.checked_text(value) }, {  })
	end
	function command.help()
		--: returns(OfJjWorkspaceRoot)
		return made({ "--help" }, {})
	end
	function command.repository(value)
		--: is(value, String)
		--: returns(OfJjWorkspaceRoot)
		return made({ "--repository", words.checked_text(value) }, {  })
	end
	function command.ignore_working_copy()
		--: returns(OfJjWorkspaceRoot)
		return made({ "--ignore-working-copy" }, {})
	end
	function command.no_integrate_operation()
		--: returns(OfJjWorkspaceRoot)
		return made({ "--no-integrate-operation" }, {})
	end
	function command.ignore_immutable()
		--: returns(OfJjWorkspaceRoot)
		return made({ "--ignore-immutable" }, {})
	end
	function command.at_operation(value)
		--: is(value, String)
		--: returns(OfJjWorkspaceRoot)
		return made({ "--at-operation", words.checked_text(value) }, {  })
	end
	function command.debug()
		--: returns(OfJjWorkspaceRoot)
		return made({ "--debug" }, {})
	end
	function command.color(value)
		--: is(value, OneOf("always", "never", "debug", "auto"))
		--: returns(OfJjWorkspaceRoot)
		return made({ "--color", value }, {  })
	end
	function command.quiet()
		--: returns(OfJjWorkspaceRoot)
		return made({ "--quiet" }, {})
	end
	function command.no_pager()
		--: returns(OfJjWorkspaceRoot)
		return made({ "--no-pager" }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfJjWorkspaceRoot)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.config_file(value)
		--: is(value, Place)
		--: returns(OfJjWorkspaceRoot)
		return made({ "--config-file", value.path }, { value })
	end
	M.workspace_root = command
end

--: OfJjWorkspaceUpdateStale = { is = "jj workspace update-stale", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfJjWorkspaceUpdateStale, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfJjWorkspaceUpdateStale)
		return { is = "jj workspace update-stale", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfJjWorkspaceUpdateStale))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("jj", { "workspace", "update-stale" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfJjWorkspaceUpdateStale)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfJjWorkspaceUpdateStale)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfJjWorkspaceUpdateStale)
		return made({ words.checked_text(value) }, {})
	end
	function command.help()
		--: returns(OfJjWorkspaceUpdateStale)
		return made({ "--help" }, {})
	end
	function command.repository(value)
		--: is(value, String)
		--: returns(OfJjWorkspaceUpdateStale)
		return made({ "--repository", words.checked_text(value) }, {  })
	end
	function command.ignore_working_copy()
		--: returns(OfJjWorkspaceUpdateStale)
		return made({ "--ignore-working-copy" }, {})
	end
	function command.no_integrate_operation()
		--: returns(OfJjWorkspaceUpdateStale)
		return made({ "--no-integrate-operation" }, {})
	end
	function command.ignore_immutable()
		--: returns(OfJjWorkspaceUpdateStale)
		return made({ "--ignore-immutable" }, {})
	end
	function command.at_operation(value)
		--: is(value, String)
		--: returns(OfJjWorkspaceUpdateStale)
		return made({ "--at-operation", words.checked_text(value) }, {  })
	end
	function command.debug()
		--: returns(OfJjWorkspaceUpdateStale)
		return made({ "--debug" }, {})
	end
	function command.color(value)
		--: is(value, OneOf("always", "never", "debug", "auto"))
		--: returns(OfJjWorkspaceUpdateStale)
		return made({ "--color", value }, {  })
	end
	function command.quiet()
		--: returns(OfJjWorkspaceUpdateStale)
		return made({ "--quiet" }, {})
	end
	function command.no_pager()
		--: returns(OfJjWorkspaceUpdateStale)
		return made({ "--no-pager" }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfJjWorkspaceUpdateStale)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.config_file(value)
		--: is(value, Place)
		--: returns(OfJjWorkspaceUpdateStale)
		return made({ "--config-file", value.path }, { value })
	end
	M.workspace_update_stale = command
end

return M
