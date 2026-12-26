-- Made by tools/commands/typed.lua from 37 sources, svn add.help to svn upgrade.help. Change that or its sources, not this.
local words = require("commands.words")
local places = require("commands.places")

--: local Place = places.Place
--: local Call = words.Call
local M = {}

--: OfSvn = { is = "svn", words = List(String), places = List(Place) }
--: extends(OfSvn, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "svn", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfSvn })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("svn", {  }, list)
	 end
	--: is_function(command.call, { List(OfSvn) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfSvn })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfSvn })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfSvn })
	M.itself = command
end

--: OfSvnAdd = { is = "svn add", words = List(String), places = List(Place) }
--: extends(OfSvnAdd, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "svn add", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfSvnAdd })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("svn", { "add" }, list)
	 end
	--: is_function(command.call, { List(OfSvnAdd) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfSvnAdd })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfSvnAdd })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfSvnAdd })
	function command.targets(value) return made({ "--targets", words.text(value) }, {  }) end
	--: is_function(command.targets, { String }, { OfSvnAdd })
	function command.non_recursive() return made({ "--non-recursive" }, {}) end
	--: is_function(command.non_recursive, {  }, { OfSvnAdd })
	function command.depth(value) return made({ "--depth", words.text(value) }, {  }) end
	--: is_function(command.depth, { String }, { OfSvnAdd })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfSvnAdd })
	function command.force() return made({ "--force" }, {}) end
	--: is_function(command.force, {  }, { OfSvnAdd })
	function command.no_ignore() return made({ "--no-ignore" }, {}) end
	--: is_function(command.no_ignore, {  }, { OfSvnAdd })
	function command.auto_props() return made({ "--auto-props" }, {}) end
	--: is_function(command.auto_props, {  }, { OfSvnAdd })
	function command.no_auto_props() return made({ "--no-auto-props" }, {}) end
	--: is_function(command.no_auto_props, {  }, { OfSvnAdd })
	function command.parents() return made({ "--parents" }, {}) end
	--: is_function(command.parents, {  }, { OfSvnAdd })
	M.add = command
end

--: OfSvnAuth = { is = "svn auth", words = List(String), places = List(Place) }
--: extends(OfSvnAuth, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "svn auth", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfSvnAuth })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("svn", { "auth" }, list)
	 end
	--: is_function(command.call, { List(OfSvnAuth) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfSvnAuth })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfSvnAuth })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfSvnAuth })
	function command.remove() return made({ "--remove" }, {}) end
	--: is_function(command.remove, {  }, { OfSvnAuth })
	function command.show_passwords() return made({ "--show-passwords" }, {}) end
	--: is_function(command.show_passwords, {  }, { OfSvnAuth })
	M.auth = command
end

--: OfSvnBlame = { is = "svn blame", words = List(String), places = List(Place) }
--: extends(OfSvnBlame, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "svn blame", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfSvnBlame })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("svn", { "blame" }, list)
	 end
	--: is_function(command.call, { List(OfSvnBlame) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfSvnBlame })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfSvnBlame })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfSvnBlame })
	function command.rM_N() return made({ "-rM:N" }, {}) end
	--: is_function(command.rM_N, {  }, { OfSvnBlame })
	function command.revision(value) return made({ "--revision", words.text(value) }, {  }) end
	--: is_function(command.revision, { String }, { OfSvnBlame })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfSvnBlame })
	function command.use_merge_history() return made({ "--use-merge-history" }, {}) end
	--: is_function(command.use_merge_history, {  }, { OfSvnBlame })
	function command.incremental() return made({ "--incremental" }, {}) end
	--: is_function(command.incremental, {  }, { OfSvnBlame })
	function command.xml() return made({ "--xml" }, {}) end
	--: is_function(command.xml, {  }, { OfSvnBlame })
	function command.extensions(value) return made({ "--extensions", words.text(value) }, {  }) end
	--: is_function(command.extensions, { String }, { OfSvnBlame })
	function command.unified() return made({ "--unified" }, {}) end
	--: is_function(command.unified, {  }, { OfSvnBlame })
	function command.ignore_space_change(value, value_2, value_3) return made({ "--ignore-space-change", words.text(value), words.text(value_2), words.text(value_3) }, {  }) end
	--: is_function(command.ignore_space_change, { String, String, String }, { OfSvnBlame })
	function command.ignore_all_space() return made({ "--ignore-all-space" }, {}) end
	--: is_function(command.ignore_all_space, {  }, { OfSvnBlame })
	function command.ignore_eol_style(value, value_2, value_3, value_4, value_5) return made({ "--ignore-eol-style", words.text(value), words.text(value_2), words.text(value_3), words.text(value_4), words.text(value_5) }, {  }) end
	--: is_function(command.ignore_eol_style, { String, String, String, String, String }, { OfSvnBlame })
	function command.context(value) return made({ "--context", words.text(value) }, {  }) end
	--: is_function(command.context, { String }, { OfSvnBlame })
	function command.show_c_function(value, value_2, value_3, value_4) return made({ "--show-c-function", words.text(value), words.text(value_2), words.text(value_3), words.text(value_4) }, {  }) end
	--: is_function(command.show_c_function, { String, String, String, String }, { OfSvnBlame })
	function command.force() return made({ "--force" }, {}) end
	--: is_function(command.force, {  }, { OfSvnBlame })
	M.blame = command
end

--: OfSvnCat = { is = "svn cat", words = List(String), places = List(Place) }
--: extends(OfSvnCat, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "svn cat", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfSvnCat })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("svn", { "cat" }, list)
	 end
	--: is_function(command.call, { List(OfSvnCat) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfSvnCat })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfSvnCat })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfSvnCat })
	function command.revision(value) return made({ "--revision", words.text(value) }, {  }) end
	--: is_function(command.revision, { String }, { OfSvnCat })
	function command.ignore_keywords() return made({ "--ignore-keywords" }, {}) end
	--: is_function(command.ignore_keywords, {  }, { OfSvnCat })
	M.cat = command
end

--: OfSvnChangelist = { is = "svn changelist", words = List(String), places = List(Place) }
--: extends(OfSvnChangelist, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "svn changelist", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfSvnChangelist })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("svn", { "changelist" }, list)
	 end
	--: is_function(command.call, { List(OfSvnChangelist) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfSvnChangelist })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfSvnChangelist })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfSvnChangelist })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfSvnChangelist })
	function command.recursive() return made({ "--recursive" }, {}) end
	--: is_function(command.recursive, {  }, { OfSvnChangelist })
	function command.depth(value) return made({ "--depth", words.text(value) }, {  }) end
	--: is_function(command.depth, { String }, { OfSvnChangelist })
	function command.remove() return made({ "--remove" }, {}) end
	--: is_function(command.remove, {  }, { OfSvnChangelist })
	function command.targets(value) return made({ "--targets", words.text(value) }, {  }) end
	--: is_function(command.targets, { String }, { OfSvnChangelist })
	function command.changelist(values) local list = { "--changelist" } for _, value in ipairs(values) do list[#list + 1] = words.text(value) end return made(list, {}) end
	--: is_function(command.changelist, { List(String) }, { OfSvnChangelist })
	M.changelist = command
end

--: OfSvnCheckout = { is = "svn checkout", words = List(String), places = List(Place) }
--: extends(OfSvnCheckout, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "svn checkout", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfSvnCheckout })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("svn", { "checkout" }, list)
	 end
	--: is_function(command.call, { List(OfSvnCheckout) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfSvnCheckout })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfSvnCheckout })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfSvnCheckout })
	function command.revision(value) return made({ "--revision", words.text(value) }, {  }) end
	--: is_function(command.revision, { String }, { OfSvnCheckout })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfSvnCheckout })
	function command.non_recursive() return made({ "--non-recursive" }, {}) end
	--: is_function(command.non_recursive, {  }, { OfSvnCheckout })
	function command.depth(value) return made({ "--depth", words.text(value) }, {  }) end
	--: is_function(command.depth, { String }, { OfSvnCheckout })
	function command.force() return made({ "--force" }, {}) end
	--: is_function(command.force, {  }, { OfSvnCheckout })
	function command.ignore_externals() return made({ "--ignore-externals" }, {}) end
	--: is_function(command.ignore_externals, {  }, { OfSvnCheckout })
	M.checkout = command
