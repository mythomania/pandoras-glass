-- Repositories (lua/repositories/repository.lua) with the real git. GIT says where it is.
local neighbors = require("pdog_tests.neighbors")
local results = require("results")
local support = ...

-- make(world) -> { repository, path: where its files are, again() -> another Repository of the same, as after a restart, place_for_source() -> the address of an empty repository of
--   that kind, other() -> another one like it, empty, forbid_ssh(): for those that again() gives from then on }
local IMPLS, CHECKS = {}, {}
local ANN = { name = "Ann \"Ä\" B.", address = "ann@example.org" }

local function run(world, program, call, place, environment)
	local ended, said = nil, ""
	local function hear(bytes) said = said .. bytes end
	assert(program:run(call, { process_working_directory = place, environment = environment }, { on_output = hear, on_stderr = hear, on_exit = function(ending) ended = ending end }))
	world.run(function() return ended end)
	assert(ended.process_exit_code == 0, said)
end
local function options(world, path, name, variable)
	local place = world.commands.create_path_capability(path, "write")
	return { tools = world.tools, program = assert(world.commands.open(world.need(name, variable))), place = place, folder = world.folder(path), author = ANN }
end

function IMPLS.with_git(world)
	local own, git = world.directory(), require("commands.made.git")
	local all = options(world, own.path, "git", "GIT")
	all.ssh = { path = "/nonexistent/ssh" }
	local function again() return require("repositories.git")(all) end
	run(world, all.program, git.init.call({ git.init.quiet() }), all.place)
	return { repository = again(), again = again, path = own.path, forbid_ssh = function() all.ssh = nil end, other = function() return IMPLS.with_git(world) end, place_for_source = function()
		local there = world.directory()
		run(world, all.program, git.init.call({ git.init.quiet(), git.init.bare() }), world.commands.create_path_capability(there.path, "write"))
		return there.path
	end }
end
local watched
function watched(world, own)
	local plain, other = own.again, own.other
	own.again = function() return require("repositories.repository_observer").Repository(plain(), world.watcher) end
	own.repository = own.again()
	own.other = other and function() return watched(world, other()) end
	return own
end
function IMPLS.with_git_watched(world) return watched(world, IMPLS.with_git(world)) end

-- What somebody does with the files, with what each comes to be; false: it goes.
local function change(own, files)
	for path, content in pairs(files) do
		if content then
			local up = path:match("^(.*)/")
			if up then assert(support.run(5, "mkdir", "-p", own.path .. "/" .. up)) end
			assert(support.run(5, "sh", "-c", 'printf %s "$1" > "$2"', "sh", content, own.path .. "/" .. path))
		else assert(support.run(5, "sh", "-c", 'rm "$1" && rmdir -p --ignore-fail-on-non-empty "$(dirname "$1")" 2>/dev/null; true', "sh", own.path .. "/" .. path)) end
	end
end
-- All files but those of the programs themselves, as "path=content", sorted.
local function files(own)
	local ok, text = support.run(10, "sh", "-c", 'cd "$1" && find . -type f ! -path "./.git/*" ! -name ".*ignore" | LC_ALL=C sort | while read -r f; do echo "$f=$(cat "$f")"; done', "sh", own.path)
	assert(ok, text)
	return (text:gsub("%./", ""))
end
local function save(world, own, description) return world.value(function(told) return own.repository.save_version(description, told) end) end
local function list(world, own)
	return world.value(function(told) return results.list_all_ignoring_data_losses(own.repository.list_versions, told) end)
end
local function descriptions(world, own)
	local all = {}
	for i, one in ipairs(list(world, own)) do all[i] = one.description end
	return table.concat(all, ", ")
end

