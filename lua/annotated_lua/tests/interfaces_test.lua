-- interfaces_test.lua: interfaces that are declared as code (docs/types.md, "Interfaces"): which programs the checker accepts, which files it says implement one and load an
-- implementation, and which types have to be declared as interfaces or as data.
local outside = ...
local checker = require("annotated_lua.checker")
local repository = require("pdog.conventions")

local NOTIFIER = [[
local Notifier = {} --: is_interface(Notifier)
Notifier.sender_name = {} --: is_interface_field(Notifier.sender_name, String)
Notifier.withdraw = {} --: is_interface_field(Notifier.withdraw, Optional(Function({}, {})))
function Notifier.show(text, ...)
	--: is(text, String); is(..., Number)
	--: returns(True, Nil)
	--: returns(Nil, String)
end
]]
local INTERFACE = NOTIFIER .. "return { Notifier = Notifier }"
local NEW = '{ sender_name = "a", show = function(text) return #text > 1 and true or nil, "short" end }'
local LITERAL = '{ sender_name = "a", show = function(text) if #text > 1 then return true, nil end return nil, "short" end }'
local LOAD = 'local notifiers = require("notifier")\n'
local CONSTRUCTOR = LOAD .. "local M = {}\nfunction M.create()\n\t--: returns(notifiers.Notifier)\n\treturn " .. LITERAL .. "\nend\nreturn M"

