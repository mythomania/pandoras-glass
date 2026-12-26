-- States that are written down: the same tests for OpenTofu and Ansible (tests/declared_checks.lua), with the real programs, in a folder. NixOS is in tests/vm/declared_test.lua.
local neighbors = require("neighbors")
local support = ...
local IMPLS = {}

local function read(path) return support.files.read_file(path) or "" end
local make_memory_file = require("declared.memory_file")(support.libc, support.memory)
-- The plans that this process has in memory.
local function kept()
	local all = {}
	for _, entry in ipairs(support.files.list("/proc/self/fd")) do
		if support.files.read_link("/proc/self/fd/" .. entry.name) == "/memfd:plan (deleted)" then all[#all + 1] = "/proc/self/fd/" .. entry.name end
	end
	return all
end
-- All that is below a directory.
local function below(path)
	local _, printed = support.run(60, "sh", "-c", 'cd "$1" && find . -mindepth 1 | LC_ALL=C sort', "sh", path)
	return (printed:gsub("\n", " "))
end

function IMPLS.opentofu(world)
	local own = world.directory()
	local function write(size)
		own.write("main.tf", ([[
variable "word" {
  default   = "hidden %d"
  sensitive = true
}
resource "terraform_data" "one" { input = %d }
resource "terraform_data" "two" {
  input            = "x"
  triggers_replace = %d
}
resource "terraform_data" "word" { input = var.word }
output "size" { value = %d }
]]):format(size, size, size, size) .. (size == 1 and 'resource "terraform_data" "old" { input = "goes" }\n' or ""))
	end
	write(1)
	return { declared = require("declared.opentofu")({ tools = world.tools, program = assert(world.commands.open(world.need("tofu", "TOFU"))), place = world.commands.place(own.path, "write"), environment = { "TMPDIR=" .. world.home }, make_memory_file = function(name)
			local file, why = make_memory_file(name)
			-- What a test left there would be counted by the next one.
			if file then world.also_close(file.close) end
			return file, why
		end }),
		change = function() write(2) end, first = "size 1", second = "size 2", directory = own, look = function()
			local value = read(own.path .. "/terraform.tfstate"):match('"size": {%s*"value": (%d+)')
			return "size " .. (value or "none")
		end }
end

function IMPLS.ansible(world)
	local own = world.directory()
	local function write(text, is_there)
		own.write("site.yml", ([[
- hosts: all
  gather_facts: false
  tasks:
    - name: A file
      ansible.builtin.copy: { content: "%s\n", dest: "%s/made" }
    - name: Another
      ansible.builtin.file: { path: "%s/other", state: %s, mode: "0600" }
]]):format(text, own.path, own.path, is_there and "touch" or "absent"))
	end
	-- Ansible doesn't go by HOME for all that it writes. An empty folder stands in for the home of whoever runs this, so that nothing gets there even if the impl is wrong.
	local _, account = support.run(60, "sh", "-c", "eval echo ~$(id -un)")
	assert(account:find("^/%w"), account)
	assert(support.run(60, "mkdir", own.path .. "/account", own.path .. "/ansible", own.path .. "/bin"))
	own.write("bin/ansible-playbook", ('#!/bin/sh\nexec "%s" --ro-bind / / --dev /dev --proc /proc --bind "%s" "%s" --bind "%s" "%s" --bind "%s/account" "%s" "%s" "$@"\n'):format(world.need("bwrap", "BWRAP"), own.path, own.path, world.home, world.home, own.path, account, world.need("ansible-playbook", "ANSIBLE_PLAYBOOK")))
	assert(support.run(60, "chmod", "+x", own.path .. "/bin/ansible-playbook"))
	local environment = { "PATH=" .. world.need("mkdir", "MKDIR"):match("^(.*)/") }
	-- "touch" would change its times each time.
	own.write("other", "")
	write("first", false)
	local options = { tools = world.tools, program = assert(world.commands.open(own.path .. "/bin/ansible-playbook")), place = world.commands.place(own.path, "write"), environment = environment, folder = own.path .. "/ansible",
		playbook = "site.yml", inventory = "localhost,", connection = "local" }
	return { declared = require("declared.ansible")(options), with = function(others)
		local all = {}
		for name, value in pairs(options) do all[name] = value end
		all.inventory, all.connection = others.inventory, others.connection
		return all
	end, change = function() write("second", false) end, first = "first\n", second = "second\n", directory = own, look = function() return read(own.path .. "/made") end }
end
for _, name in ipairs({ "opentofu", "ansible" }) do
	IMPLS[name .. "_watched"] = function(world)
		local own = IMPLS[name](world)
		own.declared = require("declared.declared_watched").Declared(own.declared, world.watcher)
		return own
	end
end

local tests = neighbors.each(support, IMPLS, require("declared_checks"))
local function alone(make, check) return neighbors.each(support, { it = make }, { it = check }).it_it end
local function by_name(plan)
	local all = {}
	for _, one in ipairs(plan.changes) do all[one.what] = one end
	return all
end

tests.what_opentofu_would_do = alone(IMPLS.opentofu, function(world, own, eq)
	local plan = world.value(own.declared.plan)
	local all = by_name(plan)
	eq(all["terraform_data.one"].is, "adds")
	eq(all["terraform_data.one"].from, nil)
	eq(all["terraform_data.one"].to, "id = (known afterwards)\ninput = 1\noutput = (known afterwards)")
	eq(all["terraform_data.word"].to:match("input = [^\n]*"), "input = (sensitive)")
	eq(all["output.size"].is .. " " .. all["output.size"].to, "adds 1")
	eq(#plan.losses, 0)
	world.value(plan.carry_out)
	own.change()
	plan = world.value(own.declared.plan)
	all = by_name(plan)
	local one = all["terraform_data.one"]
	eq(one.is, "changes")
	eq(one.from:match("input = [^\n]*") .. " " .. one.to:match("input = [^\n]*"), "input = 1 input = 2")
	eq(all["terraform_data.two"].is, "replaces")
	eq(all["terraform_data.old"].is, "removes")
	eq(all["terraform_data.old"].to, nil)
	eq(all["output.size"].from .. " " .. all["output.size"].to, "1 2")
	eq(#plan.losses, 2)
	for _, change in ipairs(plan.changes) do assert(not ((change.from or "") .. (change.to or "")):find("hidden", 1, true), "it told what is sensitive") end
	-- A newer plan takes its place.
	own.directory.write("main.tf", 'output "size" { value = 7 }\n')
	world.value(own.declared.plan)
	eq(world.ask(plan.carry_out).is, "failed")
	eq(own.look(), "size 1")
	own.directory.write("main.tf", "resource {")
	eq(world.ask(own.declared.plan).is, "failed")
end)

tests.what_ansible_would_do = alone(IMPLS.ansible, function(world, own, eq)
	local path = own.directory.path
	own.directory.write("site.yml", ([[
- hosts: all
  gather_facts: false
  tasks:
    - name: Several
      ansible.builtin.copy: { content: "{{ item }}", dest: "%s/{{ item }}" }
      loop: [ a, b ]
    - name: A command
      ansible.builtin.command: "/bin/sh -c 'echo ran > %s/ran'"
    - name: Not now
      ansible.builtin.command: "false"
      when: false
    - name: It goes
      ansible.builtin.file: { path: "%s/other", state: absent }
    - name: It breaks
      ansible.builtin.command: "/bin/sh -c 'echo why it broke >&2; exit 3'"
    - name: Never
      ansible.builtin.copy: { content: "", dest: "%s/never" }
]]):format(path, path, path, path))
	own.directory.write("a", "before")
	local plan = world.value(own.declared.plan)
	local all = by_name(plan)
	local changed, new = all["localhost: Several: " .. path .. "/a"], all["localhost: Several: " .. path .. "/b"]
	eq(changed.is .. " " .. changed.from .. " " .. changed.to, "changes before a")
	eq(new.is .. " " .. new.to, "adds b")
	eq(all["localhost: It goes: " .. path .. "/other"].is, "removes")
	eq(#plan.losses, 1)
	eq(#plan.unknowns, 2)
	assert(plan.unknowns[1]:find("A command", 1, true))
	local result = world.ask(plan.carry_out)
	eq(result.is, "failed")
	assert(result.why:find("It breaks", 1, true) and result.why:find("4 changes were made before that", 1, true), result.why)
	eq(read(path .. "/ran"), "ran\n")
	eq(support.files.stat(path .. "/other"), nil)
	own.directory.write("site.yml", "- hosts: [")
	eq(world.ask(own.declared.plan).is, "failed")
end)

tests.where_opentofu_keeps_a_plan = alone(IMPLS.opentofu, function(world, own, eq)
	local path = own.directory.path
	eq(#kept(), 0)
	local plan = world.value(own.declared.plan)
	-- It has no name in any folder, and whoever can't look into this directory can't open it.
	eq(#kept(), 1)
	eq(support.files.status("/proc/self/fd").rights, 320) -- 0500
	assert(read(kept()[1]):sub(1, 2) == "PK", "it's not a plan")
	eq(below(path), "./main.tf")
	-- Given up
	world.value(plan.give_up)
	eq(#kept(), 0)
	eq(world.ask(plan.carry_out).is, "failed")
	world.value(plan.give_up)
	-- The next one takes its place.
	world.value(own.declared.plan)
	plan = world.value(own.declared.plan)
	eq(#kept(), 1)
	-- Carried out
	world.value(plan.carry_out)
	eq(#kept(), 0)
	eq(below(path), "./main.tf ./terraform.tfstate")
	-- Planning fails
	own.directory.write("main.tf", "resource {")
	eq(world.ask(own.declared.plan).is, "failed")
	eq(#kept(), 0)
	-- Carrying out fails
	own.directory.write("main.tf", 'resource "terraform_data" "breaks" {\n  provisioner "local-exec" {\n    interpreter = ["/bin/sh", "-c"]\n    command     = "exit 3"\n  }\n}\n')
	eq(world.ask(world.value(own.declared.plan).carry_out).is, "failed")
	eq(#kept(), 0)
	-- Nothing of it was put anywhere else. This one is empty, for settings of OpenTofu's own.
	eq(below(world.home), "./.terraform.d")
	eq(below(path), "./main.tf ./terraform.tfstate ./terraform.tfstate.backup")
end)

tests.stopping_opentofu = alone(IMPLS.opentofu, function(world, own, eq)
	local path = own.directory.path
	local function stopped(start, is_far_enough)
		local got
		local running = start(function(result) got = result end)
		world.run(is_far_enough)
		running.stop()
		world.run(function() return got end)
		eq(#kept(), 0)
		return got
	end
	eq(stopped(own.declared.plan, function() return #kept() == 1 end).is, "stopped")
	eq(below(path), "./main.tf")
	-- Before its turn
	local plan = world.value(own.declared.plan)
	stopped(plan.carry_out, function() return true end)
	-- While it works
	own.directory.write("main.tf", ('resource "terraform_data" "slow" {\n  provisioner "local-exec" {\n    interpreter = ["/bin/sh", "-c"]\n    command     = "echo > %s/begun; while :; do :; done"\n  }\n}\n'):format(path))
	plan = world.value(own.declared.plan)
	-- It ends in order, and says how far it got.
	local result = stopped(plan.carry_out, function() return support.files.stat(path .. "/begun") end)
	assert(result.is == "failed" or result.is == "unclear", result.is)
end)

-- Without a place in memory nothing is planned, and nothing is written.
tests.no_place_for_a_plan = alone(function(world)
	local own = world.directory()
	own.write("main.tf", 'output "size" { value = 1 }\n')
	return { directory = own, declared = require("declared.opentofu")({ tools = world.tools, program = assert(world.commands.open(world.need("tofu", "TOFU"))), place = world.commands.place(own.path, "write"), environment = {}, make_memory_file = function() return nil, "none is left" end }) }
end, function(world, own, eq)
	local result = world.ask(own.declared.plan)
	eq(result.is, "failed")
	assert(result.why:find("none is left", 1, true), result.why)
	eq(below(own.directory.path), "./main.tf")
end)

-- With what puts files into each of Ansible's folders: modules, tasks that go on by themselves, and those for this computer in a play about another one.
local function writes_only_there(connection, inventory)
	return alone(function(world)
		local own = IMPLS.ansible(world)
		own.directory.write("inventory", inventory)
		own.directory.write("site.yml", ([[
- hosts: all
  gather_facts: false
  tasks:
    - ansible.builtin.copy: { content: "x", dest: "%s/made" }
      delegate_to: localhost
- hosts: here
  gather_facts: false
  tasks:
    - ansible.builtin.copy: { content: "x", dest: "%s/also" }
    - ansible.builtin.command: "/bin/sh -c 'echo ran > %s/ran'"
      async: 20
      poll: 1
]]):format(own.directory.path, own.directory.path, own.directory.path))
		own.declared = require("declared.ansible")(own.with({ inventory = own.directory.path .. "/inventory", connection = connection }))
		return own
	end, function(world, own, eq)
		local path = own.directory.path
		world.value(world.value(own.declared.plan).carry_out)
		eq(read(path .. "/ran"), "ran\n")
		eq(below(path .. "/account"), "")
		eq(below(world.home), "")
		assert(below(path .. "/ansible"):find("./async", 1, true), "where it keeps what goes on by itself")
	end)
end
tests.ansible_writes_only_into_its_folder = writes_only_there("local", "here\n")
tests.ansible_goes_by_the_inventory = writes_only_there(nil, "here ansible_connection=local\n")

return tests
