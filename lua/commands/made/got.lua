-- Made by lua/commands/from_manuals/write_lua.lua from got.1. Change that or its sources, not this.
local words = require("commands.argument_list")
local places = require("commands.path_capabilities")

--: local Place = places.PathCapability
--: local Call = words.Call
local M = {}

--: OfGot = { is = "got", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGot, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGot)
		return { is = "got", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGot))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("got", {  }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGot)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGot)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGot)
		return made({ words.checked_text(value) }, {})
	end
	function command.h()
		--: returns(OfGot)
		return made({ "-h" }, {})
	end
	function command.version()
		--: returns(OfGot)
		return made({ "--version" }, {})
	end
	M.itself = command
end

--: OfGotAdd = { is = "got add", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGotAdd, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGotAdd)
		return { is = "got add", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGotAdd))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("got", { "add" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGotAdd)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGotAdd)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGotAdd)
		return made({ words.checked_text(value) }, {})
	end
	function command.I()
		--: returns(OfGotAdd)
		return made({ "-I" }, {})
	end
	function command.R()
		--: returns(OfGotAdd)
		return made({ "-R" }, {})
	end
	M.add = command
end

--: OfGotBackout = { is = "got backout", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGotBackout, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGotBackout)
		return { is = "got backout", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGotBackout))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("got", { "backout" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGotBackout)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGotBackout)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGotBackout)
		return made({ words.checked_text(value) }, {})
	end
	function command.l()
		--: returns(OfGotBackout)
		return made({ "-l" }, {})
	end
	function command.X()
		--: returns(OfGotBackout)
		return made({ "-X" }, {})
	end
	M.backout = command
end

--: OfGotBlame = { is = "got blame", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGotBlame, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGotBlame)
		return { is = "got blame", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGotBlame))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("got", { "blame" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGotBlame)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGotBlame)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGotBlame)
		return made({ words.checked_text(value) }, {})
	end
	function command.c(value)
		--: is(value, String)
		--: returns(OfGotBlame)
		return made({ "-c", words.checked_text(value) }, {  })
	end
	function command.r(value)
		--: is(value, Place)
		--: returns(OfGotBlame)
		return made({ "-r", value.path }, { value })
	end
	M.blame = command
end

--: OfGotBranch = { is = "got branch", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGotBranch, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGotBranch)
		return { is = "got branch", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGotBranch))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("got", { "branch" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGotBranch)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGotBranch)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGotBranch)
		return made({ words.checked_text(value) }, {})
	end
	function command.c(value)
		--: is(value, String)
		--: returns(OfGotBranch)
		return made({ "-c", words.checked_text(value) }, {  })
	end
	function command.d(value)
		--: is(value, String)
		--: returns(OfGotBranch)
		return made({ "-d", words.checked_text(value) }, {  })
	end
	function command.l()
		--: returns(OfGotBranch)
		return made({ "-l" }, {})
	end
	function command.n()
		--: returns(OfGotBranch)
		return made({ "-n" }, {})
	end
	function command.r(value)
		--: is(value, Place)
		--: returns(OfGotBranch)
		return made({ "-r", value.path }, { value })
	end
	function command.t()
		--: returns(OfGotBranch)
		return made({ "-t" }, {})
	end
	M.branch = command
end

--: OfGotCat = { is = "got cat", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGotCat, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGotCat)
		return { is = "got cat", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGotCat))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("got", { "cat" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGotCat)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGotCat)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGotCat)
		return made({ words.checked_text(value) }, {})
	end
	function command.c(value)
		--: is(value, String)
		--: returns(OfGotCat)
		return made({ "-c", words.checked_text(value) }, {  })
	end
	function command.P()
		--: returns(OfGotCat)
		return made({ "-P" }, {})
	end
	function command.r(value)
		--: is(value, Place)
		--: returns(OfGotCat)
		return made({ "-r", value.path }, { value })
	end
	M.cat = command
end

--: OfGotCheckout = { is = "got checkout", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGotCheckout, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGotCheckout)
		return { is = "got checkout", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGotCheckout))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("got", { "checkout" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGotCheckout)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGotCheckout)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGotCheckout)
		return made({ words.checked_text(value) }, {})
	end
	function command.b(value)
		--: is(value, String)
		--: returns(OfGotCheckout)
		return made({ "-b", words.checked_text(value) }, {  })
	end
	function command.c(value)
		--: is(value, String)
		--: returns(OfGotCheckout)
		return made({ "-c", words.checked_text(value) }, {  })
	end
	function command.E()
		--: returns(OfGotCheckout)
		return made({ "-E" }, {})
	end
	function command.p(value)
		--: is(value, String)
		--: returns(OfGotCheckout)
		return made({ "-p", words.checked_text(value) }, {  })
	end
	function command.q()
		--: returns(OfGotCheckout)
		return made({ "-q" }, {})
	end
	M.checkout = command