end

--: OfSvnCleanup = { is = "svn cleanup", words = List(String), places = List(Place) }
--: extends(OfSvnCleanup, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "svn cleanup", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfSvnCleanup })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("svn", { "cleanup" }, list)
	 end
	--: is_function(command.call, { List(OfSvnCleanup) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfSvnCleanup })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfSvnCleanup })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfSvnCleanup })
	function command.vacuum_pristines(value, value_2, value_3, value_4, value_5, value_6, value_7, value_8, value_9, value_10) return made({ "--vacuum-pristines", words.text(value), words.text(value_2), words.text(value_3), words.text(value_4), words.text(value_5), words.text(value_6), words.text(value_7), words.text(value_8), words.text(value_9), words.text(value_10) }, {  }) end
	--: is_function(command.vacuum_pristines, { String, String, String, String, String, String, String, String, String, String }, { OfSvnCleanup })
	function command.remove_unversioned() return made({ "--remove-unversioned" }, {}) end
	--: is_function(command.remove_unversioned, {  }, { OfSvnCleanup })
	function command.remove_ignored() return made({ "--remove-ignored" }, {}) end
	--: is_function(command.remove_ignored, {  }, { OfSvnCleanup })
	function command.vacuum_pristines_() return made({ "--vacuum-pristines" }, {}) end
	--: is_function(command.vacuum_pristines_, {  }, { OfSvnCleanup })
	function command.include_externals() return made({ "--include-externals" }, {}) end
	--: is_function(command.include_externals, {  }, { OfSvnCleanup })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfSvnCleanup })
	function command.diff3_cmd(value) return made({ "--diff3-cmd", words.text(value) }, {  }) end
	--: is_function(command.diff3_cmd, { String }, { OfSvnCleanup })
	M.cleanup = command
end

--: OfSvnCommit = { is = "svn commit", words = List(String), places = List(Place) }
--: extends(OfSvnCommit, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "svn commit", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfSvnCommit })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("svn", { "commit" }, list)
	 end
	--: is_function(command.call, { List(OfSvnCommit) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfSvnCommit })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfSvnCommit })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfSvnCommit })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfSvnCommit })
	function command.non_recursive() return made({ "--non-recursive" }, {}) end
	--: is_function(command.non_recursive, {  }, { OfSvnCommit })
	function command.depth(value) return made({ "--depth", words.text(value) }, {  }) end
	--: is_function(command.depth, { String }, { OfSvnCommit })
	function command.targets(value) return made({ "--targets", words.text(value) }, {  }) end
	--: is_function(command.targets, { String }, { OfSvnCommit })
	function command.no_unlock() return made({ "--no-unlock" }, {}) end
	--: is_function(command.no_unlock, {  }, { OfSvnCommit })
	function command.message(value) return made({ "--message", words.text(value) }, {  }) end
	--: is_function(command.message, { String }, { OfSvnCommit })
	function command.file(value) return made({ "--file", words.text(value) }, {  }) end
	--: is_function(command.file, { String }, { OfSvnCommit })
	function command.force_log() return made({ "--force-log" }, {}) end
	--: is_function(command.force_log, {  }, { OfSvnCommit })
	function command.editor_cmd(value) return made({ "--editor-cmd", words.text(value) }, {  }) end
	--: is_function(command.editor_cmd, { String }, { OfSvnCommit })
	function command.encoding(value) return made({ "--encoding", words.text(value) }, {  }) end
	--: is_function(command.encoding, { String }, { OfSvnCommit })
	function command.with_revprop(value) return made({ "--with-revprop", words.text(value) }, {  }) end
	--: is_function(command.with_revprop, { String }, { OfSvnCommit })
	function command.changelist(values) local list = { "--changelist" } for _, value in ipairs(values) do list[#list + 1] = words.text(value) end return made(list, {}) end
	--: is_function(command.changelist, { List(String) }, { OfSvnCommit })
	function command.keep_changelists() return made({ "--keep-changelists" }, {}) end
	--: is_function(command.keep_changelists, {  }, { OfSvnCommit })
	function command.include_externals() return made({ "--include-externals" }, {}) end
	--: is_function(command.include_externals, {  }, { OfSvnCommit })
	M.commit = command
end

--: OfSvnCopy = { is = "svn copy", words = List(String), places = List(Place) }
--: extends(OfSvnCopy, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "svn copy", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfSvnCopy })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("svn", { "copy" }, list)
	 end
	--: is_function(command.call, { List(OfSvnCopy) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfSvnCopy })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfSvnCopy })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfSvnCopy })
	function command.revision(value) return made({ "--revision", words.text(value) }, {  }) end
	--: is_function(command.revision, { String }, { OfSvnCopy })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfSvnCopy })
	function command.ignore_externals() return made({ "--ignore-externals" }, {}) end
	--: is_function(command.ignore_externals, {  }, { OfSvnCopy })
	function command.parents() return made({ "--parents" }, {}) end
	--: is_function(command.parents, {  }, { OfSvnCopy })
	function command.message(value) return made({ "--message", words.text(value) }, {  }) end
	--: is_function(command.message, { String }, { OfSvnCopy })
	function command.file(value) return made({ "--file", words.text(value) }, {  }) end
	--: is_function(command.file, { String }, { OfSvnCopy })
	function command.force_log() return made({ "--force-log" }, {}) end
	--: is_function(command.force_log, {  }, { OfSvnCopy })
	function command.editor_cmd(value) return made({ "--editor-cmd", words.text(value) }, {  }) end
	--: is_function(command.editor_cmd, { String }, { OfSvnCopy })
	function command.encoding(value) return made({ "--encoding", words.text(value) }, {  }) end
	--: is_function(command.encoding, { String }, { OfSvnCopy })
	function command.with_revprop(value) return made({ "--with-revprop", words.text(value) }, {  }) end
	--: is_function(command.with_revprop, { String }, { OfSvnCopy })
	function command.pin_externals() return made({ "--pin-externals" }, {}) end
	--: is_function(command.pin_externals, {  }, { OfSvnCopy })
	M.copy = command
end

--: OfSvnDelete = { is = "svn delete", words = List(String), places = List(Place) }
--: extends(OfSvnDelete, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "svn delete", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfSvnDelete })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("svn", { "delete" }, list)
	 end
	--: is_function(command.call, { List(OfSvnDelete) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfSvnDelete })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfSvnDelete })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfSvnDelete })
	function command.force() return made({ "--force" }, {}) end
	--: is_function(command.force, {  }, { OfSvnDelete })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfSvnDelete })
	function command.targets(value) return made({ "--targets", words.text(value) }, {  }) end
	--: is_function(command.targets, { String }, { OfSvnDelete })
	function command.message(value) return made({ "--message", words.text(value) }, {  }) end
	--: is_function(command.message, { String }, { OfSvnDelete })
	function command.file(value) return made({ "--file", words.text(value) }, {  }) end
	--: is_function(command.file, { String }, { OfSvnDelete })
	function command.force_log() return made({ "--force-log" }, {}) end
	--: is_function(command.force_log, {  }, { OfSvnDelete })
	function command.editor_cmd(value) return made({ "--editor-cmd", words.text(value) }, {  }) end
	--: is_function(command.editor_cmd, { String }, { OfSvnDelete })
	function command.encoding(value) return made({ "--encoding", words.text(value) }, {  }) end
	--: is_function(command.encoding, { String }, { OfSvnDelete })
	function command.with_revprop(value) return made({ "--with-revprop", words.text(value) }, {  }) end
	--: is_function(command.with_revprop, { String }, { OfSvnDelete })
	function command.keep_local() return made({ "--keep-local" }, {}) end
	--: is_function(command.keep_local, {  }, { OfSvnDelete })
	M.delete = command
