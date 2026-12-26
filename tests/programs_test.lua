-- Where programs come from: the same tests for each impl of lua/programs/program_source.lua, with the real programs. Nix has a store, a profile and a flake of the test's own; apk a root and a repository.
-- Nothing is fetched.
local neighbors = require("neighbors")
local results = require("results")
local surroundings = require("surroundings")
local support = ...

-- make(world) -> { source, release(): makes "one" 2.0 there, has(name): the version of the program that is really installed }
--   Before: "one" 1.0 and "two" 3.1, which needs "lib" 2
local IMPLS, CHECKS = {}, {}
function IMPLS.nix(world)
	local own = world.directory()
	local nix, nix_env, busybox = world.need("nix", "NIX"), world.need("nix-env", "NIX_ENV"), world.need("busybox", "STATIC_BUSYBOX")
	assert(support.run(60, "mkdir", "-p", own.path .. "/flake", own.path .. "/profiles"))
	assert(support.run(60, "cp", busybox, own.path .. "/flake/busybox"))
	local function flake(version)
		own.write("flake/flake.nix", ([[{ outputs = { self }: let
  make = name: version: about: more: derivation { name = "${name}-${version}"; system = "x86_64-linux"; builder = "/bin/sh"; inherit more; args = [ "-c" "${./busybox} mkdir -p $out/bin; echo ${version} > $out/bin/${name}" ]; }
    // { inherit version; pname = name; meta.description = about; };
  lib = make "lib" "2" "A library" [ ];
in { packages.x86_64-linux = { inherit lib; one = make "one" "%s" "The first (of them)" [ ]; two = make "two" "3.1" "The second" [ lib ]; }; }; }]]):format(version))
	end
	flake("1.0")
	-- Files in a store can't be written, and neither can its directories.
	world.also_close(function() support.run(60, "chmod", "-R", "u+w", own.path) end)
	local path = own.path
	local environment = { "HOME=" .. path .. "/home", "NIX_REMOTE=local", "NIX_STORE_DIR=" .. path .. "/store", "NIX_STATE_DIR=" .. path .. "/var", "NIX_LOG_DIR=" .. path .. "/log", "NIX_CONF_DIR=" .. path,
		"NIX_CONFIG=extra-experimental-features = nix-command flakes\nsubstituters =\nsandbox = false\nbuild-users-group =\nwarn-dirty = false" }
	return { source = require("programs.nix_profile")({ tools = world.tools, nix = assert(world.commands.open(nix)), nix_env = assert(world.commands.open(nix_env)), place = world.commands.place(path, "write"), environment = environment,
		profile = path .. "/profiles/own", flakes = { "path:" .. path .. "/flake" } }), release = function() flake("2.0") end, has = function(name)
			local file = "profiles/own/bin/" .. name
			local text = support.files.read_file(own.path .. "/" .. file)
			return text and text:gsub("\n", "")
		end, keeps = true, builds = true }
end

