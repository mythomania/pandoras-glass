-- The repositories: the same tests for each impl of lua/repositories/repository.lua, with real programs. GIT, JJ, PIJUL, SVN, SVNADMIN and
-- SVNSERVE say where these are, SSH_AGENT, SSH_ADD and SSH_KEYGEN what Pijul signs with, and SSH_PROGRAM and SOFT_SERVE how git reaches a server.
local neighbors = require("neighbors")
local results = require("results")
local support = ...

-- make(world) -> { repository, path: where its files are, ignore: the file that says what is ignored, or a function for that, can: which of the Optional functions are there,
--   begun: how many versions there are already, again() -> another Repository of the same, as after a restart, place_for_source() -> the address of
--   an empty repository of that kind, other() -> another one like it, empty, close() }
local IMPLS, CHECKS = {}, {}
local ANN = { name = "Ann \"Ä\" B.", address = "ann@example.org" }

local function run(world, program, call, place, environment)
	local ended, said = nil, ""
	local function hear(bytes) said = said .. bytes end
	assert(program:run(call, { directory = place, environment = environment }, { output = hear, said = hear, ended = function(ending) ended = ending end }))
	world.run(function() return ended end)
	assert(ended.code == 0, said)
end
local function options(world, path, name, variable)
	local place = world.commands.place(path, "write")
	return { tools = world.tools, program = assert(world.commands.open(world.need(name, variable))), place = place, folder = world.folder(path), author = ANN }
end