end

--: OfSvnDiff = { is = "svn diff", words = List(String), places = List(Place) }
--: extends(OfSvnDiff, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "svn diff", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfSvnDiff })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("svn", { "diff" }, list)
	 end
	--: is_function(command.call, { List(OfSvnDiff) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfSvnDiff })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfSvnDiff })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfSvnDiff })
	function command.revision(value) return made({ "--revision", words.text(value) }, {  }) end
	--: is_function(command.revision, { String }, { OfSvnDiff })
	function command.change(value) return made({ "--change", words.text(value) }, {  }) end
	--: is_function(command.change, { String }, { OfSvnDiff })
	function command.old(value) return made({ "--old", words.text(value) }, {  }) end
	--: is_function(command.old, { String }, { OfSvnDiff })
	function command.new(value) return made({ "--new", words.text(value) }, {  }) end
	--: is_function(command.new, { String }, { OfSvnDiff })
	function command.non_recursive() return made({ "--non-recursive" }, {}) end
	--: is_function(command.non_recursive, {  }, { OfSvnDiff })
	function command.depth(value) return made({ "--depth", words.text(value) }, {  }) end
	--: is_function(command.depth, { String }, { OfSvnDiff })
	function command.diff_cmd(value) return made({ "--diff-cmd", words.text(value) }, {  }) end
	--: is_function(command.diff_cmd, { String }, { OfSvnDiff })
	function command.internal_diff() return made({ "--internal-diff" }, {}) end
	--: is_function(command.internal_diff, {  }, { OfSvnDiff })
	function command.extensions(value) return made({ "--extensions", words.text(value) }, {  }) end
	--: is_function(command.extensions, { String }, { OfSvnDiff })
	function command.unified() return made({ "--unified" }, {}) end
	--: is_function(command.unified, {  }, { OfSvnDiff })
	function command.ignore_space_change(value, value_2, value_3) return made({ "--ignore-space-change", words.text(value), words.text(value_2), words.text(value_3) }, {  }) end
	--: is_function(command.ignore_space_change, { String, String, String }, { OfSvnDiff })
	function command.ignore_all_space() return made({ "--ignore-all-space" }, {}) end
	--: is_function(command.ignore_all_space, {  }, { OfSvnDiff })
	function command.ignore_eol_style(value, value_2, value_3, value_4, value_5) return made({ "--ignore-eol-style", words.text(value), words.text(value_2), words.text(value_3), words.text(value_4), words.text(value_5) }, {  }) end
	--: is_function(command.ignore_eol_style, { String, String, String, String, String }, { OfSvnDiff })
	function command.context(value) return made({ "--context", words.text(value) }, {  }) end
	--: is_function(command.context, { String }, { OfSvnDiff })
	function command.show_c_function(value, value_2, value_3, value_4) return made({ "--show-c-function", words.text(value), words.text(value_2), words.text(value_3), words.text(value_4) }, {  }) end
	--: is_function(command.show_c_function, { String, String, String, String }, { OfSvnDiff })
	function command.no_diff_added() return made({ "--no-diff-added" }, {}) end
	--: is_function(command.no_diff_added, {  }, { OfSvnDiff })
	function command.no_diff_deleted() return made({ "--no-diff-deleted" }, {}) end
	--: is_function(command.no_diff_deleted, {  }, { OfSvnDiff })
	function command.ignore_properties() return made({ "--ignore-properties" }, {}) end
	--: is_function(command.ignore_properties, {  }, { OfSvnDiff })
	function command.properties_only() return made({ "--properties-only" }, {}) end
	--: is_function(command.properties_only, {  }, { OfSvnDiff })
	function command.show_copies_as_adds() return made({ "--show-copies-as-adds" }, {}) end
	--: is_function(command.show_copies_as_adds, {  }, { OfSvnDiff })
	function command.notice_ancestry() return made({ "--notice-ancestry" }, {}) end
	--: is_function(command.notice_ancestry, {  }, { OfSvnDiff })
	function command.summarize() return made({ "--summarize" }, {}) end
	--: is_function(command.summarize, {  }, { OfSvnDiff })
	function command.changelist(values) local list = { "--changelist" } for _, value in ipairs(values) do list[#list + 1] = words.text(value) end return made(list, {}) end
	--: is_function(command.changelist, { List(String) }, { OfSvnDiff })
	function command.force() return made({ "--force" }, {}) end
	--: is_function(command.force, {  }, { OfSvnDiff })
	function command.xml() return made({ "--xml" }, {}) end
	--: is_function(command.xml, {  }, { OfSvnDiff })
	function command.git() return made({ "--git" }, {}) end
	--: is_function(command.git, {  }, { OfSvnDiff })
	function command.patch_compatible() return made({ "--patch-compatible" }, {}) end
	--: is_function(command.patch_compatible, {  }, { OfSvnDiff })
	function command.show_copies_as_adds_() return made({ "--show-copies-as-adds" }, {}) end
	--: is_function(command.show_copies_as_adds_, {  }, { OfSvnDiff })
	function command.ignore_properties_() return made({ "--ignore-properties" }, {}) end
	--: is_function(command.ignore_properties_, {  }, { OfSvnDiff })
	M.diff = command
end

--: OfSvnExport = { is = "svn export", words = List(String), places = List(Place) }
--: extends(OfSvnExport, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "svn export", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfSvnExport })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("svn", { "export" }, list)
	 end
	--: is_function(command.call, { List(OfSvnExport) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfSvnExport })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfSvnExport })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfSvnExport })
	function command.revision(value) return made({ "--revision", words.text(value) }, {  }) end
	--: is_function(command.revision, { String }, { OfSvnExport })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfSvnExport })
	function command.non_recursive() return made({ "--non-recursive" }, {}) end
	--: is_function(command.non_recursive, {  }, { OfSvnExport })
	function command.depth(value) return made({ "--depth", words.text(value) }, {  }) end
	--: is_function(command.depth, { String }, { OfSvnExport })
	function command.force() return made({ "--force" }, {}) end
	--: is_function(command.force, {  }, { OfSvnExport })
	function command.native_eol(value) return made({ "--native-eol", words.text(value) }, {  }) end
	--: is_function(command.native_eol, { String }, { OfSvnExport })
	function command.ignore_externals() return made({ "--ignore-externals" }, {}) end
	--: is_function(command.ignore_externals, {  }, { OfSvnExport })
	function command.ignore_keywords() return made({ "--ignore-keywords" }, {}) end
	--: is_function(command.ignore_keywords, {  }, { OfSvnExport })
	M.export = command
end

