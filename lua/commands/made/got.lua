-- Made by lua/commands/from_manuals/typed.lua from got.1. Change that or its sources, not this.
local words = require("commands.words")
local places = require("commands.places")

--: local Place = places.Place
--: local Call = words.Call
local M = {}

--: OfGot = { is = "got", words = List(String), places = List(Place) }
--: extends(OfGot, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "got", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGot })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("got", {  }, list)
	 end
	--: is_function(command.call, { List(OfGot) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGot })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGot })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGot })
	function command.h() return made({ "-h" }, {}) end
	--: is_function(command.h, {  }, { OfGot })
	function command.version() return made({ "--version" }, {}) end
	--: is_function(command.version, {  }, { OfGot })
	M.itself = command
end

--: OfGotAdd = { is = "got add", words = List(String), places = List(Place) }
--: extends(OfGotAdd, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "got add", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGotAdd })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("got", { "add" }, list)
	 end
	--: is_function(command.call, { List(OfGotAdd) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGotAdd })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGotAdd })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGotAdd })
	function command.I() return made({ "-I" }, {}) end
	--: is_function(command.I, {  }, { OfGotAdd })
	function command.R() return made({ "-R" }, {}) end
	--: is_function(command.R, {  }, { OfGotAdd })
	M.add = command
end

--: OfGotBackout = { is = "got backout", words = List(String), places = List(Place) }
--: extends(OfGotBackout, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "got backout", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGotBackout })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("got", { "backout" }, list)
	 end
	--: is_function(command.call, { List(OfGotBackout) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGotBackout })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGotBackout })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGotBackout })
	function command.l() return made({ "-l" }, {}) end
	--: is_function(command.l, {  }, { OfGotBackout })
	function command.X() return made({ "-X" }, {}) end
	--: is_function(command.X, {  }, { OfGotBackout })
	M.backout = command
end

--: OfGotBlame = { is = "got blame", words = List(String), places = List(Place) }
--: extends(OfGotBlame, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "got blame", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGotBlame })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("got", { "blame" }, list)
	 end
	--: is_function(command.call, { List(OfGotBlame) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGotBlame })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGotBlame })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGotBlame })
	function command.c(value) return made({ "-c", words.text(value) }, {  }) end
	--: is_function(command.c, { String }, { OfGotBlame })
	function command.r(value) return made({ "-r", value.path }, { value }) end
	--: is_function(command.r, { Place }, { OfGotBlame })
	M.blame = command
end

--: OfGotBranch = { is = "got branch", words = List(String), places = List(Place) }
--: extends(OfGotBranch, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "got branch", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGotBranch })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("got", { "branch" }, list)
	 end
	--: is_function(command.call, { List(OfGotBranch) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGotBranch })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGotBranch })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGotBranch })
	function command.c(value) return made({ "-c", words.text(value) }, {  }) end
	--: is_function(command.c, { String }, { OfGotBranch })
	function command.d(value) return made({ "-d", words.text(value) }, {  }) end
	--: is_function(command.d, { String }, { OfGotBranch })
	function command.l() return made({ "-l" }, {}) end
	--: is_function(command.l, {  }, { OfGotBranch })
	function command.n() return made({ "-n" }, {}) end
	--: is_function(command.n, {  }, { OfGotBranch })
	function command.r(value) return made({ "-r", value.path }, { value }) end
	--: is_function(command.r, { Place }, { OfGotBranch })
	function command.t() return made({ "-t" }, {}) end
	--: is_function(command.t, {  }, { OfGotBranch })
	M.branch = command
end

--: OfGotCat = { is = "got cat", words = List(String), places = List(Place) }
--: extends(OfGotCat, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "got cat", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGotCat })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("got", { "cat" }, list)
	 end
	--: is_function(command.call, { List(OfGotCat) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGotCat })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGotCat })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGotCat })
	function command.c(value) return made({ "-c", words.text(value) }, {  }) end
	--: is_function(command.c, { String }, { OfGotCat })
	function command.P() return made({ "-P" }, {}) end
	--: is_function(command.P, {  }, { OfGotCat })
	function command.r(value) return made({ "-r", value.path }, { value }) end
	--: is_function(command.r, { Place }, { OfGotCat })
	M.cat = command
