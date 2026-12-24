-- Programs for wrappers_test.lua: { name, source, expected, has_error_text? }
return {
{ name = "programs/logging", expected = "a | b | open(table, a) | open; read | 2", source = [====[
-- One object, and everything that comes through.
--: File = { read = Method({}, { String }) }
--: Folder = { open = Method({ String }, { File }), size = Method({}, { Number }) }

local function logged(object, lines)
	--: is(lines, List(String))
	return caretaker(object, function(name, call, ...)
		lines[#lines + 1] = name .. "(" .. table.concat(texts(...), ", ") .. ")"
		return call(...)
	end)
end
local function all_logged(object, lines)
	--: is(lines, List(String))
	return membrane(object, function(is_inward, name, call, ...)
		lines[#lines + 1] = (is_inward and "" or "out: ") .. name
		return call(...)
	end)
end

local Memory = {} --: extends(Memory, File)
Memory.__index = Memory
function Memory:read() return self.text end
local Disk = {} --: extends(Disk, Folder)
Disk.__index = Disk
function Disk:open(name)
	self.count = self.count + 1
	local file = setmetatable({ text = name }, Memory) --: is(file, File)
	return file
end
function Disk:size() return self.count end
local bare = setmetatable({ count = 0 }, Disk) --: is(bare, Folder)

local one, all = {}, {} --: is(one, List(String)) is(all, List(String))
local a = logged(bare, one):open("a"):read()
local b = all_logged(bare, all):open("b"):read()
return a, b, table.concat(one, "; "), table.concat(all, "; "), bare:size()
]====] },
{ name = "programs/narrowed", expected = "ab | nil | 1 | read 2 | nil", source = [====[
--: File = { read = Method({ Number }, { Optional(String) }), write = Method({ String }, {}), size = Method({}, { Number }) }

-- What isn't listed is refused, also what File gets later.
local function only_read(file, lines)
	--: is(file, File)
	--: is(lines, List(String))
	return caretaker(file, function(name, call, ...)
		return error("'" .. name .. "' isn't allowed")
	end, {
		read = function(call, self, count)
			lines[#lines + 1] = "read " .. count
			return call(self, count)
		end,
		size = function(call, self) return call(self) end,
	})
end

local Memory = {} --: extends(Memory, File)
Memory.__index = Memory
function Memory:read(count)
	if count > self:size() then return nil end
	return self.text:sub(1, count)
end
function Memory:write(text) self.text = self.text .. text end
function Memory:size() return #self.text end

local lines = {} --: is(lines, List(String))
local file = only_read(setmetatable({ text = "abc" }, Memory), lines)
local text = file:read(2)
local done, why = attempt(function() file:write("x") return true end)
return text, done, #lines, lines[1], file:read(9)
]====] },
{ name = "programs/reading_folder", expected = "a | nil | a", source = [====[
-- A folder to read only, and its files too: the names that are allowed, for all that goes through.
--: File = { read = Method({}, { String }), write = Method({ String }, {}) }
--: Folder = { open = Method({ String }, { File }), read_into = Method({ File }, {}) }

local function only(object, names)
	--: is(names, Map(String, Boolean))
	return membrane(object, function(is_inward, name, call, ...)
		if is_inward and not names[name] then return error("'" .. name .. "' isn't allowed") end
		return call(...)
	end)
end

local Memory = {} --: extends(Memory, File)
Memory.__index = Memory
function Memory:read() return self.text end
function Memory:write(text) self.text = text end
local Disk = {} --: extends(Disk, Folder)
Disk.__index = Disk
function Disk:open(name)
	self.text = name
	local file = setmetatable({ text = name }, Memory) --: is(file, File)
	return file
end
function Disk:read_into(file) file:write(self.text) end

local bare = setmetatable({ text = "disk" }, Disk) --: is(bare, Folder)
local folder = only(bare, { open = true, read = true, read_into = true })
local file = folder:open("a")
local written = attempt(function() file:write("b") return true end)
local mine = setmetatable({ text = "mine" }, Memory) --: is(mine, File)
folder:read_into(mine)
return file:read(), written, mine:read()
]====] },
{ name = "programs/reading", expected = "nil | 'write' isn't allowed | a | b", has_error_text = true, source = [====[
-- Narrowed to reading, where `read` calls `self:write()` inside.
--: File = { read = Method({}, { String }), write = Method({ String }, {}) }

local function only_read(file)
	--: is(file, File)
	return caretaker(file, function(name, call, ...)
		return error("'" .. name .. "' isn't allowed")
	end, { read = function(call, self) return call(self) end })
end

local Counting = {} --: extends(Counting, File)
Counting.__index = Counting
function Counting:read()
	self:write("+")
	return self.text
end
function Counting:write(text) self.text = self.text .. text end

local Plain = {} --: extends(Plain, File)
Plain.__index = Plain
function Plain:read() return self.text end
function Plain:write(text) self.text = text end

local counting = setmetatable({ text = "a" }, Counting)
local plain = setmetatable({ text = "b" }, Plain)
local good, why = attempt(function() return only_read(counting):read() end)
return good, why, counting.text, only_read(plain):read()
]====] },
{ name = "programs/revoked_inside", expected = "nil | 'open' was revoked | 1", has_error_text = true, source = [====[
-- Revoked while one of its methods is running.
local function revocable(object)
	local is_revoked = false
	local made = caretaker(object, function(name, call, ...)
		if is_revoked then error("'" .. name .. "' was revoked") end
		return call(...)
	end)
	return made, function() is_revoked = true end
end

local Door = {}
Door.__index = Door
function Door:open() self.opened = self.opened + 1 end
function Door:open_all(before_each) --: is(before_each, Function({ Number }, {}))
	for index = 1, 3 do
		before_each(index)
		self:open()
	end
end

local bare = setmetatable({ opened = 0 }, Door)
local door, revoke = revocable(bare)
local good, why = attempt(function()
	door:open_all(function(index) if index == 2 then revoke() end end)
	return true
end)
return good, why, bare.opened
]====] },
{ name = "programs/revoking", expected = "true | copied | true | true | true | true | copied | true | 2", source = [====[
-- A folder with all its files, in both directions.
--: File = { read = Method({}, { String }), write = Method({ String }, {}), delete = Method({}, {}) }
--: Folder = { open = Method({ String }, { File }), all = Method({}, { Given(List(File)) }), on_open = Method({ Function({ File }, {}) }, {}), copy_to = Method({ File }, {}) }

local function revocable(object)
	local is_revoked = false
	local made = membrane(object, function(is_inward, name, call, ...)
		if is_revoked then error("'" .. name .. "' was revoked") end
		return call(...)
	end)
	return made, function() is_revoked = true end
end

local Memory = {} --: extends(Memory, File)
Memory.__index = Memory
function Memory:read() return self.text end
function Memory:write(text) self.text = text end
function Memory:delete() self.text = "deleted" end

local Disk = {} --: extends(Disk, Folder)
Disk.__index = Disk
function Disk:open(name)
	local file = setmetatable({ text = name }, Memory) --: is(file, File)
	self.files[#self.files + 1] = file
	for _, listener in ipairs(self.listeners) do listener(file) end
	return file
end
function Disk:all()
	local list = {} --: is(list, List(File))
	for index, file in ipairs(self.files) do list[index] = file end
	return list
end
function Disk:on_open(listener) self.listeners[#self.listeners + 1] = listener end
function Disk:copy_to(file)
	self.target = file
	file:write("copied")
end
function Disk:again() self.target:write("again") end

local function failed(action) --: is(action, Function({}, {}))
	return attempt(function() action() return true end) == nil
end

local files = {} --: is(files, List(File))
local listeners = {} --: is(listeners, List(Function({ File }, {})))
local mine = setmetatable({ text = "mine" }, Memory) --: is(mine, File)
local disk = setmetatable({ files = files, listeners = listeners, target = mine }, Disk)
local bare = disk --: is(bare, Folder)
local folder, revoke = revocable(bare)

local heard = mine
folder:on_open(function(file) heard = file end)
local a = folder:open("a")
local list = folder:all()
local same = list[1] == a and heard == a
local outside = setmetatable({ text = "outside" }, Memory) --: is(outside, File)
folder:copy_to(outside)
local copied = outside:read()
revoke()
return same, copied, failed(function() a:read() end), failed(function() for _, file in ipairs(list) do file:read() end end), failed(function() heard:write("x") end),
	failed(function() disk:again() end), outside:read(), failed(function() bare:open("b") end), #files
]====] },
{ name = "programs/twice", expected = "2 | 2sum 1sum 2sum 1sum 2leaf 1leaf 2leaf 1leaf | true | 2 | 10", source = [====[
-- A class whose methods call each other, wrapped twice.
local lines = {} --: is(lines, List(String))

local function logged(object, by)
	--: is(by, String)
	return caretaker(object, function(name, call, ...)
		lines[#lines + 1] = by .. name
		return call(...)
	end)
end

local Tree = {}
Tree.__index = Tree
function Tree:leaf(n) --: is(n, Number)
	self.leaves = self.leaves + 1
	return n
end
function Tree:sum(n)
	if n == 0 then return self:leaf(1) end
	return self:sum(n - 1) + self:leaf(n)
end
function Tree:me() return self end

local bare = setmetatable({ leaves = 0 }, Tree)
local tree = logged(logged(bare, "1"), "2")
local sum = tree:sum(1)
return sum, table.concat(lines, " "), tree:me() == tree, bare:sum(1), #lines
]====] },
{ name = "programs/undo", expected = "abc | 0 | abc | ac | 0", source = [====[
--: Undo = { name = String, back = Function({}, {}) }

-- Before each call that changes something, keeps how to get back.
local function undoable(object, save, changes, history)
	--: is(save, Function({}, { Function({}, {}) }))
	--: is(changes, Function({ String }, { Boolean }))
	--: is(history, List(Undo))
	return caretaker(object, function(name, call, ...)
		if changes(name) then
			history[#history + 1] = { name = name, back = save() }
		end
		return call(...)
	end)
end

local function undo(history)
	--: is(history, List(Undo))
	local last = table.remove(history)
	if last then last.back() end
end

local Text = {}
Text.__index = Text
function Text:insert(at, more)
	--: is(at, Number)
	self.value = self.value:sub(1, at) .. more .. self.value:sub(at + 1)
end
function Text:clear() self.value = "" end
function Text:length() return #self.value end
function Text:save()
	local value = self.value
	return function() self.value = value end
end

local history = {} --: is(history, List(Undo))
local bare = setmetatable({ value = "ac" }, Text)
local text = undoable(bare, function() return bare:save() end,
	function(name) return name == "insert" or name == "clear" end, history)
text:insert(1, "b")
local first = text.value
text:clear()
local empty = text:length()
undo(history)
local second = text.value
undo(history)
return first, empty, second, text.value, #history
]====] },
{ name = "programs/undo_nested", expected = "3 | ababc | abab | nil | too long", has_error_text = true, source = [====[
-- One step for each change from outside, also when a change is made of others or fails.
local function undoable(object, save, changes, history)
	--: is(save, Function({}, { Function({}, {}) }))
	--: is(changes, Function({ String }, { Boolean }))
	--: is(history, List(Function({}, {})))
	local depth = 0
	local function after(_, why) --: is(_, String) is(why, Optional(String))
		depth = depth - 1
	end
	return caretaker(object, function(name, call, ...)
		if not changes(name) then return call(...) end
		if depth == 0 then history[#history + 1] = save() end
		depth = depth + 1
		return finally(after, name, call, ...)
	end)
end
local Text = {}
Text.__index = Text
function Text:insert(more) --: is(more, String)
	if #more > 3 then error("too long") end
	self.value = self.value .. more
end
function Text:twice(more) self:insert(more) self:insert(more) end
function Text:save()
	local value = self.value
	return function() self.value = value end
end
local history = {} --: is(history, List(Function({}, {})))
local bare = setmetatable({ value = "" }, Text)
local text = undoable(bare, function() return bare:save() end, function(name) return name == "insert" or name == "twice" end, history)
text:twice("ab")
local good, why = attempt(function() text:twice("long") return true end)
text:insert("c")
local steps, value = #history, bare.value
for _ = 1, 2 do
	local last = table.remove(history)
	if last then last() end
end
return steps, value, bare.value, good, why
]====] },
{ name = "good/01_record", expected = "true | abc | 15 | no | true | on_click();on_click =(function);on_click(a);on_click =();on_click(c);label =(no);press(5)", source = [====[
local lines = {} --: is(lines, List(String))
local function logged(object)
	return caretaker(object, function(name, call, ...)
		lines[#lines + 1] = name .. "(" .. table.concat(texts(...), ",") .. ")"
		return call(...)
	end)
end
--: Button = { label = String, press = Function({ Number }, { Number }), on_click = Optional(Function({ String }, {})) }
local clicked = ""
local button = { label = "ok", press = function(n) return n * 2 end } --: is(button, Button)
local shown = logged(button)
local before = shown.on_click == nil
shown.on_click = function(text) clicked = clicked .. text end
local f = shown.on_click
if f then f("a") end
local g = button.on_click
if g then g("b") end
shown.on_click = nil
if f then f("c") end
button.press = function(n) return n * 3 end
shown.label = "no"
return before, clicked, shown.press(5), button.label, button.on_click == nil, table.concat(lines, ";")
]====] },
{ name = "good/02_self_calls", expected = "3 | 3 | three(table);two(table);one();one();three(table)", source = [====[
local lines = {} --: is(lines, List(String))
local function logged(object)
	return caretaker(object, function(name, call, ...)
		lines[#lines + 1] = name .. "(" .. table.concat(texts(...), ",") .. ")"
		return call(...)
	end)
end
local M = {}
function M.one() return 1 end
function M:two() return self.one() + self.one() end
function M:three() return self:two() + M.one() end
local w = logged(M)
return w:three(), w.three(M), table.concat(lines, ";")
]====] },
{ name = "good/03_nested", expected = "6 | x | 116 | 102 | 116 | add(table,5);add(table,5);join(table,table);join(table,table);total();add(table,100);join(table,table);join(table,table);add(table,100);add(table,100);none(table);none(table);total();total()", source = [====[
local lines = {} --: is(lines, List(String))
local function logged(object)
	return caretaker(object, function(name, call, ...)
		lines[#lines + 1] = name .. "(" .. table.concat(texts(...), ",") .. ")"
		return call(...)
	end)
end
local C = {}
C.__index = C
function C:add(n) self.total = self.total + n return self.total, "x" end
function C:join(other) self.total = self.total + other.total other:add(100) end
function C:none() end
local function new(n) return setmetatable({ total = n }, C) end
local function twice(o) return logged(logged(o)) end
local a, b = new(1), new(2)
local wa, wb = twice(a), logged(b)
local n, x = wa:add(5)
wa:join(wb)
wa:join(wa)
wa:none()
return n, x, a.total, b.total, wa.total, table.concat(lines, ";")
]====] },
{ name = "good/04_special_entry", expected = "2 | s | 50 | 50", source = [====[
local lines = {} --: is(lines, List(String))
local function logged(object)
	return caretaker(object, function(name, call, ...)
		lines[#lines + 1] = name .. "(" .. table.concat(texts(...), ",") .. ")"
		return call(...)
	end)
end
local M = {}
function M.get(n) --: is(n, Number)
	return n, "s" end
function M:me(n) --: is(n, Number)
	return n end
local w = caretaker(M, function(name, call, ...) return call(...) end, {
	get = function(call, n) return call(n + 1) end, me = function(call, self, n) local a = self.get(n) return call(self, a * 10) end })
local a, b = w.get(1)
return a, b, w:me(4), w.me(M, 5)
]====] },
{ name = "good/05_optional", expected = "p | q | true | true | why | pair(false);find(table);find(table,2);find(table,3) | 0", source = [====[
local lines = {} --: is(lines, List(String))
local function logged(object)
	return caretaker(object, function(name, call, ...)
		lines[#lines + 1] = name .. "(" .. table.concat(texts(...), ",") .. ")"
		return call(...)
	end)
end
local M = {}
function M.find(xs, from) --: is(xs, List(String))
	--: is(from, Optional(Number))
	return xs[from or 1] end
function M.pair(a) --: is(a, Boolean)
	if a then return "yes", nil end return nil, "why" end
local w = logged(M)
local xs = {} --: is(xs, List(String))
xs[1], xs[2] = "p", "q"
local a, b = w.pair(false)
return w.find(xs), w.find(xs, 2), w.find(xs, 3) == nil, a == nil, b, table.concat(lines, ";"):gsub("0x%x+", "")
]====] },
{ name = "good/06_folder", expected = "aa | 1 | 0 | read(table);count;read(table);count", source = [====[
local lines = {} --: is(lines, List(String))
local function logged(object)
	return caretaker(object, function(name, call, ...)
		lines[#lines + 1] = name .. "(" .. table.concat(texts(...), ",") .. ")"
		return call(...)
	end)
end
--: File = { read = Method({}, { String }) }
--: Folder = { open = Method({ String }, { File }), remove = Method({ File }, {}), all = Method({}, { List(File) }), count = Method({}, { Number }) }
local Memory = {} --: extends(Memory, File)
Memory.__index = Memory
function Memory:read() return self.text end
local Disk = {} --: extends(Disk, Folder)
Disk.__index = Disk
function Disk:open(name)
	local file = setmetatable({ text = name }, Memory) --: is(file, File)
	self.files[file] = true
	self.n = self.n + 1
	return file
end
function Disk:remove(file) if self.files[file] then self.files[file] = nil self.n = self.n - 1 end end
function Disk:all()
	local list = {} --: is(list, List(File))
	for file in pairs(self.files) do list[#list + 1] = file end
	return list
end
function Disk:count() return self.n end
local function logged_folder(folder) --: is(folder, Folder)
	local bare = weak_map() --: is(bare, Map(File, File))
	local function hide(file)
		local made = logged(file)
		bare[made] = file
		return made
	end
	return caretaker(folder, function(name, call, ...)
		lines[#lines + 1] = name
		return call(...)
	end, {
		open = function(call, self, name) return hide(call(self, name)) end,
		remove = function(call, self, file) call(self, bare[file] or file) end,
		all = function(call, self)
			local list = {} --: is(list, List(File))
			for index, file in ipairs(call(self)) do list[index] = hide(file) end
			return list
		end,
	})
end
local d = setmetatable({ files = {}, n = 0 }, Disk) --: is(d, Folder)
local w = logged_folder(d)
local f = w:open("a")
local text = f:read()
local n = w:count()
for _, one in ipairs(w:all()) do text = text .. one:read() end
w:remove(f)
return text, n, w:count(), table.concat(lines, ";")
]====] },
{ name = "good/07_retry", expected = "x2 | y4 | nil | 4 | 2", source = [====[
--: Net = { get = Method({ String }, { String }) }
local function finish(count, ...) --: is(count, List(Number))
	count[1] = (count[1] ?? 0) + 1 return ... end
local tries = {} --: is(tries, List(Number))
local function limited(o, most) --: is(most, Number)
	local n = 0
	return caretaker(o, function(name, call, ...)
		n = n + 1
		if n > most then error("too many calls") end
		if name == "get" then call(...) end
		return finish(tries, call(...))
	end) end
local N = {} --: extends(N, Net)
N.__index = N
function N:get(url) self.n = self.n + 1 return url .. self.n end
local bare = setmetatable({ n = 0 }, N)
local net = limited(bare, 2) --: is(net, Net)
local a, b = net:get("x"), net:get("y")
local c, why = attempt(function() return net:get("z") end)
return a, b, c, bare.n, tries[1]
]====] },
{ name = "good/08_iterator", expected = "6 | A | 5", source = [====[
local lines = {} --: is(lines, List(String))
local function logged(object)
	return caretaker(object, function(name, call, ...)
		lines[#lines + 1] = name .. "(" .. table.concat(texts(...), ",") .. ")"
		return call(...)
	end)
end
local M = {}
local n = 0
function M.next() n = n + 1 if n < 4 then return n end end
function M.shout(text, rest) --: is(text, String)
	--: is(rest, Optional(String))
	return text:upper() end
local w = logged(M)
local total = 0
for x in w.next do total = total + x end
local s = ("a-b"):gsub("(%a)-(%a)", w.shout)
return total, s, #lines
]====] },
{ name = "good/09_library_and_recursion", expected = "2 | 1 | 120 | 9", source = [====[
local M = {}
M.floor = math.floor
M.abs = math.abs
function M.fact(n) if n < 2 then return 1 end return n * M.fact(n - 1) end
local n = 0
local function layers(o, count)
	if count == 0 then return o end
	return layers(caretaker(o, function(name, call, ...) n = n + 1 return call(...) end), count - 1)
end
local w = layers(M, 3)
return w.floor(2.5), w.abs(-1), w.fact(5), n
]====] },
{ name = "good/10_guard_constant", expected = "1", source = [====[
local function revocable(o) local gone = false return caretaker(o, function(name, call, ...) if gone then error("gone") end return call(...) end), function() gone = true end end
local M = { }
M.limit = 3
function M.go() return 1 end
local w = revocable(M)
return w.go()
]====] },
{ name = "good/11_another_name", expected = "1", source = [====[
local lines = {} --: is(lines, List(String))
--: File = { read = Method({ Number }, { String }), write = Method({ String }, {}) }
local Memory = {} --: extends(Memory, File)
Memory.__index = Memory
function Memory:read(count) return self.text:sub(1, count) end
function Memory:write(text) self.text = text end
local function new() return setmetatable({ text = "abc" }, Memory) end
local function done(...) return ... end
local f = done
return 1
]====] },
{ name = "good/13_self_goes_on", expected = "1 | 2 | 3 | nil | hang ring me ring to ring", source = [====[
local lines = {} --: is(lines, List(String))
--: Bell = { ring = Method({}, { Number }), hang = Method({ Tower }, {}), me = Method({}, { Bell }), to = Method({ Function({ Bell }, {}) }, {}) }
--: Tower = { take = Method({ Bell }, {}), strike = Method({}, { Number }) }
local Iron = {} --: extends(Iron, Bell)
Iron.__index = Iron
function Iron:ring() self.rung = self.rung + 1 return self.rung end
function Iron:hang(tower) tower:take(self) end
function Iron:me() return self end
function Iron:to(use) use(self) end
local Stone = {} --: extends(Stone, Tower)
Stone.__index = Stone
function Stone:take(bell) self.bell = bell end
function Stone:strike() return self.bell:ring() end
local iron = setmetatable({ rung = 0 }, Iron) --: is(iron, Bell)
local tower = setmetatable({ bell = iron }, Stone) --: is(tower, Tower)
local is_revoked = false
local bell = caretaker(iron, function(name, call, ...)
	if is_revoked then error("revoked") end
	lines[#lines + 1] = name
	return call(...)
end)
bell:hang(tower)
local struck, again = tower:strike(), bell:me():ring()
local got = iron
bell:to(function(b) got = b end)
local rung = got:ring()
is_revoked = true
local good, why = attempt(function() return tower:strike() end)
return struck, again, rung, good, table.concat(lines, " ")
]====] },
{ name = "good/14_self_returned", expected = "1", source = [====[
--: File = { read = Method({}, { String }) }
local Memory = {} --: extends(Memory, File)
Memory.__index = Memory
function Memory:read() return self.text end
local function new() local m = setmetatable({ text = "a" }, Memory) --: is(m, File)
	return m end
local around = 1
--: Me = { me = Method({}, { Me }), n = Method({}, { Number }) }
local M = {} --: extends(M, Me)
M.__index = M
function M:me() return self end
function M:n() return 1 end
local m = setmetatable({}, M) --: is(m, Me)
local w = caretaker(m, function(name, call, ...) return call(...) end, { me = function(call, self) call(self) return self end })
return w:me():n()
]====] },
{ name = "good/15_self_goes_on_membrane", expected = "1 | 2 | 3 | nil | hang take ring me ring to a function ring", source = [====[
local lines = {} --: is(lines, List(String))
--: Bell = { ring = Method({}, { Number }), hang = Method({ Tower }, {}), me = Method({}, { Bell }), to = Method({ Function({ Bell }, {}) }, {}) }
--: Tower = { take = Method({ Bell }, {}), strike = Method({}, { Number }) }
local Iron = {} --: extends(Iron, Bell)
Iron.__index = Iron
function Iron:ring() self.rung = self.rung + 1 return self.rung end
function Iron:hang(tower) tower:take(self) end
function Iron:me() return self end
function Iron:to(use) use(self) end
local Stone = {} --: extends(Stone, Tower)
Stone.__index = Stone
function Stone:take(bell) self.bell = bell end
function Stone:strike() return self.bell:ring() end
local iron = setmetatable({ rung = 0 }, Iron) --: is(iron, Bell)
local tower = setmetatable({ bell = iron }, Stone) --: is(tower, Tower)
local is_revoked = false
local bell = membrane(iron, function(_, name, call, ...)
	if is_revoked then error("revoked") end
	lines[#lines + 1] = name
	return call(...)
end)
bell:hang(tower)
local struck, again = tower:strike(), bell:me():ring()
local got = iron
bell:to(function(b) got = b end)
local rung = got:ring()
is_revoked = true
local good, why = attempt(function() return tower:strike() end)
return struck, again, rung, good, table.concat(lines, " ")
]====] },
{ name = "good/16_given_found_by_itself", expected = "file 1file 2 | all read read", source = [====[
-- A class that is wrapped itself, without a declared type.
local File = {}
File.__index = File
function File:read() return self.text end
local Folder = {}
Folder.__index = Folder
function Folder:all()
	local list = {}
	for index = 1, self.count do list[index] = setmetatable({ text = "file " .. index }, File) end
	return list
end
local calls = {} --: is(calls, List(String))
local safe = membrane(setmetatable({ count = 2 }, Folder), function(is_inward, name, call, ...)
	calls[#calls + 1] = name
	return call(...)
end)
local text = ""
for _, file in ipairs(safe:all()) do text = text .. file:read() end
return text, table.concat(calls, " ")
]====] },
{ name = "good/2_06_field_map", expected = "1", source = [====[
--: File = { read = Method({}, { String }) }
local Memory = {} --: extends(Memory, File)
Memory.__index = Memory
function Memory:read() return self.text end
local function new() local m = setmetatable({ text = "a" }, Memory) --: is(m, File)
	return m end
local around = 1
local D = {}
D.__index = D
function D:add(file) --: is(file, File)
	self.files[#self.files + 1] = file end
local list = {} --: is(list, List(File))
local w = caretaker(setmetatable({ files = list }, D), function(name, call, ...) return call(...) end)
w:add(new())
return 1
]====] },
{ name = "good/2_17_guard_class", expected = "a", source = [====[
local lines = {} --: is(lines, List(String))
--: File = { read = Method({ Number }, { String }), write = Method({ String }, {}) }
local Memory = {} --: extends(Memory, File)
Memory.__index = Memory
function Memory:read(count) return self.text:sub(1, count) end
function Memory:write(text) self.text = text end
local function new() return setmetatable({ text = "abc" }, Memory) end
local o = membrane(new(), function(_, name, call, ...) return call(...) end)
return o:read(1)
]====] },
{ name = "good/2_18_guard_result", expected = "a", source = [====[
local lines = {} --: is(lines, List(String))
--: File = { read = Method({ Number }, { String }), write = Method({ String }, {}) }
local Memory = {} --: extends(Memory, File)
Memory.__index = Memory
function Memory:read(count) return self.text:sub(1, count) end
function Memory:write(text) self.text = text end
local function new() return setmetatable({ text = "abc" }, Memory) end
--: Folder = { open = Method({ String }, { File }) }
local Disk = {} --: extends(Disk, Folder)
Disk.__index = Disk
function Disk:open(name) return new() end
local function revocable(o) return membrane(o, function(_, name, call, ...) return call(...) end) end
local d = setmetatable({}, Disk) --: is(d, Folder)
return revocable(d):open("x"):read(1)
]====] },
{ name = "good/2_40_guard_callback", expected = "false", source = [====[
local function revocable(o) local gone = false return membrane(o, function(_, name, call, ...) if gone then error("gone") end return call(...) end), function() gone = true end end
local M = {}
function M.each(f) --: is(f, Function({ Number }, {}))
	f(1) end
return revocable(M).each == nil
]====] },
{ name = "good/2_41_guard_self", expected = "1", source = [====[
local function revocable(o) local gone = false return membrane(o, function(_, name, call, ...) if gone then error("gone") end return call(...) end), function() gone = true end end
local M = {}
function M.go() return 1 end
function M:me() --: is_function(M.me, { M }, { M })
	return self end
local w = revocable(M)
return w.go()
]====] },
{ name = "good/2_44_guard_record", expected = "x", source = [====[
local function revocable(o) local gone = false return membrane(o, function(_, name, call, ...) if gone then error("gone") end return call(...) end), function() gone = true end end
--: File = { read = Function({}, { String }) }
local f = { read = function() return "x" end } --: is(f, File)
local w = revocable(f)
return w.read()
]====] },
{ name = "good/2_45_guard_through_generic", expected = "1", source = [====[
local function revocable(o) local gone = false return membrane(o, function(_, name, call, ...) if gone then error("gone") end return call(...) end), function() gone = true end end
local C = {}
C.__index = C
function C:go() return self.n end
local function twice(o) local a, b = revocable(o) return a end
return twice(setmetatable({ n = 1 }, C)):go()
]====] },
{ name = "good/2_46_guard_after_wrap", expected = "1", source = [====[
local function revocable(o) local gone = false return membrane(o, function(_, name, call, ...) if gone then error("gone") end return call(...) end), function() gone = true end end
local C = {}
C.__index = C
function C:go() return self.n end
local function both(o) local a = revocable(membrane(o, function(_, name, call, ...) return call(...) end)) return a end
return both(setmetatable({ n = 1 }, C)):go()
]====] },
{ name = "attacks/01_identity", expected = "true | true | true | true | false | 0 | 0", source = [====[
--: File = { read = Method({}, { String }), write = Method({ String }, {}), me = Method({}, { File }) }
--: Folder = { open = Method({ String }, { File }), all = Method({}, { Given(List(File)) }), remove = Method({ File }, { Boolean }), add = Method({ File }, {}), find = Method({ String }, { Optional(File) }), each = Method({ Function({ File }, {}) }, {}), opener = Method({}, { Function({ String }, { File }) }), take = Method({ Given(List(File)) }, {}), count = Method({}, { Number }) }
local Memory = {} --: extends(Memory, File)
Memory.__index = Memory
function Memory:read() return self.text end
function Memory:write(text) self.text = text end
function Memory:me() return self end
local Disk = {} --: extends(Disk, Folder)
Disk.__index = Disk
function Disk:open(name)
	local file = setmetatable({ text = name }, Memory) --: is(file, File)
	self.files[#self.files + 1] = file
	self.known[file] = name
	return file
end
function Disk:all()
	local list = {} --: is(list, List(File))
	for index, file in ipairs(self.files) do list[index] = file end
	return list
end
function Disk:remove(file)
	for index, one in ipairs(self.files) do
		if one == file then table.remove(self.files, index) self.known[file] = nil return true end
	end
	return false
end
function Disk:add(file) self.files[#self.files + 1] = file end
function Disk:find(name)
	for file, one in pairs(self.known) do if one == name then return file end end
	return nil
end
function Disk:each(use) for _, file in ipairs(self.files) do use(file) end end
function Disk:opener() return function(name) return self:open(name) end end
function Disk:take(list) for _, file in ipairs(list) do self:add(file) end end
function Disk:count() return #self.files end
function Disk:write_all(text) --: is(text, String)
	for _, file in ipairs(self.files) do file:write(text) end end
local function new_disk()
	local files = {} --: is(files, List(File))
	local known = weak_map() --: is(known, Map(File, String))
	return setmetatable({ files = files, known = known }, Disk)
end
local function new_file(text) --: is(text, String)
	local file = setmetatable({ text = text }, Memory) --: is(file, File)
	return file
end
local function revocable(object)
	local is_revoked = false
	local made = membrane(object, function(is_inward, name, call, ...)
		if is_revoked then error("revoked") end
		return call(...)
	end)
	return made, function() is_revoked = true end
end
local function failed(action) --: is(action, Function({}, {}))
	return attempt(function() action() return true end) == nil
end
local disk = new_disk()
local bare = disk --: is(bare, Folder)
local folder = revocable(bare)
local a, mine = folder:open("a"), new_file("mine")
folder:add(mine)
local found = folder:find("a")
local ok = found == a and a:me() == a
local again = false
folder:each(function(file) if file == mine then again = true end end)
-- outside, mine is itself again; inside, `remove` finds both
return ok, again, folder:remove(a), folder:remove(mine), folder:remove(mine), folder:count(), bare:count()
]====] },
{ name = "attacks/02_two_membranes", expected = "false | a | true | true | false | true | 3", source = [====[
--: File = { read = Method({}, { String }), write = Method({ String }, {}), me = Method({}, { File }) }
--: Folder = { open = Method({ String }, { File }), all = Method({}, { Given(List(File)) }), remove = Method({ File }, { Boolean }), add = Method({ File }, {}), find = Method({ String }, { Optional(File) }), each = Method({ Function({ File }, {}) }, {}), opener = Method({}, { Function({ String }, { File }) }), take = Method({ Given(List(File)) }, {}), count = Method({}, { Number }) }
local Memory = {} --: extends(Memory, File)
Memory.__index = Memory
function Memory:read() return self.text end
function Memory:write(text) self.text = text end
function Memory:me() return self end
local Disk = {} --: extends(Disk, Folder)
Disk.__index = Disk
function Disk:open(name)
	local file = setmetatable({ text = name }, Memory) --: is(file, File)
	self.files[#self.files + 1] = file
	self.known[file] = name
	return file
end
function Disk:all()
	local list = {} --: is(list, List(File))
	for index, file in ipairs(self.files) do list[index] = file end
	return list
end
function Disk:remove(file)
	for index, one in ipairs(self.files) do
		if one == file then table.remove(self.files, index) self.known[file] = nil return true end
	end
	return false
end
function Disk:add(file) self.files[#self.files + 1] = file end
function Disk:find(name)
	for file, one in pairs(self.known) do if one == name then return file end end
	return nil
end
function Disk:each(use) for _, file in ipairs(self.files) do use(file) end end
function Disk:opener() return function(name) return self:open(name) end end
function Disk:take(list) for _, file in ipairs(list) do self:add(file) end end
function Disk:count() return #self.files end
function Disk:write_all(text) --: is(text, String)
	for _, file in ipairs(self.files) do file:write(text) end end
local function new_disk()
	local files = {} --: is(files, List(File))
	local known = weak_map() --: is(known, Map(File, String))
	return setmetatable({ files = files, known = known }, Disk)
end
local function new_file(text) --: is(text, String)
	local file = setmetatable({ text = text }, Memory) --: is(file, File)
	return file
end
local function revocable(object)
	local is_revoked = false
	local made = membrane(object, function(is_inward, name, call, ...)
		if is_revoked then error("revoked") end
		return call(...)
	end)
	return made, function() is_revoked = true end
end
local function failed(action) --: is(action, Function({}, {}))
	return attempt(function() action() return true end) == nil
end
-- Two callers of one folder swap files. Each file goes with the membrane it came through.
local bare = new_disk() --: is(bare, Folder)
local for_ann, revoke_ann = revocable(bare)
local for_bob, revoke_bob = revocable(bare)
local file = for_ann:open("a")
local known = for_bob:remove(file)
for_bob:add(file)
local through_both = file
for_bob:each(function(one) through_both = one end)
local read, same = through_both:read(), through_both == file
revoke_ann()
local dead, others = failed(function() file:read() end), failed(function() for_bob:open("b") end)
revoke_bob()
return known, read, same, dead, others, failed(function() for_bob:open("c") end), bare:count()
]====] },
{ name = "attacks/03_nested", expected = "true | true | b | true", source = [====[
--: File = { read = Method({}, { String }), write = Method({ String }, {}), me = Method({}, { File }) }
--: Folder = { open = Method({ String }, { File }), all = Method({}, { Given(List(File)) }), remove = Method({ File }, { Boolean }), add = Method({ File }, {}), find = Method({ String }, { Optional(File) }), each = Method({ Function({ File }, {}) }, {}), opener = Method({}, { Function({ String }, { File }) }), take = Method({ Given(List(File)) }, {}), count = Method({}, { Number }) }
local Memory = {} --: extends(Memory, File)
Memory.__index = Memory
function Memory:read() return self.text end
function Memory:write(text) self.text = text end
function Memory:me() return self end
local Disk = {} --: extends(Disk, Folder)
Disk.__index = Disk
function Disk:open(name)
	local file = setmetatable({ text = name }, Memory) --: is(file, File)
	self.files[#self.files + 1] = file
	self.known[file] = name
	return file
end
function Disk:all()
	local list = {} --: is(list, List(File))
	for index, file in ipairs(self.files) do list[index] = file end
	return list
end
function Disk:remove(file)
	for index, one in ipairs(self.files) do
		if one == file then table.remove(self.files, index) self.known[file] = nil return true end
	end
	return false
end
function Disk:add(file) self.files[#self.files + 1] = file end
function Disk:find(name)
	for file, one in pairs(self.known) do if one == name then return file end end
	return nil
end
function Disk:each(use) for _, file in ipairs(self.files) do use(file) end end
function Disk:opener() return function(name) return self:open(name) end end
function Disk:take(list) for _, file in ipairs(list) do self:add(file) end end
function Disk:count() return #self.files end
function Disk:write_all(text) --: is(text, String)
	for _, file in ipairs(self.files) do file:write(text) end end
local function new_disk()
	local files = {} --: is(files, List(File))
	local known = weak_map() --: is(known, Map(File, String))
	return setmetatable({ files = files, known = known }, Disk)
end
local function new_file(text) --: is(text, String)
	local file = setmetatable({ text = text }, Memory) --: is(file, File)
	return file
end
local function revocable(object)
	local is_revoked = false
	local made = membrane(object, function(is_inward, name, call, ...)
		if is_revoked then error("revoked") end
		return call(...)
	end)
	return made, function() is_revoked = true end
end
local function failed(action) --: is(action, Function({}, {}))
	return attempt(function() action() return true end) == nil
end
-- One membrane around another: revoking either of them ends it.
local bare = new_disk() --: is(bare, Folder)
local inner, revoke_inner = revocable(bare)
local outer, revoke_outer = revocable(inner)
local a = outer:open("a")
local ok = a == outer:find("a") and a:me() == a and outer:remove(a) and bare:count() == 0
local b = inner:open("b")
revoke_outer()
local first, still = failed(function() a:read() end), b:read()
revoke_inner()
return ok, first, still, failed(function() b:read() end)
]====] },
{ name = "attacks/04_callback", expected = "true | 1 | 1 | 2", source = [====[
--: File = { read = Method({}, { String }), write = Method({ String }, {}), me = Method({}, { File }) }
--: Folder = { open = Method({ String }, { File }), all = Method({}, { Given(List(File)) }), remove = Method({ File }, { Boolean }), add = Method({ File }, {}), find = Method({ String }, { Optional(File) }), each = Method({ Function({ File }, {}) }, {}), opener = Method({}, { Function({ String }, { File }) }), take = Method({ Given(List(File)) }, {}), count = Method({}, { Number }) }
local Memory = {} --: extends(Memory, File)
Memory.__index = Memory
function Memory:read() return self.text end
function Memory:write(text) self.text = text end
function Memory:me() return self end
local Disk = {} --: extends(Disk, Folder)
Disk.__index = Disk
function Disk:open(name)
	local file = setmetatable({ text = name }, Memory) --: is(file, File)
	self.files[#self.files + 1] = file
	self.known[file] = name
	return file
end
function Disk:all()
	local list = {} --: is(list, List(File))
	for index, file in ipairs(self.files) do list[index] = file end
	return list
end
function Disk:remove(file)
	for index, one in ipairs(self.files) do
		if one == file then table.remove(self.files, index) self.known[file] = nil return true end
	end
	return false
end
function Disk:add(file) self.files[#self.files + 1] = file end
function Disk:find(name)
	for file, one in pairs(self.known) do if one == name then return file end end
	return nil
end
function Disk:each(use) for _, file in ipairs(self.files) do use(file) end end
function Disk:opener() return function(name) return self:open(name) end end
function Disk:take(list) for _, file in ipairs(list) do self:add(file) end end
function Disk:count() return #self.files end
function Disk:write_all(text) --: is(text, String)
	for _, file in ipairs(self.files) do file:write(text) end end
local function new_disk()
	local files = {} --: is(files, List(File))
	local known = weak_map() --: is(known, Map(File, String))
	return setmetatable({ files = files, known = known }, Disk)
end
local function new_file(text) --: is(text, String)
	local file = setmetatable({ text = text }, Memory) --: is(file, File)
	return file
end
local function revocable(object)
	local is_revoked = false
	local made = membrane(object, function(is_inward, name, call, ...)
		if is_revoked then error("revoked") end
		return call(...)
	end)
	return made, function() is_revoked = true end
end
local function failed(action) --: is(action, Function({}, {}))
	return attempt(function() action() return true end) == nil
end
-- Revoked during a callback, and what the callback kept.
local disk = new_disk()
local bare = disk --: is(bare, Folder)
local folder, revoke = revocable(bare)
folder:open("a") folder:open("b")
local kept, count = {}, 0 --: is(kept, List(File))
local all = failed(function() folder:each(function(file) count = count + 1 kept[count] = file if count == 1 then revoke() end end) end)
local dead = 0
for _, file in ipairs(kept) do if failed(function() file:read() end) then dead = dead + 1 end end
return all, count, dead, bare:count()
]====] },
{ name = "attacks/05_function_value", expected = "true | true | true | 1", source = [====[
--: File = { read = Method({}, { String }), write = Method({ String }, {}), me = Method({}, { File }) }
--: Folder = { open = Method({ String }, { File }), all = Method({}, { Given(List(File)) }), remove = Method({ File }, { Boolean }), add = Method({ File }, {}), find = Method({ String }, { Optional(File) }), each = Method({ Function({ File }, {}) }, {}), opener = Method({}, { Function({ String }, { File }) }), take = Method({ Given(List(File)) }, {}), count = Method({}, { Number }) }
local Memory = {} --: extends(Memory, File)
Memory.__index = Memory
function Memory:read() return self.text end
function Memory:write(text) self.text = text end
function Memory:me() return self end
local Disk = {} --: extends(Disk, Folder)
Disk.__index = Disk
function Disk:open(name)
	local file = setmetatable({ text = name }, Memory) --: is(file, File)
	self.files[#self.files + 1] = file
	self.known[file] = name
	return file
end
function Disk:all()
	local list = {} --: is(list, List(File))
	for index, file in ipairs(self.files) do list[index] = file end
	return list
end
function Disk:remove(file)
	for index, one in ipairs(self.files) do
		if one == file then table.remove(self.files, index) self.known[file] = nil return true end
	end
	return false
end
function Disk:add(file) self.files[#self.files + 1] = file end
function Disk:find(name)
	for file, one in pairs(self.known) do if one == name then return file end end
	return nil
end
function Disk:each(use) for _, file in ipairs(self.files) do use(file) end end
function Disk:opener() return function(name) return self:open(name) end end
function Disk:take(list) for _, file in ipairs(list) do self:add(file) end end
function Disk:count() return #self.files end
function Disk:write_all(text) --: is(text, String)
	for _, file in ipairs(self.files) do file:write(text) end end
local function new_disk()
	local files = {} --: is(files, List(File))
	local known = weak_map() --: is(known, Map(File, String))
	return setmetatable({ files = files, known = known }, Disk)
end
local function new_file(text) --: is(text, String)
	local file = setmetatable({ text = text }, Memory) --: is(file, File)
	return file
end
local function revocable(object)
	local is_revoked = false
	local made = membrane(object, function(is_inward, name, call, ...)
		if is_revoked then error("revoked") end
		return call(...)
	end)
	return made, function() is_revoked = true end
end
local function failed(action) --: is(action, Function({}, {}))
	return attempt(function() action() return true end) == nil
end
-- A function that was handed out as a value, and a method read as one.
local bare = new_disk() --: is(bare, Folder)
local folder, revoke = revocable(bare)
local open = folder:opener()
local file = open("a")
local same = file == folder:find("a")
revoke()
return same, failed(function() open("b") end), failed(function() file:read() end), bare:count()
]====] },
{ name = "attacks/06_inside_keeps", expected = "xx | true | x | x", source = [====[
--: File = { read = Method({}, { String }), write = Method({ String }, {}), me = Method({}, { File }) }
--: Folder = { open = Method({ String }, { File }), all = Method({}, { Given(List(File)) }), remove = Method({ File }, { Boolean }), add = Method({ File }, {}), find = Method({ String }, { Optional(File) }), each = Method({ Function({ File }, {}) }, {}), opener = Method({}, { Function({ String }, { File }) }), take = Method({ Given(List(File)) }, {}), count = Method({}, { Number }) }
local Memory = {} --: extends(Memory, File)
Memory.__index = Memory
function Memory:read() return self.text end
function Memory:write(text) self.text = text end
function Memory:me() return self end
local Disk = {} --: extends(Disk, Folder)
Disk.__index = Disk
function Disk:open(name)
	local file = setmetatable({ text = name }, Memory) --: is(file, File)
	self.files[#self.files + 1] = file
	self.known[file] = name
	return file
end
function Disk:all()
	local list = {} --: is(list, List(File))
	for index, file in ipairs(self.files) do list[index] = file end
	return list
end
function Disk:remove(file)
	for index, one in ipairs(self.files) do
		if one == file then table.remove(self.files, index) self.known[file] = nil return true end
	end
	return false
end
function Disk:add(file) self.files[#self.files + 1] = file end
function Disk:find(name)
	for file, one in pairs(self.known) do if one == name then return file end end
	return nil
end
function Disk:each(use) for _, file in ipairs(self.files) do use(file) end end
function Disk:opener() return function(name) return self:open(name) end end
function Disk:take(list) for _, file in ipairs(list) do self:add(file) end end
function Disk:count() return #self.files end
function Disk:write_all(text) --: is(text, String)
	for _, file in ipairs(self.files) do file:write(text) end end
local function new_disk()
	local files = {} --: is(files, List(File))
	local known = weak_map() --: is(known, Map(File, String))
	return setmetatable({ files = files, known = known }, Disk)
end
local function new_file(text) --: is(text, String)
	local file = setmetatable({ text = text }, Memory) --: is(file, File)
	return file
end
local function revocable(object)
	local is_revoked = false
	local made = membrane(object, function(is_inward, name, call, ...)
		if is_revoked then error("revoked") end
		return call(...)
	end)
	return made, function() is_revoked = true end
end
local function failed(action) --: is(action, Function({}, {}))
	return attempt(function() action() return true end) == nil
end
-- What the caller handed in is of no use for the inside either after revoking.
local disk = new_disk()
local bare = disk --: is(bare, Folder)
local folder, revoke = revocable(bare)
local mine, other = new_file("mine"), new_file("other")
folder:add(mine)
folder:take({ other })
disk:write_all("x")
local before = mine:read() .. other:read()
revoke()
return before, failed(function() disk:write_all("y") end), mine:read(), other:read()
]====] },
{ name = "attacks/07_error", expected = "error: 'error' takes a String first, but 'file' is a File", source = [====[
--: File = { read = Method({}, { String }), write = Method({ String }, {}), me = Method({}, { File }) }
--: Folder = { open = Method({ String }, { File }), all = Method({}, { Given(List(File)) }), remove = Method({ File }, { Boolean }), add = Method({ File }, {}), find = Method({ String }, { Optional(File) }), each = Method({ Function({ File }, {}) }, {}), opener = Method({}, { Function({ String }, { File }) }), take = Method({ Given(List(File)) }, {}), count = Method({}, { Number }) }
local Memory = {} --: extends(Memory, File)
Memory.__index = Memory
function Memory:read() return self.text end
function Memory:write(text) self.text = text end
function Memory:me() return self end
local Disk = {} --: extends(Disk, Folder)
Disk.__index = Disk
function Disk:open(name)
	local file = setmetatable({ text = name }, Memory) --: is(file, File)
	self.files[#self.files + 1] = file
	self.known[file] = name
	return file
end
function Disk:all()
	local list = {} --: is(list, List(File))
	for index, file in ipairs(self.files) do list[index] = file end
	return list
end
function Disk:remove(file)
	for index, one in ipairs(self.files) do
		if one == file then table.remove(self.files, index) self.known[file] = nil return true end
	end
	return false
end
function Disk:add(file) self.files[#self.files + 1] = file end
function Disk:find(name)
	for file, one in pairs(self.known) do if one == name then return file end end
	return nil
end
function Disk:each(use) for _, file in ipairs(self.files) do use(file) end end
function Disk:opener() return function(name) return self:open(name) end end
function Disk:take(list) for _, file in ipairs(list) do self:add(file) end end
function Disk:count() return #self.files end
function Disk:write_all(text) --: is(text, String)
	for _, file in ipairs(self.files) do file:write(text) end end
local function new_disk()
	local files = {} --: is(files, List(File))
	local known = weak_map() --: is(known, Map(File, String))
	return setmetatable({ files = files, known = known }, Disk)
end
local function new_file(text) --: is(text, String)
	local file = setmetatable({ text = text }, Memory) --: is(file, File)
	return file
end
local function revocable(object)
	local is_revoked = false
	local made = membrane(object, function(is_inward, name, call, ...)
		if is_revoked then error("revoked") end
		return call(...)
	end)
	return made, function() is_revoked = true end
end
local function failed(action) --: is(action, Function({}, {}))
	return attempt(function() action() return true end) == nil
end
-- Errors carry only text.
local bare = new_disk() --: is(bare, Folder)
local folder = revocable(bare)
local good, why = attempt(function() folder:each(function(file) error(file) end) return true end)
return good
]====] },
{ name = "attacks/08_self_known", expected = "error: 'self' of a wrapped Child is the wrapper, so 'node == self.one' takes it for another object, and a Node can be a Child", source = [====[
--: File = { read = Method({}, { String }), write = Method({ String }, {}), same = Method({ File }, { Boolean }), me = Method({}, { File }) }
--: Folder = { open = Method({ String }, { File }), all = Method({}, { Given(List(File)) }), remove = Method({ File }, { Boolean }), add = Method({ File }, {}), find = Method({ String }, { Optional(File) }), each = Method({ Function({ File }, {}) }, {}), opener = Method({}, { Function({ String }, { File }) }), take = Method({ Given(List(File)) }, {}), count = Method({}, { Number }) }
local Memory = {} --: extends(Memory, File)
Memory.__index = Memory
function Memory:read() return self.text end
function Memory:write(text) self.text = text end
function Memory:same(other) return self == other end
function Memory:me() return self end
local Disk = {} --: extends(Disk, Folder)
Disk.__index = Disk
function Disk:open(name)
	local file = setmetatable({ text = name }, Memory) --: is(file, File)
	self.files[#self.files + 1] = file
	self.known[file] = name
	return file
end
function Disk:all()
	local list = {} --: is(list, List(File))
	for index, file in ipairs(self.files) do list[index] = file end
	return list
end
function Disk:remove(file)
	for index, one in ipairs(self.files) do
		if one == file then table.remove(self.files, index) self.known[file] = nil return true end
	end
	return false
end
function Disk:add(file) self.files[#self.files + 1] = file end
function Disk:find(name)
	for file, one in pairs(self.known) do if one == name then return file end end
	return nil
end
function Disk:each(use) for _, file in ipairs(self.files) do use(file) end end
function Disk:opener() return function(name) return self:open(name) end end
function Disk:take(list) for _, file in ipairs(list) do self:add(file) end end
function Disk:count() return #self.files end
function Disk:write_all(text) --: is(text, String)
	for _, file in ipairs(self.files) do file:write(text) end end
local function new_disk()
	local files = {} --: is(files, List(File))
	local known = weak_map() --: is(known, Map(File, String))
	return setmetatable({ files = files, known = known }, Disk)
end
local function new_file(text) --: is(text, String)
	local file = setmetatable({ text = text }, Memory) --: is(file, File)
	return file
end
local function revocable(object)
	local is_revoked = false
	local made = membrane(object, function(is_inward, name, call, ...)
		if is_revoked then error("revoked") end
		return call(...)
	end)
	return made, function() is_revoked = true end
end
local function failed(action) --: is(action, Function({}, {}))
	return attempt(function() action() return true end) == nil
end
-- A method that hands `self` to an object that knows the file from before.
--: Node = { close = Method({}, { Boolean }), me = Method({}, { Node }) }
local Child = {} --: extends(Child, Node)
Child.__index = Child
function Child:close() return self.owner:remove(self) end
function Child:me() return self end
--: Parent = { child = Method({}, { Node }), remove = Method({ Node }, { Boolean }) }
local Root = {} --: extends(Root, Parent)
Root.__index = Root
function Root:child() return self.one end
function Root:remove(node) return node == self.one end
local E1 = {} --: extends(E1, Node)
E1.__index = E1
function E1:close() return false end
function E1:me() return self end
local none = setmetatable({}, E1) --: is(none, Node)
local root = setmetatable({ one = none }, Root)
local parent = root --: is(parent, Parent)
local child = setmetatable({ owner = parent }, Child) --: is(child, Node)
root.one = child
local safe = revocable(parent)
return child:close(), safe:child():close(), safe:remove(safe:child())
]====] },
{ name = "attacks/09_weak_and_data", expected = "2 | 2 | 1", source = [====[
--: File = { read = Method({}, { String }), write = Method({ String }, {}), me = Method({}, { File }) }
--: Folder = { open = Method({ String }, { File }), all = Method({}, { Given(List(File)) }), remove = Method({ File }, { Boolean }), add = Method({ File }, {}), find = Method({ String }, { Optional(File) }), each = Method({ Function({ File }, {}) }, {}), opener = Method({}, { Function({ String }, { File }) }), take = Method({ Given(List(File)) }, {}), count = Method({}, { Number }) }
local Memory = {} --: extends(Memory, File)
Memory.__index = Memory
function Memory:read() return self.text end
function Memory:write(text) self.text = text end
function Memory:me() return self end
local Disk = {} --: extends(Disk, Folder)
Disk.__index = Disk
function Disk:open(name)
	local file = setmetatable({ text = name }, Memory) --: is(file, File)
	self.files[#self.files + 1] = file
	self.known[file] = name
	return file
end
function Disk:all()
	local list = {} --: is(list, List(File))
	for index, file in ipairs(self.files) do list[index] = file end
	return list
end
function Disk:remove(file)
	for index, one in ipairs(self.files) do
		if one == file then table.remove(self.files, index) self.known[file] = nil return true end
	end
	return false
end
function Disk:add(file) self.files[#self.files + 1] = file end
function Disk:find(name)
	for file, one in pairs(self.known) do if one == name then return file end end
	return nil
end
function Disk:each(use) for _, file in ipairs(self.files) do use(file) end end
function Disk:opener() return function(name) return self:open(name) end end
function Disk:take(list) for _, file in ipairs(list) do self:add(file) end end
function Disk:count() return #self.files end
function Disk:write_all(text) --: is(text, String)
	for _, file in ipairs(self.files) do file:write(text) end end
local function new_disk()
	local files = {} --: is(files, List(File))
	local known = weak_map() --: is(known, Map(File, String))
	return setmetatable({ files = files, known = known }, Disk)
end
local function new_file(text) --: is(text, String)
	local file = setmetatable({ text = text }, Memory) --: is(file, File)
	return file
end
local function revocable(object)
	local is_revoked = false
	local made = membrane(object, function(is_inward, name, call, ...)
		if is_revoked then error("revoked") end
		return call(...)
	end)
	return made, function() is_revoked = true end
end
local function failed(action) --: is(action, Function({}, {}))
	return attempt(function() action() return true end) == nil
end
-- Data goes through as it is, also a weak map and an empty list.
--: Notes = { numbers = Method({}, { List(Number) }), texts = Method({}, { Map(String, Number) }) }
local N = {} --: extends(N, Notes)
N.__index = N
function N:numbers() return self.list end
function N:texts() return self.map end
local list, map = {}, weak_map() --: is(list, List(Number)) is(map, Map(String, Number))
local notes = setmetatable({ list = list, map = map }, N) --: is(notes, Notes)
local safe = revocable(notes)
safe:numbers()[1] = 5
list[2] = 6
safe:texts()["a"] = 1
local count = 0
for _ in pairs(safe:texts()) do count = count + 1 end
return #list, #safe:numbers(), count
]====] },
{ name = "attacks/10_fields", expected = "true | true | true | true | true | true | inside", source = [====[
--: File = { read = Method({}, { String }), write = Method({ String }, {}), me = Method({}, { File }) }
--: Folder = { open = Method({ String }, { File }), all = Method({}, { Given(List(File)) }), remove = Method({ File }, { Boolean }), add = Method({ File }, {}), find = Method({ String }, { Optional(File) }), each = Method({ Function({ File }, {}) }, {}), opener = Method({}, { Function({ String }, { File }) }), take = Method({ Given(List(File)) }, {}), count = Method({}, { Number }) }
local Memory = {} --: extends(Memory, File)
Memory.__index = Memory
function Memory:read() return self.text end
function Memory:write(text) self.text = text end
function Memory:me() return self end
local Disk = {} --: extends(Disk, Folder)
Disk.__index = Disk
function Disk:open(name)
	local file = setmetatable({ text = name }, Memory) --: is(file, File)
	self.files[#self.files + 1] = file
	self.known[file] = name
	return file
end
function Disk:all()
	local list = {} --: is(list, List(File))
	for index, file in ipairs(self.files) do list[index] = file end
	return list
end
function Disk:remove(file)
	for index, one in ipairs(self.files) do
		if one == file then table.remove(self.files, index) self.known[file] = nil return true end
	end
	return false
end
function Disk:add(file) self.files[#self.files + 1] = file end
function Disk:find(name)
	for file, one in pairs(self.known) do if one == name then return file end end
	return nil
end
function Disk:each(use) for _, file in ipairs(self.files) do use(file) end end
function Disk:opener() return function(name) return self:open(name) end end
function Disk:take(list) for _, file in ipairs(list) do self:add(file) end end
function Disk:count() return #self.files end
function Disk:write_all(text) --: is(text, String)
	for _, file in ipairs(self.files) do file:write(text) end end
local function new_disk()
	local files = {} --: is(files, List(File))
	local known = weak_map() --: is(known, Map(File, String))
	return setmetatable({ files = files, known = known }, Disk)
end
local function new_file(text) --: is(text, String)
	local file = setmetatable({ text = text }, Memory) --: is(file, File)
	return file
end
local function revocable(object)
	local is_revoked = false
	local made = membrane(object, function(is_inward, name, call, ...)
		if is_revoked then error("revoked") end
		return call(...)
	end)
	return made, function() is_revoked = true end
end
local function failed(action) --: is(action, Function({}, {}))
	return attempt(function() action() return true end) == nil
end
-- Fields that hold objects and functions, read and assigned from outside, after an exchange in both directions.
--: Box = { content = File, on_open = Optional(Function({ File }, {})), open = Method({}, { File }) }
local Case = {} --: extends(Case, Box)
Case.__index = Case
function Case:open()
	local on_open = self.on_open
	if on_open then on_open(self.content) end
	return self.content
end
local inside = new_file("inside")
local case = setmetatable({ content = inside, on_open = nil }, Case) --: is(case, Box)
local box, revoke = revocable(case)
local content, mine = box.content, new_file("mine")
local first = box:open() == content
box.content = mine
local back = box.content == mine
local got = mine
box.on_open = function(file) got = file end
box.content = content
box:open()
local whole = case.content == inside and got == content
revoke()
return first, back, whole, failed(function() local _ = box.content end), failed(function() box.content = mine end),
	failed(function() got:read() end), case.content:read()
]====] },
{ name = "self/01_key", expected = "error: 'self' of a wrapped Child is the wrapper, so 'kept[self]' takes it for another object", source = [====[
--: Node = { close = Method({}, { Boolean }) }
--: Owner = { remove = Method({ Node }, { Boolean }) }
local Child = {} --: extends(Child, Node)
Child.__index = Child
local kept = weak_map() --: is(kept, Map(Node, Boolean))
function Child:close() kept[self] = true return kept[self] == true end
local first = setmetatable({}, Child)
local wrapped = caretaker(first, function(name, call, ...) return call(...) end)
return wrapped:close()
]====] },
{ name = "self/02_generic_compares", expected = "error: 'self' of a wrapped Child is the wrapper, so 'one == wanted' takes it for another object", source = [====[
--: Node = { close = Method({}, { Boolean }) }
--: Owner = { remove = Method({ Node }, { Boolean }) }
local Child = {} --: extends(Child, Node)
Child.__index = Child
local function has(list, wanted)
	for _, one in ipairs(list) do if one == wanted then return true end end
	return false
end
local all = {} --: is(all, List(Node))
function Child:close() return has(all, self) end
local first = setmetatable({}, Child)
local wrapped = caretaker(first, function(name, call, ...) return call(...) end)
all[1] = first
return first:close(), wrapped:close()
]====] },
{ name = "self/03_generic_wraps", expected = "error: 'self' of a wrapped Child is the wrapper, so 'one == wanted' takes it for another object, and a Node can be a Child", source = [====[
--: Node = { close = Method({}, { Boolean }) }
--: Owner = { remove = Method({ Node }, { Boolean }) }
local Child = {} --: extends(Child, Node)
Child.__index = Child
local function has(list, wanted)
	for _, one in ipairs(list) do if one == wanted then return true end end
	return false
end
local function has_too(list, wanted) return has(list, wanted) end
local function logged(object) return caretaker(object, function(name, call, ...) return call(...) end) end
local all = {} --: is(all, List(Node))
function Child:close() return has_too(all, self) end
local first = setmetatable({}, Child)
all[1] = first
local as_node = first --: is(as_node, Node)
local wrapped = logged(as_node)
return first:close(), wrapped:close()
]====] },
{ name = "self/04_compares_itself", expected = "error: 'self' of a wrapped Child is the wrapper, so 'self == self.twin' takes it for another object, and a Node can be a Child", source = [====[
--: Node = { close = Method({}, { Boolean }) }
--: Owner = { remove = Method({ Node }, { Boolean }) }
local Child = {} --: extends(Child, Node)
Child.__index = Child
function Child:close() return self == self.twin end
local first = setmetatable({ twin = nil }, Child)
first.twin = first
local as_node = first --: is(as_node, Node)
local wrapped = caretaker(as_node, function(name, call, ...) return call(...) end)
return first:close(), wrapped:close()
]====] },
{ name = "self/05_within_a_membrane", expected = "error: 'self' of a wrapped Child is the wrapper, so 'node == self.one' takes it for another object", source = [====[
--: Node = { close = Method({}, { Boolean }) }
--: Owner = { remove = Method({ Node }, { Boolean }) }
local Child = {} --: extends(Child, Node)
Child.__index = Child
local Root = {} --: extends(Root, Owner)
Root.__index = Root
function Root:remove(node) return node == self.one end
function Child:close() return self.owner:remove(self) end
--: Shop = { child = Method({}, { Node }) }
local Corner = {} --: extends(Corner, Shop)
Corner.__index = Corner
function Corner:child() return self.one end
local root = setmetatable({ one = nil }, Root)
local child = setmetatable({ owner = root }, Child)
root.one = child
local corner = setmetatable({ one = child }, Corner)
local shop = membrane(corner, function(_, name, call, ...) return call(...) end)
return child:close(), shop:child():close()
]====] },
{ name = "self/06_returns_itself", expected = "true | true | false", source = [====[
--: Node = { close = Method({}, { Boolean }) }
--: Owner = { remove = Method({ Node }, { Boolean }) }
local Child = {} --: extends(Child, Node)
Child.__index = Child
function Child:me() return self end
function Child:close() return self:me():open() end
function Child:open() return true end
local first = setmetatable({}, Child)
local wrapped = caretaker(first, function(name, call, ...) return call(...) end)
return wrapped:close(), wrapped:me() == wrapped, wrapped == first
]====] },
{ name = "self/07_another_class", expected = "true | true", source = [====[
--: Node = { close = Method({}, { Boolean }) }
--: Owner = { remove = Method({ Node }, { Boolean }) }
local Child = {} --: extends(Child, Node)
Child.__index = Child
local Other = {} --: extends(Other, Node)
Other.__index = Other
function Other:close() return self == self.twin end
function Child:close() return true end
local first, other = setmetatable({}, Child), setmetatable({ twin = nil }, Other)
other.twin = other
local wrapped = caretaker(first, function(name, call, ...) return call(...) end)
return wrapped:close(), other:close()
]====] },
{ name = "self/08_handed_on_only", expected = "true | a", source = [====[
--: Node = { close = Method({}, { Boolean }) }
--: Owner = { remove = Method({ Node }, { Boolean }) }
local Child = {} --: extends(Child, Node)
Child.__index = Child
local names = {} --: is(names, List(String))
local function note(node) names[#names + 1] = node.name end
function Child:close() note(self) return #names == 1 end
local first = setmetatable({ name = "a" }, Child)
local wrapped = caretaker(first, function(name, call, ...) return call(...) end)
return wrapped:close(), names[1]
]====] },
{ name = "self/09_in_a_closure", expected = "error: 'self' of a wrapped Child is the wrapper, so 'me() == self.twin' takes it for another object", source = [====[
--: Node = { close = Method({}, { Boolean }) }
local Child = {} --: extends(Child, Node)
Child.__index = Child
function Child:close()
	local function me() return self end
	return me() == self.twin
end
local first = setmetatable({ twin = nil }, Child)
first.twin = first
local wrapped = caretaker(first, function(name, call, ...) return call(...) end)
return first:close(), wrapped:close()
]====] },
{ name = "self/10_three_files", expected = "error: 'self' of a wrapped Child is the wrapper, so 'one == other' takes it for another object, and a Node can be a Child", source = [====[
-- file: nodes
--: Node = { close = Method({}, { Boolean }) }
local M = {}
local Child = {} --: extends(Child, Node)
Child.__index = Child
function Child:close()
	return self.owner:remove(self)
end
local Root = {}
Root.__index = Root
function Root:remove(node) --: is(node, Node)
	return M.is_same(node, self.one)
end
function M.is_same(one, other) return one == other end
function M.new()
	local root = setmetatable({ one = nil }, Root)
	local child = setmetatable({ owner = root }, Child)
	root.one = child
	return child
end
return M
-- file: wraps
local M = {}
function M.logged(object)
	return caretaker(object, function(name, call, ...) return call(...) end)
end
return M
-- file: main
local nodes, wraps = require("nodes"), require("wraps")
local node = nodes.new() --: is(node, nodes.Node)
return wraps.logged(node):close()
]====] },
{ name = "self/11_key_is_read", expected = "error: 'self' of a wrapped Child is the wrapper, so 'self.names[self]' takes it for another object", source = [====[
--: Node = { close = Method({}, { Boolean }) }
local Child = {} --: extends(Child, Node)
Child.__index = Child
function Child:close() return self.names[self] ~= nil end
local names = weak_map() --: is(names, Map(Child, String))
local first = setmetatable({ names = names }, Child)
local second = setmetatable({ names = { [first] = "a" } }, Child)
local wrapped = caretaker(second, function(name, call, ...) return call(...) end)
return wrapped:close()
]====] },
{ name = "bad/01_no_args", expected = "error: 'call' takes exactly '...', all that the function was called with", source = [====[
local lines = {} --: is(lines, List(String))
--: File = { read = Method({ Number }, { String }), write = Method({ String }, {}) }
local Memory = {} --: extends(Memory, File)
Memory.__index = Memory
function Memory:read(count) return self.text:sub(1, count) end
function Memory:write(text) self.text = text end
local function new() return setmetatable({ text = "abc" }, Memory) end
local function w(o) return caretaker(o, function(name, call, ...) return call() end) end
return w(new()):read(1)
]====] },
{ name = "bad/02_extra_arg", expected = "error: nothing is known about '...', not even how many there are: it can only be handed on whole", source = [====[
local lines = {} --: is(lines, List(String))
--: File = { read = Method({ Number }, { String }), write = Method({ String }, {}) }
local Memory = {} --: extends(Memory, File)
Memory.__index = Memory
function Memory:read(count) return self.text:sub(1, count) end
function Memory:write(text) self.text = text end
local function new() return setmetatable({ text = "abc" }, Memory) end
local function w(o) return caretaker(o, function(name, call, ...) return call(name, ...) end) end
return w(new()):read(1)
]====] },
{ name = "bad/03_dropped", expected = "error: this function has to return exactly what 'call' gives, as in 'return call(...)', but nothing is returned at its end", source = [====[
local lines = {} --: is(lines, List(String))
--: File = { read = Method({ Number }, { String }), write = Method({ String }, {}) }
local Memory = {} --: extends(Memory, File)
Memory.__index = Memory
function Memory:read(count) return self.text:sub(1, count) end
function Memory:write(text) self.text = text end
local function new() return setmetatable({ text = "abc" }, Memory) end
local function w(o) return caretaker(o, function(name, call, ...) call(...) end) end
return w(new()):read(1)
]====] },
{ name = "bad/04_own_result", expected = "error: this function has to return exactly what 'call' gives, as in 'return call(...)'", source = [====[
local lines = {} --: is(lines, List(String))
--: File = { read = Method({ Number }, { String }), write = Method({ String }, {}) }
local Memory = {} --: extends(Memory, File)
Memory.__index = Memory
function Memory:read(count) return self.text:sub(1, count) end
function Memory:write(text) self.text = text end
local function new() return setmetatable({ text = "abc" }, Memory) end
local function w(o) return caretaker(o, function(name, call, ...) return "x" end) end
return w(new()):read(1)
]====] },
{ name = "bad/05_result_local", expected = "error: nothing is known about what 'call(...)' gives, not even how many: it can only be handed on whole", source = [====[
local lines = {} --: is(lines, List(String))
--: File = { read = Method({ Number }, { String }), write = Method({ String }, {}) }
local Memory = {} --: extends(Memory, File)
Memory.__index = Memory
function Memory:read(count) return self.text:sub(1, count) end
function Memory:write(text) self.text = text end
local function new() return setmetatable({ text = "abc" }, Memory) end
local function w(o) return caretaker(o, function(name, call, ...) local r = call(...) return r end) end
return w(new()):read(1)
]====] },
{ name = "bad/06_added_result", expected = "error: this function has to return exactly what 'call' gives, as in 'return call(...)'", source = [====[
local lines = {} --: is(lines, List(String))
--: File = { read = Method({ Number }, { String }), write = Method({ String }, {}) }
local Memory = {} --: extends(Memory, File)
Memory.__index = Memory
function Memory:read(count) return self.text:sub(1, count) end
function Memory:write(text) self.text = text end
local function new() return setmetatable({ text = "abc" }, Memory) end
local function w(o) return caretaker(o, function(name, call, ...) return 1, call(...) end) end
return w(new()):read(1)
]====] },
{ name = "bad/07_only_one", expected = "error: nothing is known about what 'call(...)' gives, not even how many: it can only be handed on whole", source = [====[
local lines = {} --: is(lines, List(String))
--: File = { read = Method({ Number }, { String }), write = Method({ String }, {}) }
local Memory = {} --: extends(Memory, File)
Memory.__index = Memory
function Memory:read(count) return self.text:sub(1, count) end
function Memory:write(text) self.text = text end
local function new() return setmetatable({ text = "abc" }, Memory) end
local function w(o) return caretaker(o, function(name, call, ...) return (call(...)) end) end
return w(new()):read(1)
]====] },
{ name = "bad/08_returns_args", expected = "error: this function has to return exactly what 'call' gives, as in 'return call(...)'", source = [====[
local lines = {} --: is(lines, List(String))
--: File = { read = Method({ Number }, { String }), write = Method({ String }, {}) }
local Memory = {} --: extends(Memory, File)
Memory.__index = Memory
function Memory:read(count) return self.text:sub(1, count) end
function Memory:write(text) self.text = text end
local function new() return setmetatable({ text = "abc" }, Memory) end
local function w(o) return caretaker(o, function(name, call, ...) return ... end) end
return w(new()):read(1)
]====] },
{ name = "bad/09_some_paths", expected = "error: this function has to return exactly what 'call' gives, as in 'return call(...)', but nothing is returned at its end", source = [====[
local lines = {} --: is(lines, List(String))
--: File = { read = Method({ Number }, { String }), write = Method({ String }, {}) }
local Memory = {} --: extends(Memory, File)
Memory.__index = Memory
function Memory:read(count) return self.text:sub(1, count) end
function Memory:write(text) self.text = text end
local function new() return setmetatable({ text = "abc" }, Memory) end
local function w(o) return caretaker(o, function(name, call, ...) if name == "read" then return call(...) end end) end
return w(new()):read(1)
]====] },
{ name = "bad/10_no_functions", expected = "error: 'w' takes an object, something with functions, but 'song' is a Song, which has none, or none that is always there", source = [====[
local lines = {} --: is(lines, List(String))
--: File = { read = Method({ Number }, { String }), write = Method({ String }, {}) }
local Memory = {} --: extends(Memory, File)
Memory.__index = Memory
function Memory:read(count) return self.text:sub(1, count) end
function Memory:write(text) self.text = text end
local function new() return setmetatable({ text = "abc" }, Memory) end
--: Song = { name = String }
local function w(o) return caretaker(o, function(name, call, ...) return call(...) end) end
local song = { name = "x" } --: is(song, Song)
return w(song).name
]====] },
{ name = "bad/11_number", expected = "error: 'w' takes an object, something with functions, but 3 is a Number", source = [====[
local lines = {} --: is(lines, List(String))
--: File = { read = Method({ Number }, { String }), write = Method({ String }, {}) }
local Memory = {} --: extends(Memory, File)
Memory.__index = Memory
function Memory:read(count) return self.text:sub(1, count) end
function Memory:write(text) self.text = text end
local function new() return setmetatable({ text = "abc" }, Memory) end
local function w(o) return caretaker(o, function(name, call, ...) return call(...) end) end
return w(3)
]====] },
{ name = "bad/12_list", expected = "error: 'w' takes an object, something with functions, but 'lines' is a List(String)", source = [====[
local lines = {} --: is(lines, List(String))
--: File = { read = Method({ Number }, { String }), write = Method({ String }, {}) }
local Memory = {} --: extends(Memory, File)
Memory.__index = Memory
function Memory:read(count) return self.text:sub(1, count) end
function Memory:write(text) self.text = text end
local function new() return setmetatable({ text = "abc" }, Memory) end
local function w(o) return caretaker(o, function(name, call, ...) return call(...) end) end
return #w(lines)
]====] },
{ name = "bad/13_optional", expected = "error: 'find(true)' may be nil", source = [====[
local lines = {} --: is(lines, List(String))
--: File = { read = Method({ Number }, { String }), write = Method({ String }, {}) }
local Memory = {} --: extends(Memory, File)
Memory.__index = Memory
function Memory:read(count) return self.text:sub(1, count) end
function Memory:write(text) self.text = text end
local function new() return setmetatable({ text = "abc" }, Memory) end
local function find(x) if x then return new() end end
local o = caretaker(find(true), function(name, call, ...) return call(...) end)
return 1
]====] },
{ name = "bad/14_typo", expected = "error: File has no function 'raed'", source = [====[
local lines = {} --: is(lines, List(String))
--: File = { read = Method({ Number }, { String }), write = Method({ String }, {}) }
local Memory = {} --: extends(Memory, File)
Memory.__index = Memory
function Memory:read(count) return self.text:sub(1, count) end
function Memory:write(text) self.text = text end
local function new() return setmetatable({ text = "abc" }, Memory) end
local f = new() --: is(f, File)
local o = caretaker(f, function(name, call, ...) return call(...) end, { raed = function(self, n) return self:read(n) end })
return o:read(1)
]====] },
{ name = "bad/15_special_wrong", expected = "error: what stands for 'read' takes 'call', 'self' and 1 argument, but this function takes 2 parameters", source = [====[
local lines = {} --: is(lines, List(String))
--: File = { read = Method({ Number }, { String }), write = Method({ String }, {}) }
local Memory = {} --: extends(Memory, File)
Memory.__index = Memory
function Memory:read(count) return self.text:sub(1, count) end
function Memory:write(text) self.text = text end
local function new() return setmetatable({ text = "abc" }, Memory) end
local f = new() --: is(f, File)
local o = caretaker(f, function(name, call, ...) return call(...) end, { read = function(self, n) return n end })
return o:read(1)
]====] },
{ name = "bad/16_special_params", expected = "error: what stands for 'read' takes 'call', 'self' and 1 argument, but this function takes 1 parameter", source = [====[
local lines = {} --: is(lines, List(String))
--: File = { read = Method({ Number }, { String }), write = Method({ String }, {}) }
local Memory = {} --: extends(Memory, File)
Memory.__index = Memory
function Memory:read(count) return self.text:sub(1, count) end
function Memory:write(text) self.text = text end
local function new() return setmetatable({ text = "abc" }, Memory) end
local f = new() --: is(f, File)
local o = caretaker(f, function(name, call, ...) return call(...) end, { read = function(n) return "x" end })
return o:read(1)
]====] },
{ name = "bad/19_rest_arith", expected = "error: nothing is known about '...', not even how many there are: it can only be handed on whole", source = [====[
local lines = {} --: is(lines, List(String))
--: File = { read = Method({ Number }, { String }), write = Method({ String }, {}) }
local Memory = {} --: extends(Memory, File)
Memory.__index = Memory
function Memory:read(count) return self.text:sub(1, count) end
function Memory:write(text) self.text = text end
local function new() return setmetatable({ text = "abc" }, Memory) end
local function w(o) return caretaker(o, function(name, call, ...) local a = ... return call(...) end) end
return w(new()):read(1)
]====] },
{ name = "bad/20_rest_to_plain", expected = "error: nothing is known about '...', not even how many there are: it can only be handed on whole", source = [====[
local lines = {} --: is(lines, List(String))
--: File = { read = Method({ Number }, { String }), write = Method({ String }, {}) }
local Memory = {} --: extends(Memory, File)
Memory.__index = Memory
function Memory:read(count) return self.text:sub(1, count) end
function Memory:write(text) self.text = text end
local function new() return setmetatable({ text = "abc" }, Memory) end
local function f(x) return x end
local function w(o) return caretaker(o, function(name, call, ...) f(...) return call(...) end) end
return w(new()):read(1)
]====] },
{ name = "bad/21_rest_kept", expected = "error: cannot use '...' outside a vararg function near '...'", source = [====[
local lines = {} --: is(lines, List(String))
--: File = { read = Method({ Number }, { String }), write = Method({ String }, {}) }
local Memory = {} --: extends(Memory, File)
Memory.__index = Memory
function Memory:read(count) return self.text:sub(1, count) end
function Memory:write(text) self.text = text end
local function new() return setmetatable({ text = "abc" }, Memory) end
local kept = {} --: is(kept, List(Function({}, {})))
local function w(o) return caretaker(o, function(name, call, ...) kept[1] = function() call(...) end return call(...) end) end
return w(new()):read(1)
]====] },
{ name = "bad/22_call_other", expected = "error: nothing says how many values 'other(...)' gives", source = [====[
local lines = {} --: is(lines, List(String))
--: File = { read = Method({ Number }, { String }), write = Method({ String }, {}) }
local Memory = {} --: extends(Memory, File)
Memory.__index = Memory
function Memory:read(count) return self.text:sub(1, count) end
function Memory:write(text) self.text = text end
local function new() return setmetatable({ text = "abc" }, Memory) end
local other
local function w(o) return caretaker(o, function(name, call, ...) if other then return other(...) end other = call return call(...) end) end
return w(new()):read(1)
]====] },
{ name = "bad/23_nested_mix", expected = "error: this function has to return exactly what 'call' gives, as in 'return call(...)'", source = [====[
local lines = {} --: is(lines, List(String))
--: File = { read = Method({ Number }, { String }), write = Method({ String }, {}) }
local Memory = {} --: extends(Memory, File)
Memory.__index = Memory
function Memory:read(count) return self.text:sub(1, count) end
function Memory:write(text) self.text = text end
local function new() return setmetatable({ text = "abc" }, Memory) end
local a, b = new(), new()
local o = caretaker(a, function(name, call, ...)
	caretaker(b, function(inner_name, inner_call, ...) return call(...) end)
	return call(...)
end)
return o:read(1)
]====] },
{ name = "bad/24_definition_plain_args", expected = "error: nothing says what this is, and other files can use it", source = [====[
local lines = {} --: is(lines, List(String))
--: File = { read = Method({ Number }, { String }), write = Method({ String }, {}) }
local Memory = {} --: extends(Memory, File)
Memory.__index = Memory
function Memory:read(count) return self.text:sub(1, count) end
function Memory:write(text) self.text = text end
local function new() return setmetatable({ text = "abc" }, Memory) end
local function done(x, ...) return ... end
return done(1, 2)
]====] },
{ name = "bad/26_generic_mismatch", expected = "error: 'x' is written as a String, but 'w(new())' is a Memory", source = [====[
local lines = {} --: is(lines, List(String))
--: File = { read = Method({ Number }, { String }), write = Method({ String }, {}) }
local Memory = {} --: extends(Memory, File)
Memory.__index = Memory
function Memory:read(count) return self.text:sub(1, count) end
function Memory:write(text) self.text = text end
local function new() return setmetatable({ text = "abc" }, Memory) end
local function w(o) return caretaker(o, function(name, call, ...) return call(...) end) end
local x = w(new()) --: is(x, String)
return 1
]====] },
{ name = "bad/27_inside_generic", expected = "error: 'twice' takes an object, something with functions, but \"text\" is a String", source = [====[
local lines = {} --: is(lines, List(String))
--: File = { read = Method({ Number }, { String }), write = Method({ String }, {}) }
local Memory = {} --: extends(Memory, File)
Memory.__index = Memory
function Memory:read(count) return self.text:sub(1, count) end
function Memory:write(text) self.text = text end
local function new() return setmetatable({ text = "abc" }, Memory) end
local function w(o) return caretaker(o, function(name, call, ...) return call(...) end) end
local function twice(o) return w(w(o)) end
return twice("text")
]====] },
{ name = "bad/28_handler_by_name", expected = "error: nothing says how many values 'call(...)' gives", source = [====[
local lines = {} --: is(lines, List(String))
--: File = { read = Method({ Number }, { String }), write = Method({ String }, {}) }
local Memory = {} --: extends(Memory, File)
Memory.__index = Memory
function Memory:read(count) return self.text:sub(1, count) end
function Memory:write(text) self.text = text end
local function new() return setmetatable({ text = "abc" }, Memory) end
local function around(name, call, ...) return call(...) end
local o = caretaker(new(), around)
return 1
]====] },
{ name = "bad/29_as_value", expected = "error: 'w' takes an object, something with functions, but 'w' is a Number", source = [====[
local lines = {} --: is(lines, List(String))
--: File = { read = Method({ Number }, { String }), write = Method({ String }, {}) }
local Memory = {} --: extends(Memory, File)
Memory.__index = Memory
function Memory:read(count) return self.text:sub(1, count) end
function Memory:write(text) self.text = text end
local function new() return setmetatable({ text = "abc" }, Memory) end
local function w(o) return caretaker(o, function(name, call, ...) return call(...) end) end
local xs = {} --: is(xs, List(Function({ Number }, { Number })))
xs[1] = w
return 1
]====] },
{ name = "bad/30_table_of_rest", expected = "error: nothing says whether 'xs' is a list", source = [====[
local lines = {} --: is(lines, List(String))
--: File = { read = Method({ Number }, { String }), write = Method({ String }, {}) }
local Memory = {} --: extends(Memory, File)
Memory.__index = Memory
function Memory:read(count) return self.text:sub(1, count) end
function Memory:write(text) self.text = text end
local function new() return setmetatable({ text = "abc" }, Memory) end
local function w(o) return caretaker(o, function(name, call, ...) local xs = { ... } return call(...) end) end
return w(new()):read(1)
]====] },
{ name = "bad/31_escape_call", expected = "error: 'call' can only be called: it is a different function each time", source = [====[
local lines = {} --: is(lines, List(String))
--: File = { read = Method({ Number }, { String }), write = Method({ String }, {}) }
local Memory = {} --: extends(Memory, File)
Memory.__index = Memory
function Memory:read(count) return self.text:sub(1, count) end
function Memory:write(text) self.text = text end
local function new() return setmetatable({ text = "abc" }, Memory) end
local kept
local o = caretaker(new(), function(name, call, ...) kept = call return call(...) end)
return 1
]====] },
{ name = "bad/32_mixed_returns", expected = "error: this can't be returned here", source = [====[
local lines = {} --: is(lines, List(String))
--: File = { read = Method({ Number }, { String }), write = Method({ String }, {}) }
local Memory = {} --: extends(Memory, File)
Memory.__index = Memory
function Memory:read(count) return self.text:sub(1, count) end
function Memory:write(text) self.text = text end
local function new() return setmetatable({ text = "abc" }, Memory) end
local function done(x, ...) if x then return ... end return 1 end
local o = caretaker(new(), function(name, call, ...) return done(true, call(...)) end)
return 1
]====] },
{ name = "bad/33_wrong_pack", expected = "error: this function has to return exactly what 'call' gives, as in 'return call(...)'", source = [====[
local lines = {} --: is(lines, List(String))
--: File = { read = Method({ Number }, { String }), write = Method({ String }, {}) }
local Memory = {} --: extends(Memory, File)
Memory.__index = Memory
function Memory:read(count) return self.text:sub(1, count) end
function Memory:write(text) self.text = text end
local function new() return setmetatable({ text = "abc" }, Memory) end
local function done(...) return ... end
local o = caretaker(new(), function(name, call, ...) return done(...) end)
return 1
]====] },
{ name = "bad/34_method_forgotten", expected = "error: 'caretaker' takes a function that is written here, as 'function(name, call, ...)'", source = [====[
local lines = {} --: is(lines, List(String))
--: File = { read = Method({ Number }, { String }), write = Method({ String }, {}) }
local Memory = {} --: extends(Memory, File)
Memory.__index = Memory
function Memory:read(count) return self.text:sub(1, count) end
function Memory:write(text) self.text = text end
local function new() return setmetatable({ text = "abc" }, Memory) end
local o = caretaker(new(), function(name, call) return call() end)
return 1
]====] },
{ name = "bad/35_class_vararg", expected = "error: only a definition, or the function that a wrapper takes, can have '...': take a list", source = [====[
local lines = {} --: is(lines, List(String))
--: File = { read = Method({ Number }, { String }), write = Method({ String }, {}) }
local Memory = {} --: extends(Memory, File)
Memory.__index = Memory
function Memory:read(count) return self.text:sub(1, count) end
function Memory:write(text) self.text = text end
local function new() return setmetatable({ text = "abc" }, Memory) end
local K = {}
K.__index = K
function K:m(...) return ... end
local k = setmetatable({}, K)
return 1
]====] },
{ name = "bad/36_special_generic", expected = "error: 'o' has a 'read', but no type with that is declared", source = [====[
local lines = {} --: is(lines, List(String))
--: File = { read = Method({ Number }, { String }), write = Method({ String }, {}) }
local Memory = {} --: extends(Memory, File)
Memory.__index = Memory
function Memory:read(count) return self.text:sub(1, count) end
function Memory:write(text) self.text = text end
local function new() return setmetatable({ text = "abc" }, Memory) end
local function w(o) return caretaker(o, function(name, call, ...) return call(...) end, { read = function(self, n) return "x" end }) end
return w(3)
]====] },
{ name = "bad/37_in_attempt", expected = "error: this function has to return exactly what 'call' gives, as in 'return call(...)'", source = [====[
local lines = {} --: is(lines, List(String))
--: File = { read = Method({ Number }, { String }), write = Method({ String }, {}) }
local Memory = {} --: extends(Memory, File)
Memory.__index = Memory
function Memory:read(count) return self.text:sub(1, count) end
function Memory:write(text) self.text = text end
local function new() return setmetatable({ text = "abc" }, Memory) end
local o = caretaker(new(), function(name, call, ...) return attempt(call) end)
return 1
]====] },
{ name = "bad/38_loop_end", expected = "error: this function has to return exactly what 'call' gives, as in 'return call(...)', but nothing is returned at its end", source = [====[
local lines = {} --: is(lines, List(String))
--: File = { read = Method({ Number }, { String }), write = Method({ String }, {}) }
local Memory = {} --: extends(Memory, File)
Memory.__index = Memory
function Memory:read(count) return self.text:sub(1, count) end
function Memory:write(text) self.text = text end
local function new() return setmetatable({ text = "abc" }, Memory) end
local o = caretaker(new(), function(name, call, ...) for i = 1, 3 do return call(...) end end)
return 1
]====] },
{ name = "bad/42_guard_list", expected = "error: 'revocable' can't take an M, because of 'all' of M: in a List(File) there can be objects that would work without the membrane", source = [====[
local function revocable(o) local gone = false return membrane(o, function(_, name, call, ...) if gone then error("gone") end return call(...) end), function() gone = true end end
--: File = { read = Method({}, { String }) }
local M = {}
local files = {} --: is(files, List(File))
function M.all() return files end
local w = revocable(M)
return #w.all()
]====] },
{ name = "bad/47_oneof", expected = "error: 'caretaker' takes an object, something with functions, but 'x' is an A or a B", source = [====[
local function revocable(o) local gone = false return caretaker(o, function(name, call, ...) if gone then error("gone") end return call(...) end), function() gone = true end end
--: A = { type = "a", go = Function({}, {}) }
--: B = { type = "b", go = Function({}, {}) }
--: AB = OneOf(A, B)
local x = { type = "a", go = function() end } --: is(x, AB)
caretaker(x, function(name, call, ...) return call(...) end)
return 1
]====] },
{ name = "bad2/01_other_self", expected = "error: 'call' takes only 'self' there, as nothing says that it fits another File, but 'other' is a File", source = [====[
--: File = { read = Method({}, { String }) }
local Memory = {} --: extends(Memory, File)
Memory.__index = Memory
function Memory:read() return self.text end
local function new() local m = setmetatable({ text = "a" }, Memory) --: is(m, File)
	return m end
local around = 1
local other = new()
local w = caretaker(new(), function(name, call, ...) return call(...) end, { read = function(call, self) return call(other) end })
return w:read()
]====] },
{ name = "bad2/02_self_kept", expected = "error: 'kept[1]' may be nil", source = [====[
--: File = { read = Method({}, { String }) }
local Memory = {} --: extends(Memory, File)
Memory.__index = Memory
function Memory:read() return self.text end
local function new() local m = setmetatable({ text = "a" }, Memory) --: is(m, File)
	return m end
local around = 1
local kept = {} --: is(kept, List(File))
local w = caretaker(new(), function(name, call, ...) return call(...) end, { read = function(call, self) kept[1] = self return call(self) end })
return w:read(), kept[1]:read()
]====] },
{ name = "bad2/03_call_without_self", expected = "error: what stands for 'read' of File has to be a Function({ Function({ File }, { String }), File }, { String }), but is a Function({ Function({ Optional(File) }, { String }), File }, { String })", source = [====[
--: File = { read = Method({}, { String }) }
local Memory = {} --: extends(Memory, File)
Memory.__index = Memory
function Memory:read() return self.text end
local function new() local m = setmetatable({ text = "a" }, Memory) --: is(m, File)
	return m end
local around = 1
local w = caretaker(new(), function(name, call, ...) return call(...) end, { read = function(call, self) return call() end })
return w:read()
]====] },
{ name = "bad2/04_wrong_result", expected = "error: 'read' of File gives a String, but what stands for it gives a Number", source = [====[
--: File = { read = Method({}, { String }) }
local Memory = {} --: extends(Memory, File)
Memory.__index = Memory
function Memory:read() return self.text end
local function new() local m = setmetatable({ text = "a" }, Memory) --: is(m, File)
	return m end
local around = 1
local w = caretaker(new(), function(name, call, ...) return call(...) end, { read = function(call, self) return 5 end })
return w:read()
]====] },
{ name = "bad2/05_list", expected = "error: 'membrane' can't take a Folder, because of 'all' of Folder: in a List(File) there can be objects that would work without the membrane", source = [====[
--: File = { read = Method({}, { String }) }
local Memory = {} --: extends(Memory, File)
Memory.__index = Memory
function Memory:read() return self.text end
local function new() local m = setmetatable({ text = "a" }, Memory) --: is(m, File)
	return m end
local around = 1
--: Folder = { all = Method({}, { List(File) }) }
local D = {} --: extends(D, Folder)
D.__index = D
function D:all() local l = {} --: is(l, List(File))
	l[1] = self.one return l end
local d = setmetatable({ one = new() }, D) --: is(d, Folder)
local w = membrane(d, function(_, name, call, ...) return call(...) end)
return #w:all()
]====] },
{ name = "bad2/07_handle", expected = "error: 'membrane' can't take an Opener, because of 'open' of Opener: in a Handle there can be objects that would work without the membrane", source = [====[
--: File = { read = Method({}, { String }) }
local Memory = {} --: extends(Memory, File)
Memory.__index = Memory
function Memory:read() return self.text end
local function new() local m = setmetatable({ text = "a" }, Memory) --: is(m, File)
	return m end
local around = 1
--: Handle = {}
--: Opener = { open = Method({}, { Handle }) }
local function f(o) --: is(o, Opener)
	return membrane(o, function(_, name, call, ...) return call(...) end) end
return 1
]====] },
{ name = "bad2/08_deep", expected = "error: 'membrane' can't take a Folder, because of 'get' of Folder: in a Files there can be objects that would work without the membrane", source = [====[
--: File = { read = Method({}, { String }) }
local Memory = {} --: extends(Memory, File)
Memory.__index = Memory
function Memory:read() return self.text end
local function new() local m = setmetatable({ text = "a" }, Memory) --: is(m, File)
	return m end
local around = 1
--: Files = { list = List(File), first = Number }
--: Folder = { get = Method({}, { Files }) }
local function f(o) --: is(o, Folder)
	return membrane(o, function(_, name, call, ...) return call(...) end) end
return 1
]====] },
{ name = "bad2/09_through_generic", expected = "error: 'twice' can't take a Folder, because of 'all' of Folder: in a List(File) there can be objects that would work without the membrane", source = [====[
--: File = { read = Method({}, { String }) }
local Memory = {} --: extends(Memory, File)
Memory.__index = Memory
function Memory:read() return self.text end
local function new() local m = setmetatable({ text = "a" }, Memory) --: is(m, File)
	return m end
local around = 1
local function logged(o) return membrane(o, function(_, name, call, ...) return call(...) end) end
local function twice(o) return logged(logged(o)) end
--: Folder = { all = Method({}, { List(File) }) }
local function f(o) --: is(o, Folder)
	return twice(o) end
return 1
]====] },
{ name = "bad2/10_finally_after", expected = "error: 'finally' takes a Number, but 'name' is a String", source = [====[
--: File = { read = Method({}, { String }) }
local Memory = {} --: extends(Memory, File)
Memory.__index = Memory
function Memory:read() return self.text end
local function new() local m = setmetatable({ text = "a" }, Memory) --: is(m, File)
	return m end
local around = 1
local function after(what, why) --: is(what, Number) is(why, Optional(String))
end
local w = caretaker(new(), function(name, call, ...) return finally(after, name, call, ...) end)
return w:read()
]====] },
{ name = "bad2/11_finally_args", expected = "error: 'finally' takes a function, a value for it, 'call' and '...', as in 'finally(after, name, call, ...)'", source = [====[
--: File = { read = Method({}, { String }) }
local Memory = {} --: extends(Memory, File)
Memory.__index = Memory
function Memory:read() return self.text end
local function new() local m = setmetatable({ text = "a" }, Memory) --: is(m, File)
	return m end
local around = 1
local function after(what, why) --: is(what, String) is(why, Optional(String))
end
local w = caretaker(new(), function(name, call, ...) return finally(after, name, call) end)
return w:read()
]====] },
{ name = "bad2/12_finally_outside", expected = "error: 'finally' takes a function, a value for it, 'call' and '...', as in 'finally(after, name, call, ...)'", source = [====[
--: File = { read = Method({}, { String }) }
local Memory = {} --: extends(Memory, File)
Memory.__index = Memory
function Memory:read() return self.text end
local function new() local m = setmetatable({ text = "a" }, Memory) --: is(m, File)
	return m end
local around = 1
local function after(what, why) --: is(what, String) is(why, Optional(String))
end
return finally(after, "a", new, 1)
]====] },
{ name = "bad2/13_copied_wrong", expected = "error: 'copied' is not declared", source = [====[
--: File = { read = Method({}, { String }) }
local Memory = {} --: extends(Memory, File)
Memory.__index = Memory
function Memory:read() return self.text end
local function new() local m = setmetatable({ text = "a" }, Memory) --: is(m, File)
	return m end
local around = 1
local w = caretaker(new(), function(name, call, ...) return call(...) end, { raed = copied })
return w:read()
]====] },
{ name = "bad2/14_copied_alone", expected = "error: 'copied' is not declared", source = [====[
--: File = { read = Method({}, { String }) }
local Memory = {} --: extends(Memory, File)
Memory.__index = Memory
function Memory:read() return self.text end
local function new() local m = setmetatable({ text = "a" }, Memory) --: is(m, File)
	return m end
local around = 1
local x = copied
return x
]====] },
{ name = "bad2/16_only_optional", expected = "error: 'caretaker' takes an object, something with functions, but 'o' is a Maybe, which has none, or none that is always there", source = [====[
--: File = { read = Method({}, { String }) }
local Memory = {} --: extends(Memory, File)
Memory.__index = Memory
function Memory:read() return self.text end
local function new() local m = setmetatable({ text = "a" }, Memory) --: is(m, File)
	return m end
local around = 1
--: Maybe = { run = Optional(Function({}, {})), text = String }
local function f(o) --: is(o, Maybe)
	return caretaker(o, function(name, call, ...) return call(...) end) end
return 1
]====] },
{ name = "bad2/17_function_list", expected = "error: 'membrane' can't take an M, because of 'each' of M: in a List(Function({}, {})) there can be objects that would work without the membrane", source = [====[
--: File = { read = Method({}, { String }) }
local Memory = {} --: extends(Memory, File)
Memory.__index = Memory
function Memory:read() return self.text end
local function new() local m = setmetatable({ text = "a" }, Memory) --: is(m, File)
	return m end
local around = 1
local M = {}
function M.each(list) --: is(list, List(Function({}, {})))
	for _, f in ipairs(list) do f() end end
local w = membrane(M, function(_, name, call, ...) return call(...) end)
return 1
]====] },
{ name = "bad3/01_keeps_list", expected = "error: 'all' of Files gives away what it returns, but Keeper may keep it", source = [====[
--: File = { read = Method({}, { String }), write = Method({ String }, {}), me = Method({}, { File }) }
--: Folder = { open = Method({ String }, { File }), all = Method({}, { Given(List(File)) }), remove = Method({ File }, { Boolean }), add = Method({ File }, {}), find = Method({ String }, { Optional(File) }), each = Method({ Function({ File }, {}) }, {}), opener = Method({}, { Function({ String }, { File }) }), take = Method({ Given(List(File)) }, {}), count = Method({}, { Number }) }
local Memory = {} --: extends(Memory, File)
Memory.__index = Memory
function Memory:read() return self.text end
function Memory:write(text) self.text = text end
function Memory:me() return self end
local Disk = {} --: extends(Disk, Folder)
Disk.__index = Disk
function Disk:open(name)
	local file = setmetatable({ text = name }, Memory) --: is(file, File)
	self.files[#self.files + 1] = file
	self.known[file] = name
	return file
end
function Disk:all()
	local list = {} --: is(list, List(File))
	for index, file in ipairs(self.files) do list[index] = file end
	return list
end
function Disk:remove(file)
	for index, one in ipairs(self.files) do
		if one == file then table.remove(self.files, index) self.known[file] = nil return true end
	end
	return false
end
function Disk:add(file) self.files[#self.files + 1] = file end
function Disk:find(name)
	for file, one in pairs(self.known) do if one == name then return file end end
	return nil
end
function Disk:each(use) for _, file in ipairs(self.files) do use(file) end end
function Disk:opener() return function(name) return self:open(name) end end
function Disk:take(list) for _, file in ipairs(list) do self:add(file) end end
function Disk:count() return #self.files end
function Disk:write_all(text) --: is(text, String)
	for _, file in ipairs(self.files) do file:write(text) end end
local function new_disk()
	local files = {} --: is(files, List(File))
	local known = weak_map() --: is(known, Map(File, String))
	return setmetatable({ files = files, known = known }, Disk)
end
local function new_file(text) --: is(text, String)
	local file = setmetatable({ text = text }, Memory) --: is(file, File)
	return file
end
local function revocable(object)
	local is_revoked = false
	local made = membrane(object, function(is_inward, name, call, ...)
		if is_revoked then error("revoked") end
		return call(...)
	end)
	return made, function() is_revoked = true end
end
--: Files = { all = Method({}, { Given(List(File)) }) }
local Keeper = {} --: extends(Keeper, Files)
Keeper.__index = Keeper
function Keeper:all() return self.files end
return 1
]====] },
{ name = "bad3/02_keeps_local", expected = "error: 'all' of Files gives away what it returns, but Keeper may keep it", source = [====[
--: File = { read = Method({}, { String }), write = Method({ String }, {}), me = Method({}, { File }) }
--: Folder = { open = Method({ String }, { File }), all = Method({}, { Given(List(File)) }), remove = Method({ File }, { Boolean }), add = Method({ File }, {}), find = Method({ String }, { Optional(File) }), each = Method({ Function({ File }, {}) }, {}), opener = Method({}, { Function({ String }, { File }) }), take = Method({ Given(List(File)) }, {}), count = Method({}, { Number }) }
local Memory = {} --: extends(Memory, File)
Memory.__index = Memory
function Memory:read() return self.text end
function Memory:write(text) self.text = text end
function Memory:me() return self end
local Disk = {} --: extends(Disk, Folder)
Disk.__index = Disk
function Disk:open(name)
	local file = setmetatable({ text = name }, Memory) --: is(file, File)
	self.files[#self.files + 1] = file
	self.known[file] = name
	return file
end
function Disk:all()
	local list = {} --: is(list, List(File))
	for index, file in ipairs(self.files) do list[index] = file end
	return list
end
function Disk:remove(file)
	for index, one in ipairs(self.files) do
		if one == file then table.remove(self.files, index) self.known[file] = nil return true end
	end
	return false
end
function Disk:add(file) self.files[#self.files + 1] = file end
function Disk:find(name)
	for file, one in pairs(self.known) do if one == name then return file end end
	return nil
end
function Disk:each(use) for _, file in ipairs(self.files) do use(file) end end
function Disk:opener() return function(name) return self:open(name) end end
function Disk:take(list) for _, file in ipairs(list) do self:add(file) end end
function Disk:count() return #self.files end
function Disk:write_all(text) --: is(text, String)
	for _, file in ipairs(self.files) do file:write(text) end end
local function new_disk()
	local files = {} --: is(files, List(File))
	local known = weak_map() --: is(known, Map(File, String))
	return setmetatable({ files = files, known = known }, Disk)
end
local function new_file(text) --: is(text, String)
	local file = setmetatable({ text = text }, Memory) --: is(file, File)
	return file
end
local function revocable(object)
	local is_revoked = false
	local made = membrane(object, function(is_inward, name, call, ...)
		if is_revoked then error("revoked") end
		return call(...)
	end)
	return made, function() is_revoked = true end
end
--: Files = { all = Method({}, { Given(List(File)) }) }
local Keeper = {} --: extends(Keeper, Files)
Keeper.__index = Keeper
function Keeper:all()
	local list = {} --: is(list, List(File))
	self.last = list
	return list
end
local files = {} --: is(files, List(File))
return setmetatable({ last = files }, Keeper):all()
]====] },
{ name = "bad3/03_captured", expected = "error: 'all' of Files gives away what it returns, but Keeper may keep it", source = [====[
--: File = { read = Method({}, { String }), write = Method({ String }, {}), me = Method({}, { File }) }
--: Folder = { open = Method({ String }, { File }), all = Method({}, { Given(List(File)) }), remove = Method({ File }, { Boolean }), add = Method({ File }, {}), find = Method({ String }, { Optional(File) }), each = Method({ Function({ File }, {}) }, {}), opener = Method({}, { Function({ String }, { File }) }), take = Method({ Given(List(File)) }, {}), count = Method({}, { Number }) }
local Memory = {} --: extends(Memory, File)
Memory.__index = Memory
function Memory:read() return self.text end
function Memory:write(text) self.text = text end
function Memory:me() return self end
local Disk = {} --: extends(Disk, Folder)
Disk.__index = Disk
function Disk:open(name)
	local file = setmetatable({ text = name }, Memory) --: is(file, File)
	self.files[#self.files + 1] = file
	self.known[file] = name
	return file
end
function Disk:all()
	local list = {} --: is(list, List(File))
	for index, file in ipairs(self.files) do list[index] = file end
	return list
end
function Disk:remove(file)
	for index, one in ipairs(self.files) do
		if one == file then table.remove(self.files, index) self.known[file] = nil return true end
	end
	return false
end
function Disk:add(file) self.files[#self.files + 1] = file end
function Disk:find(name)
	for file, one in pairs(self.known) do if one == name then return file end end
	return nil
end
function Disk:each(use) for _, file in ipairs(self.files) do use(file) end end
function Disk:opener() return function(name) return self:open(name) end end
function Disk:take(list) for _, file in ipairs(list) do self:add(file) end end
function Disk:count() return #self.files end
function Disk:write_all(text) --: is(text, String)
	for _, file in ipairs(self.files) do file:write(text) end end
local function new_disk()
	local files = {} --: is(files, List(File))
	local known = weak_map() --: is(known, Map(File, String))
	return setmetatable({ files = files, known = known }, Disk)
end
local function new_file(text) --: is(text, String)
	local file = setmetatable({ text = text }, Memory) --: is(file, File)
	return file
end
local function revocable(object)
	local is_revoked = false
	local made = membrane(object, function(is_inward, name, call, ...)
		if is_revoked then error("revoked") end
		return call(...)
	end)
	return made, function() is_revoked = true end
end
--: Files = { all = Method({}, { Given(List(File)) }), more = Method({}, { Function({}, {}) }) }
local Keeper = {} --: extends(Keeper, Files)
Keeper.__index = Keeper
function Keeper:all()
	local list = {} --: is(list, List(File))
	self.more_ = function() list[1] = self.one end
	return list
end
function Keeper:more() return self.more_ end
local k = setmetatable({ one = new_file("a"), more_ = function() end }, Keeper)
return 1
]====] },
{ name = "bad3/04_param_kept", expected = "error: 'take' keeps what it gets here, so nobody else can have it", source = [====[
--: File = { read = Method({}, { String }), write = Method({ String }, {}), me = Method({}, { File }) }
--: Folder = { open = Method({ String }, { File }), all = Method({}, { Given(List(File)) }), remove = Method({ File }, { Boolean }), add = Method({ File }, {}), find = Method({ String }, { Optional(File) }), each = Method({ Function({ File }, {}) }, {}), opener = Method({}, { Function({ String }, { File }) }), take = Method({ Given(List(File)) }, {}), count = Method({}, { Number }) }
local Memory = {} --: extends(Memory, File)
Memory.__index = Memory
function Memory:read() return self.text end
function Memory:write(text) self.text = text end
function Memory:me() return self end
local Disk = {} --: extends(Disk, Folder)
Disk.__index = Disk
function Disk:open(name)
	local file = setmetatable({ text = name }, Memory) --: is(file, File)
	self.files[#self.files + 1] = file
	self.known[file] = name
	return file
end
function Disk:all()
	local list = {} --: is(list, List(File))
	for index, file in ipairs(self.files) do list[index] = file end
	return list
end
function Disk:remove(file)
	for index, one in ipairs(self.files) do
		if one == file then table.remove(self.files, index) self.known[file] = nil return true end
	end
	return false
end
function Disk:add(file) self.files[#self.files + 1] = file end
function Disk:find(name)
	for file, one in pairs(self.known) do if one == name then return file end end
	return nil
end
function Disk:each(use) for _, file in ipairs(self.files) do use(file) end end
function Disk:opener() return function(name) return self:open(name) end end
function Disk:take(list) for _, file in ipairs(list) do self:add(file) end end
function Disk:count() return #self.files end
function Disk:write_all(text) --: is(text, String)
	for _, file in ipairs(self.files) do file:write(text) end end
local function new_disk()
	local files = {} --: is(files, List(File))
	local known = weak_map() --: is(known, Map(File, String))
	return setmetatable({ files = files, known = known }, Disk)
end
local function new_file(text) --: is(text, String)
	local file = setmetatable({ text = text }, Memory) --: is(file, File)
	return file
end
local function revocable(object)
	local is_revoked = false
	local made = membrane(object, function(is_inward, name, call, ...)
		if is_revoked then error("revoked") end
		return call(...)
	end)
	return made, function() is_revoked = true end
end
local folder = new_disk() --: is(folder, Folder)
local list = {} --: is(list, List(File))
folder:take(list)
return #list
]====] },
{ name = "bad3/05_unmarked", expected = "error: 'revocable' can't take a Files, because of 'all' of Files: in a List(File) there can be objects that would work without the membrane", source = [====[
--: File = { read = Method({}, { String }), write = Method({ String }, {}), me = Method({}, { File }) }
--: Folder = { open = Method({ String }, { File }), all = Method({}, { Given(List(File)) }), remove = Method({ File }, { Boolean }), add = Method({ File }, {}), find = Method({ String }, { Optional(File) }), each = Method({ Function({ File }, {}) }, {}), opener = Method({}, { Function({ String }, { File }) }), take = Method({ Given(List(File)) }, {}), count = Method({}, { Number }) }
local Memory = {} --: extends(Memory, File)
Memory.__index = Memory
function Memory:read() return self.text end
function Memory:write(text) self.text = text end
function Memory:me() return self end
local Disk = {} --: extends(Disk, Folder)
Disk.__index = Disk
function Disk:open(name)
	local file = setmetatable({ text = name }, Memory) --: is(file, File)
	self.files[#self.files + 1] = file
	self.known[file] = name
	return file
end
function Disk:all()
	local list = {} --: is(list, List(File))
	for index, file in ipairs(self.files) do list[index] = file end
	return list
end
function Disk:remove(file)
	for index, one in ipairs(self.files) do
		if one == file then table.remove(self.files, index) self.known[file] = nil return true end
	end
	return false
end
function Disk:add(file) self.files[#self.files + 1] = file end
function Disk:find(name)
	for file, one in pairs(self.known) do if one == name then return file end end
	return nil
end
function Disk:each(use) for _, file in ipairs(self.files) do use(file) end end
function Disk:opener() return function(name) return self:open(name) end end
function Disk:take(list) for _, file in ipairs(list) do self:add(file) end end
function Disk:count() return #self.files end
function Disk:write_all(text) --: is(text, String)
	for _, file in ipairs(self.files) do file:write(text) end end
local function new_disk()
	local files = {} --: is(files, List(File))
	local known = weak_map() --: is(known, Map(File, String))
	return setmetatable({ files = files, known = known }, Disk)
end
local function new_file(text) --: is(text, String)
	local file = setmetatable({ text = text }, Memory) --: is(file, File)
	return file
end
local function revocable(object)
	local is_revoked = false
	local made = membrane(object, function(is_inward, name, call, ...)
		if is_revoked then error("revoked") end
		return call(...)
	end)
	return made, function() is_revoked = true end
end
--: Files = { all = Method({}, { List(File) }) }
local function f(files) --: is(files, Files)
	return revocable(files) end
return 1
]====] },
{ name = "bad3/06_given_functions", expected = "error: 'revocable' can't take a Buttons, because of 'all' of Buttons: in a List(Function({}, {})) there can be objects that would work without the membrane", source = [====[
--: File = { read = Method({}, { String }), write = Method({ String }, {}), me = Method({}, { File }) }
--: Folder = { open = Method({ String }, { File }), all = Method({}, { Given(List(File)) }), remove = Method({ File }, { Boolean }), add = Method({ File }, {}), find = Method({ String }, { Optional(File) }), each = Method({ Function({ File }, {}) }, {}), opener = Method({}, { Function({ String }, { File }) }), take = Method({ Given(List(File)) }, {}), count = Method({}, { Number }) }
local Memory = {} --: extends(Memory, File)
Memory.__index = Memory
function Memory:read() return self.text end
function Memory:write(text) self.text = text end
function Memory:me() return self end
local Disk = {} --: extends(Disk, Folder)
Disk.__index = Disk
function Disk:open(name)
	local file = setmetatable({ text = name }, Memory) --: is(file, File)
	self.files[#self.files + 1] = file
	self.known[file] = name
	return file
end
function Disk:all()
	local list = {} --: is(list, List(File))
	for index, file in ipairs(self.files) do list[index] = file end
	return list
end
function Disk:remove(file)
	for index, one in ipairs(self.files) do
		if one == file then table.remove(self.files, index) self.known[file] = nil return true end
	end
	return false
end
function Disk:add(file) self.files[#self.files + 1] = file end
function Disk:find(name)
	for file, one in pairs(self.known) do if one == name then return file end end
	return nil
end
function Disk:each(use) for _, file in ipairs(self.files) do use(file) end end
function Disk:opener() return function(name) return self:open(name) end end
function Disk:take(list) for _, file in ipairs(list) do self:add(file) end end
function Disk:count() return #self.files end
function Disk:write_all(text) --: is(text, String)
	for _, file in ipairs(self.files) do file:write(text) end end
local function new_disk()
	local files = {} --: is(files, List(File))
	local known = weak_map() --: is(known, Map(File, String))
	return setmetatable({ files = files, known = known }, Disk)
end
local function new_file(text) --: is(text, String)
	local file = setmetatable({ text = text }, Memory) --: is(file, File)
	return file
end
local function revocable(object)
	local is_revoked = false
	local made = membrane(object, function(is_inward, name, call, ...)
		if is_revoked then error("revoked") end
		return call(...)
	end)
	return made, function() is_revoked = true end
end
--: Buttons = { all = Method({}, { Given(List(Function({}, {}))) }) }
local function f(files) --: is(files, Buttons)
	return revocable(files) end
return 1
]====] },
{ name = "bad3/07_given_number", expected = "error: only a List or Map can be Given", source = [====[
--: File = { read = Method({}, { String }), write = Method({ String }, {}), me = Method({}, { File }) }
--: Folder = { open = Method({ String }, { File }), all = Method({}, { Given(List(File)) }), remove = Method({ File }, { Boolean }), add = Method({ File }, {}), find = Method({ String }, { Optional(File) }), each = Method({ Function({ File }, {}) }, {}), opener = Method({}, { Function({ String }, { File }) }), take = Method({ Given(List(File)) }, {}), count = Method({}, { Number }) }
local Memory = {} --: extends(Memory, File)
Memory.__index = Memory
function Memory:read() return self.text end
function Memory:write(text) self.text = text end
function Memory:me() return self end
local Disk = {} --: extends(Disk, Folder)
Disk.__index = Disk
function Disk:open(name)
	local file = setmetatable({ text = name }, Memory) --: is(file, File)
	self.files[#self.files + 1] = file
	self.known[file] = name
	return file
end
function Disk:all()
	local list = {} --: is(list, List(File))
	for index, file in ipairs(self.files) do list[index] = file end
	return list
end
function Disk:remove(file)
	for index, one in ipairs(self.files) do
		if one == file then table.remove(self.files, index) self.known[file] = nil return true end
	end
	return false
end
function Disk:add(file) self.files[#self.files + 1] = file end
function Disk:find(name)
	for file, one in pairs(self.known) do if one == name then return file end end
	return nil
end
function Disk:each(use) for _, file in ipairs(self.files) do use(file) end end
function Disk:opener() return function(name) return self:open(name) end end
function Disk:take(list) for _, file in ipairs(list) do self:add(file) end end
function Disk:count() return #self.files end
function Disk:write_all(text) --: is(text, String)
	for _, file in ipairs(self.files) do file:write(text) end end
local function new_disk()
	local files = {} --: is(files, List(File))
	local known = weak_map() --: is(known, Map(File, String))
	return setmetatable({ files = files, known = known }, Disk)
end
local function new_file(text) --: is(text, String)
	local file = setmetatable({ text = text }, Memory) --: is(file, File)
	return file
end
local function revocable(object)
	local is_revoked = false
	local made = membrane(object, function(is_inward, name, call, ...)
		if is_revoked then error("revoked") end
		return call(...)
	end)
	return made, function() is_revoked = true end
end
--: Buttons = { all = Method({}, { Given(Number) }) }
return 1
]====] },
{ name = "bad3/08_given_field", expected = "error: 'Given' can only be around a whole parameter or result of a Method", source = [====[
--: File = { read = Method({}, { String }), write = Method({ String }, {}), me = Method({}, { File }) }
--: Folder = { open = Method({ String }, { File }), all = Method({}, { Given(List(File)) }), remove = Method({ File }, { Boolean }), add = Method({ File }, {}), find = Method({ String }, { Optional(File) }), each = Method({ Function({ File }, {}) }, {}), opener = Method({}, { Function({ String }, { File }) }), take = Method({ Given(List(File)) }, {}), count = Method({}, { Number }) }
local Memory = {} --: extends(Memory, File)
Memory.__index = Memory
function Memory:read() return self.text end
function Memory:write(text) self.text = text end
function Memory:me() return self end
local Disk = {} --: extends(Disk, Folder)
Disk.__index = Disk
function Disk:open(name)
	local file = setmetatable({ text = name }, Memory) --: is(file, File)
	self.files[#self.files + 1] = file
	self.known[file] = name
	return file
end
function Disk:all()
	local list = {} --: is(list, List(File))
	for index, file in ipairs(self.files) do list[index] = file end
	return list
end
function Disk:remove(file)
	for index, one in ipairs(self.files) do
		if one == file then table.remove(self.files, index) self.known[file] = nil return true end
	end
	return false
end
function Disk:add(file) self.files[#self.files + 1] = file end
function Disk:find(name)
	for file, one in pairs(self.known) do if one == name then return file end end
	return nil
end
function Disk:each(use) for _, file in ipairs(self.files) do use(file) end end
function Disk:opener() return function(name) return self:open(name) end end
function Disk:take(list) for _, file in ipairs(list) do self:add(file) end end
function Disk:count() return #self.files end
function Disk:write_all(text) --: is(text, String)
	for _, file in ipairs(self.files) do file:write(text) end end
local function new_disk()
	local files = {} --: is(files, List(File))
	local known = weak_map() --: is(known, Map(File, String))
	return setmetatable({ files = files, known = known }, Disk)
end
local function new_file(text) --: is(text, String)
	local file = setmetatable({ text = text }, Memory) --: is(file, File)
	return file
end
local function revocable(object)
	local is_revoked = false
	local made = membrane(object, function(is_inward, name, call, ...)
		if is_revoked then error("revoked") end
		return call(...)
	end)
	return made, function() is_revoked = true end
end
--: Buttons = { all = Given(List(Number)) }
return 1
]====] },
{ name = "bad3/09_half", expected = "error: 'revocable' in the table of a caretaker makes half a membrane", source = [====[
--: File = { read = Method({}, { String }), write = Method({ String }, {}), me = Method({}, { File }) }
--: Folder = { open = Method({ String }, { File }), all = Method({}, { Given(List(File)) }), remove = Method({ File }, { Boolean }), add = Method({ File }, {}), find = Method({ String }, { Optional(File) }), each = Method({ Function({ File }, {}) }, {}), opener = Method({}, { Function({ String }, { File }) }), take = Method({ Given(List(File)) }, {}), count = Method({}, { Number }) }
local Memory = {} --: extends(Memory, File)
Memory.__index = Memory
function Memory:read() return self.text end
function Memory:write(text) self.text = text end
function Memory:me() return self end
local Disk = {} --: extends(Disk, Folder)
Disk.__index = Disk
function Disk:open(name)
	local file = setmetatable({ text = name }, Memory) --: is(file, File)
	self.files[#self.files + 1] = file
	self.known[file] = name
	return file
end
function Disk:all()
	local list = {} --: is(list, List(File))
	for index, file in ipairs(self.files) do list[index] = file end
	return list
end
function Disk:remove(file)
	for index, one in ipairs(self.files) do
		if one == file then table.remove(self.files, index) self.known[file] = nil return true end
	end
	return false
end
function Disk:add(file) self.files[#self.files + 1] = file end
function Disk:find(name)
	for file, one in pairs(self.known) do if one == name then return file end end
	return nil
end
function Disk:each(use) for _, file in ipairs(self.files) do use(file) end end
function Disk:opener() return function(name) return self:open(name) end end
function Disk:take(list) for _, file in ipairs(list) do self:add(file) end end
function Disk:count() return #self.files end
function Disk:write_all(text) --: is(text, String)
	for _, file in ipairs(self.files) do file:write(text) end end
local function new_disk()
	local files = {} --: is(files, List(File))
	local known = weak_map() --: is(known, Map(File, String))
	return setmetatable({ files = files, known = known }, Disk)
end
local function new_file(text) --: is(text, String)
	local file = setmetatable({ text = text }, Memory) --: is(file, File)
	return file
end
local function revocable(object)
	local is_revoked = false
	local made = membrane(object, function(is_inward, name, call, ...)
		if is_revoked then error("revoked") end
		return call(...)
	end)
	return made, function() is_revoked = true end
end
local function f(folder) --: is(folder, Folder)
	return caretaker(folder, function(name, call, ...) return call(...) end, {
		open = function(call, self, name) return (revocable(call(self, name))) end })
end
return 1
]====] },
{ name = "bad3/10_half_inner", expected = "error: 'caretaker' in the table of a caretaker makes half a membrane", source = [====[
--: File = { read = Method({}, { String }), write = Method({ String }, {}), me = Method({}, { File }) }
--: Folder = { open = Method({ String }, { File }), all = Method({}, { Given(List(File)) }), remove = Method({ File }, { Boolean }), add = Method({ File }, {}), find = Method({ String }, { Optional(File) }), each = Method({ Function({ File }, {}) }, {}), opener = Method({}, { Function({ String }, { File }) }), take = Method({ Given(List(File)) }, {}), count = Method({}, { Number }) }
local Memory = {} --: extends(Memory, File)
Memory.__index = Memory
function Memory:read() return self.text end
function Memory:write(text) self.text = text end
function Memory:me() return self end
local Disk = {} --: extends(Disk, Folder)
Disk.__index = Disk
function Disk:open(name)
	local file = setmetatable({ text = name }, Memory) --: is(file, File)
	self.files[#self.files + 1] = file
	self.known[file] = name
	return file
end
function Disk:all()
	local list = {} --: is(list, List(File))
	for index, file in ipairs(self.files) do list[index] = file end
	return list
end
function Disk:remove(file)
	for index, one in ipairs(self.files) do
		if one == file then table.remove(self.files, index) self.known[file] = nil return true end
	end
	return false
end
function Disk:add(file) self.files[#self.files + 1] = file end
function Disk:find(name)
	for file, one in pairs(self.known) do if one == name then return file end end
	return nil
end
function Disk:each(use) for _, file in ipairs(self.files) do use(file) end end
function Disk:opener() return function(name) return self:open(name) end end
function Disk:take(list) for _, file in ipairs(list) do self:add(file) end end
function Disk:count() return #self.files end
function Disk:write_all(text) --: is(text, String)
	for _, file in ipairs(self.files) do file:write(text) end end
local function new_disk()
	local files = {} --: is(files, List(File))
	local known = weak_map() --: is(known, Map(File, String))
	return setmetatable({ files = files, known = known }, Disk)
end
local function new_file(text) --: is(text, String)
	local file = setmetatable({ text = text }, Memory) --: is(file, File)
	return file
end
local function revocable(object)
	local is_revoked = false
	local made = membrane(object, function(is_inward, name, call, ...)
		if is_revoked then error("revoked") end
		return call(...)
	end)
	return made, function() is_revoked = true end
end
local function f(folder) --: is(folder, Folder)
	return caretaker(folder, function(name, call, ...) return call(...) end, {
		open = function(call, self, name)
			local file = call(self, name)
			return caretaker(file, function(name, call, ...) return call(...) end)
		end })
end
return 1
]====] },
{ name = "bad3/11_membrane_table", expected = "error: 'membrane' takes an object and a function, but gets 3 arguments", source = [====[
--: File = { read = Method({}, { String }), write = Method({ String }, {}), me = Method({}, { File }) }
--: Folder = { open = Method({ String }, { File }), all = Method({}, { Given(List(File)) }), remove = Method({ File }, { Boolean }), add = Method({ File }, {}), find = Method({ String }, { Optional(File) }), each = Method({ Function({ File }, {}) }, {}), opener = Method({}, { Function({ String }, { File }) }), take = Method({ Given(List(File)) }, {}), count = Method({}, { Number }) }
local Memory = {} --: extends(Memory, File)
Memory.__index = Memory
function Memory:read() return self.text end
function Memory:write(text) self.text = text end
function Memory:me() return self end
local Disk = {} --: extends(Disk, Folder)
Disk.__index = Disk
function Disk:open(name)
	local file = setmetatable({ text = name }, Memory) --: is(file, File)
	self.files[#self.files + 1] = file
	self.known[file] = name
	return file
end
function Disk:all()
	local list = {} --: is(list, List(File))
	for index, file in ipairs(self.files) do list[index] = file end
	return list
end
function Disk:remove(file)
	for index, one in ipairs(self.files) do
		if one == file then table.remove(self.files, index) self.known[file] = nil return true end
	end
	return false
end
function Disk:add(file) self.files[#self.files + 1] = file end
function Disk:find(name)
	for file, one in pairs(self.known) do if one == name then return file end end
	return nil
end
function Disk:each(use) for _, file in ipairs(self.files) do use(file) end end
function Disk:opener() return function(name) return self:open(name) end end
function Disk:take(list) for _, file in ipairs(list) do self:add(file) end end
function Disk:count() return #self.files end
function Disk:write_all(text) --: is(text, String)
	for _, file in ipairs(self.files) do file:write(text) end end
local function new_disk()
	local files = {} --: is(files, List(File))
	local known = weak_map() --: is(known, Map(File, String))
	return setmetatable({ files = files, known = known }, Disk)
end
local function new_file(text) --: is(text, String)
	local file = setmetatable({ text = text }, Memory) --: is(file, File)
	return file
end
local function revocable(object)
	local is_revoked = false
	local made = membrane(object, function(is_inward, name, call, ...)
		if is_revoked then error("revoked") end
		return call(...)
	end)
	return made, function() is_revoked = true end
end
local function f(folder) --: is(folder, Folder)
	return membrane(folder, function(is_inward, name, call, ...) return call(...) end, { count = function(call, self) return 1 end })
end
return 1
]====] },
{ name = "bad3/12_membrane_without_direction", expected = "error: 'membrane' takes a function that is written here, as 'function(is_inward, name, call, ...)'", source = [====[
--: File = { read = Method({}, { String }), write = Method({ String }, {}), me = Method({}, { File }) }
--: Folder = { open = Method({ String }, { File }), all = Method({}, { Given(List(File)) }), remove = Method({ File }, { Boolean }), add = Method({ File }, {}), find = Method({ String }, { Optional(File) }), each = Method({ Function({ File }, {}) }, {}), opener = Method({}, { Function({ String }, { File }) }), take = Method({ Given(List(File)) }, {}), count = Method({}, { Number }) }
local Memory = {} --: extends(Memory, File)
Memory.__index = Memory
function Memory:read() return self.text end
function Memory:write(text) self.text = text end
function Memory:me() return self end
local Disk = {} --: extends(Disk, Folder)
Disk.__index = Disk
function Disk:open(name)
	local file = setmetatable({ text = name }, Memory) --: is(file, File)
	self.files[#self.files + 1] = file
	self.known[file] = name
	return file
end
function Disk:all()
	local list = {} --: is(list, List(File))
	for index, file in ipairs(self.files) do list[index] = file end
	return list
end
function Disk:remove(file)
	for index, one in ipairs(self.files) do
		if one == file then table.remove(self.files, index) self.known[file] = nil return true end
	end
	return false
end
function Disk:add(file) self.files[#self.files + 1] = file end
function Disk:find(name)
	for file, one in pairs(self.known) do if one == name then return file end end
	return nil
end
function Disk:each(use) for _, file in ipairs(self.files) do use(file) end end
function Disk:opener() return function(name) return self:open(name) end end
function Disk:take(list) for _, file in ipairs(list) do self:add(file) end end
function Disk:count() return #self.files end
function Disk:write_all(text) --: is(text, String)
	for _, file in ipairs(self.files) do file:write(text) end end
local function new_disk()
	local files = {} --: is(files, List(File))
	local known = weak_map() --: is(known, Map(File, String))
	return setmetatable({ files = files, known = known }, Disk)
end
local function new_file(text) --: is(text, String)
	local file = setmetatable({ text = text }, Memory) --: is(file, File)
	return file
end
local function revocable(object)
	local is_revoked = false
	local made = membrane(object, function(is_inward, name, call, ...)
		if is_revoked then error("revoked") end
		return call(...)
	end)
	return made, function() is_revoked = true end
end
local function f(folder) --: is(folder, Folder)
	return membrane(folder, function(name, call, ...) return call(...) end)
end
return 1
]====] },
{ name = "bad3/13_caretaker_then_membrane", expected = "error: 'both' can't take a Files, because of 'all' of Files: in a List(File) there can be objects that would work without the membrane", source = [====[
--: File = { read = Method({}, { String }), write = Method({ String }, {}), me = Method({}, { File }) }
--: Folder = { open = Method({ String }, { File }), all = Method({}, { Given(List(File)) }), remove = Method({ File }, { Boolean }), add = Method({ File }, {}), find = Method({ String }, { Optional(File) }), each = Method({ Function({ File }, {}) }, {}), opener = Method({}, { Function({ String }, { File }) }), take = Method({ Given(List(File)) }, {}), count = Method({}, { Number }) }
local Memory = {} --: extends(Memory, File)
Memory.__index = Memory
function Memory:read() return self.text end
function Memory:write(text) self.text = text end
function Memory:me() return self end
local Disk = {} --: extends(Disk, Folder)
Disk.__index = Disk
function Disk:open(name)
	local file = setmetatable({ text = name }, Memory) --: is(file, File)
	self.files[#self.files + 1] = file
	self.known[file] = name
	return file
end
function Disk:all()
	local list = {} --: is(list, List(File))
	for index, file in ipairs(self.files) do list[index] = file end
	return list
end
function Disk:remove(file)
	for index, one in ipairs(self.files) do
		if one == file then table.remove(self.files, index) self.known[file] = nil return true end
	end
	return false
end
function Disk:add(file) self.files[#self.files + 1] = file end
function Disk:find(name)
	for file, one in pairs(self.known) do if one == name then return file end end
	return nil
end
function Disk:each(use) for _, file in ipairs(self.files) do use(file) end end
function Disk:opener() return function(name) return self:open(name) end end
function Disk:take(list) for _, file in ipairs(list) do self:add(file) end end
function Disk:count() return #self.files end
function Disk:write_all(text) --: is(text, String)
	for _, file in ipairs(self.files) do file:write(text) end end
local function new_disk()
	local files = {} --: is(files, List(File))
	local known = weak_map() --: is(known, Map(File, String))
	return setmetatable({ files = files, known = known }, Disk)
end
local function new_file(text) --: is(text, String)
	local file = setmetatable({ text = text }, Memory) --: is(file, File)
	return file
end
local function revocable(object)
	local is_revoked = false
	local made = membrane(object, function(is_inward, name, call, ...)
		if is_revoked then error("revoked") end
		return call(...)
	end)
	return made, function() is_revoked = true end
end
--: Files = { all = Method({}, { List(File) }) }
local function both(o)
	local made = caretaker(o, function(name, call, ...) return call(...) end)
	return membrane(made, function(is_inward, name, call, ...) return call(...) end)
end
local function f(files) --: is(files, Files)
	return both(files) end
return 1
]====] },
{ name = "bad3/14_two_given_same", expected = "error: 'all' of Files gives away what it returns, but Keeper may keep it", source = [====[
--: File = { read = Method({}, { String }), write = Method({ String }, {}), me = Method({}, { File }) }
--: Folder = { open = Method({ String }, { File }), all = Method({}, { Given(List(File)) }), remove = Method({ File }, { Boolean }), add = Method({ File }, {}), find = Method({ String }, { Optional(File) }), each = Method({ Function({ File }, {}) }, {}), opener = Method({}, { Function({ String }, { File }) }), take = Method({ Given(List(File)) }, {}), count = Method({}, { Number }) }
local Memory = {} --: extends(Memory, File)
Memory.__index = Memory
function Memory:read() return self.text end
function Memory:write(text) self.text = text end
function Memory:me() return self end
local Disk = {} --: extends(Disk, Folder)
Disk.__index = Disk
function Disk:open(name)
	local file = setmetatable({ text = name }, Memory) --: is(file, File)
	self.files[#self.files + 1] = file
	self.known[file] = name
	return file
end
function Disk:all()
	local list = {} --: is(list, List(File))
	for index, file in ipairs(self.files) do list[index] = file end
	return list
end
function Disk:remove(file)
	for index, one in ipairs(self.files) do
		if one == file then table.remove(self.files, index) self.known[file] = nil return true end
	end
	return false
end
function Disk:add(file) self.files[#self.files + 1] = file end
function Disk:find(name)
	for file, one in pairs(self.known) do if one == name then return file end end
	return nil
end
function Disk:each(use) for _, file in ipairs(self.files) do use(file) end end
function Disk:opener() return function(name) return self:open(name) end end
function Disk:take(list) for _, file in ipairs(list) do self:add(file) end end
function Disk:count() return #self.files end
function Disk:write_all(text) --: is(text, String)
	for _, file in ipairs(self.files) do file:write(text) end end
local function new_disk()
	local files = {} --: is(files, List(File))
	local known = weak_map() --: is(known, Map(File, String))
	return setmetatable({ files = files, known = known }, Disk)
end
local function new_file(text) --: is(text, String)
	local file = setmetatable({ text = text }, Memory) --: is(file, File)
	return file
end
local function revocable(object)
	local is_revoked = false
	local made = membrane(object, function(is_inward, name, call, ...)
		if is_revoked then error("revoked") end
		return call(...)
	end)
	return made, function() is_revoked = true end
end
--: Files = { all = Method({}, { Given(List(File)), Given(List(File)) }) }
local Keeper = {} --: extends(Keeper, Files)
Keeper.__index = Keeper
function Keeper:all()
	local list = {} --: is(list, List(File))
	return list, list
end
return 1
]====] },
{ name = "bad3/15_callback_takes_list", expected = "error: 'membrane' can't take a Folder, because of 'each' of Folder: in a List(File) there can be objects that would work without the membrane", source = [====[
--: File = { read = Method({}, { String }) }
local Memory = {} --: extends(Memory, File)
Memory.__index = Memory
function Memory:read() return "x" end
--: Folder = { each = Method({ Function({ List(File) }, {}) }, {}) }
local function f(o) --: is(o, Folder)
	return membrane(o, function(_, name, call, ...) return call(...) end) end
return 1
]====] },
{ name = "bad3/16_not_made_here", expected = "error: 'all' of Files gives away what it returns, but Keeper may keep it", source = [====[
--: File = { read = Method({}, { String }) }
local Memory = {} --: extends(Memory, File)
Memory.__index = Memory
function Memory:read() return "x" end
--: Files = { all = Method({}, { Given(List(File)) }) }
local Keeper = {} --: extends(Keeper, Files)
Keeper.__index = Keeper
function Keeper:all()
	local list = self.files
	return list
end
local files = {} --: is(files, List(File))
local keeper = setmetatable({ files = files }, Keeper)
return 1
]====] },
{ name = "bad3/17_one_of_two_returns", expected = "error: 'all' of Files gives away what it returns, but Keeper may keep it", source = [====[
--: File = { read = Method({}, { String }) }
local Memory = {} --: extends(Memory, File)
Memory.__index = Memory
function Memory:read() return "x" end
--: Files = { all = Method({}, { Given(List(File)) }) }
local Keeper = {} --: extends(Keeper, Files)
Keeper.__index = Keeper
function Keeper:all()
	local list = {} --: is(list, List(File))
	if #self.files > 0 then
		return self.files
	end
	return list
end
local files = {} --: is(files, List(File))
local keeper = setmetatable({ files = files }, Keeper)
return 1
]====] },
{ name = "bad3/18_finally_with_a_number", expected = "error: 'finally' calls this with its second argument and an Optional(String), but this function is a Function({ String, Number }, {})", source = [====[
--: File = { read = Method({}, { String }) }
local Memory = {} --: extends(Memory, File)
Memory.__index = Memory
function Memory:read() return self.text end
local function new() local m = setmetatable({ text = "a" }, Memory) --: is(m, File)
	return m end
local w = caretaker(new(), function(name, call, ...)
	return finally(function(what, why) --: is(what, String) is(why, Number)
	end, name, call, ...)
end)
return w:read()
]====] },
{ name = "bad3/19_rest_as_a_list", expected = "error: nothing is known about '...', not even how many there are: it can only be handed on whole", source = [====[
-- file: main
local util = require("util")
return util.count(1, 2)
-- file: util
local M = {}
function M.count(...)
	local all = { ... }
	return #all
end
return M
]====] },
}