--: OfSvnImport = { is = "svn import", words = List(String), places = List(Place) }
--: extends(OfSvnImport, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "svn import", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfSvnImport })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("svn", { "import" }, list)
	 end
	--: is_function(command.call, { List(OfSvnImport) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfSvnImport })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfSvnImport })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfSvnImport })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfSvnImport })
	function command.non_recursive() return made({ "--non-recursive" }, {}) end
	--: is_function(command.non_recursive, {  }, { OfSvnImport })
	function command.depth(value) return made({ "--depth", words.text(value) }, {  }) end
	--: is_function(command.depth, { String }, { OfSvnImport })
	function command.auto_props() return made({ "--auto-props" }, {}) end
	--: is_function(command.auto_props, {  }, { OfSvnImport })
	function command.force() return made({ "--force" }, {}) end
	--: is_function(command.force, {  }, { OfSvnImport })
	function command.no_auto_props() return made({ "--no-auto-props" }, {}) end
	--: is_function(command.no_auto_props, {  }, { OfSvnImport })
	function command.message(value) return made({ "--message", words.text(value) }, {  }) end
	--: is_function(command.message, { String }, { OfSvnImport })
	function command.file(value) return made({ "--file", words.text(value) }, {  }) end
	--: is_function(command.file, { String }, { OfSvnImport })
	function command.force_log() return made({ "--force-log" }, {}) end
	--: is_function(command.force_log, {  }, { OfSvnImport })
	function command.editor_cmd(value) return made({ "--editor-cmd", words.text(value) }, {  }) end
	--: is_function(command.editor_cmd, { String }, { OfSvnImport })
	function command.encoding(value) return made({ "--encoding", words.text(value) }, {  }) end
	--: is_function(command.encoding, { String }, { OfSvnImport })
	function command.with_revprop(value) return made({ "--with-revprop", words.text(value) }, {  }) end
	--: is_function(command.with_revprop, { String }, { OfSvnImport })
	function command.no_ignore() return made({ "--no-ignore" }, {}) end
	--: is_function(command.no_ignore, {  }, { OfSvnImport })
	M.import = command
end

--: OfSvnInfo = { is = "svn info", words = List(String), places = List(Place) }
--: extends(OfSvnInfo, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "svn info", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfSvnInfo })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("svn", { "info" }, list)
	 end
	--: is_function(command.call, { List(OfSvnInfo) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfSvnInfo })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfSvnInfo })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfSvnInfo })
	function command.revision(value) return made({ "--revision", words.text(value) }, {  }) end
	--: is_function(command.revision, { String }, { OfSvnInfo })
	function command.recursive() return made({ "--recursive" }, {}) end
	--: is_function(command.recursive, {  }, { OfSvnInfo })
	function command.human_readable() return made({ "--human-readable" }, {}) end
	--: is_function(command.human_readable, {  }, { OfSvnInfo })
	function command.depth(value) return made({ "--depth", words.text(value) }, {  }) end
	--: is_function(command.depth, { String }, { OfSvnInfo })
	function command.targets(value) return made({ "--targets", words.text(value) }, {  }) end
	--: is_function(command.targets, { String }, { OfSvnInfo })
	function command.incremental() return made({ "--incremental" }, {}) end
	--: is_function(command.incremental, {  }, { OfSvnInfo })
	function command.xml() return made({ "--xml" }, {}) end
	--: is_function(command.xml, {  }, { OfSvnInfo })
	function command.changelist(values) local list = { "--changelist" } for _, value in ipairs(values) do list[#list + 1] = words.text(value) end return made(list, {}) end
	--: is_function(command.changelist, { List(String) }, { OfSvnInfo })
	function command.include_externals() return made({ "--include-externals" }, {}) end
	--: is_function(command.include_externals, {  }, { OfSvnInfo })
	function command.show_item(value) return made({ "--show-item", words.text(value) }, {  }) end
	--: is_function(command.show_item, { String }, { OfSvnInfo })
	function command.no_newline() return made({ "--no-newline" }, {}) end
	--: is_function(command.no_newline, {  }, { OfSvnInfo })
	M.info = command
end

--: OfSvnList = { is = "svn list", words = List(String), places = List(Place) }
--: extends(OfSvnList, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "svn list", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfSvnList })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("svn", { "list" }, list)
	 end
	--: is_function(command.call, { List(OfSvnList) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfSvnList })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfSvnList })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfSvnList })
	function command.revision(value) return made({ "--revision", words.text(value) }, {  }) end
	--: is_function(command.revision, { String }, { OfSvnList })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfSvnList })
	function command.recursive() return made({ "--recursive" }, {}) end
	--: is_function(command.recursive, {  }, { OfSvnList })
	function command.human_readable() return made({ "--human-readable" }, {}) end
	--: is_function(command.human_readable, {  }, { OfSvnList })
	function command.depth(value) return made({ "--depth", words.text(value) }, {  }) end
	--: is_function(command.depth, { String }, { OfSvnList })
	function command.incremental() return made({ "--incremental" }, {}) end
	--: is_function(command.incremental, {  }, { OfSvnList })
	function command.xml() return made({ "--xml" }, {}) end
	--: is_function(command.xml, {  }, { OfSvnList })
	function command.include_externals() return made({ "--include-externals" }, {}) end
	--: is_function(command.include_externals, {  }, { OfSvnList })
	function command.search(value) return made({ "--search", words.text(value) }, {  }) end
	--: is_function(command.search, { String }, { OfSvnList })
	M.list = command
end

--: OfSvnLock = { is = "svn lock", words = List(String), places = List(Place) }
--: extends(OfSvnLock, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "svn lock", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfSvnLock })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("svn", { "lock" }, list)
	 end
	--: is_function(command.call, { List(OfSvnLock) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfSvnLock })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfSvnLock })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfSvnLock })
	function command.targets(value) return made({ "--targets", words.text(value) }, {  }) end
	--: is_function(command.targets, { String }, { OfSvnLock })
	function command.message(value) return made({ "--message", words.text(value) }, {  }) end
	--: is_function(command.message, { String }, { OfSvnLock })
	function command.file(value) return made({ "--file", words.text(value) }, {  }) end
	--: is_function(command.file, { String }, { OfSvnLock })
	function command.force_log() return made({ "--force-log" }, {}) end
	--: is_function(command.force_log, {  }, { OfSvnLock })
	function command.encoding(value) return made({ "--encoding", words.text(value) }, {  }) end
	--: is_function(command.encoding, { String }, { OfSvnLock })
	function command.force() return made({ "--force" }, {}) end
	--: is_function(command.force, {  }, { OfSvnLock })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfSvnLock })
	M.lock = command
end