end

--: OfGotCherrypick = { is = "got cherrypick", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGotCherrypick, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGotCherrypick)
		return { is = "got cherrypick", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGotCherrypick))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("got", { "cherrypick" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGotCherrypick)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGotCherrypick)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGotCherrypick)
		return made({ words.checked_text(value) }, {})
	end
	function command.l()
		--: returns(OfGotCherrypick)
		return made({ "-l" }, {})
	end
	function command.X()
		--: returns(OfGotCherrypick)
		return made({ "-X" }, {})
	end
	M.cherrypick = command
end

--: OfGotClone = { is = "got clone", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGotClone, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGotClone)
		return { is = "got clone", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGotClone))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("got", { "clone" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGotClone)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGotClone)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGotClone)
		return made({ words.checked_text(value) }, {})
	end
	function command.a()
		--: returns(OfGotClone)
		return made({ "-a" }, {})
	end
	function command.b(value)
		--: is(value, String)
		--: returns(OfGotClone)
		return made({ "-b", words.checked_text(value) }, {  })
	end
	function command.i(value)
		--: is(value, Place)
		--: returns(OfGotClone)
		return made({ "-i", value.path }, { value })
	end
	function command.J(value)
		--: is(value, String)
		--: returns(OfGotClone)
		return made({ "-J", words.checked_text(value) }, {  })
	end
	function command.l()
		--: returns(OfGotClone)
		return made({ "-l" }, {})
	end
	function command.m()
		--: returns(OfGotClone)
		return made({ "-m" }, {})
	end
	function command.q()
		--: returns(OfGotClone)
		return made({ "-q" }, {})
	end
	function command.R(value)
		--: is(value, String)
		--: returns(OfGotClone)
		return made({ "-R", words.checked_text(value) }, {  })
	end
	function command.v()
		--: returns(OfGotClone)
		return made({ "-v" }, {})
	end
	M.clone = command
end

--: OfGotCommit = { is = "got commit", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGotCommit, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGotCommit)
		return { is = "got commit", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGotCommit))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("got", { "commit" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGotCommit)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGotCommit)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGotCommit)
		return made({ words.checked_text(value) }, {})
	end
	function command.A(value)
		--: is(value, String)
		--: returns(OfGotCommit)
		return made({ "-A", words.checked_text(value) }, {  })
	end
	function command.C()
		--: returns(OfGotCommit)
		return made({ "-C" }, {})
	end
	function command.F(value)
		--: is(value, Place)
		--: returns(OfGotCommit)
		return made({ "-F", value.path }, { value })
	end
	function command.m(value)
		--: is(value, String)
		--: returns(OfGotCommit)
		return made({ "-m", words.checked_text(value) }, {  })
	end
	function command.N()
		--: returns(OfGotCommit)
		return made({ "-N" }, {})
	end
	function command.n()
		--: returns(OfGotCommit)
		return made({ "-n" }, {})
	end
	function command.S()
		--: returns(OfGotCommit)
		return made({ "-S" }, {})
	end
	M.commit = command
end

--: OfGotDiff = { is = "got diff", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGotDiff, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGotDiff)
		return { is = "got diff", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGotDiff))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("got", { "diff" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGotDiff)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGotDiff)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGotDiff)
		return made({ words.checked_text(value) }, {})
	end
	function command.a()
		--: returns(OfGotDiff)
		return made({ "-a" }, {})
	end
	function command.C(value)
		--: is(value, Number)
		--: returns(OfGotDiff)
		return made({ "-C", words.text_from_number(value) }, {  })
	end
	function command.c(value)
		--: is(value, String)
		--: returns(OfGotDiff)
		return made({ "-c", words.checked_text(value) }, {  })
	end
	function command.d()
		--: returns(OfGotDiff)
		return made({ "-d" }, {})
	end
	function command.P()
		--: returns(OfGotDiff)
		return made({ "-P" }, {})
	end
	function command.r(value)
		--: is(value, Place)
		--: returns(OfGotDiff)
		return made({ "-r", value.path }, { value })
	end
	function command.s()
		--: returns(OfGotDiff)
		return made({ "-s" }, {})
	end
	function command.w()
		--: returns(OfGotDiff)
		return made({ "-w" }, {})
	end
	M.diff = command
