-- Made by lua/commands/from_manuals/typed.lua from 126 sources, jj abandon.help to jj workspace update-stale.help. Change that or its sources, not this.
local words = require("commands.words")
local places = require("commands.places")

--: local Place = places.Place
--: local Call = words.Call
local M = {}

--: OfJj = { is = "jj", words = List(String), places = List(Place) }
--: extends(OfJj, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "jj", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfJj })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("jj", {  }, list)
	 end
	--: is_function(command.call, { List(OfJj) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfJj })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfJj })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfJj })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfJj })
	function command.version() return made({ "--version" }, {}) end
	--: is_function(command.version, {  }, { OfJj })
	function command.repository(value) return made({ "--repository", words.text(value) }, {  }) end
	--: is_function(command.repository, { String }, { OfJj })
	function command.ignore_working_copy() return made({ "--ignore-working-copy" }, {}) end
	--: is_function(command.ignore_working_copy, {  }, { OfJj })
	function command.no_integrate_operation() return made({ "--no-integrate-operation" }, {}) end
	--: is_function(command.no_integrate_operation, {  }, { OfJj })
	function command.ignore_immutable() return made({ "--ignore-immutable" }, {}) end
	--: is_function(command.ignore_immutable, {  }, { OfJj })
	function command.at_operation(value) return made({ "--at-operation", words.text(value) }, {  }) end
	--: is_function(command.at_operation, { String }, { OfJj })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfJj })
	function command.color(value) return made({ "--color", value }, {  }) end
	--: is_function(command.color, { OneOf("always", "never", "debug", "auto") }, { OfJj })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfJj })
	function command.no_pager() return made({ "--no-pager" }, {}) end
	--: is_function(command.no_pager, {  }, { OfJj })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfJj })
	function command.config_file(value) return made({ "--config-file", value.path }, { value }) end
	--: is_function(command.config_file, { Place }, { OfJj })
	M.itself = command
end

--: OfJjAbandon = { is = "jj abandon", words = List(String), places = List(Place) }
--: extends(OfJjAbandon, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "jj abandon", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfJjAbandon })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("jj", { "abandon" }, list)
	 end
	--: is_function(command.call, { List(OfJjAbandon) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfJjAbandon })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfJjAbandon })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfJjAbandon })
	function command.retain_bookmarks() return made({ "--retain-bookmarks" }, {}) end
	--: is_function(command.retain_bookmarks, {  }, { OfJjAbandon })
	function command.restore_descendants() return made({ "--restore-descendants" }, {}) end
	--: is_function(command.restore_descendants, {  }, { OfJjAbandon })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfJjAbandon })
	function command.repository(value) return made({ "--repository", words.text(value) }, {  }) end
	--: is_function(command.repository, { String }, { OfJjAbandon })
	function command.ignore_working_copy() return made({ "--ignore-working-copy" }, {}) end
	--: is_function(command.ignore_working_copy, {  }, { OfJjAbandon })
	function command.no_integrate_operation() return made({ "--no-integrate-operation" }, {}) end
	--: is_function(command.no_integrate_operation, {  }, { OfJjAbandon })
	function command.ignore_immutable() return made({ "--ignore-immutable" }, {}) end
	--: is_function(command.ignore_immutable, {  }, { OfJjAbandon })
	function command.at_operation(value) return made({ "--at-operation", words.text(value) }, {  }) end
	--: is_function(command.at_operation, { String }, { OfJjAbandon })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfJjAbandon })
	function command.color(value) return made({ "--color", value }, {  }) end
	--: is_function(command.color, { OneOf("always", "never", "debug", "auto") }, { OfJjAbandon })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfJjAbandon })
	function command.no_pager() return made({ "--no-pager" }, {}) end
	--: is_function(command.no_pager, {  }, { OfJjAbandon })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfJjAbandon })
	function command.config_file(value) return made({ "--config-file", value.path }, { value }) end
	--: is_function(command.config_file, { Place }, { OfJjAbandon })
	M.abandon = command
end

--: OfJjAbsorb = { is = "jj absorb", words = List(String), places = List(Place) }
--: extends(OfJjAbsorb, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "jj absorb", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfJjAbsorb })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("jj", { "absorb" }, list)
	 end
	--: is_function(command.call, { List(OfJjAbsorb) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfJjAbsorb })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfJjAbsorb })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfJjAbsorb })
	function command.from(value) return made({ "--from", words.text(value) }, {  }) end
	--: is_function(command.from, { String }, { OfJjAbsorb })
	function command.into(value) return made({ "--into", words.text(value) }, {  }) end
	--: is_function(command.into, { String }, { OfJjAbsorb })
	function command.interactive() return made({ "--interactive" }, {}) end
	--: is_function(command.interactive, {  }, { OfJjAbsorb })
	function command.tool(value) return made({ "--tool", words.text(value) }, {  }) end
	--: is_function(command.tool, { String }, { OfJjAbsorb })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfJjAbsorb })
	function command.repository(value) return made({ "--repository", words.text(value) }, {  }) end
	--: is_function(command.repository, { String }, { OfJjAbsorb })
	function command.ignore_working_copy() return made({ "--ignore-working-copy" }, {}) end
	--: is_function(command.ignore_working_copy, {  }, { OfJjAbsorb })
	function command.no_integrate_operation() return made({ "--no-integrate-operation" }, {}) end
	--: is_function(command.no_integrate_operation, {  }, { OfJjAbsorb })
	function command.ignore_immutable() return made({ "--ignore-immutable" }, {}) end
	--: is_function(command.ignore_immutable, {  }, { OfJjAbsorb })
	function command.at_operation(value) return made({ "--at-operation", words.text(value) }, {  }) end
	--: is_function(command.at_operation, { String }, { OfJjAbsorb })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfJjAbsorb })
	function command.color(value) return made({ "--color", value }, {  }) end
	--: is_function(command.color, { OneOf("always", "never", "debug", "auto") }, { OfJjAbsorb })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfJjAbsorb })
	function command.no_pager() return made({ "--no-pager" }, {}) end
	--: is_function(command.no_pager, {  }, { OfJjAbsorb })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfJjAbsorb })
	function command.config_file(value) return made({ "--config-file", value.path }, { value }) end
	--: is_function(command.config_file, { Place }, { OfJjAbsorb })
	M.absorb = command
end

--: OfJjArrange = { is = "jj arrange", words = List(String), places = List(Place) }
--: extends(OfJjArrange, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "jj arrange", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfJjArrange })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("jj", { "arrange" }, list)
	 end
	--: is_function(command.call, { List(OfJjArrange) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfJjArrange })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfJjArrange })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfJjArrange })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfJjArrange })
	function command.repository(value) return made({ "--repository", words.text(value) }, {  }) end
	--: is_function(command.repository, { String }, { OfJjArrange })
	function command.ignore_working_copy() return made({ "--ignore-working-copy" }, {}) end
	--: is_function(command.ignore_working_copy, {  }, { OfJjArrange })
	function command.no_integrate_operation() return made({ "--no-integrate-operation" }, {}) end
	--: is_function(command.no_integrate_operation, {  }, { OfJjArrange })
	function command.ignore_immutable() return made({ "--ignore-immutable" }, {}) end
	--: is_function(command.ignore_immutable, {  }, { OfJjArrange })
	function command.at_operation(value) return made({ "--at-operation", words.text(value) }, {  }) end
	--: is_function(command.at_operation, { String }, { OfJjArrange })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfJjArrange })
	function command.color(value) return made({ "--color", value }, {  }) end
	--: is_function(command.color, { OneOf("always", "never", "debug", "auto") }, { OfJjArrange })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfJjArrange })
	function command.no_pager() return made({ "--no-pager" }, {}) end
	--: is_function(command.no_pager, {  }, { OfJjArrange })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfJjArrange })
	function command.config_file(value) return made({ "--config-file", value.path }, { value }) end
	--: is_function(command.config_file, { Place }, { OfJjArrange })
	M.arrange = command
end

--: OfJjBisect = { is = "jj bisect", words = List(String), places = List(Place) }
--: extends(OfJjBisect, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "jj bisect", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfJjBisect })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("jj", { "bisect" }, list)
	 end
	--: is_function(command.call, { List(OfJjBisect) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfJjBisect })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfJjBisect })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfJjBisect })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfJjBisect })
	function command.repository(value) return made({ "--repository", words.text(value) }, {  }) end
	--: is_function(command.repository, { String }, { OfJjBisect })
	function command.ignore_working_copy() return made({ "--ignore-working-copy" }, {}) end
	--: is_function(command.ignore_working_copy, {  }, { OfJjBisect })
	function command.no_integrate_operation() return made({ "--no-integrate-operation" }, {}) end
	--: is_function(command.no_integrate_operation, {  }, { OfJjBisect })
	function command.ignore_immutable() return made({ "--ignore-immutable" }, {}) end
	--: is_function(command.ignore_immutable, {  }, { OfJjBisect })
	function command.at_operation(value) return made({ "--at-operation", words.text(value) }, {  }) end
	--: is_function(command.at_operation, { String }, { OfJjBisect })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfJjBisect })
	function command.color(value) return made({ "--color", value }, {  }) end
	--: is_function(command.color, { OneOf("always", "never", "debug", "auto") }, { OfJjBisect })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfJjBisect })
	function command.no_pager() return made({ "--no-pager" }, {}) end
	--: is_function(command.no_pager, {  }, { OfJjBisect })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfJjBisect })
	function command.config_file(value) return made({ "--config-file", value.path }, { value }) end
	--: is_function(command.config_file, { Place }, { OfJjBisect })
	M.bisect = command
end

--: OfJjBisectRun = { is = "jj bisect run", words = List(String), places = List(Place) }
--: extends(OfJjBisectRun, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "jj bisect run", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfJjBisectRun })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("jj", { "bisect", "run" }, list)
	 end
	--: is_function(command.call, { List(OfJjBisectRun) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfJjBisectRun })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfJjBisectRun })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfJjBisectRun })
	function command.range() return made({ "--range" }, {}) end
	--: is_function(command.range, {  }, { OfJjBisectRun })
	function command.range_(value) return made({ "--range", words.text(value) }, {  }) end
	--: is_function(command.range_, { String }, { OfJjBisectRun })
	function command.find_good() return made({ "--find-good" }, {}) end
	--: is_function(command.find_good, {  }, { OfJjBisectRun })
	function command.trust_endpoints() return made({ "--trust-endpoints" }, {}) end
	--: is_function(command.trust_endpoints, {  }, { OfJjBisectRun })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfJjBisectRun })
	function command.repository(value) return made({ "--repository", words.text(value) }, {  }) end
	--: is_function(command.repository, { String }, { OfJjBisectRun })
	function command.ignore_working_copy() return made({ "--ignore-working-copy" }, {}) end
	--: is_function(command.ignore_working_copy, {  }, { OfJjBisectRun })
	function command.no_integrate_operation() return made({ "--no-integrate-operation" }, {}) end
	--: is_function(command.no_integrate_operation, {  }, { OfJjBisectRun })
	function command.ignore_immutable() return made({ "--ignore-immutable" }, {}) end
	--: is_function(command.ignore_immutable, {  }, { OfJjBisectRun })
	function command.at_operation(value) return made({ "--at-operation", words.text(value) }, {  }) end
	--: is_function(command.at_operation, { String }, { OfJjBisectRun })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfJjBisectRun })
	function command.color(value) return made({ "--color", value }, {  }) end
	--: is_function(command.color, { OneOf("always", "never", "debug", "auto") }, { OfJjBisectRun })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfJjBisectRun })
	function command.no_pager() return made({ "--no-pager" }, {}) end
	--: is_function(command.no_pager, {  }, { OfJjBisectRun })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfJjBisectRun })
	function command.config_file(value) return made({ "--config-file", value.path }, { value }) end
	--: is_function(command.config_file, { Place }, { OfJjBisectRun })
	M.bisect_run = command
end

--: OfJjBookmark = { is = "jj bookmark", words = List(String), places = List(Place) }
--: extends(OfJjBookmark, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "jj bookmark", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfJjBookmark })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("jj", { "bookmark" }, list)
	 end
	--: is_function(command.call, { List(OfJjBookmark) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfJjBookmark })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfJjBookmark })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfJjBookmark })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfJjBookmark })
	function command.repository(value) return made({ "--repository", words.text(value) }, {  }) end
	--: is_function(command.repository, { String }, { OfJjBookmark })
	function command.ignore_working_copy() return made({ "--ignore-working-copy" }, {}) end
	--: is_function(command.ignore_working_copy, {  }, { OfJjBookmark })
	function command.no_integrate_operation() return made({ "--no-integrate-operation" }, {}) end
	--: is_function(command.no_integrate_operation, {  }, { OfJjBookmark })
	function command.ignore_immutable() return made({ "--ignore-immutable" }, {}) end
	--: is_function(command.ignore_immutable, {  }, { OfJjBookmark })
	function command.at_operation(value) return made({ "--at-operation", words.text(value) }, {  }) end
	--: is_function(command.at_operation, { String }, { OfJjBookmark })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfJjBookmark })
	function command.color(value) return made({ "--color", value }, {  }) end
	--: is_function(command.color, { OneOf("always", "never", "debug", "auto") }, { OfJjBookmark })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfJjBookmark })
	function command.no_pager() return made({ "--no-pager" }, {}) end
	--: is_function(command.no_pager, {  }, { OfJjBookmark })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfJjBookmark })
	function command.config_file(value) return made({ "--config-file", value.path }, { value }) end
	--: is_function(command.config_file, { Place }, { OfJjBookmark })
	M.bookmark = command
end

--: OfJjBookmarkAdvance = { is = "jj bookmark advance", words = List(String), places = List(Place) }
--: extends(OfJjBookmarkAdvance, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "jj bookmark advance", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfJjBookmarkAdvance })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("jj", { "bookmark", "advance" }, list)
	 end
	--: is_function(command.call, { List(OfJjBookmarkAdvance) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfJjBookmarkAdvance })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfJjBookmarkAdvance })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfJjBookmarkAdvance })
	function command.to(value) return made({ "--to", words.text(value) }, {  }) end
	--: is_function(command.to, { String }, { OfJjBookmarkAdvance })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfJjBookmarkAdvance })
	function command.repository(value) return made({ "--repository", words.text(value) }, {  }) end
	--: is_function(command.repository, { String }, { OfJjBookmarkAdvance })
	function command.ignore_working_copy() return made({ "--ignore-working-copy" }, {}) end
	--: is_function(command.ignore_working_copy, {  }, { OfJjBookmarkAdvance })
	function command.no_integrate_operation() return made({ "--no-integrate-operation" }, {}) end
	--: is_function(command.no_integrate_operation, {  }, { OfJjBookmarkAdvance })
	function command.ignore_immutable() return made({ "--ignore-immutable" }, {}) end
	--: is_function(command.ignore_immutable, {  }, { OfJjBookmarkAdvance })
	function command.at_operation(value) return made({ "--at-operation", words.text(value) }, {  }) end
	--: is_function(command.at_operation, { String }, { OfJjBookmarkAdvance })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfJjBookmarkAdvance })
	function command.color(value) return made({ "--color", value }, {  }) end
	--: is_function(command.color, { OneOf("always", "never", "debug", "auto") }, { OfJjBookmarkAdvance })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfJjBookmarkAdvance })
	function command.no_pager() return made({ "--no-pager" }, {}) end
	--: is_function(command.no_pager, {  }, { OfJjBookmarkAdvance })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfJjBookmarkAdvance })
	function command.config_file(value) return made({ "--config-file", value.path }, { value }) end
	--: is_function(command.config_file, { Place }, { OfJjBookmarkAdvance })
	M.bookmark_advance = command
end

--: OfJjBookmarkCreate = { is = "jj bookmark create", words = List(String), places = List(Place) }
--: extends(OfJjBookmarkCreate, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "jj bookmark create", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfJjBookmarkCreate })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("jj", { "bookmark", "create" }, list)
	 end
	--: is_function(command.call, { List(OfJjBookmarkCreate) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfJjBookmarkCreate })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfJjBookmarkCreate })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfJjBookmarkCreate })
	function command.revision(value) return made({ "--revision", words.text(value) }, {  }) end
	--: is_function(command.revision, { String }, { OfJjBookmarkCreate })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfJjBookmarkCreate })
	function command.repository(value) return made({ "--repository", words.text(value) }, {  }) end
	--: is_function(command.repository, { String }, { OfJjBookmarkCreate })
	function command.ignore_working_copy() return made({ "--ignore-working-copy" }, {}) end
	--: is_function(command.ignore_working_copy, {  }, { OfJjBookmarkCreate })
	function command.no_integrate_operation() return made({ "--no-integrate-operation" }, {}) end
	--: is_function(command.no_integrate_operation, {  }, { OfJjBookmarkCreate })
	function command.ignore_immutable() return made({ "--ignore-immutable" }, {}) end
	--: is_function(command.ignore_immutable, {  }, { OfJjBookmarkCreate })
	function command.at_operation(value) return made({ "--at-operation", words.text(value) }, {  }) end
	--: is_function(command.at_operation, { String }, { OfJjBookmarkCreate })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfJjBookmarkCreate })
	function command.color(value) return made({ "--color", value }, {  }) end
	--: is_function(command.color, { OneOf("always", "never", "debug", "auto") }, { OfJjBookmarkCreate })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfJjBookmarkCreate })
	function command.no_pager() return made({ "--no-pager" }, {}) end
	--: is_function(command.no_pager, {  }, { OfJjBookmarkCreate })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfJjBookmarkCreate })
	function command.config_file(value) return made({ "--config-file", value.path }, { value }) end
	--: is_function(command.config_file, { Place }, { OfJjBookmarkCreate })
	M.bookmark_create = command
end

--: OfJjBookmarkDelete = { is = "jj bookmark delete", words = List(String), places = List(Place) }
--: extends(OfJjBookmarkDelete, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "jj bookmark delete", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfJjBookmarkDelete })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("jj", { "bookmark", "delete" }, list)
	 end
	--: is_function(command.call, { List(OfJjBookmarkDelete) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfJjBookmarkDelete })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfJjBookmarkDelete })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfJjBookmarkDelete })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfJjBookmarkDelete })
	function command.repository(value) return made({ "--repository", words.text(value) }, {  }) end
	--: is_function(command.repository, { String }, { OfJjBookmarkDelete })
	function command.ignore_working_copy() return made({ "--ignore-working-copy" }, {}) end
	--: is_function(command.ignore_working_copy, {  }, { OfJjBookmarkDelete })
	function command.no_integrate_operation() return made({ "--no-integrate-operation" }, {}) end
	--: is_function(command.no_integrate_operation, {  }, { OfJjBookmarkDelete })
	function command.ignore_immutable() return made({ "--ignore-immutable" }, {}) end
	--: is_function(command.ignore_immutable, {  }, { OfJjBookmarkDelete })
	function command.at_operation(value) return made({ "--at-operation", words.text(value) }, {  }) end
	--: is_function(command.at_operation, { String }, { OfJjBookmarkDelete })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfJjBookmarkDelete })
	function command.color(value) return made({ "--color", value }, {  }) end
	--: is_function(command.color, { OneOf("always", "never", "debug", "auto") }, { OfJjBookmarkDelete })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfJjBookmarkDelete })
	function command.no_pager() return made({ "--no-pager" }, {}) end
	--: is_function(command.no_pager, {  }, { OfJjBookmarkDelete })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfJjBookmarkDelete })
	function command.config_file(value) return made({ "--config-file", value.path }, { value }) end
	--: is_function(command.config_file, { Place }, { OfJjBookmarkDelete })
	M.bookmark_delete = command
end

--: OfJjBookmarkForget = { is = "jj bookmark forget", words = List(String), places = List(Place) }
--: extends(OfJjBookmarkForget, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "jj bookmark forget", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfJjBookmarkForget })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("jj", { "bookmark", "forget" }, list)
	 end
	--: is_function(command.call, { List(OfJjBookmarkForget) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfJjBookmarkForget })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfJjBookmarkForget })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfJjBookmarkForget })
	function command.include_remotes() return made({ "--include-remotes" }, {}) end
	--: is_function(command.include_remotes, {  }, { OfJjBookmarkForget })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfJjBookmarkForget })
	function command.repository(value) return made({ "--repository", words.text(value) }, {  }) end
	--: is_function(command.repository, { String }, { OfJjBookmarkForget })
	function command.ignore_working_copy() return made({ "--ignore-working-copy" }, {}) end
	--: is_function(command.ignore_working_copy, {  }, { OfJjBookmarkForget })
	function command.no_integrate_operation() return made({ "--no-integrate-operation" }, {}) end
	--: is_function(command.no_integrate_operation, {  }, { OfJjBookmarkForget })
	function command.ignore_immutable() return made({ "--ignore-immutable" }, {}) end
	--: is_function(command.ignore_immutable, {  }, { OfJjBookmarkForget })
	function command.at_operation(value) return made({ "--at-operation", words.text(value) }, {  }) end
	--: is_function(command.at_operation, { String }, { OfJjBookmarkForget })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfJjBookmarkForget })
	function command.color(value) return made({ "--color", value }, {  }) end
	--: is_function(command.color, { OneOf("always", "never", "debug", "auto") }, { OfJjBookmarkForget })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfJjBookmarkForget })
	function command.no_pager() return made({ "--no-pager" }, {}) end
	--: is_function(command.no_pager, {  }, { OfJjBookmarkForget })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfJjBookmarkForget })
	function command.config_file(value) return made({ "--config-file", value.path }, { value }) end
	--: is_function(command.config_file, { Place }, { OfJjBookmarkForget })
	M.bookmark_forget = command
end

--: OfJjBookmarkList = { is = "jj bookmark list", words = List(String), places = List(Place) }
--: extends(OfJjBookmarkList, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "jj bookmark list", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfJjBookmarkList })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("jj", { "bookmark", "list" }, list)
	 end
	--: is_function(command.call, { List(OfJjBookmarkList) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfJjBookmarkList })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfJjBookmarkList })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfJjBookmarkList })
	function command.all_remotes() return made({ "--all-remotes" }, {}) end
	--: is_function(command.all_remotes, {  }, { OfJjBookmarkList })
	function command.remote(value) return made({ "--remote", words.text(value) }, {  }) end
	--: is_function(command.remote, { String }, { OfJjBookmarkList })
	function command.tracked() return made({ "--tracked" }, {}) end
	--: is_function(command.tracked, {  }, { OfJjBookmarkList })
	function command.conflicted() return made({ "--conflicted" }, {}) end
	--: is_function(command.conflicted, {  }, { OfJjBookmarkList })
	function command.revision(value) return made({ "--revision", words.text(value) }, {  }) end
	--: is_function(command.revision, { String }, { OfJjBookmarkList })
	function command.template(value) return made({ "--template", words.text(value) }, {  }) end
	--: is_function(command.template, { String }, { OfJjBookmarkList })
	function command.sort(value) return made({ "--sort", value }, {  }) end
	--: is_function(command.sort, { OneOf("name", "name-", "author-name", "author-name-", "author-email", "author-email-", "author-date", "author-date-", "committer-name", "committer-name-", "committer-email", "committer-email-", "committer-date", "committer-date-") }, { OfJjBookmarkList })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfJjBookmarkList })
	function command.repository(value) return made({ "--repository", words.text(value) }, {  }) end
	--: is_function(command.repository, { String }, { OfJjBookmarkList })
	function command.ignore_working_copy() return made({ "--ignore-working-copy" }, {}) end
	--: is_function(command.ignore_working_copy, {  }, { OfJjBookmarkList })
	function command.no_integrate_operation() return made({ "--no-integrate-operation" }, {}) end
	--: is_function(command.no_integrate_operation, {  }, { OfJjBookmarkList })
	function command.ignore_immutable() return made({ "--ignore-immutable" }, {}) end
	--: is_function(command.ignore_immutable, {  }, { OfJjBookmarkList })
	function command.at_operation(value) return made({ "--at-operation", words.text(value) }, {  }) end
	--: is_function(command.at_operation, { String }, { OfJjBookmarkList })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfJjBookmarkList })
	function command.color(value) return made({ "--color", value }, {  }) end
	--: is_function(command.color, { OneOf("always", "never", "debug", "auto") }, { OfJjBookmarkList })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfJjBookmarkList })
	function command.no_pager() return made({ "--no-pager" }, {}) end
	--: is_function(command.no_pager, {  }, { OfJjBookmarkList })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfJjBookmarkList })
	function command.config_file(value) return made({ "--config-file", value.path }, { value }) end
	--: is_function(command.config_file, { Place }, { OfJjBookmarkList })
	M.bookmark_list = command
end

--: OfJjBookmarkMove = { is = "jj bookmark move", words = List(String), places = List(Place) }
--: extends(OfJjBookmarkMove, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "jj bookmark move", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfJjBookmarkMove })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("jj", { "bookmark", "move" }, list)
	 end
	--: is_function(command.call, { List(OfJjBookmarkMove) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfJjBookmarkMove })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfJjBookmarkMove })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfJjBookmarkMove })
	function command.from(value) return made({ "--from", words.text(value) }, {  }) end
	--: is_function(command.from, { String }, { OfJjBookmarkMove })
	function command.to(value) return made({ "--to", words.text(value) }, {  }) end
	--: is_function(command.to, { String }, { OfJjBookmarkMove })
	function command.allow_backwards() return made({ "--allow-backwards" }, {}) end
	--: is_function(command.allow_backwards, {  }, { OfJjBookmarkMove })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfJjBookmarkMove })
	function command.repository(value) return made({ "--repository", words.text(value) }, {  }) end
	--: is_function(command.repository, { String }, { OfJjBookmarkMove })
	function command.ignore_working_copy() return made({ "--ignore-working-copy" }, {}) end
	--: is_function(command.ignore_working_copy, {  }, { OfJjBookmarkMove })
	function command.no_integrate_operation() return made({ "--no-integrate-operation" }, {}) end
	--: is_function(command.no_integrate_operation, {  }, { OfJjBookmarkMove })
	function command.ignore_immutable() return made({ "--ignore-immutable" }, {}) end
	--: is_function(command.ignore_immutable, {  }, { OfJjBookmarkMove })
	function command.at_operation(value) return made({ "--at-operation", words.text(value) }, {  }) end
	--: is_function(command.at_operation, { String }, { OfJjBookmarkMove })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfJjBookmarkMove })
	function command.color(value) return made({ "--color", value }, {  }) end
	--: is_function(command.color, { OneOf("always", "never", "debug", "auto") }, { OfJjBookmarkMove })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfJjBookmarkMove })
	function command.no_pager() return made({ "--no-pager" }, {}) end
	--: is_function(command.no_pager, {  }, { OfJjBookmarkMove })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfJjBookmarkMove })
	function command.config_file(value) return made({ "--config-file", value.path }, { value }) end
	--: is_function(command.config_file, { Place }, { OfJjBookmarkMove })
	M.bookmark_move = command
end

--: OfJjBookmarkRename = { is = "jj bookmark rename", words = List(String), places = List(Place) }
--: extends(OfJjBookmarkRename, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "jj bookmark rename", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfJjBookmarkRename })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("jj", { "bookmark", "rename" }, list)
	 end
	--: is_function(command.call, { List(OfJjBookmarkRename) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfJjBookmarkRename })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfJjBookmarkRename })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfJjBookmarkRename })
	function command.overwrite_existing() return made({ "--overwrite-existing" }, {}) end
	--: is_function(command.overwrite_existing, {  }, { OfJjBookmarkRename })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfJjBookmarkRename })
	function command.repository(value) return made({ "--repository", words.text(value) }, {  }) end
	--: is_function(command.repository, { String }, { OfJjBookmarkRename })
	function command.ignore_working_copy() return made({ "--ignore-working-copy" }, {}) end
	--: is_function(command.ignore_working_copy, {  }, { OfJjBookmarkRename })
	function command.no_integrate_operation() return made({ "--no-integrate-operation" }, {}) end
	--: is_function(command.no_integrate_operation, {  }, { OfJjBookmarkRename })
	function command.ignore_immutable() return made({ "--ignore-immutable" }, {}) end
	--: is_function(command.ignore_immutable, {  }, { OfJjBookmarkRename })
	function command.at_operation(value) return made({ "--at-operation", words.text(value) }, {  }) end
	--: is_function(command.at_operation, { String }, { OfJjBookmarkRename })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfJjBookmarkRename })
	function command.color(value) return made({ "--color", value }, {  }) end
	--: is_function(command.color, { OneOf("always", "never", "debug", "auto") }, { OfJjBookmarkRename })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfJjBookmarkRename })
	function command.no_pager() return made({ "--no-pager" }, {}) end
	--: is_function(command.no_pager, {  }, { OfJjBookmarkRename })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfJjBookmarkRename })
	function command.config_file(value) return made({ "--config-file", value.path }, { value }) end
	--: is_function(command.config_file, { Place }, { OfJjBookmarkRename })
	M.bookmark_rename = command
end

--: OfJjBookmarkSet = { is = "jj bookmark set", words = List(String), places = List(Place) }
--: extends(OfJjBookmarkSet, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "jj bookmark set", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfJjBookmarkSet })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("jj", { "bookmark", "set" }, list)
	 end
	--: is_function(command.call, { List(OfJjBookmarkSet) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfJjBookmarkSet })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfJjBookmarkSet })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfJjBookmarkSet })
	function command.revision(value) return made({ "--revision", words.text(value) }, {  }) end
	--: is_function(command.revision, { String }, { OfJjBookmarkSet })
	function command.allow_backwards() return made({ "--allow-backwards" }, {}) end
	--: is_function(command.allow_backwards, {  }, { OfJjBookmarkSet })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfJjBookmarkSet })
	function command.repository(value) return made({ "--repository", words.text(value) }, {  }) end
	--: is_function(command.repository, { String }, { OfJjBookmarkSet })
	function command.ignore_working_copy() return made({ "--ignore-working-copy" }, {}) end
	--: is_function(command.ignore_working_copy, {  }, { OfJjBookmarkSet })
	function command.no_integrate_operation() return made({ "--no-integrate-operation" }, {}) end
	--: is_function(command.no_integrate_operation, {  }, { OfJjBookmarkSet })
	function command.ignore_immutable() return made({ "--ignore-immutable" }, {}) end
	--: is_function(command.ignore_immutable, {  }, { OfJjBookmarkSet })
	function command.at_operation(value) return made({ "--at-operation", words.text(value) }, {  }) end
	--: is_function(command.at_operation, { String }, { OfJjBookmarkSet })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfJjBookmarkSet })
	function command.color(value) return made({ "--color", value }, {  }) end
	--: is_function(command.color, { OneOf("always", "never", "debug", "auto") }, { OfJjBookmarkSet })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfJjBookmarkSet })
	function command.no_pager() return made({ "--no-pager" }, {}) end
	--: is_function(command.no_pager, {  }, { OfJjBookmarkSet })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfJjBookmarkSet })
	function command.config_file(value) return made({ "--config-file", value.path }, { value }) end
	--: is_function(command.config_file, { Place }, { OfJjBookmarkSet })
	M.bookmark_set = command
end

--: OfJjBookmarkTrack = { is = "jj bookmark track", words = List(String), places = List(Place) }
--: extends(OfJjBookmarkTrack, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "jj bookmark track", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfJjBookmarkTrack })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("jj", { "bookmark", "track" }, list)
	 end
	--: is_function(command.call, { List(OfJjBookmarkTrack) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfJjBookmarkTrack })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfJjBookmarkTrack })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfJjBookmarkTrack })
	function command.remote(value) return made({ "--remote", words.text(value) }, {  }) end
	--: is_function(command.remote, { String }, { OfJjBookmarkTrack })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfJjBookmarkTrack })
	function command.repository(value) return made({ "--repository", words.text(value) }, {  }) end
	--: is_function(command.repository, { String }, { OfJjBookmarkTrack })
	function command.ignore_working_copy() return made({ "--ignore-working-copy" }, {}) end
	--: is_function(command.ignore_working_copy, {  }, { OfJjBookmarkTrack })
	function command.no_integrate_operation() return made({ "--no-integrate-operation" }, {}) end
	--: is_function(command.no_integrate_operation, {  }, { OfJjBookmarkTrack })
	function command.ignore_immutable() return made({ "--ignore-immutable" }, {}) end
	--: is_function(command.ignore_immutable, {  }, { OfJjBookmarkTrack })
	function command.at_operation(value) return made({ "--at-operation", words.text(value) }, {  }) end
	--: is_function(command.at_operation, { String }, { OfJjBookmarkTrack })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfJjBookmarkTrack })
	function command.color(value) return made({ "--color", value }, {  }) end
	--: is_function(command.color, { OneOf("always", "never", "debug", "auto") }, { OfJjBookmarkTrack })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfJjBookmarkTrack })
	function command.no_pager() return made({ "--no-pager" }, {}) end
	--: is_function(command.no_pager, {  }, { OfJjBookmarkTrack })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfJjBookmarkTrack })
	function command.config_file(value) return made({ "--config-file", value.path }, { value }) end
	--: is_function(command.config_file, { Place }, { OfJjBookmarkTrack })
	M.bookmark_track = command
end

--: OfJjBookmarkUntrack = { is = "jj bookmark untrack", words = List(String), places = List(Place) }
--: extends(OfJjBookmarkUntrack, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "jj bookmark untrack", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfJjBookmarkUntrack })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("jj", { "bookmark", "untrack" }, list)
	 end
	--: is_function(command.call, { List(OfJjBookmarkUntrack) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfJjBookmarkUntrack })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfJjBookmarkUntrack })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfJjBookmarkUntrack })
	function command.remote(value) return made({ "--remote", words.text(value) }, {  }) end
	--: is_function(command.remote, { String }, { OfJjBookmarkUntrack })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfJjBookmarkUntrack })
	function command.repository(value) return made({ "--repository", words.text(value) }, {  }) end
	--: is_function(command.repository, { String }, { OfJjBookmarkUntrack })
	function command.ignore_working_copy() return made({ "--ignore-working-copy" }, {}) end
	--: is_function(command.ignore_working_copy, {  }, { OfJjBookmarkUntrack })
	function command.no_integrate_operation() return made({ "--no-integrate-operation" }, {}) end
	--: is_function(command.no_integrate_operation, {  }, { OfJjBookmarkUntrack })
	function command.ignore_immutable() return made({ "--ignore-immutable" }, {}) end
	--: is_function(command.ignore_immutable, {  }, { OfJjBookmarkUntrack })
	function command.at_operation(value) return made({ "--at-operation", words.text(value) }, {  }) end
	--: is_function(command.at_operation, { String }, { OfJjBookmarkUntrack })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfJjBookmarkUntrack })
	function command.color(value) return made({ "--color", value }, {  }) end
	--: is_function(command.color, { OneOf("always", "never", "debug", "auto") }, { OfJjBookmarkUntrack })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfJjBookmarkUntrack })
	function command.no_pager() return made({ "--no-pager" }, {}) end
	--: is_function(command.no_pager, {  }, { OfJjBookmarkUntrack })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfJjBookmarkUntrack })
	function command.config_file(value) return made({ "--config-file", value.path }, { value }) end
	--: is_function(command.config_file, { Place }, { OfJjBookmarkUntrack })
	M.bookmark_untrack = command