end

--: OfGotCheckout = { is = "got checkout", words = List(String), places = List(Place) }
--: extends(OfGotCheckout, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "got checkout", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGotCheckout })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("got", { "checkout" }, list)
	 end
	--: is_function(command.call, { List(OfGotCheckout) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGotCheckout })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGotCheckout })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGotCheckout })
	function command.b(value) return made({ "-b", words.text(value) }, {  }) end
	--: is_function(command.b, { String }, { OfGotCheckout })
	function command.c(value) return made({ "-c", words.text(value) }, {  }) end
	--: is_function(command.c, { String }, { OfGotCheckout })
	function command.E() return made({ "-E" }, {}) end
	--: is_function(command.E, {  }, { OfGotCheckout })
	function command.p(value) return made({ "-p", words.text(value) }, {  }) end
	--: is_function(command.p, { String }, { OfGotCheckout })
	function command.q() return made({ "-q" }, {}) end
	--: is_function(command.q, {  }, { OfGotCheckout })
	M.checkout = command
end

--: OfGotCherrypick = { is = "got cherrypick", words = List(String), places = List(Place) }
--: extends(OfGotCherrypick, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "got cherrypick", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGotCherrypick })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("got", { "cherrypick" }, list)
	 end
	--: is_function(command.call, { List(OfGotCherrypick) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGotCherrypick })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGotCherrypick })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGotCherrypick })
	function command.l() return made({ "-l" }, {}) end
	--: is_function(command.l, {  }, { OfGotCherrypick })
	function command.X() return made({ "-X" }, {}) end
	--: is_function(command.X, {  }, { OfGotCherrypick })
	M.cherrypick = command
end

--: OfGotClone = { is = "got clone", words = List(String), places = List(Place) }
--: extends(OfGotClone, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "got clone", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGotClone })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("got", { "clone" }, list)
	 end
	--: is_function(command.call, { List(OfGotClone) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGotClone })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGotClone })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGotClone })
	function command.a() return made({ "-a" }, {}) end
	--: is_function(command.a, {  }, { OfGotClone })
	function command.b(value) return made({ "-b", words.text(value) }, {  }) end
	--: is_function(command.b, { String }, { OfGotClone })
	function command.i(value) return made({ "-i", value.path }, { value }) end
	--: is_function(command.i, { Place }, { OfGotClone })
	function command.J(value) return made({ "-J", words.text(value) }, {  }) end
	--: is_function(command.J, { String }, { OfGotClone })
	function command.l() return made({ "-l" }, {}) end
	--: is_function(command.l, {  }, { OfGotClone })
	function command.m() return made({ "-m" }, {}) end
	--: is_function(command.m, {  }, { OfGotClone })
	function command.q() return made({ "-q" }, {}) end
	--: is_function(command.q, {  }, { OfGotClone })
	function command.R(value) return made({ "-R", words.text(value) }, {  }) end
	--: is_function(command.R, { String }, { OfGotClone })
	function command.v() return made({ "-v" }, {}) end
	--: is_function(command.v, {  }, { OfGotClone })
	M.clone = command
end

--: OfGotCommit = { is = "got commit", words = List(String), places = List(Place) }
--: extends(OfGotCommit, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "got commit", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGotCommit })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("got", { "commit" }, list)
	 end
	--: is_function(command.call, { List(OfGotCommit) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGotCommit })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGotCommit })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGotCommit })
	function command.A(value) return made({ "-A", words.text(value) }, {  }) end
	--: is_function(command.A, { String }, { OfGotCommit })
	function command.C() return made({ "-C" }, {}) end
	--: is_function(command.C, {  }, { OfGotCommit })
	function command.F(value) return made({ "-F", value.path }, { value }) end
	--: is_function(command.F, { Place }, { OfGotCommit })
	function command.m(value) return made({ "-m", words.text(value) }, {  }) end
	--: is_function(command.m, { String }, { OfGotCommit })
	function command.N() return made({ "-N" }, {}) end
	--: is_function(command.N, {  }, { OfGotCommit })
	function command.n() return made({ "-n" }, {}) end
	--: is_function(command.n, {  }, { OfGotCommit })
	function command.S() return made({ "-S" }, {}) end
	--: is_function(command.S, {  }, { OfGotCommit })
	M.commit = command