end

--: OfGotFetch = { is = "got fetch", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGotFetch, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGotFetch)
		return { is = "got fetch", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGotFetch))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("got", { "fetch" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGotFetch)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGotFetch)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGotFetch)
		return made({ words.checked_text(value) }, {})
	end
	function command.a()
		--: returns(OfGotFetch)
		return made({ "-a" }, {})
	end
	function command.b(value)
		--: is(value, String)
		--: returns(OfGotFetch)
		return made({ "-b", words.checked_text(value) }, {  })
	end
	function command.d()
		--: returns(OfGotFetch)
		return made({ "-d" }, {})
	end
	function command.i(value)
		--: is(value, Place)
		--: returns(OfGotFetch)
		return made({ "-i", value.path }, { value })
	end
	function command.J(value)
		--: is(value, String)
		--: returns(OfGotFetch)
		return made({ "-J", words.checked_text(value) }, {  })
	end
	function command.l()
		--: returns(OfGotFetch)
		return made({ "-l" }, {})
	end
	function command.q()
		--: returns(OfGotFetch)
		return made({ "-q" }, {})
	end
	function command.R(value)
		--: is(value, String)
		--: returns(OfGotFetch)
		return made({ "-R", words.checked_text(value) }, {  })
	end
	function command.r(value)
		--: is(value, Place)
		--: returns(OfGotFetch)
		return made({ "-r", value.path }, { value })
	end
	function command.t()
		--: returns(OfGotFetch)
		return made({ "-t" }, {})
	end
	function command.v()
		--: returns(OfGotFetch)
		return made({ "-v" }, {})
	end
	function command.X()
		--: returns(OfGotFetch)
		return made({ "-X" }, {})
	end
	M.fetch = command
end

--: OfGotHistedit = { is = "got histedit", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGotHistedit, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGotHistedit)
		return { is = "got histedit", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGotHistedit))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("got", { "histedit" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGotHistedit)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGotHistedit)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGotHistedit)
		return made({ words.checked_text(value) }, {})
	end
	function command.a()
		--: returns(OfGotHistedit)
		return made({ "-a" }, {})
	end
	function command.C()
		--: returns(OfGotHistedit)
		return made({ "-C" }, {})
	end
	function command.c()
		--: returns(OfGotHistedit)
		return made({ "-c" }, {})
	end
	function command.d()
		--: returns(OfGotHistedit)
		return made({ "-d" }, {})
	end
	function command.e()
		--: returns(OfGotHistedit)
		return made({ "-e" }, {})
	end
	function command.F(value)
		--: is(value, String)
		--: returns(OfGotHistedit)
		return made({ "-F", words.checked_text(value) }, {  })
	end
	function command.f()
		--: returns(OfGotHistedit)
		return made({ "-f" }, {})
	end
	function command.l()
		--: returns(OfGotHistedit)
		return made({ "-l" }, {})
	end
	function command.m()
		--: returns(OfGotHistedit)
		return made({ "-m" }, {})
	end
	function command.X()
		--: returns(OfGotHistedit)
		return made({ "-X" }, {})
	end
	M.histedit = command
end

--: OfGotImport = { is = "got import", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGotImport, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGotImport)
		return { is = "got import", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGotImport))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("got", { "import" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGotImport)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGotImport)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGotImport)
		return made({ words.checked_text(value) }, {})
	end
	function command.b(value)
		--: is(value, String)
		--: returns(OfGotImport)
		return made({ "-b", words.checked_text(value) }, {  })
	end
	function command.I(value)
		--: is(value, String)
		--: returns(OfGotImport)
		return made({ "-I", words.checked_text(value) }, {  })
	end
	function command.m(value)
		--: is(value, String)
		--: returns(OfGotImport)
		return made({ "-m", words.checked_text(value) }, {  })
	end
	function command.r(value)
		--: is(value, Place)
		--: returns(OfGotImport)
		return made({ "-r", value.path }, { value })
	end
	M.import = command
end

--: OfGotInfo = { is = "got info", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGotInfo, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGotInfo)
		return { is = "got info", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGotInfo))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("got", { "info" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGotInfo)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGotInfo)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGotInfo)
		return made({ words.checked_text(value) }, {})
	end
	M.info = command
end