end

--: OfJjCommit = { is = "jj commit", words = List(String), places = List(Place) }
--: extends(OfJjCommit, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "jj commit", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfJjCommit })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("jj", { "commit" }, list)
	 end
	--: is_function(command.call, { List(OfJjCommit) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfJjCommit })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfJjCommit })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfJjCommit })
	function command.interactive() return made({ "--interactive" }, {}) end
	--: is_function(command.interactive, {  }, { OfJjCommit })
	function command.tool(value) return made({ "--tool", words.text(value) }, {  }) end
	--: is_function(command.tool, { String }, { OfJjCommit })
	function command.message(value) return made({ "--message", words.text(value) }, {  }) end
	--: is_function(command.message, { String }, { OfJjCommit })
	function command.editor() return made({ "--editor" }, {}) end
	--: is_function(command.editor, {  }, { OfJjCommit })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfJjCommit })
	function command.repository(value) return made({ "--repository", words.text(value) }, {  }) end
	--: is_function(command.repository, { String }, { OfJjCommit })
	function command.ignore_working_copy() return made({ "--ignore-working-copy" }, {}) end
	--: is_function(command.ignore_working_copy, {  }, { OfJjCommit })
	function command.no_integrate_operation() return made({ "--no-integrate-operation" }, {}) end
	--: is_function(command.no_integrate_operation, {  }, { OfJjCommit })
	function command.ignore_immutable() return made({ "--ignore-immutable" }, {}) end
	--: is_function(command.ignore_immutable, {  }, { OfJjCommit })
	function command.at_operation(value) return made({ "--at-operation", words.text(value) }, {  }) end
	--: is_function(command.at_operation, { String }, { OfJjCommit })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfJjCommit })
	function command.color(value) return made({ "--color", value }, {  }) end
	--: is_function(command.color, { OneOf("always", "never", "debug", "auto") }, { OfJjCommit })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfJjCommit })
	function command.no_pager() return made({ "--no-pager" }, {}) end
	--: is_function(command.no_pager, {  }, { OfJjCommit })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfJjCommit })
	function command.config_file(value) return made({ "--config-file", value.path }, { value }) end
	--: is_function(command.config_file, { Place }, { OfJjCommit })
	M.commit = command
end

--: OfJjConfig = { is = "jj config", words = List(String), places = List(Place) }
--: extends(OfJjConfig, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "jj config", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfJjConfig })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("jj", { "config" }, list)
	 end
	--: is_function(command.call, { List(OfJjConfig) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfJjConfig })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfJjConfig })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfJjConfig })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfJjConfig })
	function command.repository(value) return made({ "--repository", words.text(value) }, {  }) end
	--: is_function(command.repository, { String }, { OfJjConfig })
	function command.ignore_working_copy() return made({ "--ignore-working-copy" }, {}) end
	--: is_function(command.ignore_working_copy, {  }, { OfJjConfig })
	function command.no_integrate_operation() return made({ "--no-integrate-operation" }, {}) end
	--: is_function(command.no_integrate_operation, {  }, { OfJjConfig })
	function command.ignore_immutable() return made({ "--ignore-immutable" }, {}) end
	--: is_function(command.ignore_immutable, {  }, { OfJjConfig })
	function command.at_operation(value) return made({ "--at-operation", words.text(value) }, {  }) end
	--: is_function(command.at_operation, { String }, { OfJjConfig })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfJjConfig })
	function command.color(value) return made({ "--color", value }, {  }) end
	--: is_function(command.color, { OneOf("always", "never", "debug", "auto") }, { OfJjConfig })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfJjConfig })
	function command.no_pager() return made({ "--no-pager" }, {}) end
	--: is_function(command.no_pager, {  }, { OfJjConfig })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfJjConfig })
	function command.config_file(value) return made({ "--config-file", value.path }, { value }) end
	--: is_function(command.config_file, { Place }, { OfJjConfig })
	M.config = command
end

--: OfJjConfigEdit = { is = "jj config edit", words = List(String), places = List(Place) }
--: extends(OfJjConfigEdit, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "jj config edit", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfJjConfigEdit })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("jj", { "config", "edit" }, list)
	 end
	--: is_function(command.call, { List(OfJjConfigEdit) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfJjConfigEdit })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfJjConfigEdit })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfJjConfigEdit })
	function command.user() return made({ "--user" }, {}) end
	--: is_function(command.user, {  }, { OfJjConfigEdit })
	function command.repo() return made({ "--repo" }, {}) end
	--: is_function(command.repo, {  }, { OfJjConfigEdit })
	function command.workspace() return made({ "--workspace" }, {}) end
	--: is_function(command.workspace, {  }, { OfJjConfigEdit })
	function command.file(value) return made({ "--file", value.path }, { value }) end
	--: is_function(command.file, { Place }, { OfJjConfigEdit })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfJjConfigEdit })
	function command.repository(value) return made({ "--repository", words.text(value) }, {  }) end
	--: is_function(command.repository, { String }, { OfJjConfigEdit })
	function command.ignore_working_copy() return made({ "--ignore-working-copy" }, {}) end
	--: is_function(command.ignore_working_copy, {  }, { OfJjConfigEdit })
	function command.no_integrate_operation() return made({ "--no-integrate-operation" }, {}) end
	--: is_function(command.no_integrate_operation, {  }, { OfJjConfigEdit })
	function command.ignore_immutable() return made({ "--ignore-immutable" }, {}) end
	--: is_function(command.ignore_immutable, {  }, { OfJjConfigEdit })
	function command.at_operation(value) return made({ "--at-operation", words.text(value) }, {  }) end
	--: is_function(command.at_operation, { String }, { OfJjConfigEdit })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfJjConfigEdit })
	function command.color(value) return made({ "--color", value }, {  }) end
	--: is_function(command.color, { OneOf("always", "never", "debug", "auto") }, { OfJjConfigEdit })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfJjConfigEdit })
	function command.no_pager() return made({ "--no-pager" }, {}) end
	--: is_function(command.no_pager, {  }, { OfJjConfigEdit })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfJjConfigEdit })
	function command.config_file(value) return made({ "--config-file", value.path }, { value }) end
	--: is_function(command.config_file, { Place }, { OfJjConfigEdit })
	M.config_edit = command
end

--: OfJjConfigGc = { is = "jj config gc", words = List(String), places = List(Place) }
--: extends(OfJjConfigGc, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "jj config gc", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfJjConfigGc })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("jj", { "config", "gc" }, list)
	 end
	--: is_function(command.call, { List(OfJjConfigGc) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfJjConfigGc })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfJjConfigGc })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfJjConfigGc })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfJjConfigGc })
	function command.repository(value) return made({ "--repository", words.text(value) }, {  }) end
	--: is_function(command.repository, { String }, { OfJjConfigGc })
	function command.ignore_working_copy() return made({ "--ignore-working-copy" }, {}) end
	--: is_function(command.ignore_working_copy, {  }, { OfJjConfigGc })
	function command.no_integrate_operation() return made({ "--no-integrate-operation" }, {}) end
	--: is_function(command.no_integrate_operation, {  }, { OfJjConfigGc })
	function command.ignore_immutable() return made({ "--ignore-immutable" }, {}) end
	--: is_function(command.ignore_immutable, {  }, { OfJjConfigGc })
	function command.at_operation(value) return made({ "--at-operation", words.text(value) }, {  }) end
	--: is_function(command.at_operation, { String }, { OfJjConfigGc })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfJjConfigGc })
	function command.color(value) return made({ "--color", value }, {  }) end
	--: is_function(command.color, { OneOf("always", "never", "debug", "auto") }, { OfJjConfigGc })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfJjConfigGc })
	function command.no_pager() return made({ "--no-pager" }, {}) end
	--: is_function(command.no_pager, {  }, { OfJjConfigGc })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfJjConfigGc })
	function command.config_file(value) return made({ "--config-file", value.path }, { value }) end
	--: is_function(command.config_file, { Place }, { OfJjConfigGc })
	M.config_gc = command
end

--: OfJjConfigGet = { is = "jj config get", words = List(String), places = List(Place) }
--: extends(OfJjConfigGet, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "jj config get", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfJjConfigGet })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("jj", { "config", "get" }, list)
	 end
	--: is_function(command.call, { List(OfJjConfigGet) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfJjConfigGet })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfJjConfigGet })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfJjConfigGet })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfJjConfigGet })
	function command.repository(value) return made({ "--repository", words.text(value) }, {  }) end
	--: is_function(command.repository, { String }, { OfJjConfigGet })
	function command.ignore_working_copy() return made({ "--ignore-working-copy" }, {}) end
	--: is_function(command.ignore_working_copy, {  }, { OfJjConfigGet })
	function command.no_integrate_operation() return made({ "--no-integrate-operation" }, {}) end
	--: is_function(command.no_integrate_operation, {  }, { OfJjConfigGet })
	function command.ignore_immutable() return made({ "--ignore-immutable" }, {}) end
	--: is_function(command.ignore_immutable, {  }, { OfJjConfigGet })
	function command.at_operation(value) return made({ "--at-operation", words.text(value) }, {  }) end
	--: is_function(command.at_operation, { String }, { OfJjConfigGet })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfJjConfigGet })
	function command.color(value) return made({ "--color", value }, {  }) end
	--: is_function(command.color, { OneOf("always", "never", "debug", "auto") }, { OfJjConfigGet })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfJjConfigGet })
	function command.no_pager() return made({ "--no-pager" }, {}) end
	--: is_function(command.no_pager, {  }, { OfJjConfigGet })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfJjConfigGet })
	function command.config_file(value) return made({ "--config-file", value.path }, { value }) end
	--: is_function(command.config_file, { Place }, { OfJjConfigGet })
	M.config_get = command
end

--: OfJjConfigList = { is = "jj config list", words = List(String), places = List(Place) }
--: extends(OfJjConfigList, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "jj config list", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfJjConfigList })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("jj", { "config", "list" }, list)
	 end
	--: is_function(command.call, { List(OfJjConfigList) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfJjConfigList })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfJjConfigList })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfJjConfigList })
	function command.include_defaults() return made({ "--include-defaults" }, {}) end
	--: is_function(command.include_defaults, {  }, { OfJjConfigList })
	function command.include_overridden() return made({ "--include-overridden" }, {}) end
	--: is_function(command.include_overridden, {  }, { OfJjConfigList })
	function command.user() return made({ "--user" }, {}) end
	--: is_function(command.user, {  }, { OfJjConfigList })
	function command.repo() return made({ "--repo" }, {}) end
	--: is_function(command.repo, {  }, { OfJjConfigList })
	function command.workspace() return made({ "--workspace" }, {}) end
	--: is_function(command.workspace, {  }, { OfJjConfigList })
	function command.template(value) return made({ "--template", words.text(value) }, {  }) end
	--: is_function(command.template, { String }, { OfJjConfigList })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfJjConfigList })
	function command.repository(value) return made({ "--repository", words.text(value) }, {  }) end
	--: is_function(command.repository, { String }, { OfJjConfigList })
	function command.ignore_working_copy() return made({ "--ignore-working-copy" }, {}) end
	--: is_function(command.ignore_working_copy, {  }, { OfJjConfigList })
	function command.no_integrate_operation() return made({ "--no-integrate-operation" }, {}) end
	--: is_function(command.no_integrate_operation, {  }, { OfJjConfigList })
	function command.ignore_immutable() return made({ "--ignore-immutable" }, {}) end
	--: is_function(command.ignore_immutable, {  }, { OfJjConfigList })
	function command.at_operation(value) return made({ "--at-operation", words.text(value) }, {  }) end
	--: is_function(command.at_operation, { String }, { OfJjConfigList })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfJjConfigList })
	function command.color(value) return made({ "--color", value }, {  }) end
	--: is_function(command.color, { OneOf("always", "never", "debug", "auto") }, { OfJjConfigList })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfJjConfigList })
	function command.no_pager() return made({ "--no-pager" }, {}) end
	--: is_function(command.no_pager, {  }, { OfJjConfigList })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfJjConfigList })
	function command.config_file(value) return made({ "--config-file", value.path }, { value }) end
	--: is_function(command.config_file, { Place }, { OfJjConfigList })
	M.config_list = command
end

--: OfJjConfigPath = { is = "jj config path", words = List(String), places = List(Place) }
--: extends(OfJjConfigPath, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "jj config path", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfJjConfigPath })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("jj", { "config", "path" }, list)
	 end
	--: is_function(command.call, { List(OfJjConfigPath) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfJjConfigPath })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfJjConfigPath })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfJjConfigPath })
	function command.user() return made({ "--user" }, {}) end
	--: is_function(command.user, {  }, { OfJjConfigPath })
	function command.repo() return made({ "--repo" }, {}) end
	--: is_function(command.repo, {  }, { OfJjConfigPath })
	function command.workspace() return made({ "--workspace" }, {}) end
	--: is_function(command.workspace, {  }, { OfJjConfigPath })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfJjConfigPath })
	function command.repository(value) return made({ "--repository", words.text(value) }, {  }) end
	--: is_function(command.repository, { String }, { OfJjConfigPath })
	function command.ignore_working_copy() return made({ "--ignore-working-copy" }, {}) end
	--: is_function(command.ignore_working_copy, {  }, { OfJjConfigPath })
	function command.no_integrate_operation() return made({ "--no-integrate-operation" }, {}) end
	--: is_function(command.no_integrate_operation, {  }, { OfJjConfigPath })
	function command.ignore_immutable() return made({ "--ignore-immutable" }, {}) end
	--: is_function(command.ignore_immutable, {  }, { OfJjConfigPath })
	function command.at_operation(value) return made({ "--at-operation", words.text(value) }, {  }) end
	--: is_function(command.at_operation, { String }, { OfJjConfigPath })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfJjConfigPath })
	function command.color(value) return made({ "--color", value }, {  }) end
	--: is_function(command.color, { OneOf("always", "never", "debug", "auto") }, { OfJjConfigPath })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfJjConfigPath })
	function command.no_pager() return made({ "--no-pager" }, {}) end
	--: is_function(command.no_pager, {  }, { OfJjConfigPath })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfJjConfigPath })
	function command.config_file(value) return made({ "--config-file", value.path }, { value }) end
	--: is_function(command.config_file, { Place }, { OfJjConfigPath })
	M.config_path = command
end

--: OfJjConfigSet = { is = "jj config set", words = List(String), places = List(Place) }
--: extends(OfJjConfigSet, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "jj config set", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfJjConfigSet })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("jj", { "config", "set" }, list)
	 end
	--: is_function(command.call, { List(OfJjConfigSet) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfJjConfigSet })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfJjConfigSet })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfJjConfigSet })
	function command.user() return made({ "--user" }, {}) end
	--: is_function(command.user, {  }, { OfJjConfigSet })
	function command.repo() return made({ "--repo" }, {}) end
	--: is_function(command.repo, {  }, { OfJjConfigSet })
	function command.workspace() return made({ "--workspace" }, {}) end
	--: is_function(command.workspace, {  }, { OfJjConfigSet })
	function command.file(value) return made({ "--file", value.path }, { value }) end
	--: is_function(command.file, { Place }, { OfJjConfigSet })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfJjConfigSet })
	function command.repository(value) return made({ "--repository", words.text(value) }, {  }) end
	--: is_function(command.repository, { String }, { OfJjConfigSet })
	function command.ignore_working_copy() return made({ "--ignore-working-copy" }, {}) end
	--: is_function(command.ignore_working_copy, {  }, { OfJjConfigSet })
	function command.no_integrate_operation() return made({ "--no-integrate-operation" }, {}) end
	--: is_function(command.no_integrate_operation, {  }, { OfJjConfigSet })
	function command.ignore_immutable() return made({ "--ignore-immutable" }, {}) end
	--: is_function(command.ignore_immutable, {  }, { OfJjConfigSet })
	function command.at_operation(value) return made({ "--at-operation", words.text(value) }, {  }) end
	--: is_function(command.at_operation, { String }, { OfJjConfigSet })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfJjConfigSet })
	function command.color(value) return made({ "--color", value }, {  }) end
	--: is_function(command.color, { OneOf("always", "never", "debug", "auto") }, { OfJjConfigSet })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfJjConfigSet })
	function command.no_pager() return made({ "--no-pager" }, {}) end
	--: is_function(command.no_pager, {  }, { OfJjConfigSet })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfJjConfigSet })
	function command.config_file(value) return made({ "--config-file", value.path }, { value }) end
	--: is_function(command.config_file, { Place }, { OfJjConfigSet })
	M.config_set = command
end

--: OfJjConfigUnset = { is = "jj config unset", words = List(String), places = List(Place) }
--: extends(OfJjConfigUnset, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "jj config unset", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfJjConfigUnset })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("jj", { "config", "unset" }, list)
	 end
	--: is_function(command.call, { List(OfJjConfigUnset) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfJjConfigUnset })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfJjConfigUnset })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfJjConfigUnset })
	function command.user() return made({ "--user" }, {}) end
	--: is_function(command.user, {  }, { OfJjConfigUnset })
	function command.repo() return made({ "--repo" }, {}) end
	--: is_function(command.repo, {  }, { OfJjConfigUnset })
	function command.workspace() return made({ "--workspace" }, {}) end
	--: is_function(command.workspace, {  }, { OfJjConfigUnset })
	function command.file(value) return made({ "--file", value.path }, { value }) end
	--: is_function(command.file, { Place }, { OfJjConfigUnset })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfJjConfigUnset })
	function command.repository(value) return made({ "--repository", words.text(value) }, {  }) end
	--: is_function(command.repository, { String }, { OfJjConfigUnset })
	function command.ignore_working_copy() return made({ "--ignore-working-copy" }, {}) end
	--: is_function(command.ignore_working_copy, {  }, { OfJjConfigUnset })
	function command.no_integrate_operation() return made({ "--no-integrate-operation" }, {}) end
	--: is_function(command.no_integrate_operation, {  }, { OfJjConfigUnset })
	function command.ignore_immutable() return made({ "--ignore-immutable" }, {}) end
	--: is_function(command.ignore_immutable, {  }, { OfJjConfigUnset })
	function command.at_operation(value) return made({ "--at-operation", words.text(value) }, {  }) end
	--: is_function(command.at_operation, { String }, { OfJjConfigUnset })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfJjConfigUnset })
	function command.color(value) return made({ "--color", value }, {  }) end
	--: is_function(command.color, { OneOf("always", "never", "debug", "auto") }, { OfJjConfigUnset })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfJjConfigUnset })
	function command.no_pager() return made({ "--no-pager" }, {}) end
	--: is_function(command.no_pager, {  }, { OfJjConfigUnset })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfJjConfigUnset })
	function command.config_file(value) return made({ "--config-file", value.path }, { value }) end
	--: is_function(command.config_file, { Place }, { OfJjConfigUnset })
	M.config_unset = command
end

--: OfJjConverge = { is = "jj converge", words = List(String), places = List(Place) }
--: extends(OfJjConverge, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "jj converge", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfJjConverge })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("jj", { "converge" }, list)
	 end
	--: is_function(command.call, { List(OfJjConverge) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfJjConverge })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfJjConverge })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfJjConverge })
	function command.revision(value) return made({ "--revision", words.text(value) }, {  }) end
	--: is_function(command.revision, { String }, { OfJjConverge })
	function command.no_interactive() return made({ "--no-interactive" }, {}) end
	--: is_function(command.no_interactive, {  }, { OfJjConverge })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfJjConverge })
	function command.repository(value) return made({ "--repository", words.text(value) }, {  }) end
	--: is_function(command.repository, { String }, { OfJjConverge })
	function command.ignore_working_copy() return made({ "--ignore-working-copy" }, {}) end
	--: is_function(command.ignore_working_copy, {  }, { OfJjConverge })
	function command.no_integrate_operation() return made({ "--no-integrate-operation" }, {}) end
	--: is_function(command.no_integrate_operation, {  }, { OfJjConverge })
	function command.ignore_immutable() return made({ "--ignore-immutable" }, {}) end
	--: is_function(command.ignore_immutable, {  }, { OfJjConverge })
	function command.at_operation(value) return made({ "--at-operation", words.text(value) }, {  }) end
	--: is_function(command.at_operation, { String }, { OfJjConverge })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfJjConverge })
	function command.color(value) return made({ "--color", value }, {  }) end
	--: is_function(command.color, { OneOf("always", "never", "debug", "auto") }, { OfJjConverge })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfJjConverge })
	function command.no_pager() return made({ "--no-pager" }, {}) end
	--: is_function(command.no_pager, {  }, { OfJjConverge })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfJjConverge })
	function command.config_file(value) return made({ "--config-file", value.path }, { value }) end
	--: is_function(command.config_file, { Place }, { OfJjConverge })
	M.converge = command
end

--: OfJjDescribe = { is = "jj describe", words = List(String), places = List(Place) }
--: extends(OfJjDescribe, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "jj describe", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfJjDescribe })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("jj", { "describe" }, list)
	 end
	--: is_function(command.call, { List(OfJjDescribe) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfJjDescribe })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfJjDescribe })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfJjDescribe })
	function command.message(value) return made({ "--message", words.text(value) }, {  }) end
	--: is_function(command.message, { String }, { OfJjDescribe })
	function command.stdin() return made({ "--stdin" }, {}) end
	--: is_function(command.stdin, {  }, { OfJjDescribe })
	function command.editor() return made({ "--editor" }, {}) end
	--: is_function(command.editor, {  }, { OfJjDescribe })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfJjDescribe })
	function command.repository(value) return made({ "--repository", words.text(value) }, {  }) end
	--: is_function(command.repository, { String }, { OfJjDescribe })
	function command.ignore_working_copy() return made({ "--ignore-working-copy" }, {}) end
	--: is_function(command.ignore_working_copy, {  }, { OfJjDescribe })
	function command.no_integrate_operation() return made({ "--no-integrate-operation" }, {}) end
	--: is_function(command.no_integrate_operation, {  }, { OfJjDescribe })
	function command.ignore_immutable() return made({ "--ignore-immutable" }, {}) end
	--: is_function(command.ignore_immutable, {  }, { OfJjDescribe })
	function command.at_operation(value) return made({ "--at-operation", words.text(value) }, {  }) end
	--: is_function(command.at_operation, { String }, { OfJjDescribe })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfJjDescribe })
	function command.color(value) return made({ "--color", value }, {  }) end
	--: is_function(command.color, { OneOf("always", "never", "debug", "auto") }, { OfJjDescribe })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfJjDescribe })
	function command.no_pager() return made({ "--no-pager" }, {}) end
	--: is_function(command.no_pager, {  }, { OfJjDescribe })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfJjDescribe })
	function command.config_file(value) return made({ "--config-file", value.path }, { value }) end
	--: is_function(command.config_file, { Place }, { OfJjDescribe })
	M.describe = command
end

--: OfJjDiff = { is = "jj diff", words = List(String), places = List(Place) }
--: extends(OfJjDiff, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "jj diff", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfJjDiff })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("jj", { "diff" }, list)
	 end
	--: is_function(command.call, { List(OfJjDiff) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfJjDiff })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfJjDiff })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfJjDiff })
	function command.revisions(value) return made({ "--revisions", words.text(value) }, {  }) end
	--: is_function(command.revisions, { String }, { OfJjDiff })
	function command.from(value) return made({ "--from", words.text(value) }, {  }) end
	--: is_function(command.from, { String }, { OfJjDiff })
	function command.to(value) return made({ "--to", words.text(value) }, {  }) end
	--: is_function(command.to, { String }, { OfJjDiff })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfJjDiff })
	function command.template(value) return made({ "--template", words.text(value) }, {  }) end
	--: is_function(command.template, { String }, { OfJjDiff })
	function command.summary() return made({ "--summary" }, {}) end
	--: is_function(command.summary, {  }, { OfJjDiff })
	function command.stat() return made({ "--stat" }, {}) end
	--: is_function(command.stat, {  }, { OfJjDiff })
	function command.types() return made({ "--types" }, {}) end
	--: is_function(command.types, {  }, { OfJjDiff })
	function command.name_only() return made({ "--name-only" }, {}) end
	--: is_function(command.name_only, {  }, { OfJjDiff })
	function command.e(value) return made({ "-e" .. words.text(value) }, {  }) end
	--: is_function(command.e, { String }, { OfJjDiff })
	function command.git() return made({ "--git" }, {}) end
	--: is_function(command.git, {  }, { OfJjDiff })
	function command.color_words() return made({ "--color-words" }, {}) end
	--: is_function(command.color_words, {  }, { OfJjDiff })
	function command.tool(value) return made({ "--tool", words.text(value) }, {  }) end
	--: is_function(command.tool, { String }, { OfJjDiff })
	function command.context(value) return made({ "--context", words.text(value) }, {  }) end
	--: is_function(command.context, { String }, { OfJjDiff })
	function command.ignore_all_space() return made({ "--ignore-all-space" }, {}) end
	--: is_function(command.ignore_all_space, {  }, { OfJjDiff })
	function command.ignore_space_change() return made({ "--ignore-space-change" }, {}) end
	--: is_function(command.ignore_space_change, {  }, { OfJjDiff })
	function command.repository(value) return made({ "--repository", words.text(value) }, {  }) end
	--: is_function(command.repository, { String }, { OfJjDiff })
	function command.ignore_working_copy() return made({ "--ignore-working-copy" }, {}) end
	--: is_function(command.ignore_working_copy, {  }, { OfJjDiff })
	function command.no_integrate_operation() return made({ "--no-integrate-operation" }, {}) end
	--: is_function(command.no_integrate_operation, {  }, { OfJjDiff })
	function command.ignore_immutable() return made({ "--ignore-immutable" }, {}) end
	--: is_function(command.ignore_immutable, {  }, { OfJjDiff })
	function command.at_operation(value) return made({ "--at-operation", words.text(value) }, {  }) end
	--: is_function(command.at_operation, { String }, { OfJjDiff })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfJjDiff })
	function command.color(value) return made({ "--color", value }, {  }) end
	--: is_function(command.color, { OneOf("always", "never", "debug", "auto") }, { OfJjDiff })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfJjDiff })
	function command.no_pager() return made({ "--no-pager" }, {}) end
	--: is_function(command.no_pager, {  }, { OfJjDiff })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfJjDiff })
	function command.config_file(value) return made({ "--config-file", value.path }, { value }) end
	--: is_function(command.config_file, { Place }, { OfJjDiff })
	M.diff = command
end

--: OfJjDiffedit = { is = "jj diffedit", words = List(String), places = List(Place) }
--: extends(OfJjDiffedit, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "jj diffedit", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfJjDiffedit })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("jj", { "diffedit" }, list)
	 end
	--: is_function(command.call, { List(OfJjDiffedit) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfJjDiffedit })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfJjDiffedit })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfJjDiffedit })
	function command.revision(value) return made({ "--revision", words.text(value) }, {  }) end
	--: is_function(command.revision, { String }, { OfJjDiffedit })
	function command.from(value) return made({ "--from", words.text(value) }, {  }) end
	--: is_function(command.from, { String }, { OfJjDiffedit })
	function command.to(value) return made({ "--to", words.text(value) }, {  }) end
	--: is_function(command.to, { String }, { OfJjDiffedit })
	function command.tool(value) return made({ "--tool", words.text(value) }, {  }) end
	--: is_function(command.tool, { String }, { OfJjDiffedit })
	function command.restore_descendants() return made({ "--restore-descendants" }, {}) end
	--: is_function(command.restore_descendants, {  }, { OfJjDiffedit })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfJjDiffedit })
	function command.repository(value) return made({ "--repository", words.text(value) }, {  }) end
	--: is_function(command.repository, { String }, { OfJjDiffedit })
	function command.ignore_working_copy() return made({ "--ignore-working-copy" }, {}) end
	--: is_function(command.ignore_working_copy, {  }, { OfJjDiffedit })
	function command.no_integrate_operation() return made({ "--no-integrate-operation" }, {}) end
	--: is_function(command.no_integrate_operation, {  }, { OfJjDiffedit })
	function command.ignore_immutable() return made({ "--ignore-immutable" }, {}) end
	--: is_function(command.ignore_immutable, {  }, { OfJjDiffedit })
	function command.at_operation(value) return made({ "--at-operation", words.text(value) }, {  }) end
	--: is_function(command.at_operation, { String }, { OfJjDiffedit })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfJjDiffedit })
	function command.color(value) return made({ "--color", value }, {  }) end
	--: is_function(command.color, { OneOf("always", "never", "debug", "auto") }, { OfJjDiffedit })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfJjDiffedit })
	function command.no_pager() return made({ "--no-pager" }, {}) end
	--: is_function(command.no_pager, {  }, { OfJjDiffedit })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfJjDiffedit })
	function command.config_file(value) return made({ "--config-file", value.path }, { value }) end
	--: is_function(command.config_file, { Place }, { OfJjDiffedit })
	M.diffedit = command
end

--: OfJjDuplicate = { is = "jj duplicate", words = List(String), places = List(Place) }
--: extends(OfJjDuplicate, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "jj duplicate", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfJjDuplicate })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("jj", { "duplicate" }, list)
	 end
	--: is_function(command.call, { List(OfJjDuplicate) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfJjDuplicate })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfJjDuplicate })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfJjDuplicate })
	function command.onto(value) return made({ "--onto", words.text(value) }, {  }) end
	--: is_function(command.onto, { String }, { OfJjDuplicate })
	function command.insert_after(value) return made({ "--insert-after", words.text(value) }, {  }) end
	--: is_function(command.insert_after, { String }, { OfJjDuplicate })
	function command.insert_before(value) return made({ "--insert-before", words.text(value) }, {  }) end
	--: is_function(command.insert_before, { String }, { OfJjDuplicate })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfJjDuplicate })
	function command.repository(value) return made({ "--repository", words.text(value) }, {  }) end
	--: is_function(command.repository, { String }, { OfJjDuplicate })
	function command.ignore_working_copy() return made({ "--ignore-working-copy" }, {}) end
	--: is_function(command.ignore_working_copy, {  }, { OfJjDuplicate })
	function command.no_integrate_operation() return made({ "--no-integrate-operation" }, {}) end
	--: is_function(command.no_integrate_operation, {  }, { OfJjDuplicate })
	function command.ignore_immutable() return made({ "--ignore-immutable" }, {}) end
	--: is_function(command.ignore_immutable, {  }, { OfJjDuplicate })
	function command.at_operation(value) return made({ "--at-operation", words.text(value) }, {  }) end
	--: is_function(command.at_operation, { String }, { OfJjDuplicate })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfJjDuplicate })
	function command.color(value) return made({ "--color", value }, {  }) end
	--: is_function(command.color, { OneOf("always", "never", "debug", "auto") }, { OfJjDuplicate })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfJjDuplicate })
	function command.no_pager() return made({ "--no-pager" }, {}) end
	--: is_function(command.no_pager, {  }, { OfJjDuplicate })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfJjDuplicate })
	function command.config_file(value) return made({ "--config-file", value.path }, { value }) end
	--: is_function(command.config_file, { Place }, { OfJjDuplicate })
	M.duplicate = command
end

--: OfJjEdit = { is = "jj edit", words = List(String), places = List(Place) }
--: extends(OfJjEdit, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "jj edit", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfJjEdit })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("jj", { "edit" }, list)
	 end
	--: is_function(command.call, { List(OfJjEdit) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfJjEdit })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfJjEdit })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfJjEdit })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfJjEdit })
	function command.repository(value) return made({ "--repository", words.text(value) }, {  }) end
	--: is_function(command.repository, { String }, { OfJjEdit })
	function command.ignore_working_copy() return made({ "--ignore-working-copy" }, {}) end
	--: is_function(command.ignore_working_copy, {  }, { OfJjEdit })
	function command.no_integrate_operation() return made({ "--no-integrate-operation" }, {}) end
	--: is_function(command.no_integrate_operation, {  }, { OfJjEdit })
	function command.ignore_immutable() return made({ "--ignore-immutable" }, {}) end
	--: is_function(command.ignore_immutable, {  }, { OfJjEdit })
	function command.at_operation(value) return made({ "--at-operation", words.text(value) }, {  }) end
	--: is_function(command.at_operation, { String }, { OfJjEdit })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfJjEdit })
	function command.color(value) return made({ "--color", value }, {  }) end
	--: is_function(command.color, { OneOf("always", "never", "debug", "auto") }, { OfJjEdit })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfJjEdit })
	function command.no_pager() return made({ "--no-pager" }, {}) end
	--: is_function(command.no_pager, {  }, { OfJjEdit })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfJjEdit })
	function command.config_file(value) return made({ "--config-file", value.path }, { value }) end
	--: is_function(command.config_file, { Place }, { OfJjEdit })
	M.edit = command
end

