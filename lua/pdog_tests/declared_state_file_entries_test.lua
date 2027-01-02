-- The entries of data files, and changes of single entries (declared_state.data_file_entries).
local data_file_entries = require("declared_state.data_file_entries")
local entry_states = require("declared_state.declared_entry_state")
local hyprland_configuration = require("data.hyprland_configuration")
local languages = require("data.languages")
local syntax_tree = require("data.syntax_tree")
local support = ...
local eq = support.eq
local T = {}

local hyprland_language = hyprland_configuration.create_hyprland_configuration_language({ create_syntax_node = syntax_tree.new, finish_syntax_tree = syntax_tree.finish, create_language_from_specification = syntax_tree.language })
local function format_of(file_name)
	if file_name == "hyprland.conf" then return assert(data_file_entries.find_data_file_format("hyprland", hyprland_language)) end
	local found = assert(languages.find_format_by_file_name(file_name))
	return assert(data_file_entries.find_data_file_format(found.id, found.language))
end
local function described(file_name, text)
	local entries, lines = data_file_entries.read_data_file_entries(format_of(file_name), text), {}
	for _, entry in ipairs(entries.readable_data_file_entries) do lines[#lines + 1] = entry_states.entry_key_from_path(entry.data_file_entry_path) .. "=" .. entry_states.canonical_text_from_declared_value(entry.data_file_entry_value) end
	for _, entry in ipairs(entries.unreadable_data_file_entries) do lines[#lines + 1] = "?" .. entry_states.entry_key_from_path(entry.unreadable_entry_path) end
	return table.concat(lines, " ")
end
local function edited(file_name, text, changes)
	local entry_changes = {}
	for i, change in ipairs(changes) do entry_changes[i] = { edited_entry_path = change[1], new_entry_value = change[2] } end
	return data_file_entries.edit_data_file_entries(format_of(file_name), text, entry_changes)
end
local function integer(text) return { discriminator = "integer", decimal_integer_text = text } end
local function list(...) return { discriminator = "declared list", declared_list_items = { ... } } end
local function record(fields) return { discriminator = "declared record", declared_record_fields = fields } end
local null = { discriminator = "null" }

function T.reading_tells_types_apart_and_reports_what_is_in_doubt()
	eq(described("a.toml", "a = 1\nb = 1.0\nc = 'x'\nd = 2020-01-02\ne = [1, 'y']\nn = nan\nbig = 123456789012345678901\n[t.\"u/v\"]\nw = true\n[empty]\n"),
		"/a=i1; /b=n1; /c=s1:x /d=d10:2020-01-02 /e=[i1;s1:y] /big=i123456789012345678901; /t/u~1v/w=true; ?/n")
	eq(described("a.toml", "a = 1\na = 2\n"), "?")
	eq(described("a.json", '{"a": null, "b": {"c": "\\u00e9"}}'), "/a=null; /b/c=s2:é")
	eq(described("a.json", ""), "")
	eq(described("a.ini", "top = 1\n[s]\nx = 1\nx = 2\ny = 3\n[s]\nz = 4\n"), "/top=s1:1 /s=[{1:x[s1:1s1:2]1:ys1:3}{1:zs1:4}]")
	eq(described("a.yaml", "a: &x {p: 1}\nb: *x\nc: !t 3\nd: 010\ne: hi\n"), "/e=s2:hi ?/a ?/b ?/c ?/d")
	eq(described("a.yaml", "a: 1\n---\nb: 2\n"), "?")
	eq(described("a.ini", "a = \255\n"), "?")
end

function T.edits_keep_everything_else()
	eq(edited("a.toml", "# top\nb = 'x' # why\n\na   =   1\n\n[t]\n# about c\nc = 1.50\n", { { { "a" }, integer("2") }, { { "t", "d" }, "new" } }), "# top\nb = 'x' # why\n\na   =   2\n\n[t]\n# about c\nc = 1.50\nd = \"new\"\n")
	eq(edited("a.ini", "; top\n[s]\nx=1\n; about y\ny=2\n", { { { "s", "y" }, "3" }, { { "n", "k" }, "v" } }), "; top\n[s]\nx=1\n; about y\ny=3\n\n[n]\nk=v\n")
	eq(edited("a.jsonc", '// top\n{\n  "a": 1, // one\n  "b": [1, 2],\n}\n', { { { "a" }, integer("2") }, { { "c" }, false } }), '// top\n{\n  "a": 2, // one\n  "b": [1, 2],\n  "c": false,\n}\n')
	eq(edited("a.yaml", "# top\na: 1 # one\nb:\n  c: x\n", { { { "b", "c" }, "y" }, { { "b", "d" }, 1.5 } }), "# top\na: 1 # one\nb:\n  c: y\n  d: 1.5\n")
end

function T.removing_what_was_added_gives_the_same_text()
	for file_name, text in pairs({ ["a.toml"] = "# top\na = 1\n\n[t]\nb = 2\n", ["a.json"] = '{\n  "a": 1,\n  "t": {"b": 2}\n}\n', ["a.yaml"] = "# top\na: 1\nt:\n  b: 2\n", ["a.ini"] = "; top\na = 1\n\n[t]\nb = 2\n" }) do
		local value = file_name == "a.ini" and "5" or integer("5")
		local added = assert(edited(file_name, text, { { { "t", "x" }, value }, { { "new", "y" }, value }, { { "new", "z" }, value } }))
		assert(added ~= text)
		eq(edited(file_name, added, { { { "t", "x" } }, { { "new", "y" } }, { { "new", "z" } } }), text)
	end
end

function T.a_file_that_was_empty()
	eq(described("a.json", assert(edited("a.json", "", { { { "a", "b" }, true } }))), "/a/b=true;")
	eq(described("a.toml", assert(edited("a.toml", "", { { { "a", "b" }, true }, { { "c" }, "x" } }))), "/c=s1:x /a/b=true;")
	eq(described("a.yaml", assert(edited("a.yaml", "", { { { "a", "b" }, true } }))), "/a/b=true;")
	eq(described("a.ini", assert(edited("a.ini", "", { { { "a", "b" }, "x" }, { { "c" }, "y" } }))), "/c=s1:y /a/b=s1:x")
end

function T.what_an_edit_refuses()
	local function refuses(file_name, text, changes) eq((edited(file_name, text, changes)), nil) end
	refuses("a.ini", "x = 1\n", { { { "x" }, integer("2") } })
	refuses("a.ini", "x = 1\n", { { { "x" }, "two\nlines" } })
	refuses("a.ini", "x = 1\n", { { { "a=b" }, "2" } })
	refuses("a.toml", "a = 1\n", { { { "b" }, null } })
	refuses("a.env", "a=1\n", { { { "a" }, null } })
	refuses("a.service", "[S]\na=1\n", { { { "S", "a" }, list() } })
	refuses("a.service", "[S]\na=1\n[S]\na=2\n", { { { "S", "a" }, "3" } })
	refuses("a.properties", "a=1\n", { { { "S", "a" }, "3" } })
	refuses("hyprland.conf", "# hyprlang if a\nx = 1\n# hyprlang endif\n", { { { "x" }, "2" } })
	refuses("a.toml", "a.b = 1\n", { { { "a" }, "x" } })
	refuses("a.toml", "a = 1\n", { { { "a", "b" }, "x" } })
	refuses("a.toml", "a = \n", { { { "b" }, "x" } })
	refuses("a.json", "{}", { { { "a" }, math.huge } })
	-- A value and a record trade places when both changes are made together.
	eq(described("a.toml", assert(edited("a.toml", "a.b = 1\nc = 1\n", { { { "a", "b" } }, { { "a" }, "x" } }))), "/c=i1; /a=s1:x")
end


function T.null()
	eq(described("a.yaml", "a:\nb: null\nc: [1, ~]\n"), "/a=null; /b=null; /c=[i1;null;]")
	eq(described("a.ini", "[mysqld]\nskip-networking\nport = 1\n"), "/mysqld/skip-networking=null; /mysqld/port=s1:1")
	eq(described("a.toml", "a = nan\n"), "?/a")
	eq(edited("a.json", '{"a": null, "b": 1}', { { { "a" }, "x" }, { { "b" }, null } }), '{"a": "x", "b": null}')
	eq(edited("a.yaml", "a: # why\nb: 1\n", { { { "b" }, null } }), "a: # why\nb: null\n")
	eq(described("a.yaml", assert(edited("a.yaml", "a:\nb: 1\n", { { { "a" }, integer("2") }, { { "c" }, list(null, "x") } }))), "/a=i2; /b=i1; /c=[null;s1:x]")
	eq(edited("a.ini", "[mysqld]\nport = 1\n", { { { "mysqld", "skip-networking" }, null } }), "[mysqld]\nport = 1\nskip-networking\n")
	eq(edited("a.ini", "[mysqld]\nport = 1\nx\n", { { { "mysqld", "port" }, null }, { { "mysqld", "x" }, "2" } }), "[mysqld]\nport\nx = 2\n")
end

local UNIT = "[Service]\n# clears those of the vendor\nExecStart=\nExecStart=/bin/a\n# second\nExecStart=/bin/b\nUser=me\nExecStart=/bin/c\n"
function T.names_that_occur_several_times()
	eq(described("a.service", UNIT), "/Service/ExecStart=[s0:s6:/bin/as6:/bin/bs6:/bin/c] /Service/User=s2:me")
	local path = { "Service", "ExecStart" }
	eq(edited("a.service", UNIT, { { path, list("", "/bin/a", "/bin/x", "/bin/c") } }), (UNIT:gsub("/bin/b", "/bin/x")))
	eq(edited("a.service", UNIT, { { path, list("", "/bin/a", "/bin/n", "/bin/b", "/bin/c", "/bin/d") } }), (UNIT:gsub("/bin/a\n", "/bin/a\nExecStart=/bin/n\n") .. "ExecStart=/bin/d\n"))
	eq(edited("a.service", UNIT, { { path, list("", "/bin/a", "/bin/c") } }), (UNIT:gsub("# second\nExecStart=/bin/b\n", "")))
	eq(edited("a.service", UNIT, { { path, "/bin/b" } }), "[Service]\n# second\nExecStart=/bin/b\nUser=me\n")
	eq(edited("a.service", UNIT, { { path, list("/bin/b") } }), "[Service]\n# second\nExecStart=/bin/b\nUser=me\n")
	eq(edited("a.service", "[Service]\nUser=me\n", { { path, list("/bin/a", "/bin/b") } }), "[Service]\nUser=me\nExecStart=/bin/a\nExecStart=/bin/b\n")
	eq(edited("a.service", "[Service]\nUser=me\nExecStart=/bin/a\n", { { path, list("/bin/b", "/bin/a") } }), "[Service]\nUser=me\nExecStart=/bin/b\nExecStart=/bin/a\n")
	eq(edited("a.service", UNIT, { { path }, { { "Service", "User" } } }), "")
end

local PEERS = "[Interface]\nPrivateKey = k\n\n# home\n[Peer]\nPublicKey = a\nAllowedIPs = 1\nAllowedIPs = 2\n\n# work\n[Peer]\nPublicKey = b # not a comment\n"
function T.sections_that_occur_several_times()
	local a, b = record({ PublicKey = "a", AllowedIPs = list("1", "2") }), record({ PublicKey = "b # not a comment" })
	eq(described("wg.ini", PEERS), "/Interface/PrivateKey=s1:k /Peer=[{10:AllowedIPs[s1:1s1:2]9:PublicKeys1:a}{9:PublicKeys17:b # not a comment}]")
	eq(edited("wg.ini", PEERS, { { { "Peer" }, list(record({ PublicKey = "a", AllowedIPs = list("1", "3") }), b) } }), (PEERS:gsub("AllowedIPs = 2", "AllowedIPs = 3")))
	eq(edited("wg.ini", PEERS, { { { "Peer" }, list(b) } }), "[Interface]\nPrivateKey = k\n\n# work\n[Peer]\nPublicKey = b # not a comment\n")
	local added = assert(edited("wg.ini", PEERS, { { { "Peer" }, list(a, record({ PublicKey = "c" }), b) } }))
	eq(described("wg.ini", added), "/Interface/PrivateKey=s1:k /Peer=[{10:AllowedIPs[s1:1s1:2]9:PublicKeys1:a}{9:PublicKeys1:c}{9:PublicKeys17:b # not a comment}]")
	eq(edited("wg.ini", added, { { { "Peer" }, list(a, b) } }), PEERS)
	eq(assert(edited("wg.ini", PEERS, { { { "Peer" } } })), "[Interface]\nPrivateKey = k\n")
	-- A single one is its entries, and becomes a list when there are more.
	local single = "[Peer]\n# key\nPublicKey = a\n"
	eq(described("wg.ini", single), "/Peer/PublicKey=s1:a")
	eq(edited("wg.ini", single, { { { "Peer" }, list(record({ PublicKey = "a" }), record({ PublicKey = "b" })) } }), "[Peer]\n# key\nPublicKey = a\n\n[Peer]\nPublicKey = b\n")
end

local HYPRLAND = [=[
$mod = SUPER # the key
monitor = ,preferred,auto,1

general {
    gaps_in = 5
    col.active_border = rgba(33ccffee) rgba(00ff99ee) 45deg
    snap {
        enabled = true
    }
}

# Programs
bind = $mod, Q, exec, kitty # terminal
bind = $mod, C, killactive,
bindm = $mod, mouse:272, movewindow
bind = $mod, code:10, exec, notify "##1"
submap = resize
bind = , escape, submap, reset
device[my-mouse]:sensitivity = -0.5
]=]
local function with_binds(...)
	local items = { "$mod, Q, exec, kitty", "$mod, C, killactive,", '$mod, code:10, exec, notify "#1"', ", escape, submap, reset" }
	for _, change in ipairs({ ... }) do change(items) end
	return list(unpack(items))
end
function T.hyprland()
	local text = described("hyprland.conf", HYPRLAND)
	assert(text:find('/bind=[s20:$mod, Q, exec, kittys20:$mod, C, killactive,s32:$mod, code:10, exec, notify "#1"s23:, escape, submap, reset]', 1, true), text)
	assert(text:find("/general/snap/enabled=s4:true", 1, true) and text:find("/$mod=s5:SUPER", 1, true) and text:find("/device[my-mouse]:sensitivity=s4:-0.5", 1, true), text)
	eq(edited("hyprland.conf", HYPRLAND, { { { "bind" }, with_binds(function(items) items[1], items[3] = "$mod, Q, exec, foot", '$mod, code:10, exec, notify "#2"' end) } }), (HYPRLAND:gsub("kitty", "foot"):gsub("##1", "##2")))
	eq(edited("hyprland.conf", HYPRLAND, { { { "bind" }, with_binds(function(items) table.insert(items, 2, "$mod, E, exec, mc") end) } }), (HYPRLAND:gsub("# terminal\n", "# terminal\nbind = $mod, E, exec, mc\n")))
	eq(edited("hyprland.conf", HYPRLAND, { { { "bind" }, with_binds(function(items) table.remove(items, 2) end) } }), (HYPRLAND:gsub("bind = $mod, C, killactive,\n", "")))
	eq(edited("hyprland.conf", HYPRLAND, { { { "general", "snap", "enabled" }, "false" }, { { "general", "gaps_in" }, "7" } }), (HYPRLAND:gsub("= true", "= false"):gsub("= 5", "= 7")))
	local added = assert(edited("hyprland.conf", HYPRLAND, { { { "decoration", "blur", "size" }, "3" }, { { "general", "gaps_out" }, "9" } }))
	eq(added, (HYPRLAND:gsub("snap {\n        enabled = true\n    }\n", "%0    gaps_out = 9\n")) .. "decoration {\n    blur {\n        size = 3\n    }\n}\n")
	eq(edited("hyprland.conf", added, { { { "decoration", "blur", "size" } }, { { "general", "gaps_out" } } }), HYPRLAND)
	eq(edited("hyprland.conf", "", { { { "bind" }, list("a", "b") } }), "bind = a\nbind = b\n")
	local rules = "windowrule {\n    name = a\n    float = on\n}\nwindowrule {\n    name = b\n}\n"
	eq(described("hyprland.conf", rules), "/windowrule=[{5:floats2:on4:names1:a}{4:names1:b}]")
	eq(edited("hyprland.conf", rules, { { { "windowrule" }, list(record({ name = "a", float = "off" }), record({ name = "b" }), record({ name = "c" })) } }), (rules:gsub("on\n", "off\n", 1)) .. "windowrule {\n    name = c\n}\n")
	eq(described("hyprland.conf", "a = 1 \\\n  2 # x\nb = 1\\\n  2\n# hyprlang if y\nc = 1\nd {\n  e = 1\n}\n# hyprlang endif\nf = 1\n"), "/b=s4:1  2 /f=s1:1 ?/a ?/c ?/d")
	eq(described("hyprland.conf", "a {\n"), "?")
	eq(described("hyprland.conf", "a\n"), "?")
	eq(described("hyprland.conf", "}\n"), "?")
end

-- Comments in a list stay, and only the items that differ are written.
function T.lists_change_item_by_item()
	local toml = 'a = [\n  "x", # one\n  "y", # two\n  "z", # three\n]\n\n[[bind]]\n# first\nkey = "a"\nrun = 1\n\n[[bind]]\nkey = "b"\n'
	eq(edited("a.toml", toml, { { { "a" }, list("x", "Y", "z") } }), (toml:gsub('"y"', '"Y"')))
	eq(edited("a.toml", toml, { { { "a" }, list("x", "z", "w") } }), (toml:gsub('  "y", # two\n', ""):gsub("# three\n", '%0  "w",\n')))
	eq(edited("a.toml", toml, { { { "bind" }, list(record({ key = "a", run = integer("2") }), record({ key = "b" })) } }), (toml:gsub("run = 1", "run = 2")))
	local json = '{\n  "a": [\n    1, // one\n    {"b": [1, 2]} // two\n  ]\n}\n'
	eq(edited("a.jsonc", json, { { { "a" }, list(integer("1"), record({ b = list(integer("1"), integer("3")) })) } }), (json:gsub("1, 2", "1, 3")))
	local yaml = "a:\n  # one\n  - x\n  # two\n  - y\n"
	eq(edited("a.yaml", yaml, { { { "a" }, list("x", "n", "y") } }), "a:\n  # one\n  - x\n  - \"n\"\n  # two\n  - y\n")
	eq(assert(edited("a.yaml", "a:\n  - x\n  - y\nb: 1\n", { { { "a" }, "x" } })), "a: \"x\"\nb: 1\n")
	eq(assert(edited("a.yaml", yaml, { { { "a" }, "x" } })), "a: \"x\"\n")
end

-- Random changes of lists in every format: the text says exactly the new list, and nothing else changes.
function T.random_list_changes()
	local state = 1
	local function random(low, high)
		state = (state * 48271) % 2147483647
		return low + state % (high - low + 1)
	end
	local formats = { { "a.service", "[S]\nb=1\n", { "S", "a" } }, { "hyprland.conf", "b = 1\n# c\n", { "a" } }, { "a.toml", "b = 1\n# c\n", { "a" } }, { "a.yaml", "b: 1\n# c\n", { "a" } }, { "a.json", '{"b": 1}', { "a" } } }
	for _, format in ipairs(formats) do
		local text, path = format[2], format[3]
		for round = 1, 60 do
			local items = {}
			for i = 1, random(1, 6) do items[i] = ("item %d"):format(random(1, 8)) end
			local value = list(unpack(items))
			local new_text, edit_error = edited(format[1], text, { { path, value } })
			assert(new_text, format[1] .. " round " .. round .. ": " .. tostring(edit_error) .. "\n" .. text)
			text = new_text
		end
		assert(text:find(format[1] == "a.json" and '"b": 1' or format[1] == "a.service" and "b=1" or "# c", 1, true), text)
	end
end

return T