--: OfSvnLog = { is = "svn log", words = List(String), places = List(Place) }
--: extends(OfSvnLog, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "svn log", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfSvnLog })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("svn", { "log" }, list)
	 end
	--: is_function(command.call, { List(OfSvnLog) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfSvnLog })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfSvnLog })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfSvnLog })
	function command.revision(value) return made({ "--revision", words.text(value) }, {  }) end
	--: is_function(command.revision, { String }, { OfSvnLog })
	function command.change(value) return made({ "--change", words.text(value) }, {  }) end
	--: is_function(command.change, { String }, { OfSvnLog })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfSvnLog })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfSvnLog })
	function command.use_merge_history() return made({ "--use-merge-history" }, {}) end
	--: is_function(command.use_merge_history, {  }, { OfSvnLog })
	function command.targets(value) return made({ "--targets", words.text(value) }, {  }) end
	--: is_function(command.targets, { String }, { OfSvnLog })
	function command.stop_on_copy() return made({ "--stop-on-copy" }, {}) end
	--: is_function(command.stop_on_copy, {  }, { OfSvnLog })
	function command.incremental() return made({ "--incremental" }, {}) end
	--: is_function(command.incremental, {  }, { OfSvnLog })
	function command.xml() return made({ "--xml" }, {}) end
	--: is_function(command.xml, {  }, { OfSvnLog })
	function command.limit(value) return made({ "--limit", words.text(value) }, {  }) end
	--: is_function(command.limit, { String }, { OfSvnLog })
	function command.with_all_revprops() return made({ "--with-all-revprops" }, {}) end
	--: is_function(command.with_all_revprops, {  }, { OfSvnLog })
	function command.with_no_revprops() return made({ "--with-no-revprops" }, {}) end
	--: is_function(command.with_no_revprops, {  }, { OfSvnLog })
	function command.with_revprop(value) return made({ "--with-revprop", words.text(value) }, {  }) end
	--: is_function(command.with_revprop, { String }, { OfSvnLog })
	function command.depth(value) return made({ "--depth", words.text(value) }, {  }) end
	--: is_function(command.depth, { String }, { OfSvnLog })
	function command.diff() return made({ "--diff" }, {}) end
	--: is_function(command.diff, {  }, { OfSvnLog })
	function command.diff_cmd(value) return made({ "--diff-cmd", words.text(value) }, {  }) end
	--: is_function(command.diff_cmd, { String }, { OfSvnLog })
	function command.internal_diff() return made({ "--internal-diff" }, {}) end
	--: is_function(command.internal_diff, {  }, { OfSvnLog })
	function command.extensions(value) return made({ "--extensions", words.text(value) }, {  }) end
	--: is_function(command.extensions, { String }, { OfSvnLog })
	function command.unified() return made({ "--unified" }, {}) end
	--: is_function(command.unified, {  }, { OfSvnLog })
	function command.ignore_space_change(value, value_2, value_3) return made({ "--ignore-space-change", words.text(value), words.text(value_2), words.text(value_3) }, {  }) end
	--: is_function(command.ignore_space_change, { String, String, String }, { OfSvnLog })
	function command.ignore_all_space() return made({ "--ignore-all-space" }, {}) end
	--: is_function(command.ignore_all_space, {  }, { OfSvnLog })
	function command.ignore_eol_style(value, value_2, value_3, value_4, value_5) return made({ "--ignore-eol-style", words.text(value), words.text(value_2), words.text(value_3), words.text(value_4), words.text(value_5) }, {  }) end
	--: is_function(command.ignore_eol_style, { String, String, String, String, String }, { OfSvnLog })
	function command.context(value) return made({ "--context", words.text(value) }, {  }) end
	--: is_function(command.context, { String }, { OfSvnLog })
	function command.show_c_function(value, value_2, value_3, value_4) return made({ "--show-c-function", words.text(value), words.text(value_2), words.text(value_3), words.text(value_4) }, {  }) end
	--: is_function(command.show_c_function, { String, String, String, String }, { OfSvnLog })
	function command.search(value) return made({ "--search", words.text(value) }, {  }) end
	--: is_function(command.search, { String }, { OfSvnLog })
	function command.search_and(value) return made({ "--search-and", words.text(value) }, {  }) end
	--: is_function(command.search_and, { String }, { OfSvnLog })
	M.log = command
end

--: OfSvnMerge = { is = "svn merge", words = List(String), places = List(Place) }
--: extends(OfSvnMerge, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "svn merge", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfSvnMerge })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("svn", { "merge" }, list)
	 end
	--: is_function(command.call, { List(OfSvnMerge) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfSvnMerge })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfSvnMerge })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfSvnMerge })
	function command.revision(value) return made({ "--revision", words.text(value) }, {  }) end
	--: is_function(command.revision, { String }, { OfSvnMerge })
	function command.change(value) return made({ "--change", words.text(value) }, {  }) end
	--: is_function(command.change, { String }, { OfSvnMerge })
	function command.non_recursive() return made({ "--non-recursive" }, {}) end
	--: is_function(command.non_recursive, {  }, { OfSvnMerge })
	function command.depth(value) return made({ "--depth", words.text(value) }, {  }) end
	--: is_function(command.depth, { String }, { OfSvnMerge })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfSvnMerge })
	function command.force() return made({ "--force" }, {}) end
	--: is_function(command.force, {  }, { OfSvnMerge })
	function command.dry_run() return made({ "--dry-run" }, {}) end
	--: is_function(command.dry_run, {  }, { OfSvnMerge })
	function command.diff3_cmd(value) return made({ "--diff3-cmd", words.text(value) }, {  }) end
	--: is_function(command.diff3_cmd, { String }, { OfSvnMerge })
	function command.record_only() return made({ "--record-only" }, {}) end
	--: is_function(command.record_only, {  }, { OfSvnMerge })
	function command.extensions(value) return made({ "--extensions", words.text(value) }, {  }) end
	--: is_function(command.extensions, { String }, { OfSvnMerge })
	function command.unified() return made({ "--unified" }, {}) end
	--: is_function(command.unified, {  }, { OfSvnMerge })
	function command.ignore_space_change(value, value_2, value_3) return made({ "--ignore-space-change", words.text(value), words.text(value_2), words.text(value_3) }, {  }) end
	--: is_function(command.ignore_space_change, { String, String, String }, { OfSvnMerge })
	function command.ignore_all_space() return made({ "--ignore-all-space" }, {}) end
	--: is_function(command.ignore_all_space, {  }, { OfSvnMerge })
	function command.ignore_eol_style(value, value_2, value_3, value_4, value_5) return made({ "--ignore-eol-style", words.text(value), words.text(value_2), words.text(value_3), words.text(value_4), words.text(value_5) }, {  }) end
	--: is_function(command.ignore_eol_style, { String, String, String, String, String }, { OfSvnMerge })
	function command.context(value) return made({ "--context", words.text(value) }, {  }) end
	--: is_function(command.context, { String }, { OfSvnMerge })
	function command.show_c_function(value, value_2, value_3, value_4) return made({ "--show-c-function", words.text(value), words.text(value_2), words.text(value_3), words.text(value_4) }, {  }) end
	--: is_function(command.show_c_function, { String, String, String, String }, { OfSvnMerge })
	function command.ignore_ancestry() return made({ "--ignore-ancestry" }, {}) end
	--: is_function(command.ignore_ancestry, {  }, { OfSvnMerge })
	function command.accept(value) return made({ "--accept", words.text(value) }, {  }) end
	--: is_function(command.accept, { String }, { OfSvnMerge })
	function command.reintegrate() return made({ "--reintegrate" }, {}) end
	--: is_function(command.reintegrate, {  }, { OfSvnMerge })
	function command.allow_mixed_revisions() return made({ "--allow-mixed-revisions" }, {}) end
	--: is_function(command.allow_mixed_revisions, {  }, { OfSvnMerge })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfSvnMerge })
	M.merge = command
end

--: OfSvnMergeinfo = { is = "svn mergeinfo", words = List(String), places = List(Place) }
--: extends(OfSvnMergeinfo, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "svn mergeinfo", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfSvnMergeinfo })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("svn", { "mergeinfo" }, list)
	 end
	--: is_function(command.call, { List(OfSvnMergeinfo) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfSvnMergeinfo })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfSvnMergeinfo })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfSvnMergeinfo })
	function command.revision(value) return made({ "--revision", words.text(value) }, {  }) end
	--: is_function(command.revision, { String }, { OfSvnMergeinfo })
	function command.recursive() return made({ "--recursive" }, {}) end
	--: is_function(command.recursive, {  }, { OfSvnMergeinfo })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfSvnMergeinfo })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfSvnMergeinfo })
	function command.depth(value) return made({ "--depth", words.text(value) }, {  }) end
	--: is_function(command.depth, { String }, { OfSvnMergeinfo })
	function command.show_revs(value) return made({ "--show-revs", words.text(value) }, {  }) end
	--: is_function(command.show_revs, { String }, { OfSvnMergeinfo })
	function command.log() return made({ "--log" }, {}) end
	--: is_function(command.log, {  }, { OfSvnMergeinfo })
	function command.incremental() return made({ "--incremental" }, {}) end
	--: is_function(command.incremental, {  }, { OfSvnMergeinfo })
	M.mergeinfo = command
end