--: OfJjEvolog = { is = "jj evolog", words = List(String), places = List(Place) }
--: extends(OfJjEvolog, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "jj evolog", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfJjEvolog })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("jj", { "evolog" }, list)
	 end
	--: is_function(command.call, { List(OfJjEvolog) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfJjEvolog })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfJjEvolog })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfJjEvolog })
	function command.revisions(value) return made({ "--revisions", words.text(value) }, {  }) end
	--: is_function(command.revisions, { String }, { OfJjEvolog })
	function command.limit(value) return made({ "--limit", words.text(value) }, {  }) end
	--: is_function(command.limit, { String }, { OfJjEvolog })
	function command.reversed() return made({ "--reversed" }, {}) end
	--: is_function(command.reversed, {  }, { OfJjEvolog })
	function command.no_graph() return made({ "--no-graph" }, {}) end
	--: is_function(command.no_graph, {  }, { OfJjEvolog })
	function command.template(value) return made({ "--template", words.text(value) }, {  }) end
	--: is_function(command.template, { String }, { OfJjEvolog })
	function command.patch() return made({ "--patch" }, {}) end
	--: is_function(command.patch, {  }, { OfJjEvolog })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfJjEvolog })
	function command.summary() return made({ "--summary" }, {}) end
	--: is_function(command.summary, {  }, { OfJjEvolog })
	function command.stat() return made({ "--stat" }, {}) end
	--: is_function(command.stat, {  }, { OfJjEvolog })
	function command.types() return made({ "--types" }, {}) end
	--: is_function(command.types, {  }, { OfJjEvolog })
	function command.name_only() return made({ "--name-only" }, {}) end
	--: is_function(command.name_only, {  }, { OfJjEvolog })
	function command.e(value) return made({ "-e" .. words.text(value) }, {  }) end
	--: is_function(command.e, { String }, { OfJjEvolog })
	function command.git() return made({ "--git" }, {}) end
	--: is_function(command.git, {  }, { OfJjEvolog })
	function command.color_words() return made({ "--color-words" }, {}) end
	--: is_function(command.color_words, {  }, { OfJjEvolog })
	function command.tool(value) return made({ "--tool", words.text(value) }, {  }) end
	--: is_function(command.tool, { String }, { OfJjEvolog })
	function command.context(value) return made({ "--context", words.text(value) }, {  }) end
	--: is_function(command.context, { String }, { OfJjEvolog })
	function command.ignore_all_space() return made({ "--ignore-all-space" }, {}) end
	--: is_function(command.ignore_all_space, {  }, { OfJjEvolog })
	function command.ignore_space_change() return made({ "--ignore-space-change" }, {}) end
	--: is_function(command.ignore_space_change, {  }, { OfJjEvolog })
	function command.repository(value) return made({ "--repository", words.text(value) }, {  }) end
	--: is_function(command.repository, { String }, { OfJjEvolog })
	function command.ignore_working_copy() return made({ "--ignore-working-copy" }, {}) end
	--: is_function(command.ignore_working_copy, {  }, { OfJjEvolog })
	function command.no_integrate_operation() return made({ "--no-integrate-operation" }, {}) end
	--: is_function(command.no_integrate_operation, {  }, { OfJjEvolog })
	function command.ignore_immutable() return made({ "--ignore-immutable" }, {}) end
	--: is_function(command.ignore_immutable, {  }, { OfJjEvolog })
	function command.at_operation(value) return made({ "--at-operation", words.text(value) }, {  }) end
	--: is_function(command.at_operation, { String }, { OfJjEvolog })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfJjEvolog })
	function command.color(value) return made({ "--color", value }, {  }) end
	--: is_function(command.color, { OneOf("always", "never", "debug", "auto") }, { OfJjEvolog })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfJjEvolog })
	function command.no_pager() return made({ "--no-pager" }, {}) end
	--: is_function(command.no_pager, {  }, { OfJjEvolog })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfJjEvolog })
	function command.config_file(value) return made({ "--config-file", value.path }, { value }) end
	--: is_function(command.config_file, { Place }, { OfJjEvolog })
	M.evolog = command
end

--: OfJjFile = { is = "jj file", words = List(String), places = List(Place) }
--: extends(OfJjFile, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "jj file", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfJjFile })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("jj", { "file" }, list)
	 end
	--: is_function(command.call, { List(OfJjFile) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfJjFile })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfJjFile })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfJjFile })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfJjFile })
	function command.repository(value) return made({ "--repository", words.text(value) }, {  }) end
	--: is_function(command.repository, { String }, { OfJjFile })
	function command.ignore_working_copy() return made({ "--ignore-working-copy" }, {}) end
	--: is_function(command.ignore_working_copy, {  }, { OfJjFile })
	function command.no_integrate_operation() return made({ "--no-integrate-operation" }, {}) end
	--: is_function(command.no_integrate_operation, {  }, { OfJjFile })
	function command.ignore_immutable() return made({ "--ignore-immutable" }, {}) end
	--: is_function(command.ignore_immutable, {  }, { OfJjFile })
	function command.at_operation(value) return made({ "--at-operation", words.text(value) }, {  }) end
	--: is_function(command.at_operation, { String }, { OfJjFile })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfJjFile })
	function command.color(value) return made({ "--color", value }, {  }) end
	--: is_function(command.color, { OneOf("always", "never", "debug", "auto") }, { OfJjFile })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfJjFile })
	function command.no_pager() return made({ "--no-pager" }, {}) end
	--: is_function(command.no_pager, {  }, { OfJjFile })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfJjFile })
	function command.config_file(value) return made({ "--config-file", value.path }, { value }) end
	--: is_function(command.config_file, { Place }, { OfJjFile })
	M.file = command
end

--: OfJjFileAnnotate = { is = "jj file annotate", words = List(String), places = List(Place) }
--: extends(OfJjFileAnnotate, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "jj file annotate", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfJjFileAnnotate })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("jj", { "file", "annotate" }, list)
	 end
	--: is_function(command.call, { List(OfJjFileAnnotate) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfJjFileAnnotate })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfJjFileAnnotate })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfJjFileAnnotate })
	function command.revision(value) return made({ "--revision", words.text(value) }, {  }) end
	--: is_function(command.revision, { String }, { OfJjFileAnnotate })
	function command.template(value) return made({ "--template", words.text(value) }, {  }) end
	--: is_function(command.template, { String }, { OfJjFileAnnotate })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfJjFileAnnotate })
	function command.repository(value) return made({ "--repository", words.text(value) }, {  }) end
	--: is_function(command.repository, { String }, { OfJjFileAnnotate })
	function command.ignore_working_copy() return made({ "--ignore-working-copy" }, {}) end
	--: is_function(command.ignore_working_copy, {  }, { OfJjFileAnnotate })
	function command.no_integrate_operation() return made({ "--no-integrate-operation" }, {}) end
	--: is_function(command.no_integrate_operation, {  }, { OfJjFileAnnotate })
	function command.ignore_immutable() return made({ "--ignore-immutable" }, {}) end
	--: is_function(command.ignore_immutable, {  }, { OfJjFileAnnotate })
	function command.at_operation(value) return made({ "--at-operation", words.text(value) }, {  }) end
	--: is_function(command.at_operation, { String }, { OfJjFileAnnotate })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfJjFileAnnotate })
	function command.color(value) return made({ "--color", value }, {  }) end
	--: is_function(command.color, { OneOf("always", "never", "debug", "auto") }, { OfJjFileAnnotate })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfJjFileAnnotate })
	function command.no_pager() return made({ "--no-pager" }, {}) end
	--: is_function(command.no_pager, {  }, { OfJjFileAnnotate })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfJjFileAnnotate })
	function command.config_file(value) return made({ "--config-file", value.path }, { value }) end
	--: is_function(command.config_file, { Place }, { OfJjFileAnnotate })
	M.file_annotate = command
end

--: OfJjFileChmod = { is = "jj file chmod", words = List(String), places = List(Place) }
--: extends(OfJjFileChmod, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "jj file chmod", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfJjFileChmod })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("jj", { "file", "chmod" }, list)
	 end
	--: is_function(command.call, { List(OfJjFileChmod) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfJjFileChmod })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfJjFileChmod })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfJjFileChmod })
	function command.revision(value) return made({ "--revision", words.text(value) }, {  }) end
	--: is_function(command.revision, { String }, { OfJjFileChmod })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfJjFileChmod })
	function command.repository(value) return made({ "--repository", words.text(value) }, {  }) end
	--: is_function(command.repository, { String }, { OfJjFileChmod })
	function command.ignore_working_copy() return made({ "--ignore-working-copy" }, {}) end
	--: is_function(command.ignore_working_copy, {  }, { OfJjFileChmod })
	function command.no_integrate_operation() return made({ "--no-integrate-operation" }, {}) end
	--: is_function(command.no_integrate_operation, {  }, { OfJjFileChmod })
	function command.ignore_immutable() return made({ "--ignore-immutable" }, {}) end
	--: is_function(command.ignore_immutable, {  }, { OfJjFileChmod })
	function command.at_operation(value) return made({ "--at-operation", words.text(value) }, {  }) end
	--: is_function(command.at_operation, { String }, { OfJjFileChmod })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfJjFileChmod })
	function command.color(value) return made({ "--color", value }, {  }) end
	--: is_function(command.color, { OneOf("always", "never", "debug", "auto") }, { OfJjFileChmod })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfJjFileChmod })
	function command.no_pager() return made({ "--no-pager" }, {}) end
	--: is_function(command.no_pager, {  }, { OfJjFileChmod })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfJjFileChmod })
	function command.config_file(value) return made({ "--config-file", value.path }, { value }) end
	--: is_function(command.config_file, { Place }, { OfJjFileChmod })
	M.file_chmod = command
end

--: OfJjFileDelete = { is = "jj file delete", words = List(String), places = List(Place) }
--: extends(OfJjFileDelete, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "jj file delete", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfJjFileDelete })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("jj", { "file", "delete" }, list)
	 end
	--: is_function(command.call, { List(OfJjFileDelete) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfJjFileDelete })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfJjFileDelete })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfJjFileDelete })
	function command.revision(value) return made({ "--revision", words.text(value) }, {  }) end
	--: is_function(command.revision, { String }, { OfJjFileDelete })
	function command.restore_descendants() return made({ "--restore-descendants" }, {}) end
	--: is_function(command.restore_descendants, {  }, { OfJjFileDelete })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfJjFileDelete })
	function command.repository(value) return made({ "--repository", words.text(value) }, {  }) end
	--: is_function(command.repository, { String }, { OfJjFileDelete })
	function command.ignore_working_copy() return made({ "--ignore-working-copy" }, {}) end
	--: is_function(command.ignore_working_copy, {  }, { OfJjFileDelete })
	function command.no_integrate_operation() return made({ "--no-integrate-operation" }, {}) end
	--: is_function(command.no_integrate_operation, {  }, { OfJjFileDelete })
	function command.ignore_immutable() return made({ "--ignore-immutable" }, {}) end
	--: is_function(command.ignore_immutable, {  }, { OfJjFileDelete })
	function command.at_operation(value) return made({ "--at-operation", words.text(value) }, {  }) end
	--: is_function(command.at_operation, { String }, { OfJjFileDelete })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfJjFileDelete })
	function command.color(value) return made({ "--color", value }, {  }) end
	--: is_function(command.color, { OneOf("always", "never", "debug", "auto") }, { OfJjFileDelete })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfJjFileDelete })
	function command.no_pager() return made({ "--no-pager" }, {}) end
	--: is_function(command.no_pager, {  }, { OfJjFileDelete })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfJjFileDelete })
	function command.config_file(value) return made({ "--config-file", value.path }, { value }) end
	--: is_function(command.config_file, { Place }, { OfJjFileDelete })
	M.file_delete = command
end

--: OfJjFileEdit = { is = "jj file edit", words = List(String), places = List(Place) }
--: extends(OfJjFileEdit, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "jj file edit", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfJjFileEdit })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("jj", { "file", "edit" }, list)
	 end
	--: is_function(command.call, { List(OfJjFileEdit) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfJjFileEdit })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfJjFileEdit })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfJjFileEdit })
	function command.revision(value) return made({ "--revision", words.text(value) }, {  }) end
	--: is_function(command.revision, { String }, { OfJjFileEdit })
	function command.restore_descendants() return made({ "--restore-descendants" }, {}) end
	--: is_function(command.restore_descendants, {  }, { OfJjFileEdit })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfJjFileEdit })
	function command.repository(value) return made({ "--repository", words.text(value) }, {  }) end
	--: is_function(command.repository, { String }, { OfJjFileEdit })
	function command.ignore_working_copy() return made({ "--ignore-working-copy" }, {}) end
	--: is_function(command.ignore_working_copy, {  }, { OfJjFileEdit })
	function command.no_integrate_operation() return made({ "--no-integrate-operation" }, {}) end
	--: is_function(command.no_integrate_operation, {  }, { OfJjFileEdit })
	function command.ignore_immutable() return made({ "--ignore-immutable" }, {}) end
	--: is_function(command.ignore_immutable, {  }, { OfJjFileEdit })
	function command.at_operation(value) return made({ "--at-operation", words.text(value) }, {  }) end
	--: is_function(command.at_operation, { String }, { OfJjFileEdit })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfJjFileEdit })
	function command.color(value) return made({ "--color", value }, {  }) end
	--: is_function(command.color, { OneOf("always", "never", "debug", "auto") }, { OfJjFileEdit })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfJjFileEdit })
	function command.no_pager() return made({ "--no-pager" }, {}) end
	--: is_function(command.no_pager, {  }, { OfJjFileEdit })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfJjFileEdit })
	function command.config_file(value) return made({ "--config-file", value.path }, { value }) end
	--: is_function(command.config_file, { Place }, { OfJjFileEdit })
	M.file_edit = command
end

--: OfJjFileList = { is = "jj file list", words = List(String), places = List(Place) }
--: extends(OfJjFileList, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "jj file list", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfJjFileList })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("jj", { "file", "list" }, list)
	 end
	--: is_function(command.call, { List(OfJjFileList) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfJjFileList })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfJjFileList })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfJjFileList })
	function command.revision(value) return made({ "--revision", words.text(value) }, {  }) end
	--: is_function(command.revision, { String }, { OfJjFileList })
	function command.template(value) return made({ "--template", words.text(value) }, {  }) end
	--: is_function(command.template, { String }, { OfJjFileList })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfJjFileList })
	function command.repository(value) return made({ "--repository", words.text(value) }, {  }) end
	--: is_function(command.repository, { String }, { OfJjFileList })
	function command.ignore_working_copy() return made({ "--ignore-working-copy" }, {}) end
	--: is_function(command.ignore_working_copy, {  }, { OfJjFileList })
	function command.no_integrate_operation() return made({ "--no-integrate-operation" }, {}) end
	--: is_function(command.no_integrate_operation, {  }, { OfJjFileList })
	function command.ignore_immutable() return made({ "--ignore-immutable" }, {}) end
	--: is_function(command.ignore_immutable, {  }, { OfJjFileList })
	function command.at_operation(value) return made({ "--at-operation", words.text(value) }, {  }) end
	--: is_function(command.at_operation, { String }, { OfJjFileList })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfJjFileList })
	function command.color(value) return made({ "--color", value }, {  }) end
	--: is_function(command.color, { OneOf("always", "never", "debug", "auto") }, { OfJjFileList })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfJjFileList })
	function command.no_pager() return made({ "--no-pager" }, {}) end
	--: is_function(command.no_pager, {  }, { OfJjFileList })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfJjFileList })
	function command.config_file(value) return made({ "--config-file", value.path }, { value }) end
	--: is_function(command.config_file, { Place }, { OfJjFileList })
	M.file_list = command
end

--: OfJjFileSearch = { is = "jj file search", words = List(String), places = List(Place) }
--: extends(OfJjFileSearch, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "jj file search", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfJjFileSearch })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("jj", { "file", "search" }, list)
	 end
	--: is_function(command.call, { List(OfJjFileSearch) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfJjFileSearch })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfJjFileSearch })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfJjFileSearch })
	function command.pattern() return made({ "--pattern" }, {}) end
	--: is_function(command.pattern, {  }, { OfJjFileSearch })
	function command.revision(value) return made({ "--revision", words.text(value) }, {  }) end
	--: is_function(command.revision, { String }, { OfJjFileSearch })
	function command.pattern_(value) return made({ "--pattern", words.text(value) }, {  }) end
	--: is_function(command.pattern_, { String }, { OfJjFileSearch })
	function command.name_only() return made({ "--name-only" }, {}) end
	--: is_function(command.name_only, {  }, { OfJjFileSearch })
	function command.line_number() return made({ "--line-number" }, {}) end
	--: is_function(command.line_number, {  }, { OfJjFileSearch })
	function command.binary_as_text() return made({ "--binary-as-text" }, {}) end
	--: is_function(command.binary_as_text, {  }, { OfJjFileSearch })
	function command.skip_binary() return made({ "--skip-binary" }, {}) end
	--: is_function(command.skip_binary, {  }, { OfJjFileSearch })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfJjFileSearch })
	function command.repository(value) return made({ "--repository", words.text(value) }, {  }) end
	--: is_function(command.repository, { String }, { OfJjFileSearch })
	function command.ignore_working_copy() return made({ "--ignore-working-copy" }, {}) end
	--: is_function(command.ignore_working_copy, {  }, { OfJjFileSearch })
	function command.no_integrate_operation() return made({ "--no-integrate-operation" }, {}) end
	--: is_function(command.no_integrate_operation, {  }, { OfJjFileSearch })
	function command.ignore_immutable() return made({ "--ignore-immutable" }, {}) end
	--: is_function(command.ignore_immutable, {  }, { OfJjFileSearch })
	function command.at_operation(value) return made({ "--at-operation", words.text(value) }, {  }) end
	--: is_function(command.at_operation, { String }, { OfJjFileSearch })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfJjFileSearch })
	function command.color(value) return made({ "--color", value }, {  }) end
	--: is_function(command.color, { OneOf("always", "never", "debug", "auto") }, { OfJjFileSearch })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfJjFileSearch })
	function command.no_pager() return made({ "--no-pager" }, {}) end
	--: is_function(command.no_pager, {  }, { OfJjFileSearch })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfJjFileSearch })
	function command.config_file(value) return made({ "--config-file", value.path }, { value }) end
	--: is_function(command.config_file, { Place }, { OfJjFileSearch })
	M.file_search = command
end

--: OfJjFileShow = { is = "jj file show", words = List(String), places = List(Place) }
--: extends(OfJjFileShow, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "jj file show", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfJjFileShow })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("jj", { "file", "show" }, list)
	 end
	--: is_function(command.call, { List(OfJjFileShow) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfJjFileShow })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfJjFileShow })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfJjFileShow })
	function command.revision(value) return made({ "--revision", words.text(value) }, {  }) end
	--: is_function(command.revision, { String }, { OfJjFileShow })
	function command.template(value) return made({ "--template", words.text(value) }, {  }) end
	--: is_function(command.template, { String }, { OfJjFileShow })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfJjFileShow })
	function command.repository(value) return made({ "--repository", words.text(value) }, {  }) end
	--: is_function(command.repository, { String }, { OfJjFileShow })
	function command.ignore_working_copy() return made({ "--ignore-working-copy" }, {}) end
	--: is_function(command.ignore_working_copy, {  }, { OfJjFileShow })
	function command.no_integrate_operation() return made({ "--no-integrate-operation" }, {}) end
	--: is_function(command.no_integrate_operation, {  }, { OfJjFileShow })
	function command.ignore_immutable() return made({ "--ignore-immutable" }, {}) end
	--: is_function(command.ignore_immutable, {  }, { OfJjFileShow })
	function command.at_operation(value) return made({ "--at-operation", words.text(value) }, {  }) end
	--: is_function(command.at_operation, { String }, { OfJjFileShow })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfJjFileShow })
	function command.color(value) return made({ "--color", value }, {  }) end
	--: is_function(command.color, { OneOf("always", "never", "debug", "auto") }, { OfJjFileShow })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfJjFileShow })
	function command.no_pager() return made({ "--no-pager" }, {}) end
	--: is_function(command.no_pager, {  }, { OfJjFileShow })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfJjFileShow })
	function command.config_file(value) return made({ "--config-file", value.path }, { value }) end
	--: is_function(command.config_file, { Place }, { OfJjFileShow })
	M.file_show = command
end

--: OfJjFileTrack = { is = "jj file track", words = List(String), places = List(Place) }
--: extends(OfJjFileTrack, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "jj file track", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfJjFileTrack })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("jj", { "file", "track" }, list)
	 end
	--: is_function(command.call, { List(OfJjFileTrack) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfJjFileTrack })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfJjFileTrack })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfJjFileTrack })
	function command.include_ignored() return made({ "--include-ignored" }, {}) end
	--: is_function(command.include_ignored, {  }, { OfJjFileTrack })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfJjFileTrack })
	function command.repository(value) return made({ "--repository", words.text(value) }, {  }) end
	--: is_function(command.repository, { String }, { OfJjFileTrack })
	function command.ignore_working_copy() return made({ "--ignore-working-copy" }, {}) end
	--: is_function(command.ignore_working_copy, {  }, { OfJjFileTrack })
	function command.no_integrate_operation() return made({ "--no-integrate-operation" }, {}) end
	--: is_function(command.no_integrate_operation, {  }, { OfJjFileTrack })
	function command.ignore_immutable() return made({ "--ignore-immutable" }, {}) end
	--: is_function(command.ignore_immutable, {  }, { OfJjFileTrack })
	function command.at_operation(value) return made({ "--at-operation", words.text(value) }, {  }) end
	--: is_function(command.at_operation, { String }, { OfJjFileTrack })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfJjFileTrack })
	function command.color(value) return made({ "--color", value }, {  }) end
	--: is_function(command.color, { OneOf("always", "never", "debug", "auto") }, { OfJjFileTrack })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfJjFileTrack })
	function command.no_pager() return made({ "--no-pager" }, {}) end
	--: is_function(command.no_pager, {  }, { OfJjFileTrack })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfJjFileTrack })
	function command.config_file(value) return made({ "--config-file", value.path }, { value }) end
	--: is_function(command.config_file, { Place }, { OfJjFileTrack })
	M.file_track = command
end

--: OfJjFileUntrack = { is = "jj file untrack", words = List(String), places = List(Place) }
--: extends(OfJjFileUntrack, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "jj file untrack", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfJjFileUntrack })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("jj", { "file", "untrack" }, list)
	 end
	--: is_function(command.call, { List(OfJjFileUntrack) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfJjFileUntrack })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfJjFileUntrack })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfJjFileUntrack })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfJjFileUntrack })
	function command.repository(value) return made({ "--repository", words.text(value) }, {  }) end
	--: is_function(command.repository, { String }, { OfJjFileUntrack })
	function command.ignore_working_copy() return made({ "--ignore-working-copy" }, {}) end
	--: is_function(command.ignore_working_copy, {  }, { OfJjFileUntrack })
	function command.no_integrate_operation() return made({ "--no-integrate-operation" }, {}) end
	--: is_function(command.no_integrate_operation, {  }, { OfJjFileUntrack })
	function command.ignore_immutable() return made({ "--ignore-immutable" }, {}) end
	--: is_function(command.ignore_immutable, {  }, { OfJjFileUntrack })
	function command.at_operation(value) return made({ "--at-operation", words.text(value) }, {  }) end
	--: is_function(command.at_operation, { String }, { OfJjFileUntrack })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfJjFileUntrack })
	function command.color(value) return made({ "--color", value }, {  }) end
	--: is_function(command.color, { OneOf("always", "never", "debug", "auto") }, { OfJjFileUntrack })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfJjFileUntrack })
	function command.no_pager() return made({ "--no-pager" }, {}) end
	--: is_function(command.no_pager, {  }, { OfJjFileUntrack })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfJjFileUntrack })
	function command.config_file(value) return made({ "--config-file", value.path }, { value }) end
	--: is_function(command.config_file, { Place }, { OfJjFileUntrack })
	M.file_untrack = command
end

--: OfJjFix = { is = "jj fix", words = List(String), places = List(Place) }
--: extends(OfJjFix, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "jj fix", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfJjFix })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("jj", { "fix" }, list)
	 end
	--: is_function(command.call, { List(OfJjFix) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfJjFix })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfJjFix })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfJjFix })
	function command.source(value) return made({ "--source", words.text(value) }, {  }) end
	--: is_function(command.source, { String }, { OfJjFix })
	function command.include_unchanged_files() return made({ "--include-unchanged-files" }, {}) end
	--: is_function(command.include_unchanged_files, {  }, { OfJjFix })
	function command.all_lines() return made({ "--all-lines" }, {}) end
	--: is_function(command.all_lines, {  }, { OfJjFix })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfJjFix })
	function command.repository(value) return made({ "--repository", words.text(value) }, {  }) end
	--: is_function(command.repository, { String }, { OfJjFix })
	function command.ignore_working_copy() return made({ "--ignore-working-copy" }, {}) end
	--: is_function(command.ignore_working_copy, {  }, { OfJjFix })
	function command.no_integrate_operation() return made({ "--no-integrate-operation" }, {}) end
	--: is_function(command.no_integrate_operation, {  }, { OfJjFix })
	function command.ignore_immutable() return made({ "--ignore-immutable" }, {}) end
	--: is_function(command.ignore_immutable, {  }, { OfJjFix })
	function command.at_operation(value) return made({ "--at-operation", words.text(value) }, {  }) end
	--: is_function(command.at_operation, { String }, { OfJjFix })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfJjFix })
	function command.color(value) return made({ "--color", value }, {  }) end
	--: is_function(command.color, { OneOf("always", "never", "debug", "auto") }, { OfJjFix })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfJjFix })
	function command.no_pager() return made({ "--no-pager" }, {}) end
	--: is_function(command.no_pager, {  }, { OfJjFix })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfJjFix })
	function command.config_file(value) return made({ "--config-file", value.path }, { value }) end
	--: is_function(command.config_file, { Place }, { OfJjFix })
	M.fix = command
end

--: OfJjGerrit = { is = "jj gerrit", words = List(String), places = List(Place) }
--: extends(OfJjGerrit, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "jj gerrit", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfJjGerrit })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("jj", { "gerrit" }, list)
	 end
	--: is_function(command.call, { List(OfJjGerrit) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfJjGerrit })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfJjGerrit })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfJjGerrit })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfJjGerrit })
	function command.repository(value) return made({ "--repository", words.text(value) }, {  }) end
	--: is_function(command.repository, { String }, { OfJjGerrit })
	function command.ignore_working_copy() return made({ "--ignore-working-copy" }, {}) end
	--: is_function(command.ignore_working_copy, {  }, { OfJjGerrit })
	function command.no_integrate_operation() return made({ "--no-integrate-operation" }, {}) end
	--: is_function(command.no_integrate_operation, {  }, { OfJjGerrit })
	function command.ignore_immutable() return made({ "--ignore-immutable" }, {}) end
	--: is_function(command.ignore_immutable, {  }, { OfJjGerrit })
	function command.at_operation(value) return made({ "--at-operation", words.text(value) }, {  }) end
	--: is_function(command.at_operation, { String }, { OfJjGerrit })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfJjGerrit })
	function command.color(value) return made({ "--color", value }, {  }) end
	--: is_function(command.color, { OneOf("always", "never", "debug", "auto") }, { OfJjGerrit })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfJjGerrit })
	function command.no_pager() return made({ "--no-pager" }, {}) end
	--: is_function(command.no_pager, {  }, { OfJjGerrit })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfJjGerrit })
	function command.config_file(value) return made({ "--config-file", value.path }, { value }) end
	--: is_function(command.config_file, { Place }, { OfJjGerrit })
	M.gerrit = command
end

--: OfJjGerritUpload = { is = "jj gerrit upload", words = List(String), places = List(Place) }
--: extends(OfJjGerritUpload, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "jj gerrit upload", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfJjGerritUpload })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("jj", { "gerrit", "upload" }, list)
	 end
	--: is_function(command.call, { List(OfJjGerritUpload) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfJjGerritUpload })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfJjGerritUpload })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfJjGerritUpload })
	function command.revision(value) return made({ "--revision", words.text(value) }, {  }) end
	--: is_function(command.revision, { String }, { OfJjGerritUpload })
	function command.remote_branch(value) return made({ "--remote-branch", words.text(value) }, {  }) end
	--: is_function(command.remote_branch, { String }, { OfJjGerritUpload })
	function command.remote(value) return made({ "--remote", words.text(value) }, {  }) end
	--: is_function(command.remote, { String }, { OfJjGerritUpload })
	function command.dry_run() return made({ "--dry-run" }, {}) end
	--: is_function(command.dry_run, {  }, { OfJjGerritUpload })
	function command.reviewer(value) return made({ "--reviewer", words.text(value) }, {  }) end
	--: is_function(command.reviewer, { String }, { OfJjGerritUpload })
	function command.cc(value) return made({ "--cc", words.text(value) }, {  }) end
	--: is_function(command.cc, { String }, { OfJjGerritUpload })
	function command.label(value) return made({ "--label", words.text(value) }, {  }) end
	--: is_function(command.label, { String }, { OfJjGerritUpload })
	function command.topic(value) return made({ "--topic", words.text(value) }, {  }) end
	--: is_function(command.topic, { String }, { OfJjGerritUpload })
	function command.hashtag(value) return made({ "--hashtag", words.text(value) }, {  }) end
	--: is_function(command.hashtag, { String }, { OfJjGerritUpload })
	function command.message(value) return made({ "--message", words.text(value) }, {  }) end
	--: is_function(command.message, { String }, { OfJjGerritUpload })
	function command.edit() return made({ "--edit" }, {}) end
	--: is_function(command.edit, {  }, { OfJjGerritUpload })
	function command.wip() return made({ "--wip" }, {}) end
	--: is_function(command.wip, {  }, { OfJjGerritUpload })
	function command.ready() return made({ "--ready" }, {}) end
	--: is_function(command.ready, {  }, { OfJjGerritUpload })
	function command.private() return made({ "--private" }, {}) end
	--: is_function(command.private, {  }, { OfJjGerritUpload })
	function command.remove_private() return made({ "--remove-private" }, {}) end
	--: is_function(command.remove_private, {  }, { OfJjGerritUpload })
	function command.publish_comments() return made({ "--publish-comments" }, {}) end
	--: is_function(command.publish_comments, {  }, { OfJjGerritUpload })
	function command.no_publish_comments() return made({ "--no-publish-comments" }, {}) end
	--: is_function(command.no_publish_comments, {  }, { OfJjGerritUpload })
	function command.notify(value) return made({ "--notify", words.text(value) }, {  }) end
	--: is_function(command.notify, { String }, { OfJjGerritUpload })
	function command.submit() return made({ "--submit" }, {}) end
	--: is_function(command.submit, {  }, { OfJjGerritUpload })
	function command.skip_validation() return made({ "--skip-validation" }, {}) end
	--: is_function(command.skip_validation, {  }, { OfJjGerritUpload })
	function command.merged() return made({ "--merged" }, {}) end
	--: is_function(command.merged, {  }, { OfJjGerritUpload })
	function command.ignore_attention_set() return made({ "--ignore-attention-set" }, {}) end
	--: is_function(command.ignore_attention_set, {  }, { OfJjGerritUpload })
	function command.deadline(value) return made({ "--deadline", words.text(value) }, {  }) end
	--: is_function(command.deadline, { String }, { OfJjGerritUpload })
	function command.custom(value) return made({ "--custom", words.text(value) }, {  }) end
	--: is_function(command.custom, { String }, { OfJjGerritUpload })
	function command.option(value) return made({ "--option", words.text(value) }, {  }) end
	--: is_function(command.option, { String }, { OfJjGerritUpload })
	function command.trace(value) return made({ "--trace", words.text(value) }, {  }) end
	--: is_function(command.trace, { String }, { OfJjGerritUpload })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfJjGerritUpload })
	function command.repository(value) return made({ "--repository", words.text(value) }, {  }) end
	--: is_function(command.repository, { String }, { OfJjGerritUpload })
	function command.ignore_working_copy() return made({ "--ignore-working-copy" }, {}) end
	--: is_function(command.ignore_working_copy, {  }, { OfJjGerritUpload })
	function command.no_integrate_operation() return made({ "--no-integrate-operation" }, {}) end
	--: is_function(command.no_integrate_operation, {  }, { OfJjGerritUpload })
	function command.ignore_immutable() return made({ "--ignore-immutable" }, {}) end
	--: is_function(command.ignore_immutable, {  }, { OfJjGerritUpload })
	function command.at_operation(value) return made({ "--at-operation", words.text(value) }, {  }) end
	--: is_function(command.at_operation, { String }, { OfJjGerritUpload })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfJjGerritUpload })
	function command.color(value) return made({ "--color", value }, {  }) end
	--: is_function(command.color, { OneOf("always", "never", "debug", "auto") }, { OfJjGerritUpload })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfJjGerritUpload })
	function command.no_pager() return made({ "--no-pager" }, {}) end
	--: is_function(command.no_pager, {  }, { OfJjGerritUpload })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfJjGerritUpload })
	function command.config_file(value) return made({ "--config-file", value.path }, { value }) end
	--: is_function(command.config_file, { Place }, { OfJjGerritUpload })
	M.gerrit_upload = command
end

--: OfJjGit = { is = "jj git", words = List(String), places = List(Place) }
--: extends(OfJjGit, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "jj git", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfJjGit })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("jj", { "git" }, list)
	 end
	--: is_function(command.call, { List(OfJjGit) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfJjGit })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfJjGit })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfJjGit })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfJjGit })
	function command.repository(value) return made({ "--repository", words.text(value) }, {  }) end
	--: is_function(command.repository, { String }, { OfJjGit })
	function command.ignore_working_copy() return made({ "--ignore-working-copy" }, {}) end
	--: is_function(command.ignore_working_copy, {  }, { OfJjGit })
	function command.no_integrate_operation() return made({ "--no-integrate-operation" }, {}) end
	--: is_function(command.no_integrate_operation, {  }, { OfJjGit })
	function command.ignore_immutable() return made({ "--ignore-immutable" }, {}) end
	--: is_function(command.ignore_immutable, {  }, { OfJjGit })
	function command.at_operation(value) return made({ "--at-operation", words.text(value) }, {  }) end
	--: is_function(command.at_operation, { String }, { OfJjGit })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfJjGit })
	function command.color(value) return made({ "--color", value }, {  }) end
	--: is_function(command.color, { OneOf("always", "never", "debug", "auto") }, { OfJjGit })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfJjGit })
	function command.no_pager() return made({ "--no-pager" }, {}) end
	--: is_function(command.no_pager, {  }, { OfJjGit })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfJjGit })
	function command.config_file(value) return made({ "--config-file", value.path }, { value }) end
	--: is_function(command.config_file, { Place }, { OfJjGit })
	M.git = command
end