--: OfGotInit = { is = "got init", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGotInit, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGotInit)
		return { is = "got init", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGotInit))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("got", { "init" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGotInit)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGotInit)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGotInit)
		return made({ words.checked_text(value) }, {})
	end
	function command.A(value)
		--: is(value, String)
		--: returns(OfGotInit)
		return made({ "-A", words.checked_text(value) }, {  })
	end
	function command.b(value)
		--: is(value, String)
		--: returns(OfGotInit)
		return made({ "-b", words.checked_text(value) }, {  })
	end
	M.init = command
end

--: OfGotLog = { is = "got log", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGotLog, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGotLog)
		return { is = "got log", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGotLog))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("got", { "log" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGotLog)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGotLog)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGotLog)
		return made({ words.checked_text(value) }, {})
	end
	function command.b()
		--: returns(OfGotLog)
		return made({ "-b" }, {})
	end
	function command.C(value)
		--: is(value, Number)
		--: returns(OfGotLog)
		return made({ "-C", words.text_from_number(value) }, {  })
	end
	function command.c(value)
		--: is(value, String)
		--: returns(OfGotLog)
		return made({ "-c", words.checked_text(value) }, {  })
	end
	function command.d()
		--: returns(OfGotLog)
		return made({ "-d" }, {})
	end
	function command.l(value)
		--: is(value, Number)
		--: returns(OfGotLog)
		return made({ "-l", words.text_from_number(value) }, {  })
	end
	function command.P()
		--: returns(OfGotLog)
		return made({ "-P" }, {})
	end
	function command.p()
		--: returns(OfGotLog)
		return made({ "-p" }, {})
	end
	function command.R()
		--: returns(OfGotLog)
		return made({ "-R" }, {})
	end
	function command.r(value)
		--: is(value, Place)
		--: returns(OfGotLog)
		return made({ "-r", value.path }, { value })
	end
	function command.S(value)
		--: is(value, String)
		--: returns(OfGotLog)
		return made({ "-S", words.checked_text(value) }, {  })
	end
	function command.s()
		--: returns(OfGotLog)
		return made({ "-s" }, {})
	end
	function command.t()
		--: returns(OfGotLog)
		return made({ "-t" }, {})
	end
	function command.x(value)
		--: is(value, String)
		--: returns(OfGotLog)
		return made({ "-x", words.checked_text(value) }, {  })
	end
	M.log = command
end

--: OfGotMerge = { is = "got merge", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGotMerge, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGotMerge)
		return { is = "got merge", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGotMerge))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("got", { "merge" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGotMerge)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGotMerge)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGotMerge)
		return made({ words.checked_text(value) }, {})
	end
	function command.a()
		--: returns(OfGotMerge)
		return made({ "-a" }, {})
	end
	function command.C()
		--: returns(OfGotMerge)
		return made({ "-C" }, {})
	end
	function command.c()
		--: returns(OfGotMerge)
		return made({ "-c" }, {})
	end
	function command.M()
		--: returns(OfGotMerge)
		return made({ "-M" }, {})
	end
	function command.n()
		--: returns(OfGotMerge)
		return made({ "-n" }, {})
	end
	M.merge = command
end

--: OfGotPatch = { is = "got patch", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGotPatch, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGotPatch)
		return { is = "got patch", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGotPatch))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("got", { "patch" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGotPatch)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGotPatch)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGotPatch)
		return made({ words.checked_text(value) }, {})
	end
	function command.c(value)
		--: is(value, String)
		--: returns(OfGotPatch)
		return made({ "-c", words.checked_text(value) }, {  })
	end
	function command.n()
		--: returns(OfGotPatch)
		return made({ "-n" }, {})
	end
	function command.p(value)
		--: is(value, Number)
		--: returns(OfGotPatch)
		return made({ "-p", words.text_from_number(value) }, {  })
	end
	function command.R()
		--: returns(OfGotPatch)
		return made({ "-R" }, {})
	end
	M.patch = command
end

--: OfGotRebase = { is = "got rebase", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGotRebase, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGotRebase)
		return { is = "got rebase", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGotRebase))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("got", { "rebase" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGotRebase)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGotRebase)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGotRebase)
		return made({ words.checked_text(value) }, {})
	end
	function command.a()
		--: returns(OfGotRebase)
		return made({ "-a" }, {})
	end
	function command.C()
		--: returns(OfGotRebase)
		return made({ "-C" }, {})
	end
	function command.c()
		--: returns(OfGotRebase)
		return made({ "-c" }, {})
	end
	function command.l()
		--: returns(OfGotRebase)
		return made({ "-l" }, {})
	end
	function command.X()
		--: returns(OfGotRebase)
		return made({ "-X" }, {})
	end
	M.rebase = command