--: OfSvnMkdir = { is = "svn mkdir", words = List(String), places = List(Place) }
--: extends(OfSvnMkdir, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "svn mkdir", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfSvnMkdir })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("svn", { "mkdir" }, list)
	 end
	--: is_function(command.call, { List(OfSvnMkdir) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfSvnMkdir })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfSvnMkdir })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfSvnMkdir })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfSvnMkdir })
	function command.parents() return made({ "--parents" }, {}) end
	--: is_function(command.parents, {  }, { OfSvnMkdir })
	function command.message(value) return made({ "--message", words.text(value) }, {  }) end
	--: is_function(command.message, { String }, { OfSvnMkdir })
	function command.file(value) return made({ "--file", words.text(value) }, {  }) end
	--: is_function(command.file, { String }, { OfSvnMkdir })
	function command.force_log() return made({ "--force-log" }, {}) end
	--: is_function(command.force_log, {  }, { OfSvnMkdir })
	function command.editor_cmd(value) return made({ "--editor-cmd", words.text(value) }, {  }) end
	--: is_function(command.editor_cmd, { String }, { OfSvnMkdir })
	function command.encoding(value) return made({ "--encoding", words.text(value) }, {  }) end
	--: is_function(command.encoding, { String }, { OfSvnMkdir })
	function command.with_revprop(value) return made({ "--with-revprop", words.text(value) }, {  }) end
	--: is_function(command.with_revprop, { String }, { OfSvnMkdir })
	M.mkdir = command
end

--: OfSvnMove = { is = "svn move", words = List(String), places = List(Place) }
--: extends(OfSvnMove, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "svn move", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfSvnMove })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("svn", { "move" }, list)
	 end
	--: is_function(command.call, { List(OfSvnMove) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfSvnMove })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfSvnMove })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfSvnMove })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfSvnMove })
	function command.force() return made({ "--force" }, {}) end
	--: is_function(command.force, {  }, { OfSvnMove })
	function command.parents() return made({ "--parents" }, {}) end
	--: is_function(command.parents, {  }, { OfSvnMove })
	function command.allow_mixed_revisions() return made({ "--allow-mixed-revisions" }, {}) end
	--: is_function(command.allow_mixed_revisions, {  }, { OfSvnMove })
	function command.message(value) return made({ "--message", words.text(value) }, {  }) end
	--: is_function(command.message, { String }, { OfSvnMove })
	function command.file(value) return made({ "--file", words.text(value) }, {  }) end
	--: is_function(command.file, { String }, { OfSvnMove })
	function command.force_log() return made({ "--force-log" }, {}) end
	--: is_function(command.force_log, {  }, { OfSvnMove })
	function command.editor_cmd(value) return made({ "--editor-cmd", words.text(value) }, {  }) end
	--: is_function(command.editor_cmd, { String }, { OfSvnMove })
	function command.encoding(value) return made({ "--encoding", words.text(value) }, {  }) end
	--: is_function(command.encoding, { String }, { OfSvnMove })
	function command.with_revprop(value) return made({ "--with-revprop", words.text(value) }, {  }) end
	--: is_function(command.with_revprop, { String }, { OfSvnMove })
	function command.revision(value) return made({ "--revision", words.text(value) }, {  }) end
	--: is_function(command.revision, { String }, { OfSvnMove })
	M.move = command
end

--: OfSvnPatch = { is = "svn patch", words = List(String), places = List(Place) }
--: extends(OfSvnPatch, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "svn patch", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfSvnPatch })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("svn", { "patch" }, list)
	 end
	--: is_function(command.call, { List(OfSvnPatch) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfSvnPatch })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfSvnPatch })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfSvnPatch })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfSvnPatch })
	function command.dry_run() return made({ "--dry-run" }, {}) end
	--: is_function(command.dry_run, {  }, { OfSvnPatch })
	function command.strip(value) return made({ "--strip", words.text(value) }, {  }) end
	--: is_function(command.strip, { String }, { OfSvnPatch })
	function command.reverse_diff() return made({ "--reverse-diff" }, {}) end
	--: is_function(command.reverse_diff, {  }, { OfSvnPatch })
	function command.ignore_whitespace() return made({ "--ignore-whitespace" }, {}) end
	--: is_function(command.ignore_whitespace, {  }, { OfSvnPatch })
	M.patch = command
end

--: OfSvnPropdel = { is = "svn propdel", words = List(String), places = List(Place) }
--: extends(OfSvnPropdel, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "svn propdel", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfSvnPropdel })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("svn", { "propdel" }, list)
	 end
	--: is_function(command.call, { List(OfSvnPropdel) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfSvnPropdel })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfSvnPropdel })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfSvnPropdel })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfSvnPropdel })
	function command.recursive() return made({ "--recursive" }, {}) end
	--: is_function(command.recursive, {  }, { OfSvnPropdel })
	function command.depth(value) return made({ "--depth", words.text(value) }, {  }) end
	--: is_function(command.depth, { String }, { OfSvnPropdel })
	function command.revision(value) return made({ "--revision", words.text(value) }, {  }) end
	--: is_function(command.revision, { String }, { OfSvnPropdel })
	function command.revprop() return made({ "--revprop" }, {}) end
	--: is_function(command.revprop, {  }, { OfSvnPropdel })
	function command.changelist(values) local list = { "--changelist" } for _, value in ipairs(values) do list[#list + 1] = words.text(value) end return made(list, {}) end
	--: is_function(command.changelist, { List(String) }, { OfSvnPropdel })
	M.propdel = command
end

--: OfSvnPropedit = { is = "svn propedit", words = List(String), places = List(Place) }
--: extends(OfSvnPropedit, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "svn propedit", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfSvnPropedit })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("svn", { "propedit" }, list)
	 end
	--: is_function(command.call, { List(OfSvnPropedit) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfSvnPropedit })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfSvnPropedit })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfSvnPropedit })
	function command.revision(value) return made({ "--revision", words.text(value) }, {  }) end
	--: is_function(command.revision, { String }, { OfSvnPropedit })
	function command.revprop() return made({ "--revprop" }, {}) end
	--: is_function(command.revprop, {  }, { OfSvnPropedit })
	function command.message(value) return made({ "--message", words.text(value) }, {  }) end
	--: is_function(command.message, { String }, { OfSvnPropedit })
	function command.file(value) return made({ "--file", words.text(value) }, {  }) end
	--: is_function(command.file, { String }, { OfSvnPropedit })
	function command.force_log() return made({ "--force-log" }, {}) end
	--: is_function(command.force_log, {  }, { OfSvnPropedit })
	function command.editor_cmd(value) return made({ "--editor-cmd", words.text(value) }, {  }) end
	--: is_function(command.editor_cmd, { String }, { OfSvnPropedit })
	function command.encoding(value) return made({ "--encoding", words.text(value) }, {  }) end
	--: is_function(command.encoding, { String }, { OfSvnPropedit })
	function command.with_revprop(value) return made({ "--with-revprop", words.text(value) }, {  }) end
	--: is_function(command.with_revprop, { String }, { OfSvnPropedit })
	function command.force() return made({ "--force" }, {}) end
	--: is_function(command.force, {  }, { OfSvnPropedit })
	M.propedit = command
end