function CHECKS.saving(world, own, eq)
	eq(#list(world, own), 0)
	change(own, { ["a b"] = "1", ["d/é"] = "2" })
	local version = save(world, own, "first: \"ä\"\n\nand more")
	eq(version.description, "first: \"ä\"\n\nand more")
	eq(version.author_name, ANN.name)
	local ago = world.tools.now_unix_seconds() - version.saved_at_unix_seconds
	assert(ago > -5 and ago < 100, ago)
	eq(world.ask(function(told) return own.repository.save_version("nothing", told) end).discriminator, "failed")
	eq(#list(world, own), 1)
	change(own, { ["a b"] = "3", ["d/é"] = false, ["-n"] = "4" })
	save(world, own, "-second")
	eq(descriptions(world, own), "-second, first: \"ä\"\n\nand more")
	eq(files(own), "-n=4\na b=3")
	change(own, { new = "5" })
	eq(world.ask(function(told) return own.repository.save_version("", told) end).discriminator, "failed")
	eq(world.ask(function(told) return own.repository.save_version("a\0b", told) end).discriminator, "failed")
	eq(#list(world, own), 2)
end

function CHECKS.bringing_back(world, own, eq)
	change(own, { a = "1", ["d/deep/e"] = "2", same = "s", turns = "a file" })
	local first = save(world, own, "first")
	local then_ = files(own)
	change(own, { a = "changed", ["d/deep/e"] = false, turns = false, new = "n", ["e/f"] = "x" })
	change(own, { ["turns/inside"] = "a folder" })
	local second = save(world, own, "second")
	local now = files(own)
	local back = world.value(function(told) return first.bring_back("as before", told) end)
	eq(back.description, "as before")
	eq(files(own), then_)
	eq(descriptions(world, own), "as before, second, first")
	-- It's a version like any other, so it can be taken back.
	world.value(function(told) return second.bring_back("and again", told) end)
	eq(files(own), now)
	eq(descriptions(world, own), "and again, as before, second, first")
	eq(world.value(function(told) return second.bring_back("nothing to do", told) end).description, "and again")
	eq(#list(world, own), 4)
end

function CHECKS.nothing_is_lost(world, own, eq)
	change(own, { a = "1", precious = "old", ["d/p"] = "old" })
	local first = save(world, own, "first")
	change(own, { precious = false, ["d/p"] = false, a = "2" })
	change(own, { [".gitignore"] = "precious\nd\n" })
	save(world, own, "second")
	change(own, { a = "not saved" })
	local result = world.ask(function(told) return first.bring_back("x", told) end)
	eq(result.discriminator, "failed")
	eq(files(own), "a=not saved")
	change(own, { a = "2", precious = "in no version" })
	result = world.ask(function(told) return first.bring_back("x", told) end)
	eq(result.discriminator, "failed")
	assert(result.error_message:find("precious", 1, true), result.error_message)
	eq(files(own), "a=2\nprecious=in no version")
	change(own, { precious = false, ["d/p"] = "in no version" })
	eq(world.ask(function(told) return first.bring_back("x", told) end).discriminator, "failed")
	eq(files(own), "a=2\nd/p=in no version")
	eq(#list(world, own), 2)
	change(own, { ["d/p"] = false })
	world.value(function(told) return first.bring_back("x", told) end)
	eq(files(own), "a=1\nd/p=old\nprecious=old")
end

function CHECKS.several_at_once(world, own, eq)
	change(own, { a = "1" })
	local told = {}
	local function hear(name) return function(result) told[#told + 1] = name .. " " .. result.discriminator end end
	own.repository.save_version("one", hear("save"))
	own.repository.save_version("two", hear("save"))
	own.repository.list_versions(hear("list"))
	own.repository.list_versions(hear("stopped")).cancel()
	world.run(function() return #told == 4 end)
	table.sort(told)
	eq(table.concat(told, ", "), "list done, save done, save failed, stopped stopped")
	eq(descriptions(world, own), "one")
end

function CHECKS.many(world, own, eq)
	for i = 1, 55 do
		change(own, { a = tostring(i) })
		save(world, own, "v" .. i)
	end
	local first = world.value(own.repository.list_versions)
	eq(#first.items, 50)
	change(own, { a = "later" })
	save(world, own, "later")
	local rest = world.value(first.list_more)
	eq(#rest.items, 5)
	eq(rest.list_more, nil)
	eq(first.items[50].description .. rest.items[1].description .. rest.items[5].description, "v6v5v1")
	world.value(function(told) return rest.items[5].bring_back("back", told) end)
	eq(files(own), "a=1")
end

local function home(world, own)
	for _, one in ipairs(world.value(own.repository.branches.list)) do if one.is_current then return one end end
end
local function branch(world, own, name)
	for _, one in ipairs(world.value(own.repository.branches.list)) do if one.name == name then return one end end
end
local function read(world, file) return file and world.value(file.read) or "nothing" end
-- "path: before > after", sorted.
local function told_changes(world, changes)
	local all = {}
	for i, one in ipairs(changes) do all[i] = one.path .. ": " .. read(world, one.before) .. " > " .. read(world, one.after) end
	table.sort(all)
	return table.concat(all, "\n")
end
local function unsaved(world, own) return world.value(own.repository.list_unsaved) end
local function pick(changes, path)
	for _, one in ipairs(changes) do if one.path == path then return one end end
	error("no change of " .. path)
end
local function fails(world, eq, start, what)
	local result = world.ask(start)
	eq(result.discriminator, "failed")
	if what then assert(result.error_message:find(what, 1, true), result.error_message) end
end

function CHECKS.what_changed(world, own, eq)
	change(own, { ["a b"] = "1\n", ["d/deep/é\"q"] = "2", gone = "g", same = "s", ["at@1"] = "at", ["100%25"] = "p", ["-n"] = "n" })
	eq(told_changes(world, unsaved(world, own)), "-n: nothing > n\n100%25: nothing > p\na b: nothing > 1\n\nat@1: nothing > at\nd/deep/é\"q: nothing > 2\ngone: nothing > g\nsame: nothing > s")
	local first = save(world, own, "first")
	eq(#unsaved(world, own), 0)
	change(own, { ["a b"] = "3\n", ["d/deep/é\"q"] = false, gone = false, ["new/x"] = "x", ["at@1"] = "at 2", ["100%25"] = "p 2", ["-n"] = "n 2" })
	local all = "-n: n > n 2\n100%25: p > p 2\na b: 1\n > 3\n\nat@1: at > at 2\nd/deep/é\"q: 2 > nothing\ngone: g > nothing\nnew/x: nothing > x"
	eq(told_changes(world, unsaved(world, own)), all)
	local second = save(world, own, "second")
	eq(told_changes(world, world.value(function(told) return second.list_changes_since(first, told) end)), all)
	eq(told_changes(world, world.value(function(told) return first.list_changes_since(second, told) end)):match("new/x[^\n]*"), "new/x: x > nothing")
	eq(#world.value(function(told) return first.list_changes_since(first, told) end), 0)
	local paths = {}
	for _, one in ipairs(world.value(first.list_files).items) do
		paths[#paths + 1] = one.path .. "=" .. world.value(one.read)
	end
	table.sort(paths)
	eq(table.concat(paths, ", "), "-n=n, 100%25=p, a b=1\n, at@1=at, d/deep/é\"q=2, gone=g, same=s")
end

function CHECKS.saving_some(world, own, eq)
	change(own, { a = "1", b = "1", gone = "g" })
	save(world, own, "first")
	change(own, { a = "2", b = "2", gone = false, ["d/e/new"] = "n", ["d/other"] = "o" })
	local changes = unsaved(world, own)
	local function some(...)
		local chosen = {}
		for i, path in ipairs({ ... }) do chosen[i] = pick(changes, path) end
		return function(told) return own.repository.save_some({ description = "some", changes = chosen }, told) end
	end
	fails(world, eq, some())
	fails(world, eq, some("a", "a"))
	local version = world.value(some("a", "gone", "d/e/new"))
	eq(version.description, "some")
	eq(files(own), "a=2\nb=2\nd/e/new=n\nd/other=o")
	eq(told_changes(world, unsaved(world, own)), "b: 1 > 2\nd/other: nothing > o")
	-- It's saved already.
	fails(world, eq, some("a"))
	save(world, own, "the rest")
	eq(#unsaved(world, own), 0)
	eq(#list(world, own), 3)
end

function CHECKS.saving_parts_of_a_file(world, own, eq)
	change(own, { a = "1\n2\n3\n", b = "b", gone = "g" })
	local first = save(world, own, "first")
	change(own, { a = "one\n2\nthree\n", b = "bb", gone = false, new = "x\ny\n" })
	local changes = unsaved(world, own)
	local version = world.value(function(told) return own.repository.save_parts({ description = "parts", parts = { { change = pick(changes, "a"), content = "one\n2\n3\n" }, { change = pick(changes, "new"), content = "x\n" }, { change = pick(changes, "gone") } } }, told) end)
	eq(told_changes(world, world.value(function(told) return version.list_changes_since(first, told) end)), "a: 1\n2\n3\n > one\n2\n3\n\ngone: g > nothing\nnew: nothing > x\n")
	eq(files(own), "a=one\n2\nthree\nb=bb\nnew=x\ny")
	eq(told_changes(world, unsaved(world, own)), "a: one\n2\n3\n > one\n2\nthree\n\nb: b > bb\nnew: x\n > x\ny\n")
end

function CHECKS.lines(world, own, eq)
	change(own, { a = "1\n2\n" })
	save(world, own, "first\n\nmore")
	change(own, { a = "1\n\ttwo\nthree\n" })
	local version = save(world, own, "second")
	local file = world.value(version.list_files).items[1]
	local all = {}
	for i, one in ipairs(world.value(file.list_lines)) do
		all[i] = one.text .. " " .. one.description .. " " .. one.author_name
		assert(math.abs(world.tools.now_unix_seconds() - one.saved_at_unix_seconds) < 100)
	end
	eq(table.concat(all, "\n"), ("1 first X\n\ttwo second X\nthree second X"):gsub("X", ANN.name))
end

function CHECKS.branches(world, own, eq)
	local branches = own.repository.branches
	change(own, { a = "1\n", gone = "g" })
	save(world, own, "first")
	local main = home(world, own)
	fails(world, eq, function(told) return branches.add("a b", told) end)
	fails(world, eq, function(told) return branches.add("-x", told) end)
	local side = world.value(function(told) return branches.add("side", told) end)
	fails(world, eq, function(told) return branches.add("side", told) end)
	eq(side.name, "side")
	eq(side.is_current, false)
	eq(home(world, own).name, main.name)
	change(own, { b = "main's" })
	local result = world.ask(side.switch_to)
	eq(result.discriminator, "failed")
	save(world, own, "in main")
	world.value(side.switch_to)
	eq(home(world, own).name, "side")
	eq(files(own), "a=1\ngone=g")
	change(own, { c = "side's", gone = false })
	save(world, own, "in side")
	eq(descriptions(world, own), "in side, first")
	eq(world.value(function(told) return results.list_all_ignoring_data_losses(branch(world, own, main.name).list_versions, told) end)[1].description, "in main")
	world.value(branch(world, own, main.name).switch_to)
	eq(files(own), "a=1\nb=main's\ngone=g")
	fails(world, eq, main.remove)
	change(own, { c = "in the way" })
	fails(world, eq, function(told) return side.merge("both", told) end)
	change(own, { c = false })
	local merged = world.value(function(told) return side.merge("both", told) end)
	eq(merged.discriminator, "merged")
	eq(files(own), "a=1\nb=main's\nc=side's")
	eq(#unsaved(world, own), 0)
	eq(world.value(function(told) return side.merge("again", told) end).discriminator, "nothing new")
	eq(#world.value(own.repository.list_open_merges), 0)
	world.value(side.remove)
	eq(branch(world, own, "side"), nil)
	fails(world, eq, side.list_versions)
	-- What isn't here can't be brought along.
	change(own, { a = "2\n" })
	save(world, own, "after")
	eq(list(world, own)[1].description, "after")
end

-- Both sides change the same, and "side" is what is to come in.
local function diverge(world, own)
	change(own, { a = "1\n", ["d/gone"] = "g\n", both = "b\n", same = "s" })
	save(world, own, "first")
	local main = home(world, own)
	local side = world.value(function(told) return own.repository.branches.add("side", told) end)
	world.value(side.switch_to)
	change(own, { a = "side\n", ["d/gone"] = false, both = "side\n", new = "n" })
	save(world, own, "in side")
	world.value(branch(world, own, main.name).switch_to)
	change(own, { a = "main\n", ["d/gone"] = "changed\n", both = "main\n" })
	save(world, own, "in main")
	return side
end
local function conflict(merged, path)
	for _, one in ipairs(merged.conflicts) do if one.path == path then return one end end
	error("no conflict at " .. path)
end

function CHECKS.conflicts(world, own, eq)
	local side = diverge(world, own)
	local before = files(own)
	local merged = world.value(function(told) return side.merge("both", told) end)
	eq(merged.discriminator, "conflicted")
	eq(#merged.conflicts, 3)
	local a = conflict(merged, "a")
	eq(a.before and world.value(a.before.read) or "1\n", "1\n")
	eq(world.value(a.ours.read) .. world.value(a.theirs.read), "main\nside\n")
	eq(conflict(merged, "d/gone").theirs, nil)
	fails(world, eq, function(told) return own.repository.save_version("half", told) end)
	fails(world, eq, function(told) return merged.finish("half", told) end)
	-- As it was.
	world.value(merged.give_up)
	eq(files(own), before)
	eq(#unsaved(world, own), 0)
	eq(#world.value(own.repository.list_open_merges), 0)
	fails(world, eq, merged.give_up)
	eq(list(world, own)[1].description, "in main")
	-- Given up after something was settled.
	merged = world.value(function(told) return side.merge("both", told) end)
	world.value(function(told) return conflict(merged, "a").settle("something\n", told) end)
	world.value(conflict(merged, "both").settle_by_removing)
	world.value(conflict(merged, "d/gone").settle_by_removing)
	world.value(merged.give_up)
	eq(files(own), before)
	eq(#unsaved(world, own), 0)
	-- And to the end, after a restart in the middle of it.
	merged = world.value(function(told) return side.merge("both", told) end)
	world.value(function(told) return conflict(merged, "a").settle("wrong\n", told) end)
	world.value(function(told) return conflict(merged, "a").settle("main and side\n", told) end)
	own.repository = own.again()
	merged = world.value(own.repository.list_open_merges)[1]
	world.value(conflict(merged, "both").settle_by_removing)
	fails(world, eq, function(told) return merged.finish("half", told) end)
	world.value(conflict(merged, "d/gone").settle_by_removing)
	local version = world.value(function(told) return merged.finish("-both \"now\"", told) end)
	eq(version.description, "-both \"now\"")
	eq(files(own), "a=main and side\nnew=n\nsame=s")
	eq(#unsaved(world, own), 0)
	eq(#world.value(own.repository.list_open_merges), 0)
	eq(world.value(function(told) return branch(world, own, "side").merge("again", told) end).discriminator, "nothing new")
end

function CHECKS.names(world, own, eq)
	local repository = own.repository
	change(own, { a = "1" })
	local first = save(world, own, "first")
	change(own, { a = "2" })
	local second = save(world, own, "second")
	eq(#world.value(repository.list_names), 0)
	world.value(function(told) return first.add_name("v1.0", told) end)
	world.value(function(told) return second.add_name("v2/x", told) end)
	fails(world, eq, function(told) return second.add_name("v1.0", told) end)
	fails(world, eq, function(told) return second.add_name("--delete", told) end)
	local all = {}
	for i, one in ipairs(world.value(repository.list_names)) do all[i] = one.name .. "=" .. one.version.description end
	table.sort(all)
	eq(table.concat(all, ", "), "v1.0=first, v2/x=second")
	for _, one in ipairs(world.value(repository.list_names)) do if one.name == "v1.0" then world.value(one.remove) end end
	eq(#world.value(repository.list_names), 1)
	eq(#list(world, own), 2)
end

function CHECKS.sources(world, own, eq)
	local sources = own.repository.sources
	local address = own.place_for_source()
	change(own, { a = "1" })
	save(world, own, "first")
	local main = home(world, own)
	eq(#world.value(sources.list), 0)
	fails(world, eq, function(told) return sources.add({ name = "--x", address = address }, told) end)
	fails(world, eq, function(told) return sources.add({ name = "x", address = "--upload-pack=x" }, told) end)
	local source = world.value(function(told) return sources.add({ name = "origin", address = address }, told) end)
	eq(#world.value(sources.list), 1)
	eq(world.value(source.send_versions).discriminator, "done")
	local other = own.other()
	local theirs = world.value(function(told) return other.repository.sources.add({ name = "origin", address = address }, told) end)
	eq(world.value(theirs.get_versions).discriminator, "done")
	eq(files(other), "")
	local name = theirs.name .. "/" .. main.name
	local come = branch(world, other, name)
	eq(come.is_current, false)
	eq(world.value(function(told) return come.merge("x", told) end).discriminator, "merged")
	eq(files(other), "a=1")
	-- Both save, and send.
	home(world, other)
	change(other, { b = "theirs" })
	save(world, other, "theirs")
	eq(world.value(theirs.send_versions).discriminator, "done")
	change(own, { c = "ours" })
	save(world, own, "ours")
	fails(world, eq, source.send_versions)
	eq(world.value(source.get_versions).discriminator, "done")
	eq(files(own), "a=1\nc=ours")
	eq(#list(world, own), 2)
	eq(world.value(function(told) return branch(world, own, source.name .. "/" .. main.name).merge("both", told) end).discriminator, "merged")
	eq(files(own), "a=1\nb=theirs\nc=ours")
	eq(world.value(source.send_versions).discriminator, "done")
	eq(world.value(theirs.get_versions).discriminator, "done")
	eq(world.value(function(told) return branch(world, other, name).merge("x", told) end).discriminator, "merged")
	eq(files(other), "a=1\nb=theirs\nc=ours")
	world.value(source.remove)
	eq(#world.value(sources.list), 0)
end

function CHECKS.others_things_are_refused(world, own, eq)
	local other = own.other()
	change(own, { a = "1" })
	change(other, { a = "1" })
	local version, foreign = save(world, own, "one"), save(world, other, "one")
	fails(world, eq, function(told) return version.list_changes_since(foreign, told) end, "isn't from here")
	change(own, { a = "2" })
	change(other, { a = "2" })
	fails(world, eq, function(told) return own.repository.save_some({ description = "x", changes = unsaved(world, other) }, told) end, "list_unsaved")
	-- What was told as a difference between versions isn't what isn't saved.
	local second = save(world, other, "two")
	local between = world.value(function(told) return second.list_changes_since(foreign, told) end)
	change(other, { a = "3" })
	fails(world, eq, function(told) return other.repository.save_some({ description = "x", changes = between }, told) end, "list_unsaved")
	eq(#list(world, own), 1)
	eq(#list(world, other), 2)
end

-- git's own server for HTTP, which only lets "ann" in, and what it was sent as a login. -> the address of an empty repository there
local function git_over_http(world)
	local git, there = require("commands.made.git"), world.directory()
	local program = assert(world.commands.open(world.need("git", "GIT")))
	run(world, program, git.init.call({ git.init.quiet(), git.init.bare(), git.init.text("r.git") }), world.commands.create_path_capability(there.path, "write"))
	local logins, close = {}, nil
	local listen = require("linux.listeners").create_listen_function(support.libc, support.memory, world.sockets, function() end)
	local listener = assert(listen(0, function(connection)
		local received, sent, is_answered = "", "", false
		local function handle()
			local more = connection:read(65536)
			received = received .. (more or "")
			local head, stop = received:match("^(.-)\r\n\r\n()")
			if head and not is_answered and #received - stop + 1 >= tonumber(head:lower():match("\r\ncontent%-length: *(%d+)") or 0) then
				is_answered = true
				local method, path, query = head:match("^(%S+) ([^%s?]*)%??(%S*)")
				local login = head:match("\r\nAuthorization: Basic (%S+)")
				logins[#logins + 1] = login and require("web.hash").bytes_from_base64(login) or "none"
				if logins[#logins] ~= "ann:made up" then sent = 'HTTP/1.1 401 Unauthorized\r\nWWW-Authenticate: Basic realm="r"\r\nContent-Length: 0\r\nConnection: close\r\n\r\n' else
					local environment, output = { "GIT_PROJECT_ROOT=" .. there.path, "GIT_HTTP_EXPORT_ALL=1", "REMOTE_USER=ann", "PATH_INFO=" .. path, "QUERY_STRING=" .. query, "REQUEST_METHOD=" .. method, "CONTENT_LENGTH=" .. #received - stop + 1 }, ""
					for name, variable in pairs({ ["Content%-Type"] = "CONTENT_TYPE", ["Content%-Encoding"] = "HTTP_CONTENT_ENCODING", ["Git%-Protocol"] = "HTTP_GIT_PROTOCOL" }) do
						local value = head:match("\r\n" .. name .. ": ([^\r]*)")
						if value then environment[#environment + 1] = variable .. "=" .. value end
					end
					local own = assert(program:run(require("commands.argument_list").create_call("git", { "http-backend" }, {}), { process_working_directory = world.commands.create_path_capability(there.path, "write"), environment = environment, accepts_input = true }, { on_output = function(bytes) output = output .. bytes end, on_exit = function()
						sent = "HTTP/1.1 " .. (output:match("^Status: ([^\r]*)") or "200 OK") .. "\r\nConnection: close\r\n" .. output
						connection:watch(handle, "both")
					end }))
					own:write(received:sub(stop))
					own:finish_input()
				end
			end
			if sent ~= "" then
				sent = sent:sub((connection:write(sent) or #sent) + 1)
				if sent == "" then return connection:close() end
			end
			connection:watch(handle, sent ~= "" and "both" or "read")
		end
		connection:watch(handle, "read")
	end))
	close = function() listener:close() end
	return ("http://127.0.0.1:%d/r.git"):format(listener.port), logins, close
end

function CHECKS.a_login(world, own, eq)
	local address, logins, close = git_over_http(world)
	change(own, { a = "1" })
	save(world, own, "first")
	home(world, own)
	local source = world.value(function(told) return own.repository.sources.add({ name = "origin", address = address }, told) end)
	local got = world.value(source.send_versions)
	eq(got.discriminator, "needs login")
	assert(got.for_what:find("127.0.0.1", 1, true), got.for_what)
	-- What is wrong is asked for again.
	local again = world.value(function(told) return got.go_on({ user_name = "ann", password = "wrong" }, told) end)
	eq(again.discriminator, "needs login")
	eq(world.value(function(told) return again.go_on({ user_name = "ann", password = "made up" }, told) end).discriminator, "done")
	eq(world.value(source.get_versions).discriminator, "needs login")
	eq(world.value(function(told) return got.go_on({ user_name = "ann", password = "made up" }, told) end).discriminator, "done")
	eq(branch(world, own, "origin/" .. home(world, own).name).name:match("^origin/") , "origin/")
	eq(logins[1], "none")
	-- Nothing of it stays, neither in the repository nor in what is noted of the watched one.
	local ok, found = support.run(10, "grep", "-rlE", "made up|YW5uOm1hZGUgdXA=", own.path, world.home)
	eq(ok and found or "", "")
	eq(world.texts_in_log():find("made up", 1, true), nil)
	close()
end

-- One that may not use SSH doesn't, whatever the repository itself says.
function CHECKS.a_command_that_the_repository_brings(world, own, eq)
	change(own, { a = "1" })
	save(world, own, "first")
	assert(support.run(5, "sh", "-c", [[cd "$1" && printf '[core]\n\tsshCommand = touch "%s/ran"; false\n' "$1" >> .git/config]], "sh", own.path))
	world.value(function(told) return own.repository.sources.add({ name = "origin", address = "ssh://127.0.0.1:1/things" }, told) end)
	own.forbid_ssh()
	local result = world.ask(world.value(own.again().sources.list)[1].get_versions)
	eq(result.discriminator, "failed")
	assert(result.error_message:find("may not use SSH", 1, true), result.error_message)
	eq(support.run(5, "test", "-e", own.path .. "/ran"), false)
end

return neighbors.each(support, IMPLS, CHECKS)