end

--: OfGotRef = { is = "got ref", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGotRef, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGotRef)
		return { is = "got ref", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGotRef))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("got", { "ref" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGotRef)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGotRef)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGotRef)
		return made({ words.checked_text(value) }, {})
	end
	function command.c(value)
		--: is(value, String)
		--: returns(OfGotRef)
		return made({ "-c", words.checked_text(value) }, {  })
	end
	function command.d()
		--: returns(OfGotRef)
		return made({ "-d" }, {})
	end
	function command.l()
		--: returns(OfGotRef)
		return made({ "-l" }, {})
	end
	function command.r(value)
		--: is(value, Place)
		--: returns(OfGotRef)
		return made({ "-r", value.path }, { value })
	end
	function command.s(value)
		--: is(value, String)
		--: returns(OfGotRef)
		return made({ "-s", words.checked_text(value) }, {  })
	end
	function command.t()
		--: returns(OfGotRef)
		return made({ "-t" }, {})
	end
	M.ref = command
end

--: OfGotRemove = { is = "got remove", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGotRemove, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGotRemove)
		return { is = "got remove", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGotRemove))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("got", { "remove" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGotRemove)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGotRemove)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGotRemove)
		return made({ words.checked_text(value) }, {})
	end
	function command.f()
		--: returns(OfGotRemove)
		return made({ "-f" }, {})
	end
	function command.I()
		--: returns(OfGotRemove)
		return made({ "-I" }, {})
	end
	function command.k()
		--: returns(OfGotRemove)
		return made({ "-k" }, {})
	end
	function command.R()
		--: returns(OfGotRemove)
		return made({ "-R" }, {})
	end
	function command.s(value)
		--: is(value, String)
		--: returns(OfGotRemove)
		return made({ "-s", words.checked_text(value) }, {  })
	end
	M.remove = command
end

--: OfGotRevert = { is = "got revert", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGotRevert, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGotRevert)
		return { is = "got revert", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGotRevert))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("got", { "revert" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGotRevert)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGotRevert)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGotRevert)
		return made({ words.checked_text(value) }, {})
	end
	function command.F(value)
		--: is(value, String)
		--: returns(OfGotRevert)
		return made({ "-F", words.checked_text(value) }, {  })
	end
	function command.p()
		--: returns(OfGotRevert)
		return made({ "-p" }, {})
	end
	function command.R()
		--: returns(OfGotRevert)
		return made({ "-R" }, {})
	end
	M.revert = command
end

--: OfGotSend = { is = "got send", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGotSend, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGotSend)
		return { is = "got send", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGotSend))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("got", { "send" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGotSend)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGotSend)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGotSend)
		return made({ words.checked_text(value) }, {})
	end
	function command.a()
		--: returns(OfGotSend)
		return made({ "-a" }, {})
	end
	function command.b(value)
		--: is(value, String)
		--: returns(OfGotSend)
		return made({ "-b", words.checked_text(value) }, {  })
	end
	function command.d(value)
		--: is(value, String)
		--: returns(OfGotSend)
		return made({ "-d", words.checked_text(value) }, {  })
	end
	function command.f()
		--: returns(OfGotSend)
		return made({ "-f" }, {})
	end
	function command.i(value)
		--: is(value, Place)
		--: returns(OfGotSend)
		return made({ "-i", value.path }, { value })
	end
	function command.J(value)
		--: is(value, String)
		--: returns(OfGotSend)
		return made({ "-J", words.checked_text(value) }, {  })
	end
	function command.q()
		--: returns(OfGotSend)
		return made({ "-q" }, {})
	end
	function command.r(value)
		--: is(value, Place)
		--: returns(OfGotSend)
		return made({ "-r", value.path }, { value })
	end
	function command.T()
		--: returns(OfGotSend)
		return made({ "-T" }, {})
	end
	function command.t(value)
		--: is(value, String)
		--: returns(OfGotSend)
		return made({ "-t", words.checked_text(value) }, {  })
	end
	function command.v()
		--: returns(OfGotSend)
		return made({ "-v" }, {})
	end
	M.send = command
end