--: OfSvnPropget = { is = "svn propget", words = List(String), places = List(Place) }
--: extends(OfSvnPropget, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "svn propget", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfSvnPropget })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("svn", { "propget" }, list)
	 end
	--: is_function(command.call, { List(OfSvnPropget) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfSvnPropget })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfSvnPropget })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfSvnPropget })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfSvnPropget })
	function command.recursive() return made({ "--recursive" }, {}) end
	--: is_function(command.recursive, {  }, { OfSvnPropget })
	function command.depth(value) return made({ "--depth", words.text(value) }, {  }) end
	--: is_function(command.depth, { String }, { OfSvnPropget })
	function command.revision(value) return made({ "--revision", words.text(value) }, {  }) end
	--: is_function(command.revision, { String }, { OfSvnPropget })
	function command.revprop() return made({ "--revprop" }, {}) end
	--: is_function(command.revprop, {  }, { OfSvnPropget })
	function command.strict() return made({ "--strict" }, {}) end
	--: is_function(command.strict, {  }, { OfSvnPropget })
	function command.no_newline() return made({ "--no-newline" }, {}) end
	--: is_function(command.no_newline, {  }, { OfSvnPropget })
	function command.xml() return made({ "--xml" }, {}) end
	--: is_function(command.xml, {  }, { OfSvnPropget })
	function command.changelist(values) local list = { "--changelist" } for _, value in ipairs(values) do list[#list + 1] = words.text(value) end return made(list, {}) end
	--: is_function(command.changelist, { List(String) }, { OfSvnPropget })
	function command.show_inherited_props() return made({ "--show-inherited-props" }, {}) end
	--: is_function(command.show_inherited_props, {  }, { OfSvnPropget })
	M.propget = command
end

--: OfSvnProplist = { is = "svn proplist", words = List(String), places = List(Place) }
--: extends(OfSvnProplist, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "svn proplist", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfSvnProplist })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("svn", { "proplist" }, list)
	 end
	--: is_function(command.call, { List(OfSvnProplist) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfSvnProplist })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfSvnProplist })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfSvnProplist })
	function command.verbose(value) return made({ "--verbose" .. words.text(value) }, {  }) end
	--: is_function(command.verbose, { String }, { OfSvnProplist })
	function command.verbose_() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose_, {  }, { OfSvnProplist })
	function command.recursive() return made({ "--recursive" }, {}) end
	--: is_function(command.recursive, {  }, { OfSvnProplist })
	function command.depth(value) return made({ "--depth", words.text(value) }, {  }) end
	--: is_function(command.depth, { String }, { OfSvnProplist })
	function command.revision(value) return made({ "--revision", words.text(value) }, {  }) end
	--: is_function(command.revision, { String }, { OfSvnProplist })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfSvnProplist })
	function command.revprop() return made({ "--revprop" }, {}) end
	--: is_function(command.revprop, {  }, { OfSvnProplist })
	function command.xml() return made({ "--xml" }, {}) end
	--: is_function(command.xml, {  }, { OfSvnProplist })
	function command.changelist(values) local list = { "--changelist" } for _, value in ipairs(values) do list[#list + 1] = words.text(value) end return made(list, {}) end
	--: is_function(command.changelist, { List(String) }, { OfSvnProplist })
	function command.show_inherited_props() return made({ "--show-inherited-props" }, {}) end
	--: is_function(command.show_inherited_props, {  }, { OfSvnProplist })
	M.proplist = command
end

--: OfSvnPropset = { is = "svn propset", words = List(String), places = List(Place) }
--: extends(OfSvnPropset, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "svn propset", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfSvnPropset })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("svn", { "propset" }, list)
	 end
	--: is_function(command.call, { List(OfSvnPropset) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfSvnPropset })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfSvnPropset })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfSvnPropset })
	function command.r25() return made({ "-r25" }, {}) end
	--: is_function(command.r25, {  }, { OfSvnPropset })
	function command.file(value) return made({ "--file", words.text(value) }, {  }) end
	--: is_function(command.file, { String }, { OfSvnPropset })
	function command.encoding(value) return made({ "--encoding", words.text(value) }, {  }) end
	--: is_function(command.encoding, { String }, { OfSvnPropset })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfSvnPropset })
	function command.revision(value) return made({ "--revision", words.text(value) }, {  }) end
	--: is_function(command.revision, { String }, { OfSvnPropset })
	function command.targets(value) return made({ "--targets", words.text(value) }, {  }) end
	--: is_function(command.targets, { String }, { OfSvnPropset })
	function command.recursive() return made({ "--recursive" }, {}) end
	--: is_function(command.recursive, {  }, { OfSvnPropset })
	function command.depth(value) return made({ "--depth", words.text(value) }, {  }) end
	--: is_function(command.depth, { String }, { OfSvnPropset })
	function command.revprop() return made({ "--revprop" }, {}) end
	--: is_function(command.revprop, {  }, { OfSvnPropset })
	function command.force() return made({ "--force" }, {}) end
	--: is_function(command.force, {  }, { OfSvnPropset })
	function command.changelist(values) local list = { "--changelist" } for _, value in ipairs(values) do list[#list + 1] = words.text(value) end return made(list, {}) end
	--: is_function(command.changelist, { List(String) }, { OfSvnPropset })
	M.propset = command
end

--: OfSvnRelocate = { is = "svn relocate", words = List(String), places = List(Place) }
--: extends(OfSvnRelocate, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "svn relocate", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfSvnRelocate })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("svn", { "relocate" }, list)
	 end
	--: is_function(command.call, { List(OfSvnRelocate) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfSvnRelocate })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfSvnRelocate })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfSvnRelocate })
	function command.ignore_externals() return made({ "--ignore-externals" }, {}) end
	--: is_function(command.ignore_externals, {  }, { OfSvnRelocate })
	M.relocate = command
end

--: OfSvnResolve = { is = "svn resolve", words = List(String), places = List(Place) }
--: extends(OfSvnResolve, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "svn resolve", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfSvnResolve })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("svn", { "resolve" }, list)
	 end
	--: is_function(command.call, { List(OfSvnResolve) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfSvnResolve })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfSvnResolve })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfSvnResolve })
	function command.targets(value) return made({ "--targets", words.text(value) }, {  }) end
	--: is_function(command.targets, { String }, { OfSvnResolve })
	function command.recursive() return made({ "--recursive" }, {}) end
	--: is_function(command.recursive, {  }, { OfSvnResolve })
	function command.depth(value) return made({ "--depth", words.text(value) }, {  }) end
	--: is_function(command.depth, { String }, { OfSvnResolve })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfSvnResolve })
	function command.accept(value) return made({ "--accept", words.text(value) }, {  }) end
	--: is_function(command.accept, { String }, { OfSvnResolve })
	M.resolve = command
end

--: OfSvnResolved = { is = "svn resolved", words = List(String), places = List(Place) }
--: extends(OfSvnResolved, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "svn resolved", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfSvnResolved })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("svn", { "resolved" }, list)
	 end
	--: is_function(command.call, { List(OfSvnResolved) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfSvnResolved })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfSvnResolved })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfSvnResolved })
	function command.targets(value) return made({ "--targets", words.text(value) }, {  }) end
	--: is_function(command.targets, { String }, { OfSvnResolved })
	function command.recursive() return made({ "--recursive" }, {}) end
	--: is_function(command.recursive, {  }, { OfSvnResolved })
	function command.depth(value) return made({ "--depth", words.text(value) }, {  }) end
	--: is_function(command.depth, { String }, { OfSvnResolved })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfSvnResolved })
	M.resolved = command
end