--: OfJjGitClone = { is = "jj git clone", words = List(String), places = List(Place) }
--: extends(OfJjGitClone, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "jj git clone", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfJjGitClone })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("jj", { "git", "clone" }, list)
	 end
	--: is_function(command.call, { List(OfJjGitClone) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfJjGitClone })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfJjGitClone })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfJjGitClone })
	function command.remote(value) return made({ "--remote", words.text(value) }, {  }) end
	--: is_function(command.remote, { String }, { OfJjGitClone })
	function command.colocate() return made({ "--colocate" }, {}) end
	--: is_function(command.colocate, {  }, { OfJjGitClone })
	function command.no_colocate() return made({ "--no-colocate" }, {}) end
	--: is_function(command.no_colocate, {  }, { OfJjGitClone })
	function command.depth(value) return made({ "--depth", words.text(value) }, {  }) end
	--: is_function(command.depth, { String }, { OfJjGitClone })
	function command.branch(value) return made({ "--branch", words.text(value) }, {  }) end
	--: is_function(command.branch, { String }, { OfJjGitClone })
	function command.tag(value) return made({ "--tag", words.text(value) }, {  }) end
	--: is_function(command.tag, { String }, { OfJjGitClone })
	function command.object_hash(value) return made({ "--object-hash", value }, {  }) end
	--: is_function(command.object_hash, { OneOf("sha1", "sha256") }, { OfJjGitClone })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfJjGitClone })
	function command.repository(value) return made({ "--repository", words.text(value) }, {  }) end
	--: is_function(command.repository, { String }, { OfJjGitClone })
	function command.ignore_working_copy() return made({ "--ignore-working-copy" }, {}) end
	--: is_function(command.ignore_working_copy, {  }, { OfJjGitClone })
	function command.no_integrate_operation() return made({ "--no-integrate-operation" }, {}) end
	--: is_function(command.no_integrate_operation, {  }, { OfJjGitClone })
	function command.ignore_immutable() return made({ "--ignore-immutable" }, {}) end
	--: is_function(command.ignore_immutable, {  }, { OfJjGitClone })
	function command.at_operation(value) return made({ "--at-operation", words.text(value) }, {  }) end
	--: is_function(command.at_operation, { String }, { OfJjGitClone })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfJjGitClone })
	function command.color(value) return made({ "--color", value }, {  }) end
	--: is_function(command.color, { OneOf("always", "never", "debug", "auto") }, { OfJjGitClone })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfJjGitClone })
	function command.no_pager() return made({ "--no-pager" }, {}) end
	--: is_function(command.no_pager, {  }, { OfJjGitClone })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfJjGitClone })
	function command.config_file(value) return made({ "--config-file", value.path }, { value }) end
	--: is_function(command.config_file, { Place }, { OfJjGitClone })
	M.git_clone = command
end

--: OfJjGitColocation = { is = "jj git colocation", words = List(String), places = List(Place) }
--: extends(OfJjGitColocation, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "jj git colocation", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfJjGitColocation })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("jj", { "git", "colocation" }, list)
	 end
	--: is_function(command.call, { List(OfJjGitColocation) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfJjGitColocation })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfJjGitColocation })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfJjGitColocation })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfJjGitColocation })
	function command.repository(value) return made({ "--repository", words.text(value) }, {  }) end
	--: is_function(command.repository, { String }, { OfJjGitColocation })
	function command.ignore_working_copy() return made({ "--ignore-working-copy" }, {}) end
	--: is_function(command.ignore_working_copy, {  }, { OfJjGitColocation })
	function command.no_integrate_operation() return made({ "--no-integrate-operation" }, {}) end
	--: is_function(command.no_integrate_operation, {  }, { OfJjGitColocation })
	function command.ignore_immutable() return made({ "--ignore-immutable" }, {}) end
	--: is_function(command.ignore_immutable, {  }, { OfJjGitColocation })
	function command.at_operation(value) return made({ "--at-operation", words.text(value) }, {  }) end
	--: is_function(command.at_operation, { String }, { OfJjGitColocation })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfJjGitColocation })
	function command.color(value) return made({ "--color", value }, {  }) end
	--: is_function(command.color, { OneOf("always", "never", "debug", "auto") }, { OfJjGitColocation })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfJjGitColocation })
	function command.no_pager() return made({ "--no-pager" }, {}) end
	--: is_function(command.no_pager, {  }, { OfJjGitColocation })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfJjGitColocation })
	function command.config_file(value) return made({ "--config-file", value.path }, { value }) end
	--: is_function(command.config_file, { Place }, { OfJjGitColocation })
	M.git_colocation = command
end

--: OfJjGitColocationDisable = { is = "jj git colocation disable", words = List(String), places = List(Place) }
--: extends(OfJjGitColocationDisable, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "jj git colocation disable", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfJjGitColocationDisable })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("jj", { "git", "colocation", "disable" }, list)
	 end
	--: is_function(command.call, { List(OfJjGitColocationDisable) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfJjGitColocationDisable })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfJjGitColocationDisable })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfJjGitColocationDisable })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfJjGitColocationDisable })
	function command.repository(value) return made({ "--repository", words.text(value) }, {  }) end
	--: is_function(command.repository, { String }, { OfJjGitColocationDisable })
	function command.ignore_working_copy() return made({ "--ignore-working-copy" }, {}) end
	--: is_function(command.ignore_working_copy, {  }, { OfJjGitColocationDisable })
	function command.no_integrate_operation() return made({ "--no-integrate-operation" }, {}) end
	--: is_function(command.no_integrate_operation, {  }, { OfJjGitColocationDisable })
	function command.ignore_immutable() return made({ "--ignore-immutable" }, {}) end
	--: is_function(command.ignore_immutable, {  }, { OfJjGitColocationDisable })
	function command.at_operation(value) return made({ "--at-operation", words.text(value) }, {  }) end
	--: is_function(command.at_operation, { String }, { OfJjGitColocationDisable })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfJjGitColocationDisable })
	function command.color(value) return made({ "--color", value }, {  }) end
	--: is_function(command.color, { OneOf("always", "never", "debug", "auto") }, { OfJjGitColocationDisable })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfJjGitColocationDisable })
	function command.no_pager() return made({ "--no-pager" }, {}) end
	--: is_function(command.no_pager, {  }, { OfJjGitColocationDisable })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfJjGitColocationDisable })
	function command.config_file(value) return made({ "--config-file", value.path }, { value }) end
	--: is_function(command.config_file, { Place }, { OfJjGitColocationDisable })
	M.git_colocation_disable = command
end

--: OfJjGitColocationEnable = { is = "jj git colocation enable", words = List(String), places = List(Place) }
--: extends(OfJjGitColocationEnable, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "jj git colocation enable", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfJjGitColocationEnable })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("jj", { "git", "colocation", "enable" }, list)
	 end
	--: is_function(command.call, { List(OfJjGitColocationEnable) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfJjGitColocationEnable })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfJjGitColocationEnable })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfJjGitColocationEnable })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfJjGitColocationEnable })
	function command.repository(value) return made({ "--repository", words.text(value) }, {  }) end
	--: is_function(command.repository, { String }, { OfJjGitColocationEnable })
	function command.ignore_working_copy() return made({ "--ignore-working-copy" }, {}) end
	--: is_function(command.ignore_working_copy, {  }, { OfJjGitColocationEnable })
	function command.no_integrate_operation() return made({ "--no-integrate-operation" }, {}) end
	--: is_function(command.no_integrate_operation, {  }, { OfJjGitColocationEnable })
	function command.ignore_immutable() return made({ "--ignore-immutable" }, {}) end
	--: is_function(command.ignore_immutable, {  }, { OfJjGitColocationEnable })
	function command.at_operation(value) return made({ "--at-operation", words.text(value) }, {  }) end
	--: is_function(command.at_operation, { String }, { OfJjGitColocationEnable })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfJjGitColocationEnable })
	function command.color(value) return made({ "--color", value }, {  }) end
	--: is_function(command.color, { OneOf("always", "never", "debug", "auto") }, { OfJjGitColocationEnable })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfJjGitColocationEnable })
	function command.no_pager() return made({ "--no-pager" }, {}) end
	--: is_function(command.no_pager, {  }, { OfJjGitColocationEnable })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfJjGitColocationEnable })
	function command.config_file(value) return made({ "--config-file", value.path }, { value }) end
	--: is_function(command.config_file, { Place }, { OfJjGitColocationEnable })
	M.git_colocation_enable = command
end

--: OfJjGitColocationStatus = { is = "jj git colocation status", words = List(String), places = List(Place) }
--: extends(OfJjGitColocationStatus, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "jj git colocation status", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfJjGitColocationStatus })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("jj", { "git", "colocation", "status" }, list)
	 end
	--: is_function(command.call, { List(OfJjGitColocationStatus) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfJjGitColocationStatus })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfJjGitColocationStatus })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfJjGitColocationStatus })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfJjGitColocationStatus })
	function command.repository(value) return made({ "--repository", words.text(value) }, {  }) end
	--: is_function(command.repository, { String }, { OfJjGitColocationStatus })
	function command.ignore_working_copy() return made({ "--ignore-working-copy" }, {}) end
	--: is_function(command.ignore_working_copy, {  }, { OfJjGitColocationStatus })
	function command.no_integrate_operation() return made({ "--no-integrate-operation" }, {}) end
	--: is_function(command.no_integrate_operation, {  }, { OfJjGitColocationStatus })
	function command.ignore_immutable() return made({ "--ignore-immutable" }, {}) end
	--: is_function(command.ignore_immutable, {  }, { OfJjGitColocationStatus })
	function command.at_operation(value) return made({ "--at-operation", words.text(value) }, {  }) end
	--: is_function(command.at_operation, { String }, { OfJjGitColocationStatus })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfJjGitColocationStatus })
	function command.color(value) return made({ "--color", value }, {  }) end
	--: is_function(command.color, { OneOf("always", "never", "debug", "auto") }, { OfJjGitColocationStatus })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfJjGitColocationStatus })
	function command.no_pager() return made({ "--no-pager" }, {}) end
	--: is_function(command.no_pager, {  }, { OfJjGitColocationStatus })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfJjGitColocationStatus })
	function command.config_file(value) return made({ "--config-file", value.path }, { value }) end
	--: is_function(command.config_file, { Place }, { OfJjGitColocationStatus })
	M.git_colocation_status = command
end

--: OfJjGitExport = { is = "jj git export", words = List(String), places = List(Place) }
--: extends(OfJjGitExport, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "jj git export", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfJjGitExport })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("jj", { "git", "export" }, list)
	 end
	--: is_function(command.call, { List(OfJjGitExport) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfJjGitExport })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfJjGitExport })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfJjGitExport })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfJjGitExport })
	function command.repository(value) return made({ "--repository", words.text(value) }, {  }) end
	--: is_function(command.repository, { String }, { OfJjGitExport })
	function command.ignore_working_copy() return made({ "--ignore-working-copy" }, {}) end
	--: is_function(command.ignore_working_copy, {  }, { OfJjGitExport })
	function command.no_integrate_operation() return made({ "--no-integrate-operation" }, {}) end
	--: is_function(command.no_integrate_operation, {  }, { OfJjGitExport })
	function command.ignore_immutable() return made({ "--ignore-immutable" }, {}) end
	--: is_function(command.ignore_immutable, {  }, { OfJjGitExport })
	function command.at_operation(value) return made({ "--at-operation", words.text(value) }, {  }) end
	--: is_function(command.at_operation, { String }, { OfJjGitExport })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfJjGitExport })
	function command.color(value) return made({ "--color", value }, {  }) end
	--: is_function(command.color, { OneOf("always", "never", "debug", "auto") }, { OfJjGitExport })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfJjGitExport })
	function command.no_pager() return made({ "--no-pager" }, {}) end
	--: is_function(command.no_pager, {  }, { OfJjGitExport })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfJjGitExport })
	function command.config_file(value) return made({ "--config-file", value.path }, { value }) end
	--: is_function(command.config_file, { Place }, { OfJjGitExport })
	M.git_export = command
end

--: OfJjGitFetch = { is = "jj git fetch", words = List(String), places = List(Place) }
--: extends(OfJjGitFetch, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "jj git fetch", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfJjGitFetch })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("jj", { "git", "fetch" }, list)
	 end
	--: is_function(command.call, { List(OfJjGitFetch) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfJjGitFetch })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfJjGitFetch })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfJjGitFetch })
	function command.branch(value) return made({ "--branch", words.text(value) }, {  }) end
	--: is_function(command.branch, { String }, { OfJjGitFetch })
	function command.tag(value) return made({ "--tag", words.text(value) }, {  }) end
	--: is_function(command.tag, { String }, { OfJjGitFetch })
	function command.tracked() return made({ "--tracked" }, {}) end
	--: is_function(command.tracked, {  }, { OfJjGitFetch })
	function command.remote(value) return made({ "--remote", words.text(value) }, {  }) end
	--: is_function(command.remote, { String }, { OfJjGitFetch })
	function command.all_remotes() return made({ "--all-remotes" }, {}) end
	--: is_function(command.all_remotes, {  }, { OfJjGitFetch })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfJjGitFetch })
	function command.repository(value) return made({ "--repository", words.text(value) }, {  }) end
	--: is_function(command.repository, { String }, { OfJjGitFetch })
	function command.ignore_working_copy() return made({ "--ignore-working-copy" }, {}) end
	--: is_function(command.ignore_working_copy, {  }, { OfJjGitFetch })
	function command.no_integrate_operation() return made({ "--no-integrate-operation" }, {}) end
	--: is_function(command.no_integrate_operation, {  }, { OfJjGitFetch })
	function command.ignore_immutable() return made({ "--ignore-immutable" }, {}) end
	--: is_function(command.ignore_immutable, {  }, { OfJjGitFetch })
	function command.at_operation(value) return made({ "--at-operation", words.text(value) }, {  }) end
	--: is_function(command.at_operation, { String }, { OfJjGitFetch })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfJjGitFetch })
	function command.color(value) return made({ "--color", value }, {  }) end
	--: is_function(command.color, { OneOf("always", "never", "debug", "auto") }, { OfJjGitFetch })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfJjGitFetch })
	function command.no_pager() return made({ "--no-pager" }, {}) end
	--: is_function(command.no_pager, {  }, { OfJjGitFetch })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfJjGitFetch })
	function command.config_file(value) return made({ "--config-file", value.path }, { value }) end
	--: is_function(command.config_file, { Place }, { OfJjGitFetch })
	M.git_fetch = command
end

--: OfJjGitImport = { is = "jj git import", words = List(String), places = List(Place) }
--: extends(OfJjGitImport, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "jj git import", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfJjGitImport })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("jj", { "git", "import" }, list)
	 end
	--: is_function(command.call, { List(OfJjGitImport) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfJjGitImport })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfJjGitImport })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfJjGitImport })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfJjGitImport })
	function command.repository(value) return made({ "--repository", words.text(value) }, {  }) end
	--: is_function(command.repository, { String }, { OfJjGitImport })
	function command.ignore_working_copy() return made({ "--ignore-working-copy" }, {}) end
	--: is_function(command.ignore_working_copy, {  }, { OfJjGitImport })
	function command.no_integrate_operation() return made({ "--no-integrate-operation" }, {}) end
	--: is_function(command.no_integrate_operation, {  }, { OfJjGitImport })
	function command.ignore_immutable() return made({ "--ignore-immutable" }, {}) end
	--: is_function(command.ignore_immutable, {  }, { OfJjGitImport })
	function command.at_operation(value) return made({ "--at-operation", words.text(value) }, {  }) end
	--: is_function(command.at_operation, { String }, { OfJjGitImport })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfJjGitImport })
	function command.color(value) return made({ "--color", value }, {  }) end
	--: is_function(command.color, { OneOf("always", "never", "debug", "auto") }, { OfJjGitImport })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfJjGitImport })
	function command.no_pager() return made({ "--no-pager" }, {}) end
	--: is_function(command.no_pager, {  }, { OfJjGitImport })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfJjGitImport })
	function command.config_file(value) return made({ "--config-file", value.path }, { value }) end
	--: is_function(command.config_file, { Place }, { OfJjGitImport })
	M.git_import = command
end

--: OfJjGitInit = { is = "jj git init", words = List(String), places = List(Place) }
--: extends(OfJjGitInit, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "jj git init", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfJjGitInit })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("jj", { "git", "init" }, list)
	 end
	--: is_function(command.call, { List(OfJjGitInit) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfJjGitInit })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfJjGitInit })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfJjGitInit })
	function command.colocate() return made({ "--colocate" }, {}) end
	--: is_function(command.colocate, {  }, { OfJjGitInit })
	function command.no_colocate() return made({ "--no-colocate" }, {}) end
	--: is_function(command.no_colocate, {  }, { OfJjGitInit })
	function command.object_hash(value) return made({ "--object-hash", value }, {  }) end
	--: is_function(command.object_hash, { OneOf("sha1", "sha256") }, { OfJjGitInit })
	function command.git_repo(value) return made({ "--git-repo", words.text(value) }, {  }) end
	--: is_function(command.git_repo, { String }, { OfJjGitInit })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfJjGitInit })
	function command.repository(value) return made({ "--repository", words.text(value) }, {  }) end
	--: is_function(command.repository, { String }, { OfJjGitInit })
	function command.ignore_working_copy() return made({ "--ignore-working-copy" }, {}) end
	--: is_function(command.ignore_working_copy, {  }, { OfJjGitInit })
	function command.no_integrate_operation() return made({ "--no-integrate-operation" }, {}) end
	--: is_function(command.no_integrate_operation, {  }, { OfJjGitInit })
	function command.ignore_immutable() return made({ "--ignore-immutable" }, {}) end
	--: is_function(command.ignore_immutable, {  }, { OfJjGitInit })
	function command.at_operation(value) return made({ "--at-operation", words.text(value) }, {  }) end
	--: is_function(command.at_operation, { String }, { OfJjGitInit })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfJjGitInit })
	function command.color(value) return made({ "--color", value }, {  }) end
	--: is_function(command.color, { OneOf("always", "never", "debug", "auto") }, { OfJjGitInit })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfJjGitInit })
	function command.no_pager() return made({ "--no-pager" }, {}) end
	--: is_function(command.no_pager, {  }, { OfJjGitInit })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfJjGitInit })
	function command.config_file(value) return made({ "--config-file", value.path }, { value }) end
	--: is_function(command.config_file, { Place }, { OfJjGitInit })
	M.git_init = command
end

--: OfJjGitPush = { is = "jj git push", words = List(String), places = List(Place) }
--: extends(OfJjGitPush, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "jj git push", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfJjGitPush })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("jj", { "git", "push" }, list)
	 end
	--: is_function(command.call, { List(OfJjGitPush) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfJjGitPush })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfJjGitPush })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfJjGitPush })
	function command.remote(value) return made({ "--remote", words.text(value) }, {  }) end
	--: is_function(command.remote, { String }, { OfJjGitPush })
	function command.bookmark(value) return made({ "--bookmark", words.text(value) }, {  }) end
	--: is_function(command.bookmark, { String }, { OfJjGitPush })
	function command.tag(value) return made({ "--tag", words.text(value) }, {  }) end
	--: is_function(command.tag, { String }, { OfJjGitPush })
	function command.all() return made({ "--all" }, {}) end
	--: is_function(command.all, {  }, { OfJjGitPush })
	function command.tracked() return made({ "--tracked" }, {}) end
	--: is_function(command.tracked, {  }, { OfJjGitPush })
	function command.deleted() return made({ "--deleted" }, {}) end
	--: is_function(command.deleted, {  }, { OfJjGitPush })
	function command.allow_empty_description() return made({ "--allow-empty-description" }, {}) end
	--: is_function(command.allow_empty_description, {  }, { OfJjGitPush })
	function command.allow_private() return made({ "--allow-private" }, {}) end
	--: is_function(command.allow_private, {  }, { OfJjGitPush })
	function command.allow_conflicts() return made({ "--allow-conflicts" }, {}) end
	--: is_function(command.allow_conflicts, {  }, { OfJjGitPush })
	function command.revision(value) return made({ "--revision", words.text(value) }, {  }) end
	--: is_function(command.revision, { String }, { OfJjGitPush })
	function command.change(value) return made({ "--change", words.text(value) }, {  }) end
	--: is_function(command.change, { String }, { OfJjGitPush })
	function command.named(value) return made({ "--named", words.text(value) }, {  }) end
	--: is_function(command.named, { String }, { OfJjGitPush })
	function command.dry_run() return made({ "--dry-run" }, {}) end
	--: is_function(command.dry_run, {  }, { OfJjGitPush })
	function command.option(value) return made({ "--option", words.text(value) }, {  }) end
	--: is_function(command.option, { String }, { OfJjGitPush })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfJjGitPush })
	function command.repository(value) return made({ "--repository", words.text(value) }, {  }) end
	--: is_function(command.repository, { String }, { OfJjGitPush })
	function command.ignore_working_copy() return made({ "--ignore-working-copy" }, {}) end
	--: is_function(command.ignore_working_copy, {  }, { OfJjGitPush })
	function command.no_integrate_operation() return made({ "--no-integrate-operation" }, {}) end
	--: is_function(command.no_integrate_operation, {  }, { OfJjGitPush })
	function command.ignore_immutable() return made({ "--ignore-immutable" }, {}) end
	--: is_function(command.ignore_immutable, {  }, { OfJjGitPush })
	function command.at_operation(value) return made({ "--at-operation", words.text(value) }, {  }) end
	--: is_function(command.at_operation, { String }, { OfJjGitPush })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfJjGitPush })
	function command.color(value) return made({ "--color", value }, {  }) end
	--: is_function(command.color, { OneOf("always", "never", "debug", "auto") }, { OfJjGitPush })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfJjGitPush })
	function command.no_pager() return made({ "--no-pager" }, {}) end
	--: is_function(command.no_pager, {  }, { OfJjGitPush })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfJjGitPush })
	function command.config_file(value) return made({ "--config-file", value.path }, { value }) end
	--: is_function(command.config_file, { Place }, { OfJjGitPush })
	M.git_push = command
end

--: OfJjGitRemote = { is = "jj git remote", words = List(String), places = List(Place) }
--: extends(OfJjGitRemote, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "jj git remote", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfJjGitRemote })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("jj", { "git", "remote" }, list)
	 end
	--: is_function(command.call, { List(OfJjGitRemote) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfJjGitRemote })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfJjGitRemote })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfJjGitRemote })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfJjGitRemote })
	function command.repository(value) return made({ "--repository", words.text(value) }, {  }) end
	--: is_function(command.repository, { String }, { OfJjGitRemote })
	function command.ignore_working_copy() return made({ "--ignore-working-copy" }, {}) end
	--: is_function(command.ignore_working_copy, {  }, { OfJjGitRemote })
	function command.no_integrate_operation() return made({ "--no-integrate-operation" }, {}) end
	--: is_function(command.no_integrate_operation, {  }, { OfJjGitRemote })
	function command.ignore_immutable() return made({ "--ignore-immutable" }, {}) end
	--: is_function(command.ignore_immutable, {  }, { OfJjGitRemote })
	function command.at_operation(value) return made({ "--at-operation", words.text(value) }, {  }) end
	--: is_function(command.at_operation, { String }, { OfJjGitRemote })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfJjGitRemote })
	function command.color(value) return made({ "--color", value }, {  }) end
	--: is_function(command.color, { OneOf("always", "never", "debug", "auto") }, { OfJjGitRemote })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfJjGitRemote })
	function command.no_pager() return made({ "--no-pager" }, {}) end
	--: is_function(command.no_pager, {  }, { OfJjGitRemote })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfJjGitRemote })
	function command.config_file(value) return made({ "--config-file", value.path }, { value }) end
	--: is_function(command.config_file, { Place }, { OfJjGitRemote })
	M.git_remote = command
end

--: OfJjGitRemoteAdd = { is = "jj git remote add", words = List(String), places = List(Place) }
--: extends(OfJjGitRemoteAdd, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "jj git remote add", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfJjGitRemoteAdd })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("jj", { "git", "remote", "add" }, list)
	 end
	--: is_function(command.call, { List(OfJjGitRemoteAdd) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfJjGitRemoteAdd })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfJjGitRemoteAdd })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfJjGitRemoteAdd })
	function command.push_url(value) return made({ "--push-url", words.text(value) }, {  }) end
	--: is_function(command.push_url, { String }, { OfJjGitRemoteAdd })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfJjGitRemoteAdd })
	function command.repository(value) return made({ "--repository", words.text(value) }, {  }) end
	--: is_function(command.repository, { String }, { OfJjGitRemoteAdd })
	function command.ignore_working_copy() return made({ "--ignore-working-copy" }, {}) end
	--: is_function(command.ignore_working_copy, {  }, { OfJjGitRemoteAdd })
	function command.no_integrate_operation() return made({ "--no-integrate-operation" }, {}) end
	--: is_function(command.no_integrate_operation, {  }, { OfJjGitRemoteAdd })
	function command.ignore_immutable() return made({ "--ignore-immutable" }, {}) end
	--: is_function(command.ignore_immutable, {  }, { OfJjGitRemoteAdd })
	function command.at_operation(value) return made({ "--at-operation", words.text(value) }, {  }) end
	--: is_function(command.at_operation, { String }, { OfJjGitRemoteAdd })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfJjGitRemoteAdd })
	function command.color(value) return made({ "--color", value }, {  }) end
	--: is_function(command.color, { OneOf("always", "never", "debug", "auto") }, { OfJjGitRemoteAdd })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfJjGitRemoteAdd })
	function command.no_pager() return made({ "--no-pager" }, {}) end
	--: is_function(command.no_pager, {  }, { OfJjGitRemoteAdd })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfJjGitRemoteAdd })
	function command.config_file(value) return made({ "--config-file", value.path }, { value }) end
	--: is_function(command.config_file, { Place }, { OfJjGitRemoteAdd })
	M.git_remote_add = command
end

--: OfJjGitRemoteList = { is = "jj git remote list", words = List(String), places = List(Place) }
--: extends(OfJjGitRemoteList, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "jj git remote list", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfJjGitRemoteList })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("jj", { "git", "remote", "list" }, list)
	 end
	--: is_function(command.call, { List(OfJjGitRemoteList) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfJjGitRemoteList })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfJjGitRemoteList })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfJjGitRemoteList })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfJjGitRemoteList })
	function command.repository(value) return made({ "--repository", words.text(value) }, {  }) end
	--: is_function(command.repository, { String }, { OfJjGitRemoteList })
	function command.ignore_working_copy() return made({ "--ignore-working-copy" }, {}) end
	--: is_function(command.ignore_working_copy, {  }, { OfJjGitRemoteList })
	function command.no_integrate_operation() return made({ "--no-integrate-operation" }, {}) end
	--: is_function(command.no_integrate_operation, {  }, { OfJjGitRemoteList })
	function command.ignore_immutable() return made({ "--ignore-immutable" }, {}) end
	--: is_function(command.ignore_immutable, {  }, { OfJjGitRemoteList })
	function command.at_operation(value) return made({ "--at-operation", words.text(value) }, {  }) end
	--: is_function(command.at_operation, { String }, { OfJjGitRemoteList })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfJjGitRemoteList })
	function command.color(value) return made({ "--color", value }, {  }) end
	--: is_function(command.color, { OneOf("always", "never", "debug", "auto") }, { OfJjGitRemoteList })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfJjGitRemoteList })
	function command.no_pager() return made({ "--no-pager" }, {}) end
	--: is_function(command.no_pager, {  }, { OfJjGitRemoteList })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfJjGitRemoteList })
	function command.config_file(value) return made({ "--config-file", value.path }, { value }) end
	--: is_function(command.config_file, { Place }, { OfJjGitRemoteList })
	M.git_remote_list = command
end

--: OfJjGitRemoteRemove = { is = "jj git remote remove", words = List(String), places = List(Place) }
--: extends(OfJjGitRemoteRemove, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "jj git remote remove", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfJjGitRemoteRemove })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("jj", { "git", "remote", "remove" }, list)
	 end
	--: is_function(command.call, { List(OfJjGitRemoteRemove) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfJjGitRemoteRemove })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfJjGitRemoteRemove })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfJjGitRemoteRemove })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfJjGitRemoteRemove })
	function command.repository(value) return made({ "--repository", words.text(value) }, {  }) end
	--: is_function(command.repository, { String }, { OfJjGitRemoteRemove })
	function command.ignore_working_copy() return made({ "--ignore-working-copy" }, {}) end
	--: is_function(command.ignore_working_copy, {  }, { OfJjGitRemoteRemove })
	function command.no_integrate_operation() return made({ "--no-integrate-operation" }, {}) end
	--: is_function(command.no_integrate_operation, {  }, { OfJjGitRemoteRemove })
	function command.ignore_immutable() return made({ "--ignore-immutable" }, {}) end
	--: is_function(command.ignore_immutable, {  }, { OfJjGitRemoteRemove })
	function command.at_operation(value) return made({ "--at-operation", words.text(value) }, {  }) end
	--: is_function(command.at_operation, { String }, { OfJjGitRemoteRemove })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfJjGitRemoteRemove })
	function command.color(value) return made({ "--color", value }, {  }) end
	--: is_function(command.color, { OneOf("always", "never", "debug", "auto") }, { OfJjGitRemoteRemove })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfJjGitRemoteRemove })
	function command.no_pager() return made({ "--no-pager" }, {}) end
	--: is_function(command.no_pager, {  }, { OfJjGitRemoteRemove })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfJjGitRemoteRemove })
	function command.config_file(value) return made({ "--config-file", value.path }, { value }) end
	--: is_function(command.config_file, { Place }, { OfJjGitRemoteRemove })
	M.git_remote_remove = command
end

--: OfJjGitRemoteRename = { is = "jj git remote rename", words = List(String), places = List(Place) }
--: extends(OfJjGitRemoteRename, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "jj git remote rename", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfJjGitRemoteRename })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("jj", { "git", "remote", "rename" }, list)
	 end
	--: is_function(command.call, { List(OfJjGitRemoteRename) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfJjGitRemoteRename })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfJjGitRemoteRename })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfJjGitRemoteRename })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfJjGitRemoteRename })
	function command.repository(value) return made({ "--repository", words.text(value) }, {  }) end
	--: is_function(command.repository, { String }, { OfJjGitRemoteRename })
	function command.ignore_working_copy() return made({ "--ignore-working-copy" }, {}) end
	--: is_function(command.ignore_working_copy, {  }, { OfJjGitRemoteRename })
	function command.no_integrate_operation() return made({ "--no-integrate-operation" }, {}) end
	--: is_function(command.no_integrate_operation, {  }, { OfJjGitRemoteRename })
	function command.ignore_immutable() return made({ "--ignore-immutable" }, {}) end
	--: is_function(command.ignore_immutable, {  }, { OfJjGitRemoteRename })
	function command.at_operation(value) return made({ "--at-operation", words.text(value) }, {  }) end
	--: is_function(command.at_operation, { String }, { OfJjGitRemoteRename })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfJjGitRemoteRename })
	function command.color(value) return made({ "--color", value }, {  }) end
	--: is_function(command.color, { OneOf("always", "never", "debug", "auto") }, { OfJjGitRemoteRename })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfJjGitRemoteRename })
	function command.no_pager() return made({ "--no-pager" }, {}) end
	--: is_function(command.no_pager, {  }, { OfJjGitRemoteRename })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfJjGitRemoteRename })
	function command.config_file(value) return made({ "--config-file", value.path }, { value }) end
	--: is_function(command.config_file, { Place }, { OfJjGitRemoteRename })
	M.git_remote_rename = command
end

--: OfJjGitRemoteSetUrl = { is = "jj git remote set-url", words = List(String), places = List(Place) }
--: extends(OfJjGitRemoteSetUrl, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "jj git remote set-url", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfJjGitRemoteSetUrl })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("jj", { "git", "remote", "set-url" }, list)
	 end
	--: is_function(command.call, { List(OfJjGitRemoteSetUrl) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfJjGitRemoteSetUrl })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfJjGitRemoteSetUrl })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfJjGitRemoteSetUrl })
	function command.push(value) return made({ "--push", words.text(value) }, {  }) end
	--: is_function(command.push, { String }, { OfJjGitRemoteSetUrl })
	function command.fetch(value) return made({ "--fetch", words.text(value) }, {  }) end
	--: is_function(command.fetch, { String }, { OfJjGitRemoteSetUrl })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfJjGitRemoteSetUrl })
	function command.repository(value) return made({ "--repository", words.text(value) }, {  }) end
	--: is_function(command.repository, { String }, { OfJjGitRemoteSetUrl })
	function command.ignore_working_copy() return made({ "--ignore-working-copy" }, {}) end
	--: is_function(command.ignore_working_copy, {  }, { OfJjGitRemoteSetUrl })
	function command.no_integrate_operation() return made({ "--no-integrate-operation" }, {}) end
	--: is_function(command.no_integrate_operation, {  }, { OfJjGitRemoteSetUrl })
	function command.ignore_immutable() return made({ "--ignore-immutable" }, {}) end
	--: is_function(command.ignore_immutable, {  }, { OfJjGitRemoteSetUrl })
	function command.at_operation(value) return made({ "--at-operation", words.text(value) }, {  }) end
	--: is_function(command.at_operation, { String }, { OfJjGitRemoteSetUrl })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfJjGitRemoteSetUrl })
	function command.color(value) return made({ "--color", value }, {  }) end
	--: is_function(command.color, { OneOf("always", "never", "debug", "auto") }, { OfJjGitRemoteSetUrl })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfJjGitRemoteSetUrl })
	function command.no_pager() return made({ "--no-pager" }, {}) end
	--: is_function(command.no_pager, {  }, { OfJjGitRemoteSetUrl })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfJjGitRemoteSetUrl })
	function command.config_file(value) return made({ "--config-file", value.path }, { value }) end
	--: is_function(command.config_file, { Place }, { OfJjGitRemoteSetUrl })
	M.git_remote_set_url = command
end