--: OfGotStage = { is = "got stage", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGotStage, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGotStage)
		return { is = "got stage", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGotStage))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("got", { "stage" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGotStage)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGotStage)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGotStage)
		return made({ words.checked_text(value) }, {})
	end
	function command.F(value)
		--: is(value, String)
		--: returns(OfGotStage)
		return made({ "-F", words.checked_text(value) }, {  })
	end
	function command.l()
		--: returns(OfGotStage)
		return made({ "-l" }, {})
	end
	function command.p()
		--: returns(OfGotStage)
		return made({ "-p" }, {})
	end
	function command.S()
		--: returns(OfGotStage)
		return made({ "-S" }, {})
	end
	M.stage = command
end

--: OfGotStatus = { is = "got status", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGotStatus, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGotStatus)
		return { is = "got status", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGotStatus))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("got", { "status" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGotStatus)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGotStatus)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGotStatus)
		return made({ words.checked_text(value) }, {})
	end
	function command.I()
		--: returns(OfGotStatus)
		return made({ "-I" }, {})
	end
	function command.S(value)
		--: is(value, String)
		--: returns(OfGotStatus)
		return made({ "-S", words.checked_text(value) }, {  })
	end
	function command.s(value)
		--: is(value, String)
		--: returns(OfGotStatus)
		return made({ "-s", words.checked_text(value) }, {  })
	end
	M.status = command
end

--: OfGotTag = { is = "got tag", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGotTag, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGotTag)
		return { is = "got tag", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGotTag))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("got", { "tag" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGotTag)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGotTag)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGotTag)
		return made({ words.checked_text(value) }, {})
	end
	function command.c(value)
		--: is(value, String)
		--: returns(OfGotTag)
		return made({ "-c", words.checked_text(value) }, {  })
	end
	function command.l()
		--: returns(OfGotTag)
		return made({ "-l" }, {})
	end
	function command.m(value)
		--: is(value, String)
		--: returns(OfGotTag)
		return made({ "-m", words.checked_text(value) }, {  })
	end
	function command.r(value)
		--: is(value, Place)
		--: returns(OfGotTag)
		return made({ "-r", value.path }, { value })
	end
	function command.S(value)
		--: is(value, String)
		--: returns(OfGotTag)
		return made({ "-S", words.checked_text(value) }, {  })
	end
	function command.s()
		--: returns(OfGotTag)
		return made({ "-s" }, {})
	end
	function command.V()
		--: returns(OfGotTag)
		return made({ "-V" }, {})
	end
	function command.v()
		--: returns(OfGotTag)
		return made({ "-v" }, {})
	end
	M.tag = command
end

--: OfGotTree = { is = "got tree", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGotTree, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGotTree)
		return { is = "got tree", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGotTree))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("got", { "tree" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGotTree)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGotTree)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGotTree)
		return made({ words.checked_text(value) }, {})
	end
	function command.c(value)
		--: is(value, String)
		--: returns(OfGotTree)
		return made({ "-c", words.checked_text(value) }, {  })
	end
	function command.i()
		--: returns(OfGotTree)
		return made({ "-i" }, {})
	end
	function command.R()
		--: returns(OfGotTree)
		return made({ "-R" }, {})
	end
	function command.r(value)
		--: is(value, Place)
		--: returns(OfGotTree)
		return made({ "-r", value.path }, { value })
	end
	M.tree = command
end

--: OfGotUnstage = { is = "got unstage", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGotUnstage, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGotUnstage)
		return { is = "got unstage", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGotUnstage))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("got", { "unstage" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGotUnstage)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGotUnstage)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGotUnstage)
		return made({ words.checked_text(value) }, {})
	end
	function command.F(value)
		--: is(value, String)
		--: returns(OfGotUnstage)
		return made({ "-F", words.checked_text(value) }, {  })
	end
	function command.p()
		--: returns(OfGotUnstage)
		return made({ "-p" }, {})
	end
	M.unstage = command
end

--: OfGotUpdate = { is = "got update", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGotUpdate, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGotUpdate)
		return { is = "got update", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGotUpdate))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("got", { "update" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGotUpdate)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGotUpdate)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGotUpdate)
		return made({ words.checked_text(value) }, {})
	end
	function command.b(value)
		--: is(value, String)
		--: returns(OfGotUpdate)
		return made({ "-b", words.checked_text(value) }, {  })
	end
	function command.c(value)
		--: is(value, String)
		--: returns(OfGotUpdate)
		return made({ "-c", words.checked_text(value) }, {  })
	end
	function command.q()
		--: returns(OfGotUpdate)
		return made({ "-q" }, {})
	end
	M.update = command
end

return M