-- { what it is about, { [module] = source }, what is found }. Files besides `main` and `notifier` are checked as well. found: errors as "module: start of the message", and then
--   "module loads module" and "module: undeclared Type"
local CASES = {
	{ "an interface, a constructor and a user", { notifier = INTERFACE, screen = CONSTRUCTOR,
		main = LOAD .. "local function tell(notifier)\n\t--: is(notifier, notifiers.Notifier)\n\t--: returns(Boolean)\n\tlocal is_shown, problem = notifier.show(notifier.sender_name)\n\tif notifier.withdraw then notifier.withdraw() end\n\tif is_shown then return true end\n\treturn #problem > 1\nend\nreturn tell" }, {} },
	{ "a file that loads an implementation of an interface with a type parameter", { notifier = "local Store = {} --: is_interface(Store(T))\nfunction Store.take()\n\t--: returns(Optional(T))\nend\nreturn { Store = Store }",
		screen = 'local stores = require("notifier")\nlocal M = {}\nfunction M.create()\n\t--: returns(stores.Store(String))\n\treturn { take = function() return nil end }\nend\nreturn M', main = 'return require("screen")' }, { "main loads screen" } },
	{ "a file that implements an interface with a type parameter for its caller", { notifier = "local Store = {} --: is_interface(Store(T))\nfunction Store.take()\n\t--: returns(Optional(T))\nend\nreturn { Store = Store }",
		screen = 'local stores = require("notifier")\nlocal M = {}\nfunction M.create(first)\n\t--: is(first, T)\n\t--: returns(stores.Store(T))\n\treturn { take = function() return first end }\nend\nreturn M', main = 'local screens = require("screen")\nlocal store = screens.create("a")\nlocal first = store.take()\nreturn first and first:upper()' }, { "main loads screen" } },
	{ "is_data_type of an interface with a type parameter", { notifier = "local Store = {} --: is_interface(Store(T))\nfunction Store.take()\n\t--: returns(Optional(T))\nend\n--: is_data_type(Store)\nreturn Store" }, { "notifier: 'is_data_type' needs" } },
	{ "a file that loads an implementation", { notifier = INTERFACE, screen = CONSTRUCTOR, main = 'return require("screen")' }, { "main loads screen" } },
	{ "only the types of an implementation", { notifier = INTERFACE, screen = CONSTRUCTOR, main = '--: local screens = require("screen")\nreturn {}' }, {} },

	{ "a wrong result", { notifier = INTERFACE, main = LOAD .. "local notifier = " .. NEW .. " --: is(notifier, notifiers.Notifier)\nreturn notifier" }, { "main: " } },
	{ "a missing member", { notifier = INTERFACE, main = LOAD .. 'local notifier = { sender_name = "a" } --: is(notifier, notifiers.Notifier)\nreturn notifier' }, { "main: missing field 'show' in Notifier" } },
	{ "the interface isn't an object of itself", { notifier = NOTIFIER .. "local one = Notifier --: is(one, Notifier)\nreturn one" }, { "notifier: " } },
	{ "a member can't be called", { notifier = NOTIFIER .. 'return Notifier.show("a")' }, { "notifier: " } },
	{ "a member of another file can't be called", { notifier = INTERFACE, main = LOAD .. 'return notifiers.Notifier.show("a")' }, { "main: " } },
	{ "metadata by the member", { notifier = NOTIFIER .. "local effects = { [Notifier.show] = { is_safe = true } }\n--: is(effects, Map(InterfaceMember, { is_safe = Boolean }))\nreturn effects" }, {} },
	{ "metadata of a member that isn't there", { notifier = NOTIFIER .. "local effects = { [Notifier.hide] = true }\n--: is(effects, Map(InterfaceMember, Boolean))\nreturn effects" }, { "notifier: " } },
	{ "metadata by something else", { notifier = NOTIFIER .. "local effects = { [function() end] = true }\n--: is(effects, Map(InterfaceMember, Boolean))\nreturn effects" }, { "notifier: " } },
	{ "a type before the interface that it names", { notifier = "--: Dependency = { notifier = Notifier }\n" .. INTERFACE }, {} },
	{ "interfaces that name each other", { notifier = "local A = {} --: is_interface(A)\nfunction A.get_b()\n\t--: returns(B)\nend\nlocal B = {} --: is_interface(B)\nfunction B.get_a()\n\t--: returns(A)\nend\nreturn { A = A, B = B }" }, {} },
	{ "the same member in two interfaces", { notifier = NOTIFIER .. "local Closable = {} --: is_interface(Closable); extends(Closable, Notifier)\nClosable.sender_name = Notifier.sender_name\nClosable.withdraw = Notifier.withdraw\nClosable.show = Notifier.show\nfunction Closable.close()\n\t--: returns()\nend\nreturn { Notifier = Notifier, Closable = Closable }",
		main = LOAD .. "local function use(closable)\n\t--: is(closable, notifiers.Closable)\n\t--: returns(notifiers.Notifier)\n\tclosable.close()\n\treturn closable\nend\nreturn use" }, {} },
	{ "extends without a member of the other", { notifier = NOTIFIER .. "local Closable = {} --: is_interface(Closable); extends(Closable, Notifier)\nClosable.show = Notifier.show\nreturn Closable" }, { "notifier: " } },

	{ "code in a member", { notifier = "local A = {} --: is_interface(A)\nfunction A.get()\n\t--: returns(Number)\n\treturn 1\nend\nreturn A" }, { "notifier: 'A.get' belongs to an interface, so" } },
	{ "a member without a signature", { notifier = "local A = {} --: is_interface(A)\nfunction A.get(a) end\nreturn A" }, { "notifier: other files get 'A.get'" } },
	{ "a member written with a colon", { notifier = "local A = {} --: is_interface(A)\nfunction A:get()\n\t--: returns()\nend\nreturn A" }, { "notifier: 'A.get' belongs to an interface, whose" } },
	{ "a member twice", { notifier = "local A = {} --: is_interface(A)\nfunction A.get()\n\t--: returns()\nend\nfunction A.get()\n\t--: returns()\nend\nreturn A" }, { "notifier: 'A.get' is defined" } },
	{ "a member without is_interface_field", { notifier = "local A = {} --: is_interface(A)\nA.name = {}\nreturn A" }, { "notifier: 'A.name' can't" } },
	{ "a member that a function sets", { notifier = "local A = {} --: is_interface(A)\nlocal function add()\n\t--: returns()\n\tfunction A.get() end\nend\nreturn { add, A }" }, { "notifier: 'A.get' can't" } },
	{ "is_interface of something else", { notifier = "local A = { a = 1 } --: is_interface(A)\nreturn A" }, { "notifier: 'is_interface' needs" } },
	{ "is_interface in a function", { notifier = "return function()\n\t--: returns()\n\tlocal A = {} --: is_interface(A)\nend" }, { "notifier: 'is_interface' needs" } },
	{ "is_interface_field without the member", { notifier = "local A = {} --: is_interface(A); is_interface_field(A.b, String)\nreturn A" }, { "notifier: 'is_interface_field' needs" } },
	{ "an interface with the name of a type", { notifier = "--: A = { b = Number }\nlocal A = {} --: is_interface(A)\nreturn A" }, { "notifier: the type 'A' is declared twice" } },

	-- Ways to create an object of an interface.
	{ "an annotated local", { notifier = INTERFACE, screen = LOAD .. "local one = " .. LITERAL .. " --: is(one, notifiers.Notifier)\nreturn one", main = 'return require("screen")' }, { "main loads screen" } },
	{ "under another name of the type", { notifier = INTERFACE, screen = LOAD .. "--: local Other = notifiers.Notifier\nlocal one = " .. LITERAL .. " --: is(one, Other)\nreturn one", main = 'return require("screen")' }, { "main loads screen" } },
	{ "as an argument", { notifier = INTERFACE, screen = LOAD .. "local function keep(one)\n\t--: is(one, notifiers.Notifier)\n\t--: returns(notifiers.Notifier)\n\treturn one\nend\nreturn keep(" .. LITERAL .. ")", main = 'return require("screen")' }, { "main loads screen" } },
	{ "as an optional item of a list", { notifier = INTERFACE, screen = LOAD .. "local all = { " .. LITERAL .. " } --: is(all, List(notifiers.Notifier))\nreturn { first = all }", main = 'return require("screen")' }, { "main loads screen" } },
	{ "in a callback of another type", { notifier = INTERFACE, screen = LOAD .. "--: Create = Function({}, { Optional(notifiers.Notifier) })\nlocal function create() return " .. LITERAL .. " end --: is(create, Create)\nreturn create", main = 'return require("screen")' }, { "main loads screen" } },
	{ "an instance of a class", { notifier = "local Counter = {} --: is_interface(Counter)\nCounter.count = {} --: is_interface_field(Counter.count, Number)\nreturn { Counter = Counter }",
		screen = LOAD .. "local Own = {}\nOwn.__index = Own\nfunction Own.new()\n\t--: returns(Own)\n\treturn setmetatable({ count = 1 }, Own)\nend\n--: extends(Own, notifiers.Counter)\nreturn Own", main = 'return require("screen")' }, { "main loads screen" } },
	{ "an own type that extends the interface", { notifier = INTERFACE, screen = LOAD .. "--: Own = { sender_name = String, withdraw = Optional(Function({}, {})), show = Function({ String, Rest(Number) }, { True, Nil }, { Nil, String }) }\n--: extends(Own, notifiers.Notifier)\nlocal one = " .. LITERAL .. " --: is(one, Own)\nreturn one",
		main = 'return require("screen")' }, { "main loads screen" } },
	{ "a type that a third file says extends it", { notifier = INTERFACE, screen = "--: Own = { sender_name = String, withdraw = Optional(Function({}, {})), show = Function({ String, Rest(Number) }, { True, Nil }, { Nil, String }) }\nlocal one = " .. LITERAL .. " --: is(one, Own)\nreturn { one = one }",
		middle = LOAD .. '--: local screens = require("screen")\n--: extends(screens.Own, notifiers.Notifier)\nreturn {}', main = 'return require("screen")' }, { "main loads screen" } },
	{ "a file that only passes it on", { notifier = INTERFACE, middle = LOAD .. "local M = {}\nfunction M.choose(one, other)\n\t--: is(one, notifiers.Notifier); is(other, Optional(notifiers.Notifier))\n\t--: returns(notifiers.Notifier)\n\tlocal all = { one, other } --: is(all, List(notifiers.Notifier))\n\treturn other or all[1] or one\nend\nreturn M", main = 'return require("middle")' }, {} },
	{ "a file between", { notifier = INTERFACE, screen = CONSTRUCTOR, middle = 'return { create = require("screen").create }', main = 'return require("middle")' }, { "middle loads screen" } },
	{ "an implementation beside the interface", { notifier = NOTIFIER .. "local one = " .. LITERAL .. " --: is(one, Notifier)\nreturn { Notifier = Notifier, one = one }", main = 'return require("notifier")' }, {} },

	-- Types that aren't declared as interfaces.
	{ "a type with a function", { notifier = "--: A = { get = Function({}, {}) }\nreturn {}", main = LOAD .. "local one = { get = function() end } --: is(one, notifiers.A)\nreturn one" }, { "notifier: undeclared A" } },
	{ "a type with a function in a record, a list and a named function type", { notifier = "--: Run = Function({}, {})\n--: A = { inner = { get = Function({}, {}) } }\n--: B = { all = List(Function({}, {})) }\n--: C = { run = Optional(Run) }\n--: D = { a = A }\nreturn {}",
		main = LOAD .. "local a = { inner = { get = function() end } } --: is(a, notifiers.A)\nlocal b = { all = {} } --: is(b, notifiers.B)\nlocal c = { run = nil } --: is(c, notifiers.C)\nlocal d = { a = a } --: is(d, notifiers.D)\nreturn { a, b, c, d }" }, { "notifier: undeclared A", "notifier: undeclared B", "notifier: undeclared C" } },
	{ "a generic type", { notifier = "--: function A(T) return { get = Function({}, { T }) } end\nreturn {}", main = LOAD .. "local one = { get = function() return 1 end } --: is(one, notifiers.A(Number))\nreturn one" }, { "notifier: undeclared A" } },
	{ "a generic type that is data", { notifier = "--: function A(T) return { get = Function({}, { T }) } end\n--: is_data_type(A)\nreturn {}", main = LOAD .. "local one = { get = function() return 1 end } --: is(one, notifiers.A(Number))\nreturn one" }, {} },
	{ "a case of a OneOf", { notifier = '--: A = { kind = "a", get = Function({}, {}) }\n--: B = { kind = "b" }\n--: Both = OneOf(A, B)\nreturn {}', main = LOAD .. 'local one = { kind = "a", get = function() end } --: is(one, notifiers.Both)\nreturn one' }, { "notifier: undeclared A" } },
	{ "a type that says that it's data", { notifier = "--: A = { get = Function({}, {}) }\n--: is_data_type(A)\nreturn {}", main = LOAD .. "local one = { get = function() end } --: is(one, notifiers.A)\nreturn one" }, {} },
	{ "a type without functions", { notifier = "--: A = { count = Number }\nreturn {}", main = LOAD .. "local one = { count = 1 } --: is(one, notifiers.A)\nreturn one" }, {} },
	{ "a type that only its own file creates", { notifier = "--: A = { get = Function({}, {}) }\nlocal one = { get = function() end } --: is(one, A)\nreturn { one = one }", main = LOAD .. "return notifiers.one" }, {} },
	{ "a type of a generated file", { notifier = "-- Generated by lua/bind/from_headers/write_bindings.lua\n--: A = { get = Function({}, {}) }\nreturn {}", main = LOAD .. "local one = { get = function() end } --: is(one, notifiers.A)\nreturn one" }, {} },
	{ "is_data_type of an interface", { notifier = NOTIFIER .. "--: is_data_type(Notifier)\nreturn Notifier" }, { "notifier: 'is_data_type' needs" } },
	{ "is_data_type of a type of another file", { notifier = "--: A = { get = Function({}, {}) }\nreturn {}", main = LOAD .. "--: local A = notifiers.A\n--: is_data_type(A)\nreturn notifiers" }, { "main: 'is_data_type' needs" } },
}

