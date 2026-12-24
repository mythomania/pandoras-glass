-- What random calls seldom come to, each on purpose:
--
--   luajit tests/bind/run.lua cases <victim library>
--
-- Prints the first that went wrong.
local outside = ...
local collectgarbage = outside.collectgarbage
local bind = require("bind.core")(outside.for_bind())
local v, new, c
do
	local names = { "open", "close", "read" }
	local libc = assert(require("bind.library")(require("bind.libraries")(outside.root .. "/").libc, outside.read,
		outside.architecture))
	local describe = require("bind.wrappers").describe
	c = bind.load(describe(libc:derive(names).library), nil, "libc").calls
	local library = assert(require("bind.library")(outside.victim, outside.read, outside.architecture))
	local derived = library:derive(outside.victim_names())
	assert(#derived.missing == 0)
	local loaded = bind.load(describe(derived.library), assert(bind.open(outside.arguments[1], "victim")), "victim")
	v, new = loaded.calls, loaded.new
end

local function eq(got, wanted)
	if got ~= wanted then
		error("expected " .. tostring(wanted) .. ", got " .. tostring(got), 2)
	end
end
local function refused(text, f, ...)
	local ok, why = pcall(f, ...)
	if ok or not tostring(why):find(text, 1, true) then
		error("expected the error: " .. text .. ", got: " .. tostring(why), 2)
	end
end
local function clean()
	for _ = 1, 4 do
		collectgarbage()
		bind.count()
	end
end
local function box(text)
	return v.v_box_copy(bind.memory.view(text))
end
local function hooks_with(visit)
	local hooks = v.v_hooks_create()
	v.v_hooks_on_visit(hooks, visit)
	return hooks
end
-- Gives freed memory other contents.
local function churn()
	clean()
	for _ = 1, 50 do
		box("zzz")
	end
	clean()
end

local CASES = {
	{ "something of C's isn't ended by closing it", function()
		local group = v.v_group_create()
		v.v_group_grow(group)
		local one = v.v_group_peek(group, 0)
		v.v_box_destroy(one)
		eq(one:is_open(), false)
		eq(v.v_box_sum(v.v_group_peek(group, 0)) > 0, true)
		-- With a reference of ours it is.
		v.v_box_destroy(v.v_group_get(group, 0))
		eq(v.v_box_name(v.v_group_peek(group, 0)), "box 1")
	end },
	{ "nothing is kept by what it needs", function()
		local group = v.v_group_create()
		v.v_group_grow(group)
		refused("one argument needs the other", v.v_group_add, group, v.v_group_peek(group, 0))
		refused("one argument needs the other", v.v_group_add, group, v.v_box_inner(v.v_group_peek(group, 0)))
	end },
	{ "what a call writes to isn't given with what it has", function()
		local group, one = v.v_group_create(), box("one")
		eq(v.v_group_add(group, one), true)
		refused("one argument needs the other", v.v_group_drop_first, group, one)
		eq(v.v_group_count(group), 1)
		eq(v.v_group_drop_first(group, box("one")), v.v_box_sum(one))
		eq(v.v_group_count(group), 0)
	end },
	{ "what is shown of an object can't be written, and keeps it", function()
		local group = v.v_group_create()
		eq(v.v_group_item(group), nil)
		eq(v.v_group_label(group), nil)
		v.v_group_grow(group)
		eq(v.v_group_label(group), "full")
		local item = v.v_group_item(group)
		refused("can only be read", item.set_weight, item, 0, 1)
		refused("can only be read", v.v_items_fill, item)
		group = nil
		churn()
		eq(item:get_weight(0), 42)
	end },
	{ "flags of several bits", function()
		eq(v.v_flags(25, 0, 0), 250)
		refused("only the flags", v.v_flags, 8, 0, 0)
		refused("only the flags", v.v_flags, 16, 0, 0)
	end },
	{ "calls inside of calls have their own callbacks", function()
		local outer, inner = v.v_group_create(), v.v_group_create()
		local order = {}
		local group
		local inside = hooks_with(function()
			order[#order + 1] = "inner"
			return 0
		end)
		local outside_ = hooks_with(function()
			order[#order + 1] = "outer"
			-- C is in the middle of all that callbacks of this library are connected to.
			refused("in use by a call", v.v_hooks_run, inside, inner, 1)
			group = v.v_group_create()
			v.v_group_grow(group)
			return 0
		end)
		v.v_hooks_run(outside_, outer, 2)
		eq(v.v_group_count(group), 1)
		v.v_hooks_run(inside, inner, 1)
		eq(table.concat(order, " "), "outer outer inner")
	end },
	{ "no callback runs after one that failed", function()
		local group = v.v_group_create()
		v.v_group_grow(group)
		local count = 0
		local hooks = hooks_with(function()
			count = count + 1
			error("number " .. count, 0)
		end)
		refused("number 1", v.v_hooks_run, hooks, group, 5)
		eq(count, 1)
	end },
	{ "what a callback was shown ends with it", function()
		local group = v.v_group_create()
		v.v_group_add(group, box("abc"))
		local late, seen
		local count = 0
		v.v_hooks_run(hooks_with(function(one)
			count = count + 1
			-- The first is the group's.
			if count == 2 then
				late, seen = one, v.v_box_bytes(one)
				refused("only a callback was shown", v.v_box_inner, one)
			end
			return 0
		end), group, 1)
		churn()
		eq(seen:text(0, 3), "\0\1\2")
		refused("is closed", v.v_box_sum, late)
	end },
	{ "what a callback was shown needs the arguments of the call", function()
		local keeper = v.v_group_create()
		-- In functions, so that nothing is left on the stack.
		local function run()
			local group = v.v_group_create()
			v.v_group_add(group, box("abcdefgh"))
			local count = 0
			v.v_hooks_run(hooks_with(function(one)
				count = count + 1
				if count == 4 then
					v.v_group_add(keeper, one)
				end
				return 0
			end), group, 2)
		end
		run()
		churn()
		eq(v.v_group_count(keeper), 1)
		-- A handle without a reference would have to keep what keeps it.
		refused("only shown to a callback", v.v_group_peek, keeper, 0)
		eq(v.v_box_bytes(v.v_group_get(keeper, 0)):text(0, 8), "abcdefgh")
		-- It keeps the hooks now, and they a function that mentions it. That is never freed otherwise.
		keeper = nil
	end },
	{ "calls that call back can run often", function()
		local group = v.v_group_create()
		v.v_group_grow(group)
		local count = 0
		local hooks = hooks_with(function()
			count = count + 1
			return 0
		end)
		for _ = 1, 1000 do
			v.v_hooks_run(hooks, group, 1)
		end
		eq(count, 2000)
	end },
	{ "a library that says it wrote too much", function()
		refused("more than there was room for", v.v_lie, new.Bytes(3))
	end },
	{ "a descriptor that somebody else closed", function()
		local number = outside.next_descriptor()
		local old = assert(c.open("/dev/null", 0))
		outside.close(number)
		local own = assert(c.open("/dev/zero", 0))
		eq(old == own, false)
		refused("isn't ours to end", c.close, old)
		eq(c.read(own, new.Bytes(3)), 3)
		eq(outside.next_descriptor() == number, false)
	end },
	{ "what is loaded later belongs to the same library", function()
		local describe = require("bind.wrappers").describe
		local file = assert(bind.open(outside.arguments[1], "victim"))
		local library = assert(require("bind.library")(outside.victim, outside.read, outside.architecture))
		local first = bind.load(describe(library:derive({ "v_group_create" }).library), file, "victim")
		local second = bind.load(describe(library:derive({ "v_group_count", "v_group_destroy" }).library), file, "victim")
		local group = first.calls.v_group_create()
		eq(second.calls.v_group_count(group), 0)
		-- Another copy of it doesn't.
		refused("a v_group_t expected", v.v_group_count, group)
		second.calls.v_group_destroy(group)
		eq(group:is_open(), false)
	end },
	{ "a digest tells contents apart", function()
		local path = outside.arguments[1] .. ".digest"
		local seen = {}
		for _, text in ipairs({ "", "a", "b", "a\0", "aaaaaaaa", "aaaaaaaa\0", "aaaaaaab", ("x"):rep(65536), ("x"):rep(65537),
			("x"):rep(65536) .. "y", ("x"):rep(131072) }) do
			outside.write(path, text)
			local digest = bind.digest(path)
			eq(#digest, 16)
			eq(seen[digest], nil)
			seen[digest] = true
			eq(bind.digest(path), digest)
		end
		eq(bind.digest(path .. ".nothing"), "")
		eq(bind.open(path .. ".nothing", "x"), nil)
		eq(assert(bind.open(path, "x")).bytes(), ("x"):rep(131072))
		outside.remove(path)
	end },
	{ "a text in a field ends there", function()
		local label = new.v_label_t(1)
		eq(v.v_label_size(label), 0)
		label:set_text(0, "abc")
		eq(v.v_label_size(label), 3)
		refused("a String of at most 3 bytes", label.set_text, label, 0, "abcd")
		v.v_label_fill(label)
		refused("has no end", v.v_label_size, label)
	end },
	{ "memories can't overlap", function()
		local all = new.Floats(4)
		refused("overlap", v.v_add, all, all)
		refused("overlap", v.v_add, all:part(0, 3), all:part(1, 3))
		v.v_add(all:part(0, 2), all:part(2, 2))
	end },
}

for _, case in ipairs(CASES) do
	local ok, why = xpcall(case[2], outside.traceback)
	if not ok then
		outside.print(case[1] .. ": " .. tostring(why))
		outside.exit(false)
	end
end
CASES = nil
outside.forget_compiled()
clean()
if bind.count() ~= 0 or v.v_alive() ~= 0 then
	outside.print(bind.count() .. " objects left here, and " .. v.v_alive() .. " in C")
	outside.exit(false)
end
outside.print("all cases passed")
