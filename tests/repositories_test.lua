-- The repositories: the same tests for each impl of lua/repositories/repository.lua, with real programs. GIT, JJ and PIJUL say where these are,
-- and SSH_AGENT, SSH_ADD and SSH_KEYGEN what Pijul signs with.
local neighbors = require("neighbors")
local results = require("results")
local support = ...

-- make(world) -> { repository, path: where its files are, prepare(): what a program does by itself when it begins, is saved }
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

function IMPLS.with_git(world)
	local own, git = world.directory(), require("commands.made.git")
	local all = options(world, own.path, "git", "GIT")
	run(world, all.program, git.init.call({ git.init.quiet() }), all.place)
	return { repository = require("repositories.git")(all), path = own.path, ignore = ".gitignore" }
end
function IMPLS.with_git_watched(world)
	local own = IMPLS.with_git(world)
	own.repository = require("repositories.repository_watched").Repository(own.repository, world.watcher)
	return own
end
function IMPLS.with_jj(world)
	local own, jj = world.directory(), require("commands.made.jj")
	local all = options(world, own.path, "jj", "JJ")
	run(world, all.program, jj.git_init.call({}), all.place)
	return { repository = require("repositories.jj")(all), path = own.path, ignore = ".gitignore" }
end
function IMPLS.with_pijul(world)
	local own, keys, pijul, words = world.directory(), world.directory(), require("commands.made.pijul"), require("commands.words")
	local all = options(world, own.path, "pijul", "PIJUL")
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
	run(world, all.program, pijul.init.call({}), all.place, environment)
	return { repository = require("repositories.pijul")({ tools = world.tools, program = all.program, place = all.place, folder = all.folder, identity = "ann", environment = environment }), path = own.path, ignore = ".ignore",
		close = function()
			running:stop()
			world.run(function() return ended end)
		end }
end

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
	local ok, text = support.run(10, "sh", "-c", 'cd "$1" && find . -type f ! -path "./.git/*" ! -path "./.jj/*" ! -path "./.pijul/*" ! -name ".*ignore" | LC_ALL=C sort | while read -r f; do echo "$f=$(cat "$f")"; done', "sh", own.path)
	assert(ok, text)
	return (text:gsub("%./", ""))
end
local function save(world, own, description) return world.value(function(told) return own.repository.save_version(description, told) end) end
local function list(world, own) return world.value(function(told) return results.list_all(own.repository.list_versions, told) end) end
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
	change(own, { precious = false, ["d/p"] = false, a = "2", [own.ignore] = "precious\nd\n" })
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
	eq(#rest.items, 5)
	eq(rest.list_more, nil)
	eq(first.items[50].description .. rest.items[1].description .. rest.items[5].description, "v6v5v1")
	world.value(function(told) return rest.items[5].bring_back("back", told) end)
	eq(files(own), "a=1")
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