local config = { provided = outside.names, annotation_names = repository.annotation_names, module_roots = { { "", "" } }, unrestricted_files = {}, generated_file_patterns = repository.generated_file_patterns }
local failures = 0
for _, case in ipairs(CASES) do
	local name, sources, wanted = case[1], case[2], case[3]
	local paths = {}
	for module_name in pairs(sources) do paths[#paths + 1] = module_name .. ".lua" end
	table.sort(paths)
	-- keeps_all: as for the compiler, which keeps the files whole
	for _, keeps_all in ipairs({ false, true }) do
		local check = checker(config, outside.names, paths, function(path) return sources[path:sub(1, -5)] end, keeps_all)
		for _, path in ipairs(paths) do check(path) end
		local found = {}
		for _, one in ipairs(check.errors()) do found[#found + 1] = one.file:sub(1, -5) .. ": " .. one.message end
		local declarations = check.convention_declarations()
		for _, one in ipairs(declarations.loaded_implementation) do found[#found + 1] = one.file:sub(1, -5) .. " loads " .. one.name:sub(1, -5) end
		for _, one in ipairs(declarations.undeclared_interface) do found[#found + 1] = one.file:sub(1, -5) .. ": undeclared " .. one.name end
		local is_same = #found == #wanted
		for index, one in ipairs(wanted) do is_same = is_same and found[index]:sub(1, #one) == one end
		if not is_same then
			failures = failures + 1
			outside.print(("FAIL %s%s\n  expected: %s\n  got: %s"):format(name, keeps_all and ", kept whole" or "", table.concat(wanted, "; "), table.concat(found, "; ")))
		end
	end
end
outside.print(("interfaces: %d programs, %d failures"):format(#CASES, failures))
return failures == 0