end

--: OfGotDiff = { is = "got diff", words = List(String), places = List(Place) }
--: extends(OfGotDiff, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "got diff", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGotDiff })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("got", { "diff" }, list)
	 end
	--: is_function(command.call, { List(OfGotDiff) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGotDiff })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGotDiff })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGotDiff })
	function command.a() return made({ "-a" }, {}) end
	--: is_function(command.a, {  }, { OfGotDiff })
	function command.C(value) return made({ "-C", words.number(value) }, {  }) end
	--: is_function(command.C, { Number }, { OfGotDiff })
	function command.c(value) return made({ "-c", words.text(value) }, {  }) end
	--: is_function(command.c, { String }, { OfGotDiff })
	function command.d() return made({ "-d" }, {}) end
	--: is_function(command.d, {  }, { OfGotDiff })
	function command.P() return made({ "-P" }, {}) end
	--: is_function(command.P, {  }, { OfGotDiff })
	function command.r(value) return made({ "-r", value.path }, { value }) end
	--: is_function(command.r, { Place }, { OfGotDiff })
	function command.s() return made({ "-s" }, {}) end
	--: is_function(command.s, {  }, { OfGotDiff })
	function command.w() return made({ "-w" }, {}) end
	--: is_function(command.w, {  }, { OfGotDiff })
	M.diff = command
end

--: OfGotFetch = { is = "got fetch", words = List(String), places = List(Place) }
--: extends(OfGotFetch, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "got fetch", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGotFetch })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("got", { "fetch" }, list)
	 end
	--: is_function(command.call, { List(OfGotFetch) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGotFetch })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGotFetch })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGotFetch })
	function command.a() return made({ "-a" }, {}) end
	--: is_function(command.a, {  }, { OfGotFetch })
	function command.b(value) return made({ "-b", words.text(value) }, {  }) end
	--: is_function(command.b, { String }, { OfGotFetch })
	function command.d() return made({ "-d" }, {}) end
	--: is_function(command.d, {  }, { OfGotFetch })
	function command.i(value) return made({ "-i", value.path }, { value }) end
	--: is_function(command.i, { Place }, { OfGotFetch })
	function command.J(value) return made({ "-J", words.text(value) }, {  }) end
	--: is_function(command.J, { String }, { OfGotFetch })
	function command.l() return made({ "-l" }, {}) end
	--: is_function(command.l, {  }, { OfGotFetch })
	function command.q() return made({ "-q" }, {}) end
	--: is_function(command.q, {  }, { OfGotFetch })
	function command.R(value) return made({ "-R", words.text(value) }, {  }) end
	--: is_function(command.R, { String }, { OfGotFetch })
	function command.r(value) return made({ "-r", value.path }, { value }) end
	--: is_function(command.r, { Place }, { OfGotFetch })
	function command.t() return made({ "-t" }, {}) end
	--: is_function(command.t, {  }, { OfGotFetch })
	function command.v() return made({ "-v" }, {}) end
	--: is_function(command.v, {  }, { OfGotFetch })
	function command.X() return made({ "-X" }, {}) end
	--: is_function(command.X, {  }, { OfGotFetch })
	M.fetch = command
end

