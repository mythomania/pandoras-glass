-- What reads the kernel's descriptions, and what the kernel tells by them. Only asks, and changes only files that it made itself.
local support = ...
local eq, c = support.eq, support.libc
local read_yaml = require("kernel.yaml")
local codec = require("kernel.netlink")

local function data(name) return assert(support.read(support.root .. "/data/kernel/" .. name), name) end
local SPECS = { "nlctrl", "rt-link", "rt-addr", "rt-route", "rt-neigh", "nl80211", "ethtool", "netdev", "tcp_metrics", "devlink" }

local function wait_for(sockets, is_done)
	local give_up = support.now_ms() + 20000
	while not is_done() do
		assert(support.now_ms() < give_up, "nothing happens")
		sockets.wait_for_events(20)
	end
end

local tests = {}

function tests.every_description_is_read()
	for _, name in ipairs(SPECS) do
		local family, why = codec.netlink(data("netlink/" .. name .. ".yaml"))
		assert(family, why)
		assert(next(family.operations), name .. " has nothing to ask")
	end
end

function tests.broken_yaml_and_nonsense_raise_nothing_worse_than_a_reason()
	for _, text in ipairs({ "", "a", ":", "a: [", "- a: b\n  - c", "name: x\noperations: 5", "\0\255", "a: &b c" }) do
		pcall(read_yaml, text)
		local ok, family, why = pcall(codec.netlink, text)
		assert(ok, tostring(family))
		assert(family or why, "neither a family nor a reason")
	end
end

function tests.nonsense_from_the_kernel_is_not_believed()
	local family = assert(codec.netlink(data("netlink/rt-link.yaml")))
	local state = 1
	local function random_byte()
		state = state * 16807 % 2147483647
		return state % 256
	end
	for length = 0, 400 do
		local bytes = {}
		for index = 1, length do bytes[index] = string.char(random_byte()) end
		-- RTM_NEWLINK
		family:decode_message(16, table.concat(bytes), length % 2 == 0)
		codec.split(table.concat(bytes))
	end
end

function tests.the_kernel_answers_and_refuses()
	local sockets = support.connections(function() end)
	local netlink = require("linux.netlink").create_netlink_client({ c = c, memory = support.memory, socket_event_loop = sockets, read_family_description = function(name) return support.read(support.root .. "/data/kernel/netlink/" .. name .. ".yaml") end })
	local connection = assert(netlink.connect("rt-link"))
	local function call(...)
		local arguments, answers, trouble = { ... }, nil, nil
		arguments[4] = function(a, b) answers, trouble = a, b end
		connection:send_netlink_request(unpack(arguments, 1, 4))
		wait_for(sockets, function() return answers or trouble end)
		return answers, trouble
	end
	local names = {}
	for _, one in ipairs((assert(call("getlink", "all", {})))) do names[one.fields.ifname] = one.fields.mtu end
	eq(type(names.lo), "number")
	eq(#assert(call("getlink", "one", { ifname = "lo" })), 1)
	eq(select(2, call("getlink", "one", { ifname = "not_there" })).error_category, "kernel_error")
	eq(select(2, call("no_such_thing", "one", {})).error_category, "invalid_request")
	connection:close()
end

function tests.facts_of_files()
	local facts = require("kernel.sysfs_documentation")(data("facts.tsv"))
	local temperature = assert(facts.of("/sys/class/hwmon/hwmon12/temp3_input"))
	eq(temperature.factor, 0.001)
	eq(temperature.unit, "degree Celsius")
	eq(temperature.can_write, false)
	eq(facts.of("/sys/class/hwmon/hwmon12/temp3_inputs"), nil)
	eq(facts.stat[4], "ppid")
	eq(#facts.stat, 52)
end

function tests.a_process_is_what_it_is()
	local machine = require("linux.proc_and_sys").create_kernel_info({ c = c, memory = support.memory, documentation_facts = data("facts.tsv") })
	local own = assert(machine.read_process(c.getpid()))
	eq(own.fields.pid, c.getpid())
	eq(own.fields.num_threads, 1)
	eq(#own.arguments > 0, true)
	eq(machine.read_process(2 ^ 30), nil)
	eq(assert(machine.read_file_system_space("/")).total_bytes > 0, true)
	eq(machine.read_file_system_space("/not/there"), nil)
	eq(machine.read_file_system_space("/\0x"), nil)
	local has_root = false
	for _, mount in ipairs(machine.list_mounts()) do has_root = has_root or mount.mount_point == "/" end
	eq(has_root, true)
end

function tests.files_that_change_are_heard_of()
	local sockets = support.connections(function() end)
	local watching = require("linux.watcher").create_watcher({ c = c, memory = support.memory, socket_event_loop = sockets })
	local directory = support.directory()
	local heard, second = {}, 0
	local stop = assert(watching.watch_file(directory.path, function(what, name) heard[#heard + 1] = what .. " " .. name end))
	local stop_second = assert(watching.watch_file(directory.path, function() second = second + 1 end))
	directory.write("one", "text")
	wait_for(sockets, function() return heard[#heard] == "finished one" end)
	eq(table.concat(heard, ", "), "made one, changed one, finished one")
	eq(second, 3)
	-- One stops, and the other still hears.
	stop_second()
	directory.write("two", "")
	wait_for(sockets, function() return heard[#heard] == "finished two" end)
	eq(second, 3)
	local count = #heard
	stop()
	directory.write("three", "")
	for _ = 1, 3 do sockets.wait_for_events(10) end
	eq(#heard, count)
	eq(watching.watch_file(directory.path .. "/none", function() end), nil)
	watching.close()
	directory.remove()
end

return tests