--: OfJjGitRoot = { is = "jj git root", words = List(String), places = List(Place) }
--: extends(OfJjGitRoot, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "jj git root", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfJjGitRoot })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("jj", { "git", "root" }, list)
	 end
	--: is_function(command.call, { List(OfJjGitRoot) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfJjGitRoot })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfJjGitRoot })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfJjGitRoot })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfJjGitRoot })
	function command.repository(value) return made({ "--repository", words.text(value) }, {  }) end
	--: is_function(command.repository, { String }, { OfJjGitRoot })
	function command.ignore_working_copy() return made({ "--ignore-working-copy" }, {}) end
	--: is_function(command.ignore_working_copy, {  }, { OfJjGitRoot })
	function command.no_integrate_operation() return made({ "--no-integrate-operation" }, {}) end
	--: is_function(command.no_integrate_operation, {  }, { OfJjGitRoot })
	function command.ignore_immutable() return made({ "--ignore-immutable" }, {}) end
	--: is_function(command.ignore_immutable, {  }, { OfJjGitRoot })
	function command.at_operation(value) return made({ "--at-operation", words.text(value) }, {  }) end
	--: is_function(command.at_operation, { String }, { OfJjGitRoot })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfJjGitRoot })
	function command.color(value) return made({ "--color", value }, {  }) end
	--: is_function(command.color, { OneOf("always", "never", "debug", "auto") }, { OfJjGitRoot })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfJjGitRoot })
	function command.no_pager() return made({ "--no-pager" }, {}) end
	--: is_function(command.no_pager, {  }, { OfJjGitRoot })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfJjGitRoot })
	function command.config_file(value) return made({ "--config-file", value.path }, { value }) end
	--: is_function(command.config_file, { Place }, { OfJjGitRoot })
	M.git_root = command
end

--: OfJjInterdiff = { is = "jj interdiff", words = List(String), places = List(Place) }
--: extends(OfJjInterdiff, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "jj interdiff", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfJjInterdiff })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("jj", { "interdiff" }, list)
	 end
	--: is_function(command.call, { List(OfJjInterdiff) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfJjInterdiff })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfJjInterdiff })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfJjInterdiff })
	function command.from(value) return made({ "--from", words.text(value) }, {  }) end
	--: is_function(command.from, { String }, { OfJjInterdiff })
	function command.to(value) return made({ "--to", words.text(value) }, {  }) end
	--: is_function(command.to, { String }, { OfJjInterdiff })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfJjInterdiff })
	function command.summary() return made({ "--summary" }, {}) end
	--: is_function(command.summary, {  }, { OfJjInterdiff })
	function command.stat() return made({ "--stat" }, {}) end
	--: is_function(command.stat, {  }, { OfJjInterdiff })
	function command.types() return made({ "--types" }, {}) end
	--: is_function(command.types, {  }, { OfJjInterdiff })
	function command.name_only() return made({ "--name-only" }, {}) end
	--: is_function(command.name_only, {  }, { OfJjInterdiff })
	function command.e(value) return made({ "-e" .. words.text(value) }, {  }) end
	--: is_function(command.e, { String }, { OfJjInterdiff })
	function command.git() return made({ "--git" }, {}) end
	--: is_function(command.git, {  }, { OfJjInterdiff })
	function command.color_words() return made({ "--color-words" }, {}) end
	--: is_function(command.color_words, {  }, { OfJjInterdiff })
	function command.tool(value) return made({ "--tool", words.text(value) }, {  }) end
	--: is_function(command.tool, { String }, { OfJjInterdiff })
	function command.context(value) return made({ "--context", words.text(value) }, {  }) end
	--: is_function(command.context, { String }, { OfJjInterdiff })
	function command.ignore_all_space() return made({ "--ignore-all-space" }, {}) end
	--: is_function(command.ignore_all_space, {  }, { OfJjInterdiff })
	function command.ignore_space_change() return made({ "--ignore-space-change" }, {}) end
	--: is_function(command.ignore_space_change, {  }, { OfJjInterdiff })
	function command.repository(value) return made({ "--repository", words.text(value) }, {  }) end
	--: is_function(command.repository, { String }, { OfJjInterdiff })
	function command.ignore_working_copy() return made({ "--ignore-working-copy" }, {}) end
	--: is_function(command.ignore_working_copy, {  }, { OfJjInterdiff })
	function command.no_integrate_operation() return made({ "--no-integrate-operation" }, {}) end
	--: is_function(command.no_integrate_operation, {  }, { OfJjInterdiff })
	function command.ignore_immutable() return made({ "--ignore-immutable" }, {}) end
	--: is_function(command.ignore_immutable, {  }, { OfJjInterdiff })
	function command.at_operation(value) return made({ "--at-operation", words.text(value) }, {  }) end
	--: is_function(command.at_operation, { String }, { OfJjInterdiff })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfJjInterdiff })
	function command.color(value) return made({ "--color", value }, {  }) end
	--: is_function(command.color, { OneOf("always", "never", "debug", "auto") }, { OfJjInterdiff })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfJjInterdiff })
	function command.no_pager() return made({ "--no-pager" }, {}) end
	--: is_function(command.no_pager, {  }, { OfJjInterdiff })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfJjInterdiff })
	function command.config_file(value) return made({ "--config-file", value.path }, { value }) end
	--: is_function(command.config_file, { Place }, { OfJjInterdiff })
	M.interdiff = command
end

--: OfJjLog = { is = "jj log", words = List(String), places = List(Place) }
--: extends(OfJjLog, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "jj log", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfJjLog })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("jj", { "log" }, list)
	 end
	--: is_function(command.call, { List(OfJjLog) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfJjLog })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfJjLog })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfJjLog })
	function command.revision(value) return made({ "--revision", words.text(value) }, {  }) end
	--: is_function(command.revision, { String }, { OfJjLog })
	function command.limit(value) return made({ "--limit", words.text(value) }, {  }) end
	--: is_function(command.limit, { String }, { OfJjLog })
	function command.reversed() return made({ "--reversed" }, {}) end
	--: is_function(command.reversed, {  }, { OfJjLog })
	function command.no_graph() return made({ "--no-graph" }, {}) end
	--: is_function(command.no_graph, {  }, { OfJjLog })
	function command.template(value) return made({ "--template", words.text(value) }, {  }) end
	--: is_function(command.template, { String }, { OfJjLog })
	function command.patch() return made({ "--patch" }, {}) end
	--: is_function(command.patch, {  }, { OfJjLog })
	function command.count() return made({ "--count" }, {}) end
	--: is_function(command.count, {  }, { OfJjLog })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfJjLog })
	function command.summary() return made({ "--summary" }, {}) end
	--: is_function(command.summary, {  }, { OfJjLog })
	function command.stat() return made({ "--stat" }, {}) end
	--: is_function(command.stat, {  }, { OfJjLog })
	function command.types() return made({ "--types" }, {}) end
	--: is_function(command.types, {  }, { OfJjLog })
	function command.name_only() return made({ "--name-only" }, {}) end
	--: is_function(command.name_only, {  }, { OfJjLog })
	function command.e(value) return made({ "-e" .. words.text(value) }, {  }) end
	--: is_function(command.e, { String }, { OfJjLog })
	function command.git() return made({ "--git" }, {}) end
	--: is_function(command.git, {  }, { OfJjLog })
	function command.color_words() return made({ "--color-words" }, {}) end
	--: is_function(command.color_words, {  }, { OfJjLog })
	function command.tool(value) return made({ "--tool", words.text(value) }, {  }) end
	--: is_function(command.tool, { String }, { OfJjLog })
	function command.context(value) return made({ "--context", words.text(value) }, {  }) end
	--: is_function(command.context, { String }, { OfJjLog })
	function command.ignore_all_space() return made({ "--ignore-all-space" }, {}) end
	--: is_function(command.ignore_all_space, {  }, { OfJjLog })
	function command.ignore_space_change() return made({ "--ignore-space-change" }, {}) end
	--: is_function(command.ignore_space_change, {  }, { OfJjLog })
	function command.repository(value) return made({ "--repository", words.text(value) }, {  }) end
	--: is_function(command.repository, { String }, { OfJjLog })
	function command.ignore_working_copy() return made({ "--ignore-working-copy" }, {}) end
	--: is_function(command.ignore_working_copy, {  }, { OfJjLog })
	function command.no_integrate_operation() return made({ "--no-integrate-operation" }, {}) end
	--: is_function(command.no_integrate_operation, {  }, { OfJjLog })
	function command.ignore_immutable() return made({ "--ignore-immutable" }, {}) end
	--: is_function(command.ignore_immutable, {  }, { OfJjLog })
	function command.at_operation(value) return made({ "--at-operation", words.text(value) }, {  }) end
	--: is_function(command.at_operation, { String }, { OfJjLog })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfJjLog })
	function command.color(value) return made({ "--color", value }, {  }) end
	--: is_function(command.color, { OneOf("always", "never", "debug", "auto") }, { OfJjLog })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfJjLog })
	function command.no_pager() return made({ "--no-pager" }, {}) end
	--: is_function(command.no_pager, {  }, { OfJjLog })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfJjLog })
	function command.config_file(value) return made({ "--config-file", value.path }, { value }) end
	--: is_function(command.config_file, { Place }, { OfJjLog })
	M.log = command
end

--: OfJjMetaedit = { is = "jj metaedit", words = List(String), places = List(Place) }
--: extends(OfJjMetaedit, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "jj metaedit", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfJjMetaedit })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("jj", { "metaedit" }, list)
	 end
	--: is_function(command.call, { List(OfJjMetaedit) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfJjMetaedit })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfJjMetaedit })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfJjMetaedit })
	function command.update_change_id() return made({ "--update-change-id" }, {}) end
	--: is_function(command.update_change_id, {  }, { OfJjMetaedit })
	function command.message(value) return made({ "--message", words.text(value) }, {  }) end
	--: is_function(command.message, { String }, { OfJjMetaedit })
	function command.update_author_timestamp() return made({ "--update-author-timestamp" }, {}) end
	--: is_function(command.update_author_timestamp, {  }, { OfJjMetaedit })
	function command.update_author() return made({ "--update-author" }, {}) end
	--: is_function(command.update_author, {  }, { OfJjMetaedit })
	function command.author(value) return made({ "--author", words.text(value) }, {  }) end
	--: is_function(command.author, { String }, { OfJjMetaedit })
	function command.author_timestamp(value) return made({ "--author-timestamp", words.text(value) }, {  }) end
	--: is_function(command.author_timestamp, { String }, { OfJjMetaedit })
	function command.force_rewrite() return made({ "--force-rewrite" }, {}) end
	--: is_function(command.force_rewrite, {  }, { OfJjMetaedit })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfJjMetaedit })
	function command.repository(value) return made({ "--repository", words.text(value) }, {  }) end
	--: is_function(command.repository, { String }, { OfJjMetaedit })
	function command.ignore_working_copy() return made({ "--ignore-working-copy" }, {}) end
	--: is_function(command.ignore_working_copy, {  }, { OfJjMetaedit })
	function command.no_integrate_operation() return made({ "--no-integrate-operation" }, {}) end
	--: is_function(command.no_integrate_operation, {  }, { OfJjMetaedit })
	function command.ignore_immutable() return made({ "--ignore-immutable" }, {}) end
	--: is_function(command.ignore_immutable, {  }, { OfJjMetaedit })
	function command.at_operation(value) return made({ "--at-operation", words.text(value) }, {  }) end
	--: is_function(command.at_operation, { String }, { OfJjMetaedit })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfJjMetaedit })
	function command.color(value) return made({ "--color", value }, {  }) end
	--: is_function(command.color, { OneOf("always", "never", "debug", "auto") }, { OfJjMetaedit })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfJjMetaedit })
	function command.no_pager() return made({ "--no-pager" }, {}) end
	--: is_function(command.no_pager, {  }, { OfJjMetaedit })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfJjMetaedit })
	function command.config_file(value) return made({ "--config-file", value.path }, { value }) end
	--: is_function(command.config_file, { Place }, { OfJjMetaedit })
	M.metaedit = command
end

--: OfJjNew = { is = "jj new", words = List(String), places = List(Place) }
--: extends(OfJjNew, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "jj new", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfJjNew })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("jj", { "new" }, list)
	 end
	--: is_function(command.call, { List(OfJjNew) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfJjNew })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfJjNew })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfJjNew })
	function command.message(value) return made({ "--message", words.text(value) }, {  }) end
	--: is_function(command.message, { String }, { OfJjNew })
	function command.no_edit() return made({ "--no-edit" }, {}) end
	--: is_function(command.no_edit, {  }, { OfJjNew })
	function command.insert_after(value) return made({ "--insert-after", words.text(value) }, {  }) end
	--: is_function(command.insert_after, { String }, { OfJjNew })
	function command.insert_before(value) return made({ "--insert-before", words.text(value) }, {  }) end
	--: is_function(command.insert_before, { String }, { OfJjNew })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfJjNew })
	function command.repository(value) return made({ "--repository", words.text(value) }, {  }) end
	--: is_function(command.repository, { String }, { OfJjNew })
	function command.ignore_working_copy() return made({ "--ignore-working-copy" }, {}) end
	--: is_function(command.ignore_working_copy, {  }, { OfJjNew })
	function command.no_integrate_operation() return made({ "--no-integrate-operation" }, {}) end
	--: is_function(command.no_integrate_operation, {  }, { OfJjNew })
	function command.ignore_immutable() return made({ "--ignore-immutable" }, {}) end
	--: is_function(command.ignore_immutable, {  }, { OfJjNew })
	function command.at_operation(value) return made({ "--at-operation", words.text(value) }, {  }) end
	--: is_function(command.at_operation, { String }, { OfJjNew })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfJjNew })
	function command.color(value) return made({ "--color", value }, {  }) end
	--: is_function(command.color, { OneOf("always", "never", "debug", "auto") }, { OfJjNew })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfJjNew })
	function command.no_pager() return made({ "--no-pager" }, {}) end
	--: is_function(command.no_pager, {  }, { OfJjNew })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfJjNew })
	function command.config_file(value) return made({ "--config-file", value.path }, { value }) end
	--: is_function(command.config_file, { Place }, { OfJjNew })
	M.new = command
end

--: OfJjNext = { is = "jj next", words = List(String), places = List(Place) }
--: extends(OfJjNext, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "jj next", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfJjNext })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("jj", { "next" }, list)
	 end
	--: is_function(command.call, { List(OfJjNext) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfJjNext })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfJjNext })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfJjNext })
	function command.edit() return made({ "--edit" }, {}) end
	--: is_function(command.edit, {  }, { OfJjNext })
	function command.no_edit() return made({ "--no-edit" }, {}) end
	--: is_function(command.no_edit, {  }, { OfJjNext })
	function command.conflict() return made({ "--conflict" }, {}) end
	--: is_function(command.conflict, {  }, { OfJjNext })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfJjNext })
	function command.repository(value) return made({ "--repository", words.text(value) }, {  }) end
	--: is_function(command.repository, { String }, { OfJjNext })
	function command.ignore_working_copy() return made({ "--ignore-working-copy" }, {}) end
	--: is_function(command.ignore_working_copy, {  }, { OfJjNext })
	function command.no_integrate_operation() return made({ "--no-integrate-operation" }, {}) end
	--: is_function(command.no_integrate_operation, {  }, { OfJjNext })
	function command.ignore_immutable() return made({ "--ignore-immutable" }, {}) end
	--: is_function(command.ignore_immutable, {  }, { OfJjNext })
	function command.at_operation(value) return made({ "--at-operation", words.text(value) }, {  }) end
	--: is_function(command.at_operation, { String }, { OfJjNext })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfJjNext })
	function command.color(value) return made({ "--color", value }, {  }) end
	--: is_function(command.color, { OneOf("always", "never", "debug", "auto") }, { OfJjNext })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfJjNext })
	function command.no_pager() return made({ "--no-pager" }, {}) end
	--: is_function(command.no_pager, {  }, { OfJjNext })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfJjNext })
	function command.config_file(value) return made({ "--config-file", value.path }, { value }) end
	--: is_function(command.config_file, { Place }, { OfJjNext })
	M.next = command
end

--: OfJjOperation = { is = "jj operation", words = List(String), places = List(Place) }
--: extends(OfJjOperation, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "jj operation", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfJjOperation })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("jj", { "operation" }, list)
	 end
	--: is_function(command.call, { List(OfJjOperation) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfJjOperation })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfJjOperation })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfJjOperation })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfJjOperation })
	function command.repository(value) return made({ "--repository", words.text(value) }, {  }) end
	--: is_function(command.repository, { String }, { OfJjOperation })
	function command.ignore_working_copy() return made({ "--ignore-working-copy" }, {}) end
	--: is_function(command.ignore_working_copy, {  }, { OfJjOperation })
	function command.no_integrate_operation() return made({ "--no-integrate-operation" }, {}) end
	--: is_function(command.no_integrate_operation, {  }, { OfJjOperation })
	function command.ignore_immutable() return made({ "--ignore-immutable" }, {}) end
	--: is_function(command.ignore_immutable, {  }, { OfJjOperation })
	function command.at_operation(value) return made({ "--at-operation", words.text(value) }, {  }) end
	--: is_function(command.at_operation, { String }, { OfJjOperation })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfJjOperation })
	function command.color(value) return made({ "--color", value }, {  }) end
	--: is_function(command.color, { OneOf("always", "never", "debug", "auto") }, { OfJjOperation })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfJjOperation })
	function command.no_pager() return made({ "--no-pager" }, {}) end
	--: is_function(command.no_pager, {  }, { OfJjOperation })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfJjOperation })
	function command.config_file(value) return made({ "--config-file", value.path }, { value }) end
	--: is_function(command.config_file, { Place }, { OfJjOperation })
	M.operation = command
end

--: OfJjOperationAbandon = { is = "jj operation abandon", words = List(String), places = List(Place) }
--: extends(OfJjOperationAbandon, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "jj operation abandon", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfJjOperationAbandon })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("jj", { "operation", "abandon" }, list)
	 end
	--: is_function(command.call, { List(OfJjOperationAbandon) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfJjOperationAbandon })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfJjOperationAbandon })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfJjOperationAbandon })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfJjOperationAbandon })
	function command.repository(value) return made({ "--repository", words.text(value) }, {  }) end
	--: is_function(command.repository, { String }, { OfJjOperationAbandon })
	function command.ignore_working_copy() return made({ "--ignore-working-copy" }, {}) end
	--: is_function(command.ignore_working_copy, {  }, { OfJjOperationAbandon })
	function command.no_integrate_operation() return made({ "--no-integrate-operation" }, {}) end
	--: is_function(command.no_integrate_operation, {  }, { OfJjOperationAbandon })
	function command.ignore_immutable() return made({ "--ignore-immutable" }, {}) end
	--: is_function(command.ignore_immutable, {  }, { OfJjOperationAbandon })
	function command.at_operation(value) return made({ "--at-operation", words.text(value) }, {  }) end
	--: is_function(command.at_operation, { String }, { OfJjOperationAbandon })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfJjOperationAbandon })
	function command.color(value) return made({ "--color", value }, {  }) end
	--: is_function(command.color, { OneOf("always", "never", "debug", "auto") }, { OfJjOperationAbandon })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfJjOperationAbandon })
	function command.no_pager() return made({ "--no-pager" }, {}) end
	--: is_function(command.no_pager, {  }, { OfJjOperationAbandon })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfJjOperationAbandon })
	function command.config_file(value) return made({ "--config-file", value.path }, { value }) end
	--: is_function(command.config_file, { Place }, { OfJjOperationAbandon })
	M.operation_abandon = command
end

--: OfJjOperationDiff = { is = "jj operation diff", words = List(String), places = List(Place) }
--: extends(OfJjOperationDiff, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "jj operation diff", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfJjOperationDiff })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("jj", { "operation", "diff" }, list)
	 end
	--: is_function(command.call, { List(OfJjOperationDiff) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfJjOperationDiff })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfJjOperationDiff })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfJjOperationDiff })
	function command.operation(value) return made({ "--operation", words.text(value) }, {  }) end
	--: is_function(command.operation, { String }, { OfJjOperationDiff })
	function command.from(value) return made({ "--from", words.text(value) }, {  }) end
	--: is_function(command.from, { String }, { OfJjOperationDiff })
	function command.to(value) return made({ "--to", words.text(value) }, {  }) end
	--: is_function(command.to, { String }, { OfJjOperationDiff })
	function command.no_graph() return made({ "--no-graph" }, {}) end
	--: is_function(command.no_graph, {  }, { OfJjOperationDiff })
	function command.patch() return made({ "--patch" }, {}) end
	--: is_function(command.patch, {  }, { OfJjOperationDiff })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfJjOperationDiff })
	function command.summary() return made({ "--summary" }, {}) end
	--: is_function(command.summary, {  }, { OfJjOperationDiff })
	function command.stat() return made({ "--stat" }, {}) end
	--: is_function(command.stat, {  }, { OfJjOperationDiff })
	function command.types() return made({ "--types" }, {}) end
	--: is_function(command.types, {  }, { OfJjOperationDiff })
	function command.name_only() return made({ "--name-only" }, {}) end
	--: is_function(command.name_only, {  }, { OfJjOperationDiff })
	function command.e(value) return made({ "-e" .. words.text(value) }, {  }) end
	--: is_function(command.e, { String }, { OfJjOperationDiff })
	function command.git() return made({ "--git" }, {}) end
	--: is_function(command.git, {  }, { OfJjOperationDiff })
	function command.color_words() return made({ "--color-words" }, {}) end
	--: is_function(command.color_words, {  }, { OfJjOperationDiff })
	function command.tool(value) return made({ "--tool", words.text(value) }, {  }) end
	--: is_function(command.tool, { String }, { OfJjOperationDiff })
	function command.context(value) return made({ "--context", words.text(value) }, {  }) end
	--: is_function(command.context, { String }, { OfJjOperationDiff })
	function command.ignore_all_space() return made({ "--ignore-all-space" }, {}) end
	--: is_function(command.ignore_all_space, {  }, { OfJjOperationDiff })
	function command.ignore_space_change() return made({ "--ignore-space-change" }, {}) end
	--: is_function(command.ignore_space_change, {  }, { OfJjOperationDiff })
	function command.show_changes_in(value) return made({ "--show-changes-in", words.text(value) }, {  }) end
	--: is_function(command.show_changes_in, { String }, { OfJjOperationDiff })
	function command.repository(value) return made({ "--repository", words.text(value) }, {  }) end
	--: is_function(command.repository, { String }, { OfJjOperationDiff })
	function command.ignore_working_copy() return made({ "--ignore-working-copy" }, {}) end
	--: is_function(command.ignore_working_copy, {  }, { OfJjOperationDiff })
	function command.no_integrate_operation() return made({ "--no-integrate-operation" }, {}) end
	--: is_function(command.no_integrate_operation, {  }, { OfJjOperationDiff })
	function command.ignore_immutable() return made({ "--ignore-immutable" }, {}) end
	--: is_function(command.ignore_immutable, {  }, { OfJjOperationDiff })
	function command.at_operation(value) return made({ "--at-operation", words.text(value) }, {  }) end
	--: is_function(command.at_operation, { String }, { OfJjOperationDiff })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfJjOperationDiff })
	function command.color(value) return made({ "--color", value }, {  }) end
	--: is_function(command.color, { OneOf("always", "never", "debug", "auto") }, { OfJjOperationDiff })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfJjOperationDiff })
	function command.no_pager() return made({ "--no-pager" }, {}) end
	--: is_function(command.no_pager, {  }, { OfJjOperationDiff })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfJjOperationDiff })
	function command.config_file(value) return made({ "--config-file", value.path }, { value }) end
	--: is_function(command.config_file, { Place }, { OfJjOperationDiff })
	M.operation_diff = command
end

--: OfJjOperationIntegrate = { is = "jj operation integrate", words = List(String), places = List(Place) }
--: extends(OfJjOperationIntegrate, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "jj operation integrate", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfJjOperationIntegrate })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("jj", { "operation", "integrate" }, list)
	 end
	--: is_function(command.call, { List(OfJjOperationIntegrate) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfJjOperationIntegrate })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfJjOperationIntegrate })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfJjOperationIntegrate })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfJjOperationIntegrate })
	function command.repository(value) return made({ "--repository", words.text(value) }, {  }) end
	--: is_function(command.repository, { String }, { OfJjOperationIntegrate })
	function command.ignore_working_copy() return made({ "--ignore-working-copy" }, {}) end
	--: is_function(command.ignore_working_copy, {  }, { OfJjOperationIntegrate })
	function command.no_integrate_operation() return made({ "--no-integrate-operation" }, {}) end
	--: is_function(command.no_integrate_operation, {  }, { OfJjOperationIntegrate })
	function command.ignore_immutable() return made({ "--ignore-immutable" }, {}) end
	--: is_function(command.ignore_immutable, {  }, { OfJjOperationIntegrate })
	function command.at_operation(value) return made({ "--at-operation", words.text(value) }, {  }) end
	--: is_function(command.at_operation, { String }, { OfJjOperationIntegrate })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfJjOperationIntegrate })
	function command.color(value) return made({ "--color", value }, {  }) end
	--: is_function(command.color, { OneOf("always", "never", "debug", "auto") }, { OfJjOperationIntegrate })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfJjOperationIntegrate })
	function command.no_pager() return made({ "--no-pager" }, {}) end
	--: is_function(command.no_pager, {  }, { OfJjOperationIntegrate })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfJjOperationIntegrate })
	function command.config_file(value) return made({ "--config-file", value.path }, { value }) end
	--: is_function(command.config_file, { Place }, { OfJjOperationIntegrate })
	M.operation_integrate = command
end

--: OfJjOperationLog = { is = "jj operation log", words = List(String), places = List(Place) }
--: extends(OfJjOperationLog, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "jj operation log", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfJjOperationLog })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("jj", { "operation", "log" }, list)
	 end
	--: is_function(command.call, { List(OfJjOperationLog) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfJjOperationLog })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfJjOperationLog })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfJjOperationLog })
	function command.limit(value) return made({ "--limit", words.text(value) }, {  }) end
	--: is_function(command.limit, { String }, { OfJjOperationLog })
	function command.reversed() return made({ "--reversed" }, {}) end
	--: is_function(command.reversed, {  }, { OfJjOperationLog })
	function command.no_graph() return made({ "--no-graph" }, {}) end
	--: is_function(command.no_graph, {  }, { OfJjOperationLog })
	function command.template(value) return made({ "--template", words.text(value) }, {  }) end
	--: is_function(command.template, { String }, { OfJjOperationLog })
	function command.op_diff() return made({ "--op-diff" }, {}) end
	--: is_function(command.op_diff, {  }, { OfJjOperationLog })
	function command.patch() return made({ "--patch" }, {}) end
	--: is_function(command.patch, {  }, { OfJjOperationLog })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfJjOperationLog })
	function command.summary() return made({ "--summary" }, {}) end
	--: is_function(command.summary, {  }, { OfJjOperationLog })
	function command.stat() return made({ "--stat" }, {}) end
	--: is_function(command.stat, {  }, { OfJjOperationLog })
	function command.types() return made({ "--types" }, {}) end
	--: is_function(command.types, {  }, { OfJjOperationLog })
	function command.name_only() return made({ "--name-only" }, {}) end
	--: is_function(command.name_only, {  }, { OfJjOperationLog })
	function command.e(value) return made({ "-e" .. words.text(value) }, {  }) end
	--: is_function(command.e, { String }, { OfJjOperationLog })
	function command.git() return made({ "--git" }, {}) end
	--: is_function(command.git, {  }, { OfJjOperationLog })
	function command.color_words() return made({ "--color-words" }, {}) end
	--: is_function(command.color_words, {  }, { OfJjOperationLog })
	function command.tool(value) return made({ "--tool", words.text(value) }, {  }) end
	--: is_function(command.tool, { String }, { OfJjOperationLog })
	function command.context(value) return made({ "--context", words.text(value) }, {  }) end
	--: is_function(command.context, { String }, { OfJjOperationLog })
	function command.ignore_all_space() return made({ "--ignore-all-space" }, {}) end
	--: is_function(command.ignore_all_space, {  }, { OfJjOperationLog })
	function command.ignore_space_change() return made({ "--ignore-space-change" }, {}) end
	--: is_function(command.ignore_space_change, {  }, { OfJjOperationLog })
	function command.show_changes_in(value) return made({ "--show-changes-in", words.text(value) }, {  }) end
	--: is_function(command.show_changes_in, { String }, { OfJjOperationLog })
	function command.repository(value) return made({ "--repository", words.text(value) }, {  }) end
	--: is_function(command.repository, { String }, { OfJjOperationLog })
	function command.ignore_working_copy() return made({ "--ignore-working-copy" }, {}) end
	--: is_function(command.ignore_working_copy, {  }, { OfJjOperationLog })
	function command.no_integrate_operation() return made({ "--no-integrate-operation" }, {}) end
	--: is_function(command.no_integrate_operation, {  }, { OfJjOperationLog })
	function command.ignore_immutable() return made({ "--ignore-immutable" }, {}) end
	--: is_function(command.ignore_immutable, {  }, { OfJjOperationLog })
	function command.at_operation(value) return made({ "--at-operation", words.text(value) }, {  }) end
	--: is_function(command.at_operation, { String }, { OfJjOperationLog })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfJjOperationLog })
	function command.color(value) return made({ "--color", value }, {  }) end
	--: is_function(command.color, { OneOf("always", "never", "debug", "auto") }, { OfJjOperationLog })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfJjOperationLog })
	function command.no_pager() return made({ "--no-pager" }, {}) end
	--: is_function(command.no_pager, {  }, { OfJjOperationLog })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfJjOperationLog })
	function command.config_file(value) return made({ "--config-file", value.path }, { value }) end
	--: is_function(command.config_file, { Place }, { OfJjOperationLog })
	M.operation_log = command
end

--: OfJjOperationRestore = { is = "jj operation restore", words = List(String), places = List(Place) }
--: extends(OfJjOperationRestore, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "jj operation restore", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfJjOperationRestore })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("jj", { "operation", "restore" }, list)
	 end
	--: is_function(command.call, { List(OfJjOperationRestore) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfJjOperationRestore })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfJjOperationRestore })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfJjOperationRestore })
	function command.what(value) return made({ "--what", words.text(value) }, {  }) end
	--: is_function(command.what, { String }, { OfJjOperationRestore })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfJjOperationRestore })
	function command.repository(value) return made({ "--repository", words.text(value) }, {  }) end
	--: is_function(command.repository, { String }, { OfJjOperationRestore })
	function command.ignore_working_copy() return made({ "--ignore-working-copy" }, {}) end
	--: is_function(command.ignore_working_copy, {  }, { OfJjOperationRestore })
	function command.no_integrate_operation() return made({ "--no-integrate-operation" }, {}) end
	--: is_function(command.no_integrate_operation, {  }, { OfJjOperationRestore })
	function command.ignore_immutable() return made({ "--ignore-immutable" }, {}) end
	--: is_function(command.ignore_immutable, {  }, { OfJjOperationRestore })
	function command.at_operation(value) return made({ "--at-operation", words.text(value) }, {  }) end
	--: is_function(command.at_operation, { String }, { OfJjOperationRestore })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfJjOperationRestore })
	function command.color(value) return made({ "--color", value }, {  }) end
	--: is_function(command.color, { OneOf("always", "never", "debug", "auto") }, { OfJjOperationRestore })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfJjOperationRestore })
	function command.no_pager() return made({ "--no-pager" }, {}) end
	--: is_function(command.no_pager, {  }, { OfJjOperationRestore })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfJjOperationRestore })
	function command.config_file(value) return made({ "--config-file", value.path }, { value }) end
	--: is_function(command.config_file, { Place }, { OfJjOperationRestore })
	M.operation_restore = command
end

--: OfJjOperationRevert = { is = "jj operation revert", words = List(String), places = List(Place) }
--: extends(OfJjOperationRevert, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "jj operation revert", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfJjOperationRevert })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("jj", { "operation", "revert" }, list)
	 end
	--: is_function(command.call, { List(OfJjOperationRevert) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfJjOperationRevert })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfJjOperationRevert })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfJjOperationRevert })
	function command.what(value) return made({ "--what", words.text(value) }, {  }) end
	--: is_function(command.what, { String }, { OfJjOperationRevert })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfJjOperationRevert })
	function command.repository(value) return made({ "--repository", words.text(value) }, {  }) end
	--: is_function(command.repository, { String }, { OfJjOperationRevert })
	function command.ignore_working_copy() return made({ "--ignore-working-copy" }, {}) end
	--: is_function(command.ignore_working_copy, {  }, { OfJjOperationRevert })
	function command.no_integrate_operation() return made({ "--no-integrate-operation" }, {}) end
	--: is_function(command.no_integrate_operation, {  }, { OfJjOperationRevert })
	function command.ignore_immutable() return made({ "--ignore-immutable" }, {}) end
	--: is_function(command.ignore_immutable, {  }, { OfJjOperationRevert })
	function command.at_operation(value) return made({ "--at-operation", words.text(value) }, {  }) end
	--: is_function(command.at_operation, { String }, { OfJjOperationRevert })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfJjOperationRevert })
	function command.color(value) return made({ "--color", value }, {  }) end
	--: is_function(command.color, { OneOf("always", "never", "debug", "auto") }, { OfJjOperationRevert })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfJjOperationRevert })
	function command.no_pager() return made({ "--no-pager" }, {}) end
	--: is_function(command.no_pager, {  }, { OfJjOperationRevert })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfJjOperationRevert })
	function command.config_file(value) return made({ "--config-file", value.path }, { value }) end
	--: is_function(command.config_file, { Place }, { OfJjOperationRevert })
	M.operation_revert = command
end