--: OfGotHistedit = { is = "got histedit", words = List(String), places = List(Place) }
--: extends(OfGotHistedit, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "got histedit", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGotHistedit })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("got", { "histedit" }, list)
	 end
	--: is_function(command.call, { List(OfGotHistedit) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGotHistedit })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGotHistedit })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGotHistedit })
	function command.a() return made({ "-a" }, {}) end
	--: is_function(command.a, {  }, { OfGotHistedit })
	function command.C() return made({ "-C" }, {}) end
	--: is_function(command.C, {  }, { OfGotHistedit })
	function command.c() return made({ "-c" }, {}) end
	--: is_function(command.c, {  }, { OfGotHistedit })
	function command.d() return made({ "-d" }, {}) end
	--: is_function(command.d, {  }, { OfGotHistedit })
	function command.e() return made({ "-e" }, {}) end
	--: is_function(command.e, {  }, { OfGotHistedit })
	function command.F(value) return made({ "-F", words.text(value) }, {  }) end
	--: is_function(command.F, { String }, { OfGotHistedit })
	function command.f() return made({ "-f" }, {}) end
	--: is_function(command.f, {  }, { OfGotHistedit })
	function command.l() return made({ "-l" }, {}) end
	--: is_function(command.l, {  }, { OfGotHistedit })
	function command.m() return made({ "-m" }, {}) end
	--: is_function(command.m, {  }, { OfGotHistedit })
	function command.X() return made({ "-X" }, {}) end
	--: is_function(command.X, {  }, { OfGotHistedit })
	M.histedit = command
end

--: OfGotImport = { is = "got import", words = List(String), places = List(Place) }
--: extends(OfGotImport, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "got import", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGotImport })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("got", { "import" }, list)
	 end
	--: is_function(command.call, { List(OfGotImport) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGotImport })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGotImport })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGotImport })
	function command.b(value) return made({ "-b", words.text(value) }, {  }) end
	--: is_function(command.b, { String }, { OfGotImport })
	function command.I(value) return made({ "-I", words.text(value) }, {  }) end
	--: is_function(command.I, { String }, { OfGotImport })
	function command.m(value) return made({ "-m", words.text(value) }, {  }) end
	--: is_function(command.m, { String }, { OfGotImport })
	function command.r(value) return made({ "-r", value.path }, { value }) end
	--: is_function(command.r, { Place }, { OfGotImport })
	M.import = command
end

--: OfGotInfo = { is = "got info", words = List(String), places = List(Place) }
--: extends(OfGotInfo, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "got info", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGotInfo })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("got", { "info" }, list)
	 end
	--: is_function(command.call, { List(OfGotInfo) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGotInfo })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGotInfo })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGotInfo })
	M.info = command
end

--: OfGotInit = { is = "got init", words = List(String), places = List(Place) }
--: extends(OfGotInit, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "got init", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGotInit })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("got", { "init" }, list)
	 end
	--: is_function(command.call, { List(OfGotInit) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGotInit })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGotInit })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGotInit })
	function command.A(value) return made({ "-A", words.text(value) }, {  }) end
	--: is_function(command.A, { String }, { OfGotInit })
	function command.b(value) return made({ "-b", words.text(value) }, {  }) end
	--: is_function(command.b, { String }, { OfGotInit })
	M.init = command
end

--: OfGotLog = { is = "got log", words = List(String), places = List(Place) }
--: extends(OfGotLog, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "got log", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGotLog })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("got", { "log" }, list)
	 end
	--: is_function(command.call, { List(OfGotLog) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGotLog })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGotLog })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGotLog })
	function command.b() return made({ "-b" }, {}) end
	--: is_function(command.b, {  }, { OfGotLog })
	function command.C(value) return made({ "-C", words.number(value) }, {  }) end
	--: is_function(command.C, { Number }, { OfGotLog })
	function command.c(value) return made({ "-c", words.text(value) }, {  }) end
	--: is_function(command.c, { String }, { OfGotLog })
	function command.d() return made({ "-d" }, {}) end
	--: is_function(command.d, {  }, { OfGotLog })
	function command.l(value) return made({ "-l", words.number(value) }, {  }) end
	--: is_function(command.l, { Number }, { OfGotLog })
	function command.P() return made({ "-P" }, {}) end
	--: is_function(command.P, {  }, { OfGotLog })
	function command.p() return made({ "-p" }, {}) end
	--: is_function(command.p, {  }, { OfGotLog })
	function command.R() return made({ "-R" }, {}) end
	--: is_function(command.R, {  }, { OfGotLog })
	function command.r(value) return made({ "-r", value.path }, { value }) end
	--: is_function(command.r, { Place }, { OfGotLog })
	function command.S(value) return made({ "-S", words.text(value) }, {  }) end
	--: is_function(command.S, { String }, { OfGotLog })
	function command.s() return made({ "-s" }, {}) end
	--: is_function(command.s, {  }, { OfGotLog })
	function command.t() return made({ "-t" }, {}) end
	--: is_function(command.t, {  }, { OfGotLog })
	function command.x(value) return made({ "-x", words.text(value) }, {  }) end
	--: is_function(command.x, { String }, { OfGotLog })
	M.log = command