--: OfSvnRevert = { is = "svn revert", words = List(String), places = List(Place) }
--: extends(OfSvnRevert, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "svn revert", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfSvnRevert })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("svn", { "revert" }, list)
	 end
	--: is_function(command.call, { List(OfSvnRevert) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfSvnRevert })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfSvnRevert })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfSvnRevert })
	function command.targets(value) return made({ "--targets", words.text(value) }, {  }) end
	--: is_function(command.targets, { String }, { OfSvnRevert })
	function command.recursive() return made({ "--recursive" }, {}) end
	--: is_function(command.recursive, {  }, { OfSvnRevert })
	function command.depth(value) return made({ "--depth", words.text(value) }, {  }) end
	--: is_function(command.depth, { String }, { OfSvnRevert })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfSvnRevert })
	function command.changelist(values) local list = { "--changelist" } for _, value in ipairs(values) do list[#list + 1] = words.text(value) end return made(list, {}) end
	--: is_function(command.changelist, { List(String) }, { OfSvnRevert })
	function command.remove_added() return made({ "--remove-added" }, {}) end
	--: is_function(command.remove_added, {  }, { OfSvnRevert })
	M.revert = command
end

--: OfSvnStatus = { is = "svn status", words = List(String), places = List(Place) }
--: extends(OfSvnStatus, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "svn status", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfSvnStatus })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("svn", { "status" }, list)
	 end
	--: is_function(command.call, { List(OfSvnStatus) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfSvnStatus })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfSvnStatus })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfSvnStatus })
	function command.show_updates() return made({ "--show-updates" }, {}) end
	--: is_function(command.show_updates, {  }, { OfSvnStatus })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfSvnStatus })
	function command.non_recursive() return made({ "--non-recursive" }, {}) end
	--: is_function(command.non_recursive, {  }, { OfSvnStatus })
	function command.depth(value) return made({ "--depth", words.text(value) }, {  }) end
	--: is_function(command.depth, { String }, { OfSvnStatus })
	function command.revision(value) return made({ "--revision", words.text(value) }, {  }) end
	--: is_function(command.revision, { String }, { OfSvnStatus })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfSvnStatus })
	function command.no_ignore() return made({ "--no-ignore" }, {}) end
	--: is_function(command.no_ignore, {  }, { OfSvnStatus })
	function command.incremental() return made({ "--incremental" }, {}) end
	--: is_function(command.incremental, {  }, { OfSvnStatus })
	function command.xml() return made({ "--xml" }, {}) end
	--: is_function(command.xml, {  }, { OfSvnStatus })
	function command.ignore_externals() return made({ "--ignore-externals" }, {}) end
	--: is_function(command.ignore_externals, {  }, { OfSvnStatus })
	function command.changelist(values) local list = { "--changelist" } for _, value in ipairs(values) do list[#list + 1] = words.text(value) end return made(list, {}) end
	--: is_function(command.changelist, { List(String) }, { OfSvnStatus })
	M.status = command
end

--: OfSvnSwitch = { is = "svn switch", words = List(String), places = List(Place) }
--: extends(OfSvnSwitch, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "svn switch", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfSvnSwitch })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("svn", { "switch" }, list)
	 end
	--: is_function(command.call, { List(OfSvnSwitch) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfSvnSwitch })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfSvnSwitch })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfSvnSwitch })
	function command.revision(value) return made({ "--revision", words.text(value) }, {  }) end
	--: is_function(command.revision, { String }, { OfSvnSwitch })
	function command.non_recursive() return made({ "--non-recursive" }, {}) end
	--: is_function(command.non_recursive, {  }, { OfSvnSwitch })
	function command.depth(value) return made({ "--depth", words.text(value) }, {  }) end
	--: is_function(command.depth, { String }, { OfSvnSwitch })
	function command.set_depth(value) return made({ "--set-depth", words.text(value) }, {  }) end
	--: is_function(command.set_depth, { String }, { OfSvnSwitch })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfSvnSwitch })
	function command.diff3_cmd(value) return made({ "--diff3-cmd", words.text(value) }, {  }) end
	--: is_function(command.diff3_cmd, { String }, { OfSvnSwitch })
	function command.ignore_externals() return made({ "--ignore-externals" }, {}) end
	--: is_function(command.ignore_externals, {  }, { OfSvnSwitch })
	function command.ignore_ancestry() return made({ "--ignore-ancestry" }, {}) end
	--: is_function(command.ignore_ancestry, {  }, { OfSvnSwitch })
	function command.force() return made({ "--force" }, {}) end
	--: is_function(command.force, {  }, { OfSvnSwitch })
	function command.accept(value) return made({ "--accept", words.text(value) }, {  }) end
	--: is_function(command.accept, { String }, { OfSvnSwitch })
	function command.relocate() return made({ "--relocate" }, {}) end
	--: is_function(command.relocate, {  }, { OfSvnSwitch })
	M.switch = command
end

--: OfSvnUnlock = { is = "svn unlock", words = List(String), places = List(Place) }
--: extends(OfSvnUnlock, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "svn unlock", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfSvnUnlock })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("svn", { "unlock" }, list)
	 end
	--: is_function(command.call, { List(OfSvnUnlock) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfSvnUnlock })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfSvnUnlock })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfSvnUnlock })
	function command.targets(value) return made({ "--targets", words.text(value) }, {  }) end
	--: is_function(command.targets, { String }, { OfSvnUnlock })
	function command.force() return made({ "--force" }, {}) end
	--: is_function(command.force, {  }, { OfSvnUnlock })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfSvnUnlock })
	M.unlock = command
end

--: OfSvnUpdate = { is = "svn update", words = List(String), places = List(Place) }
--: extends(OfSvnUpdate, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "svn update", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfSvnUpdate })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("svn", { "update" }, list)
	 end
	--: is_function(command.call, { List(OfSvnUpdate) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfSvnUpdate })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfSvnUpdate })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfSvnUpdate })
	function command.revision(value) return made({ "--revision", words.text(value) }, {  }) end
	--: is_function(command.revision, { String }, { OfSvnUpdate })
	function command.non_recursive() return made({ "--non-recursive" }, {}) end
	--: is_function(command.non_recursive, {  }, { OfSvnUpdate })
	function command.depth(value) return made({ "--depth", words.text(value) }, {  }) end
	--: is_function(command.depth, { String }, { OfSvnUpdate })
	function command.set_depth(value) return made({ "--set-depth", words.text(value) }, {  }) end
	--: is_function(command.set_depth, { String }, { OfSvnUpdate })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfSvnUpdate })
	function command.diff3_cmd(value) return made({ "--diff3-cmd", words.text(value) }, {  }) end
	--: is_function(command.diff3_cmd, { String }, { OfSvnUpdate })
	function command.force() return made({ "--force" }, {}) end
	--: is_function(command.force, {  }, { OfSvnUpdate })
	function command.ignore_externals() return made({ "--ignore-externals" }, {}) end
	--: is_function(command.ignore_externals, {  }, { OfSvnUpdate })
	function command.changelist(values) local list = { "--changelist" } for _, value in ipairs(values) do list[#list + 1] = words.text(value) end return made(list, {}) end
	--: is_function(command.changelist, { List(String) }, { OfSvnUpdate })
	function command.editor_cmd(value) return made({ "--editor-cmd", words.text(value) }, {  }) end
	--: is_function(command.editor_cmd, { String }, { OfSvnUpdate })
	function command.accept(value) return made({ "--accept", words.text(value) }, {  }) end
	--: is_function(command.accept, { String }, { OfSvnUpdate })
	function command.parents() return made({ "--parents" }, {}) end
	--: is_function(command.parents, {  }, { OfSvnUpdate })
	function command.adds_as_modification() return made({ "--adds-as-modification" }, {}) end
	--: is_function(command.adds_as_modification, {  }, { OfSvnUpdate })
	M.update = command
end

--: OfSvnUpgrade = { is = "svn upgrade", words = List(String), places = List(Place) }
--: extends(OfSvnUpgrade, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "svn upgrade", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfSvnUpgrade })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("svn", { "upgrade" }, list)
	 end
	--: is_function(command.call, { List(OfSvnUpgrade) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfSvnUpgrade })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfSvnUpgrade })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfSvnUpgrade })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfSvnUpgrade })
	M.upgrade = command
end

return M