--: OfJjOperationShow = { is = "jj operation show", words = List(String), places = List(Place) }
--: extends(OfJjOperationShow, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "jj operation show", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfJjOperationShow })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("jj", { "operation", "show" }, list)
	 end
	--: is_function(command.call, { List(OfJjOperationShow) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfJjOperationShow })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfJjOperationShow })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfJjOperationShow })
	function command.no_graph() return made({ "--no-graph" }, {}) end
	--: is_function(command.no_graph, {  }, { OfJjOperationShow })
	function command.template(value) return made({ "--template", words.text(value) }, {  }) end
	--: is_function(command.template, { String }, { OfJjOperationShow })
	function command.patch() return made({ "--patch" }, {}) end
	--: is_function(command.patch, {  }, { OfJjOperationShow })
	function command.no_op_diff() return made({ "--no-op-diff" }, {}) end
	--: is_function(command.no_op_diff, {  }, { OfJjOperationShow })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfJjOperationShow })
	function command.summary() return made({ "--summary" }, {}) end
	--: is_function(command.summary, {  }, { OfJjOperationShow })
	function command.stat() return made({ "--stat" }, {}) end
	--: is_function(command.stat, {  }, { OfJjOperationShow })
	function command.types() return made({ "--types" }, {}) end
	--: is_function(command.types, {  }, { OfJjOperationShow })
	function command.name_only() return made({ "--name-only" }, {}) end
	--: is_function(command.name_only, {  }, { OfJjOperationShow })
	function command.e(value) return made({ "-e" .. words.text(value) }, {  }) end
	--: is_function(command.e, { String }, { OfJjOperationShow })
	function command.git() return made({ "--git" }, {}) end
	--: is_function(command.git, {  }, { OfJjOperationShow })
	function command.color_words() return made({ "--color-words" }, {}) end
	--: is_function(command.color_words, {  }, { OfJjOperationShow })
	function command.tool(value) return made({ "--tool", words.text(value) }, {  }) end
	--: is_function(command.tool, { String }, { OfJjOperationShow })
	function command.context(value) return made({ "--context", words.text(value) }, {  }) end
	--: is_function(command.context, { String }, { OfJjOperationShow })
	function command.ignore_all_space() return made({ "--ignore-all-space" }, {}) end
	--: is_function(command.ignore_all_space, {  }, { OfJjOperationShow })
	function command.ignore_space_change() return made({ "--ignore-space-change" }, {}) end
	--: is_function(command.ignore_space_change, {  }, { OfJjOperationShow })
	function command.show_changes_in(value) return made({ "--show-changes-in", words.text(value) }, {  }) end
	--: is_function(command.show_changes_in, { String }, { OfJjOperationShow })
	function command.repository(value) return made({ "--repository", words.text(value) }, {  }) end
	--: is_function(command.repository, { String }, { OfJjOperationShow })
	function command.ignore_working_copy() return made({ "--ignore-working-copy" }, {}) end
	--: is_function(command.ignore_working_copy, {  }, { OfJjOperationShow })
	function command.no_integrate_operation() return made({ "--no-integrate-operation" }, {}) end
	--: is_function(command.no_integrate_operation, {  }, { OfJjOperationShow })
	function command.ignore_immutable() return made({ "--ignore-immutable" }, {}) end
	--: is_function(command.ignore_immutable, {  }, { OfJjOperationShow })
	function command.at_operation(value) return made({ "--at-operation", words.text(value) }, {  }) end
	--: is_function(command.at_operation, { String }, { OfJjOperationShow })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfJjOperationShow })
	function command.color(value) return made({ "--color", value }, {  }) end
	--: is_function(command.color, { OneOf("always", "never", "debug", "auto") }, { OfJjOperationShow })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfJjOperationShow })
	function command.no_pager() return made({ "--no-pager" }, {}) end
	--: is_function(command.no_pager, {  }, { OfJjOperationShow })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfJjOperationShow })
	function command.config_file(value) return made({ "--config-file", value.path }, { value }) end
	--: is_function(command.config_file, { Place }, { OfJjOperationShow })
	M.operation_show = command
end

--: OfJjParallelize = { is = "jj parallelize", words = List(String), places = List(Place) }
--: extends(OfJjParallelize, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "jj parallelize", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfJjParallelize })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("jj", { "parallelize" }, list)
	 end
	--: is_function(command.call, { List(OfJjParallelize) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfJjParallelize })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfJjParallelize })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfJjParallelize })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfJjParallelize })
	function command.repository(value) return made({ "--repository", words.text(value) }, {  }) end
	--: is_function(command.repository, { String }, { OfJjParallelize })
	function command.ignore_working_copy() return made({ "--ignore-working-copy" }, {}) end
	--: is_function(command.ignore_working_copy, {  }, { OfJjParallelize })
	function command.no_integrate_operation() return made({ "--no-integrate-operation" }, {}) end
	--: is_function(command.no_integrate_operation, {  }, { OfJjParallelize })
	function command.ignore_immutable() return made({ "--ignore-immutable" }, {}) end
	--: is_function(command.ignore_immutable, {  }, { OfJjParallelize })
	function command.at_operation(value) return made({ "--at-operation", words.text(value) }, {  }) end
	--: is_function(command.at_operation, { String }, { OfJjParallelize })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfJjParallelize })
	function command.color(value) return made({ "--color", value }, {  }) end
	--: is_function(command.color, { OneOf("always", "never", "debug", "auto") }, { OfJjParallelize })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfJjParallelize })
	function command.no_pager() return made({ "--no-pager" }, {}) end
	--: is_function(command.no_pager, {  }, { OfJjParallelize })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfJjParallelize })
	function command.config_file(value) return made({ "--config-file", value.path }, { value }) end
	--: is_function(command.config_file, { Place }, { OfJjParallelize })
	M.parallelize = command
end

--: OfJjPrev = { is = "jj prev", words = List(String), places = List(Place) }
--: extends(OfJjPrev, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "jj prev", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfJjPrev })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("jj", { "prev" }, list)
	 end
	--: is_function(command.call, { List(OfJjPrev) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfJjPrev })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfJjPrev })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfJjPrev })
	function command.edit() return made({ "--edit" }, {}) end
	--: is_function(command.edit, {  }, { OfJjPrev })
	function command.no_edit() return made({ "--no-edit" }, {}) end
	--: is_function(command.no_edit, {  }, { OfJjPrev })
	function command.conflict() return made({ "--conflict" }, {}) end
	--: is_function(command.conflict, {  }, { OfJjPrev })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfJjPrev })
	function command.repository(value) return made({ "--repository", words.text(value) }, {  }) end
	--: is_function(command.repository, { String }, { OfJjPrev })
	function command.ignore_working_copy() return made({ "--ignore-working-copy" }, {}) end
	--: is_function(command.ignore_working_copy, {  }, { OfJjPrev })
	function command.no_integrate_operation() return made({ "--no-integrate-operation" }, {}) end
	--: is_function(command.no_integrate_operation, {  }, { OfJjPrev })
	function command.ignore_immutable() return made({ "--ignore-immutable" }, {}) end
	--: is_function(command.ignore_immutable, {  }, { OfJjPrev })
	function command.at_operation(value) return made({ "--at-operation", words.text(value) }, {  }) end
	--: is_function(command.at_operation, { String }, { OfJjPrev })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfJjPrev })
	function command.color(value) return made({ "--color", value }, {  }) end
	--: is_function(command.color, { OneOf("always", "never", "debug", "auto") }, { OfJjPrev })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfJjPrev })
	function command.no_pager() return made({ "--no-pager" }, {}) end
	--: is_function(command.no_pager, {  }, { OfJjPrev })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfJjPrev })
	function command.config_file(value) return made({ "--config-file", value.path }, { value }) end
	--: is_function(command.config_file, { Place }, { OfJjPrev })
	M.prev = command
end

--: OfJjRebase = { is = "jj rebase", words = List(String), places = List(Place) }
--: extends(OfJjRebase, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "jj rebase", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfJjRebase })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("jj", { "rebase" }, list)
	 end
	--: is_function(command.call, { List(OfJjRebase) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfJjRebase })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfJjRebase })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfJjRebase })
	function command.branch(value) return made({ "--branch", words.text(value) }, {  }) end
	--: is_function(command.branch, { String }, { OfJjRebase })
	function command.source(value) return made({ "--source", words.text(value) }, {  }) end
	--: is_function(command.source, { String }, { OfJjRebase })
	function command.revision(value) return made({ "--revision", words.text(value) }, {  }) end
	--: is_function(command.revision, { String }, { OfJjRebase })
	function command.onto(value) return made({ "--onto", words.text(value) }, {  }) end
	--: is_function(command.onto, { String }, { OfJjRebase })
	function command.insert_after(value) return made({ "--insert-after", words.text(value) }, {  }) end
	--: is_function(command.insert_after, { String }, { OfJjRebase })
	function command.insert_before(value) return made({ "--insert-before", words.text(value) }, {  }) end
	--: is_function(command.insert_before, { String }, { OfJjRebase })
	function command.skip_emptied() return made({ "--skip-emptied" }, {}) end
	--: is_function(command.skip_emptied, {  }, { OfJjRebase })
	function command.keep_divergent() return made({ "--keep-divergent" }, {}) end
	--: is_function(command.keep_divergent, {  }, { OfJjRebase })
	function command.simplify_parents() return made({ "--simplify-parents" }, {}) end
	--: is_function(command.simplify_parents, {  }, { OfJjRebase })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfJjRebase })
	function command.repository(value) return made({ "--repository", words.text(value) }, {  }) end
	--: is_function(command.repository, { String }, { OfJjRebase })
	function command.ignore_working_copy() return made({ "--ignore-working-copy" }, {}) end
	--: is_function(command.ignore_working_copy, {  }, { OfJjRebase })
	function command.no_integrate_operation() return made({ "--no-integrate-operation" }, {}) end
	--: is_function(command.no_integrate_operation, {  }, { OfJjRebase })
	function command.ignore_immutable() return made({ "--ignore-immutable" }, {}) end
	--: is_function(command.ignore_immutable, {  }, { OfJjRebase })
	function command.at_operation(value) return made({ "--at-operation", words.text(value) }, {  }) end
	--: is_function(command.at_operation, { String }, { OfJjRebase })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfJjRebase })
	function command.color(value) return made({ "--color", value }, {  }) end
	--: is_function(command.color, { OneOf("always", "never", "debug", "auto") }, { OfJjRebase })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfJjRebase })
	function command.no_pager() return made({ "--no-pager" }, {}) end
	--: is_function(command.no_pager, {  }, { OfJjRebase })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfJjRebase })
	function command.config_file(value) return made({ "--config-file", value.path }, { value }) end
	--: is_function(command.config_file, { Place }, { OfJjRebase })
	M.rebase = command
end

--: OfJjRedo = { is = "jj redo", words = List(String), places = List(Place) }
--: extends(OfJjRedo, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "jj redo", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfJjRedo })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("jj", { "redo" }, list)
	 end
	--: is_function(command.call, { List(OfJjRedo) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfJjRedo })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfJjRedo })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfJjRedo })
	function command.allow_cross_workspace() return made({ "--allow-cross-workspace" }, {}) end
	--: is_function(command.allow_cross_workspace, {  }, { OfJjRedo })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfJjRedo })
	function command.repository(value) return made({ "--repository", words.text(value) }, {  }) end
	--: is_function(command.repository, { String }, { OfJjRedo })
	function command.ignore_working_copy() return made({ "--ignore-working-copy" }, {}) end
	--: is_function(command.ignore_working_copy, {  }, { OfJjRedo })
	function command.no_integrate_operation() return made({ "--no-integrate-operation" }, {}) end
	--: is_function(command.no_integrate_operation, {  }, { OfJjRedo })
	function command.ignore_immutable() return made({ "--ignore-immutable" }, {}) end
	--: is_function(command.ignore_immutable, {  }, { OfJjRedo })
	function command.at_operation(value) return made({ "--at-operation", words.text(value) }, {  }) end
	--: is_function(command.at_operation, { String }, { OfJjRedo })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfJjRedo })
	function command.color(value) return made({ "--color", value }, {  }) end
	--: is_function(command.color, { OneOf("always", "never", "debug", "auto") }, { OfJjRedo })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfJjRedo })
	function command.no_pager() return made({ "--no-pager" }, {}) end
	--: is_function(command.no_pager, {  }, { OfJjRedo })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfJjRedo })
	function command.config_file(value) return made({ "--config-file", value.path }, { value }) end
	--: is_function(command.config_file, { Place }, { OfJjRedo })
	M.redo = command
end

--: OfJjResolve = { is = "jj resolve", words = List(String), places = List(Place) }
--: extends(OfJjResolve, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "jj resolve", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfJjResolve })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("jj", { "resolve" }, list)
	 end
	--: is_function(command.call, { List(OfJjResolve) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfJjResolve })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfJjResolve })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfJjResolve })
	function command.revision(value) return made({ "--revision", words.text(value) }, {  }) end
	--: is_function(command.revision, { String }, { OfJjResolve })
	function command.list() return made({ "--list" }, {}) end
	--: is_function(command.list, {  }, { OfJjResolve })
	function command.tool(value) return made({ "--tool", words.text(value) }, {  }) end
	--: is_function(command.tool, { String }, { OfJjResolve })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfJjResolve })
	function command.repository(value) return made({ "--repository", words.text(value) }, {  }) end
	--: is_function(command.repository, { String }, { OfJjResolve })
	function command.ignore_working_copy() return made({ "--ignore-working-copy" }, {}) end
	--: is_function(command.ignore_working_copy, {  }, { OfJjResolve })
	function command.no_integrate_operation() return made({ "--no-integrate-operation" }, {}) end
	--: is_function(command.no_integrate_operation, {  }, { OfJjResolve })
	function command.ignore_immutable() return made({ "--ignore-immutable" }, {}) end
	--: is_function(command.ignore_immutable, {  }, { OfJjResolve })
	function command.at_operation(value) return made({ "--at-operation", words.text(value) }, {  }) end
	--: is_function(command.at_operation, { String }, { OfJjResolve })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfJjResolve })
	function command.color(value) return made({ "--color", value }, {  }) end
	--: is_function(command.color, { OneOf("always", "never", "debug", "auto") }, { OfJjResolve })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfJjResolve })
	function command.no_pager() return made({ "--no-pager" }, {}) end
	--: is_function(command.no_pager, {  }, { OfJjResolve })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfJjResolve })
	function command.config_file(value) return made({ "--config-file", value.path }, { value }) end
	--: is_function(command.config_file, { Place }, { OfJjResolve })
	M.resolve = command
end

--: OfJjRestore = { is = "jj restore", words = List(String), places = List(Place) }
--: extends(OfJjRestore, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "jj restore", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfJjRestore })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("jj", { "restore" }, list)
	 end
	--: is_function(command.call, { List(OfJjRestore) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfJjRestore })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfJjRestore })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfJjRestore })
	function command.from(value) return made({ "--from", words.text(value) }, {  }) end
	--: is_function(command.from, { String }, { OfJjRestore })
	function command.into(value) return made({ "--into", words.text(value) }, {  }) end
	--: is_function(command.into, { String }, { OfJjRestore })
	function command.changes_in(value) return made({ "--changes-in", words.text(value) }, {  }) end
	--: is_function(command.changes_in, { String }, { OfJjRestore })
	function command.interactive() return made({ "--interactive" }, {}) end
	--: is_function(command.interactive, {  }, { OfJjRestore })
	function command.tool(value) return made({ "--tool", words.text(value) }, {  }) end
	--: is_function(command.tool, { String }, { OfJjRestore })
	function command.restore_descendants() return made({ "--restore-descendants" }, {}) end
	--: is_function(command.restore_descendants, {  }, { OfJjRestore })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfJjRestore })
	function command.repository(value) return made({ "--repository", words.text(value) }, {  }) end
	--: is_function(command.repository, { String }, { OfJjRestore })
	function command.ignore_working_copy() return made({ "--ignore-working-copy" }, {}) end
	--: is_function(command.ignore_working_copy, {  }, { OfJjRestore })
	function command.no_integrate_operation() return made({ "--no-integrate-operation" }, {}) end
	--: is_function(command.no_integrate_operation, {  }, { OfJjRestore })
	function command.ignore_immutable() return made({ "--ignore-immutable" }, {}) end
	--: is_function(command.ignore_immutable, {  }, { OfJjRestore })
	function command.at_operation(value) return made({ "--at-operation", words.text(value) }, {  }) end
	--: is_function(command.at_operation, { String }, { OfJjRestore })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfJjRestore })
	function command.color(value) return made({ "--color", value }, {  }) end
	--: is_function(command.color, { OneOf("always", "never", "debug", "auto") }, { OfJjRestore })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfJjRestore })
	function command.no_pager() return made({ "--no-pager" }, {}) end
	--: is_function(command.no_pager, {  }, { OfJjRestore })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfJjRestore })
	function command.config_file(value) return made({ "--config-file", value.path }, { value }) end
	--: is_function(command.config_file, { Place }, { OfJjRestore })
	M.restore = command
end

--: OfJjRevert = { is = "jj revert", words = List(String), places = List(Place) }
--: extends(OfJjRevert, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "jj revert", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfJjRevert })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("jj", { "revert" }, list)
	 end
	--: is_function(command.call, { List(OfJjRevert) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfJjRevert })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfJjRevert })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfJjRevert })
	function command.revision() return made({ "--revision" }, {}) end
	--: is_function(command.revision, {  }, { OfJjRevert })
	function command.revision_(value) return made({ "--revision", words.text(value) }, {  }) end
	--: is_function(command.revision_, { String }, { OfJjRevert })
	function command.onto(value) return made({ "--onto", words.text(value) }, {  }) end
	--: is_function(command.onto, { String }, { OfJjRevert })
	function command.insert_after(value) return made({ "--insert-after", words.text(value) }, {  }) end
	--: is_function(command.insert_after, { String }, { OfJjRevert })
	function command.insert_before(value) return made({ "--insert-before", words.text(value) }, {  }) end
	--: is_function(command.insert_before, { String }, { OfJjRevert })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfJjRevert })
	function command.repository(value) return made({ "--repository", words.text(value) }, {  }) end
	--: is_function(command.repository, { String }, { OfJjRevert })
	function command.ignore_working_copy() return made({ "--ignore-working-copy" }, {}) end
	--: is_function(command.ignore_working_copy, {  }, { OfJjRevert })
	function command.no_integrate_operation() return made({ "--no-integrate-operation" }, {}) end
	--: is_function(command.no_integrate_operation, {  }, { OfJjRevert })
	function command.ignore_immutable() return made({ "--ignore-immutable" }, {}) end
	--: is_function(command.ignore_immutable, {  }, { OfJjRevert })
	function command.at_operation(value) return made({ "--at-operation", words.text(value) }, {  }) end
	--: is_function(command.at_operation, { String }, { OfJjRevert })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfJjRevert })
	function command.color(value) return made({ "--color", value }, {  }) end
	--: is_function(command.color, { OneOf("always", "never", "debug", "auto") }, { OfJjRevert })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfJjRevert })
	function command.no_pager() return made({ "--no-pager" }, {}) end
	--: is_function(command.no_pager, {  }, { OfJjRevert })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfJjRevert })
	function command.config_file(value) return made({ "--config-file", value.path }, { value }) end
	--: is_function(command.config_file, { Place }, { OfJjRevert })
	M.revert = command
end

--: OfJjRoot = { is = "jj root", words = List(String), places = List(Place) }
--: extends(OfJjRoot, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "jj root", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfJjRoot })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("jj", { "root" }, list)
	 end
	--: is_function(command.call, { List(OfJjRoot) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfJjRoot })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfJjRoot })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfJjRoot })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfJjRoot })
	function command.repository(value) return made({ "--repository", words.text(value) }, {  }) end
	--: is_function(command.repository, { String }, { OfJjRoot })
	function command.ignore_working_copy() return made({ "--ignore-working-copy" }, {}) end
	--: is_function(command.ignore_working_copy, {  }, { OfJjRoot })
	function command.no_integrate_operation() return made({ "--no-integrate-operation" }, {}) end
	--: is_function(command.no_integrate_operation, {  }, { OfJjRoot })
	function command.ignore_immutable() return made({ "--ignore-immutable" }, {}) end
	--: is_function(command.ignore_immutable, {  }, { OfJjRoot })
	function command.at_operation(value) return made({ "--at-operation", words.text(value) }, {  }) end
	--: is_function(command.at_operation, { String }, { OfJjRoot })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfJjRoot })
	function command.color(value) return made({ "--color", value }, {  }) end
	--: is_function(command.color, { OneOf("always", "never", "debug", "auto") }, { OfJjRoot })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfJjRoot })
	function command.no_pager() return made({ "--no-pager" }, {}) end
	--: is_function(command.no_pager, {  }, { OfJjRoot })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfJjRoot })
	function command.config_file(value) return made({ "--config-file", value.path }, { value }) end
	--: is_function(command.config_file, { Place }, { OfJjRoot })
	M.root = command
end

--: OfJjRun = { is = "jj run", words = List(String), places = List(Place) }
--: extends(OfJjRun, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "jj run", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfJjRun })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("jj", { "run" }, list)
	 end
	--: is_function(command.call, { List(OfJjRun) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfJjRun })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfJjRun })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfJjRun })
	function command.revision(value) return made({ "--revision", words.text(value) }, {  }) end
	--: is_function(command.revision, { String }, { OfJjRun })
	function command.jobs(value) return made({ "--jobs", words.text(value) }, {  }) end
	--: is_function(command.jobs, { String }, { OfJjRun })
	function command.root() return made({ "--root" }, {}) end
	--: is_function(command.root, {  }, { OfJjRun })
	function command.clean() return made({ "--clean" }, {}) end
	--: is_function(command.clean, {  }, { OfJjRun })
	function command.restore_descendants() return made({ "--restore-descendants" }, {}) end
	--: is_function(command.restore_descendants, {  }, { OfJjRun })
	function command.passthrough() return made({ "--passthrough" }, {}) end
	--: is_function(command.passthrough, {  }, { OfJjRun })
	function command.ignore_changes() return made({ "--ignore-changes" }, {}) end
	--: is_function(command.ignore_changes, {  }, { OfJjRun })
	function command.ignore_errors() return made({ "--ignore-errors" }, {}) end
	--: is_function(command.ignore_errors, {  }, { OfJjRun })
	function command.sparse_patterns(value) return made({ "--sparse-patterns", words.text(value) }, {  }) end
	--: is_function(command.sparse_patterns, { String }, { OfJjRun })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfJjRun })
	function command.repository(value) return made({ "--repository", words.text(value) }, {  }) end
	--: is_function(command.repository, { String }, { OfJjRun })
	function command.ignore_working_copy() return made({ "--ignore-working-copy" }, {}) end
	--: is_function(command.ignore_working_copy, {  }, { OfJjRun })
	function command.no_integrate_operation() return made({ "--no-integrate-operation" }, {}) end
	--: is_function(command.no_integrate_operation, {  }, { OfJjRun })
	function command.ignore_immutable() return made({ "--ignore-immutable" }, {}) end
	--: is_function(command.ignore_immutable, {  }, { OfJjRun })
	function command.at_operation(value) return made({ "--at-operation", words.text(value) }, {  }) end
	--: is_function(command.at_operation, { String }, { OfJjRun })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfJjRun })
	function command.color(value) return made({ "--color", value }, {  }) end
	--: is_function(command.color, { OneOf("always", "never", "debug", "auto") }, { OfJjRun })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfJjRun })
	function command.no_pager() return made({ "--no-pager" }, {}) end
	--: is_function(command.no_pager, {  }, { OfJjRun })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfJjRun })
	function command.config_file(value) return made({ "--config-file", value.path }, { value }) end
	--: is_function(command.config_file, { Place }, { OfJjRun })
	M.run = command
end

--: OfJjShow = { is = "jj show", words = List(String), places = List(Place) }
--: extends(OfJjShow, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "jj show", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfJjShow })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("jj", { "show" }, list)
	 end
	--: is_function(command.call, { List(OfJjShow) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfJjShow })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfJjShow })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfJjShow })
	function command.reversed() return made({ "--reversed" }, {}) end
	--: is_function(command.reversed, {  }, { OfJjShow })
	function command.template(value) return made({ "--template", words.text(value) }, {  }) end
	--: is_function(command.template, { String }, { OfJjShow })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfJjShow })
	function command.summary() return made({ "--summary" }, {}) end
	--: is_function(command.summary, {  }, { OfJjShow })
	function command.stat() return made({ "--stat" }, {}) end
	--: is_function(command.stat, {  }, { OfJjShow })
	function command.types() return made({ "--types" }, {}) end
	--: is_function(command.types, {  }, { OfJjShow })
	function command.name_only() return made({ "--name-only" }, {}) end
	--: is_function(command.name_only, {  }, { OfJjShow })
	function command.e(value) return made({ "-e" .. words.text(value) }, {  }) end
	--: is_function(command.e, { String }, { OfJjShow })
	function command.git() return made({ "--git" }, {}) end
	--: is_function(command.git, {  }, { OfJjShow })
	function command.color_words() return made({ "--color-words" }, {}) end
	--: is_function(command.color_words, {  }, { OfJjShow })
	function command.tool(value) return made({ "--tool", words.text(value) }, {  }) end
	--: is_function(command.tool, { String }, { OfJjShow })
	function command.context(value) return made({ "--context", words.text(value) }, {  }) end
	--: is_function(command.context, { String }, { OfJjShow })
	function command.ignore_all_space() return made({ "--ignore-all-space" }, {}) end
	--: is_function(command.ignore_all_space, {  }, { OfJjShow })
	function command.ignore_space_change() return made({ "--ignore-space-change" }, {}) end
	--: is_function(command.ignore_space_change, {  }, { OfJjShow })
	function command.no_patch() return made({ "--no-patch" }, {}) end
	--: is_function(command.no_patch, {  }, { OfJjShow })
	function command.repository(value) return made({ "--repository", words.text(value) }, {  }) end
	--: is_function(command.repository, { String }, { OfJjShow })
	function command.ignore_working_copy() return made({ "--ignore-working-copy" }, {}) end
	--: is_function(command.ignore_working_copy, {  }, { OfJjShow })
	function command.no_integrate_operation() return made({ "--no-integrate-operation" }, {}) end
	--: is_function(command.no_integrate_operation, {  }, { OfJjShow })
	function command.ignore_immutable() return made({ "--ignore-immutable" }, {}) end
	--: is_function(command.ignore_immutable, {  }, { OfJjShow })
	function command.at_operation(value) return made({ "--at-operation", words.text(value) }, {  }) end
	--: is_function(command.at_operation, { String }, { OfJjShow })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfJjShow })
	function command.color(value) return made({ "--color", value }, {  }) end
	--: is_function(command.color, { OneOf("always", "never", "debug", "auto") }, { OfJjShow })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfJjShow })
	function command.no_pager() return made({ "--no-pager" }, {}) end
	--: is_function(command.no_pager, {  }, { OfJjShow })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfJjShow })
	function command.config_file(value) return made({ "--config-file", value.path }, { value }) end
	--: is_function(command.config_file, { Place }, { OfJjShow })
	M.show = command
end

--: OfJjSign = { is = "jj sign", words = List(String), places = List(Place) }
--: extends(OfJjSign, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "jj sign", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfJjSign })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("jj", { "sign" }, list)
	 end
	--: is_function(command.call, { List(OfJjSign) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfJjSign })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfJjSign })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfJjSign })
	function command.revision(value) return made({ "--revision", words.text(value) }, {  }) end
	--: is_function(command.revision, { String }, { OfJjSign })
	function command.key(value) return made({ "--key", words.text(value) }, {  }) end
	--: is_function(command.key, { String }, { OfJjSign })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfJjSign })
	function command.repository(value) return made({ "--repository", words.text(value) }, {  }) end
	--: is_function(command.repository, { String }, { OfJjSign })
	function command.ignore_working_copy() return made({ "--ignore-working-copy" }, {}) end
	--: is_function(command.ignore_working_copy, {  }, { OfJjSign })
	function command.no_integrate_operation() return made({ "--no-integrate-operation" }, {}) end
	--: is_function(command.no_integrate_operation, {  }, { OfJjSign })
	function command.ignore_immutable() return made({ "--ignore-immutable" }, {}) end
	--: is_function(command.ignore_immutable, {  }, { OfJjSign })
	function command.at_operation(value) return made({ "--at-operation", words.text(value) }, {  }) end
	--: is_function(command.at_operation, { String }, { OfJjSign })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfJjSign })
	function command.color(value) return made({ "--color", value }, {  }) end
	--: is_function(command.color, { OneOf("always", "never", "debug", "auto") }, { OfJjSign })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfJjSign })
	function command.no_pager() return made({ "--no-pager" }, {}) end
	--: is_function(command.no_pager, {  }, { OfJjSign })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfJjSign })
	function command.config_file(value) return made({ "--config-file", value.path }, { value }) end
	--: is_function(command.config_file, { Place }, { OfJjSign })
	M.sign = command
end

--: OfJjSimplifyParents = { is = "jj simplify-parents", words = List(String), places = List(Place) }
--: extends(OfJjSimplifyParents, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "jj simplify-parents", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfJjSimplifyParents })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("jj", { "simplify-parents" }, list)
	 end
	--: is_function(command.call, { List(OfJjSimplifyParents) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfJjSimplifyParents })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfJjSimplifyParents })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfJjSimplifyParents })
	function command.source(value) return made({ "--source", words.text(value) }, {  }) end
	--: is_function(command.source, { String }, { OfJjSimplifyParents })
	function command.revision(value) return made({ "--revision", words.text(value) }, {  }) end
	--: is_function(command.revision, { String }, { OfJjSimplifyParents })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfJjSimplifyParents })
	function command.repository(value) return made({ "--repository", words.text(value) }, {  }) end
	--: is_function(command.repository, { String }, { OfJjSimplifyParents })
	function command.ignore_working_copy() return made({ "--ignore-working-copy" }, {}) end
	--: is_function(command.ignore_working_copy, {  }, { OfJjSimplifyParents })
	function command.no_integrate_operation() return made({ "--no-integrate-operation" }, {}) end
	--: is_function(command.no_integrate_operation, {  }, { OfJjSimplifyParents })
	function command.ignore_immutable() return made({ "--ignore-immutable" }, {}) end
	--: is_function(command.ignore_immutable, {  }, { OfJjSimplifyParents })
	function command.at_operation(value) return made({ "--at-operation", words.text(value) }, {  }) end
	--: is_function(command.at_operation, { String }, { OfJjSimplifyParents })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfJjSimplifyParents })
	function command.color(value) return made({ "--color", value }, {  }) end
	--: is_function(command.color, { OneOf("always", "never", "debug", "auto") }, { OfJjSimplifyParents })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfJjSimplifyParents })
	function command.no_pager() return made({ "--no-pager" }, {}) end
	--: is_function(command.no_pager, {  }, { OfJjSimplifyParents })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfJjSimplifyParents })
	function command.config_file(value) return made({ "--config-file", value.path }, { value }) end
	--: is_function(command.config_file, { Place }, { OfJjSimplifyParents })
	M.simplify_parents = command
end

--: OfJjSparse = { is = "jj sparse", words = List(String), places = List(Place) }
--: extends(OfJjSparse, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "jj sparse", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfJjSparse })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("jj", { "sparse" }, list)
	 end
	--: is_function(command.call, { List(OfJjSparse) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfJjSparse })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfJjSparse })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfJjSparse })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfJjSparse })
	function command.repository(value) return made({ "--repository", words.text(value) }, {  }) end
	--: is_function(command.repository, { String }, { OfJjSparse })
	function command.ignore_working_copy() return made({ "--ignore-working-copy" }, {}) end
	--: is_function(command.ignore_working_copy, {  }, { OfJjSparse })
	function command.no_integrate_operation() return made({ "--no-integrate-operation" }, {}) end
	--: is_function(command.no_integrate_operation, {  }, { OfJjSparse })
	function command.ignore_immutable() return made({ "--ignore-immutable" }, {}) end
	--: is_function(command.ignore_immutable, {  }, { OfJjSparse })
	function command.at_operation(value) return made({ "--at-operation", words.text(value) }, {  }) end
	--: is_function(command.at_operation, { String }, { OfJjSparse })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfJjSparse })
	function command.color(value) return made({ "--color", value }, {  }) end
	--: is_function(command.color, { OneOf("always", "never", "debug", "auto") }, { OfJjSparse })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfJjSparse })
	function command.no_pager() return made({ "--no-pager" }, {}) end
	--: is_function(command.no_pager, {  }, { OfJjSparse })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfJjSparse })
	function command.config_file(value) return made({ "--config-file", value.path }, { value }) end
	--: is_function(command.config_file, { Place }, { OfJjSparse })
	M.sparse = command
end

--: OfJjSparseEdit = { is = "jj sparse edit", words = List(String), places = List(Place) }
--: extends(OfJjSparseEdit, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "jj sparse edit", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfJjSparseEdit })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("jj", { "sparse", "edit" }, list)
	 end
	--: is_function(command.call, { List(OfJjSparseEdit) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfJjSparseEdit })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfJjSparseEdit })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfJjSparseEdit })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfJjSparseEdit })
	function command.repository(value) return made({ "--repository", words.text(value) }, {  }) end
	--: is_function(command.repository, { String }, { OfJjSparseEdit })
	function command.ignore_working_copy() return made({ "--ignore-working-copy" }, {}) end
	--: is_function(command.ignore_working_copy, {  }, { OfJjSparseEdit })
	function command.no_integrate_operation() return made({ "--no-integrate-operation" }, {}) end
	--: is_function(command.no_integrate_operation, {  }, { OfJjSparseEdit })
	function command.ignore_immutable() return made({ "--ignore-immutable" }, {}) end
	--: is_function(command.ignore_immutable, {  }, { OfJjSparseEdit })
	function command.at_operation(value) return made({ "--at-operation", words.text(value) }, {  }) end
	--: is_function(command.at_operation, { String }, { OfJjSparseEdit })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfJjSparseEdit })
	function command.color(value) return made({ "--color", value }, {  }) end
	--: is_function(command.color, { OneOf("always", "never", "debug", "auto") }, { OfJjSparseEdit })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfJjSparseEdit })
	function command.no_pager() return made({ "--no-pager" }, {}) end
	--: is_function(command.no_pager, {  }, { OfJjSparseEdit })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfJjSparseEdit })
	function command.config_file(value) return made({ "--config-file", value.path }, { value }) end
	--: is_function(command.config_file, { Place }, { OfJjSparseEdit })
	M.sparse_edit = command
end

--: OfJjSparseList = { is = "jj sparse list", words = List(String), places = List(Place) }
--: extends(OfJjSparseList, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "jj sparse list", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfJjSparseList })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("jj", { "sparse", "list" }, list)
	 end
	--: is_function(command.call, { List(OfJjSparseList) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfJjSparseList })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfJjSparseList })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfJjSparseList })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfJjSparseList })
	function command.repository(value) return made({ "--repository", words.text(value) }, {  }) end
	--: is_function(command.repository, { String }, { OfJjSparseList })
	function command.ignore_working_copy() return made({ "--ignore-working-copy" }, {}) end
	--: is_function(command.ignore_working_copy, {  }, { OfJjSparseList })
	function command.no_integrate_operation() return made({ "--no-integrate-operation" }, {}) end
	--: is_function(command.no_integrate_operation, {  }, { OfJjSparseList })
	function command.ignore_immutable() return made({ "--ignore-immutable" }, {}) end
	--: is_function(command.ignore_immutable, {  }, { OfJjSparseList })
	function command.at_operation(value) return made({ "--at-operation", words.text(value) }, {  }) end
	--: is_function(command.at_operation, { String }, { OfJjSparseList })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfJjSparseList })
	function command.color(value) return made({ "--color", value }, {  }) end
	--: is_function(command.color, { OneOf("always", "never", "debug", "auto") }, { OfJjSparseList })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfJjSparseList })
	function command.no_pager() return made({ "--no-pager" }, {}) end
	--: is_function(command.no_pager, {  }, { OfJjSparseList })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfJjSparseList })
	function command.config_file(value) return made({ "--config-file", value.path }, { value }) end
	--: is_function(command.config_file, { Place }, { OfJjSparseList })
	M.sparse_list = command