end

--: OfGotMerge = { is = "got merge", words = List(String), places = List(Place) }
--: extends(OfGotMerge, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "got merge", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGotMerge })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("got", { "merge" }, list)
	 end
	--: is_function(command.call, { List(OfGotMerge) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGotMerge })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGotMerge })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGotMerge })
	function command.a() return made({ "-a" }, {}) end
	--: is_function(command.a, {  }, { OfGotMerge })
	function command.C() return made({ "-C" }, {}) end
	--: is_function(command.C, {  }, { OfGotMerge })
	function command.c() return made({ "-c" }, {}) end
	--: is_function(command.c, {  }, { OfGotMerge })
	function command.M() return made({ "-M" }, {}) end
	--: is_function(command.M, {  }, { OfGotMerge })
	function command.n() return made({ "-n" }, {}) end
	--: is_function(command.n, {  }, { OfGotMerge })
	M.merge = command
end

--: OfGotPatch = { is = "got patch", words = List(String), places = List(Place) }
--: extends(OfGotPatch, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "got patch", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGotPatch })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("got", { "patch" }, list)
	 end
	--: is_function(command.call, { List(OfGotPatch) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGotPatch })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGotPatch })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGotPatch })
	function command.c(value) return made({ "-c", words.text(value) }, {  }) end
	--: is_function(command.c, { String }, { OfGotPatch })
	function command.n() return made({ "-n" }, {}) end
	--: is_function(command.n, {  }, { OfGotPatch })
	function command.p(value) return made({ "-p", words.number(value) }, {  }) end
	--: is_function(command.p, { Number }, { OfGotPatch })
	function command.R() return made({ "-R" }, {}) end
	--: is_function(command.R, {  }, { OfGotPatch })
	M.patch = command
end

--: OfGotRebase = { is = "got rebase", words = List(String), places = List(Place) }
--: extends(OfGotRebase, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "got rebase", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGotRebase })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("got", { "rebase" }, list)
	 end
	--: is_function(command.call, { List(OfGotRebase) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGotRebase })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGotRebase })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGotRebase })
	function command.a() return made({ "-a" }, {}) end
	--: is_function(command.a, {  }, { OfGotRebase })
	function command.C() return made({ "-C" }, {}) end
	--: is_function(command.C, {  }, { OfGotRebase })
	function command.c() return made({ "-c" }, {}) end
	--: is_function(command.c, {  }, { OfGotRebase })
	function command.l() return made({ "-l" }, {}) end
	--: is_function(command.l, {  }, { OfGotRebase })
	function command.X() return made({ "-X" }, {}) end
	--: is_function(command.X, {  }, { OfGotRebase })
	M.rebase = command
end

--: OfGotRef = { is = "got ref", words = List(String), places = List(Place) }
--: extends(OfGotRef, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "got ref", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGotRef })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("got", { "ref" }, list)
	 end
	--: is_function(command.call, { List(OfGotRef) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGotRef })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGotRef })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGotRef })
	function command.c(value) return made({ "-c", words.text(value) }, {  }) end
	--: is_function(command.c, { String }, { OfGotRef })
	function command.d() return made({ "-d" }, {}) end
	--: is_function(command.d, {  }, { OfGotRef })
	function command.l() return made({ "-l" }, {}) end
	--: is_function(command.l, {  }, { OfGotRef })
	function command.r(value) return made({ "-r", value.path }, { value }) end
	--: is_function(command.r, { Place }, { OfGotRef })
	function command.s(value) return made({ "-s", words.text(value) }, {  }) end
	--: is_function(command.s, { String }, { OfGotRef })
	function command.t() return made({ "-t" }, {}) end
	--: is_function(command.t, {  }, { OfGotRef })
	M.ref = command
end