-- Fills `ssh`, which the repositories were made with, so that a server of git with SSH is reached: with keys and known servers of its own. What
-- it gives has names of the settings that lead to it: "right", "unknown" (another key than the known one) and "refused" (a key that isn't let in).
local function git_over_ssh(world, ssh)
	local own, port, keygen = world.directory(), world.port(), world.need("ssh-keygen", "SSH_KEYGEN")
	for _, name in ipairs({ "ann", "stranger" }) do assert(support.run(10, keygen, "-q", "-t", "ed25519", "-N", "", "-C", "", "-f", own.path .. "/" .. name)) end
	local git_path = world.need("git", "GIT")
	local server = world.serve(world.need("soft", "SOFT_SERVE"), { "serve" }, { "PATH=" .. git_path:match("^(.*)/"), "SOFT_SERVE_DATA_PATH=" .. own.path .. "/data", "SOFT_SERVE_INITIAL_ADMIN_KEYS=" .. support.read(own.path .. "/ann.pub"),
		"SOFT_SERVE_SSH_LISTEN_ADDR=127.0.0.1:" .. port, "SOFT_SERVE_SSH_PUBLIC_URL=ssh://127.0.0.1:" .. port, "SOFT_SERVE_HTTP_ENABLED=false", "SOFT_SERVE_GIT_ENABLED=false", "SOFT_SERVE_STATS_ENABLED=false" }, port)
	local function known(name, key) own.write(name, ("[127.0.0.1]:%d %s"):format(port, key)) end
	known("known", support.read(own.path .. "/data/ssh/soft_serve_host_ed25519.pub"))
	known("others", support.read(own.path .. "/stranger.pub"))
	-- Without IdentityAgent, IdentitiesOnly and the files, ssh would look at those of whoever runs the tests.
	for name, with in pairs({ right = { "ann", "known" }, unknown = { "ann", "others" }, refused = { "stranger", "known" } }) do
		own.write(name, ("User ann\nIdentityFile %s/%s\nIdentitiesOnly yes\nIdentityAgent none\nUserKnownHostsFile %s/%s\nGlobalKnownHostsFile /dev/null\n"):format(own.path, with[1], own.path, with[2]))
	end
	return { address = ("ssh://127.0.0.1:%d/things"):format(port), server = server, use = function(name) ssh.settings_path = own.path .. "/" .. name end }
end

local GIT_CAN = "add_name branches lines names remove save_parts sources switch_to"

function IMPLS.with_git(world)
	local own, git = world.directory(), require("commands.made.git")
	local all = options(world, own.path, "git", "GIT")
	all.ssh = { path = support.program("SSH_PROGRAM", "ssh") or "/nonexistent/ssh" }
	local function again() return require("repositories.git")(all) end
	run(world, all.program, git.init.call({ git.init.quiet() }), all.place)
	return { repository = again(), again = again, path = own.path, ignore = ".gitignore", begun = 0, can = GIT_CAN, takes_logins = true, ssh = all.ssh, forbid_ssh = function() all.ssh = nil end, other = function() return IMPLS.with_git(world) end, place_for_source = function()
		local there = world.directory()
		run(world, all.program, git.init.call({ git.init.quiet(), git.init.bare() }), world.commands.place(there.path, "write"))
		return there.path
	end }
end
local watched
function watched(world, own)
	local plain, other = own.again, own.other
	own.again = function() return require("repositories.repository_watched").Repository(plain(), world.watcher) end
	own.repository = own.again()
	own.other = other and function() return watched(world, other()) end
	return own
end
function IMPLS.with_git_watched(world) return watched(world, IMPLS.with_git(world)) end
function IMPLS.with_jj(world)
	local own, jj, git = world.directory(), require("commands.made.jj"), require("commands.made.git")
	local all = options(world, own.path, "jj", "JJ")
	all.git_path = world.need("git", "GIT")
	all.ssh = { path = support.program("SSH_PROGRAM", "ssh") or "/nonexistent/ssh" }
	local function again() return require("repositories.jj")(all) end
	run(world, all.program, jj.git_init.call({}), all.place)
	return { repository = again(), again = again, path = own.path, ignore = ".gitignore", begun = 0, can = "add_name branches lines names remove sources switch_to undo", takes_logins = true, ssh = all.ssh, forbid_ssh = function() all.ssh = nil end, other = function() return IMPLS.with_jj(world) end, place_for_source = function()
		local there = world.directory()
		run(world, assert(world.commands.open(all.git_path)), git.init.call({ git.init.quiet(), git.init.bare() }), world.commands.place(there.path, "write"))
		return there.path
	end }
end
local function pijul_identity(world, all)
	local keys, pijul, words = world.directory(), require("commands.made.pijul"), require("commands.words")
	local key, socket = keys.path .. "/key", keys.path .. "/agent"
	assert(support.run(10, world.need("ssh-keygen", "SSH_KEYGEN"), "-q", "-t", "ed25519", "-N", "", "-C", "", "-f", key))
	local environment, agent = { "SSH_AUTH_SOCK=" .. socket }, assert(world.commands.open(world.need("ssh-agent", "SSH_AGENT")))
	local said, ended = "", nil
	local running = assert(agent:run(words.call("ssh-agent", {}, { words.raw("-D"), words.raw("-a"), words.raw(socket) }), { directory = all.place }, { output = function(bytes) said = said .. bytes end, ended = function(ending) ended = ending end }))
	-- It says where it listens once it does.
	world.run(function() return said:find("SSH_AUTH_SOCK", 1, true) end)
	run(world, assert(world.commands.open(world.need("ssh-add", "SSH_ADD"))), words.call("ssh-add", {}, { words.raw("-q"), words.raw(key) }), all.place, environment)
	local new = pijul.identity_new
	run(world, all.program, new.call({ new.no_link(), new.display_name(ANN.name), new.email(ANN.address), new.text("ann") }), all.place, environment)
	return environment, function()
		running:stop()
		world.run(function() return ended end)
	end
end
-- environment: of another one in the same world, whose identity this one has too.
function IMPLS.with_pijul(world, _, environment)
	local own, pijul = world.directory(), require("commands.made.pijul")
	local all = options(world, own.path, "pijul", "PIJUL")
	if not environment then environment, all.close = pijul_identity(world, all) end
	run(world, all.program, pijul.init.call({}), all.place, environment)
	-- Pijul begins with one of its own.
	assert(support.run(5, "rm", own.path .. "/.ignore"))
	local function again() return require("repositories.pijul")({ tools = world.tools, program = all.program, place = all.place, folder = all.folder, identity = "ann", environment = environment, gzip = world.format("gzip"), tar = world.format("tar") }) end
	return { repository = again(), again = again, path = own.path, ignore = ".ignore", begun = 0, can = "branches lines remove sources switch_to", keeps_both = true, other = function() return IMPLS.with_pijul(world, nil, environment) end, place_for_source = function()
		local there = world.directory()
		run(world, all.program, pijul.init.call({}), world.commands.place(there.path, "write"), environment)
		return there.path
	end, close = all.close }
end

-- A repository on a server with a password, with the usual folders for branches; or only a folder on this computer, without any.
local svn_impl
function svn_impl(world, is_served)
	local there, svn, words, begun = world.directory(), assert(world.commands.open(world.need("svn", "SVN"))), require("commands.words"), 0
	local anywhere, admin = world.commands.place(there.path, "write"), assert(world.commands.open(world.need("svnadmin", "SVNADMIN")))
	run(world, admin, words.call("svnadmin", { "create", "r" }, {}), anywhere)
	local address, at = "file://" .. there.path .. "/r", ""
	if is_served then
		run(world, svn, words.call("svn", { "mkdir", "--quiet", "--username=ann", "--message=layout", address .. "/trunk", address .. "/branches" }, {}), anywhere)
		assert(support.run(5, "sh", "-c", [[printf '[general]\nanon-access = none\nauth-access = write\npassword-db = passwd\n' > "$1/svnserve.conf"; printf '[users]\nann = made up\n' > "$1/passwd"]], "sh", there.path .. "/r/conf"))
		local port = world.port()
		world.serve(world.need("svnserve", "SVNSERVE"), { "--daemon", "--foreground", "--listen-host=127.0.0.1", "--listen-port=" .. port, "--root=" .. there.path }, {}, port)
		address, at, begun = ("svn://127.0.0.1:%d/r"):format(port), "/trunk", 1
	end
	local function copy()
		local own = world.directory()
		local all = options(world, own.path, "svn", "SVN")
		all.author, all.login = nil, { user_name = "ann", password = is_served and "made up" or "" }
		all.branches = is_served and { main = "trunk", folder = "branches" } or nil
		-- A password that is only in a test.
		run(world, svn, words.call("svn", { "checkout", "--quiet", "--non-interactive", "--no-auth-cache", "--username=ann", "--password=" .. all.login.password, address .. at, "." }, {}), all.place)
		local function again() return require("repositories.svn")(all) end
		return { repository = again(), again = again, path = own.path, begun = begun, author_name = "ann", is_seen_by_others = true, tells_branches = true, can = is_served and "branches lines remove switch_to take_in" or "lines take_in",
			ignore = function(names) run(world, svn, words.call("svn", { "propset", "--quiet", "svn:ignore", names, "." }, {}), all.place) end,
			other = function() return svn_impl(world, is_served) end, beside = copy }
	end
	return copy()
end
function IMPLS.with_svn(world) return svn_impl(world, true) end
function IMPLS.with_svn_watched(world) return watched(world, svn_impl(world, true)) end
function IMPLS.with_svn_folder(world) return svn_impl(world, false) end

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
local function ignore(own, names)
	if type(own.ignore) == "function" then own.ignore(names) else change(own, { [own.ignore] = names }) end
end
-- All files but those of the programs themselves, as "path=content", sorted.
local function files(own)
	local ok, text = support.run(10, "sh", "-c", 'cd "$1" && find . -type f ! -path "./.git/*" ! -path "./.jj/*" ! -path "./.pijul/*" ! -path "./.svn/*" ! -name ".*ignore" | LC_ALL=C sort | while read -r f; do echo "$f=$(cat "$f")"; done', "sh", own.path)
	assert(ok, text)
	return (text:gsub("%./", ""))
end
local function save(world, own, description) return world.value(function(told) return own.repository.save_version(description, told) end) end
-- Those that the test has made.
local function list(world, own)
	local all = world.value(function(told) return results.list_all(own.repository.list_versions, told) end)
	for _ = 1, own.begun do table.remove(all) end
	return all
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
	eq(version.author_name, own.author_name or ANN.name)
	local ago = world.tools.unix_time() - version.saved_at_unix_seconds
	assert(ago > -5 and ago < 100, ago)
	eq(world.ask(function(told) return own.repository.save_version("nothing", told) end).is, "failed")
	eq(#list(world, own), 1)
	change(own, { ["a b"] = "3", ["d/é"] = false, ["-n"] = "4" })
	save(world, own, "-second")
	eq(descriptions(world, own), "-second, first: \"ä\"\n\nand more")
	eq(files(own), "-n=4\na b=3")
	change(own, { new = "5" })
	eq(world.ask(function(told) return own.repository.save_version("", told) end).is, "failed")
	eq(world.ask(function(told) return own.repository.save_version("a\0b", told) end).is, "failed")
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
	ignore(own, "precious\nd\n")
	save(world, own, "second")
	change(own, { a = "not saved" })
	local result = world.ask(function(told) return first.bring_back("x", told) end)
	eq(result.is, "failed")
	eq(files(own), "a=not saved")
	change(own, { a = "2", precious = "in no version" })
	result = world.ask(function(told) return first.bring_back("x", told) end)
	eq(result.is, "failed")
	assert(result.why:find("precious", 1, true), result.why)
	eq(files(own), "a=2\nprecious=in no version")
	change(own, { precious = false, ["d/p"] = "in no version" })
	eq(world.ask(function(told) return first.bring_back("x", told) end).is, "failed")
	eq(files(own), "a=2\nd/p=in no version")
	eq(#list(world, own), 2)
	change(own, { ["d/p"] = false })
	world.value(function(told) return first.bring_back("x", told) end)
	eq(files(own), "a=1\nd/p=old\nprecious=old")
end

function CHECKS.several_at_once(world, own, eq)
	change(own, { a = "1" })
	local told = {}
	local function hear(name) return function(result) told[#told + 1] = name .. " " .. result.is end end
	own.repository.save_version("one", hear("save"))
	own.repository.save_version("two", hear("save"))
	own.repository.list_versions(hear("list"))
	own.repository.list_versions(hear("stopped")).stop()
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
	eq(#rest.items, 5 + own.begun)
	eq(rest.list_more, nil)
	eq(first.items[50].description .. rest.items[1].description .. rest.items[5].description, "v6v5v1")
	world.value(function(told) return rest.items[5].bring_back("back", told) end)
	eq(files(own), "a=1")
end

-- The current branch. Not every program has one from the beginning.
local function home(world, own)
	local branches = own.repository.branches
	for _, one in ipairs(world.value(branches.list)) do if one.is_current then return one end end
	world.value(world.value(function(told) return branches.add("main", told) end).switch_to)
	return home(world, own)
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
	eq(result.is, "failed")
	if what then assert(result.why:find(what, 1, true), result.why) end
end

function CHECKS.which_functions_there_are(world, own, eq)
	change(own, { a = "1" })
	local version, repository, can = save(world, own, "one"), own.repository, {}
	local file = world.value(version.list_files).items[1]
	local function note(name, is_there) if is_there then can[#can + 1] = name end end
	note("add_name", version.add_name)
	note("branches", repository.branches)
	note("lines", file.list_lines)
	note("names", repository.list_names)
	if repository.branches then
		local one = home(world, own)
		note("remove", one.remove)
	end
	note("save_parts", repository.save_parts)
	note("sources", repository.sources)
	note("switch_to", repository.branches and home(world, own).switch_to)
	note("take_in", repository.take_in_what_others_saved)
	note("undo", repository.undo_last)
	eq(table.concat(can, " "), own.can)
	eq(repository.is_seen_by_others, own.is_seen_by_others == true)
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
	if not own.repository.save_parts then return end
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
	if not file.list_lines then return end
	local all = {}
	for i, one in ipairs(world.value(file.list_lines)) do
		all[i] = one.text .. " " .. one.description .. " " .. one.author_name
		assert(math.abs(world.tools.unix_time() - one.saved_at_unix_seconds) < 100)
	end
	eq(table.concat(all, "\n"), ("1 first X\n\ttwo second X\nthree second X"):gsub("X", own.author_name or ANN.name))
end

function CHECKS.branches(world, own, eq)
	local branches = own.repository.branches
	if not branches then return end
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
	eq(result.is, "failed")
	save(world, own, "in main")
	world.value(side.switch_to)
	eq(home(world, own).name, "side")
	eq(files(own), "a=1\ngone=g")
	change(own, { c = "side's", gone = false })
	save(world, own, "in side")
	eq(descriptions(world, own), own.tells_branches and "in side, The branch side, first" or "in side, first")
	eq(world.value(function(told) return results.list_all(branch(world, own, main.name).list_versions, told) end)[1].description, "in main")
	world.value(branch(world, own, main.name).switch_to)
	eq(files(own), "a=1\nb=main's\ngone=g")
	fails(world, eq, main.remove)
	change(own, { c = "in the way" })
	fails(world, eq, function(told) return side.merge("both", told) end)
	change(own, { c = false })
	local merged = world.value(function(told) return side.merge("both", told) end)
	eq(merged.is, "merged")
	eq(files(own), "a=1\nb=main's\nc=side's")
	eq(#unsaved(world, own), 0)
	eq(world.value(function(told) return side.merge("again", told) end).is, "nothing new")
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
	if not own.repository.branches then return end
	local side = diverge(world, own)
	local before = files(own)
	local merged = world.value(function(told) return side.merge("both", told) end)
	eq(merged.is, "conflicted")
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
	eq(world.value(function(told) return branch(world, own, "side").merge("again", told) end).is, "nothing new")
end

function CHECKS.names(world, own, eq)
	local repository = own.repository
	if not repository.list_names then return end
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
	if not sources then return end
	local address = own.place_for_source()
	change(own, { a = "1" })
	save(world, own, "first")
	local main = home(world, own)
	eq(#world.value(sources.list), 0)
	fails(world, eq, function(told) return sources.add({ name = "--x", address = address }, told) end)
	fails(world, eq, function(told) return sources.add({ name = "x", address = "--upload-pack=x" }, told) end)
	local source = world.value(function(told) return sources.add({ name = "origin", address = address }, told) end)
	eq(#world.value(sources.list), 1)
	eq(world.value(source.send_versions).is, "done")
	local other = own.other()
	local ok, trouble = xpcall(function()
		local theirs = world.value(function(told) return other.repository.sources.add({ name = "origin", address = address }, told) end)
		eq(world.value(theirs.get_versions).is, "done")
		eq(files(other), "")
		local name = theirs.name .. "/" .. main.name
		local come = branch(world, other, name)
		eq(come.is_current, false)
		eq(world.value(function(told) return come.merge("x", told) end).is, "merged")
		eq(files(other), "a=1")
		-- Both save, and send.
		home(world, other)
		change(other, { b = "theirs" })
		save(world, other, "theirs")
		eq(world.value(theirs.send_versions).is, "done")
		change(own, { c = "ours" })
		save(world, own, "ours")
		if not own.keeps_both then fails(world, eq, source.send_versions) end
		eq(world.value(source.get_versions).is, "done")
		eq(files(own), "a=1\nc=ours")
		eq(#list(world, own), 2)
		eq(world.value(function(told) return branch(world, own, source.name .. "/" .. main.name).merge("both", told) end).is, "merged")
		eq(files(own), "a=1\nb=theirs\nc=ours")
		eq(world.value(source.send_versions).is, "done")
		eq(world.value(theirs.get_versions).is, "done")
		eq(world.value(function(told) return branch(world, other, name).merge("x", told) end).is, "merged")
		eq(files(other), "a=1\nb=theirs\nc=ours")
	end, support.traceback)
	if other.close then other.close() end
	if not ok then error(trouble, 0) end
	if source.remove then
		world.value(source.remove)
		eq(#world.value(sources.list), 0)
	end
end

function CHECKS.undoing(world, own, eq)
	local undo = own.repository.undo_last
	if not undo then return end
	change(own, { a = "1" })
	local first = save(world, own, "first")
	home(world, own)
	change(own, { a = "2" })
	save(world, own, "second")
	fails(world, eq, function(told)
		change(own, { a = "3" })
		return undo(told)
	end)
	change(own, { a = "2" })
	world.value(undo)
	-- The file stays, and isn't saved any more.
	eq(descriptions(world, own), "first")
	eq(told_changes(world, unsaved(world, own)), "a: 1 > 2")
	save(world, own, "second again")
	world.value(function(told) return first.bring_back("back", told) end)
	eq(files(own), "a=1")
	world.value(undo)
	eq(descriptions(world, own), "second again, first")
	eq(files(own), "a=2")
	eq(home(world, own).name, "main")
end

function CHECKS.taking_in_what_others_saved(world, own, eq)
	local take_in = own.repository.take_in_what_others_saved
	if not take_in then return end
	change(own, { a = "1\n", ["d/b"] = "1\n" })
	local first = save(world, own, "first")
	local other = own.beside()
	eq(files(other), "a=1\nd/b=1")
	eq(world.value(take_in).is, "nothing new")
	change(other, { a = "theirs\n", new = "n" })
	save(world, other, "theirs")
	change(own, { ["d/b"] = "ours\n" })
	-- What nobody here has seen isn't saved along.
	fails(world, eq, function(told) return own.repository.save_version("ours", told) end, "taken in first")
	eq(#list(world, own), 1)
	local merged = world.value(take_in)
	eq(merged.is, "merged")
	eq(merged.version.description, "theirs")
	eq(files(own), "a=theirs\nd/b=ours\nnew=n")
	save(world, own, "ours")
	eq(descriptions(world, own), "ours, theirs, first")
	-- A file that no version has is where one of theirs comes to be.
	world.value(other.repository.take_in_what_others_saved)
	change(other, { w = "theirs" })
	save(world, other, "with w")
	change(own, { w = "mine" })
	merged = world.value(take_in)
	eq(merged.is, "conflicted")
	eq(files(own), "a=theirs\nd/b=ours\nnew=n\nw=mine")
	eq(read(world, merged.conflicts[1].ours) .. read(world, merged.conflicts[1].theirs), "minetheirs")
	world.value(function(told) return merged.conflicts[1].settle("both", told) end)
	world.value(function(told) return merged.finish("w settled", told) end)
	eq(files(own), "a=theirs\nd/b=ours\nnew=n\nw=both")
	eq(#unsaved(world, own), 0)
	change(own, { w = false })
	save(world, own, "without w")
	-- Both change the same.
	change(own, { a = "ours\n" })
	save(world, own, "ours again")
	change(other, { a = "not saved\n" })
	merged = world.value(other.repository.take_in_what_others_saved)
	eq(merged.is, "conflicted")
	eq(merged.give_up, nil)
	local a = conflict(merged, "a")
	eq(world.value(a.before.read) .. world.value(a.ours.read) .. world.value(a.theirs.read), "theirs\nnot saved\nours\n")
	fails(world, eq, function(told) return other.repository.save_version("half", told) end)
	world.value(function(told) return a.settle("both\n", told) end)
	eq(world.value(function(told) return merged.finish("settled", told) end).description, "settled")
	eq(files(other), "a=both\nd/b=ours\nnew=n")
	eq(world.value(take_in).is, "merged")
	eq(world.value(function(told) return first.bring_back("back", told) end).description, "back")
	eq(files(own), "a=1\nd/b=1")
	local ok, found = support.run(10, "grep", "-rl", "made up", own.path, world.home)
	eq(ok and found or "", "")
end

function CHECKS.others_things_are_refused(world, own, eq)
	local other = own.other()
	local ok, trouble = xpcall(function()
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
	end, support.traceback)
	if other.close then other.close() end
	if not ok then error(trouble, 0) end
end

-- git's own server for HTTP, which only lets "ann" in, and what it was sent as a login. -> the address of an empty repository there
local function git_over_http(world)
	local git, there = require("commands.made.git"), world.directory()
	local program = assert(world.commands.open(world.need("git", "GIT")))
	run(world, program, git.init.call({ git.init.quiet(), git.init.bare(), git.init.text("r.git") }), world.commands.place(there.path, "write"))
	local logins, close = {}, nil
	local listen = require("linux.listeners")(support.libc, support.memory, world.sockets, function() end)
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
				logins[#logins + 1] = login and require("web.hash").from_base64(login) or "none"
				if logins[#logins] ~= "ann:made up" then sent = 'HTTP/1.1 401 Unauthorized\r\nWWW-Authenticate: Basic realm="r"\r\nContent-Length: 0\r\nConnection: close\r\n\r\n' else
					local environment, output = { "GIT_PROJECT_ROOT=" .. there.path, "GIT_HTTP_EXPORT_ALL=1", "REMOTE_USER=ann", "PATH_INFO=" .. path, "QUERY_STRING=" .. query, "REQUEST_METHOD=" .. method, "CONTENT_LENGTH=" .. #received - stop + 1 }, ""
					for name, variable in pairs({ ["Content%-Type"] = "CONTENT_TYPE", ["Content%-Encoding"] = "HTTP_CONTENT_ENCODING", ["Git%-Protocol"] = "HTTP_GIT_PROTOCOL" }) do
						local value = head:match("\r\n" .. name .. ": ([^\r]*)")
						if value then environment[#environment + 1] = variable .. "=" .. value end
					end
					local own = assert(program:run(require("commands.words").call("git", { "http-backend" }, {}), { directory = world.commands.place(there.path, "write"), environment = environment, input = true }, { output = function(bytes) output = output .. bytes end, ended = function()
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
	if not own.takes_logins then return end
	local address, logins, close = git_over_http(world)
	change(own, { a = "1" })
	save(world, own, "first")
	home(world, own)
	local source = world.value(function(told) return own.repository.sources.add({ name = "origin", address = address }, told) end)
	local got = world.value(source.send_versions)
	eq(got.is, "needs login")
	assert(got.for_what:find("127.0.0.1", 1, true), got.for_what)
	-- What is wrong is asked for again.
	local again = world.value(function(told) return got.go_on({ user_name = "ann", password = "wrong" }, told) end)
	eq(again.is, "needs login")
	eq(world.value(function(told) return again.go_on({ user_name = "ann", password = "made up" }, told) end).is, "done")
	eq(world.value(source.get_versions).is, "needs login")
	eq(world.value(function(told) return got.go_on({ user_name = "ann", password = "made up" }, told) end).is, "done")
	eq(branch(world, own, "origin/" .. home(world, own).name).name:match("^origin/") , "origin/")
	eq(logins[1], "none")
	-- Nothing of it stays, neither in the repository nor in what is noted of the watched one.
	local ok, found = support.run(10, "grep", "-rlE", "made up|YW5uOm1hZGUgdXA=", own.path, world.home)
	eq(ok and found or "", "")
	eq(world.texts_in_log():find("made up", 1, true), nil)
	close()
end

function CHECKS.a_source_over_ssh(world, own, eq)
	local ssh = own.ssh
	if not ssh then return end
	world.need("ssh", "SSH_PROGRAM")
	local over = git_over_ssh(world, ssh)
	change(own, { a = "1" })
	save(world, own, "first")
	local main = home(world, own)
	assert(support.run(5, "sh", "-c", [[cd "$1" && printf '[core]\n\tsshCommand = touch "%s/ran"; false\n' "$1" >> .git/config]], "sh", own.path))
	local function made(settings)
		over.use(settings)
		return own.again()
	end
	local function only(repository) return world.value(repository.sources.list)[1] end
	world.value(function(told) return made("right").sources.add({ name = "origin", address = over.address }, told) end)
	for settings, why in pairs({ unknown = "Host key verification failed", refused = "not authorized" }) do
		local result = world.ask(only(made(settings)).send_versions)
		eq(result.is, "failed")
		assert(result.why:find(why, 1, true), result.why)
	end
	eq(world.value(only(made("right")).send_versions).is, "done")
	change(own, { a = "2" })
	save(world, own, "second")
	eq(world.value(only(made("right")).send_versions).is, "done")
	-- Another one gets them, with the same ssh.
	local other = own.other()
	other.ssh.settings_path = ssh.settings_path
	local theirs = world.value(function(told) return other.again().sources.add({ name = "origin", address = over.address }, told) end)
	eq(world.value(theirs.get_versions).is, "done")
	world.value(function(told) return branch(world, other, "origin/" .. main.name).merge("x", told) end)
	eq(files(other), "a=2")
	over.server.stop()
	-- jj asks nobody when it has nothing new to send.
	change(own, { a = "3" })
	save(world, own, "third")
	eq(world.ask(only(made("right")).get_versions).is, "not now")
	eq(world.ask(only(made("right")).send_versions).is, "not now")
	-- One that may not use SSH doesn't, whatever the repository itself says.
	own.forbid_ssh()
	local result = world.ask(only(own.again()).get_versions)
	eq(result.is, "failed")
	assert(result.why:find("may not use SSH", 1, true), result.why)
	eq(support.run(5, "test", "-e", own.path .. "/ran"), false)
end

local function closing(checks)
	local all = {}
	for name, check in pairs(checks) do
		all[name] = function(world, own, eq)
			local ok, trouble = xpcall(function() check(world, own, eq) end, support.traceback)
			if own.close then own.close() end
			if not ok then error(trouble, 0) end
		end
	end
	return all
end
return neighbors.each(support, IMPLS, closing(CHECKS))