end

--: OfJjSparseReset = { is = "jj sparse reset", words = List(String), places = List(Place) }
--: extends(OfJjSparseReset, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "jj sparse reset", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfJjSparseReset })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("jj", { "sparse", "reset" }, list)
	 end
	--: is_function(command.call, { List(OfJjSparseReset) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfJjSparseReset })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfJjSparseReset })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfJjSparseReset })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfJjSparseReset })
	function command.repository(value) return made({ "--repository", words.text(value) }, {  }) end
	--: is_function(command.repository, { String }, { OfJjSparseReset })
	function command.ignore_working_copy() return made({ "--ignore-working-copy" }, {}) end
	--: is_function(command.ignore_working_copy, {  }, { OfJjSparseReset })
	function command.no_integrate_operation() return made({ "--no-integrate-operation" }, {}) end
	--: is_function(command.no_integrate_operation, {  }, { OfJjSparseReset })
	function command.ignore_immutable() return made({ "--ignore-immutable" }, {}) end
	--: is_function(command.ignore_immutable, {  }, { OfJjSparseReset })
	function command.at_operation(value) return made({ "--at-operation", words.text(value) }, {  }) end
	--: is_function(command.at_operation, { String }, { OfJjSparseReset })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfJjSparseReset })
	function command.color(value) return made({ "--color", value }, {  }) end
	--: is_function(command.color, { OneOf("always", "never", "debug", "auto") }, { OfJjSparseReset })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfJjSparseReset })
	function command.no_pager() return made({ "--no-pager" }, {}) end
	--: is_function(command.no_pager, {  }, { OfJjSparseReset })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfJjSparseReset })
	function command.config_file(value) return made({ "--config-file", value.path }, { value }) end
	--: is_function(command.config_file, { Place }, { OfJjSparseReset })
	M.sparse_reset = command
end

--: OfJjSparseSet = { is = "jj sparse set", words = List(String), places = List(Place) }
--: extends(OfJjSparseSet, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "jj sparse set", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfJjSparseSet })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("jj", { "sparse", "set" }, list)
	 end
	--: is_function(command.call, { List(OfJjSparseSet) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfJjSparseSet })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfJjSparseSet })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfJjSparseSet })
	function command.add(value) return made({ "--add", words.text(value) }, {  }) end
	--: is_function(command.add, { String }, { OfJjSparseSet })
	function command.remove(value) return made({ "--remove", words.text(value) }, {  }) end
	--: is_function(command.remove, { String }, { OfJjSparseSet })
	function command.clear() return made({ "--clear" }, {}) end
	--: is_function(command.clear, {  }, { OfJjSparseSet })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfJjSparseSet })
	function command.repository(value) return made({ "--repository", words.text(value) }, {  }) end
	--: is_function(command.repository, { String }, { OfJjSparseSet })
	function command.ignore_working_copy() return made({ "--ignore-working-copy" }, {}) end
	--: is_function(command.ignore_working_copy, {  }, { OfJjSparseSet })
	function command.no_integrate_operation() return made({ "--no-integrate-operation" }, {}) end
	--: is_function(command.no_integrate_operation, {  }, { OfJjSparseSet })
	function command.ignore_immutable() return made({ "--ignore-immutable" }, {}) end
	--: is_function(command.ignore_immutable, {  }, { OfJjSparseSet })
	function command.at_operation(value) return made({ "--at-operation", words.text(value) }, {  }) end
	--: is_function(command.at_operation, { String }, { OfJjSparseSet })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfJjSparseSet })
	function command.color(value) return made({ "--color", value }, {  }) end
	--: is_function(command.color, { OneOf("always", "never", "debug", "auto") }, { OfJjSparseSet })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfJjSparseSet })
	function command.no_pager() return made({ "--no-pager" }, {}) end
	--: is_function(command.no_pager, {  }, { OfJjSparseSet })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfJjSparseSet })
	function command.config_file(value) return made({ "--config-file", value.path }, { value }) end
	--: is_function(command.config_file, { Place }, { OfJjSparseSet })
	M.sparse_set = command
end

--: OfJjSplit = { is = "jj split", words = List(String), places = List(Place) }
--: extends(OfJjSplit, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "jj split", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfJjSplit })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("jj", { "split" }, list)
	 end
	--: is_function(command.call, { List(OfJjSplit) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfJjSplit })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfJjSplit })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfJjSplit })
	function command.interactive() return made({ "--interactive" }, {}) end
	--: is_function(command.interactive, {  }, { OfJjSplit })
	function command.tool(value) return made({ "--tool", words.text(value) }, {  }) end
	--: is_function(command.tool, { String }, { OfJjSplit })
	function command.revision(value) return made({ "--revision", words.text(value) }, {  }) end
	--: is_function(command.revision, { String }, { OfJjSplit })
	function command.onto(value) return made({ "--onto", words.text(value) }, {  }) end
	--: is_function(command.onto, { String }, { OfJjSplit })
	function command.insert_after(value) return made({ "--insert-after", words.text(value) }, {  }) end
	--: is_function(command.insert_after, { String }, { OfJjSplit })
	function command.insert_before(value) return made({ "--insert-before", words.text(value) }, {  }) end
	--: is_function(command.insert_before, { String }, { OfJjSplit })
	function command.message(value) return made({ "--message", words.text(value) }, {  }) end
	--: is_function(command.message, { String }, { OfJjSplit })
	function command.editor() return made({ "--editor" }, {}) end
	--: is_function(command.editor, {  }, { OfJjSplit })
	function command.parallel() return made({ "--parallel" }, {}) end
	--: is_function(command.parallel, {  }, { OfJjSplit })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfJjSplit })
	function command.repository(value) return made({ "--repository", words.text(value) }, {  }) end
	--: is_function(command.repository, { String }, { OfJjSplit })
	function command.ignore_working_copy() return made({ "--ignore-working-copy" }, {}) end
	--: is_function(command.ignore_working_copy, {  }, { OfJjSplit })
	function command.no_integrate_operation() return made({ "--no-integrate-operation" }, {}) end
	--: is_function(command.no_integrate_operation, {  }, { OfJjSplit })
	function command.ignore_immutable() return made({ "--ignore-immutable" }, {}) end
	--: is_function(command.ignore_immutable, {  }, { OfJjSplit })
	function command.at_operation(value) return made({ "--at-operation", words.text(value) }, {  }) end
	--: is_function(command.at_operation, { String }, { OfJjSplit })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfJjSplit })
	function command.color(value) return made({ "--color", value }, {  }) end
	--: is_function(command.color, { OneOf("always", "never", "debug", "auto") }, { OfJjSplit })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfJjSplit })
	function command.no_pager() return made({ "--no-pager" }, {}) end
	--: is_function(command.no_pager, {  }, { OfJjSplit })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfJjSplit })
	function command.config_file(value) return made({ "--config-file", value.path }, { value }) end
	--: is_function(command.config_file, { Place }, { OfJjSplit })
	M.split = command
end

--: OfJjSquash = { is = "jj squash", words = List(String), places = List(Place) }
--: extends(OfJjSquash, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "jj squash", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfJjSquash })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("jj", { "squash" }, list)
	 end
	--: is_function(command.call, { List(OfJjSquash) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfJjSquash })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfJjSquash })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfJjSquash })
	function command.revision(value) return made({ "--revision", words.text(value) }, {  }) end
	--: is_function(command.revision, { String }, { OfJjSquash })
	function command.from(value) return made({ "--from", words.text(value) }, {  }) end
	--: is_function(command.from, { String }, { OfJjSquash })
	function command.into(value) return made({ "--into", words.text(value) }, {  }) end
	--: is_function(command.into, { String }, { OfJjSquash })
	function command.onto(value) return made({ "--onto", words.text(value) }, {  }) end
	--: is_function(command.onto, { String }, { OfJjSquash })
	function command.insert_after(value) return made({ "--insert-after", words.text(value) }, {  }) end
	--: is_function(command.insert_after, { String }, { OfJjSquash })
	function command.insert_before(value) return made({ "--insert-before", words.text(value) }, {  }) end
	--: is_function(command.insert_before, { String }, { OfJjSquash })
	function command.message(value) return made({ "--message", words.text(value) }, {  }) end
	--: is_function(command.message, { String }, { OfJjSquash })
	function command.use_destination_message() return made({ "--use-destination-message" }, {}) end
	--: is_function(command.use_destination_message, {  }, { OfJjSquash })
	function command.editor() return made({ "--editor" }, {}) end
	--: is_function(command.editor, {  }, { OfJjSquash })
	function command.interactive() return made({ "--interactive" }, {}) end
	--: is_function(command.interactive, {  }, { OfJjSquash })
	function command.tool(value) return made({ "--tool", words.text(value) }, {  }) end
	--: is_function(command.tool, { String }, { OfJjSquash })
	function command.keep_emptied() return made({ "--keep-emptied" }, {}) end
	--: is_function(command.keep_emptied, {  }, { OfJjSquash })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfJjSquash })
	function command.repository(value) return made({ "--repository", words.text(value) }, {  }) end
	--: is_function(command.repository, { String }, { OfJjSquash })
	function command.ignore_working_copy() return made({ "--ignore-working-copy" }, {}) end
	--: is_function(command.ignore_working_copy, {  }, { OfJjSquash })
	function command.no_integrate_operation() return made({ "--no-integrate-operation" }, {}) end
	--: is_function(command.no_integrate_operation, {  }, { OfJjSquash })
	function command.ignore_immutable() return made({ "--ignore-immutable" }, {}) end
	--: is_function(command.ignore_immutable, {  }, { OfJjSquash })
	function command.at_operation(value) return made({ "--at-operation", words.text(value) }, {  }) end
	--: is_function(command.at_operation, { String }, { OfJjSquash })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfJjSquash })
	function command.color(value) return made({ "--color", value }, {  }) end
	--: is_function(command.color, { OneOf("always", "never", "debug", "auto") }, { OfJjSquash })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfJjSquash })
	function command.no_pager() return made({ "--no-pager" }, {}) end
	--: is_function(command.no_pager, {  }, { OfJjSquash })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfJjSquash })
	function command.config_file(value) return made({ "--config-file", value.path }, { value }) end
	--: is_function(command.config_file, { Place }, { OfJjSquash })
	M.squash = command
end

--: OfJjStatus = { is = "jj status", words = List(String), places = List(Place) }
--: extends(OfJjStatus, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "jj status", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfJjStatus })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("jj", { "status" }, list)
	 end
	--: is_function(command.call, { List(OfJjStatus) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfJjStatus })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfJjStatus })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfJjStatus })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfJjStatus })
	function command.repository(value) return made({ "--repository", words.text(value) }, {  }) end
	--: is_function(command.repository, { String }, { OfJjStatus })
	function command.ignore_working_copy() return made({ "--ignore-working-copy" }, {}) end
	--: is_function(command.ignore_working_copy, {  }, { OfJjStatus })
	function command.no_integrate_operation() return made({ "--no-integrate-operation" }, {}) end
	--: is_function(command.no_integrate_operation, {  }, { OfJjStatus })
	function command.ignore_immutable() return made({ "--ignore-immutable" }, {}) end
	--: is_function(command.ignore_immutable, {  }, { OfJjStatus })
	function command.at_operation(value) return made({ "--at-operation", words.text(value) }, {  }) end
	--: is_function(command.at_operation, { String }, { OfJjStatus })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfJjStatus })
	function command.color(value) return made({ "--color", value }, {  }) end
	--: is_function(command.color, { OneOf("always", "never", "debug", "auto") }, { OfJjStatus })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfJjStatus })
	function command.no_pager() return made({ "--no-pager" }, {}) end
	--: is_function(command.no_pager, {  }, { OfJjStatus })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfJjStatus })
	function command.config_file(value) return made({ "--config-file", value.path }, { value }) end
	--: is_function(command.config_file, { Place }, { OfJjStatus })
	M.status = command
end

--: OfJjTag = { is = "jj tag", words = List(String), places = List(Place) }
--: extends(OfJjTag, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "jj tag", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfJjTag })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("jj", { "tag" }, list)
	 end
	--: is_function(command.call, { List(OfJjTag) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfJjTag })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfJjTag })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfJjTag })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfJjTag })
	function command.repository(value) return made({ "--repository", words.text(value) }, {  }) end
	--: is_function(command.repository, { String }, { OfJjTag })
	function command.ignore_working_copy() return made({ "--ignore-working-copy" }, {}) end
	--: is_function(command.ignore_working_copy, {  }, { OfJjTag })
	function command.no_integrate_operation() return made({ "--no-integrate-operation" }, {}) end
	--: is_function(command.no_integrate_operation, {  }, { OfJjTag })
	function command.ignore_immutable() return made({ "--ignore-immutable" }, {}) end
	--: is_function(command.ignore_immutable, {  }, { OfJjTag })
	function command.at_operation(value) return made({ "--at-operation", words.text(value) }, {  }) end
	--: is_function(command.at_operation, { String }, { OfJjTag })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfJjTag })
	function command.color(value) return made({ "--color", value }, {  }) end
	--: is_function(command.color, { OneOf("always", "never", "debug", "auto") }, { OfJjTag })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfJjTag })
	function command.no_pager() return made({ "--no-pager" }, {}) end
	--: is_function(command.no_pager, {  }, { OfJjTag })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfJjTag })
	function command.config_file(value) return made({ "--config-file", value.path }, { value }) end
	--: is_function(command.config_file, { Place }, { OfJjTag })
	M.tag = command
end

--: OfJjTagDelete = { is = "jj tag delete", words = List(String), places = List(Place) }
--: extends(OfJjTagDelete, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "jj tag delete", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfJjTagDelete })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("jj", { "tag", "delete" }, list)
	 end
	--: is_function(command.call, { List(OfJjTagDelete) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfJjTagDelete })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfJjTagDelete })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfJjTagDelete })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfJjTagDelete })
	function command.repository(value) return made({ "--repository", words.text(value) }, {  }) end
	--: is_function(command.repository, { String }, { OfJjTagDelete })
	function command.ignore_working_copy() return made({ "--ignore-working-copy" }, {}) end
	--: is_function(command.ignore_working_copy, {  }, { OfJjTagDelete })
	function command.no_integrate_operation() return made({ "--no-integrate-operation" }, {}) end
	--: is_function(command.no_integrate_operation, {  }, { OfJjTagDelete })
	function command.ignore_immutable() return made({ "--ignore-immutable" }, {}) end
	--: is_function(command.ignore_immutable, {  }, { OfJjTagDelete })
	function command.at_operation(value) return made({ "--at-operation", words.text(value) }, {  }) end
	--: is_function(command.at_operation, { String }, { OfJjTagDelete })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfJjTagDelete })
	function command.color(value) return made({ "--color", value }, {  }) end
	--: is_function(command.color, { OneOf("always", "never", "debug", "auto") }, { OfJjTagDelete })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfJjTagDelete })
	function command.no_pager() return made({ "--no-pager" }, {}) end
	--: is_function(command.no_pager, {  }, { OfJjTagDelete })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfJjTagDelete })
	function command.config_file(value) return made({ "--config-file", value.path }, { value }) end
	--: is_function(command.config_file, { Place }, { OfJjTagDelete })
	M.tag_delete = command
end

--: OfJjTagList = { is = "jj tag list", words = List(String), places = List(Place) }
--: extends(OfJjTagList, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "jj tag list", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfJjTagList })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("jj", { "tag", "list" }, list)
	 end
	--: is_function(command.call, { List(OfJjTagList) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfJjTagList })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfJjTagList })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfJjTagList })
	function command.all_remotes() return made({ "--all-remotes" }, {}) end
	--: is_function(command.all_remotes, {  }, { OfJjTagList })
	function command.remote(value) return made({ "--remote", words.text(value) }, {  }) end
	--: is_function(command.remote, { String }, { OfJjTagList })
	function command.tracked() return made({ "--tracked" }, {}) end
	--: is_function(command.tracked, {  }, { OfJjTagList })
	function command.conflicted() return made({ "--conflicted" }, {}) end
	--: is_function(command.conflicted, {  }, { OfJjTagList })
	function command.revision(value) return made({ "--revision", words.text(value) }, {  }) end
	--: is_function(command.revision, { String }, { OfJjTagList })
	function command.template(value) return made({ "--template", words.text(value) }, {  }) end
	--: is_function(command.template, { String }, { OfJjTagList })
	function command.sort(value) return made({ "--sort", value }, {  }) end
	--: is_function(command.sort, { OneOf("name", "name-", "author-name", "author-name-", "author-email", "author-email-", "author-date", "author-date-", "committer-name", "committer-name-", "committer-email", "committer-email-", "committer-date", "committer-date-") }, { OfJjTagList })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfJjTagList })
	function command.repository(value) return made({ "--repository", words.text(value) }, {  }) end
	--: is_function(command.repository, { String }, { OfJjTagList })
	function command.ignore_working_copy() return made({ "--ignore-working-copy" }, {}) end
	--: is_function(command.ignore_working_copy, {  }, { OfJjTagList })
	function command.no_integrate_operation() return made({ "--no-integrate-operation" }, {}) end
	--: is_function(command.no_integrate_operation, {  }, { OfJjTagList })
	function command.ignore_immutable() return made({ "--ignore-immutable" }, {}) end
	--: is_function(command.ignore_immutable, {  }, { OfJjTagList })
	function command.at_operation(value) return made({ "--at-operation", words.text(value) }, {  }) end
	--: is_function(command.at_operation, { String }, { OfJjTagList })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfJjTagList })
	function command.color(value) return made({ "--color", value }, {  }) end
	--: is_function(command.color, { OneOf("always", "never", "debug", "auto") }, { OfJjTagList })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfJjTagList })
	function command.no_pager() return made({ "--no-pager" }, {}) end
	--: is_function(command.no_pager, {  }, { OfJjTagList })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfJjTagList })
	function command.config_file(value) return made({ "--config-file", value.path }, { value }) end
	--: is_function(command.config_file, { Place }, { OfJjTagList })
	M.tag_list = command
end

--: OfJjTagSet = { is = "jj tag set", words = List(String), places = List(Place) }
--: extends(OfJjTagSet, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "jj tag set", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfJjTagSet })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("jj", { "tag", "set" }, list)
	 end
	--: is_function(command.call, { List(OfJjTagSet) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfJjTagSet })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfJjTagSet })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfJjTagSet })
	function command.revision(value) return made({ "--revision", words.text(value) }, {  }) end
	--: is_function(command.revision, { String }, { OfJjTagSet })
	function command.allow_move() return made({ "--allow-move" }, {}) end
	--: is_function(command.allow_move, {  }, { OfJjTagSet })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfJjTagSet })
	function command.repository(value) return made({ "--repository", words.text(value) }, {  }) end
	--: is_function(command.repository, { String }, { OfJjTagSet })
	function command.ignore_working_copy() return made({ "--ignore-working-copy" }, {}) end
	--: is_function(command.ignore_working_copy, {  }, { OfJjTagSet })
	function command.no_integrate_operation() return made({ "--no-integrate-operation" }, {}) end
	--: is_function(command.no_integrate_operation, {  }, { OfJjTagSet })
	function command.ignore_immutable() return made({ "--ignore-immutable" }, {}) end
	--: is_function(command.ignore_immutable, {  }, { OfJjTagSet })
	function command.at_operation(value) return made({ "--at-operation", words.text(value) }, {  }) end
	--: is_function(command.at_operation, { String }, { OfJjTagSet })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfJjTagSet })
	function command.color(value) return made({ "--color", value }, {  }) end
	--: is_function(command.color, { OneOf("always", "never", "debug", "auto") }, { OfJjTagSet })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfJjTagSet })
	function command.no_pager() return made({ "--no-pager" }, {}) end
	--: is_function(command.no_pager, {  }, { OfJjTagSet })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfJjTagSet })
	function command.config_file(value) return made({ "--config-file", value.path }, { value }) end
	--: is_function(command.config_file, { Place }, { OfJjTagSet })
	M.tag_set = command
end

--: OfJjTagTrack = { is = "jj tag track", words = List(String), places = List(Place) }
--: extends(OfJjTagTrack, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "jj tag track", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfJjTagTrack })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("jj", { "tag", "track" }, list)
	 end
	--: is_function(command.call, { List(OfJjTagTrack) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfJjTagTrack })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfJjTagTrack })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfJjTagTrack })
	function command.remote(value) return made({ "--remote", words.text(value) }, {  }) end
	--: is_function(command.remote, { String }, { OfJjTagTrack })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfJjTagTrack })
	function command.repository(value) return made({ "--repository", words.text(value) }, {  }) end
	--: is_function(command.repository, { String }, { OfJjTagTrack })
	function command.ignore_working_copy() return made({ "--ignore-working-copy" }, {}) end
	--: is_function(command.ignore_working_copy, {  }, { OfJjTagTrack })
	function command.no_integrate_operation() return made({ "--no-integrate-operation" }, {}) end
	--: is_function(command.no_integrate_operation, {  }, { OfJjTagTrack })
	function command.ignore_immutable() return made({ "--ignore-immutable" }, {}) end
	--: is_function(command.ignore_immutable, {  }, { OfJjTagTrack })
	function command.at_operation(value) return made({ "--at-operation", words.text(value) }, {  }) end
	--: is_function(command.at_operation, { String }, { OfJjTagTrack })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfJjTagTrack })
	function command.color(value) return made({ "--color", value }, {  }) end
	--: is_function(command.color, { OneOf("always", "never", "debug", "auto") }, { OfJjTagTrack })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfJjTagTrack })
	function command.no_pager() return made({ "--no-pager" }, {}) end
	--: is_function(command.no_pager, {  }, { OfJjTagTrack })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfJjTagTrack })
	function command.config_file(value) return made({ "--config-file", value.path }, { value }) end
	--: is_function(command.config_file, { Place }, { OfJjTagTrack })
	M.tag_track = command
end

--: OfJjTagUntrack = { is = "jj tag untrack", words = List(String), places = List(Place) }
--: extends(OfJjTagUntrack, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "jj tag untrack", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfJjTagUntrack })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("jj", { "tag", "untrack" }, list)
	 end
	--: is_function(command.call, { List(OfJjTagUntrack) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfJjTagUntrack })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfJjTagUntrack })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfJjTagUntrack })
	function command.remote(value) return made({ "--remote", words.text(value) }, {  }) end
	--: is_function(command.remote, { String }, { OfJjTagUntrack })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfJjTagUntrack })
	function command.repository(value) return made({ "--repository", words.text(value) }, {  }) end
	--: is_function(command.repository, { String }, { OfJjTagUntrack })
	function command.ignore_working_copy() return made({ "--ignore-working-copy" }, {}) end
	--: is_function(command.ignore_working_copy, {  }, { OfJjTagUntrack })
	function command.no_integrate_operation() return made({ "--no-integrate-operation" }, {}) end
	--: is_function(command.no_integrate_operation, {  }, { OfJjTagUntrack })
	function command.ignore_immutable() return made({ "--ignore-immutable" }, {}) end
	--: is_function(command.ignore_immutable, {  }, { OfJjTagUntrack })
	function command.at_operation(value) return made({ "--at-operation", words.text(value) }, {  }) end
	--: is_function(command.at_operation, { String }, { OfJjTagUntrack })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfJjTagUntrack })
	function command.color(value) return made({ "--color", value }, {  }) end
	--: is_function(command.color, { OneOf("always", "never", "debug", "auto") }, { OfJjTagUntrack })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfJjTagUntrack })
	function command.no_pager() return made({ "--no-pager" }, {}) end
	--: is_function(command.no_pager, {  }, { OfJjTagUntrack })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfJjTagUntrack })
	function command.config_file(value) return made({ "--config-file", value.path }, { value }) end
	--: is_function(command.config_file, { Place }, { OfJjTagUntrack })
	M.tag_untrack = command
end

--: OfJjUndo = { is = "jj undo", words = List(String), places = List(Place) }
--: extends(OfJjUndo, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "jj undo", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfJjUndo })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("jj", { "undo" }, list)
	 end
	--: is_function(command.call, { List(OfJjUndo) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfJjUndo })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfJjUndo })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfJjUndo })
	function command.allow_cross_workspace() return made({ "--allow-cross-workspace" }, {}) end
	--: is_function(command.allow_cross_workspace, {  }, { OfJjUndo })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfJjUndo })
	function command.repository(value) return made({ "--repository", words.text(value) }, {  }) end
	--: is_function(command.repository, { String }, { OfJjUndo })
	function command.ignore_working_copy() return made({ "--ignore-working-copy" }, {}) end
	--: is_function(command.ignore_working_copy, {  }, { OfJjUndo })
	function command.no_integrate_operation() return made({ "--no-integrate-operation" }, {}) end
	--: is_function(command.no_integrate_operation, {  }, { OfJjUndo })
	function command.ignore_immutable() return made({ "--ignore-immutable" }, {}) end
	--: is_function(command.ignore_immutable, {  }, { OfJjUndo })
	function command.at_operation(value) return made({ "--at-operation", words.text(value) }, {  }) end
	--: is_function(command.at_operation, { String }, { OfJjUndo })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfJjUndo })
	function command.color(value) return made({ "--color", value }, {  }) end
	--: is_function(command.color, { OneOf("always", "never", "debug", "auto") }, { OfJjUndo })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfJjUndo })
	function command.no_pager() return made({ "--no-pager" }, {}) end
	--: is_function(command.no_pager, {  }, { OfJjUndo })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfJjUndo })
	function command.config_file(value) return made({ "--config-file", value.path }, { value }) end
	--: is_function(command.config_file, { Place }, { OfJjUndo })
	M.undo = command
end

--: OfJjUnsign = { is = "jj unsign", words = List(String), places = List(Place) }
--: extends(OfJjUnsign, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "jj unsign", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfJjUnsign })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("jj", { "unsign" }, list)
	 end
	--: is_function(command.call, { List(OfJjUnsign) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfJjUnsign })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfJjUnsign })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfJjUnsign })
	function command.revision(value) return made({ "--revision", words.text(value) }, {  }) end
	--: is_function(command.revision, { String }, { OfJjUnsign })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfJjUnsign })
	function command.repository(value) return made({ "--repository", words.text(value) }, {  }) end
	--: is_function(command.repository, { String }, { OfJjUnsign })
	function command.ignore_working_copy() return made({ "--ignore-working-copy" }, {}) end
	--: is_function(command.ignore_working_copy, {  }, { OfJjUnsign })
	function command.no_integrate_operation() return made({ "--no-integrate-operation" }, {}) end
	--: is_function(command.no_integrate_operation, {  }, { OfJjUnsign })
	function command.ignore_immutable() return made({ "--ignore-immutable" }, {}) end
	--: is_function(command.ignore_immutable, {  }, { OfJjUnsign })
	function command.at_operation(value) return made({ "--at-operation", words.text(value) }, {  }) end
	--: is_function(command.at_operation, { String }, { OfJjUnsign })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfJjUnsign })
	function command.color(value) return made({ "--color", value }, {  }) end
	--: is_function(command.color, { OneOf("always", "never", "debug", "auto") }, { OfJjUnsign })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfJjUnsign })
	function command.no_pager() return made({ "--no-pager" }, {}) end
	--: is_function(command.no_pager, {  }, { OfJjUnsign })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfJjUnsign })
	function command.config_file(value) return made({ "--config-file", value.path }, { value }) end
	--: is_function(command.config_file, { Place }, { OfJjUnsign })
	M.unsign = command
end

--: OfJjUtil = { is = "jj util", words = List(String), places = List(Place) }
--: extends(OfJjUtil, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "jj util", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfJjUtil })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("jj", { "util" }, list)
	 end
	--: is_function(command.call, { List(OfJjUtil) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfJjUtil })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfJjUtil })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfJjUtil })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfJjUtil })
	function command.repository(value) return made({ "--repository", words.text(value) }, {  }) end
	--: is_function(command.repository, { String }, { OfJjUtil })
	function command.ignore_working_copy() return made({ "--ignore-working-copy" }, {}) end
	--: is_function(command.ignore_working_copy, {  }, { OfJjUtil })
	function command.no_integrate_operation() return made({ "--no-integrate-operation" }, {}) end
	--: is_function(command.no_integrate_operation, {  }, { OfJjUtil })
	function command.ignore_immutable() return made({ "--ignore-immutable" }, {}) end
	--: is_function(command.ignore_immutable, {  }, { OfJjUtil })
	function command.at_operation(value) return made({ "--at-operation", words.text(value) }, {  }) end
	--: is_function(command.at_operation, { String }, { OfJjUtil })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfJjUtil })
	function command.color(value) return made({ "--color", value }, {  }) end
	--: is_function(command.color, { OneOf("always", "never", "debug", "auto") }, { OfJjUtil })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfJjUtil })
	function command.no_pager() return made({ "--no-pager" }, {}) end
	--: is_function(command.no_pager, {  }, { OfJjUtil })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfJjUtil })
	function command.config_file(value) return made({ "--config-file", value.path }, { value }) end
	--: is_function(command.config_file, { Place }, { OfJjUtil })
	M.util = command
end

--: OfJjUtilBackend = { is = "jj util backend", words = List(String), places = List(Place) }
--: extends(OfJjUtilBackend, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "jj util backend", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfJjUtilBackend })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("jj", { "util", "backend" }, list)
	 end
	--: is_function(command.call, { List(OfJjUtilBackend) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfJjUtilBackend })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfJjUtilBackend })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfJjUtilBackend })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfJjUtilBackend })
	function command.repository(value) return made({ "--repository", words.text(value) }, {  }) end
	--: is_function(command.repository, { String }, { OfJjUtilBackend })
	function command.ignore_working_copy() return made({ "--ignore-working-copy" }, {}) end
	--: is_function(command.ignore_working_copy, {  }, { OfJjUtilBackend })
	function command.no_integrate_operation() return made({ "--no-integrate-operation" }, {}) end
	--: is_function(command.no_integrate_operation, {  }, { OfJjUtilBackend })
	function command.ignore_immutable() return made({ "--ignore-immutable" }, {}) end
	--: is_function(command.ignore_immutable, {  }, { OfJjUtilBackend })
	function command.at_operation(value) return made({ "--at-operation", words.text(value) }, {  }) end
	--: is_function(command.at_operation, { String }, { OfJjUtilBackend })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfJjUtilBackend })
	function command.color(value) return made({ "--color", value }, {  }) end
	--: is_function(command.color, { OneOf("always", "never", "debug", "auto") }, { OfJjUtilBackend })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfJjUtilBackend })
	function command.no_pager() return made({ "--no-pager" }, {}) end
	--: is_function(command.no_pager, {  }, { OfJjUtilBackend })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfJjUtilBackend })
	function command.config_file(value) return made({ "--config-file", value.path }, { value }) end
	--: is_function(command.config_file, { Place }, { OfJjUtilBackend })
	M.util_backend = command
end

--: OfJjUtilBackendName = { is = "jj util backend name", words = List(String), places = List(Place) }
--: extends(OfJjUtilBackendName, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "jj util backend name", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfJjUtilBackendName })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("jj", { "util", "backend", "name" }, list)
	 end
	--: is_function(command.call, { List(OfJjUtilBackendName) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfJjUtilBackendName })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfJjUtilBackendName })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfJjUtilBackendName })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfJjUtilBackendName })
	function command.repository(value) return made({ "--repository", words.text(value) }, {  }) end
	--: is_function(command.repository, { String }, { OfJjUtilBackendName })
	function command.ignore_working_copy() return made({ "--ignore-working-copy" }, {}) end
	--: is_function(command.ignore_working_copy, {  }, { OfJjUtilBackendName })
	function command.no_integrate_operation() return made({ "--no-integrate-operation" }, {}) end
	--: is_function(command.no_integrate_operation, {  }, { OfJjUtilBackendName })
	function command.ignore_immutable() return made({ "--ignore-immutable" }, {}) end
	--: is_function(command.ignore_immutable, {  }, { OfJjUtilBackendName })
	function command.at_operation(value) return made({ "--at-operation", words.text(value) }, {  }) end
	--: is_function(command.at_operation, { String }, { OfJjUtilBackendName })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfJjUtilBackendName })
	function command.color(value) return made({ "--color", value }, {  }) end
	--: is_function(command.color, { OneOf("always", "never", "debug", "auto") }, { OfJjUtilBackendName })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfJjUtilBackendName })
	function command.no_pager() return made({ "--no-pager" }, {}) end
	--: is_function(command.no_pager, {  }, { OfJjUtilBackendName })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfJjUtilBackendName })
	function command.config_file(value) return made({ "--config-file", value.path }, { value }) end
	--: is_function(command.config_file, { Place }, { OfJjUtilBackendName })
	M.util_backend_name = command
end

--: OfJjUtilCompletion = { is = "jj util completion", words = List(String), places = List(Place) }
--: extends(OfJjUtilCompletion, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "jj util completion", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfJjUtilCompletion })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("jj", { "util", "completion" }, list)
	 end
	--: is_function(command.call, { List(OfJjUtilCompletion) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfJjUtilCompletion })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfJjUtilCompletion })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfJjUtilCompletion })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfJjUtilCompletion })
	function command.repository(value) return made({ "--repository", words.text(value) }, {  }) end
	--: is_function(command.repository, { String }, { OfJjUtilCompletion })
	function command.ignore_working_copy() return made({ "--ignore-working-copy" }, {}) end
	--: is_function(command.ignore_working_copy, {  }, { OfJjUtilCompletion })
	function command.no_integrate_operation() return made({ "--no-integrate-operation" }, {}) end
	--: is_function(command.no_integrate_operation, {  }, { OfJjUtilCompletion })
	function command.ignore_immutable() return made({ "--ignore-immutable" }, {}) end
	--: is_function(command.ignore_immutable, {  }, { OfJjUtilCompletion })
	function command.at_operation(value) return made({ "--at-operation", words.text(value) }, {  }) end
	--: is_function(command.at_operation, { String }, { OfJjUtilCompletion })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfJjUtilCompletion })
	function command.color(value) return made({ "--color", value }, {  }) end
	--: is_function(command.color, { OneOf("always", "never", "debug", "auto") }, { OfJjUtilCompletion })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfJjUtilCompletion })
	function command.no_pager() return made({ "--no-pager" }, {}) end
	--: is_function(command.no_pager, {  }, { OfJjUtilCompletion })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfJjUtilCompletion })
	function command.config_file(value) return made({ "--config-file", value.path }, { value }) end
	--: is_function(command.config_file, { Place }, { OfJjUtilCompletion })
	M.util_completion = command