--: OfGotRemove = { is = "got remove", words = List(String), places = List(Place) }
--: extends(OfGotRemove, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "got remove", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGotRemove })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("got", { "remove" }, list)
	 end
	--: is_function(command.call, { List(OfGotRemove) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGotRemove })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGotRemove })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGotRemove })
	function command.f() return made({ "-f" }, {}) end
	--: is_function(command.f, {  }, { OfGotRemove })
	function command.I() return made({ "-I" }, {}) end
	--: is_function(command.I, {  }, { OfGotRemove })
	function command.k() return made({ "-k" }, {}) end
	--: is_function(command.k, {  }, { OfGotRemove })
	function command.R() return made({ "-R" }, {}) end
	--: is_function(command.R, {  }, { OfGotRemove })
	function command.s(value) return made({ "-s", words.text(value) }, {  }) end
	--: is_function(command.s, { String }, { OfGotRemove })
	M.remove = command
end

--: OfGotRevert = { is = "got revert", words = List(String), places = List(Place) }
--: extends(OfGotRevert, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "got revert", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGotRevert })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("got", { "revert" }, list)
	 end
	--: is_function(command.call, { List(OfGotRevert) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGotRevert })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGotRevert })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGotRevert })
	function command.F(value) return made({ "-F", words.text(value) }, {  }) end
	--: is_function(command.F, { String }, { OfGotRevert })
	function command.p() return made({ "-p" }, {}) end
	--: is_function(command.p, {  }, { OfGotRevert })
	function command.R() return made({ "-R" }, {}) end
	--: is_function(command.R, {  }, { OfGotRevert })
	M.revert = command
end

--: OfGotSend = { is = "got send", words = List(String), places = List(Place) }
--: extends(OfGotSend, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "got send", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGotSend })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("got", { "send" }, list)
	 end
	--: is_function(command.call, { List(OfGotSend) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGotSend })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGotSend })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGotSend })
	function command.a() return made({ "-a" }, {}) end
	--: is_function(command.a, {  }, { OfGotSend })
	function command.b(value) return made({ "-b", words.text(value) }, {  }) end
	--: is_function(command.b, { String }, { OfGotSend })
	function command.d(value) return made({ "-d", words.text(value) }, {  }) end
	--: is_function(command.d, { String }, { OfGotSend })
	function command.f() return made({ "-f" }, {}) end
	--: is_function(command.f, {  }, { OfGotSend })
	function command.i(value) return made({ "-i", value.path }, { value }) end
	--: is_function(command.i, { Place }, { OfGotSend })
	function command.J(value) return made({ "-J", words.text(value) }, {  }) end
	--: is_function(command.J, { String }, { OfGotSend })
	function command.q() return made({ "-q" }, {}) end
	--: is_function(command.q, {  }, { OfGotSend })
	function command.r(value) return made({ "-r", value.path }, { value }) end
	--: is_function(command.r, { Place }, { OfGotSend })
	function command.T() return made({ "-T" }, {}) end
	--: is_function(command.T, {  }, { OfGotSend })
	function command.t(value) return made({ "-t", words.text(value) }, {  }) end
	--: is_function(command.t, { String }, { OfGotSend })
	function command.v() return made({ "-v" }, {}) end
	--: is_function(command.v, {  }, { OfGotSend })
	M.send = command
end

--: OfGotStage = { is = "got stage", words = List(String), places = List(Place) }
--: extends(OfGotStage, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "got stage", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGotStage })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("got", { "stage" }, list)
	 end
	--: is_function(command.call, { List(OfGotStage) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGotStage })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGotStage })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGotStage })
	function command.F(value) return made({ "-F", words.text(value) }, {  }) end
	--: is_function(command.F, { String }, { OfGotStage })
	function command.l() return made({ "-l" }, {}) end
	--: is_function(command.l, {  }, { OfGotStage })
	function command.p() return made({ "-p" }, {}) end
	--: is_function(command.p, {  }, { OfGotStage })
	function command.S() return made({ "-S" }, {}) end
	--: is_function(command.S, {  }, { OfGotStage })
	M.stage = command
end

