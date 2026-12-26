-- NixOS, on a computer that is made up. The other system is one that was built with it (tests/vm/computer.nix), so nothing is evaluated or fetched.
local neighbors = require("neighbors")
local support = ...
local IMPLS, CHECKS = {}, require("declared_checks")
local PROFILE = "/nix/var/nix/profiles/system"

function IMPLS.nixos(world, booted)
	local first = support.files.realpath("/run/booted-system")
	local own = world.directory()
	-- Nix follows links only until it is in the store.
	assert(support.run(60, "ln", "-s", support.files.realpath(first .. "/specialisation/other"), own.path .. "/wanted"))
	-- As it is on every computer with NixOS that was installed.
	assert(support.run(60, "/run/current-system/sw/bin/nix-env", "--profile", PROFILE, "--set", first))
	world.also_close(function()
		support.run(60, "/run/current-system/sw/bin/nix-env", "--profile", PROFILE, "--set", first)
		support.run(200, first .. "/bin/switch-to-configuration", "switch")
	end)
	local bin = "/run/current-system/sw/bin/"
	return { declared = require("declared.nixos")({ tools = world.tools, nix = assert(world.commands.open(bin .. "nix")), nix_env = assert(world.commands.open(bin .. "nix-env")), open = world.commands.open, find_real_path = support.files.realpath, place = world.commands.place(world.home, "write"),
		environment = { "NIX_CONFIG=extra-experimental-features = nix-command flakes\nsubstituters =", "PATH=/run/current-system/sw/bin" }, installable = own.path .. "/wanted", profile = PROFILE, current = "/run/current-system", booted = booted or "/run/booted-system" }),
		change = function() assert(support.run(60, "ln", "-sfn", first, own.path .. "/wanted")) end, first = "other running", second = "first not running", look = function()
			return (support.files.read_file("/etc/which-system") or "first") .. (support.run(60, "systemctl", "is-active", "made-up-other") and " running" or " not running")
		end }
end
function IMPLS.nixos_watched(world)
	local own = IMPLS.nixos(world)
	own.declared = require("declared.declared_watched").Declared(own.declared, world.watcher)
	return own
end

local tests = neighbors.each(support, IMPLS, CHECKS)

tests.earlier_systems = neighbors.each(support, { it = IMPLS.nixos }, { it = function(world, own, eq)
	local plan = world.value(own.declared.plan)
	local all = {}
	for _, one in ipairs(plan.changes) do all[one.is .. " " .. one.what] = one end
	assert(all["runs stop made-up-changes.service"] and all["runs start made-up-changes.service"], "what starts again")
	assert(all["removes hello"].from:find("^%d"), "what goes")
	eq(all["removes hello"].to, nil)
	for _, one in ipairs(plan.changes) do eq(one.waits_for_restart, false) end
	world.value(plan.carry_out)
	local earlier = world.value(own.declared.list_earlier)
	assert(#earlier >= 2, "two systems")
	eq(earlier[1].is_current, true)
	plan = world.value(earlier[2].plan_return)
	local is_back = false
	for _, one in ipairs(plan.changes) do is_back = is_back or one.is == "adds" and one.what == "hello" and one.from == nil and one.to:find("^%d") ~= nil end
	eq(is_back, true, "what comes back")
	world.value(plan.carry_out)
	eq(own.look(), "first not running")
	eq(world.value(own.declared.list_earlier)[2].is_current, true)
end }).it_it

-- As if it had been started with another kernel: that one is taken from a folder with none.
tests.what_waits_for_a_restart = neighbors.each(support, { it = function(world) return IMPLS.nixos(world, world.home) end }, { it = function(world, own, eq)
	local waits = {}
	for _, one in ipairs(world.value(own.declared.plan).changes) do if one.waits_for_restart then waits[#waits + 1] = one.what end end
	eq(table.concat(waits, ", "), "the kernel, the kernel's modules, what starts first")
end }).it_it

-- Where OpenTofu's plans are kept: another user can't get at it, though everybody could read the file itself.
function tests.a_file_in_memory_is_private()
	local eq = support.eq
	local file = assert(require("declared.memory_file")(support.libc, support.memory)("private"))
	assert(support.run(60, "sh", "-c", 'echo secret > "$1"', "sh", file.path))
	local ok, printed = support.run(60, "cat", file.path)
	eq(printed, "secret")
	ok, printed = support.run(60, "runuser", "-u", "nobody", "--", "cat", file.path)
	eq(ok, false)
	assert(printed:find("Permission denied", 1, true), printed)
	file.close()
	eq((support.run(60, "cat", file.path)), false)
end

return tests
