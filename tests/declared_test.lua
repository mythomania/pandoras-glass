-- States that are written down: the same tests for OpenTofu and Ansible (tests/declared_checks.lua), with the real programs, in a folder. NixOS is in tests/vm/declared_test.lua.
local neighbors = require("neighbors")
local support = ...
local IMPLS = {}

local function read(path) return support.files.read_file(path) or "" end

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
	return { declared = require("declared.opentofu")({ tools = world.tools, program = assert(world.commands.open(world.need("tofu", "TOFU"))), place = world.commands.place(own.path, "write"), environment = {}, plan_name = "next.plan" }),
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
	-- What it runs on the computers it's for doesn't go by HOME, so its folders are named.
	local environment = { "ANSIBLE_HOME=" .. own.path .. "/ansible", "ANSIBLE_LOCAL_TEMP=" .. own.path .. "/ansible/local", "ANSIBLE_REMOTE_TMP=" .. own.path .. "/ansible/remote", "PATH=" .. world.need("mkdir", "MKDIR"):match("^(.*)/") }
	-- "touch" would change its times each time.
	own.write("other", "")
	write("first", false)
	return { declared = require("declared.ansible")({ tools = world.tools, program = assert(world.commands.open(world.need("ansible-playbook", "ANSIBLE_PLAYBOOK"))), place = world.commands.place(own.path, "write"), environment = environment,
		playbook = "site.yml", inventory = "localhost,", connection = "local" }), change = function() write("second", false) end, first = "first\n", second = "second\n", directory = own, look = function() return read(own.path .. "/made") end }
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

return tests