function IMPLS.apk(world)
	local own = world.directory()
	local apk = world.need("apk", "APK")
	assert(support.run(60, "mkdir", "-p", own.path .. "/root", own.path .. "/repository"))
	local function package(name, version, about, needs)
		local content = own.path .. "/" .. name .. "-" .. version
		assert(support.run(60, "mkdir", "-p", content .. "/share"))
		own.write(name .. "-" .. version .. "/share/" .. name, version .. "\n")
		local list = { apk, "mkpkg", "--files", content, "--info", "name:" .. name, "--info", "version:" .. version .. "-r0", "--info", "arch:x86_64", "--info", "description:" .. about, "--output", own.path .. "/repository/" .. name .. "-" .. version .. "-r0.apk" }
		if needs then list[#list + 1], list[#list + 2] = "--info", "depends:" .. needs end
		assert(support.run(60, unpack(list)))
	end
	local packages = { "lib-2", "one-1.0", "two-3.1" }
	local function index()
		local list = { apk, "mkndx", "--allow-untrusted", "--output", own.path .. "/repository/Packages.adb" }
		for _, name in ipairs(packages) do list[#list + 1] = own.path .. "/repository/" .. name .. "-r0.apk" end
		assert(support.run(60, unpack(list)))
	end
	package("lib", "2", "A library")
	package("one", "1.0", "The first (of them)")
	package("two", "3.1", "The second", "lib")
	index()
	assert(support.run(60, apk, "--root", own.path .. "/root", "--arch", "x86_64", "--allow-untrusted", "add", "--initdb", "--usermode"))
	return { source = require("programs.apk")({ tools = world.tools, program = assert(world.commands.open(apk)), place = world.commands.place(own.path, "write"), environment = {}, root = own.path .. "/root", arch = "x86_64",
		repositories = { own.path .. "/repository/Packages.adb" }, allows_unsigned = true, settings = world.folder(own.path .. "/root/etc/apk") }), release = function()
			package("one", "2.0", "The first (of them)")
			packages[2] = "one-2.0"
			index()
		end, has = function(name)
			local file = "root/share/" .. name
			local text = support.files.read_file(own.path .. "/" .. file)
			return text and text:gsub("\n", "")
		end, tells_what_comes_along = true }
end
for _, name in ipairs({ "nix", "apk" }) do
	IMPLS[name .. "_watched"] = function(world)
		local own = IMPLS[name](world)
		own.source = require("programs.program_source_watched").ProgramSource(own.source, world.watcher)
		return own
	end
end

local function search(world, own, text)
	local all, names = {}, {}
	for i, one in ipairs(world.value(function(told) return results.list_all(function(tell) return own.source.search(text, tell) end, told) end)) do all[one.name], names[i] = one, one.name end
	return all, table.concat(names, " ")
end
local function installed(world, own)
	local all, names = {}, {}
	for i, one in ipairs(world.value(own.source.list_installed)) do all[one.name], names[i] = one, one.name end
	return all, table.concat(names, " ")
end
local function written(plan)
	local all = {}
	for i, one in ipairs(plan.changes) do all[i] = one.is .. " " .. one.what .. " " .. (one.from or "-") .. " " .. (one.to or "-"):gsub("%-r0", "") end
	return (table.concat(all, ", "):gsub("%-r0", ""))
end
local function install(world, own, name) return world.value(world.value(search(world, own, "")[name].plan_installation).carry_out) end

function CHECKS.installing_and_removing(world, own, eq)
	local _, names = installed(world, own)
	eq(names, "")
	local all
	all, names = search(world, own, "")
	eq(names, "lib one two")
	eq(all.one.about, "The first (of them)")
	eq((all.one.version:gsub("%-r0", "")), "1.0")
	eq(all.one.is_installed, false)
	-- Both words have to be there, and "(" is nothing special.
	_, names = search(world, own, "first (of")
	eq(names, "one")
	_, names = search(world, own, "first second")
	eq(names, "")
	local plan = world.value(all.one.plan_installation)
	eq(written(plan), "adds one - 1.0")
	eq(#plan.losses, 0)
	-- Nix can't say how much has to be fetched for what is built here.
	eq(plan.download_bytes and plan.download_bytes > 0, not own.builds and true or nil)
	eq(own.has("one"), nil)
	world.value(plan.carry_out)
	eq(own.has("one"), "1.0")
	eq(world.ask(plan.carry_out).is, "failed")
	eq(search(world, own, "").one.is_installed, true)
	-- What is there already.
	eq(written(world.value(search(world, own, "").one.plan_installation)), "")
	plan = world.value(all.two.plan_installation)
	eq(written(plan), own.tells_what_comes_along and "adds lib - 2, adds two - 3.1" or "adds two - 3.1")
	world.value(plan.carry_out)
	all, names = installed(world, own)
	eq(names, "one two")
	eq((all.two.version:gsub("%-r0", "")), "3.1")
	plan = world.value(all.one.plan_removal)
	eq(written(plan), "removes one 1.0 -")
	world.value(plan.carry_out)
	eq(own.has("one"), nil)
	eq(own.has("two"), "3.1")
	eq(written(world.value(all.one.plan_removal)), "")
end

function CHECKS.updates(world, own, eq)
	install(world, own, "one")
	install(world, own, "two")
	eq(written(world.value(own.source.plan_updates)), "")
	local early = world.value(installed(world, own).one.plan_removal)
	own.release()
	local plan, same = world.value(own.source.plan_updates), world.value(installed(world, own).one.plan_update)
	eq(written(plan), "changes one 1.0 2.0")
	eq(written(same), "changes one 1.0 2.0")
	eq(written(world.value(installed(world, own).two.plan_update)), "")
	world.value(plan.carry_out)
	eq(own.has("one"), "2.0")
	eq(own.has("two"), "3.1")
	-- Made when it was still as before.
	eq(world.ask(same.carry_out).is, "failed")
	eq(world.ask(early.carry_out).is, "failed")
	eq(own.has("one"), "2.0")
end

function CHECKS.what_changed_in_between(world, own, eq)
	local plan = world.value(search(world, own, "").one.plan_installation)
	own.release()
	eq(world.ask(plan.carry_out).is, "failed")
	eq(own.has("one"), nil)
end

function CHECKS.going_back(world, own, eq)
	eq(own.source.list_earlier ~= nil, own.keeps or false)
	if not own.keeps then return end
	eq(#world.value(own.source.list_earlier), 0)
	install(world, own, "one")
	install(world, own, "two")
	own.release()
	world.value(world.value(own.source.plan_updates).carry_out)
	local earlier = world.value(own.source.list_earlier)
	eq(#earlier, 3)
	eq(earlier[1].name .. " " .. tostring(earlier[1].is_current) .. " " .. tostring(earlier[3].is_current), "3 true false")
	local _, now = support.run(60, "date", "+%s")
	assert(math.abs(earlier[1].made_at_unix_seconds - tonumber(now)) < 600, "its time")
	local plan = world.value(earlier[3].plan_return)
	eq(written(plan), "removes two 3.1 -, changes one 2.0 1.0")
	world.value(plan.carry_out)
	eq(own.has("one"), "1.0")
	eq(own.has("two"), nil)
	eq(world.value(own.source.list_earlier)[3].is_current, true)
end

local tests = neighbors.each(support, IMPLS, CHECKS)

tests.what_comes_along = neighbors.each(support, { it = IMPLS.apk }, { it = function(world, own, eq)
	install(world, own, "two")
	local all, names = installed(world, own)
	eq(names, "two")
	-- "2\n" and "3.1\n"
	eq(all.two.size_bytes, 6)
	-- Asked for as well, it stays without the other one.
	local plan = world.value(search(world, own, "").lib.plan_installation)
	eq(written(plan), "changes lib there for others asked for")
	world.value(plan.carry_out)
	all, names = installed(world, own)
	eq(names, "lib two")
	eq(written(world.value(all.lib.plan_removal)), "changes lib asked for there for others")
	plan = world.value(all.two.plan_removal)
	eq(written(plan), "removes two 3.1 -")
	world.value(plan.carry_out)
	eq(own.has("lib"), "2")
end }).it_it

return tests