end

--: OfJjUtilConfigSchema = { is = "jj util config-schema", words = List(String), places = List(Place) }
--: extends(OfJjUtilConfigSchema, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "jj util config-schema", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfJjUtilConfigSchema })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("jj", { "util", "config-schema" }, list)
	 end
	--: is_function(command.call, { List(OfJjUtilConfigSchema) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfJjUtilConfigSchema })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfJjUtilConfigSchema })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfJjUtilConfigSchema })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfJjUtilConfigSchema })
	function command.repository(value) return made({ "--repository", words.text(value) }, {  }) end
	--: is_function(command.repository, { String }, { OfJjUtilConfigSchema })
	function command.ignore_working_copy() return made({ "--ignore-working-copy" }, {}) end
	--: is_function(command.ignore_working_copy, {  }, { OfJjUtilConfigSchema })
	function command.no_integrate_operation() return made({ "--no-integrate-operation" }, {}) end
	--: is_function(command.no_integrate_operation, {  }, { OfJjUtilConfigSchema })
	function command.ignore_immutable() return made({ "--ignore-immutable" }, {}) end
	--: is_function(command.ignore_immutable, {  }, { OfJjUtilConfigSchema })
	function command.at_operation(value) return made({ "--at-operation", words.text(value) }, {  }) end
	--: is_function(command.at_operation, { String }, { OfJjUtilConfigSchema })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfJjUtilConfigSchema })
	function command.color(value) return made({ "--color", value }, {  }) end
	--: is_function(command.color, { OneOf("always", "never", "debug", "auto") }, { OfJjUtilConfigSchema })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfJjUtilConfigSchema })
	function command.no_pager() return made({ "--no-pager" }, {}) end
	--: is_function(command.no_pager, {  }, { OfJjUtilConfigSchema })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfJjUtilConfigSchema })
	function command.config_file(value) return made({ "--config-file", value.path }, { value }) end
	--: is_function(command.config_file, { Place }, { OfJjUtilConfigSchema })
	M.util_config_schema = command
end

--: OfJjUtilDiff = { is = "jj util diff", words = List(String), places = List(Place) }
--: extends(OfJjUtilDiff, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "jj util diff", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfJjUtilDiff })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("jj", { "util", "diff" }, list)
	 end
	--: is_function(command.call, { List(OfJjUtilDiff) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfJjUtilDiff })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfJjUtilDiff })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfJjUtilDiff })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfJjUtilDiff })
	function command.git() return made({ "--git" }, {}) end
	--: is_function(command.git, {  }, { OfJjUtilDiff })
	function command.color_words() return made({ "--color-words" }, {}) end
	--: is_function(command.color_words, {  }, { OfJjUtilDiff })
	function command.tool(value) return made({ "--tool", words.text(value) }, {  }) end
	--: is_function(command.tool, { String }, { OfJjUtilDiff })
	function command.context(value) return made({ "--context", words.text(value) }, {  }) end
	--: is_function(command.context, { String }, { OfJjUtilDiff })
	function command.ignore_all_space() return made({ "--ignore-all-space" }, {}) end
	--: is_function(command.ignore_all_space, {  }, { OfJjUtilDiff })
	function command.ignore_space_change() return made({ "--ignore-space-change" }, {}) end
	--: is_function(command.ignore_space_change, {  }, { OfJjUtilDiff })
	function command.repository(value) return made({ "--repository", words.text(value) }, {  }) end
	--: is_function(command.repository, { String }, { OfJjUtilDiff })
	function command.ignore_working_copy() return made({ "--ignore-working-copy" }, {}) end
	--: is_function(command.ignore_working_copy, {  }, { OfJjUtilDiff })
	function command.no_integrate_operation() return made({ "--no-integrate-operation" }, {}) end
	--: is_function(command.no_integrate_operation, {  }, { OfJjUtilDiff })
	function command.ignore_immutable() return made({ "--ignore-immutable" }, {}) end
	--: is_function(command.ignore_immutable, {  }, { OfJjUtilDiff })
	function command.at_operation(value) return made({ "--at-operation", words.text(value) }, {  }) end
	--: is_function(command.at_operation, { String }, { OfJjUtilDiff })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfJjUtilDiff })
	function command.color(value) return made({ "--color", value }, {  }) end
	--: is_function(command.color, { OneOf("always", "never", "debug", "auto") }, { OfJjUtilDiff })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfJjUtilDiff })
	function command.no_pager() return made({ "--no-pager" }, {}) end
	--: is_function(command.no_pager, {  }, { OfJjUtilDiff })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfJjUtilDiff })
	function command.config_file(value) return made({ "--config-file", value.path }, { value }) end
	--: is_function(command.config_file, { Place }, { OfJjUtilDiff })
	M.util_diff = command
end

--: OfJjUtilExec = { is = "jj util exec", words = List(String), places = List(Place) }
--: extends(OfJjUtilExec, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "jj util exec", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfJjUtilExec })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("jj", { "util", "exec" }, list)
	 end
	--: is_function(command.call, { List(OfJjUtilExec) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfJjUtilExec })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfJjUtilExec })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfJjUtilExec })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfJjUtilExec })
	function command.repository(value) return made({ "--repository", words.text(value) }, {  }) end
	--: is_function(command.repository, { String }, { OfJjUtilExec })
	function command.ignore_working_copy() return made({ "--ignore-working-copy" }, {}) end
	--: is_function(command.ignore_working_copy, {  }, { OfJjUtilExec })
	function command.no_integrate_operation() return made({ "--no-integrate-operation" }, {}) end
	--: is_function(command.no_integrate_operation, {  }, { OfJjUtilExec })
	function command.ignore_immutable() return made({ "--ignore-immutable" }, {}) end
	--: is_function(command.ignore_immutable, {  }, { OfJjUtilExec })
	function command.at_operation(value) return made({ "--at-operation", words.text(value) }, {  }) end
	--: is_function(command.at_operation, { String }, { OfJjUtilExec })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfJjUtilExec })
	function command.color(value) return made({ "--color", value }, {  }) end
	--: is_function(command.color, { OneOf("always", "never", "debug", "auto") }, { OfJjUtilExec })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfJjUtilExec })
	function command.no_pager() return made({ "--no-pager" }, {}) end
	--: is_function(command.no_pager, {  }, { OfJjUtilExec })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfJjUtilExec })
	function command.config_file(value) return made({ "--config-file", value.path }, { value }) end
	--: is_function(command.config_file, { Place }, { OfJjUtilExec })
	M.util_exec = command
end

--: OfJjUtilGc = { is = "jj util gc", words = List(String), places = List(Place) }
--: extends(OfJjUtilGc, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "jj util gc", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfJjUtilGc })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("jj", { "util", "gc" }, list)
	 end
	--: is_function(command.call, { List(OfJjUtilGc) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfJjUtilGc })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfJjUtilGc })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfJjUtilGc })
	function command.expire(value) return made({ "--expire", words.text(value) }, {  }) end
	--: is_function(command.expire, { String }, { OfJjUtilGc })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfJjUtilGc })
	function command.repository(value) return made({ "--repository", words.text(value) }, {  }) end
	--: is_function(command.repository, { String }, { OfJjUtilGc })
	function command.ignore_working_copy() return made({ "--ignore-working-copy" }, {}) end
	--: is_function(command.ignore_working_copy, {  }, { OfJjUtilGc })
	function command.no_integrate_operation() return made({ "--no-integrate-operation" }, {}) end
	--: is_function(command.no_integrate_operation, {  }, { OfJjUtilGc })
	function command.ignore_immutable() return made({ "--ignore-immutable" }, {}) end
	--: is_function(command.ignore_immutable, {  }, { OfJjUtilGc })
	function command.at_operation(value) return made({ "--at-operation", words.text(value) }, {  }) end
	--: is_function(command.at_operation, { String }, { OfJjUtilGc })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfJjUtilGc })
	function command.color(value) return made({ "--color", value }, {  }) end
	--: is_function(command.color, { OneOf("always", "never", "debug", "auto") }, { OfJjUtilGc })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfJjUtilGc })
	function command.no_pager() return made({ "--no-pager" }, {}) end
	--: is_function(command.no_pager, {  }, { OfJjUtilGc })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfJjUtilGc })
	function command.config_file(value) return made({ "--config-file", value.path }, { value }) end
	--: is_function(command.config_file, { Place }, { OfJjUtilGc })
	M.util_gc = command
end

--: OfJjUtilInstallManPages = { is = "jj util install-man-pages", words = List(String), places = List(Place) }
--: extends(OfJjUtilInstallManPages, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "jj util install-man-pages", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfJjUtilInstallManPages })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("jj", { "util", "install-man-pages" }, list)
	 end
	--: is_function(command.call, { List(OfJjUtilInstallManPages) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfJjUtilInstallManPages })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfJjUtilInstallManPages })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfJjUtilInstallManPages })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfJjUtilInstallManPages })
	function command.repository(value) return made({ "--repository", words.text(value) }, {  }) end
	--: is_function(command.repository, { String }, { OfJjUtilInstallManPages })
	function command.ignore_working_copy() return made({ "--ignore-working-copy" }, {}) end
	--: is_function(command.ignore_working_copy, {  }, { OfJjUtilInstallManPages })
	function command.no_integrate_operation() return made({ "--no-integrate-operation" }, {}) end
	--: is_function(command.no_integrate_operation, {  }, { OfJjUtilInstallManPages })
	function command.ignore_immutable() return made({ "--ignore-immutable" }, {}) end
	--: is_function(command.ignore_immutable, {  }, { OfJjUtilInstallManPages })
	function command.at_operation(value) return made({ "--at-operation", words.text(value) }, {  }) end
	--: is_function(command.at_operation, { String }, { OfJjUtilInstallManPages })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfJjUtilInstallManPages })
	function command.color(value) return made({ "--color", value }, {  }) end
	--: is_function(command.color, { OneOf("always", "never", "debug", "auto") }, { OfJjUtilInstallManPages })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfJjUtilInstallManPages })
	function command.no_pager() return made({ "--no-pager" }, {}) end
	--: is_function(command.no_pager, {  }, { OfJjUtilInstallManPages })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfJjUtilInstallManPages })
	function command.config_file(value) return made({ "--config-file", value.path }, { value }) end
	--: is_function(command.config_file, { Place }, { OfJjUtilInstallManPages })
	M.util_install_man_pages = command
end

--: OfJjUtilMarkdownHelp = { is = "jj util markdown-help", words = List(String), places = List(Place) }
--: extends(OfJjUtilMarkdownHelp, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "jj util markdown-help", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfJjUtilMarkdownHelp })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("jj", { "util", "markdown-help" }, list)
	 end
	--: is_function(command.call, { List(OfJjUtilMarkdownHelp) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfJjUtilMarkdownHelp })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfJjUtilMarkdownHelp })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfJjUtilMarkdownHelp })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfJjUtilMarkdownHelp })
	function command.repository(value) return made({ "--repository", words.text(value) }, {  }) end
	--: is_function(command.repository, { String }, { OfJjUtilMarkdownHelp })
	function command.ignore_working_copy() return made({ "--ignore-working-copy" }, {}) end
	--: is_function(command.ignore_working_copy, {  }, { OfJjUtilMarkdownHelp })
	function command.no_integrate_operation() return made({ "--no-integrate-operation" }, {}) end
	--: is_function(command.no_integrate_operation, {  }, { OfJjUtilMarkdownHelp })
	function command.ignore_immutable() return made({ "--ignore-immutable" }, {}) end
	--: is_function(command.ignore_immutable, {  }, { OfJjUtilMarkdownHelp })
	function command.at_operation(value) return made({ "--at-operation", words.text(value) }, {  }) end
	--: is_function(command.at_operation, { String }, { OfJjUtilMarkdownHelp })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfJjUtilMarkdownHelp })
	function command.color(value) return made({ "--color", value }, {  }) end
	--: is_function(command.color, { OneOf("always", "never", "debug", "auto") }, { OfJjUtilMarkdownHelp })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfJjUtilMarkdownHelp })
	function command.no_pager() return made({ "--no-pager" }, {}) end
	--: is_function(command.no_pager, {  }, { OfJjUtilMarkdownHelp })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfJjUtilMarkdownHelp })
	function command.config_file(value) return made({ "--config-file", value.path }, { value }) end
	--: is_function(command.config_file, { Place }, { OfJjUtilMarkdownHelp })
	M.util_markdown_help = command
end

--: OfJjUtilSnapshot = { is = "jj util snapshot", words = List(String), places = List(Place) }
--: extends(OfJjUtilSnapshot, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "jj util snapshot", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfJjUtilSnapshot })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("jj", { "util", "snapshot" }, list)
	 end
	--: is_function(command.call, { List(OfJjUtilSnapshot) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfJjUtilSnapshot })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfJjUtilSnapshot })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfJjUtilSnapshot })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfJjUtilSnapshot })
	function command.repository(value) return made({ "--repository", words.text(value) }, {  }) end
	--: is_function(command.repository, { String }, { OfJjUtilSnapshot })
	function command.ignore_working_copy() return made({ "--ignore-working-copy" }, {}) end
	--: is_function(command.ignore_working_copy, {  }, { OfJjUtilSnapshot })
	function command.no_integrate_operation() return made({ "--no-integrate-operation" }, {}) end
	--: is_function(command.no_integrate_operation, {  }, { OfJjUtilSnapshot })
	function command.ignore_immutable() return made({ "--ignore-immutable" }, {}) end
	--: is_function(command.ignore_immutable, {  }, { OfJjUtilSnapshot })
	function command.at_operation(value) return made({ "--at-operation", words.text(value) }, {  }) end
	--: is_function(command.at_operation, { String }, { OfJjUtilSnapshot })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfJjUtilSnapshot })
	function command.color(value) return made({ "--color", value }, {  }) end
	--: is_function(command.color, { OneOf("always", "never", "debug", "auto") }, { OfJjUtilSnapshot })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfJjUtilSnapshot })
	function command.no_pager() return made({ "--no-pager" }, {}) end
	--: is_function(command.no_pager, {  }, { OfJjUtilSnapshot })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfJjUtilSnapshot })
	function command.config_file(value) return made({ "--config-file", value.path }, { value }) end
	--: is_function(command.config_file, { Place }, { OfJjUtilSnapshot })
	M.util_snapshot = command
end

--: OfJjUtilSnapshotFi = { is = "jj util snapshot fi", words = List(String), places = List(Place) }
--: extends(OfJjUtilSnapshotFi, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "jj util snapshot fi", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfJjUtilSnapshotFi })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("jj", { "util", "snapshot", "fi" }, list)
	 end
	--: is_function(command.call, { List(OfJjUtilSnapshotFi) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfJjUtilSnapshotFi })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfJjUtilSnapshotFi })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfJjUtilSnapshotFi })
	function command.r(value) return made({ "-r" .. words.text(value) }, {  }) end
	--: is_function(command.r, { String }, { OfJjUtilSnapshotFi })
	function command.o(value) return made({ "-o" .. words.text(value) }, {  }) end
	--: is_function(command.o, { String }, { OfJjUtilSnapshotFi })
	function command.G() return made({ "-G" }, {}) end
	--: is_function(command.G, {  }, { OfJjUtilSnapshotFi })
	function command.n(value) return made({ "-n", words.text(value) }, {  }) end
	--: is_function(command.n, { String }, { OfJjUtilSnapshotFi })
	function command.T(value) return made({ "-T", words.text(value) }, {  }) end
	--: is_function(command.T, { String }, { OfJjUtilSnapshotFi })
	M.util_snapshot_fi = command
end

--: OfJjVersion = { is = "jj version", words = List(String), places = List(Place) }
--: extends(OfJjVersion, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "jj version", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfJjVersion })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("jj", { "version" }, list)
	 end
	--: is_function(command.call, { List(OfJjVersion) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfJjVersion })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfJjVersion })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfJjVersion })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfJjVersion })
	function command.repository(value) return made({ "--repository", words.text(value) }, {  }) end
	--: is_function(command.repository, { String }, { OfJjVersion })
	function command.ignore_working_copy() return made({ "--ignore-working-copy" }, {}) end
	--: is_function(command.ignore_working_copy, {  }, { OfJjVersion })
	function command.no_integrate_operation() return made({ "--no-integrate-operation" }, {}) end
	--: is_function(command.no_integrate_operation, {  }, { OfJjVersion })
	function command.ignore_immutable() return made({ "--ignore-immutable" }, {}) end
	--: is_function(command.ignore_immutable, {  }, { OfJjVersion })
	function command.at_operation(value) return made({ "--at-operation", words.text(value) }, {  }) end
	--: is_function(command.at_operation, { String }, { OfJjVersion })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfJjVersion })
	function command.color(value) return made({ "--color", value }, {  }) end
	--: is_function(command.color, { OneOf("always", "never", "debug", "auto") }, { OfJjVersion })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfJjVersion })
	function command.no_pager() return made({ "--no-pager" }, {}) end
	--: is_function(command.no_pager, {  }, { OfJjVersion })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfJjVersion })
	function command.config_file(value) return made({ "--config-file", value.path }, { value }) end
	--: is_function(command.config_file, { Place }, { OfJjVersion })
	M.version = command
end

--: OfJjWorkspace = { is = "jj workspace", words = List(String), places = List(Place) }
--: extends(OfJjWorkspace, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "jj workspace", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfJjWorkspace })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("jj", { "workspace" }, list)
	 end
	--: is_function(command.call, { List(OfJjWorkspace) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfJjWorkspace })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfJjWorkspace })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfJjWorkspace })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfJjWorkspace })
	function command.repository(value) return made({ "--repository", words.text(value) }, {  }) end
	--: is_function(command.repository, { String }, { OfJjWorkspace })
	function command.ignore_working_copy() return made({ "--ignore-working-copy" }, {}) end
	--: is_function(command.ignore_working_copy, {  }, { OfJjWorkspace })
	function command.no_integrate_operation() return made({ "--no-integrate-operation" }, {}) end
	--: is_function(command.no_integrate_operation, {  }, { OfJjWorkspace })
	function command.ignore_immutable() return made({ "--ignore-immutable" }, {}) end
	--: is_function(command.ignore_immutable, {  }, { OfJjWorkspace })
	function command.at_operation(value) return made({ "--at-operation", words.text(value) }, {  }) end
	--: is_function(command.at_operation, { String }, { OfJjWorkspace })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfJjWorkspace })
	function command.color(value) return made({ "--color", value }, {  }) end
	--: is_function(command.color, { OneOf("always", "never", "debug", "auto") }, { OfJjWorkspace })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfJjWorkspace })
	function command.no_pager() return made({ "--no-pager" }, {}) end
	--: is_function(command.no_pager, {  }, { OfJjWorkspace })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfJjWorkspace })
	function command.config_file(value) return made({ "--config-file", value.path }, { value }) end
	--: is_function(command.config_file, { Place }, { OfJjWorkspace })
	M.workspace = command
end

--: OfJjWorkspaceAdd = { is = "jj workspace add", words = List(String), places = List(Place) }
--: extends(OfJjWorkspaceAdd, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "jj workspace add", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfJjWorkspaceAdd })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("jj", { "workspace", "add" }, list)
	 end
	--: is_function(command.call, { List(OfJjWorkspaceAdd) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfJjWorkspaceAdd })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfJjWorkspaceAdd })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfJjWorkspaceAdd })
	function command.name(value) return made({ "--name", words.text(value) }, {  }) end
	--: is_function(command.name, { String }, { OfJjWorkspaceAdd })
	function command.revision(value) return made({ "--revision", words.text(value) }, {  }) end
	--: is_function(command.revision, { String }, { OfJjWorkspaceAdd })
	function command.message(value) return made({ "--message", words.text(value) }, {  }) end
	--: is_function(command.message, { String }, { OfJjWorkspaceAdd })
	function command.colocate() return made({ "--colocate" }, {}) end
	--: is_function(command.colocate, {  }, { OfJjWorkspaceAdd })
	function command.no_colocate() return made({ "--no-colocate" }, {}) end
	--: is_function(command.no_colocate, {  }, { OfJjWorkspaceAdd })
	function command.sparse_patterns(value) return made({ "--sparse-patterns", words.text(value) }, {  }) end
	--: is_function(command.sparse_patterns, { String }, { OfJjWorkspaceAdd })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfJjWorkspaceAdd })
	function command.repository(value) return made({ "--repository", words.text(value) }, {  }) end
	--: is_function(command.repository, { String }, { OfJjWorkspaceAdd })
	function command.ignore_working_copy() return made({ "--ignore-working-copy" }, {}) end
	--: is_function(command.ignore_working_copy, {  }, { OfJjWorkspaceAdd })
	function command.no_integrate_operation() return made({ "--no-integrate-operation" }, {}) end
	--: is_function(command.no_integrate_operation, {  }, { OfJjWorkspaceAdd })
	function command.ignore_immutable() return made({ "--ignore-immutable" }, {}) end
	--: is_function(command.ignore_immutable, {  }, { OfJjWorkspaceAdd })
	function command.at_operation(value) return made({ "--at-operation", words.text(value) }, {  }) end
	--: is_function(command.at_operation, { String }, { OfJjWorkspaceAdd })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfJjWorkspaceAdd })
	function command.color(value) return made({ "--color", value }, {  }) end
	--: is_function(command.color, { OneOf("always", "never", "debug", "auto") }, { OfJjWorkspaceAdd })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfJjWorkspaceAdd })
	function command.no_pager() return made({ "--no-pager" }, {}) end
	--: is_function(command.no_pager, {  }, { OfJjWorkspaceAdd })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfJjWorkspaceAdd })
	function command.config_file(value) return made({ "--config-file", value.path }, { value }) end
	--: is_function(command.config_file, { Place }, { OfJjWorkspaceAdd })
	M.workspace_add = command
end

--: OfJjWorkspaceForget = { is = "jj workspace forget", words = List(String), places = List(Place) }
--: extends(OfJjWorkspaceForget, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "jj workspace forget", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfJjWorkspaceForget })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("jj", { "workspace", "forget" }, list)
	 end
	--: is_function(command.call, { List(OfJjWorkspaceForget) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfJjWorkspaceForget })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfJjWorkspaceForget })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfJjWorkspaceForget })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfJjWorkspaceForget })
	function command.repository(value) return made({ "--repository", words.text(value) }, {  }) end
	--: is_function(command.repository, { String }, { OfJjWorkspaceForget })
	function command.ignore_working_copy() return made({ "--ignore-working-copy" }, {}) end
	--: is_function(command.ignore_working_copy, {  }, { OfJjWorkspaceForget })
	function command.no_integrate_operation() return made({ "--no-integrate-operation" }, {}) end
	--: is_function(command.no_integrate_operation, {  }, { OfJjWorkspaceForget })
	function command.ignore_immutable() return made({ "--ignore-immutable" }, {}) end
	--: is_function(command.ignore_immutable, {  }, { OfJjWorkspaceForget })
	function command.at_operation(value) return made({ "--at-operation", words.text(value) }, {  }) end
	--: is_function(command.at_operation, { String }, { OfJjWorkspaceForget })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfJjWorkspaceForget })
	function command.color(value) return made({ "--color", value }, {  }) end
	--: is_function(command.color, { OneOf("always", "never", "debug", "auto") }, { OfJjWorkspaceForget })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfJjWorkspaceForget })
	function command.no_pager() return made({ "--no-pager" }, {}) end
	--: is_function(command.no_pager, {  }, { OfJjWorkspaceForget })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfJjWorkspaceForget })
	function command.config_file(value) return made({ "--config-file", value.path }, { value }) end
	--: is_function(command.config_file, { Place }, { OfJjWorkspaceForget })
	M.workspace_forget = command
end

--: OfJjWorkspaceList = { is = "jj workspace list", words = List(String), places = List(Place) }
--: extends(OfJjWorkspaceList, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "jj workspace list", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfJjWorkspaceList })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("jj", { "workspace", "list" }, list)
	 end
	--: is_function(command.call, { List(OfJjWorkspaceList) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfJjWorkspaceList })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfJjWorkspaceList })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfJjWorkspaceList })
	function command.template(value) return made({ "--template", words.text(value) }, {  }) end
	--: is_function(command.template, { String }, { OfJjWorkspaceList })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfJjWorkspaceList })
	function command.repository(value) return made({ "--repository", words.text(value) }, {  }) end
	--: is_function(command.repository, { String }, { OfJjWorkspaceList })
	function command.ignore_working_copy() return made({ "--ignore-working-copy" }, {}) end
	--: is_function(command.ignore_working_copy, {  }, { OfJjWorkspaceList })
	function command.no_integrate_operation() return made({ "--no-integrate-operation" }, {}) end
	--: is_function(command.no_integrate_operation, {  }, { OfJjWorkspaceList })
	function command.ignore_immutable() return made({ "--ignore-immutable" }, {}) end
	--: is_function(command.ignore_immutable, {  }, { OfJjWorkspaceList })
	function command.at_operation(value) return made({ "--at-operation", words.text(value) }, {  }) end
	--: is_function(command.at_operation, { String }, { OfJjWorkspaceList })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfJjWorkspaceList })
	function command.color(value) return made({ "--color", value }, {  }) end
	--: is_function(command.color, { OneOf("always", "never", "debug", "auto") }, { OfJjWorkspaceList })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfJjWorkspaceList })
	function command.no_pager() return made({ "--no-pager" }, {}) end
	--: is_function(command.no_pager, {  }, { OfJjWorkspaceList })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfJjWorkspaceList })
	function command.config_file(value) return made({ "--config-file", value.path }, { value }) end
	--: is_function(command.config_file, { Place }, { OfJjWorkspaceList })
	M.workspace_list = command
end

--: OfJjWorkspaceRemove = { is = "jj workspace remove", words = List(String), places = List(Place) }
--: extends(OfJjWorkspaceRemove, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "jj workspace remove", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfJjWorkspaceRemove })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("jj", { "workspace", "remove" }, list)
	 end
	--: is_function(command.call, { List(OfJjWorkspaceRemove) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfJjWorkspaceRemove })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfJjWorkspaceRemove })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfJjWorkspaceRemove })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfJjWorkspaceRemove })
	function command.repository(value) return made({ "--repository", words.text(value) }, {  }) end
	--: is_function(command.repository, { String }, { OfJjWorkspaceRemove })
	function command.ignore_working_copy() return made({ "--ignore-working-copy" }, {}) end
	--: is_function(command.ignore_working_copy, {  }, { OfJjWorkspaceRemove })
	function command.no_integrate_operation() return made({ "--no-integrate-operation" }, {}) end
	--: is_function(command.no_integrate_operation, {  }, { OfJjWorkspaceRemove })
	function command.ignore_immutable() return made({ "--ignore-immutable" }, {}) end
	--: is_function(command.ignore_immutable, {  }, { OfJjWorkspaceRemove })
	function command.at_operation(value) return made({ "--at-operation", words.text(value) }, {  }) end
	--: is_function(command.at_operation, { String }, { OfJjWorkspaceRemove })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfJjWorkspaceRemove })
	function command.color(value) return made({ "--color", value }, {  }) end
	--: is_function(command.color, { OneOf("always", "never", "debug", "auto") }, { OfJjWorkspaceRemove })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfJjWorkspaceRemove })
	function command.no_pager() return made({ "--no-pager" }, {}) end
	--: is_function(command.no_pager, {  }, { OfJjWorkspaceRemove })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfJjWorkspaceRemove })
	function command.config_file(value) return made({ "--config-file", value.path }, { value }) end
	--: is_function(command.config_file, { Place }, { OfJjWorkspaceRemove })
	M.workspace_remove = command
end

--: OfJjWorkspaceRename = { is = "jj workspace rename", words = List(String), places = List(Place) }
--: extends(OfJjWorkspaceRename, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "jj workspace rename", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfJjWorkspaceRename })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("jj", { "workspace", "rename" }, list)
	 end
	--: is_function(command.call, { List(OfJjWorkspaceRename) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfJjWorkspaceRename })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfJjWorkspaceRename })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfJjWorkspaceRename })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfJjWorkspaceRename })
	function command.repository(value) return made({ "--repository", words.text(value) }, {  }) end
	--: is_function(command.repository, { String }, { OfJjWorkspaceRename })
	function command.ignore_working_copy() return made({ "--ignore-working-copy" }, {}) end
	--: is_function(command.ignore_working_copy, {  }, { OfJjWorkspaceRename })
	function command.no_integrate_operation() return made({ "--no-integrate-operation" }, {}) end
	--: is_function(command.no_integrate_operation, {  }, { OfJjWorkspaceRename })
	function command.ignore_immutable() return made({ "--ignore-immutable" }, {}) end
	--: is_function(command.ignore_immutable, {  }, { OfJjWorkspaceRename })
	function command.at_operation(value) return made({ "--at-operation", words.text(value) }, {  }) end
	--: is_function(command.at_operation, { String }, { OfJjWorkspaceRename })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfJjWorkspaceRename })
	function command.color(value) return made({ "--color", value }, {  }) end
	--: is_function(command.color, { OneOf("always", "never", "debug", "auto") }, { OfJjWorkspaceRename })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfJjWorkspaceRename })
	function command.no_pager() return made({ "--no-pager" }, {}) end
	--: is_function(command.no_pager, {  }, { OfJjWorkspaceRename })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfJjWorkspaceRename })
	function command.config_file(value) return made({ "--config-file", value.path }, { value }) end
	--: is_function(command.config_file, { Place }, { OfJjWorkspaceRename })
	M.workspace_rename = command
end

--: OfJjWorkspaceRoot = { is = "jj workspace root", words = List(String), places = List(Place) }
--: extends(OfJjWorkspaceRoot, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "jj workspace root", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfJjWorkspaceRoot })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("jj", { "workspace", "root" }, list)
	 end
	--: is_function(command.call, { List(OfJjWorkspaceRoot) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfJjWorkspaceRoot })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfJjWorkspaceRoot })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfJjWorkspaceRoot })
	function command.name(value) return made({ "--name", words.text(value) }, {  }) end
	--: is_function(command.name, { String }, { OfJjWorkspaceRoot })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfJjWorkspaceRoot })
	function command.repository(value) return made({ "--repository", words.text(value) }, {  }) end
	--: is_function(command.repository, { String }, { OfJjWorkspaceRoot })
	function command.ignore_working_copy() return made({ "--ignore-working-copy" }, {}) end
	--: is_function(command.ignore_working_copy, {  }, { OfJjWorkspaceRoot })
	function command.no_integrate_operation() return made({ "--no-integrate-operation" }, {}) end
	--: is_function(command.no_integrate_operation, {  }, { OfJjWorkspaceRoot })
	function command.ignore_immutable() return made({ "--ignore-immutable" }, {}) end
	--: is_function(command.ignore_immutable, {  }, { OfJjWorkspaceRoot })
	function command.at_operation(value) return made({ "--at-operation", words.text(value) }, {  }) end
	--: is_function(command.at_operation, { String }, { OfJjWorkspaceRoot })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfJjWorkspaceRoot })
	function command.color(value) return made({ "--color", value }, {  }) end
	--: is_function(command.color, { OneOf("always", "never", "debug", "auto") }, { OfJjWorkspaceRoot })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfJjWorkspaceRoot })
	function command.no_pager() return made({ "--no-pager" }, {}) end
	--: is_function(command.no_pager, {  }, { OfJjWorkspaceRoot })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfJjWorkspaceRoot })
	function command.config_file(value) return made({ "--config-file", value.path }, { value }) end
	--: is_function(command.config_file, { Place }, { OfJjWorkspaceRoot })
	M.workspace_root = command
end

--: OfJjWorkspaceUpdateStale = { is = "jj workspace update-stale", words = List(String), places = List(Place) }
--: extends(OfJjWorkspaceUpdateStale, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "jj workspace update-stale", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfJjWorkspaceUpdateStale })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("jj", { "workspace", "update-stale" }, list)
	 end
	--: is_function(command.call, { List(OfJjWorkspaceUpdateStale) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfJjWorkspaceUpdateStale })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfJjWorkspaceUpdateStale })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfJjWorkspaceUpdateStale })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfJjWorkspaceUpdateStale })
	function command.repository(value) return made({ "--repository", words.text(value) }, {  }) end
	--: is_function(command.repository, { String }, { OfJjWorkspaceUpdateStale })
	function command.ignore_working_copy() return made({ "--ignore-working-copy" }, {}) end
	--: is_function(command.ignore_working_copy, {  }, { OfJjWorkspaceUpdateStale })
	function command.no_integrate_operation() return made({ "--no-integrate-operation" }, {}) end
	--: is_function(command.no_integrate_operation, {  }, { OfJjWorkspaceUpdateStale })
	function command.ignore_immutable() return made({ "--ignore-immutable" }, {}) end
	--: is_function(command.ignore_immutable, {  }, { OfJjWorkspaceUpdateStale })
	function command.at_operation(value) return made({ "--at-operation", words.text(value) }, {  }) end
	--: is_function(command.at_operation, { String }, { OfJjWorkspaceUpdateStale })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfJjWorkspaceUpdateStale })
	function command.color(value) return made({ "--color", value }, {  }) end
	--: is_function(command.color, { OneOf("always", "never", "debug", "auto") }, { OfJjWorkspaceUpdateStale })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfJjWorkspaceUpdateStale })
	function command.no_pager() return made({ "--no-pager" }, {}) end
	--: is_function(command.no_pager, {  }, { OfJjWorkspaceUpdateStale })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfJjWorkspaceUpdateStale })
	function command.config_file(value) return made({ "--config-file", value.path }, { value }) end
	--: is_function(command.config_file, { Place }, { OfJjWorkspaceUpdateStale })
	M.workspace_update_stale = command
end

return M