--: OfGotStatus = { is = "got status", words = List(String), places = List(Place) }
--: extends(OfGotStatus, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "got status", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGotStatus })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("got", { "status" }, list)
	 end
	--: is_function(command.call, { List(OfGotStatus) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGotStatus })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGotStatus })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGotStatus })
	function command.I() return made({ "-I" }, {}) end
	--: is_function(command.I, {  }, { OfGotStatus })
	function command.S(value) return made({ "-S", words.text(value) }, {  }) end
	--: is_function(command.S, { String }, { OfGotStatus })
	function command.s(value) return made({ "-s", words.text(value) }, {  }) end
	--: is_function(command.s, { String }, { OfGotStatus })
	M.status = command
end

--: OfGotTag = { is = "got tag", words = List(String), places = List(Place) }
--: extends(OfGotTag, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "got tag", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGotTag })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("got", { "tag" }, list)
	 end
	--: is_function(command.call, { List(OfGotTag) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGotTag })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGotTag })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGotTag })
	function command.c(value) return made({ "-c", words.text(value) }, {  }) end
	--: is_function(command.c, { String }, { OfGotTag })
	function command.l() return made({ "-l" }, {}) end
	--: is_function(command.l, {  }, { OfGotTag })
	function command.m(value) return made({ "-m", words.text(value) }, {  }) end
	--: is_function(command.m, { String }, { OfGotTag })
	function command.r(value) return made({ "-r", value.path }, { value }) end
	--: is_function(command.r, { Place }, { OfGotTag })
	function command.S(value) return made({ "-S", words.text(value) }, {  }) end
	--: is_function(command.S, { String }, { OfGotTag })
	function command.s() return made({ "-s" }, {}) end
	--: is_function(command.s, {  }, { OfGotTag })
	function command.V() return made({ "-V" }, {}) end
	--: is_function(command.V, {  }, { OfGotTag })
	function command.v() return made({ "-v" }, {}) end
	--: is_function(command.v, {  }, { OfGotTag })
	M.tag = command
end

--: OfGotTree = { is = "got tree", words = List(String), places = List(Place) }
--: extends(OfGotTree, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "got tree", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGotTree })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("got", { "tree" }, list)
	 end
	--: is_function(command.call, { List(OfGotTree) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGotTree })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGotTree })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGotTree })
	function command.c(value) return made({ "-c", words.text(value) }, {  }) end
	--: is_function(command.c, { String }, { OfGotTree })
	function command.i() return made({ "-i" }, {}) end
	--: is_function(command.i, {  }, { OfGotTree })
	function command.R() return made({ "-R" }, {}) end
	--: is_function(command.R, {  }, { OfGotTree })
	function command.r(value) return made({ "-r", value.path }, { value }) end
	--: is_function(command.r, { Place }, { OfGotTree })
	M.tree = command
end

--: OfGotUnstage = { is = "got unstage", words = List(String), places = List(Place) }
--: extends(OfGotUnstage, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "got unstage", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGotUnstage })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("got", { "unstage" }, list)
	 end
	--: is_function(command.call, { List(OfGotUnstage) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGotUnstage })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGotUnstage })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGotUnstage })
	function command.F(value) return made({ "-F", words.text(value) }, {  }) end
	--: is_function(command.F, { String }, { OfGotUnstage })
	function command.p() return made({ "-p" }, {}) end
	--: is_function(command.p, {  }, { OfGotUnstage })
	M.unstage = command
end

--: OfGotUpdate = { is = "got update", words = List(String), places = List(Place) }
--: extends(OfGotUpdate, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "got update", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGotUpdate })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("got", { "update" }, list)
	 end
	--: is_function(command.call, { List(OfGotUpdate) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGotUpdate })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGotUpdate })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGotUpdate })
	function command.b(value) return made({ "-b", words.text(value) }, {  }) end
	--: is_function(command.b, { String }, { OfGotUpdate })
	function command.c(value) return made({ "-c", words.text(value) }, {  }) end
	--: is_function(command.c, { String }, { OfGotUpdate })
	function command.q() return made({ "-q" }, {}) end
	--: is_function(command.q, {  }, { OfGotUpdate })
	M.update = command
end

return M
